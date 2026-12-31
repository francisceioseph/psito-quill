// O que a IA vê e propõe para o livro como um todo (D-165): a estrutura, as
// batidas, as fichas, os rascunhos, as contas de cada capítulo e as versões. A
// parte do AiBroker que não é o texto de um capítulo, com as mesmas conferências
// (a licença antes e depois de cada espera) e duas licenças a mais: a do
// planejamento e a dos rascunhos. Propor não muda nada: a pessoa aceita.
import 'dart:io';
import 'dart:isolate';

import 'package:psito_quill_book/merge.dart' show alignParas;
import 'package:psito_quill_book/paragraphs.dart';

import '../book/beats.dart';
import '../book/book.dart';
import '../book/book_search.dart' show ChapterSource;
import '../book/snapshots.dart';
import '../book/structure_plan.dart';
import '../document/structure_apply.dart' show StructureApply;
import 'ai_broker.dart';
import 'ai_channel.dart';
import 'ai_diagnosis.dart';
import 'ai_pending.dart' show changedPart;
import 'ai_proposals.dart';
import 'ai_reading.dart' show pendingOf;

typedef Said = (String, AiDeed, String);

class AiPlanning {
  AiPlanning(this.broker);
  final AiBroker broker;

  static const maxWhy = 500, maxNote = 20000;

  bool _can(AiGrant g, String dir) => broker.can(g, dir);

  void _mayPlan() {
    if (!_can(AiGrant.plan, broker.openBook().$2)) {
      throw const AiDenied(
        'A pessoa não liberou as batidas e as fichas deste livro. Ela pode '
        'liberar no Quill, em Arquivo › Preferências › Integração com IA.',
      );
    }
  }

  void _mayDrafts() {
    if (!_can(AiGrant.drafts, broker.openBook().$2)) {
      throw const AiDenied(
        'A pessoa não liberou os rascunhos e a referência deste livro. Ela '
        'pode liberar no Quill, em Arquivo › Preferências › Integração com IA.',
      );
    }
  }

  // ------------------------------------------------------------- ler --

  Future<Said> structure(Map<String, Object?> args) async {
    final (book, dir) = broker.openBook();
    final wanted = {for (final c in broker.wantedChapters(book, args)) c.id};
    final plan = _can(AiGrant.plan, dir);
    final all = book.chapters.length;
    final out = StringBuffer(
      'Livro: ${planLine(book.title)}\n'
      '${wanted.length == all ? 'Capítulos: $all' : '${wanted.length} dos $all capítulos'}'
      ', na ordem: número. [id] título · palavras · status'
      '${plan ? ' · batidas feitas/total' : ''}\n',
    );
    if (!plan) {
      out.writeln('As batidas e as sinopses não vêm: a pessoa não as liberou.');
    }
    var n = 0;
    void chapter(BookNode c) {
      n++;
      if (!wanted.contains(c.id)) return;
      out.write(
        '$n. [${c.id}] ${planLine(c.title)} · ${c.words} · '
        '${AiBroker.statusName(c.status)}',
      );
      if (c.scenes.length > 1) out.write(' · ${c.scenes.length} cenas');
      if (c.comments > 0) out.write(' · ${c.comments} comentários abertos');
      if (plan) {
        if (beatCountLabel(c) case final b?) out.write(' · batidas $b');
        if (c.synopsis.trim().isNotEmpty) {
          out.write(' · sinopse: ${planLine(c.synopsis)}');
        }
      }
      out.writeln();
    }

    var p = 0;
    for (final node in book.nodes) {
      if (!node.isPart) {
        chapter(node);
        continue;
      }
      p++;
      if (wanted.length == all ||
          node.children.any((c) => wanted.contains(c.id))) {
        out.writeln(
          '\nParte $p. [${node.id}] ${planLine(node.title)} · '
          '${node.children.length} capítulos · '
          '${node.children.fold(0, (s, c) => s + c.words)} palavras',
        );
      }
      node.children.forEach(chapter);
    }
    if (broker.proposals.waiting case final w when w > 0) {
      out.writeln('\nPropostas à espera da pessoa: $w. Veja em `propostas`.');
    }
    return (out.toString(), AiDeed.structure, '');
  }

  Future<Said> beats(Map<String, Object?> args) async {
    final (book, _) = broker.openBook();
    _mayPlan();
    final one = args['capitulo'] == null
        ? null
        : broker.chapterOf(book, args['capitulo']);
    final chapters = one == null ? broker.wantedChapters(book, args) : [one];
    final number = {for (final (i, c) in book.chapters.indexed) c.id: i + 1};
    final out = StringBuffer('Batidas, com [x] nas feitas.\n');
    var bare = 0;
    for (final c in chapters) {
      if (c.beats.isEmpty && c.synopsis.trim().isEmpty) {
        bare++;
        if (one == null) continue;
      }
      if (out.length > AiBroker.blockChars) {
        out.writeln('\nHá mais, que não couberam: peça por `parte`.');
        break;
      }
      out.writeln('\n${number[c.id]}. [${c.id}] ${planLine(c.title)}');
      if (c.synopsis.trim().isNotEmpty) {
        out.writeln('Sinopse: ${planLine(c.synopsis)}');
      }
      for (final (i, b) in c.beats.indexed) {
        out.writeln('${i + 1}. [${b.done ? 'x' : ' '}] ${planLine(b.text)}');
      }
    }
    if (bare > 0) out.writeln('\nSem batidas nem sinopse: $bare.');
    return (out.toString(), AiDeed.beats, one?.title ?? '');
  }

  Future<Said> notes(Map<String, Object?> args) async {
    final (book, dir) = broker.openBook();
    _mayPlan();
    if (args['nota'] != null) {
      final n = _noteOf(book, args['nota']);
      final text = await _loose(n.id, n.file, args['desde'], dir);
      _mayPlan();
      return (
        'Ficha: [${n.id}] ${planLine(n.name)} · ${n.kind.key}'
            '${n.aliases.isEmpty ? '' : ' · também ${n.aliases.map(planLine).join(', ')}'}'
            '\n$text',
        AiDeed.notes,
        n.name,
      );
    }
    final kind = args['tipo'];
    if (kind != null && !NoteKind.values.any((k) => k.key == kind)) {
      throw AiDenied(
        '`tipo` pede ${[for (final k in NoteKind.values) '"${k.key}"'].join(', ')}.',
      );
    }
    final list = [
      for (final n in book.notes)
        if (kind == null || n.kind.key == kind) n,
    ];
    final out = StringBuffer(
      'Fichas: ${list.length}, com o id, o nome, o tipo e os apelidos. Peça '
      'uma com `nota` para ler o texto.\n',
    );
    for (final n in list) {
      out.writeln(
        '- [${n.id}] ${planLine(n.name)} · ${n.kind.key}'
        '${n.aliases.isEmpty ? '' : ' · ${n.aliases.map(planLine).join(', ')}'}',
      );
    }
    return (out.toString(), AiDeed.notes, '');
  }

  BookNote _noteOf(Book book, Object? id) {
    if (id is! String) throw const AiDenied('`nota` pede o id, um texto.');
    return book.notes.where((n) => n.id == id).firstOrNull ??
        (throw const AiDenied('Essa ficha não existe. Veja em `notas`.'));
  }

  Future<Said> drafts(Map<String, Object?> args) async {
    final (book, dir) = broker.openBook();
    _mayDrafts();
    if (args['id'] case final id?) {
      final n = [
        ...book.drafts,
        ...book.references,
      ].where((n) => n.id == id).firstOrNull;
      if (n?.file == null) {
        throw const AiDenied('Esse id não existe. Veja em `rascunhos`.');
      }
      final text = await _loose(n!.id, n.file!, args['desde'], dir);
      _mayDrafts();
      return ('Documento: ${planLine(n.title)}\n$text', AiDeed.drafts, n.title);
    }
    final out = StringBuffer(
      'Fora do manuscrito, com o id e as palavras. Peça um com `id` para ler.\n',
    );
    for (final (name, list) in [
      ('Rascunhos', book.drafts),
      ('Referência', book.references),
    ]) {
      out.writeln('\n$name: ${list.length}');
      for (final n in list) {
        out.writeln('- [${n.id}] ${planLine(n.title)} · ${n.words}');
      }
    }
    return (out.toString(), AiDeed.drafts, '');
  }

  Future<String> _loose(
    String id,
    String file,
    Object? from,
    String dir,
  ) async {
    if (from is! int? || (from ?? 1) < 1) {
      throw const AiDenied('`desde` pede um número a partir de 1.');
    }
    if (broker.workspace.doc.path == '$dir/$file') broker.notBusy();
    final source = await broker.workspace.looseSource(id, file);
    final block = source == null
        ? null
        : await blockApart(source, from ?? 1, null);
    broker.stillOpen(dir);
    if (block == null) throw const AiDenied('Não deu para ler.');
    return 'Parágrafos até ${block.last}, de ${block.count}.\n\n${block.text}'
        '${block.last < block.count ? '\n\nContinua: peça com desde=${block.last + 1}.' : ''}';
  }

  // --------------------------------------------- as contas e as versões --

  Future<Said> diagnosis(Map<String, Object?> args) async {
    final (book, dir) = broker.openBook();
    final one = args['capitulo'] == null
        ? null
        : broker.chapterOf(book, args['capitulo']);
    final chapters = one == null ? broker.wantedChapters(book, args) : [one];
    broker.notBusy();
    final said = await diagnoseApart(await broker.sourcesOf(chapters));
    broker.stillOpen(dir);
    final number = {for (final (i, c) in book.chapters.indexed) c.id: i + 1};
    final out = StringBuffer(
      'Contas do Quill, para olhar, e não erros. Fala é o parágrafo que começa '
      'com travessão. Frase longa tem $longSentence palavras ou mais.\n',
    );
    String at(BookNode c) => '${number[c.id]}. [${c.id}] ${planLine(c.title)}';
    if (one != null) {
      final d = said[one.id];
      if (d == null) throw const AiDenied('Não deu para ler o capítulo.');
      out.writeln('\n${at(one)}\n${_sum(d)}');
      if (d.longest.isNotEmpty) {
        out.writeln('\nFrases mais longas:');
        for (final s in d.longest) {
          out.writeln(
            '- [${s.paragraph}] ${s.words} palavras: ${planLine(s.start)}',
          );
        }
      }
      void words(String title, List<Repeated> list) {
        if (list.isEmpty) return;
        out.writeln('\n$title');
        for (final r in list) {
          out.writeln(
            '- ${r.word} ${r.count}, em ${r.paragraphs.take(12).join(', ')}'
            '${r.paragraphs.length > 12 ? '…' : ''}',
          );
        }
      }

      words('Repetidas em poucas linhas (parágrafos):', d.close);
      words('As mais usadas, fora as comuns (parágrafos):', d.often);
      return (out.toString(), AiDeed.diagnosis, one.title);
    }
    final read = [
      for (final c in chapters)
        if (said[c.id] case final d?) d.words,
    ]..sort();
    if (read.isNotEmpty) {
      out.writeln(
        'Tamanho dos capítulos: de ${read.first} a ${read.last} palavras; o do '
        'meio tem ${read[read.length ~/ 2]}.',
      );
    }
    for (final c in chapters) {
      final d = said[c.id];
      out.writeln('\n${at(c)}');
      if (d == null) {
        out.writeln('Não deu para ler.');
        continue;
      }
      out.writeln(_sum(d));
      if (d.close.isNotEmpty) {
        out.writeln(
          'Repetidas de perto: ${[for (final r in d.close.take(5)) '${r.word} (${r.count}, em ${r.paragraphs.join(', ')})'].join('; ')}',
        );
      }
      if (d.often.isNotEmpty) {
        out.writeln(
          'Mais usadas: ${[for (final r in d.often.take(6)) '${r.word} ${r.count}'].join(', ')}',
        );
      }
      if (out.length > AiBroker.blockChars) {
        out.writeln('\nHá mais, que não couberam: peça uma `parte`.');
        break;
      }
    }
    return (out.toString(), AiDeed.diagnosis, '');
  }

  static String _sum(Diagnosis d) =>
      '${d.words} palavras em ${d.paragraphs} parágrafos e ${d.sentences} '
      'frases (média de ${d.sentences == 0 ? 0 : (d.words / d.sentences).round()}); '
      '${d.words == 0 ? 0 : (100 * d.spoken / d.words).round()}% em falas; '
      '${d.long} ${d.long == 1 ? 'frase longa' : 'frases longas'}.';

  Future<Said> versions(Map<String, Object?> args) async {
    final (book, dir) = broker.openBook();
    final node = broker.chapterOf(book, args['capitulo']);
    final list = broker.workspace.snapshotsOf(node);
    String id(Snapshot s) => s.file.replaceFirst('.odt', '');
    if (args['versao'] == null) {
      final out = StringBuffer(
        'Versões guardadas de ${planLine(node.title)}: ${list.length}, da mais '
        'nova à mais velha. Compare com o texto de agora dizendo a `versao`.\n',
      );
      for (final s in list) {
        out.writeln(
          '- ${id(s)}: ${s.at.toIso8601String().substring(0, 16).replaceFirst('T', ' ')}'
          ' · ${s.name.isEmpty ? (s.auto ? 'automática' : 'sem nome') : planLine(s.name)}'
          ' · ${s.words} palavras',
        );
      }
      return (out.toString(), AiDeed.versions, node.title);
    }
    final s = list.where((s) => id(s) == args['versao']).firstOrNull;
    if (s == null) {
      throw const AiDenied(
        'Essa versão não existe. Peça sem `versao` para ver as que há.',
      );
    }
    broker.notBusy();
    final now = await broker.workspace.chapterSource(node.id);
    final old = (
      id: node.id,
      path: broker.workspace.snapshotFile(node, s)!,
      flat: false,
    );
    final diff = now == null
        ? null
        : await versionDiffApart(old, now, AiBroker.blockChars);
    broker.stillOpen(dir);
    if (diff == null) throw const AiDenied('Não deu para comparar.');
    return (
      '${planLine(node.title)}, da versão ${id(s)} para agora. O número é o do '
          'parágrafo no texto de agora.\n${diff.isEmpty ? '\nNada mudou.' : diff}',
      AiDeed.versions,
      node.title,
    );
  }

  // --------------------------------------------------------- propor --

  Said proposals() {
    broker.openBook();
    final all = broker.proposals.all;
    final out = StringBuffer(
      'Propostas para o livro: ${broker.proposals.waiting} à espera da pessoa, '
      'que decide no Quill.\n',
    );
    for (final p in all.take(40)) {
      out.writeln('- ${p.id} · ${p.kind} · ${p.state.key}: ${planLine(p.why)}');
    }
    return (out.toString(), AiDeed.proposals, '');
  }

  /// null: a ferramenta não é uma destas.
  Future<String?> propose(AiRequest r) async {
    final Future<ProposalBody> Function(Map<String, Object?>) make;
    switch (r.tool) {
      case 'propor_estrutura':
        make = _structure;
      case 'propor_batidas':
        make = _beats;
      case 'propor_nota':
        make = _note;
      case 'retirar_proposta':
        return _withdraw(r);
      default:
        return null;
    }
    broker.mayWrite();
    final dir = broker.openBook().$2;
    final why = switch (r.args['motivo']) {
      final String s when s.trim().isNotEmpty && s.length <= maxWhy => s.trim(),
      _ => throw const AiDenied(
        '`motivo` pede um texto de até $maxWhy caracteres: a pessoa o lê antes '
        'de decidir.',
      ),
    };
    if (broker.proposals.waiting >= AiProposals.maxWaiting) {
      throw const AiDenied(
        'Já há ${AiProposals.maxWaiting} propostas à espera. Tire uma com '
        '`retirar_proposta`, ou espere a pessoa.',
      );
    }
    final body = await make(r.args);
    broker
      ..stillOpen(dir)
      ..mayWrite();
    final Proposal p;
    try {
      p = broker.proposals.add(r.program, why, body);
    } on FileSystemException {
      throw const AiDenied('O Quill não conseguiu guardar a proposta.');
    }
    broker.onDeed(r.program, AiDeed.propose, '', id: p.id, count: 1);
    return 'Pronto: a proposta ${p.id} espera a pessoa no Quill. Nada mudou '
        'ainda no livro; `propostas` diz o que ela decidiu.';
  }

  Future<String> _withdraw(AiRequest r) async {
    broker.mayWrite();
    final p = broker.proposals.all
        .where((p) => p.id == r.args['id'] && p.state == ProposalState.waiting)
        .firstOrNull;
    if (p == null) {
      throw const AiDenied(
        'Nenhuma proposta à espera tem esse id. Veja em `propostas`.',
      );
    }
    broker.proposals.withdraw(p);
    broker.onDeed(r.program, AiDeed.unpropose, '', id: p.id, count: 1);
    return 'Pronto: a proposta saiu.';
  }

  Future<ProposalBody> _structure(Map<String, Object?> args) async {
    final (book, dir) = broker.openBook();
    final StructureProposal body;
    final Planned plan;
    var n = 0;
    try {
      final raw = args['passos'];
      if (raw is! List<Object?>) {
        throw const PlanRefused(0, '`passos` pede uma lista.');
      }
      body = StructureProposal(raw);
      // As batidas e a sinopse do livro também são planejamento.
      if (body.steps.any((s) => s.beats.isNotEmpty || s.synopsis.isNotEmpty)) {
        _mayPlan();
      }
      plan = planBook(book, body.steps, newId: (_) => 'novo-${++n}');
      await _checkTexts(book, plan);
    } on PlanRefused catch (e) {
      throw AiDenied(
        'Nada foi proposto, porque os passos vão todos ou nenhum. '
        '${e.step == 0 ? '' : 'Passo ${e.step}: '}${e.why}',
      );
    }
    broker.stillOpen(dir);
    if (plan.work.isEmpty &&
        treeDiff(
          book,
          plan.book,
        ).every((r) => r.was != null && r.now != null)) {
      throw const AiDenied('Nada foi proposto: o livro ficaria igual.');
    }
    return body;
  }

  /// O corte cai onde ela diz, e nenhum capítulo que muda de texto tem uma
  /// alteração por aceitar. Lança [PlanRefused].
  Future<void> _checkTexts(Book book, Planned plan) async {
    final ids = {
      for (final w in plan.work)
        ...switch (w) {
          SplitWork(:final id) => [id],
          MergeWork(:final id, :final gone) => [id, gone],
          _ => const <String>[],
        },
    }.where((id) => book.find(id) != null);
    if (ids.isEmpty) return;
    broker.notBusy();
    final texts = <String, List<Para>>{};
    for (final id in ids) {
      final source = await broker.workspace.chapterSource(id);
      final read = source == null ? null : await _parasApart(source);
      final title = planLine(book.find(id)!.$1.title);
      if (read == null) throw PlanRefused(0, 'não deu para ler “$title”.');
      if (read.tracked) {
        throw PlanRefused(
          0,
          '“$title” tem alterações por aceitar na Revisão, ou ela está ligada. '
          'Partir e juntar esperam a pessoa decidir.',
        );
      }
      texts[id] = read.paras;
    }
    for (final w in plan.work) {
      switch (w) {
        case SplitWork(:final id, :final fresh, :final step):
          final here = texts[id]!, at = step.paragraph - 1;
          if (!StructureApply.opensWith(here, step)) {
            throw PlanRefused(
              0,
              'o parágrafo ${step.paragraph} de “${planLine(plan.book.findAny(id)?.title ?? id)}” '
              'não começa com o `antes`, ou não há texto antes dele. Leia o '
              'capítulo de novo.',
            );
          }
          texts[fresh] = here.sublist(at);
          texts[id] = here.sublist(0, at);
        case MergeWork(:final id, :final gone):
          texts[id] = [...texts[id]!, ...texts[gone]!];
        case CreateWork() || DraftWork():
          break;
      }
    }
  }

  static List<String> _texts(Object? list, String key, int most, int each) {
    if (list is List<Object?> &&
        list.length <= most &&
        list.every((s) => s is String && s.trim().isNotEmpty) &&
        list.every((s) => (s! as String).length <= each)) {
      return [for (final s in list) planLine(s! as String)];
    }
    throw AiDenied('`$key` pede uma lista de até $most textos.');
  }

  Future<ProposalBody> _beats(Map<String, Object?> args) async {
    _mayPlan();
    final node = broker.chapterOf(broker.openBook().$1, args['capitulo']);
    final beats = _texts(
      args['batidas'],
      'batidas',
      PlanStep.maxBeats,
      PlanStep.maxBeat,
    );
    final all = args['substituir'] == true;
    if (beats.isEmpty) throw const AiDenied('`batidas` está vazia.');
    final body = BeatsProposal(
      node.id,
      beats,
      replaces: all ? [for (final b in node.beats) b.text] : null,
    );
    if (all && '$beats' == '${body.replaces}') {
      throw const AiDenied('Nada foi proposto: as batidas já são essas.');
    }
    return body;
  }

  Future<ProposalBody> _note(Map<String, Object?> args) async {
    _mayPlan();
    final book = broker.openBook().$1;
    final name = args['nome'], text = args['texto'] ?? '', kind = args['tipo'];
    if (text is! String || text.length > maxNote) {
      throw const AiDenied('`texto` pede até $maxNote caracteres.');
    }
    final aliases = args['apelidos'] == null
        ? const <String>[]
        : _texts(args['apelidos'], 'apelidos', 20, 100);
    if (args['nota'] != null) {
      if (name != null || kind != null) {
        throw const AiDenied(
          'Numa ficha que já existe só entram `texto` e `apelidos`.',
        );
      }
      final n = _noteOf(book, args['nota']);
      if (text.trim().isEmpty && aliases.every(n.aliases.contains)) {
        throw const AiDenied('Nada foi proposto: falta o `texto`.');
      }
      return NoteProposal(
        note: n.id,
        title: n.name,
        type: n.kind,
        aliases: aliases,
        text: text,
      );
    }
    if (name is! String || name.trim().isEmpty || name.length > 200) {
      throw const AiDenied('Uma ficha nova pede o `nome`.');
    }
    final type = NoteKind.values.where((k) => k.key == kind).firstOrNull;
    if (type == null) {
      throw AiDenied(
        '`tipo` pede ${[for (final k in NoteKind.values) '"${k.key}"'].join(', ')}.',
      );
    }
    if (book.notes.any(
      (n) => n.names.any(
        (x) => x.toLowerCase().trim() == name.toLowerCase().trim(),
      ),
    )) {
      throw const AiDenied(
        'Já há uma ficha com esse nome. Complete-a dizendo a `nota`.',
      );
    }
    return NoteProposal(
      title: planLine(name),
      type: type,
      aliases: aliases,
      text: text,
    );
  }
}

Future<({List<Para> paras, bool tracked})?> _parasApart(ChapterSource s) =>
    Isolate.run(() {
      final doc = pendingOf(s);
      return doc == null
          ? null
          : (
              paras: doc.doc.paras,
              tracked: doc.doc.tracked || doc.pending.contains(true),
            );
    });

Future<String?> versionDiffApart(
  ChapterSource old,
  ChapterSource now,
  int limit,
) => Isolate.run(() {
  final a = pendingOf(old), b = pendingOf(now);
  return a == null || b == null
      ? null
      : versionDiff(a.doc.paras, b.doc.paras, limit);
});

/// O [to] só casa os iguais. Entre dois deles, um que saiu e um que entrou com
/// boa parte das palavras em comum são o mesmo parágrafo, mudado.
List<int> _likely(List<Para> a, List<Para> b, List<int> to) {
  final out = [...to];
  final taken = {...to};
  Set<String> words(Para p) => {
    for (final w in p.text.toLowerCase().split(
      RegExp(r'[^\p{L}\p{N}]+', unicode: true),
    ))
      if (w.isNotEmpty) w,
  };
  var from = 0;
  for (var i = 0; i < a.length; i++) {
    if (to[i] >= 0) {
      from = to[i] + 1;
      continue;
    }
    final here = words(a[i]);
    if (here.isEmpty) continue;
    for (
      var j = from;
      j < b.length && j < from + 20 && !taken.contains(j);
      j++
    ) {
      final there = words(b[j]);
      final both = here.intersection(there).length;
      if (2 * both <
          (here.length > there.length ? here.length : there.length)) {
        continue;
      }
      out[i] = j;
      from = j + 1;
      break;
    }
  }
  return out;
}

/// O que mudou de [a] para [b], por parágrafo; vazio: nada.
String versionDiff(List<Para> a, List<Para> b, int limit) {
  final to = _likely(a, b, alignParas(a, b));
  final from = <int, int>{
    for (final (i, j) in to.indexed)
      if (j >= 0) j: i,
  };
  final lines = <String>[];
  var gone = 0, fresh = 0, changed = 0;
  String cut(String s) {
    final l = planLine(s);
    return l.length > 200 ? '${l.substring(0, 200)}…' : l;
  }

  void out(int i, int at) {
    if (a[i].text.trim().isEmpty) return;
    gone++;
    lines.add('- depois do [$at] saiu: «${cut(a[i].text)}»');
  }

  var i = 0;
  for (var j = 0; j < b.length; j++) {
    final was = from[j];
    if (was == null) {
      if (b[j].text.trim().isEmpty) continue;
      fresh++;
      lines.add('- [${j + 1}] entrou: «${cut(b[j].text)}»');
      continue;
    }
    for (; i < was; i++) {
      if (to[i] < 0) out(i, j);
    }
    i = was + 1;
    if (a[was] == b[j]) continue;
    changed++;
    final (x, y) = changedPart(a[was].text, b[j].text);
    lines.add(
      a[was].text == b[j].text
          ? '- [${j + 1}] mudou só a formatação: «${cut(b[j].text)}»'
          : '- [${j + 1}] «${planLine(x)}» virou «${planLine(y)}»',
    );
  }
  for (; i < a.length; i++) {
    if (to[i] < 0) out(i, b.length);
  }
  if (lines.isEmpty) return '';
  final text = lines.join('\n');
  return 'Mudaram $changed, entraram $fresh, saíram $gone.\n\n'
      '${text.length > limit ? '${text.substring(0, text.lastIndexOf('\n', limit))}\n\nHá mais, que não coube.' : text}';
}
