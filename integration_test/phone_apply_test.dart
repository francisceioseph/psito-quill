// O que o telefone escreveu entra num capítulo de verdade (D-133): uma nota
// de rodapé, uma tabela, uma lista e uma seção no meio, e só muda o parágrafo
// mexido. O capítulo na tela volta com o texto novo.
//
// Roda com `./test.sh --integracao` (abre uma janela). Tudo é temporário.
import 'dart:io';
import 'dart:math';

import 'package:flutter/foundation.dart' show debugPrint;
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
import 'package:psito_quill/src/ui/tokens/themes/themes.dart';
import 'package:psito_quill_book/merge.dart';
import 'package:psito_quill_book/paragraphs.dart';
import 'package:psito_quill_sync/packet.dart';

import '../test/support/harness.dart' show FakeFileDialogs, FakeAppWindow;
import 'support/engine_memory_clipboard.dart';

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
<style:style style:name="Direto" style:family="paragraph" style:parent-style-name="Text_20_body"><style:paragraph-properties fo:margin-left="2cm" fo:text-align="center"/></style:style></office:automatic-styles>
<office:body><office:text>$_body</office:text></office:body></office:document>''';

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
      () => (before: 'Antes', fromPhone: 'Do telefone', rescued: (t) => t),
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
    expect(
      await alive(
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
    expect(doc.path, path);
    expect(doc.readOnly, isFalse);

    // Sorteados, sempre do mesmo capítulo: ou entra igual ao esperado, ou o
    // capítulo não muda e a versão do telefone vira um instantâneo.
    doc.closeTab(doc.currentTab!);
    await until(() => workspace.tabOf(path) == null, 'fechar a aba');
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
        final fresh = Para(r.nextBool() ? 'Text body' : 'Heading 1', [
          ParaRun('N$k $e', bold: r.nextBool()),
          ParaRun(' meio\nlinha', italic: r.nextBool()),
        ]);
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
