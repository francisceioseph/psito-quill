import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:intl/intl.dart' as intl;

import 'app_localizations_en.dart';
import 'app_localizations_pt.dart';

// ignore_for_file: type=lint

/// Callers can lookup localized strings with an instance of AppLocalizations
/// returned by `AppLocalizations.of(context)`.
///
/// Applications need to include `AppLocalizations.delegate()` in their app's
/// `localizationDelegates` list, and the locales they support in the app's
/// `supportedLocales` list. For example:
///
/// ```dart
/// import 'gen/app_localizations.dart';
///
/// return MaterialApp(
///   localizationsDelegates: AppLocalizations.localizationsDelegates,
///   supportedLocales: AppLocalizations.supportedLocales,
///   home: MyApplicationHome(),
/// );
/// ```
///
/// ## Update pubspec.yaml
///
/// Please make sure to update your pubspec.yaml to include the following
/// packages:
///
/// ```yaml
/// dependencies:
///   # Internationalization support.
///   flutter_localizations:
///     sdk: flutter
///   intl: any # Use the pinned version from flutter_localizations
///
///   # Rest of dependencies
/// ```
///
/// ## iOS Applications
///
/// iOS applications define key application metadata, including supported
/// locales, in an Info.plist file that is built into the application bundle.
/// To configure the locales supported by your app, you’ll need to edit this
/// file.
///
/// First, open your project’s ios/Runner.xcworkspace Xcode workspace file.
/// Then, in the Project Navigator, open the Info.plist file under the Runner
/// project’s Runner folder.
///
/// Next, select the Information Property List item, select Add Item from the
/// Editor menu, then select Localizations from the pop-up menu.
///
/// Select and expand the newly-created Localizations item then, for each
/// locale your application supports, add a new item and select the locale
/// you wish to add from the pop-up menu in the Value field. This list should
/// be consistent with the languages listed in the AppLocalizations.supportedLocales
/// property.
abstract class AppLocalizations {
  AppLocalizations(String locale)
    : localeName = intl.Intl.canonicalizedLocale(locale.toString());

  final String localeName;

  static AppLocalizations of(BuildContext context) {
    return Localizations.of<AppLocalizations>(context, AppLocalizations)!;
  }

  static const LocalizationsDelegate<AppLocalizations> delegate =
      _AppLocalizationsDelegate();

  /// A list of this localizations delegate along with the default localizations
  /// delegates.
  ///
  /// Returns a list of localizations delegates containing this delegate along with
  /// GlobalMaterialLocalizations.delegate, GlobalCupertinoLocalizations.delegate,
  /// and GlobalWidgetsLocalizations.delegate.
  ///
  /// Additional delegates can be added by appending to this list in
  /// MaterialApp. This list does not have to be used at all if a custom list
  /// of delegates is preferred or required.
  static const List<LocalizationsDelegate<dynamic>> localizationsDelegates =
      <LocalizationsDelegate<dynamic>>[
        delegate,
        GlobalMaterialLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
      ];

  /// A list of this localizations delegate's supported locales.
  static const List<Locale> supportedLocales = <Locale>[
    Locale('en'),
    Locale('pt'),
  ];

  /// No description provided for @appTitle.
  ///
  /// In pt, this message translates to:
  /// **'Psito Quill'**
  String get appTitle;

  /// No description provided for @commandBold.
  ///
  /// In pt, this message translates to:
  /// **'Negrito'**
  String get commandBold;

  /// No description provided for @commandSave.
  ///
  /// In pt, this message translates to:
  /// **'Salvar'**
  String get commandSave;

  /// No description provided for @commandLightMode.
  ///
  /// In pt, this message translates to:
  /// **'Modo claro'**
  String get commandLightMode;

  /// No description provided for @commandDarkMode.
  ///
  /// In pt, this message translates to:
  /// **'Modo escuro'**
  String get commandDarkMode;

  /// No description provided for @documentArea.
  ///
  /// In pt, this message translates to:
  /// **'Documento'**
  String get documentArea;

  /// No description provided for @statusStarting.
  ///
  /// In pt, this message translates to:
  /// **'Ligando o motor…'**
  String get statusStarting;

  /// No description provided for @statusEngineFailed.
  ///
  /// In pt, this message translates to:
  /// **'O motor não ligou: {detail}'**
  String statusEngineFailed(String detail);

  /// No description provided for @statusOpening.
  ///
  /// In pt, this message translates to:
  /// **'Abrindo…'**
  String get statusOpening;

  /// No description provided for @statusNoDocument.
  ///
  /// In pt, this message translates to:
  /// **'Nenhum documento'**
  String get statusNoDocument;

  /// No description provided for @statusSaved.
  ///
  /// In pt, this message translates to:
  /// **'Salvo em {path}'**
  String statusSaved(String path);

  /// No description provided for @statusError.
  ///
  /// In pt, this message translates to:
  /// **'Erro: {detail}'**
  String statusError(String detail);

  /// No description provided for @statusModified.
  ///
  /// In pt, this message translates to:
  /// **'modificado'**
  String get statusModified;

  /// No description provided for @statusMemory.
  ///
  /// In pt, this message translates to:
  /// **'{mb} MB'**
  String statusMemory(int mb);

  /// No description provided for @commandNew.
  ///
  /// In pt, this message translates to:
  /// **'Novo'**
  String get commandNew;

  /// No description provided for @commandOpen.
  ///
  /// In pt, this message translates to:
  /// **'Abrir…'**
  String get commandOpen;

  /// No description provided for @commandSaveAs.
  ///
  /// In pt, this message translates to:
  /// **'Salvar como…'**
  String get commandSaveAs;

  /// No description provided for @commandUndo.
  ///
  /// In pt, this message translates to:
  /// **'Desfazer'**
  String get commandUndo;

  /// No description provided for @commandRedo.
  ///
  /// In pt, this message translates to:
  /// **'Refazer'**
  String get commandRedo;

  /// No description provided for @commandCut.
  ///
  /// In pt, this message translates to:
  /// **'Recortar'**
  String get commandCut;

  /// No description provided for @commandCopy.
  ///
  /// In pt, this message translates to:
  /// **'Copiar'**
  String get commandCopy;

  /// No description provided for @commandPaste.
  ///
  /// In pt, this message translates to:
  /// **'Colar'**
  String get commandPaste;

  /// No description provided for @commandPasteMerged.
  ///
  /// In pt, this message translates to:
  /// **'Colar mesclando a formatação'**
  String get commandPasteMerged;

  /// No description provided for @commandPastePlain.
  ///
  /// In pt, this message translates to:
  /// **'Colar sem formatação'**
  String get commandPastePlain;

  /// No description provided for @pasteOptions.
  ///
  /// In pt, this message translates to:
  /// **'Opções de colar'**
  String get pasteOptions;

  /// No description provided for @pasteKeepFormat.
  ///
  /// In pt, this message translates to:
  /// **'Manter a formatação'**
  String get pasteKeepFormat;

  /// No description provided for @pasteMergeFormat.
  ///
  /// In pt, this message translates to:
  /// **'Mesclar: só negrito, itálico e afins'**
  String get pasteMergeFormat;

  /// No description provided for @pasteTextOnly.
  ///
  /// In pt, this message translates to:
  /// **'Só o texto'**
  String get pasteTextOnly;

  /// No description provided for @pasteOptionsAnnounce.
  ///
  /// In pt, this message translates to:
  /// **'Opções de colar: Ctrl'**
  String get pasteOptionsAnnounce;

  /// No description provided for @pasteMore.
  ///
  /// In pt, this message translates to:
  /// **'Mais formas de colar'**
  String get pasteMore;

  /// No description provided for @prefTabIndents.
  ///
  /// In pt, this message translates to:
  /// **'Tab no começo do parágrafo recua'**
  String get prefTabIndents;

  /// No description provided for @prefTabIndentsNote.
  ///
  /// In pt, this message translates to:
  /// **'Como no Word: o Tab no começo de um parágrafo com texto recua a primeira linha, e o Backspace desfaz o recuo feito assim. No meio do texto, o Tab insere a tabulação. Desligado, o Tab sempre insere a tabulação.'**
  String get prefTabIndentsNote;

  /// No description provided for @prefPasteKeepsFormat.
  ///
  /// In pt, this message translates to:
  /// **'Colar com a formatação (Ctrl+V)'**
  String get prefPasteKeepsFormat;

  /// No description provided for @prefPasteKeepsFormatNote.
  ///
  /// In pt, this message translates to:
  /// **'Desligado, o Ctrl+V cola só o texto, e a escolha ao lado do cursor oferece manter a formatação. O Ctrl+Shift+V é sempre só o texto.'**
  String get prefPasteKeepsFormatNote;

  /// No description provided for @commandSelectAll.
  ///
  /// In pt, this message translates to:
  /// **'Selecionar tudo'**
  String get commandSelectAll;

  /// No description provided for @commandItalic.
  ///
  /// In pt, this message translates to:
  /// **'Itálico'**
  String get commandItalic;

  /// No description provided for @commandUnderline.
  ///
  /// In pt, this message translates to:
  /// **'Sublinhado'**
  String get commandUnderline;

  /// No description provided for @commandStrikeout.
  ///
  /// In pt, this message translates to:
  /// **'Tachado'**
  String get commandStrikeout;

  /// No description provided for @commandAlignLeft.
  ///
  /// In pt, this message translates to:
  /// **'Alinhar à esquerda'**
  String get commandAlignLeft;

  /// No description provided for @commandAlignCenter.
  ///
  /// In pt, this message translates to:
  /// **'Centralizar'**
  String get commandAlignCenter;

  /// No description provided for @commandAlignRight.
  ///
  /// In pt, this message translates to:
  /// **'Alinhar à direita'**
  String get commandAlignRight;

  /// No description provided for @commandJustify.
  ///
  /// In pt, this message translates to:
  /// **'Justificar'**
  String get commandJustify;

  /// No description provided for @commandBullets.
  ///
  /// In pt, this message translates to:
  /// **'Marcadores'**
  String get commandBullets;

  /// No description provided for @commandNumbering.
  ///
  /// In pt, this message translates to:
  /// **'Numeração'**
  String get commandNumbering;

  /// No description provided for @commandZoomIn.
  ///
  /// In pt, this message translates to:
  /// **'Aumentar o zoom'**
  String get commandZoomIn;

  /// No description provided for @commandZoomOut.
  ///
  /// In pt, this message translates to:
  /// **'Diminuir o zoom'**
  String get commandZoomOut;

  /// No description provided for @commandZoomReset.
  ///
  /// In pt, this message translates to:
  /// **'Zoom em 100%'**
  String get commandZoomReset;

  /// No description provided for @commandUiBigger.
  ///
  /// In pt, this message translates to:
  /// **'Aumentar a interface'**
  String get commandUiBigger;

  /// No description provided for @commandUiSmaller.
  ///
  /// In pt, this message translates to:
  /// **'Diminuir a interface'**
  String get commandUiSmaller;

  /// No description provided for @commandUiNormal.
  ///
  /// In pt, this message translates to:
  /// **'Interface no tamanho normal'**
  String get commandUiNormal;

  /// No description provided for @styleDefault.
  ///
  /// In pt, this message translates to:
  /// **'Padrão'**
  String get styleDefault;

  /// No description provided for @styleBody.
  ///
  /// In pt, this message translates to:
  /// **'Corpo de texto'**
  String get styleBody;

  /// No description provided for @styleTitle.
  ///
  /// In pt, this message translates to:
  /// **'Título do livro'**
  String get styleTitle;

  /// No description provided for @styleSubtitle.
  ///
  /// In pt, this message translates to:
  /// **'Subtítulo'**
  String get styleSubtitle;

  /// No description provided for @styleHeading.
  ///
  /// In pt, this message translates to:
  /// **'Título {level}'**
  String styleHeading(int level);

  /// No description provided for @styleQuote.
  ///
  /// In pt, this message translates to:
  /// **'Citação'**
  String get styleQuote;

  /// No description provided for @ribbonFile.
  ///
  /// In pt, this message translates to:
  /// **'Arquivo'**
  String get ribbonFile;

  /// No description provided for @ribbonHome.
  ///
  /// In pt, this message translates to:
  /// **'Início'**
  String get ribbonHome;

  /// No description provided for @groupClipboard.
  ///
  /// In pt, this message translates to:
  /// **'Área de transferência'**
  String get groupClipboard;

  /// No description provided for @groupStyles.
  ///
  /// In pt, this message translates to:
  /// **'Estilos'**
  String get groupStyles;

  /// No description provided for @groupFont.
  ///
  /// In pt, this message translates to:
  /// **'Fonte'**
  String get groupFont;

  /// No description provided for @groupParagraph.
  ///
  /// In pt, this message translates to:
  /// **'Parágrafo'**
  String get groupParagraph;

  /// No description provided for @fieldStyle.
  ///
  /// In pt, this message translates to:
  /// **'Estilo de parágrafo'**
  String get fieldStyle;

  /// No description provided for @fieldFont.
  ///
  /// In pt, this message translates to:
  /// **'Fonte'**
  String get fieldFont;

  /// No description provided for @fieldFontSize.
  ///
  /// In pt, this message translates to:
  /// **'Tamanho da fonte'**
  String get fieldFontSize;

  /// No description provided for @fileBack.
  ///
  /// In pt, this message translates to:
  /// **'Voltar ao documento'**
  String get fileBack;

  /// No description provided for @recentTitle.
  ///
  /// In pt, this message translates to:
  /// **'Recentes'**
  String get recentTitle;

  /// No description provided for @recentEmpty.
  ///
  /// In pt, this message translates to:
  /// **'Nenhum arquivo recente.'**
  String get recentEmpty;

  /// No description provided for @preferencesTitle.
  ///
  /// In pt, this message translates to:
  /// **'Preferências'**
  String get preferencesTitle;

  /// No description provided for @prefTheme.
  ///
  /// In pt, this message translates to:
  /// **'Tema'**
  String get prefTheme;

  /// No description provided for @prefShortcuts.
  ///
  /// In pt, this message translates to:
  /// **'Atalhos de teclado'**
  String get prefShortcuts;

  /// No description provided for @prefPrivacy.
  ///
  /// In pt, this message translates to:
  /// **'Privacidade'**
  String get prefPrivacy;

  /// No description provided for @prefKeepRecents.
  ///
  /// In pt, this message translates to:
  /// **'Guardar os recentes (arquivos, buscas, comandos e fontes)'**
  String get prefKeepRecents;

  /// No description provided for @prefPrivacyNote.
  ///
  /// In pt, this message translates to:
  /// **'Nada sai deste computador: sem rede e sem telemetria.'**
  String get prefPrivacyNote;

  /// No description provided for @prefDiagnostics.
  ///
  /// In pt, this message translates to:
  /// **'Registro de diagnóstico'**
  String get prefDiagnostics;

  /// No description provided for @prefDiagnosticsNote.
  ///
  /// In pt, this message translates to:
  /// **'Para achar defeitos: os erros do programa e os comandos usados, num arquivo deste computador. Nunca o texto, os nomes dos arquivos e livros, o seu nome nem a data. Uma sessão sem problemas se apaga ao fechar.'**
  String get prefDiagnosticsNote;

  /// No description provided for @prefDiagnosticsMark.
  ///
  /// In pt, this message translates to:
  /// **'Algo deu errado agora'**
  String get prefDiagnosticsMark;

  /// No description provided for @prefDiagnosticsMarked.
  ///
  /// In pt, this message translates to:
  /// **'Anotado: esta sessão fica guardada'**
  String get prefDiagnosticsMarked;

  /// No description provided for @prefDiagnosticsFolder.
  ///
  /// In pt, this message translates to:
  /// **'Abrir a pasta dos registros'**
  String get prefDiagnosticsFolder;

  /// No description provided for @prefDiagnosticsDelete.
  ///
  /// In pt, this message translates to:
  /// **'Apagar os registros guardados'**
  String get prefDiagnosticsDelete;

  /// No description provided for @schemeWordPt.
  ///
  /// In pt, this message translates to:
  /// **'Word em português (Ctrl+N negrito, Ctrl+B salvar)'**
  String get schemeWordPt;

  /// No description provided for @schemeWordEn.
  ///
  /// In pt, this message translates to:
  /// **'Word em inglês (Ctrl+B negrito, Ctrl+S salvar)'**
  String get schemeWordEn;

  /// No description provided for @themeClaro.
  ///
  /// In pt, this message translates to:
  /// **'Claro'**
  String get themeClaro;

  /// No description provided for @themeEscuro.
  ///
  /// In pt, this message translates to:
  /// **'Escuro'**
  String get themeEscuro;

  /// No description provided for @readOnlyBanner.
  ///
  /// In pt, this message translates to:
  /// **'Só leitura: {owner} está com este arquivo aberto. Para editar, salve uma cópia.'**
  String readOnlyBanner(String owner);

  /// No description provided for @readOnlySaveCopy.
  ///
  /// In pt, this message translates to:
  /// **'Salvar uma cópia…'**
  String get readOnlySaveCopy;

  /// No description provided for @unsavedTitle.
  ///
  /// In pt, this message translates to:
  /// **'Salvar as alterações?'**
  String get unsavedTitle;

  /// No description provided for @unsavedBody.
  ///
  /// In pt, this message translates to:
  /// **'“{name}” tem alterações que ainda não foram salvas.'**
  String unsavedBody(String name);

  /// No description provided for @unsavedSave.
  ///
  /// In pt, this message translates to:
  /// **'Salvar'**
  String get unsavedSave;

  /// No description provided for @unsavedDiscard.
  ///
  /// In pt, this message translates to:
  /// **'Não salvar'**
  String get unsavedDiscard;

  /// No description provided for @unsavedCancel.
  ///
  /// In pt, this message translates to:
  /// **'Cancelar'**
  String get unsavedCancel;

  /// No description provided for @renameUnsavedTitle.
  ///
  /// In pt, this message translates to:
  /// **'Salvar e renomear o arquivo?'**
  String get renameUnsavedTitle;

  /// No description provided for @renameUnsavedBody.
  ///
  /// In pt, this message translates to:
  /// **'“{name}” tem alterações que ainda não foram salvas. Para o arquivo seguir o novo título, o capítulo é salvo antes. Sem salvar, o arquivo fica com o nome antigo até a aba fechar.'**
  String renameUnsavedBody(String name);

  /// No description provided for @renameUnsavedSave.
  ///
  /// In pt, this message translates to:
  /// **'Salvar e renomear'**
  String get renameUnsavedSave;

  /// No description provided for @renameUnsavedLater.
  ///
  /// In pt, this message translates to:
  /// **'Agora não'**
  String get renameUnsavedLater;

  /// No description provided for @outsideTitle.
  ///
  /// In pt, this message translates to:
  /// **'“{name}” mudou fora do Quill'**
  String outsideTitle(String name);

  /// No description provided for @outsideBodyBook.
  ///
  /// In pt, this message translates to:
  /// **'Outro programa gravou neste arquivo, e você tem alterações que ainda não salvou. Escolha qual texto fica. O outro vira um instantâneo do capítulo.'**
  String get outsideBodyBook;

  /// No description provided for @outsideBodyFile.
  ///
  /// In pt, this message translates to:
  /// **'Outro programa gravou neste arquivo, e você tem alterações que ainda não salvou. Escolha qual texto fica. O outro fica guardado num arquivo ao lado deste.'**
  String get outsideBodyFile;

  /// No description provided for @outsideKeepMine.
  ///
  /// In pt, this message translates to:
  /// **'Ficar com o meu'**
  String get outsideKeepMine;

  /// No description provided for @outsideUseTheirs.
  ///
  /// In pt, this message translates to:
  /// **'Usar o do arquivo'**
  String get outsideUseTheirs;

  /// No description provided for @outsideLater.
  ///
  /// In pt, this message translates to:
  /// **'Decidir depois'**
  String get outsideLater;

  /// No description provided for @outsideTheirs.
  ///
  /// In pt, this message translates to:
  /// **'Mudado por fora'**
  String get outsideTheirs;

  /// No description provided for @outsideMine.
  ///
  /// In pt, this message translates to:
  /// **'Antes da mudança de fora'**
  String get outsideMine;

  /// No description provided for @outsideReloaded.
  ///
  /// In pt, this message translates to:
  /// **'O arquivo mudou fora do Quill, e o texto novo já está na tela.'**
  String get outsideReloaded;

  /// No description provided for @outsideFailed.
  ///
  /// In pt, this message translates to:
  /// **'Não deu para guardar os dois textos. Nada foi salvo nem trocado.'**
  String get outsideFailed;

  /// No description provided for @foreignFormatTitle.
  ///
  /// In pt, this message translates to:
  /// **'Salvar em {format}?'**
  String foreignFormatTitle(String format);

  /// No description provided for @foreignFormatBody.
  ///
  /// In pt, this message translates to:
  /// **'“{name}” vai ser salvo em {format}. Nesse formato, o que só o ODT guarda pode se perder: as marcas do Quill, os campos e as cenas.'**
  String foreignFormatBody(String name, String format);

  /// No description provided for @foreignFormatKeep.
  ///
  /// In pt, this message translates to:
  /// **'Manter {format}'**
  String foreignFormatKeep(String format);

  /// No description provided for @foreignFormatUseOdt.
  ///
  /// In pt, this message translates to:
  /// **'Salvar em ODT…'**
  String get foreignFormatUseOdt;

  /// No description provided for @saveDialogTitle.
  ///
  /// In pt, this message translates to:
  /// **'Salvar como'**
  String get saveDialogTitle;

  /// No description provided for @saveDialogAccept.
  ///
  /// In pt, this message translates to:
  /// **'Salvar'**
  String get saveDialogAccept;

  /// No description provided for @untitled.
  ///
  /// In pt, this message translates to:
  /// **'Documento sem título'**
  String get untitled;

  /// No description provided for @windowTitle.
  ///
  /// In pt, this message translates to:
  /// **'{name} — Psito Quill'**
  String windowTitle(String name);

  /// No description provided for @windowTitleModified.
  ///
  /// In pt, this message translates to:
  /// **'• {name} — Psito Quill'**
  String windowTitleModified(String name);

  /// No description provided for @windowTitleReadOnly.
  ///
  /// In pt, this message translates to:
  /// **'{name} (só leitura) — Psito Quill'**
  String windowTitleReadOnly(String name);

  /// No description provided for @fileTypeDocuments.
  ///
  /// In pt, this message translates to:
  /// **'Documentos (ODT, DOCX)'**
  String get fileTypeDocuments;

  /// No description provided for @formatOdt.
  ///
  /// In pt, this message translates to:
  /// **'Documento ODF (.odt)'**
  String get formatOdt;

  /// No description provided for @formatDocx.
  ///
  /// In pt, this message translates to:
  /// **'Documento do Word (.docx)'**
  String get formatDocx;

  /// No description provided for @statusPage.
  ///
  /// In pt, this message translates to:
  /// **'Página {page} de {pages}'**
  String statusPage(int page, int pages);

  /// No description provided for @statusWords.
  ///
  /// In pt, this message translates to:
  /// **'{count, plural, =1{1 palavra} other{{count} palavras}}'**
  String statusWords(int count);

  /// No description provided for @statusWordsSelected.
  ///
  /// In pt, this message translates to:
  /// **'{count, plural, =1{1 palavra selecionada} other{{count} palavras selecionadas}}'**
  String statusWordsSelected(int count);

  /// No description provided for @statusZoom.
  ///
  /// In pt, this message translates to:
  /// **'{percent} %'**
  String statusZoom(int percent);

  /// No description provided for @statusReadOnly.
  ///
  /// In pt, this message translates to:
  /// **'só leitura'**
  String get statusReadOnly;

  /// No description provided for @statusOpenFailed.
  ///
  /// In pt, this message translates to:
  /// **'Não foi possível abrir {name}: {detail}'**
  String statusOpenFailed(String name, String detail);

  /// No description provided for @commandFind.
  ///
  /// In pt, this message translates to:
  /// **'Localizar'**
  String get commandFind;

  /// No description provided for @commandReplace.
  ///
  /// In pt, this message translates to:
  /// **'Substituir'**
  String get commandReplace;

  /// No description provided for @commandPalette.
  ///
  /// In pt, this message translates to:
  /// **'Pesquisar'**
  String get commandPalette;

  /// No description provided for @commandInspector.
  ///
  /// In pt, this message translates to:
  /// **'Painel Formatar'**
  String get commandInspector;

  /// No description provided for @commandRevealFormatting.
  ///
  /// In pt, this message translates to:
  /// **'Revelar formatação'**
  String get commandRevealFormatting;

  /// No description provided for @commandFormattingMarks.
  ///
  /// In pt, this message translates to:
  /// **'Marcas de formatação'**
  String get commandFormattingMarks;

  /// No description provided for @commandSpellOnline.
  ///
  /// In pt, this message translates to:
  /// **'Ortografia automática'**
  String get commandSpellOnline;

  /// No description provided for @commandInsertImage.
  ///
  /// In pt, this message translates to:
  /// **'Imagem…'**
  String get commandInsertImage;

  /// No description provided for @commandInsertTable.
  ///
  /// In pt, this message translates to:
  /// **'Tabela…'**
  String get commandInsertTable;

  /// No description provided for @commandPageBreak.
  ///
  /// In pt, this message translates to:
  /// **'Quebra de página'**
  String get commandPageBreak;

  /// No description provided for @commandIndentMore.
  ///
  /// In pt, this message translates to:
  /// **'Aumentar recuo'**
  String get commandIndentMore;

  /// No description provided for @commandIndentLess.
  ///
  /// In pt, this message translates to:
  /// **'Diminuir recuo'**
  String get commandIndentLess;

  /// No description provided for @commandLineSpacing1.
  ///
  /// In pt, this message translates to:
  /// **'Entrelinhas simples'**
  String get commandLineSpacing1;

  /// No description provided for @commandLineSpacing15.
  ///
  /// In pt, this message translates to:
  /// **'Entrelinhas 1,5'**
  String get commandLineSpacing15;

  /// No description provided for @commandLineSpacing2.
  ///
  /// In pt, this message translates to:
  /// **'Entrelinhas duplo'**
  String get commandLineSpacing2;

  /// No description provided for @commandSpaceMore.
  ///
  /// In pt, this message translates to:
  /// **'Mais espaço entre parágrafos'**
  String get commandSpaceMore;

  /// No description provided for @commandSpaceLess.
  ///
  /// In pt, this message translates to:
  /// **'Menos espaço entre parágrafos'**
  String get commandSpaceLess;

  /// No description provided for @commandSuperscript.
  ///
  /// In pt, this message translates to:
  /// **'Sobrescrito'**
  String get commandSuperscript;

  /// No description provided for @commandSubscript.
  ///
  /// In pt, this message translates to:
  /// **'Subscrito'**
  String get commandSubscript;

  /// No description provided for @commandClearFormatting.
  ///
  /// In pt, this message translates to:
  /// **'Limpar formatação direta'**
  String get commandClearFormatting;

  /// No description provided for @commandNewStyle.
  ///
  /// In pt, this message translates to:
  /// **'Novo estilo a partir da seleção…'**
  String get commandNewStyle;

  /// No description provided for @commandUpdateStyle.
  ///
  /// In pt, this message translates to:
  /// **'Atualizar estilo pela seleção'**
  String get commandUpdateStyle;

  /// No description provided for @commandManageStyles.
  ///
  /// In pt, this message translates to:
  /// **'Gerenciar estilos…'**
  String get commandManageStyles;

  /// No description provided for @commandRowAbove.
  ///
  /// In pt, this message translates to:
  /// **'Inserir linha acima'**
  String get commandRowAbove;

  /// No description provided for @commandRowBelow.
  ///
  /// In pt, this message translates to:
  /// **'Inserir linha abaixo'**
  String get commandRowBelow;

  /// No description provided for @commandColumnLeft.
  ///
  /// In pt, this message translates to:
  /// **'Inserir coluna à esquerda'**
  String get commandColumnLeft;

  /// No description provided for @commandColumnRight.
  ///
  /// In pt, this message translates to:
  /// **'Inserir coluna à direita'**
  String get commandColumnRight;

  /// No description provided for @commandDeleteRow.
  ///
  /// In pt, this message translates to:
  /// **'Excluir linha'**
  String get commandDeleteRow;

  /// No description provided for @commandDeleteColumn.
  ///
  /// In pt, this message translates to:
  /// **'Excluir coluna'**
  String get commandDeleteColumn;

  /// No description provided for @commandDeleteTable.
  ///
  /// In pt, this message translates to:
  /// **'Excluir tabela'**
  String get commandDeleteTable;

  /// No description provided for @commandMergeCells.
  ///
  /// In pt, this message translates to:
  /// **'Mesclar células'**
  String get commandMergeCells;

  /// No description provided for @commandPortrait.
  ///
  /// In pt, this message translates to:
  /// **'Retrato'**
  String get commandPortrait;

  /// No description provided for @commandLandscape.
  ///
  /// In pt, this message translates to:
  /// **'Paisagem'**
  String get commandLandscape;

  /// No description provided for @commandWrapOff.
  ///
  /// In pt, this message translates to:
  /// **'Acima e abaixo do texto'**
  String get commandWrapOff;

  /// No description provided for @commandWrapIdeal.
  ///
  /// In pt, this message translates to:
  /// **'Texto em volta'**
  String get commandWrapIdeal;

  /// No description provided for @commandWrapThrough.
  ///
  /// In pt, this message translates to:
  /// **'Atrás do texto'**
  String get commandWrapThrough;

  /// No description provided for @commandImageLeft.
  ///
  /// In pt, this message translates to:
  /// **'Imagem à esquerda'**
  String get commandImageLeft;

  /// No description provided for @commandImageCenter.
  ///
  /// In pt, this message translates to:
  /// **'Imagem no centro'**
  String get commandImageCenter;

  /// No description provided for @commandImageRight.
  ///
  /// In pt, this message translates to:
  /// **'Imagem à direita'**
  String get commandImageRight;

  /// No description provided for @commandAbout.
  ///
  /// In pt, this message translates to:
  /// **'Sobre o Psito Quill'**
  String get commandAbout;

  /// No description provided for @ribbonInsert.
  ///
  /// In pt, this message translates to:
  /// **'Inserir'**
  String get ribbonInsert;

  /// No description provided for @ribbonLayout.
  ///
  /// In pt, this message translates to:
  /// **'Layout'**
  String get ribbonLayout;

  /// No description provided for @ribbonReview.
  ///
  /// In pt, this message translates to:
  /// **'Revisão'**
  String get ribbonReview;

  /// No description provided for @ribbonView.
  ///
  /// In pt, this message translates to:
  /// **'Exibir'**
  String get ribbonView;

  /// No description provided for @ribbonTable.
  ///
  /// In pt, this message translates to:
  /// **'Tabela'**
  String get ribbonTable;

  /// No description provided for @ribbonImage.
  ///
  /// In pt, this message translates to:
  /// **'Imagem'**
  String get ribbonImage;

  /// No description provided for @groupPages.
  ///
  /// In pt, this message translates to:
  /// **'Páginas'**
  String get groupPages;

  /// No description provided for @groupTables.
  ///
  /// In pt, this message translates to:
  /// **'Tabelas'**
  String get groupTables;

  /// No description provided for @groupIllustrations.
  ///
  /// In pt, this message translates to:
  /// **'Ilustrações'**
  String get groupIllustrations;

  /// No description provided for @groupPageSetup.
  ///
  /// In pt, this message translates to:
  /// **'Configurar página'**
  String get groupPageSetup;

  /// No description provided for @groupProofing.
  ///
  /// In pt, this message translates to:
  /// **'Revisão de texto'**
  String get groupProofing;

  /// No description provided for @groupShow.
  ///
  /// In pt, this message translates to:
  /// **'Mostrar'**
  String get groupShow;

  /// No description provided for @groupZoom.
  ///
  /// In pt, this message translates to:
  /// **'Zoom'**
  String get groupZoom;

  /// No description provided for @groupRowsColumns.
  ///
  /// In pt, this message translates to:
  /// **'Linhas e colunas'**
  String get groupRowsColumns;

  /// No description provided for @groupMerge.
  ///
  /// In pt, this message translates to:
  /// **'Mesclar'**
  String get groupMerge;

  /// No description provided for @groupArrange.
  ///
  /// In pt, this message translates to:
  /// **'Disposição'**
  String get groupArrange;

  /// No description provided for @groupEditing.
  ///
  /// In pt, this message translates to:
  /// **'Edição'**
  String get groupEditing;

  /// No description provided for @groupSpacing.
  ///
  /// In pt, this message translates to:
  /// **'Espaçamento'**
  String get groupSpacing;

  /// No description provided for @fieldPageSize.
  ///
  /// In pt, this message translates to:
  /// **'Tamanho'**
  String get fieldPageSize;

  /// No description provided for @fieldMargins.
  ///
  /// In pt, this message translates to:
  /// **'Margens'**
  String get fieldMargins;

  /// No description provided for @pageSizeA4.
  ///
  /// In pt, this message translates to:
  /// **'A4'**
  String get pageSizeA4;

  /// No description provided for @pageSizeA5.
  ///
  /// In pt, this message translates to:
  /// **'A5'**
  String get pageSizeA5;

  /// No description provided for @pageSizeLetter.
  ///
  /// In pt, this message translates to:
  /// **'Carta'**
  String get pageSizeLetter;

  /// No description provided for @pageSizeBook6x9.
  ///
  /// In pt, this message translates to:
  /// **'Livro 6 × 9 pol.'**
  String get pageSizeBook6x9;

  /// No description provided for @pageSizeBook55x85.
  ///
  /// In pt, this message translates to:
  /// **'Livro 5,5 × 8,5 pol.'**
  String get pageSizeBook55x85;

  /// No description provided for @marginsNormal.
  ///
  /// In pt, this message translates to:
  /// **'Normal (2,5 cm)'**
  String get marginsNormal;

  /// No description provided for @marginsNarrow.
  ///
  /// In pt, this message translates to:
  /// **'Estreita (1,27 cm)'**
  String get marginsNarrow;

  /// No description provided for @marginsAbnt.
  ///
  /// In pt, this message translates to:
  /// **'ABNT (3 e 2 cm)'**
  String get marginsAbnt;

  /// No description provided for @marginsWide.
  ///
  /// In pt, this message translates to:
  /// **'Larga (5 cm dos lados)'**
  String get marginsWide;

  /// No description provided for @findField.
  ///
  /// In pt, this message translates to:
  /// **'Localizar'**
  String get findField;

  /// No description provided for @replaceField.
  ///
  /// In pt, this message translates to:
  /// **'Substituir por'**
  String get replaceField;

  /// No description provided for @findNext.
  ///
  /// In pt, this message translates to:
  /// **'Próxima'**
  String get findNext;

  /// No description provided for @findPrevious.
  ///
  /// In pt, this message translates to:
  /// **'Anterior'**
  String get findPrevious;

  /// No description provided for @findAll.
  ///
  /// In pt, this message translates to:
  /// **'Todas'**
  String get findAll;

  /// No description provided for @replaceOne.
  ///
  /// In pt, this message translates to:
  /// **'Substituir'**
  String get replaceOne;

  /// No description provided for @replaceAll.
  ///
  /// In pt, this message translates to:
  /// **'Substituir todas'**
  String get replaceAll;

  /// No description provided for @replaceBook.
  ///
  /// In pt, this message translates to:
  /// **'Substituir no livro'**
  String get replaceBook;

  /// No description provided for @replaceBookAsk.
  ///
  /// In pt, this message translates to:
  /// **'Trocar “{find}” por “{replacement}”: {hits}. Os capítulos abertos com alterações são salvos, e cada um guarda antes um instantâneo “Antes de substituir”. O Ctrl+Z não desfaz: para voltar, restaure o instantâneo.'**
  String replaceBookAsk(String hits, String find, String replacement);

  /// No description provided for @replaceBookErase.
  ///
  /// In pt, this message translates to:
  /// **'Apagar “{find}”: {hits}. Os capítulos abertos com alterações são salvos, e cada um guarda antes um instantâneo “Antes de substituir”. O Ctrl+Z não desfaz: para voltar, restaure o instantâneo.'**
  String replaceBookErase(String hits, String find);

  /// No description provided for @replaceBookSnapshot.
  ///
  /// In pt, this message translates to:
  /// **'Antes de substituir'**
  String get replaceBookSnapshot;

  /// No description provided for @replaceBookDone.
  ///
  /// In pt, this message translates to:
  /// **'Substituído: {hits}.'**
  String replaceBookDone(String hits);

  /// No description provided for @replaceBookLeft.
  ///
  /// In pt, this message translates to:
  /// **'Ficaram como estavam: {titles}.'**
  String replaceBookLeft(String titles);

  /// No description provided for @replaceBookFailed.
  ///
  /// In pt, this message translates to:
  /// **'Nada mudou: não deu para salvar ou ler os capítulos.'**
  String get replaceBookFailed;

  /// No description provided for @findMatchCase.
  ///
  /// In pt, this message translates to:
  /// **'Diferenciar maiúsculas'**
  String get findMatchCase;

  /// No description provided for @findWholeWord.
  ///
  /// In pt, this message translates to:
  /// **'Palavra inteira'**
  String get findWholeWord;

  /// No description provided for @findRegex.
  ///
  /// In pt, this message translates to:
  /// **'Expressão regular'**
  String get findRegex;

  /// No description provided for @findClose.
  ///
  /// In pt, this message translates to:
  /// **'Fechar a busca'**
  String get findClose;

  /// No description provided for @findNotFound.
  ///
  /// In pt, this message translates to:
  /// **'Nada encontrado'**
  String get findNotFound;

  /// No description provided for @paletteHint.
  ///
  /// In pt, this message translates to:
  /// **'Uma palavra do texto ou um comando'**
  String get paletteHint;

  /// No description provided for @paletteEmpty.
  ///
  /// In pt, this message translates to:
  /// **'Nada encontrado'**
  String get paletteEmpty;

  /// No description provided for @inspectorTitle.
  ///
  /// In pt, this message translates to:
  /// **'Formatar'**
  String get inspectorTitle;

  /// No description provided for @sectionCharacter.
  ///
  /// In pt, this message translates to:
  /// **'Caractere'**
  String get sectionCharacter;

  /// No description provided for @sectionParagraph.
  ///
  /// In pt, this message translates to:
  /// **'Parágrafo'**
  String get sectionParagraph;

  /// No description provided for @sectionPage.
  ///
  /// In pt, this message translates to:
  /// **'Página'**
  String get sectionPage;

  /// No description provided for @sectionImage.
  ///
  /// In pt, this message translates to:
  /// **'Imagem'**
  String get sectionImage;

  /// No description provided for @sectionTable.
  ///
  /// In pt, this message translates to:
  /// **'Tabela'**
  String get sectionTable;

  /// No description provided for @sectionReveal.
  ///
  /// In pt, this message translates to:
  /// **'Revelar formatação'**
  String get sectionReveal;

  /// No description provided for @sectionStyles.
  ///
  /// In pt, this message translates to:
  /// **'Estilos'**
  String get sectionStyles;

  /// No description provided for @fieldFontColor.
  ///
  /// In pt, this message translates to:
  /// **'Cor da fonte'**
  String get fieldFontColor;

  /// No description provided for @fieldHighlight.
  ///
  /// In pt, this message translates to:
  /// **'Realce'**
  String get fieldHighlight;

  /// No description provided for @colorAutomatic.
  ///
  /// In pt, this message translates to:
  /// **'Automática'**
  String get colorAutomatic;

  /// No description provided for @highlightNone.
  ///
  /// In pt, this message translates to:
  /// **'Sem realce'**
  String get highlightNone;

  /// No description provided for @fieldIndentLeft.
  ///
  /// In pt, this message translates to:
  /// **'Recuo à esquerda'**
  String get fieldIndentLeft;

  /// No description provided for @fieldIndentRight.
  ///
  /// In pt, this message translates to:
  /// **'Recuo à direita'**
  String get fieldIndentRight;

  /// No description provided for @fieldIndentFirst.
  ///
  /// In pt, this message translates to:
  /// **'Primeira linha'**
  String get fieldIndentFirst;

  /// No description provided for @fieldSpacing.
  ///
  /// In pt, this message translates to:
  /// **'Espaço antes e depois'**
  String get fieldSpacing;

  /// No description provided for @fieldLineSpacing.
  ///
  /// In pt, this message translates to:
  /// **'Entrelinhas'**
  String get fieldLineSpacing;

  /// No description provided for @fieldOrientation.
  ///
  /// In pt, this message translates to:
  /// **'Orientação'**
  String get fieldOrientation;

  /// No description provided for @colorBlack.
  ///
  /// In pt, this message translates to:
  /// **'Preto'**
  String get colorBlack;

  /// No description provided for @colorGray.
  ///
  /// In pt, this message translates to:
  /// **'Cinza'**
  String get colorGray;

  /// No description provided for @colorRed.
  ///
  /// In pt, this message translates to:
  /// **'Vermelho'**
  String get colorRed;

  /// No description provided for @colorOrange.
  ///
  /// In pt, this message translates to:
  /// **'Laranja'**
  String get colorOrange;

  /// No description provided for @colorYellow.
  ///
  /// In pt, this message translates to:
  /// **'Amarelo'**
  String get colorYellow;

  /// No description provided for @colorGreen.
  ///
  /// In pt, this message translates to:
  /// **'Verde'**
  String get colorGreen;

  /// No description provided for @colorBlue.
  ///
  /// In pt, this message translates to:
  /// **'Azul'**
  String get colorBlue;

  /// No description provided for @colorPurple.
  ///
  /// In pt, this message translates to:
  /// **'Roxo'**
  String get colorPurple;

  /// No description provided for @revealParagraphStyle.
  ///
  /// In pt, this message translates to:
  /// **'Estilo de parágrafo'**
  String get revealParagraphStyle;

  /// No description provided for @revealFont.
  ///
  /// In pt, this message translates to:
  /// **'Fonte'**
  String get revealFont;

  /// No description provided for @revealEffects.
  ///
  /// In pt, this message translates to:
  /// **'Efeitos'**
  String get revealEffects;

  /// No description provided for @revealAlignment.
  ///
  /// In pt, this message translates to:
  /// **'Alinhamento'**
  String get revealAlignment;

  /// No description provided for @revealIndents.
  ///
  /// In pt, this message translates to:
  /// **'Recuos'**
  String get revealIndents;

  /// No description provided for @revealSpacing.
  ///
  /// In pt, this message translates to:
  /// **'Espaço antes e depois'**
  String get revealSpacing;

  /// No description provided for @revealLineSpacing.
  ///
  /// In pt, this message translates to:
  /// **'Entrelinhas'**
  String get revealLineSpacing;

  /// No description provided for @revealLanguage.
  ///
  /// In pt, this message translates to:
  /// **'Idioma'**
  String get revealLanguage;

  /// No description provided for @revealPageStyle.
  ///
  /// In pt, this message translates to:
  /// **'Estilo de página'**
  String get revealPageStyle;

  /// No description provided for @revealColor.
  ///
  /// In pt, this message translates to:
  /// **'Cor'**
  String get revealColor;

  /// No description provided for @revealNone.
  ///
  /// In pt, this message translates to:
  /// **'nenhum'**
  String get revealNone;

  /// No description provided for @revealOther.
  ///
  /// In pt, this message translates to:
  /// **'outro'**
  String get revealOther;

  /// No description provided for @stylesTitle.
  ///
  /// In pt, this message translates to:
  /// **'Estilos'**
  String get stylesTitle;

  /// No description provided for @stylesParagraph.
  ///
  /// In pt, this message translates to:
  /// **'Parágrafo'**
  String get stylesParagraph;

  /// No description provided for @stylesCharacter.
  ///
  /// In pt, this message translates to:
  /// **'Caractere'**
  String get stylesCharacter;

  /// No description provided for @stylesMine.
  ///
  /// In pt, this message translates to:
  /// **'Meus estilos'**
  String get stylesMine;

  /// No description provided for @stylesBuiltIn.
  ///
  /// In pt, this message translates to:
  /// **'Estilos de fábrica'**
  String get stylesBuiltIn;

  /// No description provided for @stylesApply.
  ///
  /// In pt, this message translates to:
  /// **'Aplicar'**
  String get stylesApply;

  /// No description provided for @stylesNewTitle.
  ///
  /// In pt, this message translates to:
  /// **'Novo estilo a partir da seleção'**
  String get stylesNewTitle;

  /// No description provided for @stylesName.
  ///
  /// In pt, this message translates to:
  /// **'Nome do estilo'**
  String get stylesName;

  /// No description provided for @stylesCreate.
  ///
  /// In pt, this message translates to:
  /// **'Criar'**
  String get stylesCreate;

  /// No description provided for @stylesNameTaken.
  ///
  /// In pt, this message translates to:
  /// **'Já existe um estilo com esse nome'**
  String get stylesNameTaken;

  /// No description provided for @dialogCancel.
  ///
  /// In pt, this message translates to:
  /// **'Cancelar'**
  String get dialogCancel;

  /// No description provided for @dialogClose.
  ///
  /// In pt, this message translates to:
  /// **'Fechar'**
  String get dialogClose;

  /// No description provided for @stylePreformatted.
  ///
  /// In pt, this message translates to:
  /// **'Texto pré-formatado'**
  String get stylePreformatted;

  /// No description provided for @styleFootnote.
  ///
  /// In pt, this message translates to:
  /// **'Nota de rodapé'**
  String get styleFootnote;

  /// No description provided for @styleEndnote.
  ///
  /// In pt, this message translates to:
  /// **'Nota de fim'**
  String get styleEndnote;

  /// No description provided for @styleCaption.
  ///
  /// In pt, this message translates to:
  /// **'Legenda'**
  String get styleCaption;

  /// No description provided for @styleSignature.
  ///
  /// In pt, this message translates to:
  /// **'Assinatura'**
  String get styleSignature;

  /// No description provided for @styleFirstLineIndent.
  ///
  /// In pt, this message translates to:
  /// **'Primeira linha recuada'**
  String get styleFirstLineIndent;

  /// No description provided for @styleHangingIndent.
  ///
  /// In pt, this message translates to:
  /// **'Recuo deslocado'**
  String get styleHangingIndent;

  /// No description provided for @styleBodyIndent.
  ///
  /// In pt, this message translates to:
  /// **'Corpo de texto recuado'**
  String get styleBodyIndent;

  /// No description provided for @styleHeader.
  ///
  /// In pt, this message translates to:
  /// **'Cabeçalho'**
  String get styleHeader;

  /// No description provided for @styleFooter.
  ///
  /// In pt, this message translates to:
  /// **'Rodapé'**
  String get styleFooter;

  /// No description provided for @styleTableContents.
  ///
  /// In pt, this message translates to:
  /// **'Conteúdo da tabela'**
  String get styleTableContents;

  /// No description provided for @styleTableHeading.
  ///
  /// In pt, this message translates to:
  /// **'Título da tabela'**
  String get styleTableHeading;

  /// No description provided for @styleList.
  ///
  /// In pt, this message translates to:
  /// **'Lista'**
  String get styleList;

  /// No description provided for @styleListContents.
  ///
  /// In pt, this message translates to:
  /// **'Conteúdo da lista'**
  String get styleListContents;

  /// No description provided for @styleMarginalia.
  ///
  /// In pt, this message translates to:
  /// **'Nota na margem'**
  String get styleMarginalia;

  /// No description provided for @styleAppendix.
  ///
  /// In pt, this message translates to:
  /// **'Apêndice'**
  String get styleAppendix;

  /// No description provided for @styleHeadingBase.
  ///
  /// In pt, this message translates to:
  /// **'Título (base)'**
  String get styleHeadingBase;

  /// No description provided for @styleEmphasis.
  ///
  /// In pt, this message translates to:
  /// **'Ênfase'**
  String get styleEmphasis;

  /// No description provided for @styleStrongEmphasis.
  ///
  /// In pt, this message translates to:
  /// **'Ênfase forte'**
  String get styleStrongEmphasis;

  /// No description provided for @styleCitation.
  ///
  /// In pt, this message translates to:
  /// **'Citação'**
  String get styleCitation;

  /// No description provided for @contextIgnore.
  ///
  /// In pt, this message translates to:
  /// **'Ignorar'**
  String get contextIgnore;

  /// No description provided for @contextIgnoreAll.
  ///
  /// In pt, this message translates to:
  /// **'Ignorar sempre'**
  String get contextIgnoreAll;

  /// No description provided for @contextNoSuggestions.
  ///
  /// In pt, this message translates to:
  /// **'Sem sugestões'**
  String get contextNoSuggestions;

  /// No description provided for @themeClassico.
  ///
  /// In pt, this message translates to:
  /// **'Clássico 97'**
  String get themeClassico;

  /// No description provided for @menuFile.
  ///
  /// In pt, this message translates to:
  /// **'Arquivo'**
  String get menuFile;

  /// No description provided for @menuEdit.
  ///
  /// In pt, this message translates to:
  /// **'Editar'**
  String get menuEdit;

  /// No description provided for @menuView.
  ///
  /// In pt, this message translates to:
  /// **'Exibir'**
  String get menuView;

  /// No description provided for @menuInsert.
  ///
  /// In pt, this message translates to:
  /// **'Inserir'**
  String get menuInsert;

  /// No description provided for @menuFormat.
  ///
  /// In pt, this message translates to:
  /// **'Formatar'**
  String get menuFormat;

  /// No description provided for @menuStyles.
  ///
  /// In pt, this message translates to:
  /// **'Estilos'**
  String get menuStyles;

  /// No description provided for @menuTools.
  ///
  /// In pt, this message translates to:
  /// **'Ferramentas'**
  String get menuTools;

  /// No description provided for @menuTable.
  ///
  /// In pt, this message translates to:
  /// **'Tabela'**
  String get menuTable;

  /// No description provided for @menuHelp.
  ///
  /// In pt, this message translates to:
  /// **'Ajuda'**
  String get menuHelp;

  /// No description provided for @menuRecent.
  ///
  /// In pt, this message translates to:
  /// **'Recentes'**
  String get menuRecent;

  /// No description provided for @menuTheme.
  ///
  /// In pt, this message translates to:
  /// **'Tema'**
  String get menuTheme;

  /// No description provided for @toolbarStandard.
  ///
  /// In pt, this message translates to:
  /// **'Padrão'**
  String get toolbarStandard;

  /// No description provided for @toolbarFormatting.
  ///
  /// In pt, this message translates to:
  /// **'Formatação'**
  String get toolbarFormatting;

  /// No description provided for @aboutText.
  ///
  /// In pt, this message translates to:
  /// **'Um editor de texto para livros longos, sobre o LibreOffice {version}.'**
  String aboutText(String version);

  /// No description provided for @findCount.
  ///
  /// In pt, this message translates to:
  /// **'{count, plural, =0{nenhuma ocorrência} =1{1 ocorrência} other{{count} ocorrências}}'**
  String findCount(int count);

  /// No description provided for @findReplaced.
  ///
  /// In pt, this message translates to:
  /// **'{count, plural, =0{nada trocado} =1{1 trocada} other{{count} trocadas}}'**
  String findReplaced(int count);

  /// No description provided for @tableSize.
  ///
  /// In pt, this message translates to:
  /// **'Tabela de {columns} × {rows}'**
  String tableSize(int columns, int rows);

  /// No description provided for @measureCm.
  ///
  /// In pt, this message translates to:
  /// **'{value} cm'**
  String measureCm(String value);

  /// No description provided for @imageSizeCm.
  ///
  /// In pt, this message translates to:
  /// **'{width} × {height} cm'**
  String imageSizeCm(String width, String height);

  /// No description provided for @percentValue.
  ///
  /// In pt, this message translates to:
  /// **'{value} %'**
  String percentValue(int value);

  /// No description provided for @unitCm.
  ///
  /// In pt, this message translates to:
  /// **'cm'**
  String get unitCm;

  /// No description provided for @fileTypeImages.
  ///
  /// In pt, this message translates to:
  /// **'Imagens'**
  String get fileTypeImages;

  /// No description provided for @commandFilePanel.
  ///
  /// In pt, this message translates to:
  /// **'Recentes e preferências…'**
  String get commandFilePanel;

  /// No description provided for @outlineTitle.
  ///
  /// In pt, this message translates to:
  /// **'Estrutura'**
  String get outlineTitle;

  /// No description provided for @outlineClose.
  ///
  /// In pt, this message translates to:
  /// **'Fechar a estrutura'**
  String get outlineClose;

  /// No description provided for @outlineEmpty.
  ///
  /// In pt, this message translates to:
  /// **'Os títulos do documento aparecem aqui (os estilos Título 1, 2 e 3).'**
  String get outlineEmpty;

  /// No description provided for @railLabel.
  ///
  /// In pt, this message translates to:
  /// **'Painéis'**
  String get railLabel;

  /// No description provided for @stylesPanelClose.
  ///
  /// In pt, this message translates to:
  /// **'Fechar os estilos'**
  String get stylesPanelClose;

  /// No description provided for @ribbonStyles.
  ///
  /// In pt, this message translates to:
  /// **'Estilos'**
  String get ribbonStyles;

  /// No description provided for @ribbonCollapse.
  ///
  /// In pt, this message translates to:
  /// **'Recolher'**
  String get ribbonCollapse;

  /// No description provided for @ribbonCollapseTip.
  ///
  /// In pt, this message translates to:
  /// **'Recolher a faixa'**
  String get ribbonCollapseTip;

  /// No description provided for @ribbonExpandTip.
  ///
  /// In pt, this message translates to:
  /// **'Mostrar a faixa'**
  String get ribbonExpandTip;

  /// No description provided for @ribbonTabs.
  ///
  /// In pt, this message translates to:
  /// **'Abas da faixa'**
  String get ribbonTabs;

  /// No description provided for @searchCommands.
  ///
  /// In pt, this message translates to:
  /// **'Pesquisar no texto e nos comandos'**
  String get searchCommands;

  /// No description provided for @inspectorClose.
  ///
  /// In pt, this message translates to:
  /// **'Fechar o painel Formatar'**
  String get inspectorClose;

  /// No description provided for @inspectorSections.
  ///
  /// In pt, this message translates to:
  /// **'Seção do painel'**
  String get inspectorSections;

  /// No description provided for @dockRight.
  ///
  /// In pt, this message translates to:
  /// **'Painéis da direita'**
  String get dockRight;

  /// No description provided for @sectionText.
  ///
  /// In pt, this message translates to:
  /// **'Texto'**
  String get sectionText;

  /// No description provided for @fontGrow.
  ///
  /// In pt, this message translates to:
  /// **'Aumentar a fonte'**
  String get fontGrow;

  /// No description provided for @fontShrink.
  ///
  /// In pt, this message translates to:
  /// **'Diminuir a fonte'**
  String get fontShrink;

  /// No description provided for @moreStyles.
  ///
  /// In pt, this message translates to:
  /// **'Mais estilos'**
  String get moreStyles;

  /// No description provided for @commandLineSpacingMenu.
  ///
  /// In pt, this message translates to:
  /// **'Entrelinhas'**
  String get commandLineSpacingMenu;

  /// No description provided for @zoomPercent.
  ///
  /// In pt, this message translates to:
  /// **'{percent} %'**
  String zoomPercent(int percent);

  /// No description provided for @statusStyle.
  ///
  /// In pt, this message translates to:
  /// **'Estilo: {name}'**
  String statusStyle(Object name);

  /// No description provided for @commandCollapseRibbon.
  ///
  /// In pt, this message translates to:
  /// **'Recolher a faixa'**
  String get commandCollapseRibbon;

  /// No description provided for @commandOutline.
  ///
  /// In pt, this message translates to:
  /// **'Painel Estrutura'**
  String get commandOutline;

  /// No description provided for @commandStylesPanel.
  ///
  /// In pt, this message translates to:
  /// **'Painel Estilos'**
  String get commandStylesPanel;

  /// No description provided for @styleSampleBody.
  ///
  /// In pt, this message translates to:
  /// **'Era uma vez'**
  String get styleSampleBody;

  /// No description provided for @styleSampleHeading.
  ///
  /// In pt, this message translates to:
  /// **'Capítulo'**
  String get styleSampleHeading;

  /// No description provided for @styleSampleQuote.
  ///
  /// In pt, this message translates to:
  /// **'disse ela'**
  String get styleSampleQuote;

  /// No description provided for @styleSampleOther.
  ///
  /// In pt, this message translates to:
  /// **'Aa'**
  String get styleSampleOther;

  /// No description provided for @styleCardApplied.
  ///
  /// In pt, this message translates to:
  /// **'Estilo {name}, aplicado'**
  String styleCardApplied(Object name);

  /// No description provided for @styleCard.
  ///
  /// In pt, this message translates to:
  /// **'Estilo {name}'**
  String styleCard(Object name);

  /// No description provided for @colorMenuMore.
  ///
  /// In pt, this message translates to:
  /// **'{name}: {value}'**
  String colorMenuMore(Object name, Object value);

  /// No description provided for @fieldWidth.
  ///
  /// In pt, this message translates to:
  /// **'Largura'**
  String get fieldWidth;

  /// No description provided for @fieldHeight.
  ///
  /// In pt, this message translates to:
  /// **'Altura'**
  String get fieldHeight;

  /// No description provided for @keepRatio.
  ///
  /// In pt, this message translates to:
  /// **'Manter a proporção'**
  String get keepRatio;

  /// No description provided for @groupSize.
  ///
  /// In pt, this message translates to:
  /// **'Tamanho'**
  String get groupSize;

  /// No description provided for @fontSearch.
  ///
  /// In pt, this message translates to:
  /// **'Procurar uma fonte'**
  String get fontSearch;

  /// No description provided for @fontInDocument.
  ///
  /// In pt, this message translates to:
  /// **'Neste documento'**
  String get fontInDocument;

  /// No description provided for @fontRecent.
  ///
  /// In pt, this message translates to:
  /// **'Recentes'**
  String get fontRecent;

  /// No description provided for @fontAll.
  ///
  /// In pt, this message translates to:
  /// **'Todas'**
  String get fontAll;

  /// No description provided for @fontSerif.
  ///
  /// In pt, this message translates to:
  /// **'Com serifa'**
  String get fontSerif;

  /// No description provided for @fontSans.
  ///
  /// In pt, this message translates to:
  /// **'Sem serifa'**
  String get fontSans;

  /// No description provided for @fontMono.
  ///
  /// In pt, this message translates to:
  /// **'Mono'**
  String get fontMono;

  /// No description provided for @fontNone.
  ///
  /// In pt, this message translates to:
  /// **'Nenhuma fonte com esse nome'**
  String get fontNone;

  /// No description provided for @fontFilters.
  ///
  /// In pt, this message translates to:
  /// **'Filtrar as fontes'**
  String get fontFilters;

  /// No description provided for @stylesSearch.
  ///
  /// In pt, this message translates to:
  /// **'Procurar um estilo'**
  String get stylesSearch;

  /// No description provided for @stylesKind.
  ///
  /// In pt, this message translates to:
  /// **'Tipo de estilo'**
  String get stylesKind;

  /// No description provided for @stylesFromBook.
  ///
  /// In pt, this message translates to:
  /// **'Do livro'**
  String get stylesFromBook;

  /// No description provided for @stylesFromLibreOffice.
  ///
  /// In pt, this message translates to:
  /// **'Do LibreOffice'**
  String get stylesFromLibreOffice;

  /// No description provided for @stylesNone.
  ///
  /// In pt, this message translates to:
  /// **'Nenhum estilo com esse nome'**
  String get stylesNone;

  /// No description provided for @revealDirect.
  ///
  /// In pt, this message translates to:
  /// **'direto'**
  String get revealDirect;

  /// No description provided for @revealFromStyle.
  ///
  /// In pt, this message translates to:
  /// **'estilo'**
  String get revealFromStyle;

  /// No description provided for @revealClearDirect.
  ///
  /// In pt, this message translates to:
  /// **'Tirar o que é direto'**
  String get revealClearDirect;

  /// No description provided for @rulerTabKindLeft.
  ///
  /// In pt, this message translates to:
  /// **'à esquerda'**
  String get rulerTabKindLeft;

  /// No description provided for @rulerTabKindCenter.
  ///
  /// In pt, this message translates to:
  /// **'ao centro'**
  String get rulerTabKindCenter;

  /// No description provided for @rulerTabKindRight.
  ///
  /// In pt, this message translates to:
  /// **'à direita'**
  String get rulerTabKindRight;

  /// No description provided for @rulerTabKindDecimal.
  ///
  /// In pt, this message translates to:
  /// **'decimal'**
  String get rulerTabKindDecimal;

  /// No description provided for @rulerTabType.
  ///
  /// In pt, this message translates to:
  /// **'Tipo de tabulação'**
  String get rulerTabType;

  /// No description provided for @rulerTabTypeTip.
  ///
  /// In pt, this message translates to:
  /// **'Tipo de tabulação: {kind}. Clique para mudar.'**
  String rulerTabTypeTip(String kind);

  /// No description provided for @rulerTabMark.
  ///
  /// In pt, this message translates to:
  /// **'Tabulação {kind}'**
  String rulerTabMark(String kind);

  /// No description provided for @rulerFirstLine.
  ///
  /// In pt, this message translates to:
  /// **'Recuo da primeira linha'**
  String get rulerFirstLine;

  /// No description provided for @rulerLeftIndent.
  ///
  /// In pt, this message translates to:
  /// **'Recuo esquerdo'**
  String get rulerLeftIndent;

  /// No description provided for @rulerRightIndent.
  ///
  /// In pt, this message translates to:
  /// **'Recuo direito'**
  String get rulerRightIndent;

  /// No description provided for @rulerHorizontal.
  ///
  /// In pt, this message translates to:
  /// **'Régua'**
  String get rulerHorizontal;

  /// No description provided for @rulerVertical.
  ///
  /// In pt, this message translates to:
  /// **'Régua vertical'**
  String get rulerVertical;

  /// No description provided for @commandRuler.
  ///
  /// In pt, this message translates to:
  /// **'Régua'**
  String get commandRuler;

  /// No description provided for @prefRulerUnit.
  ///
  /// In pt, this message translates to:
  /// **'Unidade da régua'**
  String get prefRulerUnit;

  /// No description provided for @unitMm.
  ///
  /// In pt, this message translates to:
  /// **'mm'**
  String get unitMm;

  /// No description provided for @unitInch.
  ///
  /// In pt, this message translates to:
  /// **'pol'**
  String get unitInch;

  /// No description provided for @unitPt.
  ///
  /// In pt, this message translates to:
  /// **'pt'**
  String get unitPt;

  /// No description provided for @layoutLabel.
  ///
  /// In pt, this message translates to:
  /// **'Disposição das páginas'**
  String get layoutLabel;

  /// No description provided for @layoutSingle.
  ///
  /// In pt, this message translates to:
  /// **'Uma página'**
  String get layoutSingle;

  /// No description provided for @layoutMulti.
  ///
  /// In pt, this message translates to:
  /// **'Várias páginas'**
  String get layoutMulti;

  /// No description provided for @layoutBook.
  ///
  /// In pt, this message translates to:
  /// **'Livro (pares)'**
  String get layoutBook;

  /// No description provided for @themeSepia.
  ///
  /// In pt, this message translates to:
  /// **'Sépia'**
  String get themeSepia;

  /// No description provided for @commandZen.
  ///
  /// In pt, this message translates to:
  /// **'Modo zen'**
  String get commandZen;

  /// No description provided for @zenExitHint.
  ///
  /// In pt, this message translates to:
  /// **'Esc ou F11 sai'**
  String get zenExitHint;

  /// No description provided for @zenFocus.
  ///
  /// In pt, this message translates to:
  /// **'Foco no parágrafo'**
  String get zenFocus;

  /// No description provided for @zenTypewriter.
  ///
  /// In pt, this message translates to:
  /// **'Máquina de escrever'**
  String get zenTypewriter;

  /// No description provided for @zenPaper.
  ///
  /// In pt, this message translates to:
  /// **'Papel'**
  String get zenPaper;

  /// No description provided for @zenOptions.
  ///
  /// In pt, this message translates to:
  /// **'Opções do modo zen'**
  String get zenOptions;

  /// No description provided for @zenSession.
  ///
  /// In pt, this message translates to:
  /// **'{minutes, plural, =0{começou agora} =1{1 min nesta sessão} other{{minutes} min nesta sessão}}'**
  String zenSession(int minutes);

  /// No description provided for @ribbonMoreFont.
  ///
  /// In pt, this message translates to:
  /// **'Mais da fonte'**
  String get ribbonMoreFont;

  /// No description provided for @searchSectionDocument.
  ///
  /// In pt, this message translates to:
  /// **'No documento'**
  String get searchSectionDocument;

  /// No description provided for @searchSectionCommands.
  ///
  /// In pt, this message translates to:
  /// **'Comandos'**
  String get searchSectionCommands;

  /// No description provided for @searchSearching.
  ///
  /// In pt, this message translates to:
  /// **'Procurando no documento…'**
  String get searchSearching;

  /// No description provided for @searchNoHits.
  ///
  /// In pt, this message translates to:
  /// **'Nada no documento'**
  String get searchNoHits;

  /// No description provided for @searchPage.
  ///
  /// In pt, this message translates to:
  /// **'p. {page}'**
  String searchPage(int page);

  /// No description provided for @searchMoreHits.
  ///
  /// In pt, this message translates to:
  /// **'{count, plural, =1{e mais 1 ocorrência} other{e mais {count} ocorrências}}'**
  String searchMoreHits(int count);

  /// No description provided for @searchRecentSearches.
  ///
  /// In pt, this message translates to:
  /// **'Buscas recentes'**
  String get searchRecentSearches;

  /// No description provided for @searchRecentCommands.
  ///
  /// In pt, this message translates to:
  /// **'Comandos recentes'**
  String get searchRecentCommands;

  /// No description provided for @searchClearRecents.
  ///
  /// In pt, this message translates to:
  /// **'Limpar os recentes'**
  String get searchClearRecents;

  /// No description provided for @searchRecentLabel.
  ///
  /// In pt, this message translates to:
  /// **'Buscar de novo: {text}'**
  String searchRecentLabel(String text);

  /// No description provided for @searchFindOptions.
  ///
  /// In pt, this message translates to:
  /// **'Localizar e substituir, com opções…'**
  String get searchFindOptions;

  /// No description provided for @searchHitLabel.
  ///
  /// In pt, this message translates to:
  /// **'{text}, página {page}'**
  String searchHitLabel(String text, int page);

  /// No description provided for @searchHitsCount.
  ///
  /// In pt, this message translates to:
  /// **'{count, plural, =1{1 ocorrência} other{{count} ocorrências}}'**
  String searchHitsCount(int count);

  /// No description provided for @railFindReplace.
  ///
  /// In pt, this message translates to:
  /// **'Localizar e substituir'**
  String get railFindReplace;

  /// No description provided for @commandCloseTab.
  ///
  /// In pt, this message translates to:
  /// **'Fechar a aba'**
  String get commandCloseTab;

  /// No description provided for @commandNextTab.
  ///
  /// In pt, this message translates to:
  /// **'Próxima aba'**
  String get commandNextTab;

  /// No description provided for @commandPreviousTab.
  ///
  /// In pt, this message translates to:
  /// **'Aba anterior'**
  String get commandPreviousTab;

  /// No description provided for @tabMenuClose.
  ///
  /// In pt, this message translates to:
  /// **'Fechar'**
  String get tabMenuClose;

  /// No description provided for @tabMenuCloseOthers.
  ///
  /// In pt, this message translates to:
  /// **'Fechar as outras'**
  String get tabMenuCloseOthers;

  /// No description provided for @tabMenuCloseRight.
  ///
  /// In pt, this message translates to:
  /// **'Fechar as da direita'**
  String get tabMenuCloseRight;

  /// No description provided for @tabMenuCloseAll.
  ///
  /// In pt, this message translates to:
  /// **'Fechar todas'**
  String get tabMenuCloseAll;

  /// No description provided for @tabMenuReopen.
  ///
  /// In pt, this message translates to:
  /// **'Reabrir a aba fechada'**
  String get tabMenuReopen;

  /// No description provided for @tabMenuCopyPath.
  ///
  /// In pt, this message translates to:
  /// **'Copiar o caminho'**
  String get tabMenuCopyPath;

  /// No description provided for @tabMenuShowFolder.
  ///
  /// In pt, this message translates to:
  /// **'Mostrar na pasta'**
  String get tabMenuShowFolder;

  /// No description provided for @tabMoveLeft.
  ///
  /// In pt, this message translates to:
  /// **'Mover para a esquerda'**
  String get tabMoveLeft;

  /// No description provided for @tabMoveRight.
  ///
  /// In pt, this message translates to:
  /// **'Mover para a direita'**
  String get tabMoveRight;

  /// No description provided for @commandReopenTab.
  ///
  /// In pt, this message translates to:
  /// **'Reabrir a aba fechada'**
  String get commandReopenTab;

  /// No description provided for @commandMoveTabLeft.
  ///
  /// In pt, this message translates to:
  /// **'Mover a aba para a esquerda'**
  String get commandMoveTabLeft;

  /// No description provided for @commandMoveTabRight.
  ///
  /// In pt, this message translates to:
  /// **'Mover a aba para a direita'**
  String get commandMoveTabRight;

  /// No description provided for @tabsLabel.
  ///
  /// In pt, this message translates to:
  /// **'Documentos abertos'**
  String get tabsLabel;

  /// No description provided for @tabCloseNamed.
  ///
  /// In pt, this message translates to:
  /// **'Fechar {name}'**
  String tabCloseNamed(String name);

  /// No description provided for @tabModifiedNamed.
  ///
  /// In pt, this message translates to:
  /// **'{name}, com alterações não salvas'**
  String tabModifiedNamed(String name);

  /// No description provided for @stylesMore.
  ///
  /// In pt, this message translates to:
  /// **'Mais estilos'**
  String get stylesMore;

  /// No description provided for @railFind.
  ///
  /// In pt, this message translates to:
  /// **'Localizar'**
  String get railFind;

  /// No description provided for @commandKeepWithNext.
  ///
  /// In pt, this message translates to:
  /// **'Manter com o próximo'**
  String get commandKeepWithNext;

  /// No description provided for @commandSeparateFromNext.
  ///
  /// In pt, this message translates to:
  /// **'Permitir separar do próximo'**
  String get commandSeparateFromNext;

  /// No description provided for @commandKeepLines.
  ///
  /// In pt, this message translates to:
  /// **'Manter as linhas juntas'**
  String get commandKeepLines;

  /// No description provided for @commandSplitLines.
  ///
  /// In pt, this message translates to:
  /// **'Permitir dividir as linhas'**
  String get commandSplitLines;

  /// No description provided for @contextStyle.
  ///
  /// In pt, this message translates to:
  /// **'Estilo'**
  String get contextStyle;

  /// No description provided for @contextParagraph.
  ///
  /// In pt, this message translates to:
  /// **'Parágrafo'**
  String get contextParagraph;

  /// No description provided for @fieldIndents.
  ///
  /// In pt, this message translates to:
  /// **'Recuos'**
  String get fieldIndents;

  /// No description provided for @fieldIndentLeftShort.
  ///
  /// In pt, this message translates to:
  /// **'Esquerda'**
  String get fieldIndentLeftShort;

  /// No description provided for @fieldIndentFirstShort.
  ///
  /// In pt, this message translates to:
  /// **'1ª linha'**
  String get fieldIndentFirstShort;

  /// No description provided for @fieldIndentRightShort.
  ///
  /// In pt, this message translates to:
  /// **'Direita'**
  String get fieldIndentRightShort;

  /// No description provided for @findPanelTitle.
  ///
  /// In pt, this message translates to:
  /// **'Localizar e substituir'**
  String get findPanelTitle;

  /// No description provided for @findHitsList.
  ///
  /// In pt, this message translates to:
  /// **'Ocorrências no documento'**
  String get findHitsList;

  /// No description provided for @commandFitWidth.
  ///
  /// In pt, this message translates to:
  /// **'Ajustar à largura'**
  String get commandFitWidth;

  /// No description provided for @commandFitPage.
  ///
  /// In pt, this message translates to:
  /// **'Ajustar à página'**
  String get commandFitPage;

  /// No description provided for @statusZoomTip.
  ///
  /// In pt, this message translates to:
  /// **'Zoom'**
  String get statusZoomTip;

  /// No description provided for @statusLanguageTip.
  ///
  /// In pt, this message translates to:
  /// **'Idioma e ortografia'**
  String get statusLanguageTip;

  /// No description provided for @statusWordsTip.
  ///
  /// In pt, this message translates to:
  /// **'Estatísticas do documento'**
  String get statusWordsTip;

  /// No description provided for @statusInfoPages.
  ///
  /// In pt, this message translates to:
  /// **'Páginas'**
  String get statusInfoPages;

  /// No description provided for @statusInfoWords.
  ///
  /// In pt, this message translates to:
  /// **'Palavras'**
  String get statusInfoWords;

  /// No description provided for @statusInfoCharacters.
  ///
  /// In pt, this message translates to:
  /// **'Caracteres'**
  String get statusInfoCharacters;

  /// No description provided for @statusInfoSelected.
  ///
  /// In pt, this message translates to:
  /// **'Palavras selecionadas'**
  String get statusInfoSelected;

  /// No description provided for @languageForSelection.
  ///
  /// In pt, this message translates to:
  /// **'Idioma da seleção'**
  String get languageForSelection;

  /// No description provided for @languageForParagraph.
  ///
  /// In pt, this message translates to:
  /// **'Idioma do parágrafo'**
  String get languageForParagraph;

  /// No description provided for @languageNone.
  ///
  /// In pt, this message translates to:
  /// **'Sem verificação de ortografia'**
  String get languageNone;

  /// No description provided for @languageReset.
  ///
  /// In pt, this message translates to:
  /// **'Voltar ao idioma do estilo'**
  String get languageReset;

  /// No description provided for @recentHeading.
  ///
  /// In pt, this message translates to:
  /// **'Arquivos recentes'**
  String get recentHeading;

  /// No description provided for @recentName.
  ///
  /// In pt, this message translates to:
  /// **'Nome'**
  String get recentName;

  /// No description provided for @recentFolder.
  ///
  /// In pt, this message translates to:
  /// **'Pasta'**
  String get recentFolder;

  /// No description provided for @recentModified.
  ///
  /// In pt, this message translates to:
  /// **'Modificado'**
  String get recentModified;

  /// No description provided for @recentMissing.
  ///
  /// In pt, this message translates to:
  /// **'Não encontrado'**
  String get recentMissing;

  /// No description provided for @fileInfo.
  ///
  /// In pt, this message translates to:
  /// **'Informações'**
  String get fileInfo;

  /// No description provided for @infoFolder.
  ///
  /// In pt, this message translates to:
  /// **'Pasta'**
  String get infoFolder;

  /// No description provided for @infoSize.
  ///
  /// In pt, this message translates to:
  /// **'Tamanho'**
  String get infoSize;

  /// No description provided for @infoModified.
  ///
  /// In pt, this message translates to:
  /// **'Modificado em'**
  String get infoModified;

  /// No description provided for @infoNotSaved.
  ///
  /// In pt, this message translates to:
  /// **'Ainda não foi salvo'**
  String get infoNotSaved;

  /// No description provided for @infoOpenFolder.
  ///
  /// In pt, this message translates to:
  /// **'Abrir a pasta do arquivo'**
  String get infoOpenFolder;

  /// No description provided for @sizeBytes.
  ///
  /// In pt, this message translates to:
  /// **'{n} bytes'**
  String sizeBytes(int n);

  /// No description provided for @sizeKb.
  ///
  /// In pt, this message translates to:
  /// **'{n} KB'**
  String sizeKb(int n);

  /// No description provided for @sizeMb.
  ///
  /// In pt, this message translates to:
  /// **'{n} MB'**
  String sizeMb(String n);

  /// No description provided for @decimalSeparator.
  ///
  /// In pt, this message translates to:
  /// **','**
  String get decimalSeparator;

  /// No description provided for @prefStart.
  ///
  /// In pt, this message translates to:
  /// **'Ao abrir o Quill sem um arquivo'**
  String get prefStart;

  /// No description provided for @prefStartScreen.
  ///
  /// In pt, this message translates to:
  /// **'Tela inicial'**
  String get prefStartScreen;

  /// No description provided for @prefStartBlank.
  ///
  /// In pt, this message translates to:
  /// **'Documento em branco'**
  String get prefStartBlank;

  /// No description provided for @startTitle.
  ///
  /// In pt, this message translates to:
  /// **'Começar'**
  String get startTitle;

  /// No description provided for @startBlank.
  ///
  /// In pt, this message translates to:
  /// **'Documento em branco'**
  String get startBlank;

  /// No description provided for @startOpen.
  ///
  /// In pt, this message translates to:
  /// **'Abrir um arquivo…'**
  String get startOpen;

  /// No description provided for @statusMoreInfo.
  ///
  /// In pt, this message translates to:
  /// **'Mais informações…'**
  String get statusMoreInfo;

  /// No description provided for @commandStatusBar.
  ///
  /// In pt, this message translates to:
  /// **'Barra de status'**
  String get commandStatusBar;

  /// No description provided for @groupPageLayout.
  ///
  /// In pt, this message translates to:
  /// **'Páginas'**
  String get groupPageLayout;

  /// No description provided for @groupWindow.
  ///
  /// In pt, this message translates to:
  /// **'Janela'**
  String get groupWindow;

  /// No description provided for @groupModes.
  ///
  /// In pt, this message translates to:
  /// **'Modos'**
  String get groupModes;

  /// No description provided for @busyOpening.
  ///
  /// In pt, this message translates to:
  /// **'Abrindo…'**
  String get busyOpening;

  /// No description provided for @busySaving.
  ///
  /// In pt, this message translates to:
  /// **'Salvando…'**
  String get busySaving;

  /// No description provided for @busyWorking.
  ///
  /// In pt, this message translates to:
  /// **'Trabalhando…'**
  String get busyWorking;

  /// No description provided for @themeModern.
  ///
  /// In pt, this message translates to:
  /// **'Moderno'**
  String get themeModern;

  /// No description provided for @themeHighContrast.
  ///
  /// In pt, this message translates to:
  /// **'Alto contraste'**
  String get themeHighContrast;

  /// No description provided for @themeMode.
  ///
  /// In pt, this message translates to:
  /// **'Modo'**
  String get themeMode;

  /// No description provided for @themeSystem.
  ///
  /// In pt, this message translates to:
  /// **'Seguir o sistema'**
  String get themeSystem;

  /// No description provided for @prefGeneral.
  ///
  /// In pt, this message translates to:
  /// **'Geral'**
  String get prefGeneral;

  /// No description provided for @prefAppearance.
  ///
  /// In pt, this message translates to:
  /// **'Aparência'**
  String get prefAppearance;

  /// No description provided for @prefAccessibility.
  ///
  /// In pt, this message translates to:
  /// **'Acessibilidade'**
  String get prefAccessibility;

  /// No description provided for @prefZoomOnOpen.
  ///
  /// In pt, this message translates to:
  /// **'Zoom ao abrir um documento'**
  String get prefZoomOnOpen;

  /// No description provided for @prefUiScale.
  ///
  /// In pt, this message translates to:
  /// **'Tamanho da interface'**
  String get prefUiScale;

  /// No description provided for @prefUiScaleNote.
  ///
  /// In pt, this message translates to:
  /// **'Tudo cresce junto: o texto, os botões, os ícones e a página. Vale por cima do tamanho do texto do sistema.'**
  String get prefUiScaleNote;

  /// No description provided for @prefComfortable.
  ///
  /// In pt, this message translates to:
  /// **'Botões maiores'**
  String get prefComfortable;

  /// No description provided for @prefCaretWidth.
  ///
  /// In pt, this message translates to:
  /// **'Espessura do cursor do texto'**
  String get prefCaretWidth;

  /// No description provided for @prefCaretPx.
  ///
  /// In pt, this message translates to:
  /// **'{n} px'**
  String prefCaretPx(int n);

  /// No description provided for @prefCaretBlink.
  ///
  /// In pt, this message translates to:
  /// **'O cursor do texto pisca'**
  String get prefCaretBlink;

  /// No description provided for @prefReduceMotion.
  ///
  /// In pt, this message translates to:
  /// **'Reduzir movimento'**
  String get prefReduceMotion;

  /// No description provided for @prefReduceMotionNote.
  ///
  /// In pt, this message translates to:
  /// **'Sem animações na interface. O Quill também segue o pedido do sistema.'**
  String get prefReduceMotionNote;

  /// No description provided for @prefSpellColor.
  ///
  /// In pt, this message translates to:
  /// **'Cor da marca de ortografia'**
  String get prefSpellColor;

  /// No description provided for @prefSpellColorNote.
  ///
  /// In pt, this message translates to:
  /// **'Vale na próxima vez que o Quill abrir.'**
  String get prefSpellColorNote;

  /// No description provided for @prefScreenReaderDoc.
  ///
  /// In pt, this message translates to:
  /// **'Texto do documento para o leitor de tela'**
  String get prefScreenReaderDoc;

  /// No description provided for @prefScreenReaderDocNote.
  ///
  /// In pt, this message translates to:
  /// **'Liga sozinho quando um leitor de tela está ativo. Ligado, o motor trabalha um pouco mais a cada tecla.'**
  String get prefScreenReaderDocNote;

  /// No description provided for @menuBook.
  ///
  /// In pt, this message translates to:
  /// **'Livro'**
  String get menuBook;

  /// No description provided for @menuShare.
  ///
  /// In pt, this message translates to:
  /// **'Compartilhar'**
  String get menuShare;

  /// No description provided for @railBinder.
  ///
  /// In pt, this message translates to:
  /// **'Fichário'**
  String get railBinder;

  /// No description provided for @binderTitle.
  ///
  /// In pt, this message translates to:
  /// **'Fichário'**
  String get binderTitle;

  /// No description provided for @commandBinder.
  ///
  /// In pt, this message translates to:
  /// **'Fichário'**
  String get commandBinder;

  /// No description provided for @commandNewBook.
  ///
  /// In pt, this message translates to:
  /// **'Novo livro…'**
  String get commandNewBook;

  /// No description provided for @commandOpenBook.
  ///
  /// In pt, this message translates to:
  /// **'Abrir livro…'**
  String get commandOpenBook;

  /// No description provided for @commandImportManuscript.
  ///
  /// In pt, this message translates to:
  /// **'Importar um manuscrito…'**
  String get commandImportManuscript;

  /// No description provided for @commandCloseBook.
  ///
  /// In pt, this message translates to:
  /// **'Fechar o livro'**
  String get commandCloseBook;

  /// No description provided for @commandNewChapter.
  ///
  /// In pt, this message translates to:
  /// **'Novo capítulo'**
  String get commandNewChapter;

  /// No description provided for @commandNewPart.
  ///
  /// In pt, this message translates to:
  /// **'Nova parte'**
  String get commandNewPart;

  /// No description provided for @commandPreviousChapter.
  ///
  /// In pt, this message translates to:
  /// **'Capítulo anterior'**
  String get commandPreviousChapter;

  /// No description provided for @commandNextChapter.
  ///
  /// In pt, this message translates to:
  /// **'Capítulo seguinte'**
  String get commandNextChapter;

  /// No description provided for @newChapterTitle.
  ///
  /// In pt, this message translates to:
  /// **'Capítulo novo'**
  String get newChapterTitle;

  /// No description provided for @newPartTitle.
  ///
  /// In pt, this message translates to:
  /// **'Parte nova'**
  String get newPartTitle;

  /// No description provided for @firstChapterTitle.
  ///
  /// In pt, this message translates to:
  /// **'Capítulo 1'**
  String get firstChapterTitle;

  /// No description provided for @importUntitled.
  ///
  /// In pt, this message translates to:
  /// **'Abertura'**
  String get importUntitled;

  /// No description provided for @chapterStatusDraft.
  ///
  /// In pt, this message translates to:
  /// **'Rascunho'**
  String get chapterStatusDraft;

  /// No description provided for @chapterStatusRevision.
  ///
  /// In pt, this message translates to:
  /// **'Revisão'**
  String get chapterStatusRevision;

  /// No description provided for @chapterStatusDone.
  ///
  /// In pt, this message translates to:
  /// **'Pronto'**
  String get chapterStatusDone;

  /// No description provided for @binderRename.
  ///
  /// In pt, this message translates to:
  /// **'Renomear'**
  String get binderRename;

  /// No description provided for @binderOpen.
  ///
  /// In pt, this message translates to:
  /// **'Abrir'**
  String get binderOpen;

  /// No description provided for @binderDelete.
  ///
  /// In pt, this message translates to:
  /// **'Mandar para a lixeira'**
  String get binderDelete;

  /// No description provided for @binderDeleteTitle.
  ///
  /// In pt, this message translates to:
  /// **'Mandar para a lixeira?'**
  String get binderDeleteTitle;

  /// No description provided for @binderDeleteChapter.
  ///
  /// In pt, this message translates to:
  /// **'“{title}” sai do livro. O arquivo vai para a pasta lixeira, dentro do livro, e não é apagado.'**
  String binderDeleteChapter(String title);

  /// No description provided for @binderDeletePart.
  ///
  /// In pt, this message translates to:
  /// **'A parte “{title}” sai do livro. Os capítulos dela continuam, no lugar dela.'**
  String binderDeletePart(String title);

  /// No description provided for @binderDetails.
  ///
  /// In pt, this message translates to:
  /// **'Detalhes'**
  String get binderDetails;

  /// No description provided for @binderSynopsis.
  ///
  /// In pt, this message translates to:
  /// **'Sinopse'**
  String get binderSynopsis;

  /// No description provided for @binderSynopsisHint.
  ///
  /// In pt, this message translates to:
  /// **'Do que trata este capítulo'**
  String get binderSynopsisHint;

  /// No description provided for @binderStatus.
  ///
  /// In pt, this message translates to:
  /// **'Status'**
  String get binderStatus;

  /// No description provided for @binderLabel.
  ///
  /// In pt, this message translates to:
  /// **'Rótulo'**
  String get binderLabel;

  /// No description provided for @labelNone.
  ///
  /// In pt, this message translates to:
  /// **'Sem rótulo'**
  String get labelNone;

  /// No description provided for @labelRed.
  ///
  /// In pt, this message translates to:
  /// **'Vermelho'**
  String get labelRed;

  /// No description provided for @labelOrange.
  ///
  /// In pt, this message translates to:
  /// **'Laranja'**
  String get labelOrange;

  /// No description provided for @labelGreen.
  ///
  /// In pt, this message translates to:
  /// **'Verde'**
  String get labelGreen;

  /// No description provided for @labelBlue.
  ///
  /// In pt, this message translates to:
  /// **'Azul'**
  String get labelBlue;

  /// No description provided for @labelPurple.
  ///
  /// In pt, this message translates to:
  /// **'Roxo'**
  String get labelPurple;

  /// No description provided for @binderWords.
  ///
  /// In pt, this message translates to:
  /// **'{count} palavras'**
  String binderWords(int count);

  /// No description provided for @binderKeysHint.
  ///
  /// In pt, this message translates to:
  /// **'Alt+setas move, F2 renomeia, Delete manda para a lixeira, → e ← abrem e recolhem'**
  String get binderKeysHint;

  /// No description provided for @binderFoldAll.
  ///
  /// In pt, this message translates to:
  /// **'Recolher todas as partes'**
  String get binderFoldAll;

  /// No description provided for @binderUnfoldAll.
  ///
  /// In pt, this message translates to:
  /// **'Expandir todas as partes'**
  String get binderUnfoldAll;

  /// No description provided for @binderPartInside.
  ///
  /// In pt, this message translates to:
  /// **'{chapters, plural, =0{nenhum capítulo} =1{1 capítulo} other{{chapters} capítulos}} · {words}'**
  String binderPartInside(int chapters, String words);

  /// No description provided for @binderEmpty.
  ///
  /// In pt, this message translates to:
  /// **'O livro não tem capítulos.'**
  String get binderEmpty;

  /// No description provided for @statusBookWords.
  ///
  /// In pt, this message translates to:
  /// **'{count} no livro'**
  String statusBookWords(String count);

  /// No description provided for @statusBookWordsTip.
  ///
  /// In pt, this message translates to:
  /// **'Palavras no livro inteiro'**
  String get statusBookWordsTip;

  /// No description provided for @bookChapterName.
  ///
  /// In pt, this message translates to:
  /// **'{book} — {chapter}'**
  String bookChapterName(String book, String chapter);

  /// No description provided for @newBookTitle.
  ///
  /// In pt, this message translates to:
  /// **'Novo livro'**
  String get newBookTitle;

  /// No description provided for @bookTitleLabel.
  ///
  /// In pt, this message translates to:
  /// **'Título do livro'**
  String get bookTitleLabel;

  /// No description provided for @bookLocationLabel.
  ///
  /// In pt, this message translates to:
  /// **'Onde guardar'**
  String get bookLocationLabel;

  /// No description provided for @bookLocationNote.
  ///
  /// In pt, this message translates to:
  /// **'O livro vira a pasta “{folder}”, com um arquivo por capítulo.'**
  String bookLocationNote(String folder);

  /// No description provided for @chooseFolder.
  ///
  /// In pt, this message translates to:
  /// **'Escolher a pasta…'**
  String get chooseFolder;

  /// No description provided for @chooseFolderButton.
  ///
  /// In pt, this message translates to:
  /// **'Escolher'**
  String get chooseFolderButton;

  /// No description provided for @createButton.
  ///
  /// In pt, this message translates to:
  /// **'Criar'**
  String get createButton;

  /// No description provided for @importTitle.
  ///
  /// In pt, this message translates to:
  /// **'Importar um manuscrito'**
  String get importTitle;

  /// No description provided for @importReading.
  ///
  /// In pt, this message translates to:
  /// **'Lendo o manuscrito…'**
  String get importReading;

  /// No description provided for @importLevel.
  ///
  /// In pt, this message translates to:
  /// **'Os capítulos começam nos títulos de'**
  String get importLevel;

  /// No description provided for @importLevelN.
  ///
  /// In pt, this message translates to:
  /// **'Nível {level}'**
  String importLevelN(int level);

  /// No description provided for @importFound.
  ///
  /// In pt, this message translates to:
  /// **'{count} capítulos'**
  String importFound(int count);

  /// No description provided for @importPartsNote.
  ///
  /// In pt, this message translates to:
  /// **'Os títulos de nível acima viram partes.'**
  String get importPartsNote;

  /// No description provided for @importButton.
  ///
  /// In pt, this message translates to:
  /// **'Importar'**
  String get importButton;

  /// No description provided for @importProgress.
  ///
  /// In pt, this message translates to:
  /// **'Importando o capítulo {done} de {total}…'**
  String importProgress(int done, int total);

  /// No description provided for @importChapterWords.
  ///
  /// In pt, this message translates to:
  /// **'{title} · {count} palavras'**
  String importChapterWords(String title, int count);

  /// No description provided for @fileTypeManuscripts.
  ///
  /// In pt, this message translates to:
  /// **'Manuscritos'**
  String get fileTypeManuscripts;

  /// No description provided for @bookErrorMissing.
  ///
  /// In pt, this message translates to:
  /// **'O livro não foi encontrado.'**
  String get bookErrorMissing;

  /// No description provided for @bookErrorInvalid.
  ///
  /// In pt, this message translates to:
  /// **'Esta pasta não tem um livro do Quill.'**
  String get bookErrorInvalid;

  /// No description provided for @bookErrorExists.
  ///
  /// In pt, this message translates to:
  /// **'Já existe um livro nesta pasta.'**
  String get bookErrorExists;

  /// No description provided for @bookErrorWrite.
  ///
  /// In pt, this message translates to:
  /// **'Não deu para gravar o livro.'**
  String get bookErrorWrite;

  /// No description provided for @importErrorUnreadable.
  ///
  /// In pt, this message translates to:
  /// **'O LibreOffice não conseguiu ler este manuscrito.'**
  String get importErrorUnreadable;

  /// No description provided for @importErrorEmpty.
  ///
  /// In pt, this message translates to:
  /// **'O manuscrito não tem texto.'**
  String get importErrorEmpty;

  /// No description provided for @startNewBook.
  ///
  /// In pt, this message translates to:
  /// **'Novo livro'**
  String get startNewBook;

  /// No description provided for @startImport.
  ///
  /// In pt, this message translates to:
  /// **'Importar um manuscrito'**
  String get startImport;

  /// No description provided for @recentBook.
  ///
  /// In pt, this message translates to:
  /// **'Livro'**
  String get recentBook;

  /// No description provided for @binderClose.
  ///
  /// In pt, this message translates to:
  /// **'Fechar o fichário'**
  String get binderClose;

  /// No description provided for @prefAutosave.
  ///
  /// In pt, this message translates to:
  /// **'Salvamento automático'**
  String get prefAutosave;

  /// No description provided for @prefAutosaveNote.
  ///
  /// In pt, this message translates to:
  /// **'A cada minuto com alterações, uma cópia de recuperação fica no seu computador, na pasta do Quill. Se o Quill fechar sem querer, ela aparece na tela inicial.'**
  String get prefAutosaveNote;

  /// No description provided for @recoverHeading.
  ///
  /// In pt, this message translates to:
  /// **'Recuperar arquivos'**
  String get recoverHeading;

  /// No description provided for @recoverNote.
  ///
  /// In pt, this message translates to:
  /// **'O Quill fechou sem salvar estes documentos. Recuperar abre a cópia como um documento novo; salve-o para ficar com ele.'**
  String get recoverNote;

  /// No description provided for @recoverRow.
  ///
  /// In pt, this message translates to:
  /// **'{name}, cópia de {when}'**
  String recoverRow(String name, String when);

  /// No description provided for @recoverOpen.
  ///
  /// In pt, this message translates to:
  /// **'Recuperar'**
  String get recoverOpen;

  /// No description provided for @recoverDiscard.
  ///
  /// In pt, this message translates to:
  /// **'Descartar'**
  String get recoverDiscard;

  /// No description provided for @recoverDiscardTitle.
  ///
  /// In pt, this message translates to:
  /// **'Descartar a cópia?'**
  String get recoverDiscardTitle;

  /// No description provided for @recoverDiscardBody.
  ///
  /// In pt, this message translates to:
  /// **'A cópia de recuperação de “{name}” será apagada. O arquivo salvo, se houver, não muda.'**
  String recoverDiscardBody(String name);

  /// No description provided for @recoveredName.
  ///
  /// In pt, this message translates to:
  /// **'{name} (recuperado)'**
  String recoveredName(String name);

  /// No description provided for @commandHeader.
  ///
  /// In pt, this message translates to:
  /// **'Cabeçalho'**
  String get commandHeader;

  /// No description provided for @commandFooter.
  ///
  /// In pt, this message translates to:
  /// **'Rodapé'**
  String get commandFooter;

  /// No description provided for @commandRemoveHeader.
  ///
  /// In pt, this message translates to:
  /// **'Remover o cabeçalho'**
  String get commandRemoveHeader;

  /// No description provided for @commandRemoveFooter.
  ///
  /// In pt, this message translates to:
  /// **'Remover o rodapé'**
  String get commandRemoveFooter;

  /// No description provided for @commandFirstPageDifferent.
  ///
  /// In pt, this message translates to:
  /// **'Primeira página diferente'**
  String get commandFirstPageDifferent;

  /// No description provided for @commandLeftRightDifferent.
  ///
  /// In pt, this message translates to:
  /// **'Páginas pares diferentes'**
  String get commandLeftRightDifferent;

  /// No description provided for @commandPageNumber.
  ///
  /// In pt, this message translates to:
  /// **'Número de página'**
  String get commandPageNumber;

  /// No description provided for @commandPageCount.
  ///
  /// In pt, this message translates to:
  /// **'Total de páginas'**
  String get commandPageCount;

  /// No description provided for @commandDateField.
  ///
  /// In pt, this message translates to:
  /// **'Data'**
  String get commandDateField;

  /// No description provided for @commandTimeField.
  ///
  /// In pt, this message translates to:
  /// **'Hora'**
  String get commandTimeField;

  /// No description provided for @commandHyphenation.
  ///
  /// In pt, this message translates to:
  /// **'Hifenização automática'**
  String get commandHyphenation;

  /// No description provided for @commandHyphenateParagraph.
  ///
  /// In pt, this message translates to:
  /// **'Hifenizar este parágrafo'**
  String get commandHyphenateParagraph;

  /// No description provided for @commandNoHyphenateParagraph.
  ///
  /// In pt, this message translates to:
  /// **'Não hifenizar este parágrafo'**
  String get commandNoHyphenateParagraph;

  /// No description provided for @commandDropCap.
  ///
  /// In pt, this message translates to:
  /// **'Letra capitular ({n} linhas)'**
  String commandDropCap(int n);

  /// No description provided for @commandRemoveDropCap.
  ///
  /// In pt, this message translates to:
  /// **'Remover a capitular'**
  String get commandRemoveDropCap;

  /// No description provided for @commandColumnBreak.
  ///
  /// In pt, this message translates to:
  /// **'Quebra de coluna'**
  String get commandColumnBreak;

  /// No description provided for @commandBlankPage.
  ///
  /// In pt, this message translates to:
  /// **'Página em branco'**
  String get commandBlankPage;

  /// No description provided for @commandExportPdf.
  ///
  /// In pt, this message translates to:
  /// **'Exportar como PDF…'**
  String get commandExportPdf;

  /// No description provided for @commandPrint.
  ///
  /// In pt, this message translates to:
  /// **'Imprimir…'**
  String get commandPrint;

  /// No description provided for @commandFootnote.
  ///
  /// In pt, this message translates to:
  /// **'Nota de rodapé'**
  String get commandFootnote;

  /// No description provided for @commandEndnote.
  ///
  /// In pt, this message translates to:
  /// **'Nota de fim'**
  String get commandEndnote;

  /// No description provided for @commandJumpFootnote.
  ///
  /// In pt, this message translates to:
  /// **'Ir para a nota e voltar'**
  String get commandJumpFootnote;

  /// No description provided for @commandLink.
  ///
  /// In pt, this message translates to:
  /// **'Link…'**
  String get commandLink;

  /// No description provided for @commandOpenLink.
  ///
  /// In pt, this message translates to:
  /// **'Abrir o link'**
  String get commandOpenLink;

  /// No description provided for @commandRemoveLink.
  ///
  /// In pt, this message translates to:
  /// **'Remover o link'**
  String get commandRemoveLink;

  /// No description provided for @commandSpecialCharacter.
  ///
  /// In pt, this message translates to:
  /// **'Caractere especial…'**
  String get commandSpecialCharacter;

  /// No description provided for @groupHeaderFooter.
  ///
  /// In pt, this message translates to:
  /// **'Cabeçalho e rodapé'**
  String get groupHeaderFooter;

  /// No description provided for @groupNotes.
  ///
  /// In pt, this message translates to:
  /// **'Notas'**
  String get groupNotes;

  /// No description provided for @groupLinks.
  ///
  /// In pt, this message translates to:
  /// **'Links'**
  String get groupLinks;

  /// No description provided for @groupSymbols.
  ///
  /// In pt, this message translates to:
  /// **'Símbolos'**
  String get groupSymbols;

  /// No description provided for @groupBreaks.
  ///
  /// In pt, this message translates to:
  /// **'Quebras'**
  String get groupBreaks;

  /// No description provided for @groupHyphenation.
  ///
  /// In pt, this message translates to:
  /// **'Hifenização'**
  String get groupHyphenation;

  /// No description provided for @groupFields.
  ///
  /// In pt, this message translates to:
  /// **'Campos'**
  String get groupFields;

  /// No description provided for @groupTypography.
  ///
  /// In pt, this message translates to:
  /// **'Tipografia'**
  String get groupTypography;

  /// No description provided for @exportPdfFilter.
  ///
  /// In pt, this message translates to:
  /// **'Documento PDF'**
  String get exportPdfFilter;

  /// No description provided for @noticeExported.
  ///
  /// In pt, this message translates to:
  /// **'Exportado: {path}'**
  String noticeExported(String path);

  /// No description provided for @noticeExportFailed.
  ///
  /// In pt, this message translates to:
  /// **'Não foi possível exportar o PDF.'**
  String get noticeExportFailed;

  /// No description provided for @noticePrinted.
  ///
  /// In pt, this message translates to:
  /// **'Enviado à impressora.'**
  String get noticePrinted;

  /// No description provided for @noticePrintFailed.
  ///
  /// In pt, this message translates to:
  /// **'Não foi possível imprimir: {detail}'**
  String noticePrintFailed(String detail);

  /// No description provided for @noticePrintNoPdf.
  ///
  /// In pt, this message translates to:
  /// **'A impressora escolhida não aceita PDF.'**
  String get noticePrintNoPdf;

  /// No description provided for @noticeStyleFailed.
  ///
  /// In pt, this message translates to:
  /// **'O motor não aplicou a mudança na página.'**
  String get noticeStyleFailed;

  /// No description provided for @linkDialogTitle.
  ///
  /// In pt, this message translates to:
  /// **'Link'**
  String get linkDialogTitle;

  /// No description provided for @linkText.
  ///
  /// In pt, this message translates to:
  /// **'Texto'**
  String get linkText;

  /// No description provided for @linkUrl.
  ///
  /// In pt, this message translates to:
  /// **'Endereço'**
  String get linkUrl;

  /// No description provided for @linkApply.
  ///
  /// In pt, this message translates to:
  /// **'Aplicar'**
  String get linkApply;

  /// No description provided for @openLinkTitle.
  ///
  /// In pt, this message translates to:
  /// **'Abrir o link?'**
  String get openLinkTitle;

  /// No description provided for @openLinkBody.
  ///
  /// In pt, this message translates to:
  /// **'O Quill vai pedir ao sistema para abrir este endereço. Se for um site, isso acessa a internet:\n{url}'**
  String openLinkBody(String url);

  /// No description provided for @noticeLinkScheme.
  ///
  /// In pt, this message translates to:
  /// **'O Quill só abre endereços da web (http, https) e de e-mail (mailto).'**
  String get noticeLinkScheme;

  /// No description provided for @openLinkButton.
  ///
  /// In pt, this message translates to:
  /// **'Abrir'**
  String get openLinkButton;

  /// No description provided for @specialCharsTitle.
  ///
  /// In pt, this message translates to:
  /// **'Caracteres especiais'**
  String get specialCharsTitle;

  /// No description provided for @specialCharsSearch.
  ///
  /// In pt, this message translates to:
  /// **'Buscar pelo nome'**
  String get specialCharsSearch;

  /// No description provided for @specialCharsEmpty.
  ///
  /// In pt, this message translates to:
  /// **'Nenhum caractere com esse nome.'**
  String get specialCharsEmpty;

  /// No description provided for @specialCharInsert.
  ///
  /// In pt, this message translates to:
  /// **'{name} ({char})'**
  String specialCharInsert(String name, String char);

  /// No description provided for @pageSectionHeaderFooter.
  ///
  /// In pt, this message translates to:
  /// **'Cabeçalho e rodapé'**
  String get pageSectionHeaderFooter;

  /// No description provided for @charEmDash.
  ///
  /// In pt, this message translates to:
  /// **'travessão'**
  String get charEmDash;

  /// No description provided for @charEnDash.
  ///
  /// In pt, this message translates to:
  /// **'meia-risca'**
  String get charEnDash;

  /// No description provided for @charEllipsis.
  ///
  /// In pt, this message translates to:
  /// **'reticências'**
  String get charEllipsis;

  /// No description provided for @charLeftDoubleQuote.
  ///
  /// In pt, this message translates to:
  /// **'aspas curvas de abrir'**
  String get charLeftDoubleQuote;

  /// No description provided for @charRightDoubleQuote.
  ///
  /// In pt, this message translates to:
  /// **'aspas curvas de fechar'**
  String get charRightDoubleQuote;

  /// No description provided for @charLeftSingleQuote.
  ///
  /// In pt, this message translates to:
  /// **'aspa simples de abrir'**
  String get charLeftSingleQuote;

  /// No description provided for @charRightSingleQuote.
  ///
  /// In pt, this message translates to:
  /// **'aspa simples de fechar, apóstrofo'**
  String get charRightSingleQuote;

  /// No description provided for @charLeftGuillemet.
  ///
  /// In pt, this message translates to:
  /// **'aspas angulares de abrir'**
  String get charLeftGuillemet;

  /// No description provided for @charRightGuillemet.
  ///
  /// In pt, this message translates to:
  /// **'aspas angulares de fechar'**
  String get charRightGuillemet;

  /// No description provided for @charNoBreakSpace.
  ///
  /// In pt, this message translates to:
  /// **'espaço sem quebra'**
  String get charNoBreakSpace;

  /// No description provided for @charNarrowNoBreakSpace.
  ///
  /// In pt, this message translates to:
  /// **'espaço fino sem quebra'**
  String get charNarrowNoBreakSpace;

  /// No description provided for @charSoftHyphen.
  ///
  /// In pt, this message translates to:
  /// **'hífen opcional'**
  String get charSoftHyphen;

  /// No description provided for @charNoBreakHyphen.
  ///
  /// In pt, this message translates to:
  /// **'hífen sem quebra'**
  String get charNoBreakHyphen;

  /// No description provided for @charAsterism.
  ///
  /// In pt, this message translates to:
  /// **'asterismo (separador de cena)'**
  String get charAsterism;

  /// No description provided for @charFleuron.
  ///
  /// In pt, this message translates to:
  /// **'florão'**
  String get charFleuron;

  /// No description provided for @charSection.
  ///
  /// In pt, this message translates to:
  /// **'parágrafo (seção)'**
  String get charSection;

  /// No description provided for @charPilcrow.
  ///
  /// In pt, this message translates to:
  /// **'pé-de-mosca'**
  String get charPilcrow;

  /// No description provided for @charDagger.
  ///
  /// In pt, this message translates to:
  /// **'adaga'**
  String get charDagger;

  /// No description provided for @charDoubleDagger.
  ///
  /// In pt, this message translates to:
  /// **'adaga dupla'**
  String get charDoubleDagger;

  /// No description provided for @charBullet.
  ///
  /// In pt, this message translates to:
  /// **'marcador'**
  String get charBullet;

  /// No description provided for @charMiddleDot.
  ///
  /// In pt, this message translates to:
  /// **'ponto médio'**
  String get charMiddleDot;

  /// No description provided for @charDegree.
  ///
  /// In pt, this message translates to:
  /// **'grau'**
  String get charDegree;

  /// No description provided for @charOrdinalA.
  ///
  /// In pt, this message translates to:
  /// **'ordinal feminino'**
  String get charOrdinalA;

  /// No description provided for @charOrdinalO.
  ///
  /// In pt, this message translates to:
  /// **'ordinal masculino'**
  String get charOrdinalO;

  /// No description provided for @charCopyright.
  ///
  /// In pt, this message translates to:
  /// **'direitos autorais'**
  String get charCopyright;

  /// No description provided for @charRegistered.
  ///
  /// In pt, this message translates to:
  /// **'marca registrada'**
  String get charRegistered;

  /// No description provided for @charTrademark.
  ///
  /// In pt, this message translates to:
  /// **'marca'**
  String get charTrademark;

  /// No description provided for @charTimes.
  ///
  /// In pt, this message translates to:
  /// **'vezes'**
  String get charTimes;

  /// No description provided for @charDivide.
  ///
  /// In pt, this message translates to:
  /// **'dividido'**
  String get charDivide;

  /// No description provided for @charPlusMinus.
  ///
  /// In pt, this message translates to:
  /// **'mais ou menos'**
  String get charPlusMinus;

  /// No description provided for @charApprox.
  ///
  /// In pt, this message translates to:
  /// **'aproximadamente'**
  String get charApprox;

  /// No description provided for @charNotEqual.
  ///
  /// In pt, this message translates to:
  /// **'diferente'**
  String get charNotEqual;

  /// No description provided for @charLessEqual.
  ///
  /// In pt, this message translates to:
  /// **'menor ou igual'**
  String get charLessEqual;

  /// No description provided for @charGreaterEqual.
  ///
  /// In pt, this message translates to:
  /// **'maior ou igual'**
  String get charGreaterEqual;

  /// No description provided for @charHalf.
  ///
  /// In pt, this message translates to:
  /// **'meio'**
  String get charHalf;

  /// No description provided for @charQuarter.
  ///
  /// In pt, this message translates to:
  /// **'um quarto'**
  String get charQuarter;

  /// No description provided for @charThreeQuarters.
  ///
  /// In pt, this message translates to:
  /// **'três quartos'**
  String get charThreeQuarters;

  /// No description provided for @charEuro.
  ///
  /// In pt, this message translates to:
  /// **'euro'**
  String get charEuro;

  /// No description provided for @charPound.
  ///
  /// In pt, this message translates to:
  /// **'libra'**
  String get charPound;

  /// No description provided for @charYen.
  ///
  /// In pt, this message translates to:
  /// **'iene'**
  String get charYen;

  /// No description provided for @charArrowRight.
  ///
  /// In pt, this message translates to:
  /// **'seta para a direita'**
  String get charArrowRight;

  /// No description provided for @charArrowLeft.
  ///
  /// In pt, this message translates to:
  /// **'seta para a esquerda'**
  String get charArrowLeft;

  /// No description provided for @charStar.
  ///
  /// In pt, this message translates to:
  /// **'estrela'**
  String get charStar;

  /// No description provided for @charPrime.
  ///
  /// In pt, this message translates to:
  /// **'linha (minuto, pé)'**
  String get charPrime;

  /// No description provided for @charDoublePrime.
  ///
  /// In pt, this message translates to:
  /// **'linha dupla (segundo, polegada)'**
  String get charDoublePrime;

  /// No description provided for @binderScenes.
  ///
  /// In pt, this message translates to:
  /// **'{count, plural, =1{1 cena} other{{count} cenas}}'**
  String binderScenes(int count);

  /// No description provided for @binderScene.
  ///
  /// In pt, this message translates to:
  /// **'Cena {number}'**
  String binderScene(int number);

  /// No description provided for @binderSceneHint.
  ///
  /// In pt, this message translates to:
  /// **'Enter leva à cena; seta para a esquerda volta ao capítulo'**
  String get binderSceneHint;

  /// No description provided for @commandNewScene.
  ///
  /// In pt, this message translates to:
  /// **'Nova cena'**
  String get commandNewScene;

  /// No description provided for @commandSplitChapter.
  ///
  /// In pt, this message translates to:
  /// **'Dividir o capítulo aqui'**
  String get commandSplitChapter;

  /// No description provided for @commandJoinChapter.
  ///
  /// In pt, this message translates to:
  /// **'Juntar com o próximo capítulo'**
  String get commandJoinChapter;

  /// No description provided for @commandConvertScenes.
  ///
  /// In pt, this message translates to:
  /// **'Converter os separadores em cenas'**
  String get commandConvertScenes;

  /// No description provided for @splitContinuationTitle.
  ///
  /// In pt, this message translates to:
  /// **'{title} (continuação)'**
  String splitContinuationTitle(String title);

  /// No description provided for @splitDone.
  ///
  /// In pt, this message translates to:
  /// **'O resto do capítulo virou “{title}”, logo depois dele'**
  String splitDone(String title);

  /// No description provided for @splitNothing.
  ///
  /// In pt, this message translates to:
  /// **'Não há o que dividir: o cursor está no começo ou no fim do capítulo'**
  String get splitNothing;

  /// No description provided for @splitFailed.
  ///
  /// In pt, this message translates to:
  /// **'Não deu para dividir o capítulo. O texto ficou como estava.'**
  String get splitFailed;

  /// No description provided for @joinConfirmTitle.
  ///
  /// In pt, this message translates to:
  /// **'Juntar os capítulos?'**
  String get joinConfirmTitle;

  /// No description provided for @joinConfirmBody.
  ///
  /// In pt, this message translates to:
  /// **'O texto de “{next}” vai para o fim de “{current}”, que é salvo. O arquivo de “{next}” vai para a lixeira do livro.'**
  String joinConfirmBody(String next, String current);

  /// No description provided for @joinConfirm.
  ///
  /// In pt, this message translates to:
  /// **'Juntar'**
  String get joinConfirm;

  /// No description provided for @joinDone.
  ///
  /// In pt, this message translates to:
  /// **'“{title}” foi juntado a este capítulo'**
  String joinDone(String title);

  /// No description provided for @joinNoNext.
  ///
  /// In pt, this message translates to:
  /// **'Este é o último capítulo do livro'**
  String get joinNoNext;

  /// No description provided for @joinNextModified.
  ///
  /// In pt, this message translates to:
  /// **'Salve ou feche “{title}” antes de juntar'**
  String joinNextModified(String title);

  /// No description provided for @joinFailed.
  ///
  /// In pt, this message translates to:
  /// **'Não deu para juntar os capítulos'**
  String get joinFailed;

  /// No description provided for @scenesConverted.
  ///
  /// In pt, this message translates to:
  /// **'{count, plural, =1{1 separador virou cena} other{{count} separadores viraram cenas}}'**
  String scenesConverted(int count);

  /// No description provided for @scenesNone.
  ///
  /// In pt, this message translates to:
  /// **'Nenhum separador solto (* * *, #) neste documento'**
  String get scenesNone;

  /// No description provided for @scenesFailed.
  ///
  /// In pt, this message translates to:
  /// **'Não deu para criar o estilo Cena'**
  String get scenesFailed;

  /// No description provided for @scenesOutsideText.
  ///
  /// In pt, this message translates to:
  /// **'A cena nova só entra no corpo do texto, fora de tabelas, notas, cabeçalhos e quadros'**
  String get scenesOutsideText;

  /// No description provided for @importScenes.
  ///
  /// In pt, this message translates to:
  /// **'{count, plural, =1{1 separador de cena (* * *) vai para o estilo Cena} other{{count} separadores de cena (* * *) vão para o estilo Cena}}'**
  String importScenes(int count);

  /// No description provided for @busyWorkingChapters.
  ///
  /// In pt, this message translates to:
  /// **'Reorganizando os capítulos'**
  String get busyWorkingChapters;

  /// No description provided for @findScope.
  ///
  /// In pt, this message translates to:
  /// **'Onde buscar'**
  String get findScope;

  /// No description provided for @findScopeChapter.
  ///
  /// In pt, this message translates to:
  /// **'Neste capítulo'**
  String get findScopeChapter;

  /// No description provided for @findScopeBook.
  ///
  /// In pt, this message translates to:
  /// **'No livro'**
  String get findScopeBook;

  /// No description provided for @searchBookSearching.
  ///
  /// In pt, this message translates to:
  /// **'Buscando no livro…'**
  String get searchBookSearching;

  /// No description provided for @searchBookMore.
  ///
  /// In pt, this message translates to:
  /// **'Mais {count} em {chapter}'**
  String searchBookMore(int count, String chapter);

  /// No description provided for @bookSearchFailed.
  ///
  /// In pt, this message translates to:
  /// **'Não deu para buscar no livro'**
  String get bookSearchFailed;

  /// No description provided for @findBadRegex.
  ///
  /// In pt, this message translates to:
  /// **'A expressão regular não vale'**
  String get findBadRegex;

  /// No description provided for @bookHitsList.
  ///
  /// In pt, this message translates to:
  /// **'Ocorrências no livro'**
  String get bookHitsList;

  /// No description provided for @bookHitsCount.
  ///
  /// In pt, this message translates to:
  /// **'{count, plural, =1{1 ocorrência} other{{count} ocorrências}} em {chapters, plural, =1{1 capítulo} other{{chapters} capítulos}}'**
  String bookHitsCount(int count, int chapters);

  /// No description provided for @bookChapterHits.
  ///
  /// In pt, this message translates to:
  /// **'{title}, {count, plural, =1{1 ocorrência} other{{count} ocorrências}}'**
  String bookChapterHits(String title, int count);

  /// No description provided for @bookMoreHits.
  ///
  /// In pt, this message translates to:
  /// **'{count, plural, =1{Mais 1 neste capítulo: abra-o e busque nele} other{Mais {count} neste capítulo: abra-o e busque nele}}'**
  String bookMoreHits(int count);

  /// No description provided for @bookHitLabel.
  ///
  /// In pt, this message translates to:
  /// **'{text}, {chapter}, página {page}'**
  String bookHitLabel(String text, String chapter, int page);

  /// No description provided for @bookUnread.
  ///
  /// In pt, this message translates to:
  /// **'{count, plural, =1{1 capítulo não pôde ser lido} other{{count} capítulos não puderam ser lidos}}'**
  String bookUnread(int count);

  /// No description provided for @commandTakeSnapshot.
  ///
  /// In pt, this message translates to:
  /// **'Guardar um instantâneo do capítulo'**
  String get commandTakeSnapshot;

  /// No description provided for @commandSnapshots.
  ///
  /// In pt, this message translates to:
  /// **'Instantâneos do capítulo…'**
  String get commandSnapshots;

  /// No description provided for @binderSnapshots.
  ///
  /// In pt, this message translates to:
  /// **'Instantâneos…'**
  String get binderSnapshots;

  /// No description provided for @snapshotsTitle.
  ///
  /// In pt, this message translates to:
  /// **'Instantâneos de {chapter}'**
  String snapshotsTitle(String chapter);

  /// No description provided for @snapshotName.
  ///
  /// In pt, this message translates to:
  /// **'Nome do instantâneo (opcional)'**
  String get snapshotName;

  /// No description provided for @snapshotTake.
  ///
  /// In pt, this message translates to:
  /// **'Guardar agora'**
  String get snapshotTake;

  /// No description provided for @snapshotsEmpty.
  ///
  /// In pt, this message translates to:
  /// **'Nenhum instantâneo ainda. Um instantâneo guarda o capítulo como está agora, para comparar ou voltar a ele depois.'**
  String get snapshotsEmpty;

  /// No description provided for @snapshotAuto.
  ///
  /// In pt, this message translates to:
  /// **'Automático'**
  String get snapshotAuto;

  /// No description provided for @snapshotUnnamed.
  ///
  /// In pt, this message translates to:
  /// **'Sem nome'**
  String get snapshotUnnamed;

  /// No description provided for @snapshotWords.
  ///
  /// In pt, this message translates to:
  /// **'{count, plural, =1{1 palavra} other{{count} palavras}}'**
  String snapshotWords(int count);

  /// No description provided for @snapshotCompare.
  ///
  /// In pt, this message translates to:
  /// **'Abrir ao lado, só para leitura'**
  String get snapshotCompare;

  /// No description provided for @snapshotRestore.
  ///
  /// In pt, this message translates to:
  /// **'Restaurar'**
  String get snapshotRestore;

  /// No description provided for @snapshotDelete.
  ///
  /// In pt, this message translates to:
  /// **'Apagar'**
  String get snapshotDelete;

  /// No description provided for @snapshotRestoreTitle.
  ///
  /// In pt, this message translates to:
  /// **'Restaurar o instantâneo?'**
  String get snapshotRestoreTitle;

  /// No description provided for @snapshotRestoreBody.
  ///
  /// In pt, this message translates to:
  /// **'O capítulo volta a como estava em {when}. O texto de agora, com o que não foi salvo, fica guardado num instantâneo \"Antes de restaurar\".'**
  String snapshotRestoreBody(String when);

  /// No description provided for @snapshotBeforeRestore.
  ///
  /// In pt, this message translates to:
  /// **'Antes de restaurar'**
  String get snapshotBeforeRestore;

  /// No description provided for @snapshotDeleteTitle.
  ///
  /// In pt, this message translates to:
  /// **'Apagar o instantâneo?'**
  String get snapshotDeleteTitle;

  /// No description provided for @snapshotDeleteBody.
  ///
  /// In pt, this message translates to:
  /// **'O instantâneo de {when} vai para a lixeira do livro.'**
  String snapshotDeleteBody(String when);

  /// No description provided for @snapshotTaken.
  ///
  /// In pt, this message translates to:
  /// **'Instantâneo de {chapter} guardado'**
  String snapshotTaken(String chapter);

  /// No description provided for @snapshotFailed.
  ///
  /// In pt, this message translates to:
  /// **'Não deu para guardar o instantâneo'**
  String get snapshotFailed;

  /// No description provided for @snapshotRestored.
  ///
  /// In pt, this message translates to:
  /// **'O capítulo voltou a {when}'**
  String snapshotRestored(String when);

  /// No description provided for @snapshotRestoreFailed.
  ///
  /// In pt, this message translates to:
  /// **'Não deu para restaurar o instantâneo'**
  String get snapshotRestoreFailed;

  /// No description provided for @snapshotCompareFailed.
  ///
  /// In pt, this message translates to:
  /// **'Não deu para abrir o instantâneo'**
  String get snapshotCompareFailed;

  /// No description provided for @prefAutoSnapshots.
  ///
  /// In pt, this message translates to:
  /// **'Instantâneo automático dos capítulos'**
  String get prefAutoSnapshots;

  /// No description provided for @prefAutoSnapshotsNote.
  ///
  /// In pt, this message translates to:
  /// **'No primeiro salvamento de cada dia, o Quill guarda como o capítulo estava antes, na pasta \"versoes\" do livro. Ficam os 30 últimos de cada capítulo.'**
  String get prefAutoSnapshotsNote;

  /// No description provided for @snapshotLabel.
  ///
  /// In pt, this message translates to:
  /// **'{chapter}, {when}'**
  String snapshotLabel(String chapter, String when);

  /// No description provided for @snapshotTab.
  ///
  /// In pt, this message translates to:
  /// **'Instantâneo: {label}'**
  String snapshotTab(String label);

  /// No description provided for @snapshotViewingBanner.
  ///
  /// In pt, this message translates to:
  /// **'Instantâneo de {label}, só para leitura. Para comparar, passe para a aba do capítulo e volte.'**
  String snapshotViewingBanner(String label);

  /// No description provided for @snapshotCloseView.
  ///
  /// In pt, this message translates to:
  /// **'Fechar o instantâneo'**
  String get snapshotCloseView;

  /// No description provided for @railNotes.
  ///
  /// In pt, this message translates to:
  /// **'Notas'**
  String get railNotes;

  /// No description provided for @commandNotes.
  ///
  /// In pt, this message translates to:
  /// **'Notas do livro'**
  String get commandNotes;

  /// No description provided for @commandNewNote.
  ///
  /// In pt, this message translates to:
  /// **'Nova nota'**
  String get commandNewNote;

  /// No description provided for @notesTitle.
  ///
  /// In pt, this message translates to:
  /// **'Notas'**
  String get notesTitle;

  /// No description provided for @notesClose.
  ///
  /// In pt, this message translates to:
  /// **'Fechar as notas'**
  String get notesClose;

  /// No description provided for @notesSearch.
  ///
  /// In pt, this message translates to:
  /// **'Buscar nas notas'**
  String get notesSearch;

  /// No description provided for @notesEmpty.
  ///
  /// In pt, this message translates to:
  /// **'Nenhuma nota ainda. Personagens, lugares, facções, termos e a linha do tempo ficam aqui, na pasta \"notas\" do livro.'**
  String get notesEmpty;

  /// No description provided for @notesNoMatch.
  ///
  /// In pt, this message translates to:
  /// **'Nenhuma nota com isso.'**
  String get notesNoMatch;

  /// No description provided for @noteNewName.
  ///
  /// In pt, this message translates to:
  /// **'Nova nota'**
  String get noteNewName;

  /// No description provided for @noteDelete.
  ///
  /// In pt, this message translates to:
  /// **'Mandar a nota para a lixeira'**
  String get noteDelete;

  /// No description provided for @noteDeleteTitle.
  ///
  /// In pt, this message translates to:
  /// **'Mandar a nota para a lixeira?'**
  String get noteDeleteTitle;

  /// No description provided for @noteDeleteBody.
  ///
  /// In pt, this message translates to:
  /// **'A nota \"{name}\" vai para a lixeira do livro.'**
  String noteDeleteBody(String name);

  /// No description provided for @noteName.
  ///
  /// In pt, this message translates to:
  /// **'Nome'**
  String get noteName;

  /// No description provided for @noteKind.
  ///
  /// In pt, this message translates to:
  /// **'Tipo'**
  String get noteKind;

  /// No description provided for @noteAliases.
  ///
  /// In pt, this message translates to:
  /// **'Apelidos'**
  String get noteAliases;

  /// No description provided for @noteAliasesHint.
  ///
  /// In pt, this message translates to:
  /// **'Apelidos, separados por vírgula'**
  String get noteAliasesHint;

  /// No description provided for @noteLinks.
  ///
  /// In pt, this message translates to:
  /// **'Ligações'**
  String get noteLinks;

  /// No description provided for @noteKindCharacter.
  ///
  /// In pt, this message translates to:
  /// **'Personagem'**
  String get noteKindCharacter;

  /// No description provided for @noteKindPlace.
  ///
  /// In pt, this message translates to:
  /// **'Lugar'**
  String get noteKindPlace;

  /// No description provided for @noteKindFaction.
  ///
  /// In pt, this message translates to:
  /// **'Facção'**
  String get noteKindFaction;

  /// No description provided for @noteKindTerm.
  ///
  /// In pt, this message translates to:
  /// **'Termo'**
  String get noteKindTerm;

  /// No description provided for @noteKindTimeline.
  ///
  /// In pt, this message translates to:
  /// **'Linha do tempo'**
  String get noteKindTimeline;

  /// No description provided for @noteKindCharacters.
  ///
  /// In pt, this message translates to:
  /// **'Personagens'**
  String get noteKindCharacters;

  /// No description provided for @noteKindPlaces.
  ///
  /// In pt, this message translates to:
  /// **'Lugares'**
  String get noteKindPlaces;

  /// No description provided for @noteKindFactions.
  ///
  /// In pt, this message translates to:
  /// **'Facções'**
  String get noteKindFactions;

  /// No description provided for @noteKindTerms.
  ///
  /// In pt, this message translates to:
  /// **'Termos'**
  String get noteKindTerms;

  /// No description provided for @commandGoals.
  ///
  /// In pt, this message translates to:
  /// **'Metas…'**
  String get commandGoals;

  /// No description provided for @statusGoalToday.
  ///
  /// In pt, this message translates to:
  /// **'meta hoje {done}/{goal}'**
  String statusGoalToday(String done, String goal);

  /// No description provided for @statusGoalTodayTip.
  ///
  /// In pt, this message translates to:
  /// **'A meta de palavras de hoje'**
  String get statusGoalTodayTip;

  /// No description provided for @statusGoalSession.
  ///
  /// In pt, this message translates to:
  /// **'sessão {done}/{goal}'**
  String statusGoalSession(String done, String goal);

  /// No description provided for @zenGoal.
  ///
  /// In pt, this message translates to:
  /// **'meta {done}/{goal}'**
  String zenGoal(String done, String goal);

  /// No description provided for @goalsTitle.
  ///
  /// In pt, this message translates to:
  /// **'Metas de {book}'**
  String goalsTitle(String book);

  /// No description provided for @goalsBook.
  ///
  /// In pt, this message translates to:
  /// **'Palavras do livro'**
  String get goalsBook;

  /// No description provided for @goalsDaily.
  ///
  /// In pt, this message translates to:
  /// **'Palavras por dia'**
  String get goalsDaily;

  /// No description provided for @goalsSession.
  ///
  /// In pt, this message translates to:
  /// **'Palavras nesta sessão'**
  String get goalsSession;

  /// No description provided for @goalsEmptyHint.
  ///
  /// In pt, this message translates to:
  /// **'Vazio: sem meta'**
  String get goalsEmptyHint;

  /// No description provided for @goalsSessionHint.
  ///
  /// In pt, this message translates to:
  /// **'A meta da sessão vale até fechar o livro.'**
  String get goalsSessionHint;

  /// No description provided for @goalsDeadline.
  ///
  /// In pt, this message translates to:
  /// **'Prazo'**
  String get goalsDeadline;

  /// No description provided for @goalsNoDeadline.
  ///
  /// In pt, this message translates to:
  /// **'Sem prazo'**
  String get goalsNoDeadline;

  /// No description provided for @goalsPickDeadline.
  ///
  /// In pt, this message translates to:
  /// **'Escolher o prazo'**
  String get goalsPickDeadline;

  /// No description provided for @goalsClearDeadline.
  ///
  /// In pt, this message translates to:
  /// **'Tirar o prazo'**
  String get goalsClearDeadline;

  /// No description provided for @goalsBookProgress.
  ///
  /// In pt, this message translates to:
  /// **'Livro: {words} de {goal} palavras ({percent}%)'**
  String goalsBookProgress(String words, String goal, int percent);

  /// No description provided for @goalsBookWords.
  ///
  /// In pt, this message translates to:
  /// **'Livro: {words} palavras'**
  String goalsBookWords(String words);

  /// No description provided for @goalsPace.
  ///
  /// In pt, this message translates to:
  /// **'Faltam {words} palavras: {perDay} por dia'**
  String goalsPace(String words, String perDay);

  /// No description provided for @goalsDaysLeft.
  ///
  /// In pt, this message translates to:
  /// **'{days, plural, =0{o prazo passou} =1{falta 1 dia} other{faltam {days} dias}}'**
  String goalsDaysLeft(int days);

  /// No description provided for @goalsReached.
  ///
  /// In pt, this message translates to:
  /// **'A meta do livro foi alcançada.'**
  String get goalsReached;

  /// No description provided for @goalsToday.
  ///
  /// In pt, this message translates to:
  /// **'Hoje: {words} de {goal}'**
  String goalsToday(String words, String goal);

  /// No description provided for @goalsTodayWords.
  ///
  /// In pt, this message translates to:
  /// **'Hoje: {words} palavras'**
  String goalsTodayWords(String words);

  /// No description provided for @goalsSessionProgress.
  ///
  /// In pt, this message translates to:
  /// **'Sessão: {words} de {goal}'**
  String goalsSessionProgress(String words, String goal);

  /// No description provided for @goalsChartTitle.
  ///
  /// In pt, this message translates to:
  /// **'Os últimos 30 dias'**
  String get goalsChartTitle;

  /// No description provided for @goalsChartLabel.
  ///
  /// In pt, this message translates to:
  /// **'Os últimos 30 dias: {total} palavras, {best} no melhor dia'**
  String goalsChartLabel(String total, String best);

  /// No description provided for @goalsSave.
  ///
  /// In pt, this message translates to:
  /// **'Salvar'**
  String get goalsSave;

  /// No description provided for @commandCorkboard.
  ///
  /// In pt, this message translates to:
  /// **'Cortiça'**
  String get commandCorkboard;

  /// No description provided for @corkTitle.
  ///
  /// In pt, this message translates to:
  /// **'Cortiça de {book}'**
  String corkTitle(String book);

  /// No description provided for @corkScope.
  ///
  /// In pt, this message translates to:
  /// **'Os cartões de'**
  String get corkScope;

  /// No description provided for @corkAll.
  ///
  /// In pt, this message translates to:
  /// **'Todos os capítulos'**
  String get corkAll;

  /// No description provided for @corkBack.
  ///
  /// In pt, this message translates to:
  /// **'Voltar à página'**
  String get corkBack;

  /// No description provided for @corkEmpty.
  ///
  /// In pt, this message translates to:
  /// **'Nenhum capítulo aqui.'**
  String get corkEmpty;

  /// No description provided for @corkWords.
  ///
  /// In pt, this message translates to:
  /// **'{count} palavras'**
  String corkWords(String count);

  /// No description provided for @corkSynopsis.
  ///
  /// In pt, this message translates to:
  /// **'Sinopse'**
  String get corkSynopsis;

  /// No description provided for @corkNoSynopsis.
  ///
  /// In pt, this message translates to:
  /// **'Sem sinopse'**
  String get corkNoSynopsis;

  /// No description provided for @corkEditSynopsis.
  ///
  /// In pt, this message translates to:
  /// **'Editar a sinopse'**
  String get corkEditSynopsis;

  /// No description provided for @corkKeysHint.
  ///
  /// In pt, this message translates to:
  /// **'Setas andam, Alt+setas movem, Enter abre, F2 edita a sinopse, Esc volta à página'**
  String get corkKeysHint;

  /// No description provided for @commandCompile.
  ///
  /// In pt, this message translates to:
  /// **'Compilar o livro…'**
  String get commandCompile;

  /// No description provided for @compileTitle.
  ///
  /// In pt, this message translates to:
  /// **'Compilar {book}'**
  String compileTitle(String book);

  /// No description provided for @compileChapters.
  ///
  /// In pt, this message translates to:
  /// **'Capítulos'**
  String get compileChapters;

  /// No description provided for @compileChapterCount.
  ///
  /// In pt, this message translates to:
  /// **'{count} de {total} capítulos · {words} palavras'**
  String compileChapterCount(int count, int total, String words);

  /// No description provided for @compileSelectAll.
  ///
  /// In pt, this message translates to:
  /// **'Todos'**
  String get compileSelectAll;

  /// No description provided for @compileSelectDone.
  ///
  /// In pt, this message translates to:
  /// **'Só os prontos'**
  String get compileSelectDone;

  /// No description provided for @compileSelectNone.
  ///
  /// In pt, this message translates to:
  /// **'Nenhum'**
  String get compileSelectNone;

  /// No description provided for @compileTitlePage.
  ///
  /// In pt, this message translates to:
  /// **'Folha de rosto'**
  String get compileTitlePage;

  /// No description provided for @compileBookTitle.
  ///
  /// In pt, this message translates to:
  /// **'Título'**
  String get compileBookTitle;

  /// No description provided for @compileSubtitle.
  ///
  /// In pt, this message translates to:
  /// **'Subtítulo'**
  String get compileSubtitle;

  /// No description provided for @compileAuthor.
  ///
  /// In pt, this message translates to:
  /// **'Autor'**
  String get compileAuthor;

  /// No description provided for @compileToc.
  ///
  /// In pt, this message translates to:
  /// **'Sumário'**
  String get compileToc;

  /// No description provided for @compileTocTitle.
  ///
  /// In pt, this message translates to:
  /// **'Título do sumário'**
  String get compileTocTitle;

  /// No description provided for @compileTocDefault.
  ///
  /// In pt, this message translates to:
  /// **'Sumário'**
  String get compileTocDefault;

  /// No description provided for @compilePageBreaks.
  ///
  /// In pt, this message translates to:
  /// **'Cada capítulo começa numa página nova'**
  String get compilePageBreaks;

  /// No description provided for @compilePartTitles.
  ///
  /// In pt, this message translates to:
  /// **'O título de cada parte numa página própria'**
  String get compilePartTitles;

  /// No description provided for @compileChapterTitles.
  ///
  /// In pt, this message translates to:
  /// **'O título do capítulo entra quando ele não começa por um título'**
  String get compileChapterTitles;

  /// No description provided for @compileScenes.
  ///
  /// In pt, this message translates to:
  /// **'Separador de cena'**
  String get compileScenes;

  /// No description provided for @compileScenesKeep.
  ///
  /// In pt, this message translates to:
  /// **'Como está (estilo Cena)'**
  String get compileScenesKeep;

  /// No description provided for @compileScenesStars.
  ///
  /// In pt, this message translates to:
  /// **'* * *'**
  String get compileScenesStars;

  /// No description provided for @compileScenesHash.
  ///
  /// In pt, this message translates to:
  /// **'#'**
  String get compileScenesHash;

  /// No description provided for @compileFormat.
  ///
  /// In pt, this message translates to:
  /// **'Formato'**
  String get compileFormat;

  /// No description provided for @compileFormatPdf.
  ///
  /// In pt, this message translates to:
  /// **'PDF, com marcadores'**
  String get compileFormatPdf;

  /// No description provided for @compileFormatEpub.
  ///
  /// In pt, this message translates to:
  /// **'EPUB, livro digital'**
  String get compileFormatEpub;

  /// No description provided for @compileFormatDocx.
  ///
  /// In pt, this message translates to:
  /// **'DOCX, Word'**
  String get compileFormatDocx;

  /// No description provided for @compileFormatOdt.
  ///
  /// In pt, this message translates to:
  /// **'ODT, LibreOffice'**
  String get compileFormatOdt;

  /// No description provided for @compileFileFilter.
  ///
  /// In pt, this message translates to:
  /// **'Livro em {format}'**
  String compileFileFilter(String format);

  /// No description provided for @compileRun.
  ///
  /// In pt, this message translates to:
  /// **'Compilar…'**
  String get compileRun;

  /// No description provided for @compileProgressChapters.
  ///
  /// In pt, this message translates to:
  /// **'Lendo o capítulo {done} de {total}'**
  String compileProgressChapters(int done, int total);

  /// No description provided for @compileProgressJoining.
  ///
  /// In pt, this message translates to:
  /// **'Juntando os capítulos'**
  String get compileProgressJoining;

  /// No description provided for @compileProgressWriting.
  ///
  /// In pt, this message translates to:
  /// **'Gravando o livro (o motor monta todas as páginas)'**
  String get compileProgressWriting;

  /// No description provided for @compileDone.
  ///
  /// In pt, this message translates to:
  /// **'Livro compilado em {path}'**
  String compileDone(String path);

  /// No description provided for @compileFailedChapter.
  ///
  /// In pt, this message translates to:
  /// **'Não deu para ler o capítulo \"{chapter}\".'**
  String compileFailedChapter(String chapter);

  /// No description provided for @compileFailed.
  ///
  /// In pt, this message translates to:
  /// **'Não deu para gravar o livro compilado.'**
  String get compileFailed;

  /// No description provided for @compileNoChapters.
  ///
  /// In pt, this message translates to:
  /// **'Nenhum capítulo escolhido.'**
  String get compileNoChapters;

  /// No description provided for @compileCancelled.
  ///
  /// In pt, this message translates to:
  /// **'Compilar cancelado.'**
  String get compileCancelled;

  /// No description provided for @compileModel.
  ///
  /// In pt, this message translates to:
  /// **'Modelo'**
  String get compileModel;

  /// No description provided for @compileModelNone.
  ///
  /// In pt, this message translates to:
  /// **'Sem modelo'**
  String get compileModelNone;

  /// No description provided for @compileModelManuscript.
  ///
  /// In pt, this message translates to:
  /// **'Manuscrito'**
  String get compileModelManuscript;

  /// No description provided for @compileModelSixByNine.
  ///
  /// In pt, this message translates to:
  /// **'Livro 6×9'**
  String get compileModelSixByNine;

  /// No description provided for @compileModelEbook.
  ///
  /// In pt, this message translates to:
  /// **'E-book'**
  String get compileModelEbook;

  /// No description provided for @compileModelChanged.
  ///
  /// In pt, this message translates to:
  /// **'{name} (alterado)'**
  String compileModelChanged(String name);

  /// No description provided for @compileModelSave.
  ///
  /// In pt, this message translates to:
  /// **'Salvar como modelo…'**
  String get compileModelSave;

  /// No description provided for @compileModelRename.
  ///
  /// In pt, this message translates to:
  /// **'Renomear…'**
  String get compileModelRename;

  /// No description provided for @compileModelDelete.
  ///
  /// In pt, this message translates to:
  /// **'Apagar o modelo'**
  String get compileModelDelete;

  /// No description provided for @compileModelName.
  ///
  /// In pt, this message translates to:
  /// **'Nome do modelo'**
  String get compileModelName;

  /// No description provided for @compileModelSaveTitle.
  ///
  /// In pt, this message translates to:
  /// **'Salvar como modelo'**
  String get compileModelSaveTitle;

  /// No description provided for @compileModelRenameTitle.
  ///
  /// In pt, this message translates to:
  /// **'Renomear o modelo'**
  String get compileModelRenameTitle;

  /// No description provided for @compileModelOk.
  ///
  /// In pt, this message translates to:
  /// **'Salvar'**
  String get compileModelOk;

  /// No description provided for @compileModelSaved.
  ///
  /// In pt, this message translates to:
  /// **'Modelo \"{name}\" salvo no livro.'**
  String compileModelSaved(String name);

  /// No description provided for @compileModelDeleted.
  ///
  /// In pt, this message translates to:
  /// **'Modelo \"{name}\" apagado.'**
  String compileModelDeleted(String name);

  /// No description provided for @compileModelWriteFailed.
  ///
  /// In pt, this message translates to:
  /// **'Não deu para gravar o compilar.json do livro.'**
  String get compileModelWriteFailed;

  /// No description provided for @compileLook.
  ///
  /// In pt, this message translates to:
  /// **'Aparência'**
  String get compileLook;

  /// No description provided for @compileKeep.
  ///
  /// In pt, this message translates to:
  /// **'A do capítulo'**
  String get compileKeep;

  /// No description provided for @compilePage.
  ///
  /// In pt, this message translates to:
  /// **'Página'**
  String get compilePage;

  /// No description provided for @compilePageA4.
  ///
  /// In pt, this message translates to:
  /// **'A4'**
  String get compilePageA4;

  /// No description provided for @compilePageLetter.
  ///
  /// In pt, this message translates to:
  /// **'Carta'**
  String get compilePageLetter;

  /// No description provided for @compilePageA5.
  ///
  /// In pt, this message translates to:
  /// **'A5'**
  String get compilePageA5;

  /// No description provided for @compilePageSixByNine.
  ///
  /// In pt, this message translates to:
  /// **'15,24 × 22,86 cm (6×9, espelhada)'**
  String get compilePageSixByNine;

  /// No description provided for @compileFont.
  ///
  /// In pt, this message translates to:
  /// **'Fonte do corpo'**
  String get compileFont;

  /// No description provided for @compileFontSize.
  ///
  /// In pt, this message translates to:
  /// **'Tamanho do corpo'**
  String get compileFontSize;

  /// No description provided for @compileFontSizePt.
  ///
  /// In pt, this message translates to:
  /// **'{size} pt'**
  String compileFontSizePt(int size);

  /// No description provided for @compileSpacing.
  ///
  /// In pt, this message translates to:
  /// **'Espaçamento'**
  String get compileSpacing;

  /// No description provided for @compileSpacingSingle.
  ///
  /// In pt, this message translates to:
  /// **'Simples'**
  String get compileSpacingSingle;

  /// No description provided for @compileSpacingOneHalf.
  ///
  /// In pt, this message translates to:
  /// **'1,5 linha'**
  String get compileSpacingOneHalf;

  /// No description provided for @compileSpacingDouble.
  ///
  /// In pt, this message translates to:
  /// **'Duplo'**
  String get compileSpacingDouble;

  /// No description provided for @compileIndent.
  ///
  /// In pt, this message translates to:
  /// **'Recuo da primeira linha'**
  String get compileIndent;

  /// No description provided for @compileIndentOn.
  ///
  /// In pt, this message translates to:
  /// **'Com recuo'**
  String get compileIndentOn;

  /// No description provided for @compileIndentOff.
  ///
  /// In pt, this message translates to:
  /// **'Sem recuo'**
  String get compileIndentOff;

  /// No description provided for @compileHeaders.
  ///
  /// In pt, this message translates to:
  /// **'Cabeçalhos'**
  String get compileHeaders;

  /// No description provided for @compileHeadersNone.
  ///
  /// In pt, this message translates to:
  /// **'Nenhum'**
  String get compileHeadersNone;

  /// No description provided for @compileHeadersManuscript.
  ///
  /// In pt, this message translates to:
  /// **'Sobrenome / título / página'**
  String get compileHeadersManuscript;

  /// No description provided for @compileHeadersBook.
  ///
  /// In pt, this message translates to:
  /// **'Alternados: o livro e o capítulo'**
  String get compileHeadersBook;

  /// No description provided for @compileRightPage.
  ///
  /// In pt, this message translates to:
  /// **'Cada capítulo começa numa página ímpar'**
  String get compileRightPage;

  /// No description provided for @compileCover.
  ///
  /// In pt, this message translates to:
  /// **'Capa'**
  String get compileCover;

  /// No description provided for @compileCoverNone.
  ///
  /// In pt, this message translates to:
  /// **'Sem capa'**
  String get compileCoverNone;

  /// No description provided for @compileCoverPick.
  ///
  /// In pt, this message translates to:
  /// **'Escolher a imagem…'**
  String get compileCoverPick;

  /// No description provided for @compileCoverRemove.
  ///
  /// In pt, this message translates to:
  /// **'Tirar a capa'**
  String get compileCoverRemove;

  /// No description provided for @menuReview.
  ///
  /// In pt, this message translates to:
  /// **'Revisar'**
  String get menuReview;

  /// No description provided for @groupComments.
  ///
  /// In pt, this message translates to:
  /// **'Comentários'**
  String get groupComments;

  /// No description provided for @commandNewComment.
  ///
  /// In pt, this message translates to:
  /// **'Novo comentário'**
  String get commandNewComment;

  /// No description provided for @commandComments.
  ///
  /// In pt, this message translates to:
  /// **'Painel Comentários'**
  String get commandComments;

  /// No description provided for @railComments.
  ///
  /// In pt, this message translates to:
  /// **'Comentários'**
  String get railComments;

  /// No description provided for @commentsTitle.
  ///
  /// In pt, this message translates to:
  /// **'Comentários'**
  String get commentsTitle;

  /// No description provided for @commentsClose.
  ///
  /// In pt, this message translates to:
  /// **'Fechar os comentários'**
  String get commentsClose;

  /// No description provided for @commentsNew.
  ///
  /// In pt, this message translates to:
  /// **'Novo comentário'**
  String get commentsNew;

  /// No description provided for @commentsNewHint.
  ///
  /// In pt, this message translates to:
  /// **'Selecione um trecho e escreva aqui'**
  String get commentsNewHint;

  /// No description provided for @commentsAdd.
  ///
  /// In pt, this message translates to:
  /// **'Comentar'**
  String get commentsAdd;

  /// No description provided for @commentsShowResolved.
  ///
  /// In pt, this message translates to:
  /// **'Mostrar os resolvidos ({count})'**
  String commentsShowResolved(int count);

  /// No description provided for @commentsEmpty.
  ///
  /// In pt, this message translates to:
  /// **'Nenhum comentário neste capítulo. Selecione um trecho, escreva acima e clique em Comentar (Ctrl+Alt+C).'**
  String get commentsEmpty;

  /// No description provided for @commentsAllResolved.
  ///
  /// In pt, this message translates to:
  /// **'Todos os comentários estão resolvidos.'**
  String get commentsAllResolved;

  /// No description provided for @textMore.
  ///
  /// In pt, this message translates to:
  /// **'Mostrar tudo'**
  String get textMore;

  /// No description provided for @textLess.
  ///
  /// In pt, this message translates to:
  /// **'Mostrar menos'**
  String get textLess;

  /// No description provided for @commentsReply.
  ///
  /// In pt, this message translates to:
  /// **'Responder'**
  String get commentsReply;

  /// No description provided for @commentsReplyField.
  ///
  /// In pt, this message translates to:
  /// **'Resposta'**
  String get commentsReplyField;

  /// No description provided for @commentsSend.
  ///
  /// In pt, this message translates to:
  /// **'Responder'**
  String get commentsSend;

  /// No description provided for @commentsCancel.
  ///
  /// In pt, this message translates to:
  /// **'Cancelar'**
  String get commentsCancel;

  /// No description provided for @commentsResolve.
  ///
  /// In pt, this message translates to:
  /// **'Resolver'**
  String get commentsResolve;

  /// No description provided for @commentsReopen.
  ///
  /// In pt, this message translates to:
  /// **'Reabrir'**
  String get commentsReopen;

  /// No description provided for @commentsDelete.
  ///
  /// In pt, this message translates to:
  /// **'Excluir a conversa'**
  String get commentsDelete;

  /// No description provided for @commentsResolved.
  ///
  /// In pt, this message translates to:
  /// **'Resolvido'**
  String get commentsResolved;

  /// No description provided for @commentsNoAuthor.
  ///
  /// In pt, this message translates to:
  /// **'Sem autor'**
  String get commentsNoAuthor;

  /// No description provided for @commentsOpenCount.
  ///
  /// In pt, this message translates to:
  /// **'{count, plural, =1{1 comentário aberto} other{{count} comentários abertos}}'**
  String commentsOpenCount(int count);

  /// No description provided for @prefAuthorName.
  ///
  /// In pt, this message translates to:
  /// **'Seu nome nos comentários'**
  String get prefAuthorName;

  /// No description provided for @prefAuthorNameNote.
  ///
  /// In pt, this message translates to:
  /// **'Vazio: o nome da sua conta ({name}). Vale para os capítulos abertos depois.'**
  String prefAuthorNameNote(String name);

  /// No description provided for @modeEditing.
  ///
  /// In pt, this message translates to:
  /// **'Editando'**
  String get modeEditing;

  /// No description provided for @modeReview.
  ///
  /// In pt, this message translates to:
  /// **'Revisão'**
  String get modeReview;

  /// No description provided for @modeReading.
  ///
  /// In pt, this message translates to:
  /// **'Leitura'**
  String get modeReading;

  /// No description provided for @modeLabel.
  ///
  /// In pt, this message translates to:
  /// **'Modo'**
  String get modeLabel;

  /// No description provided for @modeReadingExit.
  ///
  /// In pt, this message translates to:
  /// **'Sair da leitura (Esc)'**
  String get modeReadingExit;

  /// No description provided for @modeReadingHint.
  ///
  /// In pt, this message translates to:
  /// **'As setas e o Page Down folheiam.'**
  String get modeReadingHint;

  /// No description provided for @groupTracking.
  ///
  /// In pt, this message translates to:
  /// **'Controle'**
  String get groupTracking;

  /// No description provided for @groupChanges.
  ///
  /// In pt, this message translates to:
  /// **'Alterações'**
  String get groupChanges;

  /// No description provided for @groupReading.
  ///
  /// In pt, this message translates to:
  /// **'Leitura'**
  String get groupReading;

  /// No description provided for @commandChanges.
  ///
  /// In pt, this message translates to:
  /// **'Painel Alterações'**
  String get commandChanges;

  /// No description provided for @commandShowChanges.
  ///
  /// In pt, this message translates to:
  /// **'Mostrar as alterações'**
  String get commandShowChanges;

  /// No description provided for @commandPreviousChange.
  ///
  /// In pt, this message translates to:
  /// **'Alteração anterior'**
  String get commandPreviousChange;

  /// No description provided for @commandNextChange.
  ///
  /// In pt, this message translates to:
  /// **'Próxima alteração'**
  String get commandNextChange;

  /// No description provided for @commandAcceptChange.
  ///
  /// In pt, this message translates to:
  /// **'Aceitar a alteração'**
  String get commandAcceptChange;

  /// No description provided for @commandRejectChange.
  ///
  /// In pt, this message translates to:
  /// **'Rejeitar a alteração'**
  String get commandRejectChange;

  /// No description provided for @commandAcceptAll.
  ///
  /// In pt, this message translates to:
  /// **'Aceitar todas'**
  String get commandAcceptAll;

  /// No description provided for @commandRejectAll.
  ///
  /// In pt, this message translates to:
  /// **'Rejeitar todas'**
  String get commandRejectAll;

  /// No description provided for @railChanges.
  ///
  /// In pt, this message translates to:
  /// **'Alterações'**
  String get railChanges;

  /// No description provided for @changesTitle.
  ///
  /// In pt, this message translates to:
  /// **'Alterações'**
  String get changesTitle;

  /// No description provided for @changesClose.
  ///
  /// In pt, this message translates to:
  /// **'Fechar as alterações'**
  String get changesClose;

  /// No description provided for @changesTracking.
  ///
  /// In pt, this message translates to:
  /// **'Revisão: marcar o que eu mudar'**
  String get changesTracking;

  /// No description provided for @changesShow.
  ///
  /// In pt, this message translates to:
  /// **'Mostrar na página'**
  String get changesShow;

  /// No description provided for @changesEmpty.
  ///
  /// In pt, this message translates to:
  /// **'Nenhuma alteração neste capítulo. Ligue a Revisão (Ctrl+Shift+E) para marcar o que você mudar.'**
  String get changesEmpty;

  /// No description provided for @changesCount.
  ///
  /// In pt, this message translates to:
  /// **'{count, plural, =1{1 alteração} other{{count} alterações}}'**
  String changesCount(int count);

  /// No description provided for @changesAccept.
  ///
  /// In pt, this message translates to:
  /// **'Aceitar'**
  String get changesAccept;

  /// No description provided for @changesReject.
  ///
  /// In pt, this message translates to:
  /// **'Rejeitar'**
  String get changesReject;

  /// No description provided for @changeInsert.
  ///
  /// In pt, this message translates to:
  /// **'Inserção'**
  String get changeInsert;

  /// No description provided for @changeDelete.
  ///
  /// In pt, this message translates to:
  /// **'Exclusão'**
  String get changeDelete;

  /// No description provided for @changeFormat.
  ///
  /// In pt, this message translates to:
  /// **'Formatação'**
  String get changeFormat;

  /// No description provided for @changeOther.
  ///
  /// In pt, this message translates to:
  /// **'Alteração'**
  String get changeOther;

  /// No description provided for @changeSwap.
  ///
  /// In pt, this message translates to:
  /// **'Troca'**
  String get changeSwap;

  /// No description provided for @changeMove.
  ///
  /// In pt, this message translates to:
  /// **'Movido'**
  String get changeMove;

  /// No description provided for @changeBreak.
  ///
  /// In pt, this message translates to:
  /// **'Quebra de parágrafo'**
  String get changeBreak;

  /// No description provided for @changesPosition.
  ///
  /// In pt, this message translates to:
  /// **'{at} de {count}'**
  String changesPosition(int at, int count);

  /// No description provided for @changesToday.
  ///
  /// In pt, this message translates to:
  /// **'hoje, {time}'**
  String changesToday(String time);

  /// No description provided for @changeWords.
  ///
  /// In pt, this message translates to:
  /// **'{count, plural, =1{1 palavra} other{{count} palavras}}'**
  String changeWords(int count);

  /// No description provided for @changeRemoved.
  ///
  /// In pt, this message translates to:
  /// **'sai: {text}'**
  String changeRemoved(String text);

  /// No description provided for @changeAdded.
  ///
  /// In pt, this message translates to:
  /// **'entra: {text}'**
  String changeAdded(String text);

  /// No description provided for @ribbonReferences.
  ///
  /// In pt, this message translates to:
  /// **'Referências'**
  String get ribbonReferences;

  /// No description provided for @menuReferences.
  ///
  /// In pt, this message translates to:
  /// **'Referências'**
  String get menuReferences;

  /// No description provided for @groupToc.
  ///
  /// In pt, this message translates to:
  /// **'Sumário'**
  String get groupToc;

  /// No description provided for @groupCaptions.
  ///
  /// In pt, this message translates to:
  /// **'Legendas'**
  String get groupCaptions;

  /// No description provided for @groupBookmarks.
  ///
  /// In pt, this message translates to:
  /// **'Marcadores'**
  String get groupBookmarks;

  /// No description provided for @groupIndex.
  ///
  /// In pt, this message translates to:
  /// **'Índice remissivo'**
  String get groupIndex;

  /// No description provided for @commandTocHere.
  ///
  /// In pt, this message translates to:
  /// **'Inserir o sumário'**
  String get commandTocHere;

  /// No description provided for @tocTitleDefault.
  ///
  /// In pt, this message translates to:
  /// **'Sumário'**
  String get tocTitleDefault;

  /// No description provided for @commandUpdateIndexes.
  ///
  /// In pt, this message translates to:
  /// **'Atualizar o sumário e os índices'**
  String get commandUpdateIndexes;

  /// No description provided for @commandCaption.
  ///
  /// In pt, this message translates to:
  /// **'Inserir a legenda'**
  String get commandCaption;

  /// No description provided for @captionFigure.
  ///
  /// In pt, this message translates to:
  /// **'Figura'**
  String get captionFigure;

  /// No description provided for @captionTable.
  ///
  /// In pt, this message translates to:
  /// **'Tabela'**
  String get captionTable;

  /// No description provided for @commandFigureTable.
  ///
  /// In pt, this message translates to:
  /// **'Índice de figuras'**
  String get commandFigureTable;

  /// No description provided for @figureTableTitle.
  ///
  /// In pt, this message translates to:
  /// **'Índice de figuras'**
  String get figureTableTitle;

  /// No description provided for @commandTableTable.
  ///
  /// In pt, this message translates to:
  /// **'Índice de tabelas'**
  String get commandTableTable;

  /// No description provided for @tableTableTitle.
  ///
  /// In pt, this message translates to:
  /// **'Índice de tabelas'**
  String get tableTableTitle;

  /// No description provided for @commandBookmark.
  ///
  /// In pt, this message translates to:
  /// **'Marcador'**
  String get commandBookmark;

  /// No description provided for @commandCrossReference.
  ///
  /// In pt, this message translates to:
  /// **'Referência cruzada'**
  String get commandCrossReference;

  /// No description provided for @commandMarkEntry.
  ///
  /// In pt, this message translates to:
  /// **'Marcar a entrada do índice'**
  String get commandMarkEntry;

  /// No description provided for @commandMarkAll.
  ///
  /// In pt, this message translates to:
  /// **'Marcar todas as ocorrências'**
  String get commandMarkAll;

  /// No description provided for @commandIndex.
  ///
  /// In pt, this message translates to:
  /// **'Inserir o índice remissivo'**
  String get commandIndex;

  /// No description provided for @indexTitle.
  ///
  /// In pt, this message translates to:
  /// **'Índice remissivo'**
  String get indexTitle;

  /// No description provided for @bookmarkDialogTitle.
  ///
  /// In pt, this message translates to:
  /// **'Marcadores'**
  String get bookmarkDialogTitle;

  /// No description provided for @bookmarkName.
  ///
  /// In pt, this message translates to:
  /// **'Nome do marcador novo'**
  String get bookmarkName;

  /// No description provided for @bookmarkBadName.
  ///
  /// In pt, this message translates to:
  /// **'O nome não pode começar por _ nem ter / \\ @ : * ? \" ; , . # |'**
  String get bookmarkBadName;

  /// No description provided for @bookmarkExists.
  ///
  /// In pt, this message translates to:
  /// **'Já existe um marcador com esse nome.'**
  String get bookmarkExists;

  /// No description provided for @bookmarkListTitle.
  ///
  /// In pt, this message translates to:
  /// **'Neste capítulo'**
  String get bookmarkListTitle;

  /// No description provided for @bookmarkNone.
  ///
  /// In pt, this message translates to:
  /// **'Nenhum marcador ainda.'**
  String get bookmarkNone;

  /// No description provided for @bookmarkGo.
  ///
  /// In pt, this message translates to:
  /// **'Ir para {name}'**
  String bookmarkGo(String name);

  /// No description provided for @bookmarkDelete.
  ///
  /// In pt, this message translates to:
  /// **'Excluir {name}'**
  String bookmarkDelete(String name);

  /// No description provided for @bookmarkInsert.
  ///
  /// In pt, this message translates to:
  /// **'Inserir'**
  String get bookmarkInsert;

  /// No description provided for @crossRefTitle.
  ///
  /// In pt, this message translates to:
  /// **'Referência cruzada'**
  String get crossRefTitle;

  /// No description provided for @crossRefKind.
  ///
  /// In pt, this message translates to:
  /// **'Referência a'**
  String get crossRefKind;

  /// No description provided for @crossRefHeadings.
  ///
  /// In pt, this message translates to:
  /// **'Títulos'**
  String get crossRefHeadings;

  /// No description provided for @crossRefBookmarks.
  ///
  /// In pt, this message translates to:
  /// **'Marcadores'**
  String get crossRefBookmarks;

  /// No description provided for @crossRefCaptions.
  ///
  /// In pt, this message translates to:
  /// **'Legendas'**
  String get crossRefCaptions;

  /// No description provided for @crossRefNoHeadings.
  ///
  /// In pt, this message translates to:
  /// **'Nenhum título neste capítulo.'**
  String get crossRefNoHeadings;

  /// No description provided for @crossRefNoCaptions.
  ///
  /// In pt, this message translates to:
  /// **'Nenhuma legenda neste capítulo. Selecione uma imagem ou entre numa tabela e use Inserir a legenda.'**
  String get crossRefNoCaptions;

  /// No description provided for @crossRefInsertAs.
  ///
  /// In pt, this message translates to:
  /// **'Inserir como'**
  String get crossRefInsertAs;

  /// No description provided for @crossRefFormatText.
  ///
  /// In pt, this message translates to:
  /// **'O texto'**
  String get crossRefFormatText;

  /// No description provided for @crossRefFormatCaption.
  ///
  /// In pt, this message translates to:
  /// **'Figura e número'**
  String get crossRefFormatCaption;

  /// No description provided for @crossRefFormatPage.
  ///
  /// In pt, this message translates to:
  /// **'A página'**
  String get crossRefFormatPage;

  /// No description provided for @crossRefFormatAboveBelow.
  ///
  /// In pt, this message translates to:
  /// **'Acima ou abaixo'**
  String get crossRefFormatAboveBelow;

  /// No description provided for @crossRefInsert.
  ///
  /// In pt, this message translates to:
  /// **'Inserir'**
  String get crossRefInsert;

  /// No description provided for @crossRefOtherChapter.
  ///
  /// In pt, this message translates to:
  /// **'{bookmark} (em {chapter})'**
  String crossRefOtherChapter(String bookmark, String chapter);

  /// No description provided for @compileIndex.
  ///
  /// In pt, this message translates to:
  /// **'Índice remissivo no fim'**
  String get compileIndex;

  /// No description provided for @compileFigures.
  ///
  /// In pt, this message translates to:
  /// **'Índice de figuras depois do sumário'**
  String get compileFigures;

  /// No description provided for @compileReferencesNote.
  ///
  /// In pt, this message translates to:
  /// **'As entradas marcadas nos capítulos e as legendas das imagens entram aqui.'**
  String get compileReferencesNote;

  /// No description provided for @commandParagraph.
  ///
  /// In pt, this message translates to:
  /// **'Parágrafo…'**
  String get commandParagraph;

  /// No description provided for @paragraphDialogTitle.
  ///
  /// In pt, this message translates to:
  /// **'Parágrafo'**
  String get paragraphDialogTitle;

  /// No description provided for @paragraphDialogParts.
  ///
  /// In pt, this message translates to:
  /// **'Partes do parágrafo'**
  String get paragraphDialogParts;

  /// No description provided for @paragraphPartBackground.
  ///
  /// In pt, this message translates to:
  /// **'Fundo'**
  String get paragraphPartBackground;

  /// No description provided for @paragraphPartSpacing.
  ///
  /// In pt, this message translates to:
  /// **'Intervalo'**
  String get paragraphPartSpacing;

  /// No description provided for @paragraphPartBorders.
  ///
  /// In pt, this message translates to:
  /// **'Bordas'**
  String get paragraphPartBorders;

  /// No description provided for @paragraphPartTabs.
  ///
  /// In pt, this message translates to:
  /// **'Tabulações'**
  String get paragraphPartTabs;

  /// No description provided for @paragraphBackground.
  ///
  /// In pt, this message translates to:
  /// **'Cor de fundo do parágrafo'**
  String get paragraphBackground;

  /// No description provided for @paragraphBackgroundNone.
  ///
  /// In pt, this message translates to:
  /// **'Sem cor de fundo'**
  String get paragraphBackgroundNone;

  /// No description provided for @paragraphBackgroundNote.
  ///
  /// In pt, this message translates to:
  /// **'A cor vale para os parágrafos selecionados, de uma margem à outra.'**
  String get paragraphBackgroundNote;

  /// No description provided for @paragraphNoSpaceSameStyle.
  ///
  /// In pt, this message translates to:
  /// **'Não adicionar intervalo entre parágrafos do mesmo estilo'**
  String get paragraphNoSpaceSameStyle;

  /// No description provided for @paragraphNoSpaceNote.
  ///
  /// In pt, this message translates to:
  /// **'A caixa começa como o estilo do parágrafo está: o motor não diz o que foi mudado só neste parágrafo.'**
  String get paragraphNoSpaceNote;

  /// No description provided for @paragraphApply.
  ///
  /// In pt, this message translates to:
  /// **'Aplicar'**
  String get paragraphApply;

  /// No description provided for @borderSides.
  ///
  /// In pt, this message translates to:
  /// **'Onde'**
  String get borderSides;

  /// No description provided for @borderNone.
  ///
  /// In pt, this message translates to:
  /// **'Nenhuma'**
  String get borderNone;

  /// No description provided for @borderBox.
  ///
  /// In pt, this message translates to:
  /// **'Em volta'**
  String get borderBox;

  /// No description provided for @borderTop.
  ///
  /// In pt, this message translates to:
  /// **'Em cima'**
  String get borderTop;

  /// No description provided for @borderBottom.
  ///
  /// In pt, this message translates to:
  /// **'Embaixo'**
  String get borderBottom;

  /// No description provided for @borderTopBottom.
  ///
  /// In pt, this message translates to:
  /// **'Em cima e embaixo'**
  String get borderTopBottom;

  /// No description provided for @borderLeft.
  ///
  /// In pt, this message translates to:
  /// **'À esquerda'**
  String get borderLeft;

  /// No description provided for @borderWeight.
  ///
  /// In pt, this message translates to:
  /// **'Espessura'**
  String get borderWeight;

  /// No description provided for @borderThin.
  ///
  /// In pt, this message translates to:
  /// **'Fina'**
  String get borderThin;

  /// No description provided for @borderMedium.
  ///
  /// In pt, this message translates to:
  /// **'Média'**
  String get borderMedium;

  /// No description provided for @borderThick.
  ///
  /// In pt, this message translates to:
  /// **'Grossa'**
  String get borderThick;

  /// No description provided for @borderColor.
  ///
  /// In pt, this message translates to:
  /// **'Cor da borda'**
  String get borderColor;

  /// No description provided for @tabsCurrent.
  ///
  /// In pt, this message translates to:
  /// **'As tabulações do parágrafo'**
  String get tabsCurrent;

  /// No description provided for @tabsNone.
  ///
  /// In pt, this message translates to:
  /// **'Nenhuma tabulação, só as automáticas.'**
  String get tabsNone;

  /// No description provided for @tabsItem.
  ///
  /// In pt, this message translates to:
  /// **'{position}, {align}, {leader}'**
  String tabsItem(String position, String align, String leader);

  /// No description provided for @tabsRemove.
  ///
  /// In pt, this message translates to:
  /// **'Remover a tabulação em {position}'**
  String tabsRemove(String position);

  /// No description provided for @tabsNew.
  ///
  /// In pt, this message translates to:
  /// **'Nova tabulação'**
  String get tabsNew;

  /// No description provided for @tabsPosition.
  ///
  /// In pt, this message translates to:
  /// **'Posição em cm'**
  String get tabsPosition;

  /// No description provided for @tabsAlign.
  ///
  /// In pt, this message translates to:
  /// **'Alinhamento'**
  String get tabsAlign;

  /// No description provided for @tabsLeader.
  ///
  /// In pt, this message translates to:
  /// **'Preenchimento'**
  String get tabsLeader;

  /// No description provided for @tabAlignLeft.
  ///
  /// In pt, this message translates to:
  /// **'À esquerda'**
  String get tabAlignLeft;

  /// No description provided for @tabAlignCenter.
  ///
  /// In pt, this message translates to:
  /// **'Ao centro'**
  String get tabAlignCenter;

  /// No description provided for @tabAlignRight.
  ///
  /// In pt, this message translates to:
  /// **'À direita'**
  String get tabAlignRight;

  /// No description provided for @tabAlignDecimal.
  ///
  /// In pt, this message translates to:
  /// **'Decimal'**
  String get tabAlignDecimal;

  /// No description provided for @tabLeaderNone.
  ///
  /// In pt, this message translates to:
  /// **'Sem preenchimento'**
  String get tabLeaderNone;

  /// No description provided for @tabLeaderDots.
  ///
  /// In pt, this message translates to:
  /// **'Pontos'**
  String get tabLeaderDots;

  /// No description provided for @tabLeaderDashes.
  ///
  /// In pt, this message translates to:
  /// **'Traços'**
  String get tabLeaderDashes;

  /// No description provided for @tabLeaderLine.
  ///
  /// In pt, this message translates to:
  /// **'Linha'**
  String get tabLeaderLine;

  /// No description provided for @tabsAdd.
  ///
  /// In pt, this message translates to:
  /// **'Adicionar'**
  String get tabsAdd;

  /// No description provided for @tabsClear.
  ///
  /// In pt, this message translates to:
  /// **'Remover todas'**
  String get tabsClear;

  /// No description provided for @outlineStart.
  ///
  /// In pt, this message translates to:
  /// **'Início do documento'**
  String get outlineStart;

  /// No description provided for @outlineLevels.
  ///
  /// In pt, this message translates to:
  /// **'Mostrar até o nível'**
  String get outlineLevels;

  /// No description provided for @outlineAllLevels.
  ///
  /// In pt, this message translates to:
  /// **'Todos os níveis'**
  String get outlineAllLevels;

  /// No description provided for @outlineLevelN.
  ///
  /// In pt, this message translates to:
  /// **'Até o nível {n}'**
  String outlineLevelN(int n);

  /// No description provided for @outlineExpandAll.
  ///
  /// In pt, this message translates to:
  /// **'Expandir tudo'**
  String get outlineExpandAll;

  /// No description provided for @outlineCollapseAll.
  ///
  /// In pt, this message translates to:
  /// **'Recolher tudo'**
  String get outlineCollapseAll;

  /// No description provided for @outlineExpand.
  ///
  /// In pt, this message translates to:
  /// **'Expandir {title}'**
  String outlineExpand(String title);

  /// No description provided for @outlineCollapse.
  ///
  /// In pt, this message translates to:
  /// **'Recolher {title}'**
  String outlineCollapse(String title);

  /// No description provided for @infoCharactersWithSpaces.
  ///
  /// In pt, this message translates to:
  /// **'Caracteres (com espaços)'**
  String get infoCharactersWithSpaces;

  /// No description provided for @infoCharactersNoSpaces.
  ///
  /// In pt, this message translates to:
  /// **'Caracteres (sem espaços)'**
  String get infoCharactersNoSpaces;

  /// No description provided for @infoParagraphs.
  ///
  /// In pt, this message translates to:
  /// **'Parágrafos'**
  String get infoParagraphs;

  /// No description provided for @infoProperties.
  ///
  /// In pt, this message translates to:
  /// **'Propriedades'**
  String get infoProperties;

  /// No description provided for @infoTitle.
  ///
  /// In pt, this message translates to:
  /// **'Título'**
  String get infoTitle;

  /// No description provided for @infoSubject.
  ///
  /// In pt, this message translates to:
  /// **'Assunto'**
  String get infoSubject;

  /// No description provided for @infoAuthor.
  ///
  /// In pt, this message translates to:
  /// **'Autor'**
  String get infoAuthor;

  /// No description provided for @infoKeywords.
  ///
  /// In pt, this message translates to:
  /// **'Etiquetas, separadas por vírgula'**
  String get infoKeywords;

  /// No description provided for @infoComment.
  ///
  /// In pt, this message translates to:
  /// **'Comentário'**
  String get infoComment;

  /// No description provided for @infoApplyProperties.
  ///
  /// In pt, this message translates to:
  /// **'Aplicar as propriedades'**
  String get infoApplyProperties;

  /// No description provided for @infoUndoProperties.
  ///
  /// In pt, this message translates to:
  /// **'Desfazer as mudanças'**
  String get infoUndoProperties;

  /// No description provided for @commandPaintbrush.
  ///
  /// In pt, this message translates to:
  /// **'Copiar a formatação'**
  String get commandPaintbrush;

  /// No description provided for @commandChangeCase.
  ///
  /// In pt, this message translates to:
  /// **'Maiúsculas e minúsculas'**
  String get commandChangeCase;

  /// No description provided for @commandCaseSentence.
  ///
  /// In pt, this message translates to:
  /// **'Como numa frase'**
  String get commandCaseSentence;

  /// No description provided for @commandCaseLower.
  ///
  /// In pt, this message translates to:
  /// **'minúsculas'**
  String get commandCaseLower;

  /// No description provided for @commandCaseUpper.
  ///
  /// In pt, this message translates to:
  /// **'MAIÚSCULAS'**
  String get commandCaseUpper;

  /// No description provided for @commandCaseTitle.
  ///
  /// In pt, this message translates to:
  /// **'Cada Palavra Com Maiúscula'**
  String get commandCaseTitle;

  /// No description provided for @commandCaseToggle.
  ///
  /// In pt, this message translates to:
  /// **'iNVERTER mAIÚSCULAS'**
  String get commandCaseToggle;

  /// No description provided for @commandMultilevelList.
  ///
  /// In pt, this message translates to:
  /// **'Lista de vários níveis'**
  String get commandMultilevelList;

  /// No description provided for @commandListDecimal.
  ///
  /// In pt, this message translates to:
  /// **'Lista 1 · 1.1 · 1.1.1'**
  String get commandListDecimal;

  /// No description provided for @commandListRoman.
  ///
  /// In pt, this message translates to:
  /// **'Lista I. · A. · 1.'**
  String get commandListRoman;

  /// No description provided for @commandListLetters.
  ///
  /// In pt, this message translates to:
  /// **'Lista A. · 1. · a.'**
  String get commandListLetters;

  /// No description provided for @commandListParenthesis.
  ///
  /// In pt, this message translates to:
  /// **'Lista 1) · a) · 1)'**
  String get commandListParenthesis;

  /// No description provided for @commandListBullets.
  ///
  /// In pt, this message translates to:
  /// **'Lista de marcadores em níveis'**
  String get commandListBullets;

  /// No description provided for @commandListLevelDown.
  ///
  /// In pt, this message translates to:
  /// **'Descer um nível na lista'**
  String get commandListLevelDown;

  /// No description provided for @commandListLevelUp.
  ///
  /// In pt, this message translates to:
  /// **'Subir um nível na lista'**
  String get commandListLevelUp;

  /// No description provided for @commandColumns.
  ///
  /// In pt, this message translates to:
  /// **'{n, plural, =1{Uma coluna} other{{n} colunas}}'**
  String commandColumns(int n);

  /// No description provided for @commandLineNumbers.
  ///
  /// In pt, this message translates to:
  /// **'Números de linha'**
  String get commandLineNumbers;

  /// No description provided for @commandPageSize.
  ///
  /// In pt, this message translates to:
  /// **'Tamanho da página…'**
  String get commandPageSize;

  /// No description provided for @commandMargins.
  ///
  /// In pt, this message translates to:
  /// **'Margens…'**
  String get commandMargins;

  /// No description provided for @commandPageColor.
  ///
  /// In pt, this message translates to:
  /// **'Cor da página…'**
  String get commandPageColor;

  /// No description provided for @commandImageSize.
  ///
  /// In pt, this message translates to:
  /// **'Tamanho da imagem…'**
  String get commandImageSize;

  /// No description provided for @imageSizeTitle.
  ///
  /// In pt, this message translates to:
  /// **'Tamanho da imagem'**
  String get imageSizeTitle;

  /// No description provided for @commandInspectorText.
  ///
  /// In pt, this message translates to:
  /// **'Formatar: Texto'**
  String get commandInspectorText;

  /// No description provided for @commandInspectorParagraph.
  ///
  /// In pt, this message translates to:
  /// **'Formatar: Parágrafo'**
  String get commandInspectorParagraph;

  /// No description provided for @commandInspectorPage.
  ///
  /// In pt, this message translates to:
  /// **'Formatar: Página'**
  String get commandInspectorPage;

  /// No description provided for @commandInspectorImage.
  ///
  /// In pt, this message translates to:
  /// **'Formatar: Imagem'**
  String get commandInspectorImage;

  /// No description provided for @commandInspectorTable.
  ///
  /// In pt, this message translates to:
  /// **'Formatar: Tabela'**
  String get commandInspectorTable;

  /// No description provided for @menuFormatPanel.
  ///
  /// In pt, this message translates to:
  /// **'Painel Formatar'**
  String get menuFormatPanel;

  /// No description provided for @menuPanels.
  ///
  /// In pt, this message translates to:
  /// **'Painéis'**
  String get menuPanels;

  /// No description provided for @commandEmoji.
  ///
  /// In pt, this message translates to:
  /// **'Emoji…'**
  String get commandEmoji;

  /// No description provided for @emojiTitle.
  ///
  /// In pt, this message translates to:
  /// **'Emoji'**
  String get emojiTitle;

  /// No description provided for @emojiSearch.
  ///
  /// In pt, this message translates to:
  /// **'Buscar pelo nome'**
  String get emojiSearch;

  /// No description provided for @emojiEmpty.
  ///
  /// In pt, this message translates to:
  /// **'Nenhum emoji com esse nome.'**
  String get emojiEmpty;

  /// No description provided for @emojiInsert.
  ///
  /// In pt, this message translates to:
  /// **'Inserir {name}'**
  String emojiInsert(Object name);

  /// No description provided for @emojiGroupRecent.
  ///
  /// In pt, this message translates to:
  /// **'Usados por último'**
  String get emojiGroupRecent;

  /// No description provided for @emojiGroupSmileys.
  ///
  /// In pt, this message translates to:
  /// **'Rostos e emoções'**
  String get emojiGroupSmileys;

  /// No description provided for @emojiGroupPeople.
  ///
  /// In pt, this message translates to:
  /// **'Pessoas e corpo'**
  String get emojiGroupPeople;

  /// No description provided for @emojiGroupAnimals.
  ///
  /// In pt, this message translates to:
  /// **'Animais e natureza'**
  String get emojiGroupAnimals;

  /// No description provided for @emojiGroupFood.
  ///
  /// In pt, this message translates to:
  /// **'Comida e bebida'**
  String get emojiGroupFood;

  /// No description provided for @emojiGroupTravel.
  ///
  /// In pt, this message translates to:
  /// **'Viagens e lugares'**
  String get emojiGroupTravel;

  /// No description provided for @emojiGroupActivities.
  ///
  /// In pt, this message translates to:
  /// **'Atividades'**
  String get emojiGroupActivities;

  /// No description provided for @emojiGroupObjects.
  ///
  /// In pt, this message translates to:
  /// **'Objetos'**
  String get emojiGroupObjects;

  /// No description provided for @emojiGroupSymbols.
  ///
  /// In pt, this message translates to:
  /// **'Símbolos'**
  String get emojiGroupSymbols;

  /// No description provided for @emojiGroupFlags.
  ///
  /// In pt, this message translates to:
  /// **'Bandeiras'**
  String get emojiGroupFlags;

  /// No description provided for @emojiGroupResults.
  ///
  /// In pt, this message translates to:
  /// **'Resultados'**
  String get emojiGroupResults;

  /// No description provided for @emojiGroupSkin.
  ///
  /// In pt, this message translates to:
  /// **'Tom de pele'**
  String get emojiGroupSkin;

  /// No description provided for @menuZoom.
  ///
  /// In pt, this message translates to:
  /// **'Zoom'**
  String get menuZoom;

  /// No description provided for @commandWatermark.
  ///
  /// In pt, this message translates to:
  /// **'Marca d\'água…'**
  String get commandWatermark;

  /// No description provided for @commandRemoveWatermark.
  ///
  /// In pt, this message translates to:
  /// **'Tirar a marca d\'água'**
  String get commandRemoveWatermark;

  /// No description provided for @commandArrangeFront.
  ///
  /// In pt, this message translates to:
  /// **'Trazer para a frente'**
  String get commandArrangeFront;

  /// No description provided for @commandArrangeForward.
  ///
  /// In pt, this message translates to:
  /// **'Avançar um'**
  String get commandArrangeForward;

  /// No description provided for @commandArrangeBackward.
  ///
  /// In pt, this message translates to:
  /// **'Recuar um'**
  String get commandArrangeBackward;

  /// No description provided for @commandArrangeBack.
  ///
  /// In pt, this message translates to:
  /// **'Enviar para trás'**
  String get commandArrangeBack;

  /// No description provided for @commandTextBox.
  ///
  /// In pt, this message translates to:
  /// **'Caixa de texto'**
  String get commandTextBox;

  /// No description provided for @commandDateTime.
  ///
  /// In pt, this message translates to:
  /// **'Data e hora'**
  String get commandDateTime;

  /// No description provided for @groupColumns.
  ///
  /// In pt, this message translates to:
  /// **'Colunas'**
  String get groupColumns;

  /// No description provided for @groupPageBackground.
  ///
  /// In pt, this message translates to:
  /// **'Fundo da página'**
  String get groupPageBackground;

  /// No description provided for @groupOrder.
  ///
  /// In pt, this message translates to:
  /// **'Ordem'**
  String get groupOrder;

  /// No description provided for @groupText.
  ///
  /// In pt, this message translates to:
  /// **'Texto'**
  String get groupText;

  /// No description provided for @pageColor.
  ///
  /// In pt, this message translates to:
  /// **'Cor da página'**
  String get pageColor;

  /// No description provided for @pageColorNone.
  ///
  /// In pt, this message translates to:
  /// **'Sem cor'**
  String get pageColorNone;

  /// No description provided for @pageColorCream.
  ///
  /// In pt, this message translates to:
  /// **'Creme'**
  String get pageColorCream;

  /// No description provided for @pageColorGray.
  ///
  /// In pt, this message translates to:
  /// **'Cinza-claro'**
  String get pageColorGray;

  /// No description provided for @pageColorBlue.
  ///
  /// In pt, this message translates to:
  /// **'Azul-claro'**
  String get pageColorBlue;

  /// No description provided for @pageColorGreen.
  ///
  /// In pt, this message translates to:
  /// **'Verde-claro'**
  String get pageColorGreen;

  /// No description provided for @pageColorYellow.
  ///
  /// In pt, this message translates to:
  /// **'Amarelo-claro'**
  String get pageColorYellow;

  /// No description provided for @watermarkTitle.
  ///
  /// In pt, this message translates to:
  /// **'Marca d\'água'**
  String get watermarkTitle;

  /// No description provided for @watermarkText.
  ///
  /// In pt, this message translates to:
  /// **'O texto'**
  String get watermarkText;

  /// No description provided for @watermarkHint.
  ///
  /// In pt, this message translates to:
  /// **'RASCUNHO'**
  String get watermarkHint;

  /// No description provided for @watermarkColor.
  ///
  /// In pt, this message translates to:
  /// **'A cor'**
  String get watermarkColor;

  /// No description provided for @watermarkColorN.
  ///
  /// In pt, this message translates to:
  /// **'Cor {n}'**
  String watermarkColorN(int n);

  /// No description provided for @watermarkLayout.
  ///
  /// In pt, this message translates to:
  /// **'A direção'**
  String get watermarkLayout;

  /// No description provided for @watermarkDiagonal.
  ///
  /// In pt, this message translates to:
  /// **'Na diagonal'**
  String get watermarkDiagonal;

  /// No description provided for @watermarkHorizontal.
  ///
  /// In pt, this message translates to:
  /// **'Na horizontal'**
  String get watermarkHorizontal;

  /// No description provided for @watermarkNote.
  ///
  /// In pt, this message translates to:
  /// **'A marca d\'água vai no cabeçalho de cada página. Tirar o cabeçalho tira ela junto.'**
  String get watermarkNote;

  /// No description provided for @watermarkApply.
  ///
  /// In pt, this message translates to:
  /// **'Aplicar'**
  String get watermarkApply;

  /// No description provided for @prefSpellIgnoreUpper.
  ///
  /// In pt, this message translates to:
  /// **'Não verificar as palavras em MAIÚSCULAS'**
  String get prefSpellIgnoreUpper;

  /// No description provided for @prefSpellIgnoreDigits.
  ///
  /// In pt, this message translates to:
  /// **'Não verificar as palavras com números'**
  String get prefSpellIgnoreDigits;

  /// No description provided for @prefSpellRulesNote.
  ///
  /// In pt, this message translates to:
  /// **'As regras da ortografia valem na próxima vez que o Quill abrir: o LibreOffice só as lê ao ligar.'**
  String get prefSpellRulesNote;

  /// No description provided for @prefQuickAccess.
  ///
  /// In pt, this message translates to:
  /// **'Acesso rápido'**
  String get prefQuickAccess;

  /// No description provided for @prefQuickAccessNote.
  ///
  /// In pt, this message translates to:
  /// **'Os botões antes do Arquivo, na faixa. Até 12.'**
  String get prefQuickAccessNote;

  /// No description provided for @prefQuickAccessUp.
  ///
  /// In pt, this message translates to:
  /// **'Subir {name}'**
  String prefQuickAccessUp(String name);

  /// No description provided for @prefQuickAccessDown.
  ///
  /// In pt, this message translates to:
  /// **'Descer {name}'**
  String prefQuickAccessDown(String name);

  /// No description provided for @prefQuickAccessRemove.
  ///
  /// In pt, this message translates to:
  /// **'Tirar {name}'**
  String prefQuickAccessRemove(String name);

  /// No description provided for @prefQuickAccessAdd.
  ///
  /// In pt, this message translates to:
  /// **'Adicionar um comando'**
  String get prefQuickAccessAdd;

  /// No description provided for @prefQuickAccessDefault.
  ///
  /// In pt, this message translates to:
  /// **'Voltar ao padrão'**
  String get prefQuickAccessDefault;

  /// No description provided for @prefShortcutsNote.
  ///
  /// In pt, this message translates to:
  /// **'Cada comando pode ter o seu atalho, por cima do jogo escolhido. Os em destaque são os seus.'**
  String get prefShortcutsNote;

  /// No description provided for @prefShortcutsFilter.
  ///
  /// In pt, this message translates to:
  /// **'Procurar um comando ou atalho'**
  String get prefShortcutsFilter;

  /// No description provided for @prefShortcutsResetAll.
  ///
  /// In pt, this message translates to:
  /// **'Voltar todos ao jogo'**
  String get prefShortcutsResetAll;

  /// No description provided for @prefShortcutChange.
  ///
  /// In pt, this message translates to:
  /// **'Mudar'**
  String get prefShortcutChange;

  /// No description provided for @shortcutDialogTitle.
  ///
  /// In pt, this message translates to:
  /// **'Atalho de {name}'**
  String shortcutDialogTitle(String name);

  /// No description provided for @shortcutNone.
  ///
  /// In pt, this message translates to:
  /// **'Sem atalho agora.'**
  String get shortcutNone;

  /// No description provided for @shortcutCurrent.
  ///
  /// In pt, this message translates to:
  /// **'Agora: {keys}'**
  String shortcutCurrent(String keys);

  /// No description provided for @shortcutPress.
  ///
  /// In pt, this message translates to:
  /// **'Pressione as teclas do atalho'**
  String get shortcutPress;

  /// No description provided for @shortcutUnusable.
  ///
  /// In pt, this message translates to:
  /// **'Use Ctrl ou Alt com uma tecla, ou uma tecla F: uma letra sozinha é texto.'**
  String get shortcutUnusable;

  /// No description provided for @shortcutTaken.
  ///
  /// In pt, this message translates to:
  /// **'Este já é o atalho de {name}. Atribuir tira dele.'**
  String shortcutTaken(String name);

  /// No description provided for @shortcutRemove.
  ///
  /// In pt, this message translates to:
  /// **'Sem atalho'**
  String get shortcutRemove;

  /// No description provided for @shortcutReset.
  ///
  /// In pt, this message translates to:
  /// **'O do jogo'**
  String get shortcutReset;

  /// No description provided for @shortcutAssign.
  ///
  /// In pt, this message translates to:
  /// **'Atribuir'**
  String get shortcutAssign;

  /// No description provided for @commandNewFromTemplate.
  ///
  /// In pt, this message translates to:
  /// **'Novo a partir do modelo…'**
  String get commandNewFromTemplate;

  /// No description provided for @commandSaveAsTemplate.
  ///
  /// In pt, this message translates to:
  /// **'Salvar como modelo…'**
  String get commandSaveAsTemplate;

  /// No description provided for @commandSaveBookTemplate.
  ///
  /// In pt, this message translates to:
  /// **'Salvar os estilos como modelo do livro'**
  String get commandSaveBookTemplate;

  /// No description provided for @templatesNewTitle.
  ///
  /// In pt, this message translates to:
  /// **'Novo a partir do modelo'**
  String get templatesNewTitle;

  /// No description provided for @templatesNone.
  ///
  /// In pt, this message translates to:
  /// **'Nenhum modelo ainda. \"Salvar como modelo\" grava os estilos de um documento em {folder}.'**
  String templatesNone(String folder);

  /// No description provided for @templatesOfBook.
  ///
  /// In pt, this message translates to:
  /// **'Os estilos do livro (estilos.ott)'**
  String get templatesOfBook;

  /// No description provided for @templatesOpenFolder.
  ///
  /// In pt, this message translates to:
  /// **'Abrir a pasta dos modelos'**
  String get templatesOpenFolder;

  /// No description provided for @templatesOpenFailed.
  ///
  /// In pt, this message translates to:
  /// **'O modelo não abriu.'**
  String get templatesOpenFailed;

  /// No description provided for @templatesSaveTitle.
  ///
  /// In pt, this message translates to:
  /// **'Salvar como modelo'**
  String get templatesSaveTitle;

  /// No description provided for @templatesSaveNote.
  ///
  /// In pt, this message translates to:
  /// **'O modelo guarda os estilos deste documento (a página, os parágrafos, os títulos), sem o texto.'**
  String get templatesSaveNote;

  /// No description provided for @templatesName.
  ///
  /// In pt, this message translates to:
  /// **'O nome do modelo'**
  String get templatesName;

  /// No description provided for @templatesExists.
  ///
  /// In pt, this message translates to:
  /// **'Já existe um modelo com esse nome.'**
  String get templatesExists;

  /// No description provided for @templatesReplace.
  ///
  /// In pt, this message translates to:
  /// **'Substituir'**
  String get templatesReplace;

  /// No description provided for @templatesSave.
  ///
  /// In pt, this message translates to:
  /// **'Salvar'**
  String get templatesSave;

  /// No description provided for @templatesSaved.
  ///
  /// In pt, this message translates to:
  /// **'O modelo {name} foi salvo.'**
  String templatesSaved(String name);

  /// No description provided for @templatesBookSaved.
  ///
  /// In pt, this message translates to:
  /// **'Os estilos viraram o modelo do livro: os capítulos novos nascem dele.'**
  String get templatesBookSaved;

  /// No description provided for @templatesSaveFailed.
  ///
  /// In pt, this message translates to:
  /// **'O modelo não foi salvo.'**
  String get templatesSaveFailed;

  /// No description provided for @zenSound.
  ///
  /// In pt, this message translates to:
  /// **'Som'**
  String get zenSound;

  /// No description provided for @prefTypewriterSound.
  ///
  /// In pt, this message translates to:
  /// **'Sons da máquina de escrever'**
  String get prefTypewriterSound;

  /// No description provided for @prefTypewriterSoundNote.
  ///
  /// In pt, this message translates to:
  /// **'No modo zen, com a máquina de escrever ligada: o som de cada tecla, do espaço e do retorno do carro, e o sino perto da margem direita. Os sons são feitos pelo próprio Quill, sem arquivos.'**
  String get prefTypewriterSoundNote;

  /// No description provided for @prefTypewriterVolume.
  ///
  /// In pt, this message translates to:
  /// **'Volume dos sons'**
  String get prefTypewriterVolume;

  /// No description provided for @prefVolumeLow.
  ///
  /// In pt, this message translates to:
  /// **'Baixo'**
  String get prefVolumeLow;

  /// No description provided for @prefVolumeMedium.
  ///
  /// In pt, this message translates to:
  /// **'Médio'**
  String get prefVolumeMedium;

  /// No description provided for @prefVolumeHigh.
  ///
  /// In pt, this message translates to:
  /// **'Alto'**
  String get prefVolumeHigh;

  /// No description provided for @panelWidthLabel.
  ///
  /// In pt, this message translates to:
  /// **'Largura do painel {name}'**
  String panelWidthLabel(String name);

  /// No description provided for @panelWidthValue.
  ///
  /// In pt, this message translates to:
  /// **'{n} pixels'**
  String panelWidthValue(int n);

  /// No description provided for @beatsTitle.
  ///
  /// In pt, this message translates to:
  /// **'Batidas'**
  String get beatsTitle;

  /// No description provided for @beatsNoChapter.
  ///
  /// In pt, this message translates to:
  /// **'Abra um capítulo do livro para ver as batidas dele.'**
  String get beatsNoChapter;

  /// No description provided for @beatsNew.
  ///
  /// In pt, this message translates to:
  /// **'Nova batida'**
  String get beatsNew;

  /// No description provided for @beatsNewHint.
  ///
  /// In pt, this message translates to:
  /// **'Nova batida (Enter)'**
  String get beatsNewHint;

  /// No description provided for @beatsProgress.
  ///
  /// In pt, this message translates to:
  /// **'{done} de {total}'**
  String beatsProgress(int done, int total);

  /// No description provided for @beatsEmpty.
  ///
  /// In pt, this message translates to:
  /// **'Nenhuma batida ainda. Escreva o que acontece neste capítulo, uma batida por vez.'**
  String get beatsEmpty;

  /// No description provided for @beatsInThisChapter.
  ///
  /// In pt, this message translates to:
  /// **'Neste capítulo'**
  String get beatsInThisChapter;

  /// No description provided for @beatsInThisChapterWait.
  ///
  /// In pt, this message translates to:
  /// **'Procurando as notas citadas…'**
  String get beatsInThisChapterWait;

  /// No description provided for @beatsInThisChapterNone.
  ///
  /// In pt, this message translates to:
  /// **'Nenhuma nota citada no texto.'**
  String get beatsInThisChapterNone;

  /// No description provided for @beatsEdit.
  ///
  /// In pt, this message translates to:
  /// **'Editar a batida'**
  String get beatsEdit;

  /// No description provided for @beatsEditOf.
  ///
  /// In pt, this message translates to:
  /// **'Editar a batida: {text}'**
  String beatsEditOf(String text);

  /// No description provided for @beatsRemove.
  ///
  /// In pt, this message translates to:
  /// **'Remover a batida'**
  String get beatsRemove;

  /// No description provided for @beatsRemoveOf.
  ///
  /// In pt, this message translates to:
  /// **'Remover a batida: {text}'**
  String beatsRemoveOf(String text);

  /// No description provided for @beatsRemoved.
  ///
  /// In pt, this message translates to:
  /// **'Batida removida.'**
  String get beatsRemoved;

  /// No description provided for @commandBeats.
  ///
  /// In pt, this message translates to:
  /// **'Batidas do capítulo'**
  String get commandBeats;

  /// No description provided for @commandRoteiro.
  ///
  /// In pt, this message translates to:
  /// **'Roteiro do livro'**
  String get commandRoteiro;

  /// No description provided for @statusBeats.
  ///
  /// In pt, this message translates to:
  /// **'Batidas {count}'**
  String statusBeats(String count);

  /// No description provided for @statusBeatsTooltip.
  ///
  /// In pt, this message translates to:
  /// **'Abrir as batidas do capítulo'**
  String get statusBeatsTooltip;

  /// No description provided for @beatsClose.
  ///
  /// In pt, this message translates to:
  /// **'Fechar as batidas'**
  String get beatsClose;

  /// No description provided for @roteiroTitle.
  ///
  /// In pt, this message translates to:
  /// **'Roteiro de {book}'**
  String roteiroTitle(String book);

  /// No description provided for @roteiroFilter.
  ///
  /// In pt, this message translates to:
  /// **'Filtrar as batidas'**
  String get roteiroFilter;

  /// No description provided for @roteiroShow.
  ///
  /// In pt, this message translates to:
  /// **'Mostrar'**
  String get roteiroShow;

  /// No description provided for @roteiroAll.
  ///
  /// In pt, this message translates to:
  /// **'Todas'**
  String get roteiroAll;

  /// No description provided for @roteiroPending.
  ///
  /// In pt, this message translates to:
  /// **'Por fazer'**
  String get roteiroPending;

  /// No description provided for @roteiroEmpty.
  ///
  /// In pt, this message translates to:
  /// **'Nenhuma batida passa no filtro.'**
  String get roteiroEmpty;

  /// No description provided for @roteiroDropHere.
  ///
  /// In pt, this message translates to:
  /// **'Solte uma batida aqui.'**
  String get roteiroDropHere;

  /// No description provided for @roteiroMoveTitle.
  ///
  /// In pt, this message translates to:
  /// **'Mover para o capítulo'**
  String get roteiroMoveTitle;

  /// No description provided for @roteiroMove.
  ///
  /// In pt, this message translates to:
  /// **'Mover para o capítulo…'**
  String get roteiroMove;

  /// No description provided for @roteiroMoveOf.
  ///
  /// In pt, this message translates to:
  /// **'Mover para o capítulo: {text}'**
  String roteiroMoveOf(String text);

  /// No description provided for @binderManuscript.
  ///
  /// In pt, this message translates to:
  /// **'Manuscrito'**
  String get binderManuscript;

  /// No description provided for @binderDrafts.
  ///
  /// In pt, this message translates to:
  /// **'Rascunhos'**
  String get binderDrafts;

  /// No description provided for @binderDraftsHint.
  ///
  /// In pt, this message translates to:
  /// **'fora do livro'**
  String get binderDraftsHint;

  /// No description provided for @binderReference.
  ///
  /// In pt, this message translates to:
  /// **'Referência'**
  String get binderReference;

  /// No description provided for @binderNotes.
  ///
  /// In pt, this message translates to:
  /// **'Notas'**
  String get binderNotes;

  /// No description provided for @binderNotesNone.
  ///
  /// In pt, this message translates to:
  /// **'Nenhuma nota ainda'**
  String get binderNotesNone;

  /// No description provided for @binderNotesCount.
  ///
  /// In pt, this message translates to:
  /// **'{count, plural, =1{1 nota} other{{count} notas}}'**
  String binderNotesCount(int count);

  /// No description provided for @binderOldVersions.
  ///
  /// In pt, this message translates to:
  /// **'Versões antigas'**
  String get binderOldVersions;

  /// No description provided for @binderOldVersionsOpen.
  ///
  /// In pt, this message translates to:
  /// **'Os instantâneos dos capítulos'**
  String get binderOldVersionsOpen;

  /// No description provided for @binderDraftKind.
  ///
  /// In pt, this message translates to:
  /// **'rascunho'**
  String get binderDraftKind;

  /// No description provided for @binderReferenceKind.
  ///
  /// In pt, this message translates to:
  /// **'referência'**
  String get binderReferenceKind;

  /// No description provided for @binderPinned.
  ///
  /// In pt, this message translates to:
  /// **'fixa'**
  String get binderPinned;

  /// No description provided for @binderPin.
  ///
  /// In pt, this message translates to:
  /// **'Fixar (abre com o livro)'**
  String get binderPin;

  /// No description provided for @binderUnpin.
  ///
  /// In pt, this message translates to:
  /// **'Desafixar'**
  String get binderUnpin;

  /// No description provided for @binderDemote.
  ///
  /// In pt, this message translates to:
  /// **'Mover para rascunhos'**
  String get binderDemote;

  /// No description provided for @commandNewDraft.
  ///
  /// In pt, this message translates to:
  /// **'Novo rascunho'**
  String get commandNewDraft;

  /// No description provided for @commandNewReference.
  ///
  /// In pt, this message translates to:
  /// **'Nova referência'**
  String get commandNewReference;

  /// No description provided for @commandPromoteDraft.
  ///
  /// In pt, this message translates to:
  /// **'Promover a capítulo…'**
  String get commandPromoteDraft;

  /// No description provided for @draftTab.
  ///
  /// In pt, this message translates to:
  /// **'Rascunho · {title}'**
  String draftTab(String title);

  /// No description provided for @draftBanner.
  ///
  /// In pt, this message translates to:
  /// **'Este rascunho fica fora do manuscrito: não entra no compilar, na busca do livro nem na meta.'**
  String get draftBanner;

  /// No description provided for @newDraftTitle.
  ///
  /// In pt, this message translates to:
  /// **'Novo rascunho'**
  String get newDraftTitle;

  /// No description provided for @newReferenceTitle.
  ///
  /// In pt, this message translates to:
  /// **'Nova referência'**
  String get newReferenceTitle;

  /// No description provided for @promoteTitle.
  ///
  /// In pt, this message translates to:
  /// **'Promover a capítulo'**
  String get promoteTitle;

  /// No description provided for @promoteAfter.
  ///
  /// In pt, this message translates to:
  /// **'Depois de'**
  String get promoteAfter;

  /// No description provided for @promoteEnd.
  ///
  /// In pt, this message translates to:
  /// **'No fim'**
  String get promoteEnd;

  /// No description provided for @promoteReplace.
  ///
  /// In pt, this message translates to:
  /// **'O capítulo escolhido vira rascunho, e o rascunho toma o lugar e o número dele.'**
  String get promoteReplace;

  /// No description provided for @promoteWhere.
  ///
  /// In pt, this message translates to:
  /// **'Onde'**
  String get promoteWhere;

  /// No description provided for @promoteChapter.
  ///
  /// In pt, this message translates to:
  /// **'O capítulo'**
  String get promoteChapter;

  /// No description provided for @promoteAccept.
  ///
  /// In pt, this message translates to:
  /// **'Promover'**
  String get promoteAccept;

  /// No description provided for @promoteFailed.
  ///
  /// In pt, this message translates to:
  /// **'Não deu para promover o rascunho: o livro ficou como estava.'**
  String get promoteFailed;

  /// No description provided for @demoteFailed.
  ///
  /// In pt, this message translates to:
  /// **'Não deu para mover o capítulo para os rascunhos: o livro ficou como estava.'**
  String get demoteFailed;

  /// No description provided for @searchIncludeExtras.
  ///
  /// In pt, this message translates to:
  /// **'Também rascunhos e referência'**
  String get searchIncludeExtras;

  /// No description provided for @statusOutsideGoal.
  ///
  /// In pt, this message translates to:
  /// **'Fora da meta'**
  String get statusOutsideGoal;

  /// No description provided for @statusDraftWords.
  ///
  /// In pt, this message translates to:
  /// **'Rascunho · {words}'**
  String statusDraftWords(String words);

  /// No description provided for @statusReferenceWords.
  ///
  /// In pt, this message translates to:
  /// **'Referência · {words}'**
  String statusReferenceWords(String words);

  /// No description provided for @statusNoteWords.
  ///
  /// In pt, this message translates to:
  /// **'Nota · {words}'**
  String statusNoteWords(String words);

  /// No description provided for @promoteReplaceShort.
  ///
  /// In pt, this message translates to:
  /// **'No lugar de'**
  String get promoteReplaceShort;

  /// No description provided for @searchSectionBookDocs.
  ///
  /// In pt, this message translates to:
  /// **'Documentos do livro'**
  String get searchSectionBookDocs;

  /// No description provided for @snapshotsOf.
  ///
  /// In pt, this message translates to:
  /// **'Os instantâneos de'**
  String get snapshotsOf;

  /// No description provided for @noteSheetTitle.
  ///
  /// In pt, this message translates to:
  /// **'Ficha'**
  String get noteSheetTitle;

  /// No description provided for @noteSheetNone.
  ///
  /// In pt, this message translates to:
  /// **'Esta nota não está mais no livro.'**
  String get noteSheetNone;

  /// No description provided for @noteSheetClose.
  ///
  /// In pt, this message translates to:
  /// **'Fechar a ficha'**
  String get noteSheetClose;

  /// No description provided for @noteTimelineEmptyOdt.
  ///
  /// In pt, this message translates to:
  /// **'Nenhum evento ainda. Escreva uma lista na nota, um evento por item: \"Ano 3: a Poeira chega\".'**
  String get noteTimelineEmptyOdt;

  /// No description provided for @noteAppearsIn.
  ///
  /// In pt, this message translates to:
  /// **'Aparece em'**
  String get noteAppearsIn;

  /// No description provided for @noteAppearsInNone.
  ///
  /// In pt, this message translates to:
  /// **'Nenhum capítulo cita o nome ou um apelido.'**
  String get noteAppearsInNone;

  /// No description provided for @noteCitedBy.
  ///
  /// In pt, this message translates to:
  /// **'Citada por'**
  String get noteCitedBy;

  /// No description provided for @noteCitedByNone.
  ///
  /// In pt, this message translates to:
  /// **'Nenhuma nota ou referência liga a esta.'**
  String get noteCitedByNone;

  /// No description provided for @noteLinkMissing.
  ///
  /// In pt, this message translates to:
  /// **'A nota não existe mais.'**
  String get noteLinkMissing;

  /// No description provided for @commandInsertNoteLink.
  ///
  /// In pt, this message translates to:
  /// **'Ligação a uma nota…'**
  String get commandInsertNoteLink;

  /// No description provided for @commandThesaurus.
  ///
  /// In pt, this message translates to:
  /// **'Sinônimos…'**
  String get commandThesaurus;

  /// No description provided for @thesaurusTitle.
  ///
  /// In pt, this message translates to:
  /// **'Sinônimos'**
  String get thesaurusTitle;

  /// No description provided for @thesaurusField.
  ///
  /// In pt, this message translates to:
  /// **'Palavra'**
  String get thesaurusField;

  /// No description provided for @thesaurusSearch.
  ///
  /// In pt, this message translates to:
  /// **'Procurar'**
  String get thesaurusSearch;

  /// No description provided for @thesaurusReplace.
  ///
  /// In pt, this message translates to:
  /// **'Trocar'**
  String get thesaurusReplace;

  /// No description provided for @thesaurusNotFound.
  ///
  /// In pt, this message translates to:
  /// **'O dicionário não tem “{word}”. Tente a forma básica: o verbo no infinitivo, o nome no singular.'**
  String thesaurusNotFound(String word);

  /// No description provided for @thesaurusOtherForm.
  ///
  /// In pt, this message translates to:
  /// **'O dicionário não tem “{word}”. Estes são os sinônimos de “{form}”; a troca entra como está na lista, sem plural nem gênero.'**
  String thesaurusOtherForm(String word, String form);

  /// No description provided for @thesaurusMissing.
  ///
  /// In pt, this message translates to:
  /// **'Não há um dicionário de sinônimos deste idioma no computador. Para o português, instale o pacote mythes-pt-br (Debian e Ubuntu) ou mythes-pt (Fedora).'**
  String get thesaurusMissing;

  /// No description provided for @thesaurusUnreadable.
  ///
  /// In pt, this message translates to:
  /// **'O dicionário de sinônimos está no computador, mas o Quill não conseguiu ler. Reinstalar o pacote dele costuma resolver.'**
  String get thesaurusUnreadable;

  /// No description provided for @insertNoteLinkTitle.
  ///
  /// In pt, this message translates to:
  /// **'Ligar a uma nota ou a um capítulo'**
  String get insertNoteLinkTitle;

  /// No description provided for @insertNoteLinkFilter.
  ///
  /// In pt, this message translates to:
  /// **'Buscar'**
  String get insertNoteLinkFilter;

  /// No description provided for @notesMigrationFailed.
  ///
  /// In pt, this message translates to:
  /// **'Estas notas ficaram em Markdown (o motor não as converteu): {names}'**
  String notesMigrationFailed(String names);

  /// No description provided for @commandImportProject.
  ///
  /// In pt, this message translates to:
  /// **'Importar um projeto…'**
  String get commandImportProject;

  /// No description provided for @importKindReference.
  ///
  /// In pt, this message translates to:
  /// **'Referência'**
  String get importKindReference;

  /// No description provided for @importKindNotes.
  ///
  /// In pt, this message translates to:
  /// **'Notas, uma por título'**
  String get importKindNotes;

  /// No description provided for @importKindBeats.
  ///
  /// In pt, this message translates to:
  /// **'Batidas'**
  String get importKindBeats;

  /// No description provided for @importKindChapters.
  ///
  /// In pt, this message translates to:
  /// **'Capítulo'**
  String get importKindChapters;

  /// No description provided for @importKindDraft.
  ///
  /// In pt, this message translates to:
  /// **'Rascunho'**
  String get importKindDraft;

  /// No description provided for @importKindOldVersion.
  ///
  /// In pt, this message translates to:
  /// **'Versão antiga de…'**
  String get importKindOldVersion;

  /// No description provided for @importKindSkip.
  ///
  /// In pt, this message translates to:
  /// **'Não importar'**
  String get importKindSkip;

  /// No description provided for @importProjectTitle.
  ///
  /// In pt, this message translates to:
  /// **'Importar um projeto · passo {step} de 3'**
  String importProjectTitle(int step);

  /// No description provided for @importProjectStep1.
  ///
  /// In pt, this message translates to:
  /// **'O que é cada arquivo. A sugestão vem do nome e do conteúdo; troque o que não estiver certo. Os originais não mudam.'**
  String get importProjectStep1;

  /// No description provided for @importProjectStep2.
  ///
  /// In pt, this message translates to:
  /// **'O tipo de cada título, nos arquivos que viram notas.'**
  String get importProjectStep2;

  /// No description provided for @importProjectStep3.
  ///
  /// In pt, this message translates to:
  /// **'Conferir. Um capítulo que ganha batidas ganha antes um instantâneo \"antes de importar\". Se algo falhar no meio, o livro fica como estava.'**
  String get importProjectStep3;

  /// No description provided for @importProjectWhatOf.
  ///
  /// In pt, this message translates to:
  /// **'O que {name} vira'**
  String importProjectWhatOf(String name);

  /// No description provided for @importProjectChapterOf.
  ///
  /// In pt, this message translates to:
  /// **'O capítulo de {name}'**
  String importProjectChapterOf(String name);

  /// No description provided for @importProjectPickChapter.
  ///
  /// In pt, this message translates to:
  /// **'Escolha o capítulo'**
  String get importProjectPickChapter;

  /// No description provided for @importProjectKindOf.
  ///
  /// In pt, this message translates to:
  /// **'O tipo de {title}'**
  String importProjectKindOf(String title);

  /// No description provided for @importProjectBecomes.
  ///
  /// In pt, this message translates to:
  /// **'{name} → {kind}'**
  String importProjectBecomes(String name, String kind);

  /// No description provided for @importProjectNothing.
  ///
  /// In pt, this message translates to:
  /// **'Nada para importar.'**
  String get importProjectNothing;

  /// No description provided for @importProjectBack.
  ///
  /// In pt, this message translates to:
  /// **'Voltar'**
  String get importProjectBack;

  /// No description provided for @importProjectNext.
  ///
  /// In pt, this message translates to:
  /// **'Próximo'**
  String get importProjectNext;

  /// No description provided for @importProjectRun.
  ///
  /// In pt, this message translates to:
  /// **'Importar'**
  String get importProjectRun;

  /// No description provided for @importProjectEmpty.
  ///
  /// In pt, this message translates to:
  /// **'Nenhum arquivo .md, .docx, .odt ou .txt nesta pasta.'**
  String get importProjectEmpty;

  /// No description provided for @importProjectDone.
  ///
  /// In pt, this message translates to:
  /// **'Projeto importado.'**
  String get importProjectDone;

  /// No description provided for @importProjectNewChapters.
  ///
  /// In pt, this message translates to:
  /// **'Projeto importado. Batidas sem capítulo viraram capítulos novos e vazios: {titles}'**
  String importProjectNewChapters(String titles);

  /// No description provided for @importProjectFailed.
  ///
  /// In pt, this message translates to:
  /// **'A importação parou no meio: o livro ficou como estava, e os arquivos novos foram para a lixeira.'**
  String get importProjectFailed;

  /// No description provided for @commandPlugins.
  ///
  /// In pt, this message translates to:
  /// **'Gerenciar plugins…'**
  String get commandPlugins;

  /// No description provided for @menuPlugins.
  ///
  /// In pt, this message translates to:
  /// **'Plugins'**
  String get menuPlugins;

  /// No description provided for @pluginsNote.
  ///
  /// In pt, this message translates to:
  /// **'Um plugin roda separado do Quill, sem internet e sem acesso aos seus arquivos, e só faz o que as permissões dele dizem. Instale só de quem você confia.'**
  String get pluginsNote;

  /// No description provided for @pluginsEmpty.
  ///
  /// In pt, this message translates to:
  /// **'Nenhum plugin instalado.'**
  String get pluginsEmpty;

  /// No description provided for @pluginsInstall.
  ///
  /// In pt, this message translates to:
  /// **'Instalar de uma pasta…'**
  String get pluginsInstall;

  /// No description provided for @pluginsPickFolder.
  ///
  /// In pt, this message translates to:
  /// **'Escolher esta pasta'**
  String get pluginsPickFolder;

  /// No description provided for @pluginInstallTitle.
  ///
  /// In pt, this message translates to:
  /// **'Instalar “{name}”?'**
  String pluginInstallTitle(String name);

  /// No description provided for @pluginChangedTitle.
  ///
  /// In pt, this message translates to:
  /// **'“{name}” mudou. Ligar assim mesmo?'**
  String pluginChangedTitle(String name);

  /// No description provided for @pluginChangedBody.
  ///
  /// In pt, this message translates to:
  /// **'Os arquivos dele não são mais os que você aceitou. Ligue só se foi você quem o atualizou.'**
  String get pluginChangedBody;

  /// No description provided for @pluginBy.
  ///
  /// In pt, this message translates to:
  /// **'Versão {version} · {author}'**
  String pluginBy(String version, String author);

  /// No description provided for @pluginAsks.
  ///
  /// In pt, this message translates to:
  /// **'Ele vai poder:'**
  String get pluginAsks;

  /// No description provided for @pluginAsksNothing.
  ///
  /// In pt, this message translates to:
  /// **'Não pede nenhuma permissão.'**
  String get pluginAsksNothing;

  /// No description provided for @pluginInstall.
  ///
  /// In pt, this message translates to:
  /// **'Instalar'**
  String get pluginInstall;

  /// No description provided for @pluginTurnOn.
  ///
  /// In pt, this message translates to:
  /// **'Ligar'**
  String get pluginTurnOn;

  /// No description provided for @pluginInstalledOff.
  ///
  /// In pt, this message translates to:
  /// **'“{name}” está instalado. Ligue-o para usar.'**
  String pluginInstalledOff(String name);

  /// No description provided for @pluginRemove.
  ///
  /// In pt, this message translates to:
  /// **'Remover'**
  String get pluginRemove;

  /// No description provided for @pluginRemoveNamed.
  ///
  /// In pt, this message translates to:
  /// **'Remover “{name}”'**
  String pluginRemoveNamed(String name);

  /// No description provided for @pluginRemoveTitle.
  ///
  /// In pt, this message translates to:
  /// **'Remover “{name}”?'**
  String pluginRemoveTitle(String name);

  /// No description provided for @pluginRemoveBody.
  ///
  /// In pt, this message translates to:
  /// **'A cópia dele sai do Quill. O que ele guardou dentro dos seus livros fica.'**
  String get pluginRemoveBody;

  /// No description provided for @pluginStateChanged.
  ///
  /// In pt, this message translates to:
  /// **'Desligado: os arquivos dele mudaram. Ligue de novo para conferir.'**
  String get pluginStateChanged;

  /// No description provided for @pluginStateBroken.
  ///
  /// In pt, this message translates to:
  /// **'O Quill não consegue mais ler este plugin.'**
  String get pluginStateBroken;

  /// No description provided for @pluginMessages.
  ///
  /// In pt, this message translates to:
  /// **'Últimas mensagens'**
  String get pluginMessages;

  /// No description provided for @pluginCanReadDocument.
  ///
  /// In pt, this message translates to:
  /// **'Ler o documento aberto e a seleção'**
  String get pluginCanReadDocument;

  /// No description provided for @pluginCanPropose.
  ///
  /// In pt, this message translates to:
  /// **'Propor mudanças no documento, que você aceita ou recusa'**
  String get pluginCanPropose;

  /// No description provided for @pluginCanReadBook.
  ///
  /// In pt, this message translates to:
  /// **'Ler todos os capítulos, as notas e as metas do livro'**
  String get pluginCanReadBook;

  /// No description provided for @pluginCanKeep.
  ///
  /// In pt, this message translates to:
  /// **'Guardar as próprias escolhas neste livro'**
  String get pluginCanKeep;

  /// No description provided for @pluginCanExport.
  ///
  /// In pt, this message translates to:
  /// **'Criar um arquivo, no lugar que você escolher'**
  String get pluginCanExport;

  /// No description provided for @pluginProblemNotAPlugin.
  ///
  /// In pt, this message translates to:
  /// **'Esta pasta não tem um plugin: faltam o plugin.json e o plugin.lua.'**
  String get pluginProblemNotAPlugin;

  /// No description provided for @pluginProblemManifest.
  ///
  /// In pt, this message translates to:
  /// **'O plugin.json está incompleto ou não se lê.'**
  String get pluginProblemManifest;

  /// No description provided for @pluginProblemId.
  ///
  /// In pt, this message translates to:
  /// **'O plugin.json tem um id que não vale: só letras minúsculas sem acento, números, pontos e hifens.'**
  String get pluginProblemId;

  /// No description provided for @pluginProblemRepeated.
  ///
  /// In pt, this message translates to:
  /// **'O id deste plugin, ou o de um comando dele, já está em uso. Para atualizar um plugin, remova o antigo antes.'**
  String get pluginProblemRepeated;

  /// No description provided for @pluginProblemApi.
  ///
  /// In pt, this message translates to:
  /// **'Este plugin foi feito para outra versão do Quill.'**
  String get pluginProblemApi;

  /// No description provided for @pluginProblemPermission.
  ///
  /// In pt, this message translates to:
  /// **'Este plugin pede uma permissão que o Quill não conhece.'**
  String get pluginProblemPermission;

  /// No description provided for @pluginProblemSpecial.
  ///
  /// In pt, this message translates to:
  /// **'A pasta tem um link ou um arquivo especial. Um plugin só pode ter arquivos comuns.'**
  String get pluginProblemSpecial;

  /// No description provided for @pluginProblemBig.
  ///
  /// In pt, this message translates to:
  /// **'A pasta é grande demais: um plugin tem até 50 arquivos e 1 MB, e o plugin.lua, até 256 KB.'**
  String get pluginProblemBig;

  /// No description provided for @pluginProblemDisk.
  ///
  /// In pt, this message translates to:
  /// **'O Quill não conseguiu ler ou gravar os arquivos do plugin.'**
  String get pluginProblemDisk;

  /// No description provided for @pluginFailedScript.
  ///
  /// In pt, this message translates to:
  /// **'“{name}” parou com um erro. Veja em Plugins.'**
  String pluginFailedScript(String name);

  /// No description provided for @pluginFailedTime.
  ///
  /// In pt, this message translates to:
  /// **'“{name}” demorou demais, e o Quill o parou.'**
  String pluginFailedTime(String name);

  /// No description provided for @pluginFailedDied.
  ///
  /// In pt, this message translates to:
  /// **'“{name}” parou. O seu texto está intacto.'**
  String pluginFailedDied(String name);

  /// No description provided for @pluginFailedStart.
  ///
  /// In pt, this message translates to:
  /// **'O Quill não conseguiu abrir “{name}”.'**
  String pluginFailedStart(String name);

  /// No description provided for @pluginFailedChanged.
  ///
  /// In pt, this message translates to:
  /// **'“{name}” mudou e foi desligado. Veja em Plugins.'**
  String pluginFailedChanged(String name);

  /// No description provided for @pluginBusy.
  ///
  /// In pt, this message translates to:
  /// **'“{name}” ainda está trabalhando.'**
  String pluginBusy(String name);

  /// No description provided for @pluginWindowTitle.
  ///
  /// In pt, this message translates to:
  /// **'Plugin: {name}'**
  String pluginWindowTitle(String name);

  /// No description provided for @pluginExportLabel.
  ///
  /// In pt, this message translates to:
  /// **'Arquivo de texto'**
  String get pluginExportLabel;

  /// No description provided for @prefAi.
  ///
  /// In pt, this message translates to:
  /// **'Integração com IA'**
  String get prefAi;

  /// No description provided for @commandAi.
  ///
  /// In pt, this message translates to:
  /// **'Integração com IA…'**
  String get commandAi;

  /// No description provided for @aiWarnTitle.
  ///
  /// In pt, this message translates to:
  /// **'O seu texto pode sair deste computador'**
  String get aiWarnTitle;

  /// No description provided for @aiWarnBody.
  ///
  /// In pt, this message translates to:
  /// **'Uma IA só trabalha com o que recebe. Ao liberar um livro, tudo o que ela ler dele será enviado a um modelo de linguagem (LLM), que pode estar na nuvem, nos servidores de outra empresa.'**
  String get aiWarnBody;

  /// No description provided for @aiWarnWhere.
  ///
  /// In pt, this message translates to:
  /// **'O Quill não sabe para onde o texto vai, nem o que é feito dele depois. Isso depende do programa que você conectar e dos termos dele.'**
  String get aiWarnWhere;

  /// No description provided for @aiWarnGone.
  ///
  /// In pt, this message translates to:
  /// **'O que já foi enviado não volta: desligar aqui só impede as próximas leituras.'**
  String get aiWarnGone;

  /// No description provided for @aiWarnLocal.
  ///
  /// In pt, this message translates to:
  /// **'Com um modelo que roda neste computador, o texto pode não sair daqui. Confirme no programa que você usa.'**
  String get aiWarnLocal;

  /// No description provided for @aiWarnFiles.
  ///
  /// In pt, this message translates to:
  /// **'O Quill só controla o que passa por ele. Um programa com acesso às suas pastas pode abrir o arquivo do livro por conta própria.'**
  String get aiWarnFiles;

  /// No description provided for @aiUnderstood.
  ///
  /// In pt, this message translates to:
  /// **'Entendi que o texto pode sair deste computador'**
  String get aiUnderstood;

  /// No description provided for @aiTurnOnTitle.
  ///
  /// In pt, this message translates to:
  /// **'Ligar a integração com IA?'**
  String get aiTurnOnTitle;

  /// No description provided for @aiTurnOn.
  ///
  /// In pt, this message translates to:
  /// **'Ligar'**
  String get aiTurnOn;

  /// No description provided for @aiSwitch.
  ///
  /// In pt, this message translates to:
  /// **'Ligar a integração com IA'**
  String get aiSwitch;

  /// No description provided for @aiSwitchNote.
  ///
  /// In pt, this message translates to:
  /// **'Um programa de IA instalado neste computador, como o Claude, passa a poder ler os livros que você liberar abaixo. O texto só muda se você aceitar uma sugestão dele.'**
  String get aiSwitchNote;

  /// No description provided for @aiFailed.
  ///
  /// In pt, this message translates to:
  /// **'Não deu para ligar a integração. Pode haver outro Quill aberto.'**
  String get aiFailed;

  /// No description provided for @aiBooks.
  ///
  /// In pt, this message translates to:
  /// **'Livros que a IA pode ler'**
  String get aiBooks;

  /// No description provided for @aiBooksNote.
  ///
  /// In pt, this message translates to:
  /// **'Só os capítulos do manuscrito, com os comentários da margem e também com o que ainda não foi salvo. As fichas, as batidas, os rascunhos e a referência só vão se você ligar a chave de cada um. A IA só alcança o livro que estiver aberto.'**
  String get aiBooksNote;

  /// No description provided for @aiNoBooks.
  ///
  /// In pt, this message translates to:
  /// **'Abra um livro para poder liberá-lo.'**
  String get aiNoBooks;

  /// No description provided for @aiConnect.
  ///
  /// In pt, this message translates to:
  /// **'Conectar uma IA'**
  String get aiConnect;

  /// No description provided for @aiConnectNote.
  ///
  /// In pt, this message translates to:
  /// **'No Claude Code, rode o comando no terminal. Nos outros programas que aceitam servidores MCP locais, cole a configuração no arquivo deles.'**
  String get aiConnectNote;

  /// No description provided for @aiCopyCommand.
  ///
  /// In pt, this message translates to:
  /// **'Copiar o comando do Claude Code'**
  String get aiCopyCommand;

  /// No description provided for @aiCopyConfig.
  ///
  /// In pt, this message translates to:
  /// **'Copiar a configuração'**
  String get aiCopyConfig;

  /// No description provided for @aiSession.
  ///
  /// In pt, this message translates to:
  /// **'O que aconteceu nesta sessão'**
  String get aiSession;

  /// No description provided for @aiSessionNote.
  ///
  /// In pt, this message translates to:
  /// **'Só fica na memória, sem o texto, e some ao fechar o Quill.'**
  String get aiSessionNote;

  /// No description provided for @aiNothing.
  ///
  /// In pt, this message translates to:
  /// **'Nada foi lido.'**
  String get aiNothing;

  /// No description provided for @aiUnknown.
  ///
  /// In pt, this message translates to:
  /// **'Um programa'**
  String get aiUnknown;

  /// No description provided for @aiDidList.
  ///
  /// In pt, this message translates to:
  /// **'{program}: viu a lista de capítulos'**
  String aiDidList(String program);

  /// No description provided for @aiDidChapter.
  ///
  /// In pt, this message translates to:
  /// **'{program}: leu “{title}”'**
  String aiDidChapter(String program, String title);

  /// No description provided for @aiDidSearch.
  ///
  /// In pt, this message translates to:
  /// **'{program}: procurou no livro'**
  String aiDidSearch(String program);

  /// No description provided for @aiDidSelection.
  ///
  /// In pt, this message translates to:
  /// **'{program}: leu a seleção em “{title}”'**
  String aiDidSelection(String program, String title);

  /// No description provided for @aiStatus.
  ///
  /// In pt, this message translates to:
  /// **'IA conectada: lendo'**
  String get aiStatus;

  /// No description provided for @aiStatusTip.
  ///
  /// In pt, this message translates to:
  /// **'Um programa de IA está ligado ao Quill. Clique para ver o que ele leu ou para desligar.'**
  String get aiStatusTip;

  /// No description provided for @aiWarnErrs.
  ///
  /// In pt, this message translates to:
  /// **'Uma IA erra. Se você deixar que ela sugira mudanças, leia cada uma antes de aceitar.'**
  String get aiWarnErrs;

  /// No description provided for @aiSuggest.
  ///
  /// In pt, this message translates to:
  /// **'Deixar sugerir mudanças em “{book}”'**
  String aiSuggest(String book);

  /// No description provided for @aiSuggestNote.
  ///
  /// In pt, this message translates to:
  /// **'As sugestões entram marcadas na Revisão, para você aceitar ou rejeitar uma a uma. Ela também pode comentar, e retirar o que ela mesma pôs. Fica valendo até você desligar aqui.'**
  String get aiSuggestNote;

  /// No description provided for @aiSuggestTitle.
  ///
  /// In pt, this message translates to:
  /// **'Deixar a IA sugerir mudanças em “{book}”?'**
  String aiSuggestTitle(String book);

  /// No description provided for @aiSuggestBody.
  ///
  /// In pt, this message translates to:
  /// **'Ela vai poder marcar trocas, parágrafos novos, movidos ou a apagar, e pôr comentários, sem perguntar a cada vez. Nada entra no texto sem você aceitar, em Alterações.'**
  String get aiSuggestBody;

  /// No description provided for @aiSuggestBefore.
  ///
  /// In pt, this message translates to:
  /// **'Antes de mexer num capítulo, o Quill salva o que está aberto nele e guarda uma versão. O Ctrl+Z desse capítulo recomeça do zero.'**
  String get aiSuggestBefore;

  /// No description provided for @aiSuggestPhone.
  ///
  /// In pt, this message translates to:
  /// **'Enquanto houver sugestões por aceitar, o telefone só lê esse capítulo.'**
  String get aiSuggestPhone;

  /// No description provided for @aiSuggestAllow.
  ///
  /// In pt, this message translates to:
  /// **'Deixar sugerir'**
  String get aiSuggestAllow;

  /// No description provided for @aiLookItalic.
  ///
  /// In pt, this message translates to:
  /// **'itálico'**
  String get aiLookItalic;

  /// No description provided for @aiLookBold.
  ///
  /// In pt, this message translates to:
  /// **'negrito'**
  String get aiLookBold;

  /// No description provided for @aiLookNoItalic.
  ///
  /// In pt, this message translates to:
  /// **'sem itálico'**
  String get aiLookNoItalic;

  /// No description provided for @aiLookNoBold.
  ///
  /// In pt, this message translates to:
  /// **'sem negrito'**
  String get aiLookNoBold;

  /// No description provided for @aiSnapshotBefore.
  ///
  /// In pt, this message translates to:
  /// **'Antes da IA'**
  String get aiSnapshotBefore;

  /// No description provided for @aiAuthor.
  ///
  /// In pt, this message translates to:
  /// **'IA ({program})'**
  String aiAuthor(String program);

  /// No description provided for @aiAuthorUnknown.
  ///
  /// In pt, this message translates to:
  /// **'IA'**
  String get aiAuthorUnknown;

  /// No description provided for @aiDidSuggest.
  ///
  /// In pt, this message translates to:
  /// **'{program}: sugeriu mudanças em {count, plural, =1{1 parágrafo} other{{count} parágrafos}} de “{title}”'**
  String aiDidSuggest(String program, int count, String title);

  /// No description provided for @aiSuggested.
  ///
  /// In pt, this message translates to:
  /// **'{count, plural, =1{A IA sugeriu mudanças em 1 parágrafo} other{A IA sugeriu mudanças em {count} parágrafos}} de “{title}”.'**
  String aiSuggested(int count, String title);

  /// No description provided for @aiDidDecisions.
  ///
  /// In pt, this message translates to:
  /// **'{program}: viu o que você aceitou e recusou'**
  String aiDidDecisions(String program);

  /// No description provided for @aiDidComment.
  ///
  /// In pt, this message translates to:
  /// **'{program}: pôs {count, plural, =1{1 comentário} other{{count} comentários}} em “{title}”'**
  String aiDidComment(String program, int count, String title);

  /// No description provided for @aiDidComments.
  ///
  /// In pt, this message translates to:
  /// **'{program}: leu os comentários de “{title}”'**
  String aiDidComments(String program, String title);

  /// No description provided for @aiDidReply.
  ///
  /// In pt, this message translates to:
  /// **'{program}: respondeu a um comentário em “{title}”'**
  String aiDidReply(String program, String title);

  /// No description provided for @aiDidResolve.
  ///
  /// In pt, this message translates to:
  /// **'{program}: resolveu um comentário dela em “{title}”'**
  String aiDidResolve(String program, String title);

  /// No description provided for @aiDidCommentsAll.
  ///
  /// In pt, this message translates to:
  /// **'{program}: leu os comentários do livro'**
  String aiDidCommentsAll(String program);

  /// No description provided for @aiDidWithdraw.
  ///
  /// In pt, this message translates to:
  /// **'{program}: retirou {count, plural, =1{1 sugestão ou comentário dela} other{{count} sugestões ou comentários dela}} de “{title}”'**
  String aiDidWithdraw(String program, int count, String title);

  /// No description provided for @changesLot.
  ///
  /// In pt, this message translates to:
  /// **'Lote “{name}”'**
  String changesLot(String name);

  /// No description provided for @changesAcceptLot.
  ///
  /// In pt, this message translates to:
  /// **'Aceitar o lote “{name}”'**
  String changesAcceptLot(String name);

  /// No description provided for @changesRejectLot.
  ///
  /// In pt, this message translates to:
  /// **'Rejeitar o lote “{name}”'**
  String changesRejectLot(String name);

  /// No description provided for @aiCommented.
  ///
  /// In pt, this message translates to:
  /// **'{count, plural, =1{A IA pôs 1 comentário} other{A IA pôs {count} comentários}} em “{title}”.'**
  String aiCommented(int count, String title);

  /// No description provided for @aiStatusSuggest.
  ///
  /// In pt, this message translates to:
  /// **'IA conectada: lê e sugere'**
  String get aiStatusSuggest;

  /// No description provided for @aiConnected.
  ///
  /// In pt, this message translates to:
  /// **'Uma IA se conectou ao Quill. O que ela ler pode sair deste computador.'**
  String get aiConnected;

  /// No description provided for @commandAiProposals.
  ///
  /// In pt, this message translates to:
  /// **'Propostas da IA…'**
  String get commandAiProposals;

  /// No description provided for @aiPlan.
  ///
  /// In pt, this message translates to:
  /// **'Deixar ler as batidas e as fichas de “{book}”'**
  String aiPlan(String book);

  /// No description provided for @aiPlanNote.
  ///
  /// In pt, this message translates to:
  /// **'Também as sinopses. Com isto e a chave de cima, ela pode propor batidas e fichas.'**
  String get aiPlanNote;

  /// No description provided for @aiDrafts.
  ///
  /// In pt, this message translates to:
  /// **'Deixar ler os rascunhos e a referência de “{book}”'**
  String aiDrafts(String book);

  /// No description provided for @aiDraftsNote.
  ///
  /// In pt, this message translates to:
  /// **'O que está fora do manuscrito. Pode ter textos de outras pessoas.'**
  String get aiDraftsNote;

  /// No description provided for @aiSuggestBook.
  ///
  /// In pt, this message translates to:
  /// **'Ela também vai poder propor mudanças no livro: mover, criar, partir e juntar capítulos. Você vê o antes e o depois, e aceita tudo ou nada.'**
  String get aiSuggestBook;

  /// No description provided for @aiDidStructure.
  ///
  /// In pt, this message translates to:
  /// **'{program}: viu a estrutura do livro'**
  String aiDidStructure(String program);

  /// No description provided for @aiDidBeats.
  ///
  /// In pt, this message translates to:
  /// **'{program}: leu as batidas'**
  String aiDidBeats(String program);

  /// No description provided for @aiDidNotes.
  ///
  /// In pt, this message translates to:
  /// **'{program}: viu a lista de fichas'**
  String aiDidNotes(String program);

  /// No description provided for @aiDidNote.
  ///
  /// In pt, this message translates to:
  /// **'{program}: leu a ficha “{title}”'**
  String aiDidNote(String program, String title);

  /// No description provided for @aiDidDrafts.
  ///
  /// In pt, this message translates to:
  /// **'{program}: viu a lista de rascunhos e da referência'**
  String aiDidDrafts(String program);

  /// No description provided for @aiDidDraft.
  ///
  /// In pt, this message translates to:
  /// **'{program}: leu “{title}”, fora do manuscrito'**
  String aiDidDraft(String program, String title);

  /// No description provided for @aiDidDiagnosis.
  ///
  /// In pt, this message translates to:
  /// **'{program}: pediu as contas do texto'**
  String aiDidDiagnosis(String program);

  /// No description provided for @aiDidVersions.
  ///
  /// In pt, this message translates to:
  /// **'{program}: viu as versões de “{title}”'**
  String aiDidVersions(String program, String title);

  /// No description provided for @aiDidProposals.
  ///
  /// In pt, this message translates to:
  /// **'{program}: viu as propostas para o livro'**
  String aiDidProposals(String program);

  /// No description provided for @aiDidPropose.
  ///
  /// In pt, this message translates to:
  /// **'{program}: fez uma proposta para o livro'**
  String aiDidPropose(String program);

  /// No description provided for @aiDidUnpropose.
  ///
  /// In pt, this message translates to:
  /// **'{program}: retirou uma proposta dela'**
  String aiDidUnpropose(String program);

  /// No description provided for @aiProposed.
  ///
  /// In pt, this message translates to:
  /// **'A IA fez uma proposta para o livro. Nada muda até você aceitar.'**
  String get aiProposed;

  /// No description provided for @aiStatusProposals.
  ///
  /// In pt, this message translates to:
  /// **'{count, plural, =1{1 proposta da IA} other{{count} propostas da IA}}'**
  String aiStatusProposals(int count);

  /// No description provided for @aiStatusProposalsTip.
  ///
  /// In pt, this message translates to:
  /// **'A IA propôs mudanças no livro. Clique para ver e decidir.'**
  String get aiStatusProposalsTip;

  /// No description provided for @proposalsTitle.
  ///
  /// In pt, this message translates to:
  /// **'Propostas da IA'**
  String get proposalsTitle;

  /// No description provided for @proposalsNone.
  ///
  /// In pt, this message translates to:
  /// **'Nenhuma proposta por enquanto. Quando a IA propuser uma mudança no livro, ela aparece aqui, e nada muda sem você aceitar.'**
  String get proposalsNone;

  /// No description provided for @proposalsSettled.
  ///
  /// In pt, this message translates to:
  /// **'Já decididas'**
  String get proposalsSettled;

  /// No description provided for @proposalStructure.
  ///
  /// In pt, this message translates to:
  /// **'Reorganizar o livro'**
  String get proposalStructure;

  /// No description provided for @proposalBeats.
  ///
  /// In pt, this message translates to:
  /// **'Batidas para “{title}”'**
  String proposalBeats(String title);

  /// No description provided for @proposalBeatsBare.
  ///
  /// In pt, this message translates to:
  /// **'Batidas para um capítulo'**
  String get proposalBeatsBare;

  /// No description provided for @proposalNoteNew.
  ///
  /// In pt, this message translates to:
  /// **'Nova ficha'**
  String get proposalNoteNew;

  /// No description provided for @proposalNoteMore.
  ///
  /// In pt, this message translates to:
  /// **'Completar uma ficha'**
  String get proposalNoteMore;

  /// No description provided for @proposalBefore.
  ///
  /// In pt, this message translates to:
  /// **'Antes'**
  String get proposalBefore;

  /// No description provided for @proposalAfter.
  ///
  /// In pt, this message translates to:
  /// **'Depois'**
  String get proposalAfter;

  /// No description provided for @proposalSame.
  ///
  /// In pt, this message translates to:
  /// **'{count, plural, =1{1 linha igual} other{{count} linhas iguais}}'**
  String proposalSame(int count);

  /// No description provided for @proposalPart.
  ///
  /// In pt, this message translates to:
  /// **'Parte: {title}'**
  String proposalPart(String title);

  /// No description provided for @proposalRowGone.
  ///
  /// In pt, this message translates to:
  /// **'Antes: {title}'**
  String proposalRowGone(String title);

  /// No description provided for @proposalRowFresh.
  ///
  /// In pt, this message translates to:
  /// **'Depois: {title}'**
  String proposalRowFresh(String title);

  /// No description provided for @proposalCreate.
  ///
  /// In pt, this message translates to:
  /// **'Cria “{title}”, um capítulo vazio'**
  String proposalCreate(String title);

  /// No description provided for @proposalCreateBeats.
  ///
  /// In pt, this message translates to:
  /// **'Cria “{title}”, um capítulo vazio com {count, plural, =1{1 batida} other{{count} batidas}}'**
  String proposalCreateBeats(String title, int count);

  /// No description provided for @proposalSplit.
  ///
  /// In pt, this message translates to:
  /// **'Parte “{title}” em dois: “{fresh}” começa em “{opening}”'**
  String proposalSplit(String title, String fresh, String opening);

  /// No description provided for @proposalMerge.
  ///
  /// In pt, this message translates to:
  /// **'Junta “{gone}” no fim de “{title}”'**
  String proposalMerge(String gone, String title);

  /// No description provided for @proposalDraft.
  ///
  /// In pt, this message translates to:
  /// **'Manda “{title}” para os rascunhos'**
  String proposalDraft(String title);

  /// No description provided for @proposalSafe.
  ///
  /// In pt, this message translates to:
  /// **'Antes de mexer num texto, o Quill guarda uma versão dele. O que sai do livro vai para a lixeira.'**
  String get proposalSafe;

  /// No description provided for @proposalBeatsReplace.
  ///
  /// In pt, this message translates to:
  /// **'No lugar das de agora:'**
  String get proposalBeatsReplace;

  /// No description provided for @proposalBeatsAdd.
  ///
  /// In pt, this message translates to:
  /// **'No fim das que já há:'**
  String get proposalBeatsAdd;

  /// No description provided for @proposalAliases.
  ///
  /// In pt, this message translates to:
  /// **'Apelidos: {names}'**
  String proposalAliases(String names);

  /// No description provided for @proposalStale.
  ///
  /// In pt, this message translates to:
  /// **'O livro mudou depois desta proposta, e ela não vale mais. Recuse-a, ou peça outra à IA.'**
  String get proposalStale;

  /// No description provided for @proposalAccept.
  ///
  /// In pt, this message translates to:
  /// **'Aceitar'**
  String get proposalAccept;

  /// No description provided for @proposalRefuse.
  ///
  /// In pt, this message translates to:
  /// **'Recusar'**
  String get proposalRefuse;

  /// No description provided for @proposalUndo.
  ///
  /// In pt, this message translates to:
  /// **'Desfazer'**
  String get proposalUndo;

  /// No description provided for @proposalWorking.
  ///
  /// In pt, this message translates to:
  /// **'Mudando o livro…'**
  String get proposalWorking;

  /// No description provided for @proposalAccepted.
  ///
  /// In pt, this message translates to:
  /// **'Aceita'**
  String get proposalAccepted;

  /// No description provided for @proposalRefused.
  ///
  /// In pt, this message translates to:
  /// **'Recusada'**
  String get proposalRefused;

  /// No description provided for @proposalWithdrawn.
  ///
  /// In pt, this message translates to:
  /// **'Retirada pela IA'**
  String get proposalWithdrawn;

  /// No description provided for @proposalUndone.
  ///
  /// In pt, this message translates to:
  /// **'Desfeita'**
  String get proposalUndone;

  /// No description provided for @proposalBusy.
  ///
  /// In pt, this message translates to:
  /// **'Agora não deu, e nada mudou: o Quill está ocupado, ou um capítulo está aberto em outro programa.'**
  String get proposalBusy;

  /// No description provided for @proposalCancelled.
  ///
  /// In pt, this message translates to:
  /// **'Nada mudou: um capítulo aberto não foi salvo.'**
  String get proposalCancelled;

  /// No description provided for @proposalTracked.
  ///
  /// In pt, this message translates to:
  /// **'Nada mudou: “{title}” tem alterações por aceitar, ou a Revisão está ligada. Decida em Alterações primeiro.'**
  String proposalTracked(String title);

  /// No description provided for @proposalFailed.
  ///
  /// In pt, this message translates to:
  /// **'Nada mudou: o Quill não conseguiu fazer isto sem risco para o texto.'**
  String get proposalFailed;

  /// No description provided for @proposalUndoFailed.
  ///
  /// In pt, this message translates to:
  /// **'Não deu para desfazer: o livro mudou depois.'**
  String get proposalUndoFailed;

  /// No description provided for @aiConnectedSee.
  ///
  /// In pt, this message translates to:
  /// **'Ver'**
  String get aiConnectedSee;

  /// No description provided for @prefPhone.
  ///
  /// In pt, this message translates to:
  /// **'Telefone'**
  String get prefPhone;

  /// No description provided for @prefPhoneOn.
  ///
  /// In pt, this message translates to:
  /// **'Levar os livros ao telefone'**
  String get prefPhoneOn;

  /// No description provided for @prefPhoneOnNote.
  ///
  /// In pt, this message translates to:
  /// **'O Quill de bolso traz os livros escolhidos quando o telefone está na mesma rede que este computador. Ligado, o Quill atende uma porta da rede local, e só os telefones pareados entram. Nada passa pela internet.'**
  String get prefPhoneOnNote;

  /// No description provided for @phoneFailed.
  ///
  /// In pt, this message translates to:
  /// **'Não foi possível ligar. Falta a biblioteca GnuTLS no sistema, ou a pasta das preferências não aceita gravação.'**
  String get phoneFailed;

  /// No description provided for @commandTakeToPhone.
  ///
  /// In pt, this message translates to:
  /// **'Levar para o telefone…'**
  String get commandTakeToPhone;

  /// No description provided for @phoneTakeTitle.
  ///
  /// In pt, this message translates to:
  /// **'Levar {book} para o telefone'**
  String phoneTakeTitle(String book);

  /// No description provided for @phoneTakeOnNote.
  ///
  /// In pt, this message translates to:
  /// **'O Quill passa a atender os telefones pareados na rede local. Nada passa pela internet. Para desligar: Arquivo, Preferências, Telefone.'**
  String get phoneTakeOnNote;

  /// No description provided for @phoneTakeAlready.
  ///
  /// In pt, this message translates to:
  /// **'{book} vai para {phones}. Ele chega sozinho em até 2 minutos com o Quill de bolso aberto na mesma rede, ou assim que você sincronizar lá.'**
  String phoneTakeAlready(String book, String phones);

  /// No description provided for @phoneTakeAnother.
  ///
  /// In pt, this message translates to:
  /// **'Parear outro telefone'**
  String get phoneTakeAnother;

  /// No description provided for @phonePairArrived.
  ///
  /// In pt, this message translates to:
  /// **'{book} já está no telefone. O que você salvar aqui vai sozinho.'**
  String phonePairArrived(String book);

  /// No description provided for @phonePort.
  ///
  /// In pt, this message translates to:
  /// **'Se o telefone não achar o computador, libere a porta {port} (TCP) no firewall.'**
  String phonePort(String port);

  /// No description provided for @phonePhones.
  ///
  /// In pt, this message translates to:
  /// **'Telefones pareados'**
  String get phonePhones;

  /// No description provided for @phoneNone.
  ///
  /// In pt, this message translates to:
  /// **'Nenhum telefone pareado.'**
  String get phoneNone;

  /// No description provided for @phonePair.
  ///
  /// In pt, this message translates to:
  /// **'Parear um telefone…'**
  String get phonePair;

  /// No description provided for @phoneNeverSynced.
  ///
  /// In pt, this message translates to:
  /// **'ainda não sincronizou'**
  String get phoneNeverSynced;

  /// No description provided for @phoneLastSync.
  ///
  /// In pt, this message translates to:
  /// **'sincronizado em {when}'**
  String phoneLastSync(String when);

  /// No description provided for @phoneForget.
  ///
  /// In pt, this message translates to:
  /// **'Esquecer'**
  String get phoneForget;

  /// No description provided for @phoneForgetTitle.
  ///
  /// In pt, this message translates to:
  /// **'Esquecer {name}?'**
  String phoneForgetTitle(String name);

  /// No description provided for @phoneForgetBody.
  ///
  /// In pt, this message translates to:
  /// **'Ele não recebe mais nada deste computador. Os livros que já estão nele continuam lá.'**
  String get phoneForgetBody;

  /// No description provided for @phoneBooks.
  ///
  /// In pt, this message translates to:
  /// **'Livros que vão para o telefone'**
  String get phoneBooks;

  /// No description provided for @phoneNoBooks.
  ///
  /// In pt, this message translates to:
  /// **'Abra um livro para escolhê-lo aqui.'**
  String get phoneNoBooks;

  /// No description provided for @phoneBooksNote.
  ///
  /// In pt, this message translates to:
  /// **'O telefone recebe o que está salvo no disco: o manuscrito, as notas, os rascunhos e a referência. As versões e a lixeira ficam no computador.'**
  String get phoneBooksNote;

  /// No description provided for @phonePairTitle.
  ///
  /// In pt, this message translates to:
  /// **'Parear um telefone'**
  String get phonePairTitle;

  /// No description provided for @phonePairScan.
  ///
  /// In pt, this message translates to:
  /// **'No telefone, com o Quill de bolso instalado, aponte a câmera para o código e abra o link.'**
  String get phonePairScan;

  /// No description provided for @phonePairLife.
  ///
  /// In pt, this message translates to:
  /// **'O código vale 2 minutos e serve uma vez.'**
  String get phonePairLife;

  /// No description provided for @phonePairQr.
  ///
  /// In pt, this message translates to:
  /// **'Código QR para parear o telefone'**
  String get phonePairQr;

  /// No description provided for @phonePairExpired.
  ///
  /// In pt, this message translates to:
  /// **'O código venceu.'**
  String get phonePairExpired;

  /// No description provided for @phonePairAgain.
  ///
  /// In pt, this message translates to:
  /// **'Gerar outro código'**
  String get phonePairAgain;

  /// No description provided for @phonePairNoNetwork.
  ///
  /// In pt, this message translates to:
  /// **'Este computador não está em nenhuma rede local.'**
  String get phonePairNoNetwork;

  /// No description provided for @phonePairRequest.
  ///
  /// In pt, this message translates to:
  /// **'{name} quer parear'**
  String phonePairRequest(String name);

  /// No description provided for @phonePairNumber.
  ///
  /// In pt, this message translates to:
  /// **'Confira se o telefone mostra este número:'**
  String get phonePairNumber;

  /// No description provided for @phonePairAccept.
  ///
  /// In pt, this message translates to:
  /// **'É o mesmo número'**
  String get phonePairAccept;

  /// No description provided for @phonePairRefuse.
  ///
  /// In pt, this message translates to:
  /// **'Recusar'**
  String get phonePairRefuse;

  /// No description provided for @phonePairDone.
  ///
  /// In pt, this message translates to:
  /// **'{name} está pareado'**
  String phonePairDone(String name);

  /// No description provided for @phonePairDoneBody.
  ///
  /// In pt, this message translates to:
  /// **'{book} está a caminho…'**
  String phonePairDoneBody(String book);

  /// No description provided for @phonePairNoBooks.
  ///
  /// In pt, this message translates to:
  /// **'Escolha agora, nas Preferências, os livros que vão para ele.'**
  String get phonePairNoBooks;

  /// No description provided for @phoneSnapshotBefore.
  ///
  /// In pt, this message translates to:
  /// **'Antes do que veio do telefone'**
  String get phoneSnapshotBefore;

  /// No description provided for @phoneSnapshotFrom.
  ///
  /// In pt, this message translates to:
  /// **'Do telefone'**
  String get phoneSnapshotFrom;

  /// No description provided for @phoneRescued.
  ///
  /// In pt, this message translates to:
  /// **'{title} (do telefone)'**
  String phoneRescued(String title);

  /// No description provided for @phoneArrived.
  ///
  /// In pt, this message translates to:
  /// **'Veio do telefone: {book} foi atualizado.'**
  String phoneArrived(String book);

  /// No description provided for @phoneArrivedConflicts.
  ///
  /// In pt, this message translates to:
  /// **'Veio do telefone: {book} foi atualizado, e {count, plural, =1{uma mudança não entrou} other{{count} mudanças não entraram}}. Veja em Preferências, Telefone.'**
  String phoneArrivedConflicts(String book, int count);

  /// No description provided for @phoneConflicts.
  ///
  /// In pt, this message translates to:
  /// **'Não entrou no livro'**
  String get phoneConflicts;

  /// No description provided for @phoneConflictsNote.
  ///
  /// In pt, this message translates to:
  /// **'Estas mudanças do telefone não couberam aqui. Ficou o que estava neste computador, e nada do que foi escrito no telefone se perdeu.'**
  String get phoneConflictsNote;

  /// No description provided for @phoneConflictSynopsis.
  ///
  /// In pt, this message translates to:
  /// **'a sinopse'**
  String get phoneConflictSynopsis;

  /// No description provided for @phoneConflictBeat.
  ///
  /// In pt, this message translates to:
  /// **'uma batida'**
  String get phoneConflictBeat;

  /// No description provided for @phoneConflictText.
  ///
  /// In pt, this message translates to:
  /// **'o texto; a versão do telefone está nos instantâneos, como “Do telefone”'**
  String get phoneConflictText;

  /// No description provided for @phoneConflictDeleted.
  ///
  /// In pt, this message translates to:
  /// **'foi apagado aqui; o que era texto está nos rascunhos'**
  String get phoneConflictDeleted;

  /// No description provided for @phoneConflictComment.
  ///
  /// In pt, this message translates to:
  /// **'um comentário que não achou mais o lugar dele no texto'**
  String get phoneConflictComment;

  /// No description provided for @phoneConflictReview.
  ///
  /// In pt, this message translates to:
  /// **'uma sugestão decidida no telefone que não se pôde aplicar aqui'**
  String get phoneConflictReview;

  /// No description provided for @phoneConflictTitle.
  ///
  /// In pt, this message translates to:
  /// **'o título, que também mudou aqui'**
  String get phoneConflictTitle;

  /// No description provided for @phoneSnapshotRestored.
  ///
  /// In pt, this message translates to:
  /// **'Antes de voltar pelo telefone'**
  String get phoneSnapshotRestored;

  /// No description provided for @phoneConflictCopy.
  ///
  /// In pt, this message translates to:
  /// **'Copiar'**
  String get phoneConflictCopy;

  /// No description provided for @phoneConflictsDismiss.
  ///
  /// In pt, this message translates to:
  /// **'Já vi, limpar a lista'**
  String get phoneConflictsDismiss;

  /// No description provided for @noticesTitle.
  ///
  /// In pt, this message translates to:
  /// **'Notificações'**
  String get noticesTitle;

  /// No description provided for @noticesClose.
  ///
  /// In pt, this message translates to:
  /// **'Fechar as notificações'**
  String get noticesClose;

  /// No description provided for @noticesClear.
  ///
  /// In pt, this message translates to:
  /// **'Limpar tudo'**
  String get noticesClear;

  /// No description provided for @noticesEmpty.
  ///
  /// In pt, this message translates to:
  /// **'Nada por aqui. O que o Quill avisar fica neste painel até você fechar o app.'**
  String get noticesEmpty;

  /// No description provided for @noticeDismiss.
  ///
  /// In pt, this message translates to:
  /// **'Fechar o aviso'**
  String get noticeDismiss;

  /// No description provided for @noticeSaveFailed.
  ///
  /// In pt, this message translates to:
  /// **'Não foi possível salvar {name}: {detail}'**
  String noticeSaveFailed(String name, String detail);

  /// No description provided for @noticesUnread.
  ///
  /// In pt, this message translates to:
  /// **'{count, plural, =1{Notificações: 1 não lida} other{Notificações: {count} não lidas}}'**
  String noticesUnread(int count);

  /// No description provided for @noticeRepeated.
  ///
  /// In pt, this message translates to:
  /// **'{time} · {count} vezes'**
  String noticeRepeated(String time, int count);

  /// No description provided for @noticeProblem.
  ///
  /// In pt, this message translates to:
  /// **'Falha'**
  String get noticeProblem;
}

class _AppLocalizationsDelegate
    extends LocalizationsDelegate<AppLocalizations> {
  const _AppLocalizationsDelegate();

  @override
  Future<AppLocalizations> load(Locale locale) {
    return SynchronousFuture<AppLocalizations>(lookupAppLocalizations(locale));
  }

  @override
  bool isSupported(Locale locale) =>
      <String>['en', 'pt'].contains(locale.languageCode);

  @override
  bool shouldReload(_AppLocalizationsDelegate old) => false;
}

AppLocalizations lookupAppLocalizations(Locale locale) {
  // Lookup logic when only language code is specified.
  switch (locale.languageCode) {
    case 'en':
      return AppLocalizationsEn();
    case 'pt':
      return AppLocalizationsPt();
  }

  throw FlutterError(
    'AppLocalizations.delegate failed to load unsupported locale "$locale". This is likely '
    'an issue with the localizations generation tool. Please file an issue '
    'on GitHub with a reproducible sample app and the gen-l10n configuration '
    'that was used.',
  );
}
