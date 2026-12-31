// A IA lê os comentários do livro, responde e resolve os dela (D-164), com o
// LibreOffice de verdade, num livro de teste.
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';

import 'support/ai_desk.dart';

final _id = RegExp(r'id ([0-9a-f]{6}(?:-\d+)?)');

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  Map<String, Object?> edit(int at, String was, String now) => {
    'paragrafo': at,
    'antes': was,
    'depois': now,
  };

  testWidgets('os comentários: ler, responder e resolver', (tester) async {
    final two = [
      para('Antes dele.'),
      para('O sino tocou de novo ontem.'),
      para('O fim.'),
    ];
    final d = await AiDesk.open(tester, {
      for (final id in ['a', 'b', 'apagar', 'estilo', 'mover']) id: two,
    });
    Future<void> note(String id, String quote) async {
      final r = await d.call('comentar', {
        'capitulo': id,
        'comentarios': [
          {'paragrafo': 2, 'trecho': quote, 'texto': 'Nota de $id.'},
        ],
      });
      expect(r.failed, isFalse, reason: r.text);
    }

    // Uma sugestão à espera, para ver que nada dela muda.
    expect((await d.suggest('b', [edit(3, 'fim', 'final')])).failed, isFalse);
    await note('b', 'sino');
    // O da pessoa, na tela.
    await d.hide();
    await d.show('a');
    d.doc.insertComment('Dúvida minha.');
    await d.until(() => d.doc.comments.length == 1, 'o comentário dela');

    // 1. O livro inteiro, com o que ainda não foi salvo.
    final book = (await d.call('comentarios')).text;
    expect(book, contains('Comentários abertos: 2'));
    expect(book, contains('1. [a] a'));
    expect(book, contains('2. [b] b'));
    expect(book, contains(RegExp(r', em 20\d\d-\d\d-\d\d \d\d:\d\d')));
    String idIn(String text) => _id.firstMatch(text)![1]!;
    final hers = idIn((await d.call('comentarios', {'capitulo': 'a'})).text);
    final mine = idIn((await d.call('comentarios', {'capitulo': 'b'})).text);

    // 2. Responder à pessoa, sem dizer o capítulo; resolver o dela, não.
    var r = await d.call('responder_comentario', {
      'id': hers,
      'texto': 'Sim; vi | "aqui".',
    });
    expect(r.failed, isFalse, reason: r.text);
    r = await d.call('resolver_comentario', {'id': hers});
    expect(
      r.failed,
      isTrue,
      reason: '${r.text}\n${(await d.call("comentarios")).text}',
    );
    expect(r.text, contains('só ela o resolve'));
    var said = (await d.call('comentarios', {'capitulo': 'a'})).text;
    expect(said, contains('Dúvida minha.'));
    expect(said, matches(RegExp(r'resposta de .*: Sim; vi \| "aqui"\.')));
    await d.until(() => d.doc.comments.length == 2, 'a resposta na tela');

    // O dela mesma, sim; e responder a um resolvido, não.
    final before = d.read(d.fileOf('b'));
    r = await d.call('resolver_comentario', {'id': mine});
    expect(r.failed, isFalse, reason: r.text);
    expect(d.xmlOf(d.fileOf('b')), contains('loext:resolved="true"'));
    expect(d.read(d.fileOf('b')), before);
    expect((await d.call('decisoes')).text, contains('b: 1 esperando'));
    r = await d.call('responder_comentario', {'id': mine, 'texto': 'x'});
    expect(r.text, contains('já está resolvido'));
    expect((await d.call('comentarios')).text, contains('abertos: 1'));
    said = (await d.call('comentarios', {'resolvidos': true})).text;
    expect(said, contains('· resolvido] id $mine'));

    // c. Resolvido na tela, sem salvar: não segura mais o parágrafo.
    await d.hide();
    for (final (id, change) in [
      ('apagar', {'paragrafo': 2, 'antes': 'O sino', 'apagar': true}),
      ('estilo', {'paragrafo': 2, 'antes': 'O sino', 'estilo': 'Centro'}),
      ('mover', {'paragrafo': 2, 'antes': 'O sino', 'mover_para_depois_de': 3}),
    ]) {
      await note(id, 'tocou de novo');
      expect((await d.suggest(id, [change])).text, contains('aberto'));
      await d.show(id);
      await d.until(() => d.doc.comments.isNotEmpty, 'o comentário');
      d.doc.toggleResolved(d.doc.comments.single.id);
      // Sem esperar o aviso do motor.
      expect(d.doc.modified, isTrue);
      r = await d.suggest(id, [change]);
      expect(r.failed, isFalse, reason: '$id: ${r.text}');
      await d.until(() => d.doc.isOpen && d.doc.busy == null, 'a volta');
      expect(await d.decided(id, accept: false), d.read(d.fileOf('a')));
      await d.hide();
    }
    await d.close();
  }, timeout: const Timeout(Duration(minutes: 3)));
}
