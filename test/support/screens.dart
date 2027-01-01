// As telas que os inventários da mão e dos tamanhos varrem (C9.3, C9.2): a
// tela inicial, o editor com cada painel, o painel Arquivo, um diálogo de cada
// arquivo de diálogo, a paleta e, no Clássico, o menu aberto. A lista mora num
// lugar só para as duas medidas olharem as mesmas coisas.
import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:psito_quill_sync/link.dart';
import 'package:material_symbols_icons/symbols.dart';
import 'package:psito_quill/src/ai/ai_proposals.dart';
import 'package:psito_quill/src/ai/ai_service.dart';
import 'package:psito_quill/src/ui/organisms/proposals_dialog.dart';
import 'package:psito_quill/src/commands/commands_book.dart';
import 'package:psito_quill/src/app.dart';
import 'package:psito_quill/src/book/book.dart';
import 'package:psito_quill/src/book/book_io.dart';
import 'package:psito_quill/src/commands/command_registry.dart';
import 'package:psito_quill/src/commands/commands_document.dart';
import 'package:psito_quill/src/document/document_controller.dart';
import 'package:psito_quill/src/document/outline.dart';
import 'package:psito_quill/src/document/templates.dart';
import 'package:psito_quill/src/kit/quill_kit.dart';
import 'package:psito_quill/src/sync/phone_service.dart';
import 'package:psito_quill/src/ui/organisms/binder_panel.dart';
import 'package:psito_quill/src/ui/organisms/book_dialogs.dart';
import 'package:psito_quill/src/ui/organisms/classic_bars.dart';
import 'package:psito_quill/src/ui/organisms/compile_dialog.dart';
import 'package:psito_quill/src/ui/organisms/document_view.dart';
import 'package:psito_quill/src/ui/organisms/file_panel.dart';
import 'package:psito_quill/src/ui/organisms/goals_dialog.dart';
import 'package:psito_quill/src/ui/organisms/page_dialogs.dart';
import 'package:psito_quill/src/ui/organisms/paragraph_dialog.dart';
import 'package:psito_quill/src/ui/organisms/reference_dialogs.dart';
import 'package:psito_quill/src/ui/organisms/ribbon.dart';
import 'package:psito_quill/src/ui/organisms/shortcut_dialog.dart';
import 'package:psito_quill/src/ui/organisms/snapshots_dialog.dart';
import 'package:psito_quill/src/ui/organisms/styles_dialog.dart';
import 'package:psito_quill/src/ui/organisms/table_size_dialog.dart';
import 'package:psito_quill/src/ui/organisms/templates_dialog.dart';
import 'package:psito_quill/src/ui/organisms/thesaurus_dialog.dart';
import 'package:psito_quill/src/document/thesaurus.dart';
import 'package:psito_quill/src/ui/organisms/unsaved_dialog.dart';
import 'package:psito_quill/src/ui/organisms/watermark_dialog.dart';
import 'package:psito_quill/src/ui/pages/editor_page.dart';

import 'harness.dart';
import 'odt_stub.dart';

/// Uma tela do inventário: o nome e o que fazer depois de montar o app.
class Screen {
  const Screen(this.name, this.open, {this.document = true, this.only});
  final String name;
  final Future<void> Function(ScreenDriver) open;

  /// Falso na tela inicial: sem documento aberto.
  final bool document;

  /// Só neste tema (a barra de menus é do Clássico).
  final bool Function(String themeId)? only;
}

/// O app montado, com o que as telas precisam para se abrir.
class ScreenDriver {
  ScreenDriver(this.tester, this.harness);
  final WidgetTester tester;
  final Harness harness;

  // O estado da página é privado: o inventário chama as ações dele.
  /// O Compartilhar: o botão da faixa ou o menu do Clássico, com o nome ou só
  /// o ícone.
  Finder get shareMenu => find
      .byWidgetPredicate(
        (w) =>
            w is Text && w.data == 'Compartilhar' ||
            w is Icon && w.icon == Symbols.share_rounded,
      )
      .first;

  dynamic get page => tester.state(find.byType(EditorPage));
  BuildContext get context => tester.element(find.byType(EditorPage));

  /// O registro da página, pela barra que o tema mostra.
  CommandRegistry get commands {
    final bar = tester.widget(
      find.byWidgetPredicate((w) => w is Ribbon || w is ClassicMenuBar),
    );
    return (bar as dynamic).commands as CommandRegistry;
  }

  Future<void> settle([int milliseconds = 500]) async {
    await tester.pump();
    await tester.pump(Duration(milliseconds: milliseconds));
    await tester.pump(const Duration(milliseconds: 100));
  }

  /// Abre um diálogo sem esperar a resposta dele.
  Future<void> dialog(Future<Object?> Function(BuildContext) show) async {
    unawaited(show(context));
    await settle();
  }
}

/// Um livro de um capítulo e duas notas, na pasta do teste.
String _makeBook(Harness h) {
  final dir = '${h.dir.path}/Teste.psitobook';
  createBookDir(dir);
  File('test/fixtures/capitulo-curto.odt')
      .copySync('$dir/capitulos/001-abertura.odt');
  writeBook(
    dir,
    Book(
      title: 'Um livro de teste',
      nodes: [
        BookNode(
          id: 'a',
          kind: BookNodeKind.chapter,
          title: 'Abertura',
          file: 'capitulos/001-abertura.odt',
          words: 2000,
          scenes: ['A estrada vazia', 'O vento parou'],
        ),
      ],
    ),
  );
  // As notas são documentos (D-114): a ficha no livro.json, o corpo num ODT.
  Directory('$dir/notas').createSync(recursive: true);
  writeOdtStub('$dir/notas/ana.odt', [
    '- Ano 1: sai de casa, ver [[Abertura]] e [[Bruno]]\n',
  ]);
  writeOdtStub('$dir/notas/bruno.odt', ['Amigo de [[Ana]].']);
  writeBook(
    dir,
    readBook(dir)
      ..notes.addAll([
        BookNote(
          id: 'n1',
          name: 'Ana',
          kind: NoteKind.timeline,
          aliases: const ['A viajante'],
          file: 'notas/ana.odt',
        ),
        BookNote(
          id: 'n2',
          name: 'Bruno',
          kind: NoteKind.character,
          file: 'notas/bruno.odt',
        ),
      ]),
  );
  return dir;
}

/// Para o mouse no ponto [twips] da página, o bastante para o cartão vir.
Future<TestGesture> hoverReview(
  WidgetTester tester,
  Harness h,
  Offset twips,
) async {
  final view = find.byType(DocumentView);
  final g = PageGeometry(
    zoom: h.doc.zoom,
    viewSize: tester.getSize(view),
    documentTwips: h.doc.documentSize,
    devicePixelRatio: 1,
  );
  final at = tester.getTopLeft(view) + g.toLocal(twips & Size.zero).topLeft;
  final mouse = await tester.createGesture(kind: PointerDeviceKind.mouse);
  await mouse.addPointer(location: at - const Offset(4, 0));
  await tester.pump();
  await mouse.moveTo(at);
  await tester.pump(const Duration(milliseconds: 400));
  await tester.pump(const Duration(milliseconds: 400));
  return mouse;
}

/// Uma alteração de cada tipo (D-158): a inserção, a troca, o movido e a
/// formatação, com o trecho cortado pelo motor e o texto inteiro na cópia.
void addReviewSample(
  Harness h, {
  String why = 'Repete o “Depois” da linha de cima',
}) {
  final date = DateTime(2026, 12, 29, 21, 57);
  TrackedChange change(
    int index,
    TrackedChangeKind kind,
    String description,
    List<Rect> range,
  ) => TrackedChange(
    index: index,
    kind: kind,
    author: 'IA (Claude)',
    description: description,
    comment: index == 2 || index == 3 ? '[repetições] $why\n' : '',
    date: date,
    range: range,
  );
  const moved =
      'Ele se levantou, puxou a calça pelo cós e ajeitou o cinto de couro. A '
      'fivela de aço brilhou sob a luz da sala. Depois saiu, com passos '
      'pesados, em direção à escada, sem fazer barulho.';
  h.kit.changePairs.addAll({2: 3, 4: 6});
  h.kit.changes.addAll([
    change(1, TrackedChangeKind.insert, 'Inserir “um”', const [
      Rect.fromLTWH(1440, 1440, 900, 280),
    ]),
    change(2, TrackedChangeKind.delete, 'Excluir “Depois d...idade, ”', const [
      Rect.fromLTWH(1440, 2000, 2600, 280),
    ]),
    change(3, TrackedChangeKind.insert, 'Inserir “A chave ...rar, e ”', const [
      Rect.fromLTWH(4040, 2000, 1600, 280),
    ]),
    // A primeira linha não vem primeiro, como na 24.2.
    change(4, TrackedChangeKind.insert, 'Inserir “Ele se ...arulho.”', const [
      Rect.fromLTWH(1440, 3280, 7000, 280),
      Rect.fromLTWH(1440, 3000, 9000, 280),
    ]),
    change(5, TrackedChangeKind.format, 'Atributos modificados', const [
      Rect.fromLTWH(1440, 4000, 700, 280),
    ]),
    change(6, TrackedChangeKind.delete, 'Excluir “Ele se ...arulho.”', const [
      Rect.fromLTWH(1440, 5000, 9000, 280),
    ]),
  ]);
  String region(int id, String kind, [int? move]) =>
      '<text:changed-region text:id="c$id"><text:$kind><office:change-info>'
      '${move == null ? '' : '<loext:move-id>$move</loext:move-id>'}'
      '</office:change-info></text:$kind></text:changed-region>';
  String mark(int id, String text) =>
      '<text:change-start text:change-id="c$id"/>$text'
      '<text:change-end text:change-id="c$id"/>';
  h.kit.extraBodyXml =
      '<text:tracked-changes>${region(1, 'insertion')}${region(2, 'deletion')}'
      '${region(3, 'insertion')}${region(4, 'insertion', 2)}'
      '${region(5, 'format-change')}${region(6, 'deletion', 2)}'
      '</text:tracked-changes>'
      '<text:p>${mark(1, 'um')} gato.</text:p>'
      '<text:p>${mark(2, 'Depois de uma eternidade, ')}'
      '${mark(3, 'A chave voltou a girar, e ')}a porta abriu.</text:p>'
      '<text:p>${mark(4, moved)}</text:p>'
      '<text:p>${mark(5, 'devagar')}</text:p>'
      '<text:p>${mark(6, moved)}</text:p>';
}

/// Monta o app no tema [theme], com o livro aberto, um comentário, uma
/// alteração e, se a tela pede, um documento.
Future<ScreenDriver> pumpScreen(
  WidgetTester tester,
  Harness h,
  Screen screen, {
  required String theme,
  Size size = const Size(1366, 768),
}) async {
  await tester.binding.setSurfaceSize(size);
  addTearDown(() => tester.binding.setSurfaceSize(null));
  tester.view.devicePixelRatio = 1;
  tester.view.physicalSize = size;
  addTearDown(tester.view.reset);
  tester.platformDispatcher.localesTestValue = [const Locale('pt', 'BR')];
  addTearDown(tester.platformDispatcher.clearLocalesTestValue);

  h.settings
    ..useTheme(theme)
    ..inspector = false;
  h.kit
    ..bodyParagraphs = ['O gato.', 'O cachorro.']
    ..headings = [(1, 'Capítulo um'), (2, 'Parte b')];
  h.kit.comments.add(
    DocComment(
      id: '1',
      author: 'Ana',
      text: 'Rever este trecho.',
      date: DateTime(2026, 1, 2, 10),
    ),
  );
  addReviewSample(h);
  // Antes da página, como no app.
  fakePhone(h);
  fakeAi(h);
  if (!screen.document) {
    h.recents.add(h.file('conto.odt'));
  }
  await tester.pumpWidget(
    QuillApp(
      workspace: h.workspace,
      settings: h.settings,
      window: h.window,
      showMemory: false,
    ),
  );
  final driver = ScreenDriver(tester, h);
  if (screen.document) {
    final dir = _makeBook(h);
    await tester.runAsync(() => h.workspace.openPath(dir));
    h.doc.open('/livro/cap.odt');
  }
  await driver.settle();
  await screen.open(driver);
  return driver;
}

Future<void> _nothing(ScreenDriver d) async {}

Screen _panel(String name, Future<void> Function(ScreenDriver) open) =>
    Screen('painel $name', open);

Screen _dialog(
  String file,
  Future<Object?> Function(ScreenDriver, BuildContext) show,
) => Screen('diálogo $file', (d) => d.dialog((c) => show(d, c)));

bool _isClassic(String themeId) => themeId.startsWith('classico');

final inventoryScreens = <Screen>[
  const Screen('tela inicial', _nothing, document: false),
  const Screen('editor', _nothing),
  _panel('formatar', (d) async {
    d.harness.settings.inspector = true;
    await d.settle();
  }),
  _panel('fichário', (d) async {
    // Com o livro aberto o fichário costuma já estar na tela.
    if (find.byType(BinderPanel).evaluate().isEmpty) {
      d.page.toggleBinder();
      await d.settle();
    }
    await d.tester.tap(find.text('Abertura').first);
    await d.settle();
  }),
  _panel('notas', (d) async {
    d.page.toggleNotes();
    await d.settle();
    // A nota abre numa aba, com a Ficha ao lado (D-114).
    d.harness.workspace.openNote(d.harness.workspace.book.noteById('n1')!);
    await d.settle();
  }),
  _panel('estrutura', (d) async {
    d.page.toggleOutline();
    await d.settle();
  }),
  _panel('localizar', (d) async {
    d.page.openFind(replace: true);
    await d.settle();
  }),
  _panel('estilos', (d) async {
    d.page.toggleStylesPanel();
    await d.settle();
  }),
  _panel('comentários', (d) async {
    d.page.toggleComments();
    await d.settle();
  }),
  _panel('alterações', (d) async {
    d.page.toggleChanges();
    await d.settle();
    final doc = d.harness.doc;
    doc.pickReview(doc.review[1]);
    await d.settle();
    final mouse = await hoverReview(
      d.tester,
      d.harness,
      const Offset(3000, 3400),
    );
    addTearDown(mouse.removePointer);
  }),
  _panel('notificações', (d) async {
    d.harness.doc.notice('Não deu certo.', failed: true);
    d.page.toggleNotices();
    await d.settle();
  }),
  Screen('avisos no canto', (d) async {
    d.harness.doc.notice('Não deu certo.', failed: true);
    await d.settle();
  }),
  _panel('cortiça', (d) async {
    d.page.toggleCorkboard();
    await d.settle();
  }),
  Screen('painel Arquivo', (d) async {
    d.page.openFilePanel();
    await d.settle();
  }),
  Screen('paleta', (d) async {
    d.page.openPalette();
    await d.settle();
  }),
  _dialog('book_dialogs', (d, c) => showNewBookDialog(c, d.harness.dialogs)),
  _dialog(
    'compile_dialog',
    (d, c) => showCompileDialog(
      c,
      workspace: d.harness.workspace,
      onNotice: (_, {failed = false}) {},
    ),
  ),
  _dialog(
    'goals_dialog',
    (d, c) => showGoalsDialog(
      c,
      books: d.harness.workspace.book,
      bookWords: 2000,
      today: 100,
    ),
  ),
  _dialog(
    'page_dialogs (link)',
    (d, c) => showLinkDialog(c, text: 'Quill', url: 'https://exemplo.org'),
  ),
  _dialog('page_dialogs (caracteres)', (d, c) => showSpecialCharacters(c)),
  _dialog(
    'paragraph_dialog',
    (d, c) => showParagraphDialog(
      c,
      noSpaceSameStyle: false,
      borderSides: 0,
      tabs: const [],
    ),
  ),
  _dialog(
    'reference_dialogs (marcadores)',
    (d, c) =>
        showBookmarkDialog(c, bookmarks: const ['mapa'], onDelete: (_) {}),
  ),
  _dialog(
    'reference_dialogs (referência)',
    (d, c) => showCrossRefDialog(
      c,
      headings: const [OutlineEntry(level: 1, text: 'Capítulo um')],
      bookmarks: const ['mapa'],
      captions: const [],
    ),
  ),
  _dialog(
    'shortcut_dialog',
    (d, c) => showShortcutDialog(c, commands: d.commands, id: CommandIds.bold),
  ),
  _dialog(
    'snapshots_dialog',
    (d, c) => showSnapshotsDialog(
      c,
      workspace: d.harness.workspace,
      chapter: d.harness.workspace.book.book!.nodes.first,
      onNotice: (_, {failed = false}) {},
    ),
  ),
  _dialog(
    'styles_dialog (novo)',
    (d, c) => showNewStyleDialog(c, d.harness.doc),
  ),
  _dialog(
    'styles_dialog (gerenciar)',
    (d, c) => showStylesDialog(c, d.harness.doc),
  ),
  _dialog('table_size_dialog', (d, c) => showTableSizeDialog(c)),
  _dialog(
    'templates_dialog (novo)',
    (d, c) => showNewFromTemplateDialog(
      c,
      templates: const [TemplateEntry(path: '/m/Conto.ott', name: 'Conto')],
      folder: d.harness.dir,
    ),
  ),
  _dialog(
    'templates_dialog (salvar)',
    (d, c) => showSaveTemplateDialog(c, folder: d.harness.dir),
  ),
  _dialog(
    'thesaurus_dialog',
    (d, c) => showThesaurusDialog(
      c,
      word: 'casas',
      lookup: (_) async => const SynonymsFound('casa', [
        (title: 'lar', words: ['lar', 'moradia']),
      ]),
    ),
  ),
  _dialog('unsaved_dialog', (d, c) => showUnsavedDialog(c, 'conto.odt')),
  _dialog('watermark_dialog', (d, c) => showWatermarkDialog(c)),
  Screen('diálogo Sobre (editor_page)', (d) async {
    d.page.about();
    await d.settle();
  }),
  const Screen('Preferências', _openPreferences),
  const Screen('Preferências, o telefone', _openPhone),
  const Screen('Preferências, a integração com IA', _openAi),
  Screen('diálogo Ligar a integração com IA', (d) async {
    fakeAi(d.harness, on: false);
    await _openAi(d);
    await d.tester.tap(find.bySemanticsLabel('Ligar a integração com IA'));
    await d.settle();
  }),
  Screen('diálogo Propostas da IA', (d) async {
    addProposals(d.harness);
    await d.dialog(
      (c) => showProposalsDialog(c, d.harness.workspace.ai!.proposals),
    );
  }),
  Screen('diálogo Parear um telefone', (d) async {
    await _openPhone(d);
    final pair = find.text('Parear um telefone…');
    await d.tester.ensureVisible(pair);
    await d.settle();
    await d.tester.tap(pair);
    await d.settle();
  }),
  Screen('menu Compartilhar', (d) async {
    await d.tester.tap(d.shareMenu);
    await d.settle();
  }),
  Screen('diálogo Levar para o telefone, o QR', (d) async {
    d.commands.run(BookCommandIds.takeToPhone);
    await d.settle();
  }),
  Screen('diálogo Levar para o telefone, já pareado', (d) async {
    fakePhone(d.harness, paired: true);
    d.commands.run(BookCommandIds.takeToPhone);
    await d.settle();
  }),
  Screen('menu de contexto', (d) async {
    await d.tester.tapAt(
      d.tester.getCenter(find.byType(DocumentView)),
      buttons: kSecondaryButton,
    );
    await d.settle();
  }),
  Screen('menu Arquivo do Clássico', (d) async {
    await d.tester.tap(find.text('Arquivo').first);
    await d.settle();
  }, only: _isClassic),
  Screen('menu Exibir do Clássico', (d) async {
    await d.tester.tap(find.text('Exibir').first);
    await d.settle();
  }, only: _isClassic),
];

Future<void> _openPreferences(ScreenDriver d) async {
  d.page.openFilePanel();
  await d.settle();
  // O item fica no fim da coluna: em 768 de altura, é preciso rolar.
  await d.tester.scrollUntilVisible(
    find.text('Preferências'),
    200,
    scrollable: find
        .descendant(
          of: find.byType(FilePanel),
          matching: find.byType(Scrollable),
        )
        .first,
  );
  await d.tester.tap(find.text('Preferências').first);
  await d.settle();
}

/// A seção do telefone (D-129) ligada, com um livro escolhido, sem abrir a
/// rede: o serviço só parece ligado.
Future<void> _openPhone(ScreenDriver d) async {
  d.harness.workspace.phone!.share('/livros/Dustland.psitobook', true);
  await _openPreferences(d);
  await d.tester.tap(find.text('Telefone'));
  await d.settle();
}

/// O serviço do telefone que parece ligado, sem abrir a rede.
/// A seção da IA (D-155).
Future<void> _openAi(ScreenDriver d) async {
  await _openPreferences(d);
  await d.tester.tap(find.text('Integração com IA').last);
  await d.settle();
}

/// Uma de cada tipo, no livro aberto, e uma já decidida (D-165).
void addProposals(Harness h) {
  final box = h.workspace.ai!.proposals;
  final book = h.workspace.book.book!;
  final ids = [for (final c in book.chapters) c.id];
  box
    ..refuse(
      box.add(
        'Claude',
        'Um teste antigo.',
        BeatsProposal(ids.first, const ['x']),
      ),
    )
    ..add(
      'Claude',
      'A Ana só ganha um lado depois.',
      const NoteProposal(
        note: 'n1',
        text: 'Aparece no primeiro capítulo, na estrada.',
      ),
    )
    ..add(
      'Claude',
      'A virada chega cedo demais.',
      BeatsProposal(ids.first, const ['Ana vê a poeira', 'O carro para']),
    )
    ..add(
      'Claude',
      'O segundo capítulo repete a cena do primeiro, e a chegada ganha força '
          'se vier antes. Sugiro trocar a ordem, juntar os dois e abrir espaço '
          'para um capítulo de respiro.',
      StructureProposal([
        if (ids.length > 1) ...[
          {'acao': 'mover', 'id': ids.last, 'antes_de': ids.first},
          {'acao': 'fundir', 'capitulo': ids.last, 'com': ids.first},
        ] else
          {
            'acao': 'partir',
            'capitulo': ids.first,
            'paragrafo': 3,
            'antes': 'O vento parou',
            'titulo': 'O vento',
          },
        {
          'acao': 'criar_capitulo',
          'titulo': 'O respiro',
          'depois_de': ids.last,
          'batidas': ['Ana descansa'],
        },
      ]),
    );
}

/// A integração com um livro liberado, sem abrir o socket: ela só parece ligada.
AiService fakeAi(Harness h, {bool on = true}) {
  final store = File('${h.dir.path}/ia.json')
    ..writeAsStringSync(
      jsonEncode({
        if (on) 'entendido': true,
        if (on) 'ligada': true,
        'livros': ['/livros/Dustland.psitobook'],
      }),
    );
  return h.workspace.ai = AiService(store, h.workspace, session: h.dir)
    ..state = on ? AiState.on : AiState.off
    ..setCanSuggest('/livros/Dustland.psitobook', on);
}

PhoneService fakePhone(Harness h, {bool paired = false}) {
  final dir = Directory('${h.dir.path}/telefone')..createSync(recursive: true);
  if (paired) {
    File('${dir.path}/telefone.json').writeAsStringSync(
      jsonEncode({
        'telefones': [
          {'nome': 'Pixel 8', 'chave': encodeBytes(List.filled(32, 1))},
        ],
      }),
    );
  }
  return h.workspace.phone = PhoneService(dir, announce: false)
    ..state = PhoneServiceState.on;
}
