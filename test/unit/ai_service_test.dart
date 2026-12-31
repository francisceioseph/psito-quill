// A integração com IA (D-155) pelo socket de verdade, com um cliente que fala
// como o psito-quill-mcp.
import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:psito_quill/src/ai/ai_broker.dart';
import 'package:psito_quill/src/ai/ai_channel.dart';
import 'package:psito_quill/src/ai/ai_proposals.dart';
import 'package:psito_quill/src/ai/ai_service.dart';
import 'package:psito_quill/src/book/book.dart';
import 'package:psito_quill/src/book/book_io.dart';
import 'package:psito_quill/src/document/structure_apply.dart'
    show ApplyProblem;
import 'package:psito_quill/src/document/suggestions.dart' show aiMarkup;
import 'package:psito_quill_sync/packet.dart' show ProposalOutcome;
import 'package:psito_quill_book/paragraphs.dart';

import '../support/harness.dart';
import '../support/odt_stub.dart';

class _Client {
  _Client(this.socket) {
    unawaited(socket.done.then((_) {}, onError: (_) {}));
    socket.listen(
      (d) {
        _in.add(d);
        _look();
      },
      onError: (_) {},
      onDone: () {
        closed = true;
        _next?.complete(null);
        _next = null;
      },
    );
  }
  static Future<_Client> connect(String session) async => _Client(
    await Socket.connect(
      InternetAddress(
        '$session/psito-quill/ia.sock',
        type: InternetAddressType.unix,
      ),
      0,
    ),
  );

  final Socket socket;
  final _in = BytesBuilder();
  Completer<Map<String, Object?>?>? _next;
  bool closed = false;

  void _look() {
    final b = _in.toBytes();
    if (b.length < 4 || _next == null) return;
    final size = ByteData.sublistView(b).getUint32(0, Endian.little);
    if (b.length < 4 + size) return;
    _in.clear();
    final next = _next!;
    _next = null;
    next.complete(
      jsonDecode(utf8.decode(b.sublist(4, 4 + size))) as Map<String, Object?>,
    );
  }

  /// null: a conexão caiu.
  Future<Map<String, Object?>?> raw(List<int> body, {int? size}) {
    final next = _next = Completer();
    final head = ByteData(4)..setUint32(0, size ?? body.length, Endian.little);
    socket
      ..add(head.buffer.asUint8List())
      ..add(body);
    return next.future.timeout(const Duration(seconds: 5));
  }

  Future<Map<String, Object?>?> call(
    String tool, [
    Map<String, Object?> args = const {},
  ]) => raw(
    utf8.encode(
      jsonEncode({
        'programa': 'Claude',
        'ferramenta': tool,
        'argumentos': args,
      }),
    ),
  );
}

void main() {
  late Harness h;
  late AiService ai;
  late Directory session;
  late String dir;
  final more = <AiService>[];

  AiService service() {
    final s =
        AiService(
            File('${h.dir.path}/ia.json'),
            h.workspace,
            session: session,
            quiet: Duration.zero,
          )
          ..names = () => (
            before: 'Antes da IA',
            author: (p) => 'IA ($p)',
            look: (
              italic: 'itálico',
              bold: 'negrito',
              noItalic: 'sem itálico',
              noBold: 'sem negrito',
            ),
          );
    more.add(s);
    return s;
  }

  setUp(() {
    h = Harness();
    session = Directory.systemTemp.createTempSync('ia-');
    // Como a pasta da sessão de verdade: só desta conta.
    Process.runSync('chmod', ['700', session.path]);
    dir = '${h.dir.path}/b.psitobook';
    Directory('$dir/capitulos').createSync(recursive: true);
    BookNode chapter(String id, String title, List<String> text) {
      writeOdtStub('$dir/capitulos/$id.odt', text);
      return BookNode(
        id: id,
        kind: BookNodeKind.chapter,
        title: title,
        file: 'capitulos/$id.odt',
        words: 3,
      );
    }

    h.workspace.book.adopt(
      dir,
      Book(
        title: 'Terra',
        nodes: [
          chapter('c1', 'Pó', ['Um poço.', 'Dois * dois.']),
          BookNode(
            id: 'p1',
            kind: BookNodeKind.part,
            title: 'Parte I',
            children: [
              chapter('c2', 'Sal', [
                for (var i = 0; i < 1200; i++) 'Linha $i ${'x' * 60}',
              ]),
            ],
          ),
        ],
        drafts: [
          chapter('r1', 'Segredo', ['Um poço secreto.']),
        ],
      ),
    );
    ai = service();
  });
  tearDown(() async {
    for (final s in more) {
      await s.setEnabled(false);
      s.dispose();
    }
    more.clear();
    h.dispose();
    session.deleteSync(recursive: true);
  });

  String sock() => '${session.path}/psito-quill/ia.sock';
  bool there(String p) =>
      FileSystemEntity.typeSync(p, followLinks: false) !=
      FileSystemEntityType.notFound;

  Future<_Client> on({bool allow = true}) async {
    await ai.setEnabled(true, understood: true);
    expect(ai.state, AiState.on);
    if (allow) ai.setCanRead(dir, true);
    return _Client.connect(session.path);
  }

  test('Dado o Quill recém-instalado, então está desligada, sem socket, e não '
      'liga sem a pessoa ter entendido o aviso', () async {
    await ai.resume();
    expect((ai.enabled, ai.state), (false, AiState.off));
    await ai.setEnabled(true);
    expect((ai.enabled, ai.state), (false, AiState.off));
    expect(there(sock()), isFalse);
  });

  test('Dada a integração ligada, quando a desligo, então a conexão cai e o '
      'socket some; ligada, volta com o Quill, com os livros', () async {
    final c = await on();
    expect((await c.call('livro'))?['erro'], isNull);
    expect(ai.connected, isTrue);
    await ai.setEnabled(false);
    expect((ai.connected, ai.state), (false, AiState.off));
    await Future<void>.delayed(const Duration(milliseconds: 50));
    expect(c.closed, isTrue);
    expect(there(sock()), isFalse);

    await ai.setEnabled(true); // já entendeu
    await ai.setEnabled(false);
    File('${h.dir.path}/ia.json').writeAsStringSync(
      jsonEncode({
        'entendido': true,
        'ligada': true,
        'livros': [dir],
      }),
    );
    final again = service();
    await again.resume();
    expect((again.state, again.canRead(dir)), (AiState.on, true));
  });

  test('Dadas preferências estragadas, então começa desligada', () {
    for (final bad in ['{', '[]', '{"ligada":true}', '{"livros":7}']) {
      File('${h.dir.path}/ia.json').writeAsStringSync(bad);
      expect(service().enabled, isFalse);
    }
  });

  test('Dado um livro não liberado, então nenhuma resposta diz nem o título, e '
      'nada entra na lista', () async {
    final c = await on(allow: false);
    for (final (tool, args) in [
      ('livro', <String, Object?>{}),
      ('ler_capitulo', {'capitulo': 'c1'}),
      ('procurar', {'texto': 'poço'}),
      ('selecao', <String, Object?>{}),
      ('decisoes', <String, Object?>{}),
      ('livro', {'aberturas': true}),
      (
        'comentar',
        {
          'capitulo': 'c1',
          'comentarios': [
            {'paragrafo': 1, 'texto': 'x'},
          ],
        },
      ),
      (
        'sugerir',
        {
          'capitulo': 'c1',
          'mudancas': [
            {'paragrafo': 1, 'antes': 'poço', 'depois': 'mar'},
          ],
        },
      ),
    ]) {
      final r = await c.call(tool, args);
      expect(r?['erro'], 'sim', reason: tool);
      expect(r?['texto'], contains('não liberou'));
      expect(r?['texto'], isNot(contains('Terra')));
      expect(r?['texto'], isNot(contains(h.dir.path)));
    }
    expect(ai.events, isEmpty);
    // Liberado e tirado de novo: vale na hora.
    ai.setCanRead(dir, true);
    expect((await c.call('livro'))?['erro'], isNull);
    ai.setCanRead(dir, false);
    expect((await c.call('livro'))?['erro'], 'sim');
  });

  test('Dado um livro liberado, então a lista traz só o manuscrito, na ordem, '
      'sem caminhos', () async {
    final c = await on();
    final text = (await c.call('livro'))!['texto']! as String;
    expect(text, contains('Livro: Terra'));
    expect(text, matches(RegExp(r'1\. \[c1\] Pó · \d+ · rascunho')));
    expect(text, contains('Parte: Parte I\n2. [c2] Sal'));
    expect(text, isNot(contains('Segredo')));
    expect(text, isNot(contains('capitulos/')));
    expect(ai.events.single.deed, AiDeed.list);
  });

  test('Dado um capítulo, então vem com os índices; um longo vem em blocos que '
      'não perdem nem repetem um parágrafo', () async {
    final c = await on();
    final short = (await c.call('ler_capitulo', {'capitulo': 'c1'}))!;
    expect(short['texto'], contains('] Um poço.'));
    expect(short['texto'], contains(r'Dois \* dois.'));
    expect(short['texto'], isNot(contains('continua')));

    final seen = <int>[];
    var from = 1, blocks = 0;
    while (true) {
      final r = await c.call('ler_capitulo', {'capitulo': 'c2', 'desde': from});
      final text = r!['texto']! as String;
      expect(text.length, lessThan(AiBroker.blockChars + 1000));
      seen.addAll([
        for (final m in RegExp(r'Linha (\d+) ').allMatches(text))
          int.parse(m[1]!),
      ]);
      blocks++;
      final next = RegExp(r'desde=(\d+)').firstMatch(text);
      if (next == null) break;
      from = int.parse(next[1]!);
    }
    expect(blocks, greaterThan(2));
    expect(seen, List.generate(1200, (i) => i));
    // Os blocos são uma leitura só na lista.
    expect([for (final e in ai.events) e.where], ['Sal', 'Pó']);
    final past = await c.call('ler_capitulo', {'capitulo': 'c1', 'desde': 99});
    expect(past?['erro'], isNull);
  });

  test('Dado o que não foi liberado ou não existe, então é recusado', () async {
    final c = await on();
    for (final args in <Map<String, Object?>>[
      {},
      {'capitulo': 7},
      {'capitulo': 'r1'}, // um rascunho
      {'capitulo': '../../etc/passwd'},
      {'capitulo': 'c1', 'desde': 0},
      {'capitulo': 'c1', 'desde': '2'},
    ]) {
      final r = await c.call('ler_capitulo', args);
      expect(r?['erro'], 'sim', reason: '$args');
    }
    expect((await c.call('procurar', {'texto': 'x'}))?['erro'], 'sim');
    expect((await c.call('apagar_capitulo'))?['erro'], 'sim');
    expect((await c.call('selecao'))?['erro'], 'sim');
    expect((await c.call('decisoes'))?['erro'], 'sim');
  });

  test('Dado um livro com partes, então a IA pede só uma, com as aberturas, e '
      'os números dos capítulos não mudam', () async {
    final c = await on();
    for (final part in <Object>['Parte I', 'parte i', 1]) {
      final text =
          (await c.call('livro', {'parte': part}))!['texto']! as String;
      expect(text, contains('1 dos 2 capítulos'));
      expect(text, contains('2. [c2] Sal'));
      expect(text, isNot(contains('[c1]')));
    }
    final no = (await c.call('livro', {'parte': 'Parte IX'}))!;
    expect(no['erro'], 'sim');
    expect(no['texto'], contains('1. Parte I'));
    expect((await c.call('livro', {'parte': 9}))?['erro'], 'sim');
    final open = (await c.call('livro', {'aberturas': true}))!;
    expect(open['texto'], contains(' · Um poço. | Dois * dois.'));
  });

  test('Dado um capítulo que não se lê, então a busca diz qual; e ela se '
      'limita a uma parte ou a capítulos', () async {
    final c = await on();
    Future<String> find(Map<String, Object?> more) async =>
        (await c.call('procurar', {'texto': 'poço', ...more}))!['texto']!
            as String;
    expect(await find({}), contains('- [1] Um «poço».'));
    expect(await find({'parte': 1}), contains('Ocorrências: 0'));
    expect(
      await find({
        'capitulos': ['c1'],
      }),
      contains('Ocorrências: 1'),
    );
    expect(
      await find({
        'capitulos': ['r1'],
      }),
      contains('Não existe'),
    );
    File('$dir/capitulos/c2.odt').writeAsStringSync('estragado');
    expect(await find({}), contains('Não deu para ler: 2. [c2] Sal'));
  });

  test('Dado um livro só para ler, então a IA também não comenta', () async {
    final c = await on();
    Future<String> say(Object? list) async {
      final r = (await c.call('comentar', {
        'capitulo': 'c1',
        'comentarios': list,
      }))!;
      expect(r['erro'], 'sim', reason: '$list');
      return r['texto']! as String;
    }

    const good = {'paragrafo': 1, 'texto': 'Este dia ainda não chegou.'};
    expect(await say([good]), contains('deixou só ler'));
    ai.setCanSuggest(dir, true);
    expect(await say([]), contains('pede uma lista'));
    expect(await say(List.filled(51, good)), contains('pede uma lista'));
    expect(
      await say([
        good,
        {'paragrafo': 1},
      ]),
      contains('Comentário 2'),
    );
    expect(
      await say([
        {...good, 'trecho': 'mar'},
      ]),
      contains('não está nele'),
    );
    expect(h.kit.convertCommands, isEmpty);
    // Um motor que não o pôs: nada entra.
    final file = File('$dir/capitulos/c1.odt'), was = file.readAsBytesSync();
    expect(await say([good]), contains('Nada mudou'));
    expect(h.kit.convertCommands.first.$2, contains('Comentar'));
    expect(file.readAsBytesSync(), was);
  });

  test('D-159 Dado um livro não liberado, então nem os comentários saem, nem '
      'se retira; só com a leitura, só se lê', () async {
    final c = await on();
    ai.setCanRead(dir, false);
    const back = {
      'capitulo': 'c1',
      'comentarios': ['abc123'],
    };
    for (final (tool, args) in [
      ('comentarios', {'capitulo': 'c1'}),
      ('retirar', back),
      ('decisoes', {'capitulo': 'c1'}),
    ]) {
      final r = (await c.call(tool, args))!;
      expect(r['erro'], 'sim', reason: tool);
      expect(r['texto'], contains('não liberou'), reason: tool);
    }
    ai.setCanRead(dir, true);
    final r = (await c.call('comentarios', {'capitulo': 'c1'}))!;
    expect(r['erro'], isNot('sim'));
    expect(r['texto'], contains('Comentários abertos: 0'));
    expect(
      (await c.call('retirar', back))!['texto'],
      contains('deixou só ler'),
    );
    ai.setCanSuggest(dir, true);
    expect((await c.call('retirar', back))!['texto'], contains('abc123'));
    expect(
      (await c.call('retirar', {'capitulo': 'c1'}))!['texto'],
      contains('Diga os ids'),
    );
    expect(h.kit.convertCommands, isEmpty);
  });

  test(
    'D-159 a busca leva vários termos, e só nas falas ou na narração',
    () async {
      final c = await on();
      writeOdtStub('$dir/capitulos/c1.odt', [
        '— O poço secou — disse ela, junto ao poço.',
        'Um lago.',
      ]);
      Future<String> find(Map<String, Object?> args) async =>
          (await c.call('procurar', {
                ...args,
                'capitulos': ['c1'],
              }))!['texto']!
              as String;
      expect(
        await find({
          'textos': ['poço', 'lago', 'mar'],
        }),
        contains('Por termo: «poço» 2; «lago» 1; «mar» 0.'),
      );
      expect(
        await find({'texto': 'poço', 'onde': 'falas'}),
        contains('Ocorrências: 1'),
      );
      expect(
        await find({'texto': 'poço', 'onde': 'narracao'}),
        contains('Ocorrências: 1'),
      );
      expect(
        await find({'texto': 'lago', 'onde': 'falas'}),
        contains('Ocorrências: 0'),
      );
      expect(
        await find({'texto': 'x', 'onde': 'tudo'}),
        contains('de 2 a 200'),
      );
      expect(
        await find({'texto': 'poço', 'onde': 'mar'}),
        contains('`onde` pede'),
      );
    },
  );

  test(
    'D-159 Dado um lote que o motor não marca, então diz qual mudança',
    () async {
      final c = await on();
      ai.setCanSuggest(dir, true);
      final file = File('$dir/capitulos/c1.odt'), was = file.readAsBytesSync();
      final r = (await c.call('sugerir', {
        'capitulo': 'c1',
        'lote': 'artigos',
        'mudancas': [
          {'paragrafo': 1, 'antes': 'poço', 'depois': 'mar'},
          {'paragrafo': 2, 'antes': 'Dois', 'depois': 'Três'},
        ],
      }))!;
      expect(r['texto'], contains('A que falhou é a 1ª da lista'));
      expect(file.readAsBytesSync(), was);
      expect(
        (await c.call('sugerir', {
          'capitulo': 'c1',
          'lote': 'x' * 41,
          'mudancas': [
            {'paragrafo': 1, 'antes': 'poço', 'depois': 'mar'},
          ],
        }))!['texto'],
        contains('`lote`'),
      );
    },
  );

  Map<String, Object?> edit(String was, String now) => {
    'capitulo': 'c1',
    'mudancas': [
      {'paragrafo': 1, 'antes': was, 'depois': now},
    ],
  };

  test('Dado um livro só para ler, quando a IA sugere, então é recusada, e o '
      'capítulo nem é tocado', () async {
    final c = await on();
    final r = (await c.call('sugerir', edit('poço', 'mar')))!;
    expect(r['erro'], 'sim');
    expect(r['texto'], contains('deixou só ler'));
    expect(h.kit.convertCommands, isEmpty);
    expect(ai.events, isEmpty);
    // Sem ler, não há sugerir: tirar uma licença tira a outra.
    ai.setCanSuggest(dir, true);
    ai.setCanRead(dir, false);
    expect(ai.canSuggest(dir), isFalse);
    ai.setCanSuggest(dir, true);
    expect(ai.canSuggest(dir), isFalse);
  });

  test(
    'D-164 a licença de sugerir fica guardada, e só a pessoa a tira',
    () async {
      await on();
      ai.setCanSuggest(dir, true);
      // Outro Quill, como depois de uma atualização.
      final other = service();
      expect((other.canRead(dir), other.canSuggest(dir)), (true, true));
      expect(
        File('${h.dir.path}/ia.json').readAsStringSync(),
        contains('sugere'),
      );
      // Tirar a leitura, ou desligar, leva junto; e isso também fica.
      ai.setCanRead(dir, false);
      ai.setCanRead(dir, true);
      expect((ai.canSuggest(dir), service().canSuggest(dir)), (false, false));
      ai.setCanSuggest(dir, true);
      expect(service().canSuggest(dir), isTrue);
      await ai.setEnabled(false);
      await ai.setEnabled(true);
      expect((ai.canRead(dir), ai.canSuggest(dir)), (true, false));
      expect(service().canSuggest(dir), isFalse);
    },
  );

  test(
    'D-164 Dado um livro não liberado, ou só para ler, então não se responde '
    'nem se resolve um comentário',
    () async {
      final c = await on(allow: false);
      Future<String> no(String tool) async {
        final r = (await c.call(tool, {'id': 'abc123', 'texto': 'oi'}))!;
        expect(r['erro'], 'sim');
        return r['texto']! as String;
      }

      for (final tool in ['responder_comentario', 'resolver_comentario']) {
        expect(await no(tool), contains('não liberou'));
      }
      ai.setCanRead(dir, true);
      for (final tool in ['responder_comentario', 'resolver_comentario']) {
        expect(await no(tool), contains('deixou só ler'));
      }
      ai.setCanSuggest(dir, true);
      expect(await no('resolver_comentario'), contains('nenhum comentário'));
      expect(h.kit.convertCommands, isEmpty);
    },
  );

  test('D-164 procura pela formatação, com um texto ou sem', () async {
    writeOdtWithContent(
      '$dir/capitulos/c1.odt',
      '<office:document-content><office:automatic-styles>'
          '<style:style style:name="I" style:family="text"><style:text-properties fo:font-style="italic"/></style:style>'
          '<style:style style:name="B" style:family="text"><style:text-properties fo:font-weight="bold"/></style:style>'
          '</office:automatic-styles><office:body><office:text>'
          '<text:p>Leu a <text:span text:style-name="I">Ensign </text:span><text:span text:style-name="I">velha</text:span>, e a Ensign nova.</text:p>'
          '<text:p>Um <text:span text:style-name="B">não</text:span>.</text:p>'
          '</office:text></office:body></office:document-content>',
    );
    final c = await on();
    Future<String> found(Map<String, Object?> args) async =>
        (await c.call('procurar', args))!['texto']! as String;
    final all = await found({'formato': 'italico'});
    expect(all, contains('Ocorrências: 1, em 1'));
    expect(all, contains('«Ensign velha»'));
    expect(await found({'formato': 'negrito'}), contains('- [2] Um «não».'));
    expect(
      await found({'formato': 'italico', 'texto': 'ensign'}),
      contains('Ocorrências: 1,'),
    );
    expect(await found({'texto': 'ensign'}), contains('Ocorrências: 2,'));
    expect(await found({'formato': 'riscado'}), contains('`formato`'));
    expect(await found({}), contains('`texto`'));
  });

  test('Dado um pedido que não vale, então a IA sabe por quê, e nada vai ao '
      'motor', () async {
    final c = await on();
    ai.setCanSuggest(dir, true);
    Future<String> no(Object? changes, {String id = 'c1'}) async {
      final r = (await c.call('sugerir', {
        'capitulo': id,
        'mudancas': changes,
      }))!;
      expect(r['erro'], 'sim', reason: '$changes');
      expect(r['texto'], isNot(contains(h.dir.path)));
      return r['texto']! as String;
    }

    const good = {'paragrafo': 1, 'antes': 'poço', 'depois': 'mar'};
    expect(await no(null), contains('pede uma lista'));
    expect(await no([]), contains('pede uma lista'));
    expect(await no([7]), contains('Mudança 1'));
    expect(
      await no([
        good,
        {'paragrafo': 1},
      ]),
      contains('Mudança 2'),
    );
    expect(
      await no([
        {'paragrafo': '1', 'antes': 'a', 'depois': 'b'},
      ]),
      contains('número'),
    );
    expect(
      await no([
        {...good, 'apagar': true},
      ]),
      contains('um só'),
    );
    expect(
      await no([
        {'depois_de': 1},
      ]),
      contains('falta o `novo`'),
    );
    expect(
      await no([
        {...good, 'antes': 'mar'},
      ]),
      contains('No parágrafo 1'),
    );
    expect(
      await no([
        {...good, 'depois': 'poço'},
      ]),
      contains('já é o que está lá'),
    );
    expect(await no(List.filled(101, good)), contains('até 100'));
    expect(
      await no([
        {...good, 'depois': 'x' * 60001},
      ]),
      contains('texto demais'),
    );
    expect(await no([good], id: 'r1'), contains('não existe'));
    expect(await no([good], id: '../x'), contains('não existe'));
    expect(h.kit.convertCommands, isEmpty);
  });

  test('Dado um motor que não marcou o que se pediu, então a conferência '
      'segura: o capítulo e as versões ficam como estavam', () async {
    final c = await on();
    ai.setCanSuggest(dir, true);
    final file = File('$dir/capitulos/c1.odt'), was = file.readAsBytesSync();
    final r = (await c.call('sugerir', edit('poço', 'mar')))!;
    expect(r['erro'], 'sim');
    expect(r['texto'], contains('Nada mudou'));
    expect(h.kit.convertCommands.first.$2, contains('Sugerir'));
    expect(h.kit.convertAuthors.first, 'IA (Claude)');
    expect(file.readAsBytesSync(), was);
    expect(Directory('$dir/versoes').existsSync(), isFalse);
    expect([
      for (final f in Directory('$dir/capitulos').listSync())
        f.path.split('/').last,
    ], isNot(contains(startsWith('.ia-'))));
    expect(ai.events, isEmpty);
  });

  test('Dada a licença tirada no meio, então nada entra', () async {
    final c = await on();
    ai.setCanSuggest(dir, true);
    h.kit.onConvert = (source, target, _) {
      ai.setCanSuggest(dir, false);
      File(source).copySync(target);
    };
    final file = File('$dir/capitulos/c1.odt'), was = file.readAsBytesSync();
    final r = (await c.call('sugerir', edit('poço', 'mar')))!;
    expect(r['erro'], 'sim');
    expect(file.readAsBytesSync(), was);
  });

  test(
    'Dada uma busca, então diz os capítulos do manuscrito e o trecho',
    () async {
      final c = await on();
      final r = (await c.call('procurar', {'texto': 'poço'}))!;
      expect(r['texto'], contains('Ocorrências: 1, em 1 capítulos'));
      expect(r['texto'], contains('Um «poço»'));
      expect(r['texto'], isNot(contains('secreto')));
    },
  );

  test(
    'Dadas mensagens estragadas ou enormes, então só a conexão delas cai',
    () async {
      await on();
      for (final (body, size) in [
        (utf8.encode('{'), null),
        (utf8.encode('[]'), null),
        (utf8.encode('{"programa":1}'), null),
        (const <int>[1, 2, 3], 50 << 20),
      ]) {
        final c = await _Client.connect(session.path);
        expect(await c.raw(body, size: size), isNull);
      }
      final fine = await _Client.connect(session.path);
      expect((await fine.call('livro'))?['erro'], isNull);
    },
  );

  test('Dada uma mensagem aos pedaços e duas de uma vez, então responde '
      'certo', () async {
    final c = await on();
    final body = utf8.encode(
      '{"programa":"\u202eClaude\\n","ferramenta":"livro","argumentos":{}}',
    );
    final head = ByteData(4)..setUint32(0, body.length, Endian.little);
    final all = [...head.buffer.asUint8List(), ...body];
    final next = c._next = Completer();
    for (final b in all) {
      c.socket.add([b]);
      await c.socket.flush();
    }
    expect(await next.future, isNotNull);
    // O nome do programa vem de fora: sem os invisíveis nem quebras.
    expect(ai.events.first.program, 'Claude');
  });

  test('Dado outro Quill atendendo, então este não toma o lugar; dado o socket '
      'de um que caiu, toma', () async {
    await on();
    final other = service();
    await other.resume();
    expect(other.state, AiState.failed);
    expect(
      (await (await _Client.connect(session.path)).call('livro')),
      isNotNull,
    );
    await ai.setEnabled(false);

    // Um processo morto deixa o arquivo.
    await Process.run('python3', [
      '-c',
      'import socket,sys; s=socket.socket(socket.AF_UNIX); s.bind(sys.argv[1])',
      sock(),
    ]);
    expect(there(sock()), isTrue);
    await ai.setEnabled(true);
    expect(ai.state, AiState.on);
  });

  test('Dada uma pasta da sessão aberta a outros, então não liga', () async {
    await Process.run('chmod', ['755', session.path]);
    await ai.setEnabled(true, understood: true);
    expect(ai.state, AiState.failed);
    expect(there(sock()), isFalse);
  });

  test('Dadas conexões demais, então as de mais caem', () async {
    await on();
    final extra = [
      for (var i = 0; i < AiChannel.maxConnections + 2; i++)
        await _Client.connect(session.path),
    ];
    await Future<void>.delayed(const Duration(milliseconds: 100));
    expect(extra.where((c) => c.closed), hasLength(3));
  });

  test('o negrito e o itálico vão marcados, colados na palavra', () {
    expect(
      aiMarkup([
        const ParaRun('Ela '),
        const ParaRun('correu ', italic: true),
        const ParaRun('muito', bold: true, italic: true),
        const ParaRun('.\nFim', underline: true),
      ]),
      r'Ela *correu* ***muito***.\nFim',
    );
  });

  // ------------------------------------------------ o livro todo (D-165) --

  const bookTools = [
    ('estrutura', <String, Object?>{}),
    ('batidas', <String, Object?>{}),
    ('notas', <String, Object?>{}),
    ('rascunhos', <String, Object?>{}),
    ('diagnostico', <String, Object?>{}),
    ('comparar_versoes', {'capitulo': 'c1'}),
    ('propostas', <String, Object?>{}),
    ('retirar_proposta', {'id': 'p1'}),
    (
      'propor_estrutura',
      {
        'motivo': 'x',
        'passos': [
          {'acao': 'mover', 'id': 'c1', 'parte': 'p1'},
        ],
      },
    ),
    (
      'propor_batidas',
      {
        'capitulo': 'c1',
        'motivo': 'x',
        'batidas': ['b'],
      },
    ),
    ('propor_nota', {'nome': 'Zé', 'tipo': 'personagem', 'motivo': 'x'}),
  ];

  test(
    'D-165 Dado um livro não liberado, então nenhuma das ferramentas do livro '
    'todo responde, e nada é proposto',
    () async {
      final c = await on(allow: false);
      for (final (tool, args) in bookTools) {
        final r = await c.call(tool, args);
        expect(r?['erro'], 'sim', reason: tool);
        expect(r?['texto'], contains('não liberou'), reason: tool);
        expect(r?['texto'], isNot(contains('Terra')));
      }
      expect(ai.events, isEmpty);
      expect(ai.proposals.all, isEmpty);
    },
  );

  test(
    'D-165 Dado só ler o manuscrito, então a estrutura vem sem as batidas, e '
    'as fichas, os rascunhos e propor pedem as licenças deles',
    () async {
      final c = await on();
      h.workspace.book.setBeats('c1', [Beat('desce ao poço', done: true)]);
      final r = (await c.call('estrutura'))!;
      expect(r['erro'], isNull);
      expect(r['texto'], contains('Parte 1. [p1] Parte I · 1 capítulos'));
      expect(r['texto'], contains('[c1] Pó'));
      expect(r['texto'], isNot(contains('batidas 1/1')));
      expect(r['texto'], isNot(contains('Segredo')));
      for (final (tool, args) in bookTools) {
        if (const {
          'estrutura',
          'diagnostico',
          'comparar_versoes',
          'propostas',
        }.contains(tool)) {
          expect((await c.call(tool, args))?['erro'], isNull, reason: tool);
          continue;
        }
        final r = (await c.call(tool, args))!;
        expect(r['erro'], 'sim', reason: tool);
        expect(r['texto'], isNot(contains('desce')), reason: tool);
        expect(r['texto'], isNot(contains('Segredo')), reason: tool);
      }
      // Sugerir não dá as batidas, nem de carona num capítulo novo.
      ai.setCanSuggest(dir, true);
      for (final (tool, args) in [
        bookTools[9],
        bookTools[10],
        (
          'propor_estrutura',
          {
            'motivo': 'x',
            'passos': [
              {
                'acao': 'criar_capitulo',
                'titulo': 'N',
                'batidas': ['b'],
              },
            ],
          },
        ),
      ]) {
        expect((await c.call(tool, args))?['texto'], contains('batidas e as'));
      }
      expect(ai.proposals.all, isEmpty);

      ai.setCan(AiGrant.plan, dir, true);
      expect((await c.call('estrutura'))?['texto'], contains('batidas 1/1'));
      expect(
        (await c.call('batidas'))?['texto'],
        contains('[x] desce ao poço'),
      );
      expect((await c.call('rascunhos'))?['erro'], 'sim');
      ai.setCan(AiGrant.drafts, dir, true);
      expect((await c.call('rascunhos'))?['texto'], contains('[r1] Segredo'));
      final read = (await c.call('rascunhos', {'id': 'r1'}))!;
      expect(read['texto'], contains('Um poço secreto.'));
      expect(read['texto'], isNot(contains(h.dir.path)));
      // Um capítulo não se lê por aqui, nem um caminho.
      for (final id in ['c1', '../livro.json', 7]) {
        expect((await c.call('rascunhos', {'id': id}))?['erro'], 'sim');
      }
      // As licenças ficam guardadas, e tirar a leitura leva todas.
      final other = service();
      expect(AiGrant.values.every((g) => other.can(g, dir)), isTrue);
      ai.setCanRead(dir, false);
      ai.setCanRead(dir, true);
      expect(AiGrant.values.any((g) => ai.can(g, dir)), isFalse);
    },
  );

  test('D-165 Quando a IA propõe mover, então nada muda até a pessoa aceitar; '
      'ela aceita, desfaz, e a IA fica sabendo', () async {
    final c = await on();
    ai.setCanSuggest(dir, true);
    String tree() => h.workspace.book.book!.chapters.map((c) => c.id).join(' ');
    final args = {
      'motivo': 'O sal vem antes.',
      'passos': [
        {'acao': 'mover', 'id': 'p1', 'antes_de': 'c1'},
        {'acao': 'renomear', 'id': 'c1', 'titulo': 'Poeira'},
      ],
    };
    final said = (await c.call('propor_estrutura', args))!;
    expect(said['erro'], isNull, reason: '${said['texto']}');
    expect(tree(), 'c1 c2');
    final p = ai.proposals.all.single;
    expect(
      (p.state, p.program, p.why),
      (ProposalState.waiting, 'Claude', 'O sal vem antes.'),
    );
    // Outro Quill a encontra, no livro.
    expect(service().proposals.waiting, 1);

    expect(await ai.proposals.accept(p), isNull);
    expect(tree(), 'c2 c1');
    expect(h.workspace.book.book!.find('c1')!.$1.title, 'Poeira');
    expect(readBook(dir).chapters.map((c) => c.id), ['c2', 'c1']);
    expect((await c.call('propostas'))?['texto'], contains('aceita: O sal'));

    expect(ai.proposals.canUndo(p), isTrue);
    expect(await ai.proposals.undo(p), isTrue);
    expect(tree(), 'c1 c2');
    expect(h.workspace.book.book!.find('c1')!.$1.title, 'Pó');
    expect((await c.call('propostas'))?['texto'], contains('desfeita'));
    // Aceita e já com resposta: não se aceita de novo.
    expect((await ai.proposals.accept(p))?.problem, ApplyProblem.stale);
  });

  test(
    'D-165 Dado que a pessoa mexeu no livro depois, então a proposta que não '
    'vale mais não entra, e não se desfaz por cima do que ela fez',
    () async {
      final c = await on();
      ai.setCanSuggest(dir, true);
      final move = {
        'motivo': 'x',
        'passos': [
          {'acao': 'mover', 'id': 'c1', 'parte': 'p1'},
        ],
      };
      await c.call('propor_estrutura', move);
      final p = ai.proposals.all.single;
      expect(await ai.proposals.accept(p), isNull);
      h.workspace.book.move('c1', partId: 'p1', index: 0);
      expect(ai.proposals.canUndo(p), isFalse);
      expect(await ai.proposals.undo(p), isFalse);

      await c.call('propor_estrutura', {
        'motivo': 'x',
        'passos': [
          {'acao': 'renomear', 'id': 'c2', 'titulo': 'Y'},
        ],
      });
      final q = ai.proposals.all.first;
      await h.workspace.removeChapter('c2');
      final before = File('$dir/livro.json').readAsStringSync();
      expect((await ai.proposals.accept(q))?.problem, ApplyProblem.stale);
      expect(File('$dir/livro.json').readAsStringSync(), before);
      expect(q.state, ProposalState.waiting);
      ai.proposals.refuse(q);
      expect((await c.call('propostas'))?['texto'], contains('recusada'));
    },
  );

  test('D-166 Quando a resposta vem do telefone, então ela vale como a do '
      'computador, uma vez só, e só com o livro aberto', () async {
    final c = await on();
    ai.setCanSuggest(dir, true);
    Future<Proposal> propose(String title) async {
      final said = await c.call('propor_estrutura', {
        'motivo': 'x',
        'passos': [
          {'acao': 'renomear', 'id': 'c1', 'titulo': title},
        ],
      });
      expect(said?['erro'], isNull, reason: '${said?['texto']}');
      return ai.proposals.all.first;
    }

    String now() => h.workspace.book.book!.find('c1')!.$1.title;
    const done = (outcome: ProposalOutcome.done, title: '');
    final box = ai.proposals, first = await propose('Vento');
    expect(await box.answer(dir, first.id, true), done);
    expect((now(), first.state), ('Vento', ProposalState.accepted));
    // Desfeita aqui, a mesma resposta de novo não a refaz.
    expect(await box.undo(first), isTrue);
    expect(await box.answer(dir, first.id, true), done);
    expect(now(), 'Pó');

    final second = await propose('Areia');
    expect(
      (await box.answer('/outro.psitobook', second.id, true))?.outcome,
      ProposalOutcome.closed,
    );
    expect(second.state, ProposalState.waiting);
    expect(await box.answer(dir, second.id, false), done);
    expect((now(), second.state), ('Pó', ProposalState.refused));

    final third = await propose('Sal');
    await h.workspace.removeChapter('c1');
    expect(
      (await box.answer(dir, third.id, true))?.outcome,
      ProposalOutcome.stale,
    );
    expect(third.state, ProposalState.waiting);
  });

  test('D-165 Dado um plano que não vale, então a recusa diz o passo e nada '
      'espera a pessoa', () async {
    final c = await on();
    ai.setCanSuggest(dir, true);
    Map<String, Object?> cut(int at, String was) => {
      'motivo': 'x',
      'passos': [
        {
          'acao': 'partir',
          'capitulo': 'c1',
          'paragrafo': at,
          'antes': was,
          'titulo': 'N',
        },
      ],
    };
    for (final (args, why) in [
      (cut(2, 'Três'), 'não começa'),
      (cut(9, 'Dois'), 'não começa'),
      ({'motivo': 'x', 'passos': <Object?>[]}, 'passos'),
      (
        {
          'passos': [
            {'acao': 'renomear', 'id': 'c1', 'titulo': 'Z'},
          ],
        },
        '`motivo`',
      ),
      (
        {
          'motivo': 'x',
          'passos': [
            {'acao': 'renomear', 'id': 'c1', 'titulo': 'Pó'},
          ],
        },
        'ficaria igual',
      ),
      (
        {
          'motivo': 'x',
          'passos': [
            {'acao': 'para_rascunhos', 'id': 'zz'},
          ],
        },
        'Passo 1',
      ),
    ]) {
      final r = (await c.call('propor_estrutura', args))!;
      expect(r['erro'], 'sim', reason: why);
      expect(r['texto'], contains(why));
    }
    expect(ai.proposals.all, isEmpty);
    // O que vale entra, e ela mesma pode retirar.
    expect((await c.call('propor_estrutura', cut(2, 'Dois')))?['erro'], isNull);
    final id = ai.proposals.all.single.id;
    expect((await c.call('retirar_proposta', {'id': id}))?['erro'], isNull);
    expect((await c.call('retirar_proposta', {'id': id}))?['erro'], 'sim');
    expect(ai.proposals.waiting, 0);
  });

  test('D-165 As batidas propostas entram só com o aceite, e voltam', () async {
    final c = await on();
    ai
      ..setCanSuggest(dir, true)
      ..setCan(AiGrant.plan, dir, true);
    h.workspace.book.setBeats('c1', [Beat('desce', done: true)]);
    List<Beat> beats() => h.workspace.book.book!.find('c1')!.$1.beats;
    await c.call('propor_batidas', {
      'capitulo': 'c1',
      'batidas': ['sobe', 'desce'],
      'substituir': true,
      'motivo': 'x',
    });
    expect(beats(), hasLength(1));
    final p = ai.proposals.all.single;
    expect(await ai.proposals.accept(p), isNull);
    expect(
      [for (final b in beats()) (b.text, b.done)],
      [('sobe', false), ('desce', true)],
    );
    expect(await ai.proposals.undo(p), isTrue);
    expect(beats().single.text, 'desce');
  });

  test('D-165 Uma caixa de propostas estragada é uma caixa vazia', () {
    for (final bad in ['{', '[]', '{"propostas":[7,{"id":"x"}]}']) {
      File('$dir/propostas.json').writeAsStringSync(bad);
      expect(service().proposals.all, isEmpty);
    }
  });

  test('D-165 As contas e as versões não levam um caminho', () async {
    final c = await on();
    final d = (await c.call('diagnostico', {'capitulo': 'c1'}))!;
    expect(d['texto'], contains('palavras em 2 parágrafos'));
    final node = h.workspace.book.book!.find('c1')!.$1;
    final s = await h.workspace.takeSnapshot(node, name: 'antes');
    writeOdtStub('$dir/capitulos/c1.odt', ['Um mar.', 'Dois * dois.']);
    final list = (await c.call('comparar_versoes', {'capitulo': 'c1'}))!;
    expect(list['texto'], contains('antes'));
    expect(list['texto'], isNot(contains(h.dir.path)));
    final r = (await c.call('comparar_versoes', {
      'capitulo': 'c1',
      'versao': s!.file.replaceFirst('.odt', ''),
    }))!;
    expect(r['erro'], isNull);
    expect(r['texto'], contains('mar'));
    expect(
      (await c.call('comparar_versoes', {
        'capitulo': 'c1',
        'versao': '../../livro',
      }))?['erro'],
      'sim',
    );
  });
}
