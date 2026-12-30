// O que se decide no telefone (D-161) num capítulo de verdade: aceitar,
// rejeitar, editar antes de aceitar, e pôr, mudar e apagar comentários, com o
// LibreOffice fazendo e a conferência olhando.
//
// Roda com `./test.sh --integracao` (abre uma janela). Tudo é temporário.
import 'dart:io';

import 'package:flutter/widgets.dart' show debugPrint;
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:psito_quill/src/ai/ai_writer.dart';
import 'package:psito_quill/src/app.dart';
import 'package:psito_quill/src/book/book.dart';
import 'package:psito_quill/src/book/book_io.dart';
import 'package:psito_quill/src/book/docx_import.dart' show KitConverter;
import 'package:psito_quill/src/document/document_controller.dart';
import 'package:psito_quill/src/document/phone_apply.dart';
import 'package:psito_quill/src/document/suggestions.dart';
import 'package:psito_quill/src/document/workspace.dart';
import 'package:psito_quill/src/files/lo_lock.dart';
import 'package:psito_quill/src/files/recent_files.dart';
import 'package:psito_quill/src/kit/lok/lo_profile.dart';
import 'package:psito_quill/src/kit/lok/lok_quill_kit.dart';
import 'package:psito_quill/src/settings/settings.dart';
import 'package:psito_quill/src/ui/tokens/themes/themes.dart';
import 'package:psito_quill_book/comments.dart';
import 'package:psito_quill_book/merge.dart';
import 'package:psito_quill_book/odt_zip.dart';
import 'package:psito_quill_book/paragraphs.dart';
import 'package:psito_quill_book/review.dart';
import 'package:psito_quill_sync/packet.dart';

import '../test/support/harness.dart' show FakeFileDialogs, FakeAppWindow;
import 'support/engine_memory_clipboard.dart';

const _paras = [
  'Ana desceu a ladeira. O poço ficava lá depois da última casa.',
  'Olhou para o céu, contou as aves.',
  'A corda era curta. Teo sabia disso e não disse absolutamente nada, porque tinha medo.',
  'Lá embaixo, uma luz se mexeu.',
  'Era tarde, era tarde.',
  'Um parágrafo a mais que sai inteiro.',
  // Dois marcadores no mesmo ponto, como nos títulos de um livro importado: o
  // motor os troca de ordem a cada gravação.
  '<text:bookmark-start text:name="_Toc3"/><text:bookmark-start text:name="__RefHeading___Toc11997_41"/>'
      'A nota<text:bookmark-end text:name="_Toc3"/><text:bookmark-end text:name="__RefHeading___Toc11997_41"/><text:note text:note-class="footnote"><text:note-citation>1</text:note-citation><text:note-body><text:p>O corpo.</text:p></text:note-body></text:note> fica no meio.',
  'O último.',
];

String get _chapter => '''<?xml version="1.0" encoding="UTF-8"?>
<office:document xmlns:office="urn:oasis:names:tc:opendocument:xmlns:office:1.0" xmlns:text="urn:oasis:names:tc:opendocument:xmlns:text:1.0" xmlns:style="urn:oasis:names:tc:opendocument:xmlns:style:1.0" office:version="1.3" office:mimetype="application/vnd.oasis.opendocument.text">
<office:styles><style:style style:name="Standard" style:family="paragraph" style:class="text"/>
<style:style style:name="Text_20_body" style:display-name="Text body" style:family="paragraph" style:parent-style-name="Standard" style:class="text"/></office:styles>
<office:body><office:text>${[for (final p in _paras) '<text:p text:style-name="Text_20_body">$p</text:p>'].join()}</office:text></office:body></office:document>''';

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('As decisões do telefone num capítulo de verdade', (
    tester,
  ) async {
    final tmp = Directory.systemTemp.createTempSync('quill-revisao-');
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
      final end = DateTime.now().add(const Duration(seconds: 25));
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
    const file = 'capitulos/001-a-corda.odt';
    final path = '$dir/$file';
    final src = File('${tmp.path}/a.fodt')..writeAsStringSync(_chapter);
    expect(
      await alive(KitConverter(kit).convert(src.path, path, 'odt')),
      isTrue,
    );
    writeBook(
      dir,
      Book(
        title: 'Livro',
        nodes: [
          BookNode(
            id: 'c1',
            kind: BookNodeKind.chapter,
            title: 'A corda',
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
    final ai = AiWriter(
      workspace,
      () => (
        before: 'Antes da IA',
        author: (p) => 'IA ($p)',
        look: (
          italic: 'itálico',
          bold: 'negrito',
          noItalic: 'sem itálico',
          noBold: 'sem negrito',
        ),
      ),
      quiet: Duration.zero,
    );
    Future<void> suggest(List<Suggestion> all) async {
      final r = await alive(
        ai
            .suggest(
              dir,
              'c1',
              path,
              all,
              others: const [],
              program: 'Claude',
              still: () {},
            )
            .onError<SuggestionRefused>(
              (e, _) => fail('recusou: ${e.which} ${e.why}'),
            ),
      );
      expect(r.result, AiWriteResult.done, reason: '${r.slip} ${r.which}');
    }

    List<BookSuggestion> waiting() => suggestionsOn(readOdtContent(path)!);
    List<BookThread> threads() => readThreads(path)!;
    // O texto como se vê: sem o que saiu, com o que espera entrar.
    List<String> texts() => [
      for (final p in readParagraphs(path)!.paras) p.text,
    ];
    var n = 0;
    ReviewChange decide(BookSuggestion s, Verdict v, [String text = '']) =>
        (id: 'r${n++}', doc: 'c1', at: s.key, verdict: v, text: text);
    Future<List<Conflict>> send({
      List<ReviewChange> reviews = const [],
      List<CommentChange> comments = const [],
    }) async {
      final clock = Stopwatch()..start();
      // O caminho todo: o que o canal lê do outro lado.
      final packet = ChangePacket.fromJson(
        ChangePacket('x${n++}', reviews: reviews, comments: comments).toJson(),
      );
      final out = await alive(apply.apply(dir, packet));
      debugPrint('pacote: ${clock.elapsedMilliseconds} ms');
      expect(out, isNotNull, reason: 'não deu');
      return out!;
    }

    // ---- as sugestões, com o livro fechado --------------------------------
    await suggest(const [
      SuggestEdit(
        1,
        'ficava lá depois',
        'ficava depois',
        why: '[repetições] O lá.',
      ),
      SuggestEdit(2, 'as aves.', 'as aves e seguiu.', why: 'Fecha o gesto.'),
      SuggestEdit(3, 'absolutamente nada', 'nada', why: '[repetições] Repete.'),
      SuggestEdit(4, 'uma luz', 'um clarão', why: 'Mais claro.'),
      SuggestDelete(6, 'Um parágrafo a mais que sai inteiro.', why: 'Sobra.'),
      SuggestInsert(4, 'Um parágrafo novo.', null, why: 'Falta.'),
    ]);
    var w = waiting();
    for (final s in w) {
      debugPrint('${s.key} ${s.editable} ${s.item.lot}');
    }
    final wasTexts = texts();
    debugPrint('$wasTexts');
    BookSuggestion of(String part) =>
        w.firstWhere((s) => '${s.key.was}|${s.key.now}'.contains(part));
    var lost = await send(
      reviews: [
        decide(of('lá'), Verdict.accept),
        decide(
          of('seguiu'),
          Verdict.edit,
          of('seguiu').item.added.replaceFirst('seguiu', 'foi embora'),
        ),
        decide(of('absolutamente'), Verdict.reject),
        decide(of('clarão'), Verdict.edit, 'uma centelha'),
      ],
    );
    expect([for (final c in lost) c.text], isEmpty);
    var now = texts();
    debugPrint('$now');
    expect(now[0], contains('ficava depois'));
    expect(now[1], 'Olhou para o céu, contou as aves e foi embora.');
    expect(now[2], contains('absolutamente nada'));
    expect(now[3], 'Lá embaixo, uma centelha se mexeu.');
    w = waiting();
    expect(w, hasLength(2), reason: 'as outras continuam a esperar');

    // O mesmo de novo: já decidido, e calado; com texto, volta no aviso.
    final bytes = File(path).readAsBytesSync();
    final again = decide(w.first, Verdict.accept);
    lost = await send(
      reviews: [
        (
          id: 'q',
          doc: 'c1',
          at: (
            kind: again.at.kind,
            author: again.at.author,
            date: again.at.date,
            was: 'não existe',
            now: '',
            nth: 1,
            of: 1,
          ),
          verdict: Verdict.accept,
          text: '',
        ),
      ],
    );
    expect(lost, isEmpty);
    expect(File(path).readAsBytesSync(), bytes);

    // O parágrafo que sai se aceita, e o novo se rejeita.
    lost = await send(
      reviews: [
        decide(of('a mais'), Verdict.accept),
        decide(of('novo'), Verdict.reject),
      ],
    );
    expect([for (final c in lost) c.text], isEmpty);
    now = texts();
    expect(now.where((t) => t.contains('a mais')), isEmpty);
    expect(now.where((t) => t.contains('novo')), isEmpty);
    expect(waiting(), isEmpty);
    expect(now, hasLength(7));

    // ---- duas iguais, uma sim e uma não, com a aba aberta ------------------
    await alive(workspace.book.open(dir));
    doc.open(path);
    await until(() => doc.currentTab?.engineId != null, 'abrir');
    final screen = doc.path;
    await suggest(const [
      SuggestEdit(5, 'Era tarde, era', 'Era cedo, era', why: 'Mudei a hora.'),
      SuggestEdit(7, 'último', 'final', why: 'Troca.'),
    ]);
    w = waiting();
    lost = await send(
      reviews: [
        decide(w.first, Verdict.reject),
        decide(w.last, Verdict.accept),
      ],
    );
    expect(lost, isEmpty);
    expect(texts()[4], 'Era tarde, era tarde.');
    expect(texts().last, 'O final.');
    expect(doc.path, screen, reason: 'a aba continua');

    // ---- os comentários, com uma sugestão a esperar no mesmo capítulo ------
    await suggest(const [SuggestEdit(1, 'Ana', 'Bia', why: 'Outro nome.')]);
    final one = texts();
    CommentChange comment(int para, String quote, String text, String when) => (
      id: 'k${n++}',
      doc: 'c1',
      at: (author: '', date: when, text: text),
      action: CommentAction.create,
      text: text,
      when: when,
      anchor: (
        para: para,
        text: one[para],
        quote: quote,
        offset: one[para].indexOf(quote),
      ),
    );
    lost = await send(
      comments: [
        comment(3, 'uma centelha', 'E o vento?', '2026-12-30T10:00:00'),
        comment(4, 'tarde', 'O segundo.', '2026-12-30T10:00:01'),
        comment(5, 'nota', 'Num com nota.', '2026-12-30T10:00:02'),
        comment(0, 'desceu', 'Junto da sugestão.', '2026-12-30T10:00:03'),
      ],
    );
    expect([for (final c in lost) c.text], isEmpty);
    var t = threads();
    for (final x in t) {
      debugPrint('${x.para} "${x.root.quote}" ${x.root.key}');
    }
    expect(t, hasLength(4));
    expect(
      t.firstWhere((x) => x.root.key.text == 'E o vento?').root.quote,
      'uma centelha',
    );
    expect(waiting(), hasLength(1), reason: 'a sugestão continua');

    // Repetir não põe outro.
    lost = await send(
      comments: [
        comment(3, 'uma centelha', 'E o vento?', '2026-12-30T10:00:00'),
      ],
    );
    expect(threads(), hasLength(4));

    CommentChange act(BookThread x, CommentAction a, [String text = '']) => (
      id: 'k${n++}',
      doc: 'c1',
      at: x.root.key,
      action: a,
      text: text,
      when: '2026-12-30T11:00:0${n % 10}',
      anchor: null,
    );
    BookThread talk(String text) =>
        threads().firstWhere((x) => x.root.key.text == text);
    lost = await send(
      comments: [
        act(talk('E o vento?'), CommentAction.edit, 'E o vento, sumiu?'),
        act(talk('E o vento?'), CommentAction.reply, 'Volta depois.'),
        act(talk('O segundo.'), CommentAction.reply, 'Resposta.'),
        act(talk('Num com nota.'), CommentAction.remove),
      ],
    );
    expect([for (final c in lost) c.text], isEmpty);
    expect(talk('E o vento, sumiu?').replies.single.key.text, 'Volta depois.');
    expect(threads(), hasLength(3));
    // Apagar leva a conversa.
    lost = await send(
      comments: [act(talk('O segundo.'), CommentAction.remove)],
    );
    expect(lost, isEmpty);
    expect(threads(), hasLength(2));
    expect(texts(), one, reason: 'o texto não mudou');
    expect(waiting(), hasLength(1));

    // No telefone havia duas iguais, e aqui só resta uma: não se sabe qual, e a
    // decisão volta como aviso.
    final still = File(path).readAsBytesSync();
    final last = waiting().single.key;
    lost = await send(
      reviews: [
        (
          id: 'iguais',
          doc: 'c1',
          at: (
            kind: last.kind,
            author: last.author,
            date: last.date,
            was: last.was,
            now: last.now,
            nth: 2,
            of: 2,
          ),
          verdict: Verdict.accept,
          text: '',
        ),
      ],
    );
    expect(lost, hasLength(1));
    expect(File(path).readAsBytesSync(), still);

    // Decidir a sugestão não leva o comentário vizinho.
    lost = await send(reviews: [decide(waiting().single, Verdict.edit, 'Lia')]);
    expect([for (final c in lost) c.text], isEmpty);
    expect(texts().first, startsWith('Lia desceu'));
    expect(threads(), hasLength(2));
    expect(
      [
        for (final f in Directory('$dir/capitulos').listSync())
          // A trava é a da aba aberta.
          if (!f.path.contains('.~lock')) f.path,
      ],
      [path],
      reason: 'nada sobra ao lado',
    );
  });
}
