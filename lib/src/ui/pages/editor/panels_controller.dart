// O estado dos painéis da página do editor (Etapa 10): qual painel ocupa a
// esquerda, a barra de localizar, o painel Arquivo e a cortiça. Antes eram
// campos soltos da página; aqui as regras de quem fecha quem são testadas sem
// tela, e a página só ouve (Observer).
import 'package:flutter/foundation.dart';

import '../../organisms/file_panel.dart';
import '../../organisms/preferences_view.dart';
import '../../panel_widths.dart';

/// Os painéis do trilho, à esquerda. Localizar abre a barra de localizar, não
/// um painel.
enum LeftPanel { binder, notes, outline, find, styles, comments, changes }

class PanelsController extends ChangeNotifier {
  PanelsController({this.onLeftChanged, this.afterFrame});

  /// Roda algo depois do quadro que vem; null nos testes sem tela.
  final void Function(void Function(Duration) run)? afterFrame;

  /// Quem precisa saber do painel aberto além da tela (o motor refaz a cópia
  /// da Estrutura e a lista das alterações só com o painel aberto).
  final void Function(LeftPanel? panel)? onLeftChanged;

  /// O painel da esquerda, aberto pelo trilho.
  LeftPanel? left;

  /// A barra de localizar: null fechada; true com a linha de substituir.
  bool? find;

  /// O texto e o "no livro" com que o Localizar abre (D-050).
  String? findSeed;
  bool? findSeedInBook;

  /// O painel Arquivo (os bastidores) no lugar da página.
  bool fileOpen = false;

  /// A seção dos bastidores ao abrir (null: a escolha do painel).
  FileSection? fileSection;

  /// A seção das Preferências, para quem abre uma delas.
  PreferencesSection preferences = PreferencesSection.general;

  /// O `onRan` das barras vem logo depois do comando, antes do quadro: quem
  /// abriu por um atalho não deixa a marca para o próximo clique.
  bool fileJustOpened = false;

  /// A cortiça no lugar da página (D-084).
  bool corkboard = false;

  /// O Roteiro no lugar da página (D-112), como a cortiça: as batidas de
  /// todos os capítulos.
  bool roteiro = false;

  /// O painel Batidas à direita (D-112), no lugar do Formatar.
  bool beats = false;

  /// A Ficha (D-114) fechada pela pessoa: volta na próxima vez que ela pedir.
  bool sheetHidden = false;

  /// O painel Notificações (D-168), por cima do que houver à direita.
  bool notices = false;

  /// As marcas de parágrafo e de espaço (o Revelar).
  bool reveal = false;

  bool _disposed = false;

  /// O painel que ocupa a esquerda agora: o Localizar fica por cima do que
  /// estiver aberto, com a largura dele, e só com um documento na tela.
  PanelId? leftPanelId({required bool docOpen}) {
    if (find != null && docOpen) return PanelId.localizar;
    return switch (left) {
      null => null,
      LeftPanel.binder => PanelId.fichario,
      LeftPanel.notes => PanelId.notas,
      LeftPanel.outline => PanelId.estrutura,
      LeftPanel.find => PanelId.localizar,
      LeftPanel.styles => PanelId.estilos,
      LeftPanel.comments => PanelId.comentarios,
      LeftPanel.changes => PanelId.alteracoes,
    };
  }

  void setLeft(LeftPanel? panel) {
    left = panel;
    onLeftChanged?.call(panel);
    notifyListeners();
  }

  /// A barra de localizar abre no lugar do painel Arquivo, com a semente.
  void openFind({required bool replace, String? text, bool? inBook}) {
    findSeed = text;
    findSeedInBook = inBook;
    find = replace;
    fileOpen = false;
    notifyListeners();
  }

  /// Já aberta, a barra só troca a linha de substituir.
  void setReplace(bool replace) {
    find = replace;
    notifyListeners();
  }

  void closeFind() {
    findSeed = null;
    findSeedInBook = null;
    find = null;
    notifyListeners();
  }

  void openFile(
    FileSection? section, [
    PreferencesSection preferences = PreferencesSection.general,
  ]) {
    fileSection = section;
    this.preferences = preferences;
    fileOpen = true;
    fileJustOpened = true;
    notifyListeners();
    // O onRan das barras vem logo depois do comando, antes do quadro: quem
    // abriu por um atalho não deixa a marca para o próximo clique.
    afterFrame?.call((_) => settleFileOpen());
  }

  /// O botão Arquivo da faixa: abre na escolha do painel, ou fecha.
  void toggleFile() {
    fileSection = null;
    preferences = PreferencesSection.general;
    fileOpen = !fileOpen;
    notifyListeners();
  }

  /// Passado o quadro do comando, a marca de "acabou de abrir" sai.
  void settleFileOpen() => fileJustOpened = false;

  /// Volta à página; diz se havia o painel Arquivo para fechar (quem chama
  /// devolve o foco ao documento de qualquer jeito).
  bool closeFile() {
    if (!fileOpen) return false;
    fileOpen = false;
    notifyListeners();
    return true;
  }

  void toggleCorkboard({required bool bookOpen}) {
    if (!bookOpen && !corkboard) return;
    fileOpen = false;
    roteiro = false;
    corkboard = !corkboard;
    notifyListeners();
  }

  /// O Roteiro toma o lugar da página (e da cortiça).
  void toggleRoteiro({required bool bookOpen}) {
    if (!bookOpen && !roteiro) return;
    fileOpen = false;
    corkboard = false;
    roteiro = !roteiro;
    notifyListeners();
  }

  void closeRoteiro() {
    roteiro = false;
    notifyListeners();
  }

  void toggleSheet() {
    sheetHidden = !sheetHidden;
    notifyListeners();
  }

  void toggleNotices() {
    notices = !notices;
    notifyListeners();
  }

  void toggleBeats() {
    beats = !beats;
    notifyListeners();
  }

  /// A parte da chave do memo (D-037) que é dos painéis: quem está aberto.
  Object get viewKey => (
    fileOpen,
    corkboard,
    roteiro,
    beats,
    sheetHidden,
    reveal,
    notices,
    find != null,
    left,
  );

  void closeCorkboard() {
    corkboard = false;
    notifyListeners();
  }

  void toggleReveal() {
    reveal = !reveal;
    notifyListeners();
  }

  /// O livro abriu: o fichário aparece.
  void bookOpened() => setLeft(LeftPanel.binder);

  /// O livro fechou: a cortiça, o Roteiro, as Batidas, o fichário e as
  /// notas saem com ele.
  void bookClosed() {
    roteiro = false;
    beats = false;
    if (corkboard) closeCorkboard();
    if (left == LeftPanel.binder || left == LeftPanel.notes) setLeft(null);
  }

  @override
  void notifyListeners() {
    // Uma janela que responde depois de a página sair não deve mexer nela.
    if (_disposed) return;
    super.notifyListeners();
  }

  @override
  void dispose() {
    _disposed = true;
    super.dispose();
  }
}
