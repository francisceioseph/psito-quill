// A integração com IA (D-155) de ponta a ponta: o LibreOffice de verdade, o
// livro aberto no Quill e o psito-quill-mcp do bundle, chamado como uma IA o
// chamaria.
import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:psito_quill/src/ai/ai_service.dart';
import 'package:psito_quill/src/app.dart';
import 'package:psito_quill/src/book/book.dart';
import 'package:psito_quill/src/book/book_io.dart';
import 'package:psito_quill/src/book/docx_import.dart' show KitConverter;
import 'package:psito_quill/src/book/snapshots.dart';
import 'package:psito_quill/src/document/document_controller.dart';
import 'package:psito_quill/src/document/review.dart';
import 'package:psito_quill/src/document/suggestions.dart'
    show PendingDoc, aiMarkup;
import 'package:psito_quill/src/document/workspace.dart';
import 'package:psito_quill/src/files/lo_lock.dart';
import 'package:psito_quill/src/files/recent_files.dart';
import 'package:psito_quill/src/kit/lok/lo_profile.dart';
import 'package:psito_quill/src/kit/lok/lok_quill_kit.dart';
import 'package:psito_quill/src/settings/settings.dart';
import 'package:psito_quill/src/ui/organisms/ai_section.dart'
    show mcpExecutable;
import 'package:psito_quill/src/ui/tokens/themes/themes.dart';

import 'package:psito_quill_book/odt_zip.dart';
import 'package:psito_quill_book/paragraphs.dart';

import '../test/support/harness.dart' show FakeFileDialogs, FakeAppWindow;
import 'support/engine_memory_clipboard.dart';

String _fodt(List<String> paragraphs, {String styles = ''}) =>
    '<?xml version="1.0" encoding="UTF-8"?>\n'
    '<office:document xmlns:office="urn:oasis:names:tc:opendocument:xmlns:office:1.0" '
    'xmlns:style="urn:oasis:names:tc:opendocument:xmlns:style:1.0" '
    'xmlns:fo="urn:oasis:names:tc:opendocument:xmlns:xsl-fo-compatible:1.0" '
    'xmlns:text="urn:oasis:names:tc:opendocument:xmlns:text:1.0" '
    'office:version="1.3" office:mimetype="application/vnd.oasis.opendocument.text">'
    '<office:styles>$styles</office:styles><office:automatic-styles><style:style style:name="I" style:family="text">'
    '<style:text-properties fo:font-style="italic"/></style:style></office:automatic-styles>'
    '<office:body><office:text>${paragraphs.map((p) => p.startsWith('<text:') && p.endsWith('</text:p>') || p.endsWith('</text:h>') ? p : '<text:p>$p</text:p>').join()}'
    '</office:text></office:body></office:document>\n';

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('Uma IA lê o livro aberto', (tester) async {
    final tmp = Directory.systemTemp.createTempSync('quill-ia-');
    addTearDown(() => tmp.deleteSync(recursive: true));
    final session = Directory('${tmp.path}/s')..createSync();
    Process.runSync('chmod', ['700', session.path]);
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
    final ai = workspace.ai = AiService(
      File('${tmp.path}/ia.json'),
      workspace,
      session: session,
    );
    Future<void> until(bool Function() test, String what) async {
      final end = DateTime.now().add(const Duration(seconds: 15));
      while (!test()) {
        if (DateTime.now().isAfter(end)) fail('esperou demais: $what');
        await tester.pump(const Duration(milliseconds: 20));
      }
    }

    Future<T> wait<T>(Future<T> f, String what) async {
      var done = false;
      unawaited(f.whenComplete(() => done = true));
      await until(() => done, what);
      return f;
    }

    doc.start();
    await tester.pumpWidget(
      QuillApp(
        workspace: workspace,
        settings: Settings(null),
        window: FakeAppWindow(),
        showMemory: false,
      ),
    );
    await until(() => doc.kitStatus == KitStatus.ready, 'o motor');

    final dir = '${tmp.path}/Livro.psitobook';
    createBookDir(dir);
    Future<BookNode> chapter(
      String id,
      String title,
      List<String> text, {
      String styles = '',
    }) async {
      final src = File('${tmp.path}/$id.fodt')
        ..writeAsStringSync(_fodt(text, styles: styles));
      final file = 'capitulos/$id.odt';
      expect(
        await wait(
          KitConverter(kit).convert(src.path, '$dir/$file', 'odt'),
          'converter',
        ),
        isTrue,
      );
      return BookNode(
        id: id,
        kind: BookNodeKind.chapter,
        title: title,
        file: file,
      );
    }

    final open = await chapter('um', 'A poeira', [
      'Ela viu o <text:span text:style-name="I">poço</text:span> seco.',
      'Segundo parágrafo.',
    ]);
    final closed = await chapter('dois', 'O sal', ['Um poço fechado.']);
    // Um título como os de um livro importado, com os alvos do sumário, e um
    // estilo que só este capítulo tem.
    final styled = await chapter(
      'tres',
      'O sino',
      [
        '<text:h text:style-name="Heading_20_1" text:outline-level="1"><text:bookmark text:name="_abc"/><text:bookmark-start text:name="_Toc9"/>O sino<text:bookmark-end text:name="_Toc9"/></text:h>',
        'Kael',
        'Curto aqui.',
        'O segundo parágrafo deste capítulo tem bem mais palavras do que o de cima, para o motor o reconhecer.',
        'O terceiro parágrafo também é comprido o bastante para ninguém o confundir com outro qualquer.',
        'O quarto fecha o capítulo sem nada de mais.',
        '<text:p text:style-name="Carta">Querida Ana,</text:p>',
      ],
      styles:
          '<style:style style:name="Heading_20_1" style:display-name="Heading 1" style:family="paragraph" style:default-outline-level="1"><style:text-properties fo:font-size="31pt"/></style:style>'
          '<style:style style:name="Carta" style:family="paragraph"><style:paragraph-properties fo:margin-left="3cm"/></style:style>',
    );
    workspace.book.adopt(
      dir,
      Book(title: 'Dustland', nodes: [open, closed, styled]),
    );
    await workspace.openPath('$dir/capitulos/um.odt');
    await until(() => doc.isOpen && doc.busy == null, 'o capítulo');

    final program = await Process.start(
      mcpExecutable(),
      const [],
      environment: {'XDG_RUNTIME_DIR': session.path},
      includeParentEnvironment: false,
    );
    addTearDown(program.kill);
    final lines = <Map<String, Object?>>[];
    program.stdout
        .transform(utf8.decoder)
        .transform(const LineSplitter())
        .listen((l) => lines.add(jsonDecode(l) as Map<String, Object?>));
    var id = 0;
    Future<(String, bool)> call(
      String tool, [
      Map<String, Object?> args = const {},
    ]) async {
      final n = ++id;
      program.stdin.writeln(
        jsonEncode({
          'jsonrpc': '2.0',
          'id': n,
          'method': 'tools/call',
          'params': {'name': tool, 'arguments': args},
        }),
      );
      await until(() => lines.any((l) => l['id'] == n), tool);
      final r = lines.firstWhere((l) => l['id'] == n)['result']! as Map;
      return (
        ((r['content'] as List).first as Map)['text'] as String,
        r['isError'] as bool,
      );
    }

    void check((String, bool) r, Matcher text, {required bool failed}) {
      expect(r.$1, text);
      expect(r.$2, failed);
    }

    // Desligada: o programa abre e diz o que fazer.
    check(await call('livro'), contains('abra o Psito Quill'), failed: true);

    await wait(ai.setEnabled(true, understood: true), 'ligar');
    expect(ai.state, AiState.on);
    check(await call('livro'), contains('não liberou'), failed: true);
    ai.setCanRead(dir, true);
    check(await call('livro'), contains('1. [um] A poeira'), failed: false);

    program.stdin.writeln(
      jsonEncode({
        'jsonrpc': '2.0',
        'id': 0,
        'method': 'initialize',
        'params': {
          'clientInfo': {'name': 'Teste'},
        },
      }),
    );

    // O capítulo da tela, com o que acabou de ser digitado e não foi salvo.
    doc.insertText('Agora ');
    final (text, failed) = await call('ler_capitulo', {'capitulo': 'um'});
    expect(failed, isFalse);
    expect(text, contains('[1] Agora Ela viu o *poço* seco.\n[2] Segundo'));
    expect(text, contains('Parágrafos 1 a 2, de 2.'));
    expect(text, isNot(contains(tmp.path)));

    // O fechado, pelo arquivo, sem abrir no motor.
    check(
      await call('ler_capitulo', {'capitulo': 'dois'}),
      contains('[1] Um poço fechado.'),
      failed: false,
    );
    expect(doc.tabs, hasLength(1));

    final (found, _) = await call('procurar', {'texto': 'poço'});
    expect(found, contains('Ocorrências: 2, em 2 capítulos'));

    check(
      await call('selecao'),
      contains('Na tela: 1. [um] A poeira\nNada está selecionado'),
      failed: false,
    );
    doc.uno('.uno:SelectAll');
    await until(() => doc.hasSelection, 'a seleção');
    final (selected, no) = await call('selecao');
    expect(no, isFalse);
    expect(selected, contains('Agora Ela viu o poço seco.'));

    // Ler não mexe no texto, nem no arquivo, nem nas abas.
    // O motor avisa a mudança uns 600 ms depois da letra.
    await until(() => doc.modified, 'modificado');
    expect(doc.path, '$dir/capitulos/um.odt');

    // Sugerir (D-157): primeiro, a licença.
    const change = {
      'capitulo': 'um',
      'mudancas': [
        {'paragrafo': 1, 'antes': '*poço* seco', 'depois': '*lago* seco'},
        {'depois_de': 2, 'novo': 'Um parágrafo **novo**.'},
      ],
    };
    check(await call('sugerir', change), contains('só ler'), failed: true);
    ai.setCanSuggest(dir, true);
    final file = File('$dir/capitulos/um.odt');
    // Digitando: a sugestão espera a pausa, e nenhuma letra se perde.
    doc.uno('.uno:GoToEndOfDoc');
    for (final (i, letter) in 'Fim'.split('').indexed) {
      Timer(Duration(milliseconds: 300 * i), () => doc.insertText(letter));
    }
    check(
      await call('sugerir', change),
      contains('2 parágrafos marcados'),
      failed: false,
    );
    await until(() => doc.isOpen && doc.busy == null, 'a volta do capítulo');
    expect(doc.tabs, hasLength(1));

    Future<List<String>> after(String command) async {
      final to = '${tmp.path}/conferir.odt';
      expect(
        await wait(
          KitConverter(kit)
              .convertWith(file.path, to, 'odt', command: command, args: ''),
          command,
        ),
        isTrue,
      );
      return [for (final p in readParagraphs(to)!.paras) aiMarkup(p.runs)];
    }

    const accept = '.uno:AcceptAllTrackedChanges';
    const reject = '.uno:RejectAllTrackedChanges';
    const before = ['Agora Ela viu o *poço* seco.', 'Segundo parágrafo.Fim'];
    expect(await after(accept), [
      'Agora Ela viu o *lago* seco.',
      'Segundo parágrafo.Fim',
      'Um parágrafo **novo**.',
    ]);
    expect(await after(reject), before);

    // Quem assina é a IA, e ela lê o que já espera resposta.
    doc.liveChanges = true;
    await until(() => doc.changes.length >= 2, 'as alterações');
    expect({for (final c in doc.changes) c.author}, {'IA (Teste)'});
    check(
      await call('ler_capitulo', {'capitulo': 'um'}),
      contains('[1 · por aceitar] Agora Ela viu o'),
      failed: false,
    );
    check(
      await call('sugerir', change),
      contains('não está nele'),
      failed: true,
    );

    // Outra, com as primeiras ainda por aceitar, num capítulo só do disco e no
    // da tela.
    check(
      await call('sugerir', {
        'capitulo': 'dois',
        'mudancas': [
          {'paragrafo': 1, 'antes': 'fechado', 'depois': 'aberto'},
        ],
      }),
      contains('1 parágrafo marcado'),
      failed: false,
    );
    expect(doc.tabs, hasLength(1));
    check(
      await call('sugerir', {
        'capitulo': 'um',
        'mudancas': [
          {'depois_de': 3, 'novo': 'E outro.'},
        ],
      }),
      contains('1 parágrafo marcado'),
      failed: false,
    );
    expect((await after(accept)).last, 'E outro.');
    expect(await after(reject), before);

    // A versão de antes é uma só, e é o capítulo como estava.
    final kept = listSnapshots(dir, 'um').where((s) => s.name == 'Antes da IA');
    expect(kept, hasLength(1));
    expect([
      for (final p in readParagraphs(
        '${snapshotDir(dir, 'um')}/${kept.single.file}',
      )!.paras)
        aiMarkup(p.runs),
    ], before);

    // ---------------------------------------------------- D-158 --
    Future<List<String>> read(String id, String command) async {
      final to = '${tmp.path}/ver.odt';
      await wait(
        KitConverter(kit).convertWith(
          '$dir/capitulos/$id.odt',
          to,
          'odt',
          command: command,
          args: '',
        ),
        command,
      );
      return [
        for (final p in PendingDoc.parse(readOdtContent(to)!).doc.paras)
          '${p.style}|${aiMarkup(p.runs)}',
      ];
    }

    final was = await read('tres', reject);
    // O título não vem travado, e o capítulo diz os estilos que tem.
    final (three, _) = await call('ler_capitulo', {'capitulo': 'tres'});
    expect(three, contains('[1 · Heading 1] O sino'));
    expect(three, contains('Carta'));

    // Mover, trocar no título e o motivo, juntos.
    check(
      await call('sugerir', {
        'capitulo': 'tres',
        'mudancas': [
          {
            'paragrafo': 1,
            'antes': 'sino',
            'depois': 'sino de Boral',
            'motivo': 'o título repete o 12',
          },
          {
            'paragrafo': 3,
            'ate': 4,
            'antes': 'Curto',
            'mover_para_depois_de': 5,
            'motivo': 'a ordem “certa”; 1|2',
          },
        ],
      }),
      contains('3 parágrafos marcados'),
      failed: false,
    );
    final yes = await read('tres', accept);
    expect(yes.first, 'Heading 1|O sino de Boral');
    expect([yes[2], yes[3], yes[4]], [was[4], was[2], was[3]]);
    expect(await read('tres', reject), was);
    expect((await call('decisoes')).$1, contains('Esperando: 5'));

    // O estilo que o capítulo não tem vem do livro, com a cara dele.
    check(
      await call('sugerir', {
        'capitulo': 'dois',
        'mudancas': [
          {'depois_de': 0, 'novo': 'O sal da terra', 'estilo': 'Heading 1'},
          {'depois_de': 1, 'novo': 'Querido Kael,', 'estilo': 'Carta'},
        ],
      }),
      contains('2 parágrafos marcados'),
      failed: false,
    );
    final two = await read('dois', accept);
    expect(two.first, 'Heading 1|O sal da terra');
    expect(two.last, 'Carta|Querido Kael,');
    final styles = utf8.decode(
      readZipEntry(
        File('$dir/capitulos/dois.odt').readAsBytesSync(),
        'styles.xml',
      )!,
    );
    expect(
      RegExp('style:name="Carta"[\\s\\S]*?</style:style>').stringMatch(styles),
      contains('margin-left="3cm"'),
    );
    check(
      await call('sugerir', {
        'capitulo': 'dois',
        'mudancas': [
          {'depois_de': 0, 'novo': 'x', 'estilo': 'Inventado'},
        ],
      }),
      allOf(contains('não tem esse `estilo`'), contains('Carta')),
      failed: true,
    );

    // Na tela: o painel junta o movido, com o motivo, e a leitura não mistura
    // o que sai com o que entra.
    await workspace.openPath('$dir/capitulos/tres.odt');
    await until(() => doc.isOpen && doc.busy == null, 'o capítulo 3');
    doc.liveChanges = true;
    await until(
      () => doc.review.any((r) => r.kind == ReviewKind.move),
      'o movido',
    );
    expect({
      for (final r in doc.review) r.comment.trim(),
    }, containsAll(['o título repete o 12', 'a ordem “certa”; 1|2']));
    expect(
      doc.review,
      hasLength(2),
      reason: '${[for (final r in doc.review) (r.kind, r.removed, r.added)]}',
    );
    final (screen, _) = await call('ler_capitulo', {'capitulo': 'tres'});
    expect(screen, contains('O sino de Boral'));
    expect('Curto aqui.'.allMatches(screen), hasLength(1));

    // A pessoa aceita uma e recusa a outra, e a IA fica sabendo.
    doc.acceptReview(doc.review.firstWhere((r) => r.kind == ReviewKind.move));
    await until(() => doc.review.length == 1, 'aceitar');
    doc.rejectReview(doc.review.single);
    await until(() => doc.changes.isEmpty, 'recusar');
    final (said, _) = await call('decisoes', {'estado': 'todas'});
    expect(said, contains('- aceita: mover «Curto aqui.»'));
    expect(
      said,
      contains(
        '- recusada: trocar «O sino» por «O sino de Boral» (motivo: o título repete o 12)',
      ),
    );

    // Comentar: no trecho e no parágrafo inteiro, e o texto fica igual. Depois,
    // ainda dá para sugerir ao lado do comentário.
    expect(await wait(workspace.save(), 'salvar'), isTrue);
    final plain = await read('tres', accept);
    check(
      await call('comentar', {
        'capitulo': 'tres',
        'comentarios': [
          {
            'paragrafo': 3,
            'trecho': 'terceiro',
            'texto': 'Só estreou no dia 22.',
          },
          {'paragrafo': 6, 'texto': 'Fraco como fecho?'},
        ],
      }),
      contains('2 comentários'),
      failed: false,
    );
    expect(await read('tres', accept), plain);
    await until(() => doc.isOpen && doc.busy == null, 'a volta');
    await until(() => doc.comments.length == 2, 'os comentários');
    expect({for (final c in doc.comments) c.author}, {'IA (Teste)'});
    check(
      await call('sugerir', {
        'capitulo': 'tres',
        'mudancas': [
          {'paragrafo': 3, 'antes': 'comprido', 'depois': 'longo'},
        ],
      }),
      contains('1 parágrafo marcado'),
      failed: false,
    );
    expect(
      (await read('tres', accept))[2],
      contains('também é longo o bastante'),
    );
    expect(await read('tres', reject), plain);

    // ---------------------------------------------------- D-159 --
    // O capítulo aberto na aba, com uma sugestão e dois comentários.
    Future<void> back() =>
        until(() => doc.isOpen && doc.busy == null, 'a volta');
    Future<void> suggest(List<Object?> changes, {String? lot}) async {
      check(
        await call('sugerir', {
          'capitulo': 'tres',
          'mudancas': changes,
          'lote': ?lot,
        }),
        contains('marcado'),
        failed: false,
      );
      await back();
      // Rejeitar tudo devolve sempre o mesmo.
      expect(await read('tres', reject), plain);
    }

    // Ler os comentários, com a resposta da pessoa.
    await back();
    await until(() => doc.comments.length == 2, 'os comentários');
    final first = doc.comments.firstWhere((c) => c.text.contains('estreou'));
    doc.replyComment(first.id, 'Vou trocar a data.');
    await until(() => doc.comments.length == 3, 'a resposta');
    final (talk, _) = await call('comentarios', {'capitulo': 'tres'});
    expect(talk, contains('Comentários abertos: 2.'));
    expect(talk, contains('sobre «terceiro»: Só estreou no dia 22.'));
    expect(talk, contains(': Vou trocar a data.'));
    List<String> idsIn(String text) => [
      for (final m in RegExp(r'\bid ([0-9a-f-]+)').allMatches(text)) m[1]!,
    ];
    final [answered, alone] = idsIn(talk);

    // Retirar: o que a pessoa respondeu fica; o resto sai, e só ele.
    check(
      await call('retirar', {
        'capitulo': 'tres',
        'comentarios': [answered],
      }),
      contains('já tem resposta'),
      failed: true,
    );
    final (waits, _) = await call('decisoes', {
      'capitulo': 'tres',
      'estado': 'esperando',
    });
    final asked = idsIn(waits).single;
    check(
      await call('retirar', {
        'capitulo': 'tres',
        'sugestoes': [asked],
        'comentarios': [alone],
      }),
      contains('Pronto: 2 retirados'),
      failed: false,
    );
    await back();
    expect(await read('tres', accept), plain);
    await until(() => doc.comments.length == 2, 'o comentário retirado');
    check(
      await call('retirar', {
        'capitulo': 'tres',
        'sugestoes': [asked],
      }),
      contains('nenhuma sugestão'),
      failed: true,
    );

    // O comentário aberto segura o parágrafo; resolvido, não.
    const drop = {'paragrafo': 3, 'antes': 'O terceiro', 'apagar': true};
    check(
      await call('sugerir', {
        'capitulo': 'tres',
        'mudancas': [drop],
      }),
      contains('comentário aberto'),
      failed: true,
    );
    // Os ids do motor mudam quando o capítulo volta à tela.
    doc.toggleResolved(
      doc.comments.firstWhere((c) => c.text.contains('estreou')).id,
    );
    await until(() => doc.comments.any((c) => c.resolved), 'resolver');
    await suggest([drop]);
    expect(await read('tres', accept), hasLength(plain.length - 1));

    // Duas no mesmo parágrafo, em chamadas separadas, e um lote por assunto.
    await suggest([
      {'paragrafo': 4, 'antes': 'segundo', 'depois': 'novo', 'motivo': 'eco'},
    ], lot: 'repetições');
    await suggest([
      {'paragrafo': 4, 'antes': 'reconhecer', 'depois': 'achar'},
      {'paragrafo': 1, 'antes': 'sino', 'depois': 'sinal'},
    ], lot: 'repetições');
    // O estilo muda, e o texto não.
    await suggest([
      {
        'paragrafo': 5,
        'antes': 'O quarto',
        'estilo': 'Carta',
        'motivo': 'é carta',
      },
    ]);
    doc.liveChanges = true;
    await until(() => reviewLots(doc.review).isNotEmpty, 'o lote');
    await until(
      () => doc.review.any((r) => r.kind == ReviewKind.format),
      'o estilo: ${[for (final r in doc.review) (r.kind, r.removed, r.added)]}',
    );
    expect(
      [for (final r in doc.review) (r.kind, r.lot)],
      unorderedEquals([
        (ReviewKind.delete, ''),
        (ReviewKind.swap, 'repetições'),
        (ReviewKind.swap, 'repetições'),
        (ReviewKind.swap, 'repetições'),
        (ReviewKind.format, ''),
      ]),
    );
    final format = doc.review.firstWhere((r) => r.kind == ReviewKind.format);
    expect(format.comment, '→ Carta · é carta');

    // Duas de uma vez, e nenhuma outra sai junto.
    await suggest([
      {'paragrafo': 3, 'antes': 'aqui', 'depois': 'ali'},
      {'paragrafo': 6, 'antes': 'Querida', 'depois': 'Cara'},
    ], lot: 'fora');
    final (listed, _) = await call('decisoes', {
      'capitulo': 'tres',
      'estado': 'esperando',
    });
    check(
      await call('retirar', {
        'capitulo': 'tres',
        'sugestoes': [
          for (final l in listed.split('\n'))
            if (l.contains('(lote: fora)')) ...idsIn(l),
        ],
      }),
      contains('Pronto: 2 retirados'),
      failed: false,
    );
    await back();
    await until(() => doc.review.length == 5, 'as retiradas');

    // A pessoa aceita o lote inteiro, e o estilo; a exclusão continua lá.
    doc.decideLot('repetições', accept: true);
    await until(() => doc.review.length == 2, 'o lote aceito');
    doc.acceptReview(doc.review.firstWhere((r) => r.kind == ReviewKind.format));
    for (var i = 0; i < 100 && doc.review.length != 1; i++) {
      await tester.pump(const Duration(milliseconds: 30));
    }
    expect(
      [
        for (final r in doc.review)
          (r.kind, r.changes.length, r.removed, r.added),
      ],
      hasLength(1),
      reason: '${[for (final c in doc.changes) (c.index, c.kind, c.comment)]}',
    );
    final (now, _) = await call('decisoes', {'capitulo': 'tres'});
    expect(now, contains('Esperando: 1.'));
    expect(now, contains('- aceita: pôr no estilo Carta «O quarto'));
    final (mine, _) = await call('ler_capitulo', {'capitulo': 'tres'});
    expect(mine, contains('· Carta] O quarto'));
    expect(mine, contains('O sinal'));

    // Num lote com erros, cada um com o seu motivo.
    final (why, _) = await call('sugerir', {
      'capitulo': 'dois',
      'mudancas': [
        {'paragrafo': 2, 'antes': 'poço', 'depois': 'lago'},
        {'paragrafo': 2, 'antes': 'nada disto', 'depois': 'x'},
        {'paragrafo': 40, 'antes': 'y', 'depois': 'x'},
      ],
    });
    expect(why, contains('- a 2ª, no parágrafo 2: o `antes` não está'));
    expect(why, contains('- a 3ª, no parágrafo 40: ele não existe'));

    final (many, _) = await call('procurar', {
      'textos': ['poço', 'parágrafo'],
      'onde': 'narracao',
    });
    expect(many, contains('Por termo: «poço»'));

    // Desligar no meio: a próxima chamada já não passa.
    await wait(ai.setEnabled(false), 'desligar');
    check(await call('livro'), contains('ligue a integração'), failed: true);

    // A IA fechou: o programa sai sozinho.
    unawaited(program.stdin.close());
    expect(await wait(program.exitCode, 'sair'), 0);
    ai.dispose();
  });
}
