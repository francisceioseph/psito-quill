// O que se escreveu no telefone e o computador ainda não tem (D-132, D-133).
//
//   <pasta particular>/escrito/<livro>.json
//
// Por livro, dois pacotes: o enviado, congelado até a cópia nova chegar, e o
// de agora, que parte dele. A cópia do livro nunca muda: a tela mostra o que
// está aqui por cima dela. Cada gravação é atômica, para uma queda não levar
// o que se escreveu.
import 'dart:convert';
import 'dart:io';
import 'dart:math';

import 'package:flutter/foundation.dart';
import 'package:psito_quill_book/book.dart';
import 'package:psito_quill_book/merge.dart';
import 'package:psito_quill_book/paragraphs.dart';
import 'package:psito_quill_sync/packet.dart';

class _BookPending {
  ChangePacket? sent;
  ChangePacket now = _nothing;

  /// O que o computador não pôde juntar, até a pessoa dispensar.
  List<Conflict> lost = const [];

  bool get isEmpty => sent == null && now.isEmpty && lost.isEmpty;
}

const _nothing = ChangePacket('agora');

String _newId(String prefix) {
  final r = Random.secure();
  return prefix +
      [
        for (var i = 0; i < 8; i++)
          r.nextInt(256).toRadixString(16).padLeft(2, '0'),
      ].join();
}

/// Onde está o que se escreveu num documento.
enum DocState {
  /// Só no telefone.
  here,

  /// Foi mandado, e a cópia nova ainda não voltou.
  going,

  /// O computador já o tem.
  there,
}

class Pending extends ChangeNotifier {
  Pending(String root) : _dir = '$root/escrito';
  final String _dir;
  final _books = <String, _BookPending>{};

  /// O disco não aceitou a última gravação: a tela avisa.
  bool failed = false;

  _BookPending _of(String folder) => _books[folder] ??= _read(folder);

  // -------------------------------------------------------------- o plano --

  /// O plano que vale agora, com [node] da cópia por baixo.
  NodePlan planOf(String folder, BookNode node) {
    final b = _of(folder);
    return _plan(b.now, node.id)?.now ??
        _plan(b.sent, node.id)?.now ??
        NodePlan.of(node);
  }

  static PlanChange? _plan(ChangePacket? p, String id) =>
      p?.plans.where((x) => x.id == id).firstOrNull;

  /// Guarda o plano [now]; [before] é o que a tela mostrava antes de a pessoa
  /// começar.
  void putPlan(String folder, String id, NodePlan before, NodePlan now) {
    final b = _of(folder);
    final base = _plan(b.now, id)?.base ?? before;
    _replace(
      folder,
      plans: [
        for (final p in b.now.plans)
          if (p.id != id) p,
        if (!now.sameAs(base)) (id: id, base: base, now: now),
      ],
    );
  }

  // -------------------------------------------------------- os rascunhos --

  /// Os rascunhos nascidos aqui, que a cópia ainda não tem.
  List<NewDraft> draftsOf(String folder) {
    final b = _of(folder);
    return [...?b.sent?.drafts, ...b.now.drafts];
  }

  String addDraft(String folder, String title) {
    final id = _newId('d');
    _replace(
      folder,
      drafts: [
        ..._of(folder).now.drafts,
        (id: id, title: title, paras: [Para('Text body', const [])]),
      ],
    );
    return id;
  }

  // ------------------------------------------------------------- o texto --

  /// O texto de [id] como está agora, e de onde ele partiu; null: vale o da
  /// cópia.
  TextEdit? textOf(String folder, String id) {
    final b = _of(folder);
    TextEdit same(List<Para> paras) => TextEdit(paras, [
      for (final (i, p) in paras.indexed) (origin: i, para: p),
    ]);
    NewDraft? draft(ChangePacket? p) =>
        p?.drafts.where((d) => d.id == id).firstOrNull;
    TextEdit? text(ChangePacket? p) =>
        p?.texts.where((t) => t.id == id).firstOrNull?.edit;
    if (text(b.now) case final t?) return t;
    if (draft(b.now) case final d?) return same(d.paras);
    if (text(b.sent) case final t?) return same(t.paras);
    if (draft(b.sent) case final d?) return same(d.paras);
    return null;
  }

  void putText(String folder, String id, TextEdit edit) {
    final now = _of(folder).now;
    // Um rascunho que ainda não foi é o próprio texto.
    if (now.drafts.any((d) => d.id == id)) {
      return _replace(
        folder,
        drafts: [
          for (final d in now.drafts)
            d.id == id ? (id: id, title: d.title, paras: edit.paras) : d,
        ],
      );
    }
    _replace(
      folder,
      texts: [
        for (final t in now.texts)
          if (t.id != id) t,
        if (!edit.isEmpty) (id: id, edit: edit),
      ],
    );
  }

  /// Há texto de [id] que ainda não foi: dá para desistir dele.
  bool canDiscard(String folder, String id) {
    final now = _of(folder).now;
    return now.texts.any((t) => t.id == id) ||
        now.drafts.any((d) => d.id == id);
  }

  void discard(String folder, String id) {
    final now = _of(folder).now;
    _replace(
      folder,
      texts: [
        for (final t in now.texts)
          if (t.id != id) t,
      ],
      drafts: [
        for (final d in now.drafts)
          if (d.id != id) d,
      ],
    );
  }

  // ------------------------------------------------------------- a troca --

  bool hasUnsent(String folder) {
    final b = _of(folder);
    return b.sent != null || !b.now.isEmpty;
  }

  /// Há algo novo, ainda fora de um pacote.
  bool hasFresh(String folder) => !_of(folder).now.isEmpty;

  DocState stateOf(String folder, String id) {
    bool has(ChangePacket? p) =>
        p != null &&
        (p.texts.any((x) => x.id == id) ||
            p.drafts.any((x) => x.id == id) ||
            p.plans.any((x) => x.id == id));
    final b = _of(folder);
    return has(b.now)
        ? DocState.here
        : has(b.sent)
        ? DocState.going
        : DocState.there;
  }

  /// O pacote a mandar: o que ficou de antes ou, com [fresh], o de agora, que
  /// se congela. null: nada.
  ChangePacket? toSend(String folder, {bool fresh = true}) {
    final b = _of(folder);
    if (b.sent == null && fresh && !b.now.isEmpty) {
      final sent = ChangePacket(
        _newId('p'),
        drafts: b.now.drafts,
        texts: b.now.texts,
        plans: b.now.plans,
      );
      b
        ..sent = sent
        ..now = _nothing;
      // Sem ficar gravado, mandá-lo podia aplicá-lo duas vezes com outro id.
      if (!_write(folder)) {
        b
          ..now = ChangePacket(
            _nothing.id,
            drafts: sent.drafts,
            texts: sent.texts,
            plans: sent.plans,
          )
          ..sent = null;
        throw const FileSystemException('escrito');
      }
    }
    return b.sent;
  }

  /// O computador juntou o pacote enviado e a cópia nova já está aqui.
  void settle(String folder, List<Conflict> lost) {
    final b = _of(folder)..sent = null;
    b.lost = [...lost, ...b.lost];
    _save(folder);
  }

  List<Conflict> lostOf(String folder) => _of(folder).lost;
  void dismissLost(String folder) {
    _of(folder).lost = const [];
    _save(folder);
  }

  /// A pessoa tirou o livro do telefone.
  void drop(String folder) {
    _books[folder] = _BookPending();
    _save(folder);
    _books.remove(folder);
  }

  // ------------------------------------------------------------- o disco --

  void _replace(
    String folder, {
    List<NewDraft>? drafts,
    List<TextChange>? texts,
    List<PlanChange>? plans,
  }) {
    final b = _of(folder);
    b.now = ChangePacket(
      _nothing.id,
      drafts: drafts ?? b.now.drafts,
      texts: texts ?? b.now.texts,
      plans: plans ?? b.now.plans,
    );
    _save(folder);
  }

  void _save(String folder) {
    _write(folder);
    notifyListeners();
  }

  File _file(String folder) => File('$_dir/$folder.json');

  bool _write(String folder) {
    final b = _of(folder), file = _file(folder);
    try {
      if (b.isEmpty) {
        if (file.existsSync()) file.deleteSync();
      } else {
        file.parent.createSync(recursive: true);
        final tmp = File('$_dir/.$folder.tmp');
        tmp.writeAsStringSync(
          jsonEncode({
            'versao': 1,
            'enviado': b.sent?.toJson(),
            'agora': b.now.toJson(),
            ...answerToJson(b.lost),
          }),
          flush: true,
        );
        tmp.renameSync(file.path);
      }
      failed = false;
    } on FileSystemException {
      failed = true;
    }
    return !failed;
  }

  _BookPending _read(String folder) {
    final b = _BookPending(), file = _file(folder);
    if (!file.existsSync()) return b;
    try {
      final j = jsonDecode(file.readAsStringSync()) as Map<String, Object?>;
      final sent = j['enviado'];
      return b
        ..sent = sent == null ? null : ChangePacket.fromJson(sent)
        ..now = ChangePacket.fromJson(j['agora'])
        ..lost = answerFromJson(j) ?? const [];
    } on Object catch (e) {
      if (e is! FormatException && e is! TypeError) rethrow;
      // Ilegível: fica de lado, e não se escreve por cima.
      file.renameSync('${file.path}.ilegivel-${_newId('')}');
      return _BookPending();
    }
  }
}
