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
import 'package:psito_quill/src/ai/ai_service.dart';
import 'package:psito_quill/src/commands/commands_book.dart';
import 'package:psito_quill/src/app.dart';
import 'package:psito_quill/src/book/book.dart';
import 'package:psito_quill/src/book/book_io.dart';
import 'package:psito_quill/src/commands/command_registry.dart';
import 'package:psito_quill/src/commands/commands_document.dart';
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
  h.kit.changes.add(
    const TrackedChange(
      index: 1,
      kind: TrackedChangeKind.insert,
      description: 'Inserir “um”',
    ),
  );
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
    (d, c) =>
        showCompileDialog(c, workspace: d.harness.workspace, onNotice: (_) {}),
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
      onNotice: (_) {},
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
