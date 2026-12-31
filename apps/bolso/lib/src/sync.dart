// O acerto com o computador, do lado do telefone (D-129): parear pelo link do
// QR, mandar o que se escreveu aqui (D-132) e trazer os livros escolhidos lá,
// por diferença. Quem junta é o computador; o que se mandou só se esquece
// depois de a cópia nova chegar.
//
//   <pasta particular>/computador.json   a chave deste telefone, a impressão
//     digital do computador, onde ele estava e a pasta de cada livro
import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:psito_quill_sync/client.dart';
import 'package:psito_quill_book/merge.dart' show Conflict;
import 'package:psito_quill_sync/link.dart';
import 'package:psito_quill_sync/packet.dart' show DocVersion;

import 'fonts.dart';
import 'desk.dart';
import 'library.dart';
import 'phone.dart';

export 'package:psito_quill_sync/client.dart' show SyncError;

enum SyncStep { idle, connecting, confirming, bringing }

/// O computador pareado.
class Computer {
  Computer({
    required this.key,
    required this.fingerprint,
    required this.hosts,
    required this.port,
    this.name = '',
  });

  /// O segredo deste telefone com este computador.
  final String key;
  final List<int> fingerprint;

  /// O que atendeu por último vem na frente.
  List<String> hosts;
  int port;
  String name;
  DateTime? lastSync;

  /// Por id do livro: a pasta dele aqui; null se a pessoa o tirou do
  /// telefone, e ele não volta sozinho.
  final books = <String, String?>{};

  /// Acertar também com o app fechado (D-134).
  bool background = true;

  /// O que ele sabia fazer na última conversa.
  Set<String> abilities = const {};
}

class PhoneSync extends ChangeNotifier implements Desk {
  PhoneSync(this._phone, this._library, this._root) {
    _load();
    _library
      ..isLinked = ((f) => computer?.books.containsValue(f) ?? false)
      // Fechou o texto: o que se escreveu vai logo.
      ..onQuiet = () {
        if (_timer != null && hasUnsent) unawaited(_auto());
      };
    _library
      ..desk = this
      ..pending.addListener(_onWritten)
      ..proposals.onAnswered = _onAnswered;
  }

  final Phone _phone;
  final Library _library;
  final String _root;

  Computer? computer;
  SyncStep step = SyncStep.idle;

  /// O número para conferir, enquanto o computador espera a resposta.
  String number = '';

  /// Por que o último acerto não deu certo; null se deu.
  SyncError? error;

  /// O disco não aceitou o livro.
  bool diskFailed = false;

  /// O computador não tem nenhum livro escolhido.
  bool nothingShared = false;

  /// Os títulos dos livros que chegaram ou mudaram no último acerto.
  List<String> arrived = const [];

  bool get busy => step != SyncStep.idle;

  /// Há livros do computador que a pessoa tirou daqui.
  bool get hasRemoved =>
      computer?.books.values.any(
        (f) => f == null || _library.dirOf(f) == null,
      ) ??
      false;

  /// Há algo escrito aqui que o computador ainda não tem.
  bool get hasUnsent =>
      computer?.books.values.any(
        (f) =>
            f != null &&
            (_library.pending.hasUnsent(f) || _library.proposals.hasAnswers(f)),
      ) ??
      false;

  static const autoEvery = Duration(minutes: 2);
  Timer? _timer;

  /// Escrevendo, o texto vai numa pausa, e não mais que a cada [minGap].
  static const pause = Duration(seconds: 4);
  static const minGap = Duration(seconds: 10);
  Timer? _soon;
  DateTime _lastTry = DateTime(0);

  /// Pediram outra sincronização durante uma.
  bool _again = false;

  /// O computador não juntou o que se escreve agora: até o texto fechar, não
  /// adianta insistir, e cada tentativa guardaria mais uma versão lá.
  Object? _refused;

  /// A conversa que espera o computador dizer que um livro mudou.
  SyncClient? _line;
  bool _listening = false;

  /// O computador atendeu na última vez: só então se espera por ele.
  bool _reached = false;

  /// Os resumos do que está em cada livro, para não ler tudo a cada vez.
  final _hashes = <String, Map<String, String>>{};

  File get _file => File('$_root/computador.json');

  /// O app veio para a frente: acerta agora e de tempos em tempos.
  void resume() {
    _timer ??= Timer.periodic(autoEvery, (_) => _tick());
    _tick();
    _schedule();
  }

  void _tick() {
    unawaited(_auto());
  }

  void rest() {
    _timer?.cancel();
    _timer = null;
    _soon?.cancel();
    _line?.close();
    _line = null;
  }

  bool _gone = false;

  /// Uma sincronização pode acabar depois de o app fechar.
  @override
  void notifyListeners() {
    if (!_gone) super.notifyListeners();
  }

  @override
  void dispose() {
    _gone = true;
    rest();
    _library.pending.removeListener(_onWritten);
    _library.proposals.onAnswered = null;
    super.dispose();
  }

  Future<void> _auto() async {
    if (computer == null) return;
    if (busy) {
      _again = true;
      return;
    }
    await sync(asked: false);
  }

  /// Algo se escreveu: vai na próxima pausa.
  void _onWritten() {
    if (_timer == null || computer == null) return;
    if (!computer!.books.values.any(
      (f) => f != null && _library.pending.hasFresh(f),
    )) {
      return;
    }
    _sendSoon();
  }

  /// Uma proposta respondida (D-166): vai na próxima pausa, com tempo de voltar
  /// atrás.
  void _onAnswered() {
    if (_timer != null && computer != null) _sendSoon();
  }

  void _sendSoon() {
    _soon?.cancel();
    final gap = minGap - DateTime.now().difference(_lastTry);
    _soon = Timer(gap > pause ? gap : pause, () => unawaited(_auto()));
  }

  /// Com o app aberto, espera o computador dizer que algo mudou (D-137). Sem
  /// ele, fica o [_timer].
  Future<void> _listen() async {
    final me = computer;
    if (_listening || _timer == null || me == null || !_reached) return;
    _listening = true;
    try {
      final c = _line = await _reach(me);
      await c.hello(me.key);
      if (!c.can('espera')) return;
      var mark = await c.waitChange('');
      await _auto();
      while (_timer != null && computer == me) {
        final now = await c.waitChange(mark);
        if (now == mark) continue;
        mark = now;
        await _auto();
      }
    } on SyncException {
      // O computador saiu: o próximo [_tick] tenta de novo.
    } finally {
      _line?.close();
      _line = null;
      _listening = false;
    }
  }

  /// O trabalho do fundo (D-134): o sistema chamou, com ou sem o app na
  /// memória. Uma leitura esquecida aberta não o segura; um campo, sim.
  Future<void> syncInBackground() async {
    final me = computer;
    if (me == null || !me.background || busy || _library.isWriting) return;
    if (_timer != null && _library.isReading) return;
    await sync(asked: false);
  }

  // --------------------------------------------- o que só o computador tem --

  @override
  bool can(String what) => computer?.abilities.contains(what) ?? false;

  /// Uma conversa curta sobre o livro da pasta [folder].
  Future<T> _talk<T>(
    String folder,
    Future<T> Function(SyncClient c, String book) run,
  ) async {
    final me = computer;
    final id = me?.books.entries
        .where((e) => e.value == folder)
        .firstOrNull
        ?.key;
    if (me == null || id == null) {
      throw const SyncException(SyncError.unreachable);
    }
    final c = await _reach(me);
    try {
      await c.hello(me.key);
      return await run(c, id);
    } finally {
      c.close();
    }
  }

  @override
  Future<List<DocVersion>> versions(String folder, String doc) =>
      _talk(folder, (c, id) => c.versions(id, doc));

  @override
  Future<Uint8List> version(String folder, String doc, String file) =>
      _talk(folder, (c, id) => c.version(id, doc, file));

  /// O que se escreveu aqui vai antes: a volta não pode passar por cima dele.
  @override
  Future<void> restore(String folder, String doc, String file) async {
    await _syncNow();
    if (_library.pending.textOf(folder, doc) != null) {
      throw const SyncException(SyncError.busy);
    }
    await _talk(folder, (c, id) => c.restore(id, doc, file));
    // Voltou no computador: se a cópia não vier agora, vem depois.
    try {
      await _syncNow();
    } on SyncException {
      return;
    }
  }

  Future<void> _syncNow() async {
    for (var i = 0; busy && i < 100; i++) {
      await Future<void>.delayed(const Duration(milliseconds: 100));
    }
    if (busy) throw const SyncException(SyncError.busy);
    await sync(asked: false);
    if (diskFailed) throw const SyncException(SyncError.broken);
    if (error case final e?) throw SyncException(e);
  }

  void setBackground(bool on) {
    final me = computer;
    if (me == null || me.background == on) return;
    me.background = on;
    _save();
    _schedule();
    notifyListeners();
  }

  void _schedule() =>
      unawaited(_phone.scheduleSync(computer?.background ?? false));

  void _go(SyncStep s) {
    step = s;
    notifyListeners();
  }

  /// Lê o código com a câmera, sem sair do app.
  Future<String?> scanCode(ScanTexts texts) => _phone.scanCode(texts);

  /// Pareia pelo [link] do QR e já traz os livros. O [error] diz se falhou; o
  /// computador de antes só é trocado se der certo.
  Future<bool> pair(PairingLink link) async {
    // Voltar ao app já começou uma sincronização com o computador de antes.
    for (var i = 0; busy && i < 100; i++) {
      await Future<void>.delayed(const Duration(milliseconds: 100));
    }
    if (busy) return false;
    final key = newSecret();
    _start();
    SyncClient? c;
    try {
      c = await SyncClient.connect([
        for (final h in link.hosts) (host: h, port: link.port),
      ], link.fingerprint);
      number = checkNumber(digestOf(key));
      _go(SyncStep.confirming);
      await c.pair(link.secret, key, await _phone.deviceName());
      computer = Computer(
        key: key,
        fingerprint: link.fingerprint,
        hosts: _first(c.host, link.hosts),
        port: link.port,
        name: c.computerName,
      )..background = computer?.background ?? true;
      _save();
      _schedule();
      await _bring(c, asked: true);
      return true;
    } on Object catch (e) {
      _failed(e);
      return false;
    } finally {
      c?.close();
      _go(SyncStep.idle);
      _next();
    }
  }

  /// Traz o que mudou. [asked]: a pessoa pediu, e os livros que ela tinha
  /// tirado voltam.
  Future<void> sync({bool asked = true}) async {
    final me = computer;
    if (me == null || busy) return;
    _start();
    SyncClient? c;
    try {
      c = await _reach(me);
      await c.hello(me.key);
      me
        ..hosts = _first(c.host, me.hosts)
        ..port = c.port
        ..name = c.computerName;
      await _bring(c, asked: asked);
    } on Object catch (e) {
      _failed(e);
    } finally {
      c?.close();
      _go(SyncStep.idle);
      _next();
    }
  }

  /// Acabou uma sincronização: a que ficou para trás, e a espera.
  void _next() {
    if (_timer == null) return;
    if (_again) {
      _again = false;
      unawaited(_auto());
    } else {
      unawaited(_listen());
    }
  }

  void _start() {
    _lastTry = DateTime.now();
    _reached = false;
    error = null;
    diskFailed = false;
    arrived = [];
    _go(SyncStep.connecting);
  }

  void _failed(Object e) {
    if (e is SyncException) {
      error = e.error;
    } else if (e is FileSystemException) {
      diskFailed = true;
    } else {
      error = SyncError.broken;
    }
  }

  /// O último endereço que funcionou e, se falhar, o que o computador anuncia.
  Future<SyncClient> _reach(Computer me) async {
    try {
      return await SyncClient.connect([
        for (final h in me.hosts) (host: h, port: me.port),
      ], me.fingerprint);
    } on SyncException {
      final at = await _phone.findComputer(serviceName(me.fingerprint));
      if (at == null) rethrow;
      return SyncClient.connect([at], me.fingerprint);
    }
  }

  static List<String> _first(String host, List<String> all) => [
    host,
    for (final h in all)
      if (h != host) h,
  ].take(PairingLink.maxHosts).toList();

  Future<void> _bring(SyncClient c, {required bool asked}) async {
    final me = computer!..abilities = c.abilities;
    _go(SyncStep.bringing);
    final books = await c.books();
    nothingShared = books.isEmpty;
    SyncException? failed;
    me.books.removeWhere((id, _) => !books.any((b) => b.id == id));
    for (final b in books) {
      final folder = me.books[b.id];
      if (me.books.containsKey(b.id) && !asked) {
        // Tirado do telefone: só volta a pedido.
        if (folder == null || _library.dirOf(folder) == null) {
          me.books[b.id] = null;
          continue;
        }
      }
      try {
        await _exchange(c, me, b);
      } on SyncException catch (e) {
        // Um livro com problema não segura os outros.
        if (e.error != SyncError.changed &&
            e.error != SyncError.busy &&
            e.error != SyncError.version) {
          rethrow;
        }
        failed = e;
      }
    }
    if (failed != null) {
      _save();
      throw failed;
    }
    await c.done();
    _reached = true;
    me.lastSync = DateTime.now();
    _save();
  }

  /// Um livro: o que se escreveu aqui vai, e a cópia nova vem.
  Future<void> _exchange(SyncClient c, Computer me, RemoteBook b) async {
    final known = me.books[b.id] != null;
    SyncException? later;
    List<Conflict>? answer;
    try {
      answer = await _send(c, me, b);
    } on SyncException catch (e) {
      // O computador não pôde juntar agora: a cópia vem mesmo assim.
      if (e.error != SyncError.busy && e.error != SyncError.version) rethrow;
      later = e;
    }
    if (later == null) await _answerProposals(c, me, b, sent: answer != null);
    try {
      await _bringOne(c, me, b);
    } on SyncException catch (e) {
      // Mudou no meio: mais uma vez, e o resto fica para o próximo acerto.
      if (e.error != SyncError.changed) rethrow;
      await _bringOne(c, me, b);
    }
    if (answer != null) {
      _library.pending.settle(me.books[b.id]!, answer);
      if (answer.isNotEmpty) _refused = _library.live;
    }
    _library.proposals.keep(
      me.books[b.id]!,
      c.can('propostas') ? await c.proposals(b.id) : const [],
    );
    if (c.can('metas')) {
      final day = await c.day(b.id);
      if (day != null) _library.keepDay(me.books[b.id]!, day);
    }
    if (later != null) throw later;
    // Pareado de novo: só agora se sabe de que livro é o que se escreveu.
    if (!known && _library.pending.hasUnsent(me.books[b.id]!)) {
      await _exchange(c, me, b);
    }
  }

  /// O que se respondeu às propostas da IA em [b] (D-166). [sent]: o que se
  /// escreveu acabou de entrar.
  Future<void> _answerProposals(
    SyncClient c,
    Computer me,
    RemoteBook b, {
    required bool sent,
  }) async {
    final folder = me.books[b.id];
    if (folder == null || !c.can('propostas')) return;
    final box = _library.proposals, pending = _library.pending;
    for (final MapEntry(key: id, value: yes) in box.answersOf(folder).entries) {
      // Partir um capítulo com texto daqui a caminho o tiraria do lugar: o
      // texto entra antes.
      if (yes &&
          (pending.hasFresh(folder) || !sent && pending.hasUnsent(folder))) {
        continue;
      }
      // A pessoa voltou atrás enquanto as outras iam.
      if (box.answerOf(folder, id) != yes) continue;
      try {
        box.settle(folder, id, yes, await c.decide(b.id, id, accept: yes));
      } on SyncException catch (e) {
        // O Quill está ocupado: a resposta espera aqui.
        if (e.error != SyncError.busy) rethrow;
      }
    }
  }

  /// Manda o que se escreveu em [b]; null se não há nada.
  Future<List<Conflict>?> _send(SyncClient c, Computer me, RemoteBook b) async {
    final folder = me.books[b.id];
    if (folder == null) return null;
    final live = _library.live;
    if (live == null || !identical(live, _refused)) _refused = null;
    live?.flush();
    final before = _library.pending.hasFreshText(folder);
    final packet = _library.pending.toSend(
      folder,
      fresh: !_library.isHeld && _refused == null,
      notes: c.can('notas'),
      comments: c.can('comentarios'),
      review: c.can('revisao'),
    );
    // Congelou agora: o que se escrever daqui em diante parte dele.
    if (before && !_library.pending.hasFreshText(folder)) live?.rebase();
    if (packet == null) return null;
    // Um computador de antes deixaria cair o que não conhece: fica aqui até
    // ele se atualizar.
    if (packet.needsEditing && !c.can('edicao')) {
      throw const SyncException(SyncError.version);
    }
    return c.sendChanges(b.id, packet);
  }

  Future<void> _bringOne(SyncClient c, Computer me, RemoteBook b) async {
    final folder = me.books[b.id];
    final target = _library.newIncoming();
    // Uma cópia trazida à mão com o mesmo nome também serve de base.
    final base = _library.dirOf(folder ?? b.folder);
    final mine = folder != null && base != null;
    try {
      final known = mine ? _hashes.remove(folder) : null;
      final n = await c.bringBook(
        b.id,
        target,
        current: base,
        onlyChanged: mine,
        known: known,
      );
      if (n != null && mine) {
        _library.patch(target, folder, [for (final f in c.lastList) f.path]);
      }
      final home = me.books[b.id] = n == null || mine
          ? folder ?? b.folder
          : _library.place(target, current: folder, wanted: b.folder);
      _hashes[home] = {for (final f in c.lastList) f.path: f.hash};
      _save();
      if (n != null || !_askedFonts.contains(home)) {
        await _bringFonts(c, b.id, home);
      }
      if (n != null) {
        final dir = _library.dirOf(me.books[b.id]!);
        for (final s in _library.books) {
          if (s.dir == dir) arrived.add(s.title ?? nameOf(s.dir));
        }
      }
    } on NotABookException {
      throw const SyncException(SyncError.changed);
    } finally {
      final left = Directory(target);
      if (left.existsSync()) left.deleteSync(recursive: true);
    }
  }

  /// Os livros de que já se perguntaram as fontes desde que o app abriu: uma
  /// fonte instalada no computador depois também chega.
  final _askedFonts = <String>{};

  /// As fontes que o livro usa e que ainda não estão aqui (D-136).
  Future<void> _bringFonts(SyncClient c, String id, String folder) async {
    if (!c.can('fontes')) return;
    final fonts = await c.fonts(id);
    final got = <BookFont>[];
    for (final f in fonts) {
      var whole = true;
      for (final x in f.files) {
        if (_library.fonts.has(x)) continue;
        final bytes = await c.font(x);
        if (bytes == null) {
          whole = false;
        } else {
          _library.fonts.keepFile(x, bytes);
        }
      }
      // Mudou no computador entre a lista e o pedido: na próxima.
      if (whole) got.add(f);
    }
    _library.fonts.keepBook(folder, got);
    _askedFonts.add(folder);
  }

  /// Esquece o computador. Os livros ficam.
  void forget() {
    if (busy) return;
    computer = null;
    _line?.close();
    error = null;
    diskFailed = false;
    nothingShared = false;
    try {
      _file.deleteSync();
    } on FileSystemException {
      // Já não estava lá.
    }
    _schedule();
    notifyListeners();
  }

  void _load() {
    try {
      final fields = jsonDecode(_file.readAsStringSync());
      if (fields is! Map<String, Object?>) return;
      if (fields case {
        'chave': final String key,
        'digital': final String fingerprint,
        'enderecos': final List<Object?> hosts,
        'porta': final int port,
        'nome': final String name,
        'livros': final Map<String, Object?> books,
        'acerto': final int? last,
      }) {
        final f = decodeBytes(fingerprint);
        if (f?.length != 32) return;
        computer =
            Computer(
                key: key,
                fingerprint: f!,
                hosts: hosts.whereType<String>().toList(),
                port: port,
                name: name,
              )
              ..lastSync = last == null
                  ? null
                  : DateTime.fromMillisecondsSinceEpoch(last)
              ..background = fields['fundo'] != false
              ..abilities = {
                if (fields['pode'] case final List<Object?> l)
                  ...l.whereType<String>(),
              };
        for (final MapEntry(key: id, value: folder) in books.entries) {
          if (folder is String?) computer!.books[id] = folder;
        }
      }
    } on FileSystemException {
      return;
    } on FormatException {
      return;
    }
  }

  void _save() {
    final me = computer;
    if (me == null) return;
    final tmp = File('$_root/.computador.json.tmp');
    tmp.writeAsStringSync(
      jsonEncode({
        'versao': 1,
        'chave': me.key,
        'digital': encodeBytes(me.fingerprint),
        'enderecos': me.hosts,
        'porta': me.port,
        'nome': me.name,
        'livros': me.books,
        'fundo': me.background,
        'pode': [...me.abilities],
        'acerto': me.lastSync?.millisecondsSinceEpoch,
      }),
      flush: true,
    );
    tmp.renameSync(_file.path);
  }
}
