// As preferências, em ~/.config/psito-quill/preferencias.json.
import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';

import '../commands/command_registry.dart';
import '../commands/palette_recents.dart';
import '../ui/organisms/binder_section.dart' show BinderSectionIds;
import '../ui/panel_widths.dart';
import '../ui/tokens/themes/families.dart';

class Settings extends ChangeNotifier {
  Settings(this.store) {
    _load();
  }

  /// null: só na memória (testes).
  final File? store;

  String _themeFamily = moderno.id;
  QuillThemeMode _themeMode = QuillThemeMode.sistema;
  ShortcutScheme _shortcuts = ShortcutScheme.wordPt;
  bool _inspector = true;
  bool _keepRecents = true;
  bool _diagnosticLog = false;
  bool _pasteKeepsFormat = true;
  bool _tabIndents = true;
  bool _findInBook = true;
  bool _ribbonCollapsed = false;
  List<String> _recentFonts = const [];
  List<String> _recentSearches = const [];
  List<String> _recentCommands = const [];
  List<String> _emojiRecents = const [];
  int _emojiTone = 0;
  bool _ruler = true;
  String _pageLayout = 'uma';
  bool _zen = false;
  bool _zenFocus = true;
  bool _zenTypewriter = true;
  bool _typewriterSound = false;
  double _typewriterVolume = 0.6;
  String _zenFamily = 'sepia';
  String _rulerUnit = 'cm';
  bool _startScreen = true;
  bool _statusBar = true;
  double _uiScale = 1;
  bool _comfortable = false;
  int _caretWidth = 2;
  bool _caretBlink = true;
  bool _reduceMotion = false;
  String _spellColor = 'vermelho';
  String _zoomOnOpen = '100';
  bool _screenReaderDoc = false;
  bool _autosave = true;
  bool _autoSnapshots = true;
  String _authorName = '';

  /// A família do tema e o modo dela (`families.dart`, D-105). O que a tela
  /// mostra sai do `resolveTheme`, com o brilho do sistema na hora.
  String get themeFamily => _themeFamily;
  set themeFamily(String v) => _set(() => _themeFamily = v);
  QuillThemeMode get themeMode => _themeMode;
  set themeMode(QuillThemeMode v) => _set(() => _themeMode = v);

  /// Fixa a família e o modo de uma variante (o bench e os testes).
  void useTheme(String variantId) => _set(() => _keepTheme(variantId));

  void _keepTheme(String variantId) {
    final t = migrateThemeId(variantId);
    _themeFamily = t.family;
    _themeMode = t.mode;
  }

  ShortcutScheme get shortcuts => _shortcuts;
  set shortcuts(ShortcutScheme v) => _set(() => _shortcuts = v);

  /// O painel Formatar aberto (F10).
  bool get inspector => _inspector;
  set inspector(bool v) => _set(() => _inspector = v);

  /// O Ctrl+V cola com a formatação (M3, D-101; o padrão, como no Word e
  /// no LibreOffice). Falso: só o texto, para quem cola de navegadores o
  /// tempo todo. O Ctrl+Shift+V é sempre só o texto.
  bool get pasteKeepsFormat => _pasteKeepsFormat;
  set pasteKeepsFormat(bool v) => _set(() => _pasteKeepsFormat = v);

  /// O Tab no começo do parágrafo recua (e o Backspace desfaz o recuo feito à
  /// mão), como no Word (D-102). Desligado, o Tab insere a tabulação.
  bool get tabIndents => _tabIndents;
  set tabIndents(bool v) => _set(() => _tabIndents = v);

  /// Guardar no disco os recentes: os arquivos (D-041) e, com a emenda da
  /// Etapa 7, as buscas, os comandos e as fontes. Desligado, as listas valem
  /// só nesta sessão (o `_save` não as grava).
  bool get keepRecents => _keepRecents;
  set keepRecents(bool v) => _set(() => _keepRecents = v);

  /// O registro de diagnóstico (D-118): os erros e os comandos, num arquivo
  /// local e sem dado nenhum de quem escreve. Desligado por padrão.
  bool get diagnosticLog => _diagnosticLog;
  set diagnosticLog(bool v) => _set(() => _diagnosticLog = v);

  /// O "No livro" do painel Localizar (A4): começa ligado e lembra a última
  /// escolha. Não fica na janela de Preferências: é o próprio botão.
  bool get findInBook => _findInBook;
  set findInBook(bool v) => _set(() => _findInBook = v);

  /// A faixa só com as abas (Ctrl+F1).
  bool get ribbonCollapsed => _ribbonCollapsed;
  set ribbonCollapsed(bool v) => _set(() => _ribbonCollapsed = v);

  /// As fontes escolhidas por último, a mais recente primeiro (no máximo 5).
  List<String> get recentFonts => _recentFonts;

  void useFont(String name) => _set(
    () => _recentFonts = [
      name,
      ..._recentFonts.where((f) => f != name),
    ].take(5).toList(),
  );

  /// As últimas buscas e os últimos comandos da busca única (B6): no máximo
  /// 8 de cada, o mais recente primeiro. Só o que a pessoa escolheu entra.
  List<String> get recentSearches => _recentSearches;

  /// Os emojis usados por último (no máximo 24) e o tom de pele escolhido
  /// (0: o amarelo; 1 a 5: do claro ao escuro).
  List<String> get emojiRecents => _emojiRecents;
  int get emojiTone => _emojiTone;
  set emojiTone(int v) => _set(() => _emojiTone = v.clamp(0, 5));
  void addEmojiRecent(String emoji) =>
      _set(() => _emojiRecents = pushRecent(_emojiRecents, emoji, max: 24));

  List<String> get recentCommands => _recentCommands;

  void addRecentSearch(String text) =>
      _set(() => _recentSearches = pushRecent(_recentSearches, text));

  void addRecentCommand(String id) =>
      _set(() => _recentCommands = pushRecent(_recentCommands, id));

  void clearPaletteRecents() => _set(() {
    _recentSearches = const [];
    _recentCommands = const [];
  });

  /// Exibir › Régua (as duas réguas).
  bool get ruler => _ruler;
  set ruler(bool v) => _set(() => _ruler = v);

  /// A disposição das páginas: "uma", "varias" ou "livro" (D-047).
  String get pageLayout => _pageLayout;
  set pageLayout(String v) => _set(() => _pageLayout = v);

  /// O modo zen está aberto. Não é guardado: o Quill abre sempre fora dele.
  bool get zen => _zen;
  set zen(bool v) {
    if (v == _zen) return;
    _zen = v;
    notifyListeners();
  }

  /// No modo zen: o foco no parágrafo e a máquina de escrever.
  bool get zenFocus => _zenFocus;
  set zenFocus(bool v) => _set(() => _zenFocus = v);
  bool get zenTypewriter => _zenTypewriter;
  set zenTypewriter(bool v) => _set(() => _zenTypewriter = v);

  /// Os sons da máquina de escrever (D-095): começam desligados.
  bool get typewriterSound => _typewriterSound;
  set typewriterSound(bool v) => _set(() => _typewriterSound = v);

  /// O volume dos sons, de 0 a 1.
  double get typewriterVolume => _typewriterVolume;
  set typewriterVolume(double v) =>
      _set(() => _typewriterVolume = v.clamp(0, 1));

  /// A família do papel do modo zen; o claro ou o escuro é o do modo.
  String get zenFamily => _zenFamily;
  set zenFamily(String v) => _set(() => _zenFamily = v);

  /// "cm", "mm", "inch" ou "pt".
  String get rulerUnit => _rulerUnit;
  set rulerUnit(String v) => _set(() => _rulerUnit = v);

  /// Sem arquivo para abrir, o Quill abre na tela inicial (os recentes);
  /// desligado, num documento em branco (D-064).
  bool get startScreen => _startScreen;
  set startScreen(bool v) => _set(() => _startScreen = v);

  /// Exibir › Barra de status.
  bool get statusBar => _statusBar;
  set statusBar(bool v) => _set(() => _statusBar = v);

  /// O salvamento automático numa cópia de recuperação (D-073).
  bool get autosave => _autosave;
  set autosave(bool v) => _set(() => _autosave = v);

  /// Um instantâneo automático por dia de cada capítulo do livro (D-081).
  bool get autoSnapshots => _autoSnapshots;
  set autoSnapshots(bool v) => _set(() => _autoSnapshots = v);

  /// O nome nos comentários (D-088). Vazio: o nome da conta do sistema.
  String get authorName => _authorName;
  set authorName(String v) => _set(() => _authorName = v.trim());

  // ------------------------------------------ acessibilidade (D-067) --

  /// O tamanho do texto da interface, por cima do do sistema (1, 1,25, 1,5
  /// ou 2).
  double get uiScale => _uiScale;
  set uiScale(double v) => _set(() => _uiScale = clampUiScale(v));

  /// Botões maiores (a densidade confortável, 44 px).
  bool get comfortable => _comfortable;
  set comfortable(bool v) => _set(() => _comfortable = v);

  /// A espessura do cursor do texto (1, 2 ou 3 px) e se ele pisca.
  int get caretWidth => _caretWidth;
  set caretWidth(int v) => _set(() => _caretWidth = v);
  bool get caretBlink => _caretBlink;
  set caretBlink(bool v) => _set(() => _caretBlink = v);

  /// Sem animações (também segue o do sistema).
  bool get reduceMotion => _reduceMotion;
  set reduceMotion(bool v) => _set(() => _reduceMotion = v);

  /// A cor do ondulado da ortografia: "vermelho", "azul" ou "laranja". Vale
  /// ao abrir o Quill de novo (o motor lê ao ligar, D-067).
  String get spellColor => _spellColor;
  set spellColor(String v) => _set(() => _spellColor = v);

  /// O zoom de um documento ao abrir: "100", "largura" ou "pagina".
  String get zoomOnOpen => _zoomOnOpen;
  set zoomOnOpen(String v) => _set(() => _zoomOnOpen = v);

  /// O texto do documento para o leitor de tela, mesmo sem ele ativo.
  bool get screenReaderDoc => _screenReaderDoc;
  set screenReaderDoc(bool v) => _set(() => _screenReaderDoc = v);

  /// A ortografia (D-093): não verificar as palavras em MAIÚSCULAS, nem as
  /// com números. Vão no perfil do motor ao ligar: valem na próxima vez.
  bool _spellIgnoreUpper = false, _spellIgnoreDigits = false;
  bool get spellIgnoreUpper => _spellIgnoreUpper;
  set spellIgnoreUpper(bool v) => _set(() => _spellIgnoreUpper = v);
  bool get spellIgnoreDigits => _spellIgnoreDigits;
  set spellIgnoreDigits(bool v) => _set(() => _spellIgnoreDigits = v);

  /// Os comandos do acesso rápido, na ordem (os ids do `CommandRegistry`).
  static const defaultQuickAccess = [
    'arquivo.salvar',
    'editar.desfazer',
    'editar.refazer',
  ];
  List<String> _quickAccess = defaultQuickAccess;
  List<String> get quickAccess => _quickAccess;
  set quickAccess(List<String> v) =>
      _set(() => _quickAccess = List.unmodifiable(v));

  /// Os atalhos escolhidos, por cima do jogo: o id e o atalho
  /// (`encodeActivator`; "" tira o do jogo).
  Map<String, String> _customShortcuts = const {};
  Map<String, String> get customShortcuts => _customShortcuts;
  set customShortcuts(Map<String, String> v) =>
      _set(() => _customShortcuts = Map.unmodifiable(v));

  /// As seções do fichário que a pessoa fechou (a sanfona, D-116): os ids
  /// de `BinderSectionIds`. Todas começam abertas.
  Set<String> _binderClosed = BinderSectionIds.closedAtFirst;
  Set<String> get binderClosed => _binderClosed;
  set binderClosed(Set<String> v) =>
      _set(() => _binderClosed = Set.unmodifiable(v));

  /// A largura de cada painel que a pessoa mudou (B1, D-104). Quem nunca
  /// arrastou não está aqui, e segue o padrão do painel.
  final _panelWidths = <PanelId, double>{};
  double panelWidth(PanelId panel) => _panelWidths[panel] ?? panel.standard;

  /// Grava no disco e avisa: quem arrasta chama isto uma vez, ao soltar.
  void setPanelWidth(PanelId panel, double width) {
    final w = _panelValue(width);
    if (w == panelWidth(panel)) return;
    _set(() => _keepPanelWidth(panel, w));
  }

  static double _panelValue(num width) =>
      width.clamp(panelMin, panelMax).roundToDouble();

  void _keepPanelWidth(PanelId panel, double width) => width == panel.standard
      ? _panelWidths.remove(panel)
      : _panelWidths[panel] = width;

  void _set(void Function() change) {
    change();
    _save();
    notifyListeners();
  }

  void _load() {
    final f = store;
    if (f == null) return;
    try {
      final json = jsonDecode(f.readAsStringSync()) as Map<String, dynamic>;
      _loadTheme(json);
      _shortcuts =
          ShortcutScheme.values.asNameMap()[json['atalhos']] ?? _shortcuts;
      _inspector = json['painelFormatar'] as bool? ?? _inspector;
      _keepRecents = json['guardarRecentes'] as bool? ?? _keepRecents;
      _diagnosticLog = json['registroDiagnostico'] as bool? ?? _diagnosticLog;
      _pasteKeepsFormat =
          json['colarComFormatacao'] as bool? ?? _pasteKeepsFormat;
      _tabIndents = json['tabRecua'] as bool? ?? _tabIndents;
      _findInBook = json['buscaNoLivro'] as bool? ?? _findInBook;
      _ribbonCollapsed = json['faixaRecolhida'] as bool? ?? _ribbonCollapsed;
      _binderClosed = Set.unmodifiable(
        (json['ficharioFechadas'] as List<dynamic>?)?.whereType<String>() ??
            _binderClosed,
      );
      _ruler = json['regua'] as bool? ?? _ruler;
      _pageLayout = json['paginas'] as String? ?? _pageLayout;
      _zenFocus = json['zenFoco'] as bool? ?? _zenFocus;
      _zenTypewriter = json['zenMaquina'] as bool? ?? _zenTypewriter;
      _typewriterSound = json['somMaquina'] as bool? ?? _typewriterSound;
      _typewriterVolume =
          ((json['volumeMaquina'] as num?)?.toDouble() ?? _typewriterVolume)
              .clamp(0, 1);
      _rulerUnit = json['unidadeRegua'] as String? ?? _rulerUnit;
      _startScreen = json['telaInicial'] as bool? ?? _startScreen;
      _statusBar = json['barraStatus'] as bool? ?? _statusBar;
      _uiScale = clampUiScale(
        (json['escalaInterface'] as num?)?.toDouble() ?? _uiScale,
      );
      _comfortable = json['botoesMaiores'] as bool? ?? _comfortable;
      _caretWidth = (json['cursorLargura'] as num?)?.toInt() ?? _caretWidth;
      _caretBlink = json['cursorPisca'] as bool? ?? _caretBlink;
      _reduceMotion = json['reduzirMovimento'] as bool? ?? _reduceMotion;
      _spellColor = json['corOrtografia'] as String? ?? _spellColor;
      _zoomOnOpen = json['zoomAoAbrir'] as String? ?? _zoomOnOpen;
      _screenReaderDoc =
          json['documentoLeitorTela'] as bool? ?? _screenReaderDoc;
      _autosave = json['salvamentoAutomatico'] as bool? ?? _autosave;
      _autoSnapshots =
          json['instantaneosAutomaticos'] as bool? ?? _autoSnapshots;
      _authorName = json['nome'] as String? ?? _authorName;
      _emojiTone = ((json['emojiTom'] as num?)?.toInt() ?? _emojiTone).clamp(
        0,
        5,
      );
      // Com o "Guardar recentes" desligado, o que sobrou no disco (de antes)
      // não entra: o próximo salvamento o apaga.
      if (_keepRecents) {
        List<String> strings(String key, int max, List<String> fallback) =>
            (json[key] as List?)?.whereType<String>().take(max).toList() ??
            fallback;
        _recentFonts = strings('fontesRecentes', 5, _recentFonts);
        _recentSearches = strings('buscasRecentes', 8, _recentSearches);
        _recentCommands = strings('comandosRecentes', 8, _recentCommands);
        _emojiRecents = strings('emojisRecentes', 24, _emojiRecents);
      }
      _spellIgnoreUpper =
          json['ortografiaSemMaiusculas'] as bool? ?? _spellIgnoreUpper;
      _spellIgnoreDigits =
          json['ortografiaSemNumeros'] as bool? ?? _spellIgnoreDigits;
      for (final MapEntry(:key, :value)
          in ((json['larguraPaineis'] as Map?) ?? const {}).entries) {
        if (PanelId.values.asNameMap()[key] case final panel?
            when value is num) {
          _keepPanelWidth(panel, _panelValue(value));
        }
      }
      _quickAccess = List.unmodifiable(
        (json['acessoRapido'] as List?)?.whereType<String>().take(12) ??
            _quickAccess,
      );
      _customShortcuts = Map.unmodifiable({
        for (final MapEntry(:key, :value)
            in ((json['atalhosProprios'] as Map?) ?? const {}).entries)
          if (key is String && value is String) key: value,
      });
    } on Object {
      // Sem arquivo ou estragado: os padrões.
    }
  }

  /// As chaves de hoje; sem elas, o 'tema' e o 'zenPapel' de até a Etapa 8,
  /// que são só lidos. Os nomes são outros porque "sepia" e "classico97" são
  /// ao mesmo tempo uma variante e uma família.
  void _loadTheme(Map<String, dynamic> json) {
    if (json['tema'] case final String old) _keepTheme(old);
    if (json['zenPapel'] case final String old) {
      _zenFamily = migrateThemeId(old).family;
    }
    _themeFamily = json['temaFamilia'] as String? ?? _themeFamily;
    _themeMode =
        QuillThemeMode.values.asNameMap()[json['temaModo']] ?? _themeMode;
    _zenFamily = json['zenFamilia'] as String? ?? _zenFamily;
  }

  void _save() {
    final f = store;
    if (f == null) return;
    try {
      f.parent.createSync(recursive: true);
      f.writeAsStringSync(
        const JsonEncoder.withIndent('  ').convert({
          'temaFamilia': _themeFamily,
          'temaModo': _themeMode.name,
          'atalhos': _shortcuts.name,
          'painelFormatar': _inspector,
          'guardarRecentes': _keepRecents,
          'registroDiagnostico': _diagnosticLog,
          'colarComFormatacao': _pasteKeepsFormat,
          'tabRecua': _tabIndents,
          'buscaNoLivro': _findInBook,
          'faixaRecolhida': _ribbonCollapsed,
          'ficharioFechadas': _binderClosed.toList(),
          if (_keepRecents) ...{
            'fontesRecentes': _recentFonts,
            'buscasRecentes': _recentSearches,
            'comandosRecentes': _recentCommands,
            'emojisRecentes': _emojiRecents,
          },
          'emojiTom': _emojiTone,
          'regua': _ruler,
          'paginas': _pageLayout,
          'zenFoco': _zenFocus,
          'zenMaquina': _zenTypewriter,
          'somMaquina': _typewriterSound,
          'volumeMaquina': _typewriterVolume,
          'zenFamilia': _zenFamily,
          'unidadeRegua': _rulerUnit,
          'telaInicial': _startScreen,
          'barraStatus': _statusBar,
          'escalaInterface': _uiScale,
          'botoesMaiores': _comfortable,
          'cursorLargura': _caretWidth,
          'cursorPisca': _caretBlink,
          'reduzirMovimento': _reduceMotion,
          'corOrtografia': _spellColor,
          'zoomAoAbrir': _zoomOnOpen,
          'documentoLeitorTela': _screenReaderDoc,
          'salvamentoAutomatico': _autosave,
          'instantaneosAutomaticos': _autoSnapshots,
          'nome': _authorName,
          'ortografiaSemMaiusculas': _spellIgnoreUpper,
          'ortografiaSemNumeros': _spellIgnoreDigits,
          'acessoRapido': _quickAccess,
          'atalhosProprios': _customShortcuts,
          'larguraPaineis': {
            for (final MapEntry(:key, :value) in _panelWidths.entries)
              key.name: value.round(),
          },
        }),
      );
    } on FileSystemException {
      // Sem onde gravar: vale só para esta sessão.
    }
  }
}

/// Os tamanhos da interface (D-067, B3): de 80 % a 200 %, de 10 em 10.
final List<double> uiScaleSteps = [for (var i = 8; i <= 20; i++) i / 10];

/// O tamanho dentro do que a interface aguenta (um valor à mão, no arquivo, não
/// pode montar uma interface que não cabe na tela).
double clampUiScale(double v) => v.clamp(0.8, 2.0).toDouble();

/// O passo seguinte (ou o anterior) da grade; parado na ponta.
double nextUiScale(double current, {required bool up}) {
  const eps = 1e-6;
  if (up) {
    return uiScaleSteps.firstWhere(
      (s) => s > current + eps,
      orElse: () => uiScaleSteps.last,
    );
  }
  return uiScaleSteps.lastWhere(
    (s) => s < current - eps,
    orElse: () => uiScaleSteps.first,
  );
}

/// O nome completo da conta (o primeiro campo do GECOS no /etc/passwd), ou o
/// login. Lido do disco, nada sai do computador.
String systemUserName() {
  final user = Platform.environment['USER'] ?? '';
  try {
    for (final line in File('/etc/passwd').readAsLinesSync()) {
      final f = line.split(':');
      if (f.length > 4 && f[0] == user) {
        final full = f[4].split(',').first.trim();
        return full.isEmpty ? user : full;
      }
    }
  } on FileSystemException {
    // Sem o arquivo: o login.
  }
  return user;
}
