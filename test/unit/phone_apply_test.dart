// O que o telefone mudou entra no livro (D-132, D-133): o livro aberto e o
// fechado, o texto com instantâneo e conferência, e o que não cabe.
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:psito_quill/src/book/book.dart';
import 'package:psito_quill/src/book/book_io.dart';
import 'package:psito_quill/src/book/snapshots.dart';
import 'package:psito_quill/src/document/phone_apply.dart';
import 'package:psito_quill/src/sync/phone_service.dart';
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
      () => (before: 'Antes', fromPhone: 'Do telefone', rescued: (t) => '$t*'),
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

  test('Dado um capítulo aberto em outro programa, então nada muda, e o '
      'telefone tenta depois', () async {
    h.lock('$dir/capitulos/001-um.odt', host: 'outra-maquina');
    expect(await apply.apply(dir, ChangePacket('x', texts: [edited()])), null);
    expect([for (final x in chapter()) x.text], contains('Ana chegou.'));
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
