// A IA muda a formatação (D-159): pôr e tirar o itálico e o negrito, com ou sem
// mudar o texto, com o LibreOffice de verdade, num livro de teste. Cada caso vai
// num capítulo só dele, duas vezes: num limpo, e num com uma sugestão e um
// comentário esperando em outros parágrafos.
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

import '../test/support/harness.dart' show FakeFileDialogs, FakeAppWindow;
import 'support/engine_memory_clipboard.dart';

/// O que o parágrafo é, o trecho pedido e o que ele passa a ser. [only]: só a
/// formatação muda.
typedef _Case = ({String name, String para, String was, String now, bool only});

const _cases = <_Case>[
  // Só texto: separa a formatação das outras causas.
  (
    name: 'só texto',
    para: 'Ele guardou a revista na gaveta.',
    was: 'gaveta',
    now: 'caixa',
    only: false,
  ),
  (
    name: 'aspas viram itálico',
    para: 'O rádio tocava “Take Me Out” de novo.',
    was: '“Take Me Out”',
    now: '*Take Me Out*',
    only: false,
  ),
  (
    name: 'aspas viram itálico, com outro itálico antes',
    para: 'Depois da *Ensign*, pôs “Read My Mind” para tocar.',
    was: '“Read My Mind”',
    now: '*Read My Mind*',
    only: false,
  ),
  (
    name: 'itálico no fim',
    para: 'Ele guardou a capa da Ensign',
    was: 'capa da Ensign',
    now: 'capa da *Ensign*',
    only: true,
  ),
  (
    name: 'itálico no meio',
    para: 'Ele guardou a capa da Ensign na gaveta.',
    was: 'capa da Ensign',
    now: 'capa da *Ensign*',
    only: true,
  ),
  (
    name: 'itálico no começo',
    para: 'Ensign era o nome da revista.',
    was: 'Ensign era',
    now: '*Ensign* era',
    only: true,
  ),
  (
    name: 'itálico no parágrafo inteiro',
    para: 'Você não imagina o quanto.',
    was: 'Você não imagina o quanto.',
    now: '*Você não imagina o quanto.*',
    only: true,
  ),
  (
    name: 'itálico no resto de um que já tem itálico',
    para: 'Você *não* imagina o quanto.',
    was: 'Você *não* imagina o quanto.',
    now: '*Você não imagina o quanto.*',
    only: true,
  ),
  (
    name: 'tirar o itálico',
    para: 'Leu a *Ensign* e a *Life* na sala.',
    was: '*Ensign*',
    now: 'Ensign',
    only: true,
  ),
  (
    name: 'tirar o itálico do parágrafo inteiro',
    para: '*Você não imagina o quanto.*',
    was: '*Você não imagina o quanto.*',
    now: 'Você não imagina o quanto.',
    only: true,
  ),
  (
    name: 'tirar o itálico de parte do trecho',
    para: 'Leu *a revista Ensign inteira* na sala.',
    was: '*a revista Ensign inteira*',
    now: '*a revista* Ensign *inteira*',
    only: true,
  ),
  (
    name: 'negrito no meio',
    para: 'Ele disse nunca mais e saiu.',
    was: 'nunca mais',
    now: '**nunca mais**',
    only: true,
  ),
  (
    name: 'tirar o negrito',
    para: 'Ele disse **nunca mais** e saiu.',
    was: '**nunca mais**',
    now: 'nunca mais',
    only: true,
  ),
  (
    name: 'itálico vira negrito',
    para: 'Ele disse *nunca mais* e saiu.',
    was: '*nunca mais*',
    now: '**nunca mais**',
    only: true,
  ),
  (
    name: 'itálico e texto juntos',
    para: 'Ele guardou a capa da Ensign na gaveta.',
    was: 'a capa da Ensign',
    now: 'uma edição da *Ensign*',
    only: false,
  ),
  (
    name: 'tirar o itálico e mudar o texto',
    para: 'Leu a *Ensign velha* na sala.',
    was: '*Ensign velha*',
    now: 'revista nova',
    only: false,
  ),
];

String _xmlOf(String markup) {
  final out = StringBuffer();
  for (final m in RegExp(
    r'\*\*([^*]+)\*\*|\*([^*]+)\*|([^*]+)',
  ).allMatches(markup)) {
    final style = m[1] != null
        ? 'B'
        : m[2] != null
        ? 'I'
        : null;
    final text = m[1] ?? m[2] ?? m[3]!;
    out.write(
      style == null
          ? text
          : '<text:span text:style-name="$style">$text</text:span>',
    );
  }
  return out.toString();
}

/// "@Estilo|texto", ou só o texto.
String _paragraph(String p) {
  final m = RegExp(r'^@(\w+)\|').firstMatch(p);
  return m == null
      ? '<text:p>${_xmlOf(p)}</text:p>'
      : '<text:p text:style-name="${m[1]}">${_xmlOf(p.substring(m.end))}</text:p>';
}

String _fodt(List<String> paragraphs) =>
    '<?xml version="1.0" encoding="UTF-8"?>\n'
    '<office:document xmlns:office="urn:oasis:names:tc:opendocument:xmlns:office:1.0" '
    'xmlns:style="urn:oasis:names:tc:opendocument:xmlns:style:1.0" '
    'xmlns:fo="urn:oasis:names:tc:opendocument:xmlns:xsl-fo-compatible:1.0" '
    'xmlns:text="urn:oasis:names:tc:opendocument:xmlns:text:1.0" '
    'office:version="1.3" office:mimetype="application/vnd.oasis.opendocument.text">'
    '<office:styles><style:style style:name="Centro" style:family="paragraph"><style:paragraph-properties fo:text-align="center"/></style:style></office:styles><office:automatic-styles>'
    '<style:style style:name="I" style:family="text"><style:text-properties fo:font-style="italic"/></style:style>'
    '<style:style style:name="B" style:family="text"><style:text-properties fo:font-weight="bold"/></style:style>'
    '</office:automatic-styles><office:body><office:text>'
    '${[for (final p in paragraphs) _paragraph(p)].join()}'
    '</office:text></office:body></office:document>\n';

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('A IA muda a formatação', (tester) async {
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
      quiet: Duration.zero,
    );
    Future<void> until(bool Function() test, String what) async {
      final end = DateTime.now().add(const Duration(seconds: 20));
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

    // Um arquivo com todos os casos, um por parágrafo, copiado para cada um.
    final dir = '${tmp.path}/Livro.psitobook';
    createBookDir(dir);
    final all = [
      'O primeiro parágrafo fica quieto.',
      for (final c in _cases) c.para,
      'O penúltimo tem uma troca à espera.',
      'O último tem um comentário.',
    ];
    final source = File('${tmp.path}/todos.fodt')
      ..writeAsStringSync(_fodt(all));
    // O arquivo segue o título quando a aba fecha: quem sabe dele é o livro.
    String fileOf(String id) {
      final node = workspace.book.book?.chapters
          .where((c) => c.id == id)
          .firstOrNull;
      return node == null
          ? '$dir/capitulos/$id.odt'
          : workspace.book.pathOf(node)!;
    }

    final clean = fileOf('limpo');
    await wait(KitConverter(kit).convert(source.path, clean, 'odt'), 'criar');
    final ids = [
      'limpo',
      'pendente',
      'acima',
      for (var i = 0; i < _cases.length; i++) ...['a$i', 'b$i', 'c$i', 'd$i'],
    ];
    for (final id in ids.skip(1)) {
      File(clean).copySync(fileOf(id));
    }
    workspace.book.adopt(
      dir,
      Book(
        title: 'Teste',
        nodes: [
          for (final id in ids)
            BookNode(
              id: id,
              kind: BookNodeKind.chapter,
              title: id,
              file: 'capitulos/$id.odt',
            ),
        ],
      ),
    );
    await workspace.openPath(clean);
    await until(() => doc.isOpen && doc.busy == null, 'o capítulo');
    await wait(ai.setEnabled(true, understood: true), 'ligar');
    ai
      ..setCanRead(dir, true)
      ..setCanSuggest(dir, true);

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
    var n = 0;

    /// null: deu certo; senão, o que a IA leu.
    Future<String?> call(String tool, Map<String, Object?> args) async {
      final id = ++n;
      program.stdin.writeln(
        jsonEncode({
          'jsonrpc': '2.0',
          'id': id,
          'method': 'tools/call',
          'params': {'name': tool, 'arguments': args},
        }),
      );
      await until(() => lines.any((l) => l['id'] == id), tool);
      final r = lines.firstWhere((l) => l['id'] == id)['result']! as Map;
      return r['isError'] as bool
          ? ((r['content'] as List).first as Map)['text'] as String
          : null;
    }

    Future<String?> suggest(String id, int para, String was, String now) =>
        call('sugerir', {
          'capitulo': id,
          'mudancas': [
            {
              'paragrafo': para,
              'antes': was,
              'depois': now,
              'motivo': 'um motivo',
            },
          ],
        });

    List<String> textOf(String path) => [
      for (final p in PendingDoc.parse(readOdtContent(path)!).doc.paras)
        aiMarkup(p.runs),
    ];
    Future<List<String>> decided(String path, {required bool accept}) async {
      final to = '${tmp.path}/ver.odt';
      final command = '.uno:${accept ? 'Accept' : 'Reject'}AllTrackedChanges';
      final ok = await wait(
        KitConverter(kit)
            .convertWith(path, to, 'odt', command: command, args: ''),
        command,
      );
      expect(ok, isTrue);
      return textOf(to);
    }

    // As pendências, em outros parágrafos. Comentar com uma troca à espera
    // também tem de dar certo.
    final bad = <String>[];
    void say(String what, String? why) {
      // ignore: avoid_print
      print(why == null ? 'PASSOU $what' : 'FALHOU $what: $why');
      if (why != null) bad.add('$what: $why');
    }

    final last = all.length;
    Future<String?> swap() => suggest('pendente', last - 1, 'troca', 'mudança');
    Future<String?> note() => call('comentar', {
      'capitulo': 'pendente',
      'comentarios': [
        {'paragrafo': last, 'trecho': 'comentário', 'texto': 'Uma nota.'},
      ],
    });
    expect(await swap(), isNull);
    final noted = await note();
    say('comentar com uma troca à espera em outro parágrafo', noted);
    if (noted != null) {
      File(clean).copySync(fileOf('pendente'));
      expect(await note(), isNull);
      expect(await swap(), isNull);
    }
    // As mesmas pendências, acima.
    expect(
      await call('comentar', {
        'capitulo': 'acima',
        'comentarios': [
          {'paragrafo': 1, 'trecho': 'fica quieto', 'texto': 'Uma nota.'},
        ],
      }),
      isNull,
    );
    expect(await suggest('acima', 1, 'primeiro', 'primeirinho'), isNull);
    for (var i = 0; i < _cases.length; i++) {
      File(fileOf('pendente')).copySync(fileOf('b$i'));
      File(fileOf('acima')).copySync(fileOf('c$i'));
      File(fileOf('acima')).copySync(fileOf('d$i'));
    }

    for (final (label, prefix, from) in [
      ('limpo', 'a', fileOf('limpo')),
      ('pendência abaixo', 'b', fileOf('pendente')),
      ('pendência acima', 'c', fileOf('acima')),
      ('pendência acima, aberto na aba', 'd', fileOf('acima')),
    ]) {
      final yes = await decided(from, accept: true);
      final no = await decided(from, accept: false);
      for (final (i, c) in _cases.indexed) {
        final id = '$prefix$i', path = fileOf(id);
        // Os casos do Francisco e o de controle.
        final tab = prefix == 'd';
        if (tab && i > 6) break;
        if (tab) {
          await workspace.openPath(path);
          await until(
            () => doc.path == path && doc.isOpen && doc.busy == null,
            'abrir $id',
          );
        }
        var why = await suggest(id, i + 2, c.was, c.now);
        if (why == null) {
          final wanted = [...yes]..[i + 1] = c.para.replaceFirst(c.was, c.now);
          final got = await decided(path, accept: true);
          final back = await decided(path, accept: false);
          if (got.join('\n') != wanted.join('\n')) {
            why = 'aceita, deu «${got[i + 1]}»';
          } else if (back.join('\n') != no.join('\n')) {
            why = 'recusada, deu «${back[i + 1]}»';
          }
        }
        say('[$label] ${c.name}', why);
        if (tab) await wait(workspace.closeTab(doc.currentTab!), 'fechar');
      }
    }
    expect(bad, isEmpty);

    // Os outros erros do uso real, num capítulo com parágrafos de outra cara.
    final mixed = File('${tmp.path}/misto.fodt')
      ..writeAsStringSync(
        _fodt([
          'Antes.',
          '@Centro|O do meio, de outro estilo.',
          'Depois.',
          'Um para o comentário.',
          'O fim.',
        ]),
      );
    Future<String> fresh(String id) async {
      final path = fileOf(id);
      await wait(KitConverter(kit).convert(mixed.path, path, 'odt'), 'criar');
      return path;
    }

    // 8. Apagar entre vizinhos de outro estilo.
    var path = await fresh('a0');
    List<String> styled(String path) => [
      for (final p in PendingDoc.parse(readOdtContent(path)!).doc.paras)
        '${p.style}|${aiMarkup(p.runs)}',
    ];
    final base = styled(path);
    expect(base[1], startsWith('Centro|'));
    Future<List<String>> after(String path, {required bool accept}) async {
      await decided(path, accept: accept);
      return styled('${tmp.path}/ver.odt');
    }

    Future<String?> drop(String id, int para, String was) => call('sugerir', {
      'capitulo': id,
      'mudancas': [
        {'paragrafo': para, 'antes': was, 'apagar': true},
      ],
    });
    var error = await drop('a0', 2, 'O do meio');
    if (error == null) {
      expect(await after(path, accept: true), [...base]..removeAt(1));
      expect(await after(path, accept: false), base);
    }
    say('8. apagar entre dois de outro estilo', error);

    // 9. O título no começo não deixa o seguinte por aceitar, e ele continua
    // livre.
    path = await fresh('a1');
    expect(
      await call('sugerir', {
        'capitulo': 'a1',
        'mudancas': [
          {'depois_de': 0, 'novo': 'Um título', 'estilo': 'Centro'},
        ],
      }),
      isNull,
    );
    final waits = PendingDoc.parse(readOdtContent(path)!).pending;
    say(
      '9. só o título posto fica por aceitar',
      waits.indexOf(true) == 0 && waits.lastIndexOf(true) == 0
          ? null
          : '$waits',
    );
    error = await suggest('a1', 2, 'Antes', 'Depois');
    if (error == null) {
      expect((await after(path, accept: true)).take(2), [
        'Centro|Um título',
        base[0].replaceFirst('Antes', 'Depois'),
      ]);
      expect(await after(path, accept: false), base);
    }
    say('9. e o parágrafo de baixo aceita uma troca', error);

    // 6. O comentário resolvido não segura; o aberto segura só o apagar.
    path = await fresh('a2');
    expect(
      await call('comentar', {
        'capitulo': 'a2',
        'comentarios': [
          {'paragrafo': 4, 'trecho': 'para o', 'texto': 'Uma nota.'},
        ],
      }),
      isNull,
    );
    say(
      '6. o comentário aberto segura o apagar',
      (await drop('a2', 4, 'Um para'))?.contains('comentário aberto') ?? false
          ? null
          : 'não segurou',
    );
    await workspace.openPath(path);
    await until(
      () => doc.path == path && doc.busy == null && doc.comments.isNotEmpty,
      'o comentário',
    );
    doc.toggleResolved(doc.comments.single.id);
    await until(() => doc.comments.single.resolved, 'resolver');
    say(
      '6. resolvido, troca-se o trecho dele',
      await suggest('a2', 4, 'para o', 'com o'),
    );
    await until(() => doc.isOpen && doc.busy == null, 'a volta');
    expect(await after(path, accept: false), base);
    await wait(workspace.closeTab(doc.currentTab!), 'fechar');
    expect(bad, isEmpty);

    // Na tela: um cartão "Formatação" por caso; aceitar um, recusar o outro,
    // salvar, fechar e reabrir.
    for (final (i, c) in _cases.indexed) {
      if (!c.only) continue;
      final id = 'b$i';
      for (final accept in [true, false]) {
        final path = fileOf(id), copy = File(path).readAsBytesSync();
        await workspace.openPath(path);
        await until(
          () => doc.path == path && doc.isOpen && doc.busy == null,
          'abrir $id',
        );
        doc.liveChanges = true;
        await until(
          () =>
              doc.review.any((r) => r.kind == ReviewKind.format) &&
              doc.review.where((r) => r.kind != ReviewKind.format).length == 1,
          'o cartão de "${c.name}": '
          '${[for (final r in doc.review) (r.kind, r.removed, r.added)]}',
        );
        // Um cartão por trecho mudado, e cada um diz o que muda.
        for (final card in doc.review.where(
          (r) => r.kind == ReviewKind.format,
        )) {
          expect(
            card.comment,
            matches(RegExp(r'^→ .*(itálico|negrito).* · um motivo$')),
            reason: c.name,
          );
          accept ? doc.acceptReview(card) : doc.rejectReview(card);
        }
        await until(() => doc.review.length == 1, 'decidir "${c.name}"');
        // A outra continua à espera.
        expect(doc.review.single.kind, ReviewKind.swap, reason: c.name);
        expect(await wait(workspace.save(), 'salvar'), isTrue);
        await wait(workspace.closeTab(doc.currentTab!), 'fechar');
        final now = accept ? c.para.replaceFirst(c.was, c.now) : c.para;
        final saved = fileOf(id);
        expect(textOf(saved)[i + 1], now, reason: '${c.name}: no arquivo');
        // Reaberto pelo motor e gravado de novo.
        expect(
          (await decided(saved, accept: true))[i + 1],
          now,
          reason: '${c.name}: reaberto',
        );
        // ignore: avoid_print
        print(
          'PASSOU [na tela, ${accept ? 'aceito' : 'recusado'}, salvo e '
          'reaberto] ${c.name}',
        );
        File(saved).writeAsBytesSync(copy);
      }
    }

    await wait(ai.setEnabled(false), 'desligar');
    unawaited(program.stdin.close());
    expect(await wait(program.exitCode, 'sair'), 0);
    ai.dispose();
  });
}
