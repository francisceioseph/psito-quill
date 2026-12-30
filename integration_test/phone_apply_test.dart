// O que o telefone escreveu entra num capítulo de verdade (D-133): uma nota
// de rodapé, uma tabela, uma lista e uma seção no meio, e só muda o parágrafo
// mexido. O capítulo na tela volta com o texto novo.
//
// Roda com `./test.sh --integracao` (abre uma janela). Tudo é temporário.
import 'dart:convert';
import 'dart:io';
import 'dart:math';

import 'package:flutter/widgets.dart' show ColoredBox, debugPrint;
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:psito_quill/src/app.dart';
import 'package:psito_quill/src/book/book.dart';
import 'package:psito_quill/src/book/book_io.dart';
import 'package:psito_quill/src/book/docx_import.dart' show KitConverter;
import 'package:psito_quill/src/book/snapshots.dart';
import 'package:psito_quill/src/document/document_controller.dart';
import 'package:psito_quill/src/document/phone_apply.dart';
import 'package:psito_quill/src/document/workspace.dart';
import 'package:psito_quill/src/files/lo_lock.dart';
import 'package:psito_quill/src/files/recent_files.dart';
import 'package:psito_quill/src/kit/lok/lo_profile.dart';
import 'package:psito_quill/src/kit/lok/lok_quill_kit.dart';
import 'package:psito_quill/src/settings/settings.dart';
import 'package:psito_quill/src/ui/molecules/command_button.dart';
import 'package:psito_quill/src/ui/organisms/busy_scope.dart';
import 'package:psito_quill/src/ui/organisms/document_view.dart';
import 'package:psito_quill/src/ui/tokens/themes/themes.dart';
import 'package:psito_quill_book/chapter_text.dart';
import 'package:psito_quill_book/comments.dart';
import 'package:psito_quill_book/merge.dart';
import 'package:psito_quill_book/odt_zip.dart';
import 'package:psito_quill_book/paragraphs.dart';
import 'package:psito_quill_sync/packet.dart';

import '../test/support/harness.dart' show FakeFileDialogs, FakeAppWindow;
import 'support/engine_memory_clipboard.dart';
import 'support/screen_invariant.dart';

const _body = '''
<text:h text:style-name="Heading_20_1" text:outline-level="1">A Poeira</text:h>
<text:p text:style-name="Text_20_body">Primeiro, com <text:span text:style-name="I">itálico</text:span>.</text:p>
<text:p text:style-name="Text_20_body">Com nota<text:note text:note-class="footnote"><text:note-citation>1</text:note-citation><text:note-body><text:p>O corpo da nota.</text:p></text:note-body></text:note> no meio.</text:p>
<text:p text:style-name="Direto">Recuo à mão, do escritor.</text:p>
<text:p text:style-name="Text_20_body"><text:span text:style-name="I">A carta inteira em itálico.</text:span></text:p>
<text:p text:style-name="Text_20_body"/>
<table:table table:name="T"><table:table-column/><table:table-row><table:table-cell><text:p>a</text:p></table:table-cell></table:table-row></table:table>
<text:p text:style-name="Text_20_body">Um <text:a xlink:type="simple" xlink:href="quill:nota/n2">Teo</text:a>.</text:p>
<text:list><text:list-item><text:p text:style-name="List_20_Bullet">item um</text:p></text:list-item><text:list-item><text:p text:style-name="List_20_Bullet">item dois</text:p></text:list-item></text:list>
<text:section text:name="S" text:style-name="S1"><text:p text:style-name="Text_20_body">Numa seção.</text:p></text:section>
<text:p text:style-name="Text_20_body">Duas palavras<text:line-break/>e fim.</text:p>
<text:p text:style-name="Text_20_body">O último.</text:p>''';

const _chapter = '''<?xml version="1.0" encoding="UTF-8"?>
<office:document xmlns:office="urn:oasis:names:tc:opendocument:xmlns:office:1.0" xmlns:text="urn:oasis:names:tc:opendocument:xmlns:text:1.0" xmlns:style="urn:oasis:names:tc:opendocument:xmlns:style:1.0" xmlns:fo="urn:oasis:names:tc:opendocument:xmlns:xsl-fo-compatible:1.0" xmlns:table="urn:oasis:names:tc:opendocument:xmlns:table:1.0" xmlns:xlink="http://www.w3.org/1999/xlink" office:version="1.3" office:mimetype="application/vnd.oasis.opendocument.text">
<office:styles><style:style style:name="Standard" style:family="paragraph" style:class="text"/>
<style:style style:name="Text_20_body" style:display-name="Text body" style:family="paragraph" style:parent-style-name="Standard" style:class="text"/>
<style:style style:name="Heading" style:family="paragraph" style:parent-style-name="Standard" style:class="text"/>
<style:style style:name="Heading_20_1" style:display-name="Heading 1" style:family="paragraph" style:parent-style-name="Heading" style:default-outline-level="1" style:class="text"/>
<style:style style:name="List_20_Bullet" style:display-name="List Bullet" style:family="paragraph" style:parent-style-name="Standard"/></office:styles>
<office:automatic-styles><style:style style:name="I" style:family="text"><style:text-properties fo:font-style="italic"/></style:style>
<style:style style:name="S1" style:family="section"><style:section-properties/></style:style>
<style:style style:name="Direto" style:family="paragraph" style:parent-style-name="Text_20_body"><style:paragraph-properties fo:margin-left="2cm" fo:text-align="center" fo:break-before="page"/></style:style></office:automatic-styles>
<office:body><office:text>$_body</office:text></office:body></office:document>''';

/// Olha cada quadro enquanto o texto do telefone entra: a página, os painéis
/// e a tinta dos ladrilhos não podem sumir, e nenhum véu aparece.
class _Watch {
  _Watch(this.tester, this.doc, {required this.typed}) : _bars = _count();
  final WidgetTester tester;
  final DocumentController doc;
  final int _bars;

  /// O que se digita, letra por letra, com a aba reabrindo.
  String typed;
  final faults = <String, int>{};
  int frames = 0, _ms = 0;

  static int _count() => find.byType(CommandButton).evaluate().length;

  void _look() {
    frames++;
    void bad(String what) => faults[what] = (faults[what] ?? 0) + 1;
    if (find.byType(DocumentView).evaluate().isEmpty) bad('sem a página');
    if (doc.tiles.isEmpty) bad('sem ladrilhos');
    if (_count() < _bars) bad('sem botões');
    final veil = find.descendant(
      of: find.byType(BusyScope),
      matching: find.byKey(BusyScope.veilKey),
    );
    for (final v in tester.widgetList<ColoredBox>(veil)) {
      if (v.color.a > 0) bad('véu');
    }
  }

  Future<T> during<T>(Future<T> work) async {
    final t = Stopwatch()..start();
    var done = false;
    final f = work.whenComplete(() => done = true);
    while (!done) {
      await tester.pump(const Duration(milliseconds: 4));
      _look();
      if (typed.isNotEmpty && doc.currentTab?.engineId == null) {
        for (final letter in typed.split('')) {
          doc.insertText(letter);
        }
        typed = '';
      }
    }
    _ms = t.elapsedMilliseconds;
    return f;
  }

  Future<void> settle() async {
    for (var i = 0; i < 50; i++) {
      await tester.pump(const Duration(milliseconds: 10));
      _look();
    }
  }

  @override
  String toString() => '$frames quadros, $_ms ms, $faults';
}

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('B5: o texto do telefone num capítulo de verdade', (
    tester,
  ) async {
    final tmp = Directory.systemTemp.createTempSync('quill-telefone-');
    addTearDown(() => tmp.deleteSync(recursive: true));
    final profile = LoProfile(Directory('${tmp.path}/perfil'))
      ..ensureSettings(paperSchemes(builtInThemes));
    final kit = LokQuillKit(profile: profile);
    final doc = DocumentController(
      kit,
      clipboard: EngineMemoryClipboard(kit),
      deferOpenWork: true,
    );
    final workspace = Workspace(
      doc: doc,
      recents: RecentFiles(File('${tmp.path}/recentes.json')),
      dialogs: FakeFileDialogs(),
      locks: LockInspector(profileUrl: profile.url),
    );
    Future<void> until(bool Function() test, String what) async {
      final end = DateTime.now().add(const Duration(seconds: 40));
      while (!test()) {
        if (DateTime.now().isAfter(end)) fail('esperou demais: $what');
        await tester.pump(const Duration(milliseconds: 20));
      }
    }

    Future<T> alive<T>(Future<T> work) async {
      var done = false;
      final f = work.whenComplete(() => done = true);
      await until(() => done, 'o trabalho');
      return f;
    }

    doc.start();
    await tester.pumpWidget(
      QuillApp(
        workspace: workspace,
        settings: Settings(null)..useTheme('claro'),
        window: FakeAppWindow(),
        showMemory: false,
      ),
    );
    await until(() => doc.kitStatus != KitStatus.starting, 'o motor ligar');
    expect(doc.kitStatus, KitStatus.ready, reason: '${doc.message}');

    final dir = '${tmp.path}/Livro.psitobook';
    createBookDir(dir);
    const file = 'capitulos/001-a-poeira.odt';
    final path = '$dir/$file';
    final src = File('${tmp.path}/a.fodt')..writeAsStringSync(_chapter);
    expect(
      await alive(KitConverter(kit).convert(src.path, path, 'odt')),
      isTrue,
    );
    final first = File(path).readAsBytesSync();
    writeBook(
      dir,
      Book(
        title: 'Livro',
        nodes: [
          BookNode(
            id: 'c1',
            kind: BookNodeKind.chapter,
            title: 'A Poeira',
            file: file,
          ),
        ],
      ),
    );
    final apply = PhoneApply(
      workspace,
      () => (
        before: 'Antes',
        fromPhone: 'Do telefone',
        restored: 'Antes de voltar',
        rescued: (t) => t,
      ),
      quiet: Duration.zero,
    );
    ParaDoc read() => readParagraphs(path)!;

    // Uma mudança em cada tipo de vizinhança, com o livro fechado.
    final base = read();
    final paras = base.paras;
    debugPrint('${paras.map((p) => '${p.locked}:${p.text}').toList()}');
    int at(String t) => paras.indexWhere((p) => p.text.contains(t));
    expect(paras.where((p) => p.locked).length, 6);
    Para p(String t, {bool italic = false}) =>
        Para('Text body', [ParaRun(t, italic: italic)]);
    final now = <EditedPara>[
      for (final (i, x) in paras.indexed) ...[
        if (i == at('Primeiro'))
          (origin: i, para: p('Reescrito no telefone — “ação” 😀.'))
        else if (i != at('A carta'))
          (origin: i, para: x),
        // Dois seguidos: a formatação é a do vizinho (D-146).
        if (i == at('Recuo')) ...[
          (origin: null, para: p('Colado um.')),
          (origin: null, para: p('Colado dois.')),
        ],
        if (i == at('Com nota') || i == at('Numa seção') || i == at('a') + 0)
          if (x.locked) (origin: null, para: p('Depois do $i.', italic: true)),
      ],
    ];
    final edit = TextEdit(paras, now);
    final t = Stopwatch()..start();
    final out = await alive(
      apply.apply(
        dir,
        ChangePacket(
          'p1',
          texts: [(id: 'c1', edit: edit)],
          drafts: [
            (id: 'd1', title: 'Ideia', paras: [p('Uma torre.'), p('Um rio.')]),
          ],
        ),
      ),
    );
    debugPrint('aplicar num livro fechado: ${t.elapsedMilliseconds} ms');
    expect(out, isEmpty);
    final after = read();
    expect(
      [for (final x in after.paras) x.text],
      [for (final x in edit.paras) x.text],
    );
    for (final (i, e) in now.indexed) {
      if (e.origin != null && e.para == paras[e.origin!]) {
        expect(after.signatures[i], base.signatures[e.origin!]);
      }
    }
    final looks = readChapterText(path)!;
    for (final t in ['Colado um.', 'Colado dois.']) {
      final b = looks.blocks.firstWhere((b) => b.text == t);
      expect(b.align, BlockAlign.center, reason: t);
      expect(b.look.left, closeTo(2, 0.01), reason: t);
      expect(b.runs.single.italic, isFalse);
    }
    final xml = utf8.decode(
      readZipEntry(File(path).readAsBytesSync(), 'content.xml')!,
    );
    final broken = {
      for (final m in RegExp(
        r'<style:style style:name="([^"]+)"(?:(?!</style:style>).)*break-before="page"',
      ).allMatches(xml))
        m[1],
    };
    expect(
      RegExp(r'<text:p text:style-name="([^"]+)"')
          .allMatches(xml)
          .where((m) => broken.contains(m[1])),
      hasLength(1),
      reason: 'a quebra de página fica só no de antes',
    );
    expect(listSnapshots(dir, 'c1').single.name, 'Antes');
    final draft = readBook(dir).drafts.single;
    expect(
      [for (final x in readParagraphs('$dir/${draft.file}')!.paras) x.text],
      ['Uma torre.', 'Um rio.'],
    );

    // Um capítulo inteiro escrito no telefone: as trocas vão no argumento da
    // macro, que precisa aguentar o tamanho.
    final long = [
      for (var i = 0; i < 400; i++)
        p('Parágrafo $i, ${'com a poeira e a corda — ' * 10}fim.'),
    ];
    t.reset();
    expect(
      await alive(
        apply.apply(
          dir,
          ChangePacket(
            'p1b',
            drafts: [(id: 'd2', title: 'Longo', paras: long)],
          ),
        ),
      ),
      isEmpty,
    );
    debugPrint('um rascunho de 400 parágrafos: ${t.elapsedMilliseconds} ms');
    final big = readBook(dir).drafts.firstWhere((d) => d.title == 'Longo');
    expect(
      [for (final x in readParagraphs('$dir/${big.file}')!.paras) x.text],
      [for (final x in long) x.text],
    );

    // Com o capítulo na tela: a aba volta com o texto novo.
    await alive(workspace.book.open(dir));
    await alive(workspace.openPath(path));
    await until(
      () => doc.docStatus == DocStatus.open && doc.wordCount != null,
      'abrir',
    );
    final words = doc.wordCount!.words;
    final here = read().paras;
    // Com o que se escreveu aqui sem salvar: o salvar vem antes.
    doc.insertText('X');
    await until(() => doc.modified, 'o motor avisar a mudança');
    final ink = inkOnScreen(doc, kit, paper: 0xFFFFFF);
    expect(ink, greaterThan(0));
    // E o que se digita enquanto o capítulo reabre espera, e entra no lugar.
    final watch = _Watch(tester, doc, typed: 'YZ');
    expect(
      await watch.during(
        apply.apply(
          dir,
          ChangePacket(
            'p2',
            texts: [
              (
                id: 'c1',
                edit: TextEdit(here, [
                  for (final (i, x) in here.indexed) (origin: i, para: x),
                  (origin: null, para: p('Mais cinco palavras no fim.')),
                ]),
              ),
            ],
          ),
        ),
      ),
      isEmpty,
    );
    await until(
      () =>
          doc.docStatus == DocStatus.open && doc.wordCount?.words == words + 5,
      'a aba com o texto novo',
    );
    await watch.settle();
    debugPrint('a tela enquanto o texto entrava: $watch');
    expect(watch.faults, isEmpty, reason: 'a tela não pisca (D-145)');
    expect(watch.typed, isEmpty, reason: 'digitou com a aba reabrindo');
    expectScreenShowsEngine(doc, kit, paper: 0xFFFFFF);
    expect(
      inkOnScreen(doc, kit, paper: 0xFFFFFF),
      greaterThan(ink * 0.9),
      reason: 'a página continua escrita',
    );
    expect(read().paras.first.text, 'XA Poeira');
    await until(() => doc.modified, 'o que se digitou entrar');
    expect(await alive(workspace.save()), isTrue);
    expect(read().paras.first.text, 'XYZA Poeira');
    expect(doc.path, path);
    expect(doc.readOnly, isFalse);

    // Os comentários (D-142): um com trecho e resposta, um num ponto e sem
    // nome, um numa tabela e um numa nota de rodapé.
    String note(String text, String attrs) =>
        '<office:annotation $attrs><dc:creator>Bia</dc:creator>'
        '<dc:date>2026-12-20T10:00:00</dc:date><text:p>$text</text:p>'
        '</office:annotation>';
    final body = _body
        .replaceFirst(
          'Primeiro, com',
          '${note('Qual?', 'office:name="a"')}Primeiro<office:annotation-end office:name="a"/>${note('Este.', 'loext:parent-name="a"')}, com',
        )
        .replaceFirst('no meio.', 'no meio${note('Ponto “só”.', '')}.')
        .replaceFirst(
          '<text:p>a</text:p>',
          '<text:p>a${note('Na tabela', '')}</text:p>',
        )
        .replaceFirst(
          'O corpo da nota.',
          'O corpo${note('No rodapé', '')} da nota.',
        );
    final src2 = File('${tmp.path}/b.fodt')
      ..writeAsStringSync(
        _chapter
            .replaceFirst(_body, body)
            .replaceFirst(
              'xmlns:xlink=',
              'xmlns:dc="http://purl.org/dc/elements/1.1/" xmlns:loext="urn:org:documentfoundation:names:experimental:office:xmlns:loext:1.0" xmlns:xlink=',
            ),
      );
    doc.author = 'Ana da Silva';
    final fresh = '${tmp.path}/fresco.odt';
    expect(
      await alive(KitConverter(kit).convert(src2.path, fresh, 'odt')),
      isTrue,
    );
    for (final open in [true, false]) {
      Future<bool> swap() async {
        File(fresh).copySync(path);
        return true;
      }

      if (open) {
        await alive(doc.reloadTab(doc.currentTab!, path, between: swap));
        await until(() => doc.docStatus == DocStatus.open, 'reabrir');
      } else {
        doc.closeTab(doc.currentTab!);
        await until(() => workspace.tabOf(path) == null, 'fechar a aba');
        await swap();
      }
      final before = readThreads(path)!;
      debugPrint(
        '${[for (final x in before) (x.root.key.text, x.para, x.replies.length)]}',
      );
      expect(before, hasLength(4));
      final changes = <CommentChange>[
        for (final (i, x) in before.indexed) ...[
          for (final n in [1, 2])
            (
              id: 'k$i$n',
              doc: 'c1',
              at: x.root.key,
              action: CommentAction.reply,
              text: 'Resposta $n — “sim”\ne mais 😀',
              when: '2026-12-26T09:0$i:0$n',
              anchor: null,
            ),
          if (i.isEven)
            (
              id: 'r$i',
              doc: 'c1',
              at: x.root.key,
              action: CommentAction.resolve,
              text: '',
              when: '2026-12-26T09:00:00',
              anchor: null,
            ),
        ],
      ];
      t.reset();
      expect(
        await alive(
          apply.apply(dir, ChangePacket('c$open', comments: changes)),
        ),
        isEmpty,
      );
      debugPrint('os comentários: ${t.elapsedMilliseconds} ms');
      final now = readThreads(path)!;
      expect(
        [for (final x in now) x.root.key],
        [for (final x in before) x.root.key],
      );
      for (final (i, x) in now.indexed) {
        expect(x.resolved, i.isEven);
        final mine = x.replies.skip(before[i].replies.length).toList();
        expect(
          [for (final r in mine) r.key.text],
          ['Resposta 1 — “sim”\ne mais 😀', 'Resposta 2 — “sim”\ne mais 😀'],
        );
        expect({for (final r in mine) r.key.author}, {'Ana da Silva'});
      }
      if (open) {
        await until(() => doc.docStatus == DocStatus.open, 'a aba voltar');
      }
    }

    // Voltar uma versão.
    final old = listSnapshots(dir, 'c1').last;
    final oldText = [
      for (final x in readParagraphs(snapshotPath(dir, 'c1', old))!.paras)
        x.text,
    ];
    expect(await alive(apply.restore(dir, 'c1', old.file)), isTrue);
    expect([for (final x in read().paras) x.text], oldText);

    {
      // Os capítulos do telefone (D-147): o fim deste vira outro, com a nota,
      // a lista e a formatação dele; um novo entra depois; um muda de título.
      File(path).writeAsBytesSync(first);
      final whole = read();
      final cut = [for (final x in whole.paras) x.text]
          .indexOf('Duas palavras');
      for (final (name, from) in [
        ('nota', whole.paras.indexWhere((x) => x.text.startsWith('Com nota'))),
        ('meio', 3),
        ('fim', cut < 0 ? whole.paras.length - 1 : cut),
      ]) {
        File(path).writeAsBytesSync(first);
        final head = TextEdit(whole.paras, [
          for (var i = 0; i < from; i++) (origin: i, para: whole.paras[i]),
        ]);
        final packet = ChangePacket.fromJson(
          jsonDecode(
            jsonEncode(
              ChangePacket(
                'divide-$name',
                texts: [(id: 'c1', edit: head)],
                chapters: [
                  (
                    id: 'x$name',
                    title: 'Resto $name',
                    after: 'c1',
                    source: 'c1',
                    paras: whole.paras.sublist(from),
                  ),
                ],
              ).toJson(),
            ),
          ),
        );
        final lost = await alive(apply.apply(dir, packet));
        expect(lost, isEmpty, reason: name);
        final book = workspace.book.book ?? readBook(dir);
        final all = book.chapters.toList();
        final at = all.indexWhere((c) => c.id == 'x$name');
        expect(all[at - 1].id, 'c1');
        final rest = readParagraphs('$dir/${all[at].file}')!;
        expect(rest.paras, whole.paras.sublist(from), reason: name);
        final looks = [
          for (final s in whole.signatures.sublist(from))
            s.replaceFirst('fo:break-before=page, ', ''),
        ];
        expect(rest.signatures.first, looks.first, reason: name);
        expect(rest.signatures.skip(1), [
          ...whole.signatures.skip(from + 1),
        ], reason: name);
        expect(read().paras.take(from), whole.paras.take(from), reason: name);
        expect(
          read().paras.skip(from).every((p) => p.text.isEmpty),
          isTrue,
          reason: name,
        );
        // De novo, nada muda.
        final n = book.chapters.length;
        expect(await alive(apply.apply(dir, packet)), isEmpty);
        expect((workspace.book.book ?? readBook(dir)).chapters, hasLength(n));
      }
      final before = (workspace.book.book ?? readBook(dir))
          .find('c1')!
          .$1
          .title;
      expect(
        await alive(
          apply.apply(
            dir,
            ChangePacket(
              'novo',
              chapters: [
                (
                  id: 'novo',
                  title: 'Novo',
                  after: 'c1',
                  source: null,
                  paras: [
                    p('Começa aqui.'),
                    Para('Cena', [const ParaRun('* * *')]),
                    Para('Não existe', [const ParaRun('Sem estilo.')]),
                  ],
                ),
              ],
              titles: [
                (id: 'c1', base: before, now: 'Outro título'),
                (id: 'novo', base: 'errado', now: 'Não entra'),
              ],
            ),
          ),
        ),
        [isA<Conflict>().having((c) => c.kind, 'o tipo', ConflictKind.title)],
      );
      final now = workspace.book.book ?? readBook(dir);
      expect(now.find('c1')!.$1.title, 'Outro título');
      final fresh = now.find('novo')!.$1;
      expect(fresh.title, 'Novo');
      expect(
        [for (final x in readParagraphs('$dir/${fresh.file}')!.paras) x.text],
        ['Começa aqui.', '* * *', 'Sem estilo.'],
      );
    }

    // Sorteados, sempre do mesmo capítulo: ou entra igual ao esperado, ou o
    // capítulo não muda e a versão do telefone vira um instantâneo.
    final r = Random(11);
    var fine = 0;
    const cases = 60;
    for (var k = 0; k < cases; k++) {
      File(path).writeAsBytesSync(first);
      final next = <EditedPara>[
        for (final (i, x) in paras.indexed) (origin: i, para: x),
      ];
      for (var e = 1 + r.nextInt(4); e > 0; e--) {
        final i = r.nextInt(next.length + 1);
        final h = i < next.length ? next[i] : null;
        final fresh = Para(['Text body', 'Heading 1', 'Cena'][r.nextInt(3)], [
          ParaRun.of('N$k $e', r.nextInt(16)),
          ParaRun.of(' meio\nlinha', r.nextInt(16)),
        ], align: [null, ...ParaAlign.values][r.nextInt(6)]);
        switch (r.nextInt(3)) {
          case 0:
            next.insert(i, (origin: null, para: fresh));
          case 1 when h != null && !h.para.locked:
            next[i] = (origin: h.origin, para: fresh);
          case 2 when h != null && !h.para.locked:
            next.removeAt(i);
        }
      }
      final e = TextEdit(paras, next);
      final lost = await alive(
        apply.apply(dir, ChangePacket('s$k', texts: [(id: 'c1', edit: e)])),
      );
      expect(lost, isNotNull, reason: 'o caso $k');
      if (lost!.isEmpty) {
        expect(
          cameOut(mergeText(e, paras), base, read()),
          isTrue,
          reason: 'o caso $k',
        );
        fine++;
      } else {
        expect(File(path).readAsBytesSync(), first);
      }
    }
    debugPrint('sorteados: $fine de $cases entraram');
    expect(fine, greaterThan(cases * 0.95));
  });
}
