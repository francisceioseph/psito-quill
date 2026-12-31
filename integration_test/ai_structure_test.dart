// Partir, fundir e completar uma ficha com o LibreOffice de verdade (D-165): o
// texto, a formatação, a nota de rodapé e os comentários vão inteiros, e o
// desfazer devolve os arquivos de antes.
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:psito_quill/src/ai/ai_broker.dart' show AiGrant;
import 'package:psito_quill/src/ai/ai_proposals.dart';
import 'package:psito_quill/src/book/book.dart';
import 'package:psito_quill/src/document/structure_apply.dart';
import 'package:psito_quill_book/comments.dart';
import 'package:psito_quill_book/paragraphs.dart';
import 'package:psito_quill_sync/packet.dart' show ProposalOutcome;

import 'support/ai_desk.dart';

const _foot =
    '<text:note text:id="f1" text:note-class="footnote"><text:note-citation>1'
    '</text:note-citation><text:note-body><text:p>Rodapé.</text:p>'
    '</text:note-body></text:note>';
String _comment(String name) =>
    '<office:annotation office:name="$name" '
    'xmlns:dc="http://purl.org/dc/elements/1.1/"><dc:creator>Ana</dc:creator>'
    '<dc:date>2026-01-01T10:00:00</dc:date><text:p>Dúvida $name.</text:p>'
    '</office:annotation>';

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('D-165 a IA propõe partir, fundir, mandar para os rascunhos e '
      'completar uma ficha; a pessoa aceita e desfaz', (tester) async {
    final d = await AiDesk.open(tester, {
      'um': [
        '<text:h text:outline-level="1">Um</text:h>',
        para('Era ${italic('noite')}.${_comment('a')}'),
        para('Veio o dia$_foot.'),
        '<text:p text:style-name="Centro">Centrado.${_comment('b')}</text:p>',
        para('Fim ${italic('mesmo')}'),
      ],
      'dois': [
        // Ao entrar em outro arquivo, o motor estica este até o fim.
        para(
          '${_comment('c')}Outro começo.<office:annotation-end office:name="c"/>',
        ),
        para('E ${italic('acaba')}.'),
      ],
      'tres': [para('Sobra.')],
      'quatro': [para('Fica.'), para('Escrito agora.')],
    });
    d.ai
      ..setCan(AiGrant.plan, d.dir, true)
      ..setCan(AiGrant.drafts, d.dir, true);
    final books = d.workspace.book;
    ParaDoc paras(String id) => readParagraphs(d.fileOf(id))!;
    String text(String id) => paras(id).paras.map((p) => p.text).join('|');
    int comments(String id) =>
        '<office:annotation '.allMatches(d.xmlOf(d.fileOf(id))).length;
    final was = {
      for (final id in ['um', 'dois', 'tres']) id: readApart(d.fileOf(id))!,
    };
    final bytes = {
      for (final id in ['um', 'dois', 'tres'])
        id: File(d.fileOf(id)).readAsBytesSync(),
    };

    final said = await d.call('propor_estrutura', {
      'motivo': 'O ritmo pede.',
      'passos': [
        {
          'acao': 'partir',
          'capitulo': 'um',
          'paragrafo': 3,
          'antes': 'Veio o dia',
          'titulo': 'Um e meio',
          'ref': 'meio',
        },
        {'acao': 'fundir', 'capitulo': 'meio', 'com': 'dois'},
        {'acao': 'para_rascunhos', 'id': 'tres'},
        {'acao': 'criar_capitulo', 'titulo': 'Novo', 'depois_de': 'quatro'},
      ],
    });
    expect(said.failed, isFalse, reason: said.text);
    expect(text('um'), contains('Veio'), reason: 'nada mudou ainda');

    // O "um" está na tela, aberto.
    final box = d.ai.proposals, p = box.all.single;
    final no = await d.wait(box.accept(p), 'aceitar');
    expect(no, isNull, reason: '$no');
    final ids = [for (final c in books.book!.chapters) c.id];
    expect(ids.length, 4);
    expect((ids[0], ids[2]), ('um', 'quatro'));
    final half = ids[1];
    expect(text('um'), 'Um|Era noite.');
    expect(text(half), startsWith('Veio o dia'));
    expect(text(half), endsWith('Centrado.|Fim mesmo|Outro começo.|E acaba.'));
    expect((comments('um'), comments(half)), (1, 2));
    // Parágrafo por parágrafo, com toda a formatação.
    final joined = readApart(d.fileOf(half))!;
    expect(joined.text.signatures, [
      ...was['um']!.text.signatures.skip(2),
      ...was['dois']!.text.signatures,
    ]);
    expect(
      [for (final t in joined.threads) (t.root.key, t.root.quote)],
      [
        for (final t in [
          ...was['um']!.threads.skip(1),
          ...was['dois']!.threads,
        ])
          (t.root.key, t.root.quote),
      ],
    );
    expect(d.xmlOf(d.fileOf(half)), contains('Rodapé.'));
    expect(books.book!.drafts.single.id, 'tres');
    expect(
      File('${d.dir}/${books.book!.drafts.single.file}').existsSync(),
      isTrue,
    );
    expect(
      Directory('${d.dir}/capitulos').listSync().where(
        (f) =>
            f.uri.pathSegments.last.startsWith('.plano') ||
            f.uri.pathSegments.last.startsWith('.antes'),
      ),
      isEmpty,
    );
    await d.until(() => d.doc.busy == null, 'reabrir o da tela');

    expect(box.canUndo(p), isTrue);
    expect(await d.wait(box.undo(p), 'desfazer'), isTrue);
    expect(
      [for (final c in books.book!.chapters) c.id],
      ['um', 'dois', 'tres', 'quatro'],
    );
    for (final MapEntry(key: id, value: b) in bytes.entries) {
      expect(File(d.fileOf(id)).readAsBytesSync(), b, reason: id);
    }

    // Com uma sugestão que espera, partir é recusado, e aceitar também.
    final cut = {
      'motivo': 'x',
      'passos': [
        {
          'acao': 'partir',
          'capitulo': 'dois',
          'paragrafo': 2,
          'antes': 'E *acaba*',
          'titulo': 'Resto',
        },
      ],
    };
    expect((await d.call('propor_estrutura', cut)).failed, isFalse);
    final late_ = box.all.first;
    final s = await d.suggest('dois', [
      {'paragrafo': 1, 'antes': 'Outro', 'depois': 'Novo'},
    ]);
    expect(s.failed, isFalse, reason: s.text);
    expect((await d.call('propor_estrutura', cut)).text, contains('Revisão'));
    final refused = await d.wait(box.accept(late_), 'recusar');
    expect(refused?.problem, ApplyProblem.tracked);
    expect(late_.state, ProposalState.waiting);
    box.refuse(late_);

    // Pelo telefone (D-166): a aba da tela tem texto por salvar, ninguém
    // pergunta nada, e o texto entra antes de o capítulo se partir.
    d.workspace.onUnsaved = () async => fail('perguntou no computador');
    d.workspace.openChapter(books.book!.find('quatro')!.$1);
    await d.until(
      () =>
          d.doc.isOpen &&
          d.doc.busy == null &&
          d.doc.path == d.fileOf('quatro'),
      'abrir o quatro',
    );
    d.doc.uno('.uno:GoToEndOfDoc');
    d.doc.uno(
      '.uno:InsertText',
      '{"Text":{"type":"string","value":" Sem salvar."}}',
    );
    await d.until(() => d.doc.tabModified(d.doc.currentTab!), 'modificado');
    final far = await d.call('propor_estrutura', {
      'motivo': 'x',
      'passos': [
        {
          'acao': 'partir',
          'capitulo': 'quatro',
          'paragrafo': 2,
          'antes': 'Escrito agora.',
          'titulo': 'Cinco',
        },
      ],
    });
    expect(far.failed, isFalse, reason: far.text);
    final away = await d.wait(
      box.answer(d.dir, box.all.first.id, true),
      'aceitar pelo telefone',
    );
    expect(away?.outcome, ProposalOutcome.done, reason: '$away');
    expect(text('quatro'), 'Fica.');
    expect(text(books.book!.chapters.last.id), 'Escrito agora. Sem salvar.');
    await d.until(() => d.doc.busy == null, 'reabrir o quatro');

    // Uma ficha nova, e depois mais texto nela.
    final fresh = await d.call('propor_nota', {
      'nome': 'Zé',
      'tipo': 'personagem',
      'texto': 'Mora perto de [[quatro]].\n\n- Teme o escuro',
      'motivo': 'Falta a ficha dele.',
    });
    expect(fresh.failed, isFalse, reason: fresh.text);
    expect(await d.wait(box.accept(box.all.first), 'a ficha'), isNull);
    final BookNote note = books.book!.notes.single;
    String body() =>
        readParagraphs('${d.dir}/${note.file}')!.paras
            .map((p) => p.text)
            .join('|');
    expect(body(), 'Zé|Mora perto de quatro.|Teme o escuro');
    final more = await d.call('propor_nota', {
      'nota': note.id,
      'texto': 'Tem **medo**.',
      'apelidos': ['José'],
      'motivo': 'O capítulo 2 diz.',
    });
    expect(more.failed, isFalse, reason: more.text);
    final q = box.all.first;
    final went = await d.wait(box.accept(q), 'completar');
    expect(went, isNull, reason: '$went');
    expect(body(), endsWith('Teme o escuro|Tem medo.'));
    expect(books.noteById(note.id)!.aliases, ['José']);
    expect((await d.call('notas', {'nota': note.id})).text, contains('medo'));
    expect(await d.wait(box.undo(q), 'desfazer a ficha'), isTrue);
    expect(body(), endsWith('Teme o escuro'));
    expect(books.noteById(note.id)!.aliases, isEmpty);

    await d.close();
  }, timeout: const Timeout(Duration(minutes: 3)));
}
