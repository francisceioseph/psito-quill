// As rodadas de uma revisão com a IA (D-164), com o LibreOffice de verdade, num
// livro de teste: retirar, substituir e apagar um vazio. O que se retira tem de
// deixar o capítulo como era.
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';

import 'support/ai_desk.dart';

final _id = RegExp(r'id ([0-9a-f]{6}(?:-\d+)?)');

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  Map<String, Object?> edit(
    int at,
    String was,
    String now, [
    String why = '',
  ]) => {'paragrafo': at, 'antes': was, 'depois': now, 'motivo': why};

  testWidgets('retirar, substituir e apagar um vazio', (tester) async {
    final four = [
      para('Antes dele.'),
      para('O sino tocou de novo ontem, e o gato fugiu para o mato.'),
      para('Leu ${italic('a Ensign ')}na sala e saiu.'),
      para('O fim.'),
    ];
    final d = await AiDesk.open(tester, {
      for (final id in ['tela', 'forma', 'apagado', 'troca', 'novo', 'dois'])
        id: four,
      'dela': four,
      'vazio': [para('Antes.'), para(''), para('Depois.'), para('')],
    });
    final was = d.read(d.fileOf('tela'));
    Future<void> ok(Future<({String text, bool failed})> r) async {
      final a = await r;
      expect(a.failed, isFalse, reason: a.text);
    }

    Future<String> waits(String id) async =>
        (await d.call('decisoes', {'capitulo': id})).text;
    Future<List<String>> ids(String id) async => [
      for (final m in _id.allMatches(await waits(id))) m[1]!,
    ];
    void none(String id) =>
        expect(d.xmlOf(d.fileOf(id)), isNot(contains('<text:changed-region')));

    // a. Um espaço em itálico no arquivo não vira uma sugestão vazia.
    await ok(d.suggest('forma', [edit(3, 'sala', 'cozinha')]));
    expect(await ids('forma'), hasLength(1));
    // 3. Retirar uma de itálico: volta exatamente ao que era.
    await ok(
      d.call('retirar', {'capitulo': 'forma', 'sugestoes': await ids('forma')}),
    );
    await ok(d.suggest('forma', [edit(2, 'sino', '*sino*')]));
    expect(await waits('forma'), contains('→ itálico'));
    await ok(
      d.call('retirar', {'capitulo': 'forma', 'sugestoes': await ids('forma')}),
    );
    none('forma');
    expect(d.read(d.fileOf('forma')), was);

    // 3. E uma de parágrafo apagado.
    await ok(
      d.suggest('apagado', [
        {'paragrafo': 2, 'antes': 'O sino', 'apagar': true},
      ]),
    );
    expect(d.read(d.fileOf('apagado')), hasLength(3));
    await ok(
      d.call('retirar', {
        'capitulo': 'apagado',
        'sugestoes': await ids('apagado'),
      }),
    );
    none('apagado');
    expect(d.read(d.fileOf('apagado')), was);

    // b. Cada mudança do parágrafo com o seu motivo.
    await ok(
      d.suggest('troca', [
        edit(2, 'sino', 'relógio', 'o som'),
        edit(2, 'mato', 'campo', 'o lugar'),
      ]),
    );
    var said = await waits('troca');
    expect(said, contains('«relógio» (motivo: o som)'));
    expect(said, contains('«campo» (motivo: o lugar)'));

    // 4. Sem `substituir`, é recusada e nada muda; com ele, a antiga sai, e a
    // outra do mesmo parágrafo fica como estava.
    var file = d.xmlOf(d.fileOf('troca'));
    final again = [edit(2, 'O relógio tocou', 'O alarme soou', 'melhor')];
    final no = await d.suggest('troca', again);
    expect(no.failed, isTrue);
    expect(no.text, contains('substituir'));
    expect(d.xmlOf(d.fileOf('troca')), file);
    await ok(d.suggest('troca', again, replace: true));
    said = await waits('troca');
    expect(said, isNot(contains('relógio')));
    expect(said, contains('(motivo: melhor)'));
    expect(said, contains('«campo» (motivo: o lugar)'));
    expect(
      (await d.decided('troca', accept: true))[1],
      'O alarme soou de novo ontem, e o gato fugiu para o campo.',
    );
    expect(await d.decided('troca', accept: false), was);
    // Um lote em que uma não vale não troca nada.
    file = d.xmlOf(d.fileOf('troca'));
    expect(
      (await d.suggest('troca', [
        edit(2, 'alarme', 'sinal'),
        edit(4, 'não está lá', 'x'),
      ], replace: true)).failed,
      isTrue,
    );
    expect(d.xmlOf(d.fileOf('troca')), file);
    // Pedir de volta o texto de antes é só tirar a sugestão.
    await ok(
      d.suggest('troca', [
        edit(2, 'O alarme soou', 'O sino tocou'),
      ], replace: true),
    );
    expect(await ids('troca'), hasLength(1));

    // 4. Sobre um parágrafo que ela pôs, com outro pedido no resto do capítulo.
    await ok(
      d.suggest('novo', [
        {'depois_de': 1, 'novo': 'Um novo.\nOutro novo.', 'motivo': 'ponte'},
      ]),
    );
    await ok(
      d.suggest('novo', [
        edit(2, 'Um novo', 'Um texto novo', 'mais claro'),
        edit(6, 'fim', 'final', 'eco'),
      ], replace: true),
    );
    expect(await d.decided('novo', accept: true), [
      was[0],
      'Um texto novo.',
      'Outro novo.',
      was[1],
      was[2],
      'O final.',
    ]);
    expect(await d.decided('novo', accept: false), was);

    // 4. Apagar um parágrafo com uma sugestão no meio.
    await ok(d.suggest('dois', [edit(2, 'sino', 'relógio')]));
    await ok(
      d.suggest('dois', [
        {'paragrafo': 2, 'antes': 'O relógio', 'apagar': true},
      ], replace: true),
    );
    expect(await d.decided('dois', accept: true), [was[0], was[2], was[3]]);
    expect(await d.decided('dois', accept: false), was);

    // 4. A alteração da pessoa nunca sai: a Revisão dela, na tela.
    await d.show('dela');
    d.doc.uno('.uno:TrackChanges');
    await d.until(() => d.doc.tracking, 'a Revisão');
    d.doc.kit.uno(
      '.uno:InsertText',
      '{"Text":{"type":"string","value":"Eu "}}',
    );
    await d.until(() => d.doc.modified, 'o texto dela');
    final hers = await d.suggest('dela', [
      edit(1, 'Eu Antes', 'Nós, antes'),
    ], replace: true);
    expect(hers.failed, isTrue, reason: hers.text);
    expect(d.read(d.fileOf('dela'))[0], 'Eu Antes dele.');
    await d.until(() => d.doc.isOpen && d.doc.busy == null, 'a volta');
    await d.hide();

    // 5. Apagar um vazio; um cheio, com `antes` vazio, não.
    final blank = d.read(d.fileOf('vazio'));
    expect(
      (await d.suggest('vazio', [
        {'paragrafo': 1, 'antes': '', 'apagar': true},
      ])).failed,
      isTrue,
    );
    await ok(
      d.suggest('vazio', [
        {'paragrafo': 2, 'antes': '', 'apagar': true},
      ]),
    );
    said = await waits('vazio');
    expect(said, contains('Esperando: 1. Desde que o Quill abriu, aceitas: 0'));
    expect(await d.decided('vazio', accept: true), ['Antes.', 'Depois.', '']);
    expect(await d.decided('vazio', accept: false), blank);

    // 6. Sem filtro, só as contas.
    final all = (await d.call('decisoes')).text;
    expect(all, contains('troca: 1 esperando'));
    expect(all, isNot(contains('id ')));
    await d.close();
  }, timeout: const Timeout(Duration(minutes: 3)));
}
