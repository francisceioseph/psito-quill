// As telas do app com o livro do estudo de uso (docs/BOLSO-UX.md), em
// build/telas/, para comparar com o quadro dele. Só quando pedido:
// flutter test --run-skipped --tags telas
@Tags(['telas'])
library;

import 'dart:io';
import 'dart:ui' as ui;

import 'package:bolso/src/desk.dart';
import 'package:bolso/src/library.dart';
import 'package:bolso/src/sync.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:psito_quill_book/book.dart';
import 'package:psito_quill_book/book_io.dart';
import 'package:psito_quill_book/proposals.dart';
import 'package:psito_quill_sync/packet.dart' show DocVersion;

import '../../../test/support/odt_stub.dart';
import '../../../test/support/tracked.dart';
import 'support.dart';

const _folder = 'Terra.psitobook';
const _out = String.fromEnvironment('saida', defaultValue: 'build/telas');

String _p(String style, String body) =>
    '<text:p text:style-name="$style">$body</text:p>';

const _paras = [
  'Ana desceu a ladeira devagar, com a <text:span text:style-name="I">corda'
      '</text:span> no ombro e a poeira já na garganta. O poço ficava depois '
      'da última casa, onde ninguém mais passava desde a seca.',
  '— Você não precisa ir sozinha — disse Teo.',
  'Ela <text:span text:style-name="B">não respondeu</text:span>. Olhou para o '
      'céu, contou as aves e seguiu.',
  'A corda era curta. Teo sabia disso desde a véspera e não disse nada, '
      'porque dizer era admitir que tinha medido o poço sem ela.',
  'Lá embaixo, uma luz se mexeu.',
];

String _note(String at, String who, String text, int n) =>
    '<office:annotation office:name="n$n"><dc:creator>$who</dc:creator>'
    '<dc:date>$at</dc:date><text:p>$text</text:p></office:annotation>';

final _talked = _text
    .replaceFirst(
      'não respondeu</text:span>',
      '${_note('2026-12-26T09:10:00', 'Bia', 'Ela não respondeu mesmo? Na '
              'cena do poço ela responde baixinho.', 1)}não respondeu'
          '<office:annotation-end office:name="n1"/></text:span>',
    )
    .replaceFirst(
      'uma luz',
      '${_note('2026-12-26T09:12:00', 'Bia', 'Que cor?', 2)}uma luz'
          '<office:annotation-end office:name="n2"/>',
    );

/// O capítulo com a Revisão: o do desenho (D-161).
String get _reviewed {
  final t = Tracked();
  final body = [
    '<text:h text:style-name="T" text:outline-level="1">Noite de vento</text:h>',
    _p(
      'C',
      'Ana desceu a ladeira devagar, com a corda no ombro. O poço ficava '
          '${t.del('lá ', why: '[repetições] Dois “lá” na mesma linha.')}depois '
          'da última casa, onde ninguém mais passava desde a seca.',
    ),
    _p('C', '— Você não precisa ir sozinha — disse Teo.'),
    _p(
      'C',
      'Ela não respondeu. Olhou para o céu, contou as aves'
          '${t.ins(' e seguiu', why: 'Fecha o gesto.')}.',
    ),
    _p(
      'C',
      '${_note('2026-12-26T09:10:00', 'Bia', 'Quanto? Dizer o tamanho aqui '
              'prepara a queda.', 1)}A corda era curta'
          '<office:annotation-end office:name="n1"/>. Teo sabia disso desde a '
          'véspera e não disse '
          '${t.del('absolutamente ', why: '[repetições] Sobra.')}nada.',
    ),
    _p(
      'C',
      'Lá embaixo, ${t.del('uma luz', why: 'Mais claro, e mais dela.')}'
          '${t.ins('um clarão', why: 'Mais claro, e mais dela.')} se mexeu.',
    ),
    for (final p in _paras) _p('C', p),
  ].join();
  return _text.replaceFirst(
    RegExp('<office:text>.*</office:text>'),
    '<office:text>${t.around(body)}</office:text>',
  );
}

class _Desk implements Desk {
  _Desk(this.old);
  final Uint8List old;
  @override
  bool can(String what) => true;
  @override
  Future<List<DocVersion>> versions(String folder, String doc) async => [
    (file: 'a', at: DateTime(2026, 12, 26, 23, 10), name: '', words: 1934),
    (
      file: 'b',
      at: DateTime(2026, 12, 20, 9, 5),
      name: 'Antes de cortar',
      words: 1990,
    ),
    (file: 'c', at: DateTime(2026, 12, 12, 18), name: '', words: 1820),
  ];
  @override
  Future<Uint8List> version(String folder, String doc, String file) async =>
      old;
  @override
  Future<void> restore(String folder, String doc, String file) async {}
}

final _text =
    '<office:document-content><office:automatic-styles>'
    '<style:style style:name="I" style:family="text"><style:text-properties '
    'fo:font-style="italic"/></style:style>'
    '<style:style style:name="B" style:family="text"><style:text-properties '
    'fo:font-weight="bold"/></style:style>'
    '<style:style style:name="T" style:family="paragraph" '
    'style:parent-style-name="Heading_20_1"><style:text-properties '
    'fo:font-size="22pt" fo:color="#990000"/></style:style>'
    '<style:style style:name="C" style:family="paragraph" '
    'style:parent-style-name="Text_20_body"><style:paragraph-properties '
    'fo:margin-bottom="0.35cm"/><style:text-properties fo:font-size="12pt"/>'
    '</style:style></office:automatic-styles><office:body><office:text>'
    '<text:h text:style-name="T" text:outline-level="1">A corda</text:h>'
    '${[for (var i = 0; i < 4; i++) ..._paras].map((t) => _p('C', t)).join()}'
    '</office:text></office:body></office:document-content>';

void _writeBook(String dir) {
  createBookDir(dir);
  for (final d in ['rascunhos', 'notas']) {
    Directory('$dir/$d').createSync(recursive: true);
  }
  writeOdtWithContent('$dir/notas/teo.odt', _text);
  BookNode node(
    String id,
    String title,
    String about,
    int words, {
    ChapterStatus status = ChapterStatus.draft,
    List<Beat> beats = const [],
    String root = 'capitulos',
  }) {
    writeOdtWithContent('$dir/$root/$id.odt', switch (id) {
      'c3' => _talked,
      'c4' => _reviewed,
      _ => _text,
    });
    return BookNode(
      id: id,
      kind: BookNodeKind.chapter,
      title: title,
      file: '$root/$id.odt',
      words: words,
      synopsis: about,
      status: status,
      beats: beats,
    );
  }

  writeBook(
    dir,
    Book(
      title: 'Terra de Poeira',
      author: 'F. S.',
      nodes: [
        BookNode(
          id: 'p1',
          kind: BookNodeKind.part,
          title: 'Parte um: a seca',
          children: [
            node(
              'c1',
              'A poeira',
              'Ana chega ao poço e encontra Teo.',
              2400,
              status: ChapterStatus.done,
            ),
            node(
              'c2',
              'O poço',
              'O poço está seco, mas há luz no fundo.',
              2100,
              status: ChapterStatus.revision,
              beats: [Beat('Ana olha', done: true), Beat('A luz'), Beat('Teo')],
            ),
            node(
              'c3',
              'A corda',
              'Descem os dois.',
              1934,
              beats: [
                Beat('Teo segura a corda', done: true),
                Beat('Ana ouve a voz'),
                Beat('A corda cede'),
              ],
            ),
          ],
        ),
        BookNode(
          id: 'p2',
          kind: BookNodeKind.part,
          title: 'Parte dois: embaixo',
          children: [
            node(
              'c4',
              'Noite de vento',
              'A primeira noite debaixo da terra.',
              2176,
            ),
            node('c5', 'A torre', '', 0),
          ],
        ),
      ],
      drafts: [node('r1', 'O fim, talvez', '', 0, root: 'rascunhos')],
      notes: [
        BookNote(
          id: 'n1',
          name: 'Teo',
          aliases: ['o Balseiro'],
          file: 'notas/teo.odt',
        ),
      ],
    ),
  );
}

Future<void> _font(String family, List<String> files) async {
  final l = FontLoader(family);
  for (final f in files) {
    l.addFont(File(f).readAsBytes().then((b) => ByteData.sublistView(b)));
  }
  await l.load();
}

void main() {
  setUpAll(() async {
    final sdk = File(Platform.resolvedExecutable).parent.path;
    var home = Directory(sdk);
    while (!Directory('${home.path}/material_fonts').existsSync()) {
      home = home.parent;
    }
    final m = '${home.path}/material_fonts';
    await _font('Roboto', [
      '$m/Roboto-Regular.ttf',
      '$m/Roboto-Medium.ttf',
      '$m/Roboto-Bold.ttf',
      '$m/Roboto-Italic.ttf',
    ]);
    await _font('MaterialIcons', ['$m/MaterialIcons-Regular.otf']);
    await _font('Gelasio', ['assets/fontes/Gelasio.ttf']);
    await _font('serif', ['assets/fontes/Gelasio.ttf']);
    await _font('Arimo', ['assets/fontes/Arimo.ttf']);
  });

  for (final b in Brightness.values) {
    testWidgets('as telas no ${b.name}', (tester) async {
      debugDisableShadows = false;
      tester.view
        ..physicalSize = const Size(780, 1688)
        ..devicePixelRatio = 2
        ..padding = const FakeViewPadding(top: 88, bottom: 0)
        ..viewPadding = const FakeViewPadding(top: 88, bottom: 0);
      tester.platformDispatcher.platformBrightnessTestValue = b;
      addTearDown(tester.view.reset);
      addTearDown(tester.platformDispatcher.clearPlatformBrightnessTestValue);
      final phone = FakePhone(tempRoot());
      _writeBook('${phone.root}/livros/$_folder');
      final old = '${phone.root}/v.odt';
      writeOdtWithContent(
        old,
        _text.replaceFirst('contou as aves e seguiu', 'contou os passos'),
      );
      final library = await pumpBolso(
        tester,
        phone,
        sync: (Library l) => ShownSync(phone, l, phone.root)
          ..computer = (Computer(
            key: 'k',
            fingerprint: List.filled(32, 1),
            hosts: const [],
            port: 1,
          )..books['l1'] = _folder),
      );
      final sync = library.desk! as ShownSync;
      library.desk = _Desk(File(old).readAsBytesSync());
      Future<void> shot(String name) async {
        await tester.pump(const Duration(milliseconds: 300));
        final layer =
            tester.binding.renderViews.single.debugLayer! as OffsetLayer;
        await tester.runAsync(() async {
          final image = await layer.toImage(
            const Rect.fromLTWH(0, 0, 780, 1688),
          );
          final png = await image.toByteData(format: ui.ImageByteFormat.png);
          File('$_out/$name-${b.name}.png')
            ..parent.createSync(recursive: true)
            ..writeAsBytesSync(png!.buffer.asUint8List());
          image.dispose();
        });
      }

      Future<void> keyboard(bool on) async {
        tester.view.viewInsets = on
            ? const FakeViewPadding(bottom: 584)
            : FakeViewPadding.zero;
        await tester.pumpAndSettle();
      }

      await tapAndRead(tester, find.text('A corda').last);
      await shot('ler');
      await tester.tap(find.byTooltip('Plano do capítulo'));
      await tester.pumpAndSettle();
      await shot('plano');
      await tester.tapAt(const Offset(195, 60));
      await tester.pumpAndSettle();
      await tester.tap(find.byTooltip(RegExp('^Revisão')));
      await tester.pumpAndSettle();
      await shot('comentarios');
      await tester.tap(find.byType(BackButton));
      await tester.pumpAndSettle();
      await tester.tap(find.byTooltip('Mais opções'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Versões'));
      for (var i = 0; i < 15; i++) {
        await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 20)),
        );
        await tester.pump(const Duration(milliseconds: 40));
      }
      await tester.pumpAndSettle();
      await shot('versoes');
      await tester.tap(find.byType(BackButton));
      await tester.pumpAndSettle();
      final computerBefore = library.desk;
      library.desk = sync;
      await tester.tap(
        find.textContaining('precisa ir sozinha', findRichText: true).first,
      );
      await keyboard(true);
      await shot('escrever');
      // O sinal do acerto (D-169), no meio da volta.
      sync.show(SyncStep.bringing);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 100));
      await shot('sincronizando');
      sync.show(SyncStep.idle, error: SyncError.unreachable);
      await tester.pumpAndSettle();
      await shot('fora-de-alcance');
      sync.show(SyncStep.idle);
      await tester.pumpAndSettle();
      library.desk = computerBefore;
      await tester.tap(find.byTooltip('Fechar o teclado'));
      await keyboard(false);
      await tester.tap(find.byType(BackButton));
      await tester.pumpAndSettle();
      library.proposals.keep(_folder, [
        Proposal(
          id: 'p1',
          kind: StructureProposal.name,
          program: 'claude-ai',
          at: DateTime.now(),
          why:
              'A corda termina no susto, e a noite recomeça do mesmo lugar. '
              'Juntas, a queda e o escuro são uma cena só.',
          body: StructureProposal([
            {'acao': 'mover', 'id': 'c4', 'depois_de': 'c3'},
            {'acao': 'fundir', 'capitulo': 'c3', 'com': 'c4'},
          ]),
        ),
        Proposal(
          id: 'p2',
          kind: BeatsProposal.name,
          program: 'claude-ai',
          at: DateTime.now(),
          why: 'A torre ainda não tem plano.',
          body: const BeatsProposal('c5', ['A subida', 'O sino, sem corda']),
        ),
      ]);
      await tester.pumpAndSettle();
      await shot('livro');
      await tester.tap(find.text('2 propostas da IA'));
      await tester.pumpAndSettle();
      await shot('propostas');
      await tester.tap(find.text('Aceitar').first);
      await tester.pumpAndSettle();
      await shot('proposta-aceita');
      library.proposals.keep(_folder, const []);
      await tester.tap(find.byType(BackButton));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Buscar'));
      await tester.pumpAndSettle();
      await tester.enterText(find.byKey(const Key('buscar')), 'corda');
      for (var i = 0; i < 15; i++) {
        await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 20)),
        );
        await tester.pump(const Duration(milliseconds: 40));
      }
      await keyboard(true);
      await shot('buscar');
      await tester.tap(find.text('Fechar'));
      await keyboard(false);
      // A Revisão (D-161).
      Future<void> tap(Finder f) async {
        await tester.tap(f);
        await tester.pumpAndSettle();
      }

      await tapAndRead(tester, find.text('Noite de vento').last);
      await shot('rev-marcas');
      await tap(find.byTooltip(RegExp('^Revisão')));
      await shot('rev-exclusao');
      await tap(find.byTooltip('Anterior'));
      await shot('rev-troca');
      await tap(find.byTooltip('Editar antes de aceitar'));
      await keyboard(true);
      await shot('rev-editar');
      await keyboard(false);
      await tap(find.text('Aceitar assim'));
      await shot('rev-aceita');
      await tap(find.textContaining(RegExp('^. de 4')));
      await shot('rev-lista');
      await tap(find.text('Quanto? Dizer o tamanho aqui prepara a queda.'));
      await shot('rev-comentario');
      await tap(find.text('Resolver'));
      await tap(find.byTooltip('Ver como fica'));
      await shot('rev-como-fica');
      await tap(find.byTooltip('Mostrar as marcas'));
      while (find.text('Aceitar').evaluate().isNotEmpty) {
        await tap(find.text('Aceitar'));
      }
      for (var i = 0; i < 15; i++) {
        await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 20)),
        );
        await tester.pump(const Duration(milliseconds: 40));
      }
      await shot('rev-fim');
      await tap(find.text('Ler'));
      await tester.longPress(find.textContaining('Teo sabia').first);
      await tester.pumpAndSettle();
      await shot('rev-selecao');
      await tapInMenu(tester, 'Comentar');
      await tester.pumpAndSettle();
      await keyboard(true);
      await shot('rev-novo');
      await keyboard(false);
      await tap(find.text('Cancelar'));
      await tap(find.byType(BackButton));
      await tester.tap(find.byTooltip('Anotar uma ideia'));
      await tester.pumpAndSettle();
      await tester.enterText(
        find.byKey(const Key('ideia')),
        'E se a voz no poço for a da mãe de Teo, e ele souber desde o começo?',
      );
      await keyboard(true);
      await shot('anotar');
      await keyboard(false);
      await tester.tapAt(const Offset(195, 60));
      await tester.pumpAndSettle();
      await toShelf(tester);
      await shot('estante');
      await tester.tap(find.byTooltip('Computador'));
      await tester.pumpAndSettle();
      await shot('computador');
      debugDisableShadows = true;
    });
  }
}
