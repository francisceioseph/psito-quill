// A integração com IA (D-155): ligar e desligar, os livros liberados e o que
// foi lido nesta sessão.
//
//   ~/.config/psito-quill/ia.json     ligada, o aviso lido, os livros
//
// O Quill não traz uma IA nem fala com nenhuma: atende um programa deste
// computador (o psito-quill-mcp). Desligada (o padrão), não há socket.
//
// A licença fica aqui, nunca no `livro.json`: copiar o livro, ou levá-lo ao
// telefone, não a leva junto.
import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';

import '../diagnostics/diagnostic_log.dart';
import '../document/chapter_swap.dart' show ChapterSwap;
import '../document/workspace.dart';
import '../plugins/plugin_manifest.dart' show plainLine;
import 'ai_broker.dart';
import 'ai_channel.dart';
import 'ai_proposals.dart';
import 'ai_writer.dart';

enum AiState { off, starting, on, failed }

/// Um item de "O que aconteceu nesta sessão". O [program] é o nome que ele diz
/// ter; vazio, não disse.
/// O [id] e o [count] são de uma sugestão ou de comentários: o capítulo e
/// quantos.
typedef AiEvent = ({
  DateTime at,
  String program,
  AiDeed deed,
  String where,
  String id,
  int count,
});

class AiService extends ChangeNotifier {
  AiService(
    this.store,
    this.workspace, {
    Directory? session,
    this.quiet = ChapterSwap.pause,
  }) : _session = session ?? sessionDir() {
    _load();
  }

  final File store;
  final Workspace workspace;
  final Directory? _session;

  /// A pausa da digitação que uma sugestão espera.
  final Duration quiet;

  /// Os textos na língua da pessoa: a página os dá, e sem ela ninguém sugere.
  AiNames Function()? names;

  /// Uma sugestão acabou de entrar: a página avisa.
  void Function(AiEvent)? onSuggested;

  static const _maxEvents = 50;

  AiState state = AiState.off;
  bool _enabled = false, _understood = false, _disposed = false;
  final _books = <String>{};

  /// O que mais a IA pode em cada livro: sugerir, ler o planejamento e ler os
  /// rascunhos (D-165). Fica guardado (D-164): só a pessoa muda. Desligar a
  /// integração, ou tirar a leitura, leva tudo junto.
  final _grants = {for (final g in AiGrant.values) g: <String>{}};
  final _events = <AiEvent>[];
  int _connections = 0;
  AiChannel? _channel;

  bool get enabled => _enabled;

  /// A pessoa já marcou "Entendi" no aviso.
  bool get understood => _understood;

  /// Um programa está ligado a este Quill agora.
  bool get connected => _connections > 0;

  /// O último primeiro.
  List<AiEvent> get events => List.unmodifiable(_events.reversed);

  /// As pastas dos livros liberados.
  Iterable<String> get books => List.unmodifiable(_books);
  bool canRead(String dir) => _books.contains(dir);

  void setCanRead(String dir, bool v) {
    if (!(v ? _books.add(dir) : _books.remove(dir))) return;
    if (!v) {
      for (final g in _grants.values) {
        g.remove(dir);
      }
      _broker.forget(dir);
    }
    _changed();
  }

  bool can(AiGrant g, String dir) => canRead(dir) && _grants[g]!.contains(dir);
  bool canSuggest(String dir) => can(AiGrant.suggest, dir);

  /// O livro aberto recebe sugestões: a barra diz.
  bool get suggesting {
    final dir = workspace.book.dir;
    return dir != null && canSuggest(dir);
  }

  void setCanSuggest(String dir, bool v) => setCan(AiGrant.suggest, dir, v);
  void setCan(AiGrant g, String dir, bool v) {
    if (v && !canRead(dir)) return;
    if (!v && g == AiGrant.suggest) _broker.forget(dir);
    if (v ? _grants[g]!.add(dir) : _grants[g]!.remove(dir)) _changed();
  }

  /// O que ela propôs para o livro aberto e espera a pessoa (D-165).
  late final proposals = AiProposals(
    workspace,
    () => names?.call().before ?? '',
  );

  /// Liga, se a pessoa a deixou ligada.
  Future<void> resume() async {
    if (_enabled) await _start();
  }

  /// Só liga depois do aviso lido: [understood] diz que a pessoa o marcou.
  Future<void> setEnabled(bool on, {bool understood = false}) async {
    if (on && !(_understood |= understood)) return;
    if (on == _enabled && state != AiState.failed) return;
    _enabled = on;
    if (!on) {
      _grants[AiGrant.suggest]!.forEach(_broker.forget);
      for (final g in _grants.values) {
        g.clear();
      }
    }
    _changed();
    await (on ? _start() : _stop());
  }

  /// Uma ligação ou um desligamento de cada vez.
  Future<void> _turn = Future.value();

  Future<void> _start() => _turn = _turn.then((_) async {
    if (_channel != null || !_enabled || _disposed) return;
    _to(AiState.starting);
    try {
      final session = _session;
      if (session == null) throw StateError('sem a pasta da sessão');
      _channel = await AiChannel.open(
        session,
        answer: _answer,
        onConnections: (n) {
          if (_disposed) return;
          _connections = n;
          notifyListeners();
        },
      );
      _to(AiState.on);
    } on Object catch (e, st) {
      // O resto do Quill segue sem ela.
      diagnostics?.error(e, st);
      _to(AiState.failed);
    }
  });

  Future<void> _stop() {
    // As conexões caem já, sem esperar a vez.
    final c = _channel;
    _channel = null;
    _connections = 0;
    final closing = c?.close();
    return _turn = _turn.then((_) async {
      await closing;
      await _channel?.close(); // uma ligação que estava no meio
      _channel = null;
      _connections = 0;
      _to(AiState.off);
    });
  }

  void _to(AiState s) {
    state = s;
    if (!_disposed) notifyListeners();
  }

  late final _broker = AiBroker(
    workspace,
    canRead: (dir) => _enabled && !_disposed && canRead(dir),
    can: (g, dir) => _enabled && !_disposed && can(g, dir),
    proposals: proposals,
    writer: () => names == null ? null : _writer,
    onDeed: _happened,
  );
  late final _writer = AiWriter(workspace, () => names!(), quiet: quiet);

  /// Um pedido de cada vez, de todas as conexões: uma cópia do motor por vez.
  Future<void> _queue = Future.value();

  Future<AiAnswer> _answer(AiRequest r) {
    final done = _queue.then(
      (_) => _broker.answer((
        program: plainLine(r.program, 40),
        tool: r.tool,
        args: r.args,
      )),
    );
    _queue = done.then((_) {}, onError: (_) {});
    return done;
  }

  /// O que ela deixou para a pessoa: cada um conta.
  static const _written = {
    AiDeed.suggest,
    AiDeed.comment,
    AiDeed.reply,
    AiDeed.resolve,
    AiDeed.withdraw,
    AiDeed.propose,
    AiDeed.unpropose,
  };

  void _happened(
    String program,
    AiDeed deed,
    String where, {
    String id = '',
    int count = 0,
  }) {
    // Os blocos de um capítulo são uma leitura só.
    if (_events.lastOrNull case final last?
        when last.program == program &&
            last.deed == deed &&
            last.where == where &&
            !_written.contains(deed)) {
      _events.removeLast();
    }
    final event = (
      at: DateTime.now(),
      program: program,
      deed: deed,
      where: where,
      id: id,
      count: count,
    );
    _events.add(event);
    if (_events.length > _maxEvents) _events.removeAt(0);
    if (_disposed) return;
    notifyListeners();
    if (deed == AiDeed.suggest ||
        deed == AiDeed.comment ||
        deed == AiDeed.propose) {
      onSuggested?.call(event);
    }
  }

  void _changed() {
    _save();
    if (!_disposed) notifyListeners();
  }

  void _load() {
    try {
      if (!store.existsSync()) return;
      final j = jsonDecode(store.readAsStringSync());
      if (j is! Map<String, Object?>) return;
      _understood = j['entendido'] == true;
      _enabled = _understood && j['ligada'] == true;
      if (j['livros'] case final List<Object?> books) {
        _books.addAll(books.whereType<String>());
      }
      for (final MapEntry(key: g, value: dirs) in _grants.entries) {
        if (j[g.key] case final List<Object?> books when _enabled) {
          dirs.addAll(books.whereType<String>().where(_books.contains));
        }
      }
    } on Exception catch (e, st) {
      // Estragado: tudo desligado, que é o seguro.
      diagnostics?.error(e, st);
    }
  }

  void _save() {
    try {
      store.parent.createSync(recursive: true);
      File('${store.path}.novo')
        ..writeAsStringSync(
          jsonEncode({
            'entendido': _understood,
            'ligada': _enabled,
            'livros': [..._books],
            for (final MapEntry(key: g, value: dirs) in _grants.entries)
              g.key: [...dirs],
          }),
          flush: true,
        )
        ..renameSync(store.path);
    } on FileSystemException catch (e, st) {
      diagnostics?.error(e, st);
    }
  }

  @override
  void dispose() {
    _disposed = true;
    proposals.dispose();
    unawaited(_stop());
    super.dispose();
  }
}
