// O estado dos painéis da página do editor (Etapa 10): o que abre, o que
// fecha o quê, e o que sobra quando fecha.
import 'package:flutter_test/flutter_test.dart';
import 'package:psito_quill/src/ui/organisms/file_panel.dart';
import 'package:psito_quill/src/ui/pages/editor/panels_controller.dart';
import 'package:psito_quill/src/ui/panel_widths.dart';

void main() {
  late PanelsController panels;
  var notified = 0;
  setUp(() {
    panels = PanelsController();
    notified = 0;
    panels.addListener(() => notified++);
  });
  tearDown(() => panels.dispose());

  test('Quando abro um painel da esquerda, o que estava aberto sai e a vista '
      'é avisada uma vez', () {
    panels.setLeft(LeftPanel.notes);
    panels.setLeft(LeftPanel.outline);

    expect(panels.left, LeftPanel.outline);
    expect(notified, 2);
  });

  test('O id do painel da esquerda sai do painel aberto', () {
    const ids = {
      LeftPanel.binder: PanelId.fichario,
      LeftPanel.notes: PanelId.notas,
      LeftPanel.outline: PanelId.estrutura,
      LeftPanel.find: PanelId.localizar,
      LeftPanel.styles: PanelId.estilos,
      LeftPanel.comments: PanelId.comentarios,
      LeftPanel.changes: PanelId.alteracoes,
    };
    for (final MapEntry(key: panel, value: id) in ids.entries) {
      panels.setLeft(panel);
      expect(panels.leftPanelId(docOpen: true), id, reason: '$panel');
    }
    panels.setLeft(null);
    expect(panels.leftPanelId(docOpen: true), isNull);
  });

  test('O Localizar fica por cima do painel aberto, com a largura dele, e só '
      'com um documento aberto', () {
    panels.setLeft(LeftPanel.notes);
    panels.openFind(replace: false);

    expect(panels.leftPanelId(docOpen: true), PanelId.localizar);
    expect(panels.leftPanelId(docOpen: false), PanelId.notas);
  });

  test('Abrir o Localizar fecha o painel Arquivo e guarda a semente', () {
    panels.openFile(FileSection.recent);
    panels.openFind(replace: true, text: 'gato', inBook: true);

    expect(panels.fileOpen, isFalse);
    expect(panels.find, isTrue);
    expect(panels.findSeed, 'gato');
    expect(panels.findSeedInBook, isTrue);
  });

  test('Fechar o Localizar apaga as sementes', () {
    panels.openFind(replace: false, text: 'gato', inBook: false);
    panels.closeFind();

    expect(panels.find, isNull);
    expect(panels.findSeed, isNull);
    expect(panels.findSeedInBook, isNull);
  });

  test('Abrir o painel Arquivo guarda a seção e marca que acabou de abrir '
      'até o quadro seguinte', () {
    panels.openFile(FileSection.preferences);

    expect(panels.fileOpen, isTrue);
    expect(panels.fileSection, FileSection.preferences);
    expect(panels.fileJustOpened, isTrue);
    panels.settleFileOpen();
    expect(panels.fileJustOpened, isFalse);
  });

  test('Voltar ao documento fecha o painel Arquivo e diz se havia o que '
      'fechar', () {
    panels.openFile(null);

    expect(panels.closeFile(), isTrue);
    expect(panels.closeFile(), isFalse);
    expect(panels.fileOpen, isFalse);
  });

  test('A cortiça: sem livro aberto não abre; com livro, abre e fecha o '
      'painel Arquivo', () {
    panels.toggleCorkboard(bookOpen: false);
    expect(panels.corkboard, isFalse);

    panels.openFile(null);
    panels.toggleCorkboard(bookOpen: true);
    expect(panels.corkboard, isTrue);
    expect(panels.fileOpen, isFalse);
  });

  test('Quando o livro fecha, a cortiça, o fichário e as notas saem; um '
      'painel que não é do livro fica', () {
    panels
      ..setLeft(LeftPanel.binder)
      ..toggleCorkboard(bookOpen: true);
    panels.bookClosed();
    expect(panels.corkboard, isFalse);
    expect(panels.left, isNull);

    panels.setLeft(LeftPanel.styles);
    panels.bookClosed();
    expect(panels.left, LeftPanel.styles);
  });

  test('Depois de dispensado, o controlador não avisa nem lança: uma resposta '
      'que chega tarde não derruba a tela', () {
    final late = PanelsController()..dispose();

    expect(() => late.closeFile(), returnsNormally);
    expect(() => late.setLeft(LeftPanel.notes), returnsNormally);
  });
}
