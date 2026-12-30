// O que o telefone mudou entra no livro (D-132, D-133): o livro aberto e o
// fechado, o texto com instantâneo e conferência, e o que não cabe.
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:psito_quill/src/book/book.dart';
import 'package:psito_quill/src/book/book_io.dart';
import 'package:psito_quill/src/book/snapshots.dart';
import 'package:psito_quill/src/document/phone_apply.dart';
import 'package:psito_quill/src/sync/phone_service.dart';
import 'package:psito_quill_book/comments.dart';
import 'package:psito_quill_book/goals.dart';
import 'package:psito_quill_book/merge.dart';
import 'package:psito_quill_book/paragraphs.dart';
import 'package:psito_quill_sync/packet.dart';

import '../support/harness.dart';
import '../support/paragraph_engine.dart';

Para p(String text, {String style = 'Text body', bool italic = false}) =>
    Para(style, [ParaRun(text, italic: italic)]);

void main() {
  late Harness h;
  late String dir;
  late PhoneApply apply;

  setUp(() {
    h = Harness();
    h.kit
      ..start()
      ..onConvert = (source, target, format) {
        if (source.isEmpty || source.endsWith('.ott')) {
          return writeParasOdt(target, paraXml('Text body', const []));
        }
        final last = h.kit.convertCommands.lastOrNull;
        if (last != null && last.$1 == source) {
          return applyOpsLikeEngine(source, target, last.$2);
        }
        File(source).copySync(target);
      };
    dir = '${h.dir.path}/Livro.psitobook';
    createBookDir(dir);
    writeParasOdt(
      '$dir/capitulos/001-um.odt',
      [
        paraXml('Heading 1', const [ParaRun('Um')]),
        paraXml('Text body', const [ParaRun('Ana chegou.')]),
        paraXml('Text body', const [ParaRun('O poço estava seco.')]),
      ].join(),
    );
    writeBook(
      dir,
      Book(
        title: 'Livro',
        nodes: [
          BookNode(
            id: 'c1',
            kind: BookNodeKind.chapter,
            title: 'Um',
            file: 'capitulos/001-um.odt',
            synopsis: 'antes',
            beats: [Beat('chegar', id: 'b1')],
          ),
        ],
      ),
    );
    apply = PhoneApply(
      h.workspace,
      () => (
        before: 'Antes',
        fromPhone: 'Do telefone',
        restored: 'Antes de voltar',
        rescued: (t) => '$t*',
      ),
      quiet: Duration.zero,
    );
  });
  tearDown(() => h.dispose());

  Book book() => readBook(dir);
  List<Para> chapter() => readParagraphs('$dir/capitulos/001-um.odt')!.paras;
  final base = [
    p('Um', style: 'Heading 1'),
    p('Ana chegou.'),
    p('O poço estava seco.'),
  ];

  /// O telefone reescreveu o segundo parágrafo e pôs um depois.
  TextChange edited([String text = 'Ana voltou.']) => (
    id: 'c1',
    edit: TextEdit(base, [
      (origin: 0, para: base[0]),
      (origin: 1, para: p(text)),
      (origin: null, para: p('Novo.', italic: true)),
      (origin: 2, para: base[2]),
    ]),
  );
  PlanChange plan(NodePlan now) => (
    id: 'c1',
    base: const NodePlan(
      synopsis: 'antes',
      beats: [(id: 'b1', text: 'chegar', done: false)],
    ),
    now: now,
  );
  final newPlan = plan(
    const NodePlan(
      synopsis: 'depois',
      status: ChapterStatus.revision,
      beats: [
        (id: 'b1', text: 'chegar', done: true),
        (id: 'b2', text: 'partir', done: false),
      ],
    ),
  );

  void nothingLeft() {
    expect(
      Directory(dir)
          .listSync(recursive: true)
          .where((f) => f.path.contains('/.telefone-')),
      isEmpty,
      reason: 'nada sobra ao lado',
    );
  }

  for (final open in [false, true]) {
    final how = open ? 'aberto' : 'fechado';
    test('Dado o livro $how no Quill, quando chega um pacote, então o plano, o '
        'texto e o rascunho entram, e repeti-lo não muda nada', () async {
      if (open) await h.workspace.book.open(dir);
      final packet = ChangePacket(
        'x1',
        plans: [newPlan],
        texts: [edited()],
        drafts: [
          (id: 'd1', title: 'Ideia', paras: [p('Uma torre.'), p('Um rio.')]),
        ],
        notes: [
          (
            id: 'n1',
            name: 'Teo',
            kind: NoteKind.place,
            paras: [p('Tem medo de água.')],
          ),
        ],
      );
      expect(await apply.apply(dir, packet), isEmpty);
      for (var i = 0; i < 2; i++) {
        final node = book().find('c1')!.$1;
        expect(node.synopsis, 'depois');
        expect(node.status, ChapterStatus.revision);
        expect(
          [for (final b in node.beats) (b.id, b.done)],
          [('b1', true), ('b2', false)],
        );
        expect(
          [for (final x in chapter()) x.text],
          ['Um', 'Ana voltou.', 'Novo.', 'O poço estava seco.'],
        );
        final note = book().notes.single;
        expect((note.id, note.name, note.kind), ('n1', 'Teo', NoteKind.place));
        expect(note.file, startsWith('notas/'));
        expect(
          readParagraphs('$dir/${note.file}')!.paras.single.text,
          'Tem medo de água.',
        );
        final draft = book().drafts.single;
        expect((draft.id, draft.title), ('d1', 'Ideia'));
        expect(
          [for (final x in readParagraphs('$dir/${draft.file}')!.paras) x.text],
          ['Uma torre.', 'Um rio.'],
        );
        expect(listSnapshots(dir, 'c1').single.name, 'Antes');
        expect(await apply.apply(dir, packet), isEmpty);
      }
      if (open) {
        expect(h.workspace.book.book!.drafts, hasLength(1));
        expect(h.workspace.book.book!.find('c1')!.$1.synopsis, 'depois');
      }
      nothingLeft();
    });
  }

  for (final open in [false, true]) {
    test('Dado o livro ${open ? 'aberto' : 'fechado'}, quando chega um texto '
        'num dia novo, então as palavras e as de hoje ficam certas', () async {
      h.workspace.book.clock = () => DateTime(2026, 12, 26, 9);
      GoalLog(
        days: {'2026-12-25': 40},
        baseDay: '2026-12-25',
        base: {'c1': 1},
      ).write(dir);
      if (open) await h.workspace.book.open(dir);
      expect(await apply.apply(dir, ChangePacket('x1', texts: [edited()])), []);
      expect(book().find('c1')!.$1.words, 8);
      final log = GoalLog.read(dir);
      expect(log.days, {'2026-12-25': 40, '2026-12-26': 1});
      final day = (await apply.day(dir))!;
      expect(day.day, '2026-12-26');
      expect(day.base, {'c1': 7});
    });
  }

  group('comentários e versões', () {
    const key = (author: 'Bia', date: '2026-12-20T10:00:00', text: 'Qual?');
    const reply = (
      id: 'k1',
      doc: 'c1',
      at: key,
      action: CommentAction.reply,
      text: 'O de casa.',
      when: '2026-12-26T09:00:00',
      anchor: null,
    );
    String note(String text, String date, String attrs) =>
        '<office:annotation $attrs><dc:creator>Bia</dc:creator><dc:date>$date'
        '</dc:date><text:p>$text</text:p></office:annotation>';
    String body({bool answered = false, String end = 'Fim.'}) => [
      '<text:p text:style-name="Text_20_body">Ana',
      note('Qual?', '2026-12-20T10:00:00', 'office:name="a"'),
      if (answered)
        note('O de casa.', '2026-12-26T09:00:00', 'loext:parent-name="a"'),
      '.</text:p><text:p text:style-name="Text_20_body">$end</text:p>',
    ].join();
    final path = 'capitulos/001-um.odt';
    late String engine;
    setUp(() {
      writeParasOdt('$dir/$path', body());
      engine = body(answered: true);
      h.kit.onConvert = (source, target, _) {
        final last = h.kit.convertCommands.lastOrNull;
        last != null &&
                last.$1 == source &&
                last.$2.contains('Comentarios') &&
                !target.endsWith('.igual.odt')
            ? writeParasOdt(target, engine)
            : File(source).copySync(target);
      };
    });
    int runs() => h.kit.convertCommands.length;

    test('Dada uma resposta, então ela entra; o mesmo de novo não chama o '
        'motor', () async {
      const packet = ChangePacket('x1', comments: [reply]);
      expect(await apply.apply(dir, packet), isEmpty);
      expect(readThreads('$dir/$path')!.single.replies, hasLength(1));
      expect(runs(), 1);
      expect(await apply.apply(dir, packet), isEmpty);
      expect(runs(), 1);
      nothingLeft();
    });

    test('Dado um motor que mexe no texto, ou que não responde, então o '
        'capítulo fica como era e a resposta volta num aviso', () async {
      for (final bad in [body(answered: true, end: 'Outro.'), body()]) {
        engine = bad;
        final out = await apply.apply(
          dir,
          const ChangePacket('x1', comments: [reply]),
        );
        expect(out!.single.kind, ConflictKind.comment);
        expect((out.single.title, out.single.text), ('Um', 'O de casa.'));
        expect(readThreads('$dir/$path')!.single.replies, isEmpty);
        expect(readParagraphs('$dir/$path')!.paras.last.text, 'Fim.');
        nothingLeft();
      }
    });

    test('Dado um comentário que sumiu, então a resposta volta num aviso, e '
        'resolvê-lo não diz nada', () async {
      writeParasOdt('$dir/$path', '<text:p>Só.</text:p>');
      final out = await apply.apply(
        dir,
        ChangePacket(
          'x1',
          comments: [
            reply,
            (
              id: 'k2',
              doc: 'c1',
              at: key,
              action: CommentAction.resolve,
              text: '',
              when: reply.when,
              anchor: null,
            ),
            (
              id: 'k3',
              doc: 'sumiu',
              at: key,
              action: CommentAction.reply,
              text: 'E esta?',
              when: reply.when,
              anchor: null,
            ),
          ],
        ),
      );
      expect([for (final c in out!) c.text], ['O de casa.', 'E esta?']);
      expect(runs(), 0);
    });

    test('Dada uma versão guardada, quando o telefone a pede, então ela volta, '
        'e a de agora fica guardada', () async {
      final old = newSnapshotPath(dir, 'c1', DateTime(2026, 12, 20));
      writeParasOdt(old, paraXml('Text body', const [ParaRun('Era assim.')]));
      final file = recordSnapshot(dir, 'c1', old, at: DateTime(2026, 12, 20));
      expect(await apply.restore(dir, 'c1', 'nada.odt'), isFalse);
      expect(await apply.restore(dir, 'c1', file.file), isTrue);
      expect(chapter().single.text, 'Era assim.');
      expect(book().find('c1')!.$1.words, 2);
      final all = listSnapshots(dir, 'c1');
      expect([for (final s in all) s.name], ['Antes de voltar', '']);
      final kept = readParagraphs(snapshotPath(dir, 'c1', all.first))!;
      expect(kept.paras.last.text, 'Fim.');
      nothingLeft();
    });
  });

  test('Dado o mesmo parágrafo mudado aqui, então fica o daqui, o resto do '
      'telefone entra, e a versão dele vira um instantâneo', () async {
    writeParasOdt(
      '$dir/capitulos/001-um.odt',
      [
        paraXml('Heading 1', const [ParaRun('Um')]),
        paraXml('Text body', const [ParaRun('Ana correu.')]),
        paraXml('Text body', const [ParaRun('O poço estava seco.')]),
      ].join(),
    );
    final out = await apply.apply(dir, ChangePacket('x', texts: [edited()]));
    expect(out!.single.kind, ConflictKind.text);
    expect(out.single.title, 'Um');
    expect(out.single.text, contains('Ana voltou.'));
    expect([for (final x in chapter()) x.text], contains('Ana correu.'));
    final phone = listSnapshots(
      dir,
      'c1',
    ).firstWhere((s) => s.name == 'Do telefone');
    expect(
      [
        for (final x in readParagraphs(snapshotPath(dir, 'c1', phone))!.paras)
          x.text,
      ],
      ['Um', 'Ana voltou.', 'Novo.', 'O poço estava seco.'],
    );
    nothingLeft();
  });

  test('Dado o telefone que manda a cada pausa, então a sessão tem um só '
      'instantâneo; se alguém mexe aqui no meio, sai outro', () async {
    Future<void> send(int i) async {
      final now = readParagraphs('$dir/capitulos/001-um.odt')!.paras;
      final edit = TextEdit(now, [
        for (final (k, x) in now.indexed)
          (origin: k, para: k == 1 ? p('Versão $i.') : x),
      ]);
      expect(
        await apply.apply(
          dir,
          ChangePacket('s$i', texts: [(id: 'c1', edit: edit)]),
        ),
        isEmpty,
      );
      expect(chapter()[1].text, 'Versão $i.');
    }

    for (var i = 0; i < 4; i++) {
      await send(i);
    }
    expect(listSnapshots(dir, 'c1'), hasLength(1));
    writeParasOdt(
      '$dir/capitulos/001-um.odt',
      [
        paraXml('Heading 1', const [ParaRun('Um')]),
        paraXml('Text body', const [ParaRun('Escrito aqui.')]),
      ].join(),
    );
    await send(9);
    expect(listSnapshots(dir, 'c1'), hasLength(2));
  });

  test('Dado um motor que estraga o arquivo, então o capítulo fica como '
      'estava, e o telefone guarda o pacote', () async {
    final before = File('$dir/capitulos/001-um.odt').readAsBytesSync();
    h.kit.onConvert = (_, target, _) =>
        File(target).writeAsStringSync('quebrado');
    expect(await apply.apply(dir, ChangePacket('x', texts: [edited()])), null);
    expect(File('$dir/capitulos/001-um.odt').readAsBytesSync(), before);
    nothingLeft();
  });

  test('Dado um capítulo apagado aqui, então o texto dele vira um rascunho, e '
      'o plano novo volta no aviso', () async {
    writeBook(dir, Book(title: 'Livro', nodes: []));
    final out = await apply.apply(
      dir,
      ChangePacket('x', texts: [edited()], plans: [newPlan]),
    );
    expect(out!.map((c) => c.kind).toSet(), {ConflictKind.deleted});
    expect(out.map((c) => c.text), containsAll(['depois', 'partir']));
    final draft = book().drafts.single;
    expect(draft.title, 'Um*');
    expect([
      for (final x in readParagraphs('$dir/${draft.file}')!.paras) x.text,
    ], contains('Ana voltou.'));
  });

  test('Dado o capítulo aberto numa aba com texto por salvar, então ele se '
      'salva antes, e a aba volta com o arquivo novo', () async {
    await h.workspace.book.open(dir);
    final path = '$dir/capitulos/001-um.odt';
    await h.workspace.openPath(path);
    await pumpEventQueue();
    expect(h.workspace.tabOf(path), isNotNull);
    h.kit.emitState('.uno:ModifiedStatus', 'true');
    await pumpEventQueue();
    expect(await apply.apply(dir, ChangePacket('x', texts: [edited()])), []);
    expect([for (final x in chapter()) x.text], contains('Ana voltou.'));
    expect(h.workspace.tabOf(path), isNotNull);
    expect(h.workspace.doc.path, path);
  });

  test('Dado o capítulo com texto por salvar e o arquivo mudado por fora '
      '(D-152), quando o telefone manda um texto, então ele espera: só a '
      'pessoa decide', () async {
    h.workspace.outside.ask = ({required inBook}) async =>
        fail('ninguém pediu isto aqui');
    final path = '$dir/capitulos/001-um.odt';
    await h.workspace.openBook(dir);
    await h.workspace.openPath(path);
    h.doc.insertText('x');
    File('test/fixtures/capitulo-curto.odt').copySync(path);
    final answer = await apply.apply(dir, ChangePacket('p', texts: [edited()]));
    expect(answer, isNull);
    expect(h.kit.saved, isEmpty);
    expect(h.doc.modified, isTrue);
  });

  test('Dado um capítulo aberto em outro programa, então nada muda, e o '
      'telefone tenta depois', () async {
    h.lock('$dir/capitulos/001-um.odt', host: 'outra-maquina');
    expect(await apply.apply(dir, ChangePacket('x', texts: [edited()])), null);
    expect([for (final x in chapter()) x.text], contains('Ana chegou.'));
  });

  group('os capítulos do telefone (D-147)', () {
    NewChapter born(
      String id,
      List<Para> paras, {
      String? source,
      String title = 'Dois',
    }) => (id: id, title: title, after: 'c1', source: source, paras: paras);
    List<String> of(String id) => [
      for (final x in readParagraphs('$dir/${book().find(id)!.$1.file}')!.paras)
        x.text,
    ];

    test('Dado um capítulo dividido, então o resto é o seguinte, e repetir '
        'não o faz de novo', () async {
      final packet = ChangePacket(
        'a',
        texts: [
          (
            id: 'c1',
            edit: TextEdit(base, [
              (origin: 0, para: base[0]),
              (origin: 1, para: base[1]),
            ]),
          ),
        ],
        chapters: [
          born('c2', [base[2]], source: 'c1'),
        ],
      );
      for (var i = 0; i < 2; i++) {
        expect(await apply.apply(dir, packet), isEmpty);
        expect([for (final c in book().chapters) c.id], ['c1', 'c2']);
        expect(of('c1'), ['Um', 'Ana chegou.']);
        expect(of('c2'), ['O poço estava seco.']);
      }
      nothingLeft();
    });

    test('Dado que o computador mexeu no trecho dividido, então nenhum dos '
        'dois textos some', () async {
      writeParasOdt(
        '$dir/capitulos/001-um.odt',
        [
          paraXml('Heading 1', const [ParaRun('Um')]),
          paraXml('Text body', const [ParaRun('Ana chegou.')]),
          paraXml('Text body', const [ParaRun('O poço tinha água.')]),
        ].join(),
      );
      await apply.apply(
        dir,
        ChangePacket(
          'a',
          texts: [
            (
              id: 'c1',
              edit: TextEdit(base, [
                (origin: 0, para: base[0]),
                (origin: 1, para: base[1]),
              ]),
            ),
          ],
          chapters: [
            born('c2', [base[2]], source: 'c1'),
          ],
        ),
      );
      expect(of('c2'), ['O poço estava seco.']);
      expect(of('c1'), contains('O poço tinha água.'));
    });

    test('Dado um capítulo novo, então ele entra depois do pedido, com o '
        'formato que o telefone deu', () async {
      final para = Para('Text body', [
        const ParaRun.of('Ana', ParaRun.underlineFlag | ParaRun.boldFlag),
        const ParaRun(' partiu.'),
      ], align: ParaAlign.center);
      expect(
        await apply.apply(
          dir,
          ChangePacket(
            'a',
            chapters: [
              born('c9', [para]),
            ],
          ),
        ),
        isEmpty,
      );
      final node = book().chapters.last;
      expect((node.id, node.title), ('c9', 'Dois'));
      expect(readParagraphs('$dir/${node.file}')!.paras.single, para);
      nothingLeft();
    });

    test('Dado um título mudado nos dois, então fica o do computador, e o do '
        'telefone volta no aviso', () async {
      Future<List<Conflict>?> title(String base, String now) => apply.apply(
        dir,
        ChangePacket(now, titles: [(id: 'c1', base: base, now: now)]),
      );
      expect(await title('Um', 'A chegada'), isEmpty);
      expect(book().find('c1')!.$1.title, 'A chegada');
      final lost = (await title('Um', 'Outro'))!.single;
      expect((lost.kind, lost.text), (ConflictKind.title, 'Outro'));
      expect(book().find('c1')!.$1.title, 'A chegada');
    });
  });

  group('o serviço', () {
    late PhoneService service;
    final key = List.filled(32, 7);
    PhoneService make() =>
        PhoneService(Directory('${h.dir.path}/telefone'), announce: false);
    setUp(() => service = make());

    test('Dado o mesmo pacote de novo, até depois de reiniciar, então a '
        'resposta é a mesma, e nada se aplica outra vez', () async {
      var times = 0;
      Future<PacketAnswer?> count(String _, ChangePacket _) async {
        times++;
        return const [Conflict(ConflictKind.beat, 'Um', 'perdida')];
      }

      service.applier = count;
      final at = (id: 'l1', dir: dir);
      final packet = ChangePacket('x', plans: [newPlan]);
      expect((await service.applyChanges(at, key, packet))!.length, 1);
      expect(service.lastArrival!.conflicts, 1);
      service.dispose();
      service = make()..applier = count;
      expect((await service.applyChanges(at, key, packet))!.length, 1);
      expect(times, 1);
      expect(service.conflicts.single.conflict.text, 'perdida');
      service.dismissConflicts();
      expect(make().conflicts, isEmpty);
      await service.applyChanges(at, List.filled(32, 8), packet);
      expect(times, 2, reason: 'outro telefone');
    });

    test('Dado que agora não dá, então nada fica registrado', () async {
      final at = (id: 'l1', dir: dir);
      final packet = ChangePacket('x', plans: [newPlan]);
      expect(await service.applyChanges(at, key, packet), isNull);
      service.applier = (_, _) async => throw StateError('não');
      expect(await service.applyChanges(at, key, packet), isNull);
      service.applier = (_, _) async => const [];
      expect(await service.applyChanges(at, key, packet), isEmpty);
    });
  });
}
