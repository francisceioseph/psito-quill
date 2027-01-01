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

  /// No description provided for @libraryTitle.
  ///
  /// In pt, this message translates to:
  /// **'Seus livros'**
  String get libraryTitle;

  /// No description provided for @libraryEmptyTitle.
  ///
  /// In pt, this message translates to:
  /// **'Nenhum livro aqui ainda'**
  String get libraryEmptyTitle;

  /// No description provided for @libraryEmptyBody.
  ///
  /// In pt, this message translates to:
  /// **'Pareie com o computador, e os livros vêm sozinhos. Ou copie a pasta .psitobook para o telefone e abra-a aqui: o Quill guarda uma cópia e não mexe nela.'**
  String get libraryEmptyBody;

  /// No description provided for @bringBook.
  ///
  /// In pt, this message translates to:
  /// **'Abrir uma pasta do telefone'**
  String get bringBook;

  /// No description provided for @bringing.
  ///
  /// In pt, this message translates to:
  /// **'Copiando o livro…'**
  String get bringing;

  /// No description provided for @bringDone.
  ///
  /// In pt, this message translates to:
  /// **'{title} está no telefone'**
  String bringDone(String title);

  /// No description provided for @bringNotABook.
  ///
  /// In pt, this message translates to:
  /// **'Essa pasta não é um livro do Quill. Escolha a pasta que termina em .psitobook.'**
  String get bringNotABook;

  /// No description provided for @bringFailed.
  ///
  /// In pt, this message translates to:
  /// **'Não foi possível copiar o livro. Confira o espaço livre e tente de novo.'**
  String get bringFailed;

  /// No description provided for @removeBook.
  ///
  /// In pt, this message translates to:
  /// **'Tirar do telefone'**
  String get removeBook;

  /// No description provided for @removeBookTitle.
  ///
  /// In pt, this message translates to:
  /// **'Tirar {title} do telefone?'**
  String removeBookTitle(String title);

  /// No description provided for @removeBookBody.
  ///
  /// In pt, this message translates to:
  /// **'Só esta cópia é apagada. O livro continua no computador. Se ele veio de lá, dá para trazê-lo de volta na tela Computador.'**
  String get removeBookBody;

  /// No description provided for @cancel.
  ///
  /// In pt, this message translates to:
  /// **'Cancelar'**
  String get cancel;

  /// No description provided for @moreOptions.
  ///
  /// In pt, this message translates to:
  /// **'Mais opções'**
  String get moreOptions;

  /// No description provided for @bookUnreadable.
  ///
  /// In pt, this message translates to:
  /// **'Este livro não abre. Traga-o de novo.'**
  String get bookUnreadable;

  /// No description provided for @tabNotes.
  ///
  /// In pt, this message translates to:
  /// **'Notas'**
  String get tabNotes;

  /// No description provided for @words.
  ///
  /// In pt, this message translates to:
  /// **'{count, plural, =0{Sem texto} =1{1 palavra} other{{count} palavras}}'**
  String words(int count);

  /// No description provided for @beatsProgress.
  ///
  /// In pt, this message translates to:
  /// **'{done} de {total} batidas'**
  String beatsProgress(int done, int total);

  /// No description provided for @statusDraft.
  ///
  /// In pt, this message translates to:
  /// **'Rascunho'**
  String get statusDraft;

  /// No description provided for @statusRevision.
  ///
  /// In pt, this message translates to:
  /// **'Revisão'**
  String get statusRevision;

  /// No description provided for @statusDone.
  ///
  /// In pt, this message translates to:
  /// **'Pronto'**
  String get statusDone;

  /// No description provided for @drafts.
  ///
  /// In pt, this message translates to:
  /// **'Rascunhos'**
  String get drafts;

  /// No description provided for @references.
  ///
  /// In pt, this message translates to:
  /// **'Referência'**
  String get references;

  /// No description provided for @noChapters.
  ///
  /// In pt, this message translates to:
  /// **'O livro ainda não tem capítulos.'**
  String get noChapters;

  /// No description provided for @noNotes.
  ///
  /// In pt, this message translates to:
  /// **'O livro ainda não tem notas.'**
  String get noNotes;

  /// No description provided for @kindCharacter.
  ///
  /// In pt, this message translates to:
  /// **'Personagens'**
  String get kindCharacter;

  /// No description provided for @kindPlace.
  ///
  /// In pt, this message translates to:
  /// **'Lugares'**
  String get kindPlace;

  /// No description provided for @kindFaction.
  ///
  /// In pt, this message translates to:
  /// **'Facções'**
  String get kindFaction;

  /// No description provided for @kindTerm.
  ///
  /// In pt, this message translates to:
  /// **'Termos'**
  String get kindTerm;

  /// No description provided for @kindTimeline.
  ///
  /// In pt, this message translates to:
  /// **'Linha do tempo'**
  String get kindTimeline;

  /// No description provided for @plan.
  ///
  /// In pt, this message translates to:
  /// **'Plano do capítulo'**
  String get plan;

  /// No description provided for @synopsis.
  ///
  /// In pt, this message translates to:
  /// **'Sinopse'**
  String get synopsis;

  /// No description provided for @beats.
  ///
  /// In pt, this message translates to:
  /// **'Batidas'**
  String get beats;

  /// No description provided for @noPlan.
  ///
  /// In pt, this message translates to:
  /// **'Este capítulo não tem sinopse nem batidas.'**
  String get noPlan;

  /// No description provided for @beatDone.
  ///
  /// In pt, this message translates to:
  /// **'feita'**
  String get beatDone;

  /// No description provided for @beatPending.
  ///
  /// In pt, this message translates to:
  /// **'por fazer'**
  String get beatPending;

  /// No description provided for @footnote.
  ///
  /// In pt, this message translates to:
  /// **'Nota {number}'**
  String footnote(String number);

  /// No description provided for @textSize.
  ///
  /// In pt, this message translates to:
  /// **'Letra e escrita'**
  String get textSize;

  /// No description provided for @smaller.
  ///
  /// In pt, this message translates to:
  /// **'Diminuir o texto'**
  String get smaller;

  /// No description provided for @larger.
  ///
  /// In pt, this message translates to:
  /// **'Aumentar o texto'**
  String get larger;

  /// No description provided for @image.
  ///
  /// In pt, this message translates to:
  /// **'Imagem'**
  String get image;

  /// No description provided for @chapterEmpty.
  ///
  /// In pt, this message translates to:
  /// **'Este capítulo está vazio.'**
  String get chapterEmpty;

  /// No description provided for @chapterUnreadable.
  ///
  /// In pt, this message translates to:
  /// **'O texto deste capítulo não está na cópia. Traga o livro de novo.'**
  String get chapterUnreadable;

  /// No description provided for @nextChapter.
  ///
  /// In pt, this message translates to:
  /// **'Próximo capítulo'**
  String get nextChapter;

  /// No description provided for @previousChapter.
  ///
  /// In pt, this message translates to:
  /// **'Capítulo anterior'**
  String get previousChapter;

  /// No description provided for @endOfBook.
  ///
  /// In pt, this message translates to:
  /// **'Fim do manuscrito'**
  String get endOfBook;

  /// No description provided for @aliases.
  ///
  /// In pt, this message translates to:
  /// **'Também: {names}'**
  String aliases(String names);

  /// No description provided for @linkGone.
  ///
  /// In pt, this message translates to:
  /// **'O destino desta ligação não está no livro.'**
  String get linkGone;

  /// No description provided for @computer.
  ///
  /// In pt, this message translates to:
  /// **'Computador'**
  String get computer;

  /// No description provided for @computerPairTitle.
  ///
  /// In pt, this message translates to:
  /// **'Parear com o computador'**
  String get computerPairTitle;

  /// No description provided for @computerPairHow.
  ///
  /// In pt, this message translates to:
  /// **'No computador, com o livro aberto no Psito Quill, escolha Compartilhar, “Levar para o telefone…”, e leia o código que aparece. Os dois precisam estar na mesma rede.'**
  String get computerPairHow;

  /// No description provided for @computerPaste.
  ///
  /// In pt, this message translates to:
  /// **'Colar o código'**
  String get computerPaste;

  /// No description provided for @computerScan.
  ///
  /// In pt, this message translates to:
  /// **'Ler o código QR'**
  String get computerScan;

  /// No description provided for @computerScanOther.
  ///
  /// In pt, this message translates to:
  /// **'Parear outro computador'**
  String get computerScanOther;

  /// No description provided for @computerScanAim.
  ///
  /// In pt, this message translates to:
  /// **'Aponte para o código na tela do computador.'**
  String get computerScanAim;

  /// No description provided for @computerScanWrong.
  ///
  /// In pt, this message translates to:
  /// **'Esse código não é do Quill. No computador, escolha Compartilhar, “Levar para o telefone…”.'**
  String get computerScanWrong;

  /// No description provided for @computerScanDenied.
  ///
  /// In pt, this message translates to:
  /// **'Sem acesso à câmera. Dê a permissão nas configurações do Android, leia o código com a câmera do telefone ou cole-o aqui.'**
  String get computerScanDenied;

  /// No description provided for @computerScanFailed.
  ///
  /// In pt, this message translates to:
  /// **'Não foi possível usar a câmera. Leia o código com a câmera do telefone ou cole-o aqui.'**
  String get computerScanFailed;

  /// No description provided for @computerPasteHow.
  ///
  /// In pt, this message translates to:
  /// **'Se não der para usar a câmera, copie o texto do código e cole aqui.'**
  String get computerPasteHow;

  /// No description provided for @computerBadCode.
  ///
  /// In pt, this message translates to:
  /// **'Isso não é um código de parear do Quill.'**
  String get computerBadCode;

  /// No description provided for @computerAsk.
  ///
  /// In pt, this message translates to:
  /// **'Parear com este computador?'**
  String get computerAsk;

  /// No description provided for @computerAskBody.
  ///
  /// In pt, this message translates to:
  /// **'Só continue se você acabou de ler o código na tela do seu Quill.'**
  String get computerAskBody;

  /// No description provided for @computerAskReplace.
  ///
  /// In pt, this message translates to:
  /// **'Este telefone deixa de se acertar com o computador de antes. Os livros que já estão aqui continuam.'**
  String get computerAskReplace;

  /// No description provided for @computerPair.
  ///
  /// In pt, this message translates to:
  /// **'Parear'**
  String get computerPair;

  /// No description provided for @computerConnecting.
  ///
  /// In pt, this message translates to:
  /// **'Procurando o computador…'**
  String get computerConnecting;

  /// No description provided for @computerCheck.
  ///
  /// In pt, this message translates to:
  /// **'Confira se o computador mostra este número e aceite lá:'**
  String get computerCheck;

  /// No description provided for @computerPaired.
  ///
  /// In pt, this message translates to:
  /// **'Pareado com {name}'**
  String computerPaired(String name);

  /// No description provided for @computerSyncing.
  ///
  /// In pt, this message translates to:
  /// **'Sincronizando…'**
  String get computerSyncing;

  /// No description provided for @computerSyncNow.
  ///
  /// In pt, this message translates to:
  /// **'Sincronizar agora'**
  String get computerSyncNow;

  /// No description provided for @computerNever.
  ///
  /// In pt, this message translates to:
  /// **'Ainda não sincronizou'**
  String get computerNever;

  /// No description provided for @computerNothing.
  ///
  /// In pt, this message translates to:
  /// **'Nenhum livro foi escolhido no computador. Abra o livro lá e escolha Compartilhar, “Levar para o telefone…”.'**
  String get computerNothing;

  /// No description provided for @computerAuto.
  ///
  /// In pt, this message translates to:
  /// **'Com o app aberto e os dois na mesma rede, os livros se atualizam sozinhos.'**
  String get computerAuto;

  /// No description provided for @computerForget.
  ///
  /// In pt, this message translates to:
  /// **'Esquecer o computador'**
  String get computerForget;

  /// No description provided for @syncedAt.
  ///
  /// In pt, this message translates to:
  /// **'Atualizado às {hour}'**
  String syncedAt(String hour);

  /// No description provided for @syncedOn.
  ///
  /// In pt, this message translates to:
  /// **'Atualizado em {day}, às {hour}'**
  String syncedOn(String day, String hour);

  /// No description provided for @syncAway.
  ///
  /// In pt, this message translates to:
  /// **'Computador fora de alcance. {last}'**
  String syncAway(String last);

  /// No description provided for @syncArrived.
  ///
  /// In pt, this message translates to:
  /// **'{title} chegou ao telefone'**
  String syncArrived(String title);

  /// No description provided for @syncArrivedMany.
  ///
  /// In pt, this message translates to:
  /// **'{count} livros chegaram ao telefone'**
  String syncArrivedMany(String count);

  /// No description provided for @computerBringBack.
  ///
  /// In pt, this message translates to:
  /// **'Trazer de volta os livros tirados'**
  String get computerBringBack;

  /// No description provided for @computerPasteOther.
  ///
  /// In pt, this message translates to:
  /// **'Parear outro computador pelo código'**
  String get computerPasteOther;

  /// No description provided for @libraryEmptyPaired.
  ///
  /// In pt, this message translates to:
  /// **'No computador, abra o livro no Psito Quill e escolha Compartilhar, “Levar para o telefone…”. Ele chega aqui sozinho.'**
  String get libraryEmptyPaired;

  /// No description provided for @computerForgetBody.
  ///
  /// In pt, this message translates to:
  /// **'Os livros continuam aqui, mas não se atualizam mais. Para voltar, pareie de novo.'**
  String get computerForgetBody;

  /// No description provided for @syncUnreachable.
  ///
  /// In pt, this message translates to:
  /// **'Não achei o computador. Confira se o Quill está aberto nele e se os dois estão na mesma rede.'**
  String get syncUnreachable;

  /// No description provided for @syncImpostor.
  ///
  /// In pt, this message translates to:
  /// **'Quem respondeu não é o computador pareado. Se você trocou de computador, pareie de novo.'**
  String get syncImpostor;

  /// No description provided for @syncRefused.
  ///
  /// In pt, this message translates to:
  /// **'O computador não aceitou este telefone. Pareie de novo.'**
  String get syncRefused;

  /// No description provided for @syncVersion.
  ///
  /// In pt, this message translates to:
  /// **'O Quill do computador e o do telefone são de versões diferentes. Atualize os dois.'**
  String get syncVersion;

  /// No description provided for @syncBroken.
  ///
  /// In pt, this message translates to:
  /// **'A conexão caiu no meio. Nada foi perdido; tente de novo.'**
  String get syncBroken;

  /// No description provided for @syncChanged.
  ///
  /// In pt, this message translates to:
  /// **'O livro mudou enquanto vinha. Tente de novo em um instante.'**
  String get syncChanged;

  /// No description provided for @syncDisk.
  ///
  /// In pt, this message translates to:
  /// **'Não foi possível gravar o livro. Confira o espaço livre.'**
  String get syncDisk;

  /// No description provided for @write.
  ///
  /// In pt, this message translates to:
  /// **'Escrever'**
  String get write;

  /// No description provided for @writeAppend.
  ///
  /// In pt, this message translates to:
  /// **'Novo parágrafo no fim'**
  String get writeAppend;

  /// No description provided for @writeTapHint.
  ///
  /// In pt, this message translates to:
  /// **'Toque para escrever aqui'**
  String get writeTapHint;

  /// No description provided for @writeEmpty.
  ///
  /// In pt, this message translates to:
  /// **'Parágrafo vazio'**
  String get writeEmpty;

  /// No description provided for @writeLocked.
  ///
  /// In pt, this message translates to:
  /// **'Este parágrafo só se muda no computador: tem uma nota, um link, uma lista, uma imagem ou uma tabela.'**
  String get writeLocked;

  /// No description provided for @writeTracked.
  ///
  /// In pt, this message translates to:
  /// **'Este texto tem sugestões por rever. Decida-as na Revisão, aqui ou no computador, e sincronize para escrever.'**
  String get writeTracked;

  /// No description provided for @writeBold.
  ///
  /// In pt, this message translates to:
  /// **'Negrito'**
  String get writeBold;

  /// No description provided for @writeItalic.
  ///
  /// In pt, this message translates to:
  /// **'Itálico'**
  String get writeItalic;

  /// No description provided for @writeUndo.
  ///
  /// In pt, this message translates to:
  /// **'Desfazer'**
  String get writeUndo;

  /// No description provided for @writeRedo.
  ///
  /// In pt, this message translates to:
  /// **'Refazer'**
  String get writeRedo;

  /// No description provided for @writeBody.
  ///
  /// In pt, this message translates to:
  /// **'Texto'**
  String get writeBody;

  /// No description provided for @writeHeading.
  ///
  /// In pt, this message translates to:
  /// **'Título {level}'**
  String writeHeading(int level);

  /// No description provided for @writeScene.
  ///
  /// In pt, this message translates to:
  /// **'Separador de cena'**
  String get writeScene;

  /// No description provided for @writeHideKeyboard.
  ///
  /// In pt, this message translates to:
  /// **'Fechar o teclado'**
  String get writeHideKeyboard;

  /// No description provided for @writeDisk.
  ///
  /// In pt, this message translates to:
  /// **'Não foi possível guardar o que você escreveu. Libere espaço no telefone antes de sair daqui.'**
  String get writeDisk;

  /// No description provided for @writeDiscard.
  ///
  /// In pt, this message translates to:
  /// **'Desistir das mudanças'**
  String get writeDiscard;

  /// No description provided for @writeDiscardTitle.
  ///
  /// In pt, this message translates to:
  /// **'Desistir do que você escreveu aqui?'**
  String get writeDiscardTitle;

  /// No description provided for @writeDiscardBody.
  ///
  /// In pt, this message translates to:
  /// **'O texto volta a ser o que veio do computador. O que você escreveu e ainda não foi para lá se perde.'**
  String get writeDiscardBody;

  /// No description provided for @beatNew.
  ///
  /// In pt, this message translates to:
  /// **'Nova batida'**
  String get beatNew;

  /// No description provided for @beatDo.
  ///
  /// In pt, this message translates to:
  /// **'Marcar como feita'**
  String get beatDo;

  /// No description provided for @beatUndo.
  ///
  /// In pt, this message translates to:
  /// **'Marcar como por fazer'**
  String get beatUndo;

  /// No description provided for @beatRemove.
  ///
  /// In pt, this message translates to:
  /// **'Apagar a batida'**
  String get beatRemove;

  /// No description provided for @beatMove.
  ///
  /// In pt, this message translates to:
  /// **'Mudar de lugar'**
  String get beatMove;

  /// No description provided for @draftNew.
  ///
  /// In pt, this message translates to:
  /// **'Novo rascunho'**
  String get draftNew;

  /// No description provided for @draftTitle.
  ///
  /// In pt, this message translates to:
  /// **'Título'**
  String get draftTitle;

  /// No description provided for @draftCreate.
  ///
  /// In pt, this message translates to:
  /// **'Criar'**
  String get draftCreate;

  /// No description provided for @draftFresh.
  ///
  /// In pt, this message translates to:
  /// **'Escrito aqui, ainda não foi para o computador'**
  String get draftFresh;

  /// No description provided for @lostBanner.
  ///
  /// In pt, this message translates to:
  /// **'{count, plural, =1{Uma mudança não entrou no livro} other{{count} mudanças não entraram no livro}}'**
  String lostBanner(int count);

  /// No description provided for @lostTitle.
  ///
  /// In pt, this message translates to:
  /// **'Não entrou no livro'**
  String get lostTitle;

  /// No description provided for @lostBody.
  ///
  /// In pt, this message translates to:
  /// **'Estas mudanças não couberam no livro do computador. Ficou o que estava lá, e o que você escreveu está aqui para copiar.'**
  String get lostBody;

  /// No description provided for @lostSynopsis.
  ///
  /// In pt, this message translates to:
  /// **'a sinopse'**
  String get lostSynopsis;

  /// No description provided for @lostBeat.
  ///
  /// In pt, this message translates to:
  /// **'uma batida'**
  String get lostBeat;

  /// No description provided for @lostText.
  ///
  /// In pt, this message translates to:
  /// **'o texto; a sua versão inteira está nos instantâneos do capítulo, no computador'**
  String get lostText;

  /// No description provided for @lostDeleted.
  ///
  /// In pt, this message translates to:
  /// **'foi apagado no computador; o texto de um capítulo fica nos rascunhos de lá'**
  String get lostDeleted;

  /// No description provided for @lostDismiss.
  ///
  /// In pt, this message translates to:
  /// **'Já vi, limpar a lista'**
  String get lostDismiss;

  /// No description provided for @copy.
  ///
  /// In pt, this message translates to:
  /// **'Copiar'**
  String get copy;

  /// No description provided for @pendingHere.
  ///
  /// In pt, this message translates to:
  /// **'Há mudanças para mandar ao computador. {last}'**
  String pendingHere(String last);

  /// No description provided for @removeBookUnsent.
  ///
  /// In pt, this message translates to:
  /// **'Há mudanças feitas aqui que ainda não foram para o computador. Elas se perdem.'**
  String get removeBookUnsent;

  /// No description provided for @syncBusy.
  ///
  /// In pt, this message translates to:
  /// **'O computador não pôde juntar as mudanças agora. O que você escreveu continua guardado aqui, e vai na próxima vez.'**
  String get syncBusy;

  /// No description provided for @computerBackground.
  ///
  /// In pt, this message translates to:
  /// **'Sincronizar com o app fechado'**
  String get computerBackground;

  /// No description provided for @computerBackgroundNote.
  ///
  /// In pt, this message translates to:
  /// **'De tempos em tempos, só no Wi-Fi e com a bateria boa. Quem escolhe a hora é o Android.'**
  String get computerBackgroundNote;

  /// No description provided for @lookBook.
  ///
  /// In pt, this message translates to:
  /// **'Fonte do livro'**
  String get lookBook;

  /// No description provided for @lookReading.
  ///
  /// In pt, this message translates to:
  /// **'Fonte de leitura'**
  String get lookReading;

  /// No description provided for @fontAbsent.
  ///
  /// In pt, this message translates to:
  /// **'A fonte {name} não está no computador. Aqui aparece uma parecida.'**
  String fontAbsent(String name);

  /// No description provided for @fontForbidden.
  ///
  /// In pt, this message translates to:
  /// **'A fonte {name} não permite cópia. Aqui aparece uma parecida.'**
  String fontForbidden(String name);

  /// No description provided for @fontNotYet.
  ///
  /// In pt, this message translates to:
  /// **'A fonte {name} ainda não veio do computador. Por ora, aparece uma parecida.'**
  String fontNotYet(String name);

  /// No description provided for @alignBook.
  ///
  /// In pt, this message translates to:
  /// **'Alinhar como no livro'**
  String get alignBook;

  /// No description provided for @alignBookNote.
  ///
  /// In pt, this message translates to:
  /// **'Um texto justificado abre buracos entre as palavras numa tela estreita.'**
  String get alignBookNote;

  /// No description provided for @smartMarks.
  ///
  /// In pt, this message translates to:
  /// **'Pontuação de livro'**
  String get smartMarks;

  /// No description provided for @smartMarksNote.
  ///
  /// In pt, this message translates to:
  /// **'Ao escrever, “aspas” curvas, -- vira travessão e ... vira reticências. Desfazer volta ao que você digitou.'**
  String get smartMarksNote;

  /// No description provided for @docHere.
  ///
  /// In pt, this message translates to:
  /// **'Guardado no telefone'**
  String get docHere;

  /// No description provided for @docGoing.
  ///
  /// In pt, this message translates to:
  /// **'Indo para o computador…'**
  String get docGoing;

  /// No description provided for @docThere.
  ///
  /// In pt, this message translates to:
  /// **'Tudo no computador'**
  String get docThere;

  /// No description provided for @writeDash.
  ///
  /// In pt, this message translates to:
  /// **'Travessão'**
  String get writeDash;

  /// No description provided for @styleTextBody.
  ///
  /// In pt, this message translates to:
  /// **'Corpo do texto'**
  String get styleTextBody;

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

  /// No description provided for @styleQuote.
  ///
  /// In pt, this message translates to:
  /// **'Citação'**
  String get styleQuote;

  /// No description provided for @styleStrongQuote.
  ///
  /// In pt, this message translates to:
  /// **'Citação forte'**
  String get styleStrongQuote;

  /// No description provided for @styleStandard.
  ///
  /// In pt, this message translates to:
  /// **'Padrão'**
  String get styleStandard;

  /// No description provided for @styleNoSpacing.
  ///
  /// In pt, this message translates to:
  /// **'Sem espaço'**
  String get styleNoSpacing;

  /// No description provided for @continueIn.
  ///
  /// In pt, this message translates to:
  /// **'Continuar em'**
  String get continueIn;

  /// No description provided for @tabBook.
  ///
  /// In pt, this message translates to:
  /// **'Livro'**
  String get tabBook;

  /// No description provided for @find.
  ///
  /// In pt, this message translates to:
  /// **'Buscar'**
  String get find;

  /// No description provided for @findInBook.
  ///
  /// In pt, this message translates to:
  /// **'Buscar no livro'**
  String get findInBook;

  /// No description provided for @findHint.
  ///
  /// In pt, this message translates to:
  /// **'Capítulos, notas e batidas'**
  String get findHint;

  /// No description provided for @findClear.
  ///
  /// In pt, this message translates to:
  /// **'Limpar a busca'**
  String get findClear;

  /// No description provided for @findCount.
  ///
  /// In pt, this message translates to:
  /// **'{count, plural, =0{Nada encontrado} =1{1 resultado} other{{count} resultados}}'**
  String findCount(int count);

  /// No description provided for @findMany.
  ///
  /// In pt, this message translates to:
  /// **'Os primeiros {shown} de {total} resultados'**
  String findMany(int shown, int total);

  /// No description provided for @findInTitle.
  ///
  /// In pt, this message translates to:
  /// **'no título'**
  String get findInTitle;

  /// No description provided for @ideaNew.
  ///
  /// In pt, this message translates to:
  /// **'Anotar uma ideia'**
  String get ideaNew;

  /// No description provided for @ideaDraft.
  ///
  /// In pt, this message translates to:
  /// **'Rascunho'**
  String get ideaDraft;

  /// No description provided for @ideaNote.
  ///
  /// In pt, this message translates to:
  /// **'Nota'**
  String get ideaNote;

  /// No description provided for @ideaBeat.
  ///
  /// In pt, this message translates to:
  /// **'Batida'**
  String get ideaBeat;

  /// No description provided for @ideaBeatHow.
  ///
  /// In pt, this message translates to:
  /// **'Entra no plano de {title}.'**
  String ideaBeatHow(String title);

  /// No description provided for @ideaKeep.
  ///
  /// In pt, this message translates to:
  /// **'Guardar'**
  String get ideaKeep;

  /// No description provided for @ideaOpen.
  ///
  /// In pt, this message translates to:
  /// **'Abrir'**
  String get ideaOpen;

  /// No description provided for @ideaInDrafts.
  ///
  /// In pt, this message translates to:
  /// **'Guardada nos rascunhos'**
  String get ideaInDrafts;

  /// No description provided for @ideaInNotes.
  ///
  /// In pt, this message translates to:
  /// **'Guardada nas notas'**
  String get ideaInNotes;

  /// No description provided for @ideaInBeats.
  ///
  /// In pt, this message translates to:
  /// **'Guardada nas batidas de {title}'**
  String ideaInBeats(String title);

  /// No description provided for @ideaNoBook.
  ///
  /// In pt, this message translates to:
  /// **'Para anotar, traga um livro do computador pareado.'**
  String get ideaNoBook;

  /// No description provided for @colorLabel.
  ///
  /// In pt, this message translates to:
  /// **'Rótulo {name}'**
  String colorLabel(String name);

  /// No description provided for @colorRed.
  ///
  /// In pt, this message translates to:
  /// **'vermelho'**
  String get colorRed;

  /// No description provided for @colorOrange.
  ///
  /// In pt, this message translates to:
  /// **'laranja'**
  String get colorOrange;

  /// No description provided for @colorGreen.
  ///
  /// In pt, this message translates to:
  /// **'verde'**
  String get colorGreen;

  /// No description provided for @colorBlue.
  ///
  /// In pt, this message translates to:
  /// **'azul'**
  String get colorBlue;

  /// No description provided for @colorPurple.
  ///
  /// In pt, this message translates to:
  /// **'roxo'**
  String get colorPurple;

  /// No description provided for @wordsToday.
  ///
  /// In pt, this message translates to:
  /// **'{count} hoje'**
  String wordsToday(int count);

  /// No description provided for @wordsTodayOf.
  ///
  /// In pt, this message translates to:
  /// **'{count} de {goal} hoje'**
  String wordsTodayOf(int count, int goal);

  /// No description provided for @wordsNow.
  ///
  /// In pt, this message translates to:
  /// **'{count} agora'**
  String wordsNow(int count);

  /// No description provided for @focusMode.
  ///
  /// In pt, this message translates to:
  /// **'Foco no parágrafo'**
  String get focusMode;

  /// No description provided for @focusModeNote.
  ///
  /// In pt, this message translates to:
  /// **'Ao escrever, os outros parágrafos se apagam.'**
  String get focusModeNote;

  /// No description provided for @lostComment.
  ///
  /// In pt, this message translates to:
  /// **'um comentário que não achou mais o lugar dele no texto'**
  String get lostComment;

  /// No description provided for @commentCount.
  ///
  /// In pt, this message translates to:
  /// **'{count, plural, =1{1 comentário} other{{count} comentários}}'**
  String commentCount(int count);

  /// No description provided for @commentsOldComputer.
  ///
  /// In pt, this message translates to:
  /// **'Para responder daqui, abra a versão nova do Quill no computador.'**
  String get commentsOldComputer;

  /// No description provided for @commentResolve.
  ///
  /// In pt, this message translates to:
  /// **'Resolver'**
  String get commentResolve;

  /// No description provided for @commentReopen.
  ///
  /// In pt, this message translates to:
  /// **'Reabrir'**
  String get commentReopen;

  /// No description provided for @commentResolved.
  ///
  /// In pt, this message translates to:
  /// **'Resolvido'**
  String get commentResolved;

  /// No description provided for @commentReply.
  ///
  /// In pt, this message translates to:
  /// **'Responder'**
  String get commentReply;

  /// No description provided for @commentDelete.
  ///
  /// In pt, this message translates to:
  /// **'Apagar a resposta'**
  String get commentDelete;

  /// No description provided for @commentYou.
  ///
  /// In pt, this message translates to:
  /// **'Você'**
  String get commentYou;

  /// No description provided for @commentWaiting.
  ///
  /// In pt, this message translates to:
  /// **'vai na próxima sincronização'**
  String get commentWaiting;

  /// No description provided for @whenToday.
  ///
  /// In pt, this message translates to:
  /// **'hoje, {hour}'**
  String whenToday(String hour);

  /// No description provided for @whenYesterday.
  ///
  /// In pt, this message translates to:
  /// **'ontem, {hour}'**
  String whenYesterday(String hour);

  /// No description provided for @versions.
  ///
  /// In pt, this message translates to:
  /// **'Versões'**
  String get versions;

  /// No description provided for @versionsOf.
  ///
  /// In pt, this message translates to:
  /// **'Versões de {title}'**
  String versionsOf(String title);

  /// No description provided for @versionsNone.
  ///
  /// In pt, this message translates to:
  /// **'O computador ainda não guardou nenhuma versão deste texto.'**
  String get versionsNone;

  /// No description provided for @versionAuto.
  ///
  /// In pt, this message translates to:
  /// **'Guardada sozinha'**
  String get versionAuto;

  /// No description provided for @versionGone.
  ///
  /// In pt, this message translates to:
  /// **'O computador não tem mais essa versão, ou ela não se lê.'**
  String get versionGone;

  /// No description provided for @versionRetry.
  ///
  /// In pt, this message translates to:
  /// **'Tentar de novo'**
  String get versionRetry;

  /// No description provided for @versionSame.
  ///
  /// In pt, this message translates to:
  /// **'Esta versão é igual ao texto de agora.'**
  String get versionSame;

  /// No description provided for @versionFolded.
  ///
  /// In pt, this message translates to:
  /// **'{count, plural, =1{1 parágrafo igual} other{{count} parágrafos iguais}}'**
  String versionFolded(int count);

  /// No description provided for @versionLegendBack.
  ///
  /// In pt, this message translates to:
  /// **'O que volta'**
  String get versionLegendBack;

  /// No description provided for @versionLegendGone.
  ///
  /// In pt, this message translates to:
  /// **'O que sai'**
  String get versionLegendGone;

  /// No description provided for @versionRestore.
  ///
  /// In pt, this message translates to:
  /// **'Voltar a esta versão'**
  String get versionRestore;

  /// No description provided for @versionRestoreAsk.
  ///
  /// In pt, this message translates to:
  /// **'Voltar a esta versão?'**
  String get versionRestoreAsk;

  /// No description provided for @versionRestoreHow.
  ///
  /// In pt, this message translates to:
  /// **'O computador troca o texto e guarda o de agora entre as versões.'**
  String get versionRestoreHow;

  /// No description provided for @versionRestoreYes.
  ///
  /// In pt, this message translates to:
  /// **'Voltar'**
  String get versionRestoreYes;

  /// No description provided for @versionRestored.
  ///
  /// In pt, this message translates to:
  /// **'O texto voltou. O de antes está nas versões.'**
  String get versionRestored;

  /// No description provided for @versionBusy.
  ///
  /// In pt, this message translates to:
  /// **'O computador não pôde trocar o texto agora, e nada mudou. Tente de novo daqui a pouco.'**
  String get versionBusy;

  /// No description provided for @selectionCut.
  ///
  /// In pt, this message translates to:
  /// **'Cortar'**
  String get selectionCut;

  /// No description provided for @selectionCopy.
  ///
  /// In pt, this message translates to:
  /// **'Copiar'**
  String get selectionCopy;

  /// No description provided for @selectionDelete.
  ///
  /// In pt, this message translates to:
  /// **'Apagar'**
  String get selectionDelete;

  /// No description provided for @selectWord.
  ///
  /// In pt, this message translates to:
  /// **'Selecionar'**
  String get selectWord;

  /// No description provided for @selectionRemoved.
  ///
  /// In pt, this message translates to:
  /// **'Apagado'**
  String get selectionRemoved;

  /// No description provided for @selectionLocked.
  ///
  /// In pt, this message translates to:
  /// **'Este trecho tem um parágrafo que só se muda no computador: uma nota, um link, uma lista, uma imagem, uma tabela ou um comentário. Você ainda pode copiá-lo.'**
  String get selectionLocked;

  /// No description provided for @writeFormat.
  ///
  /// In pt, this message translates to:
  /// **'Formatar'**
  String get writeFormat;

  /// No description provided for @writeInsert.
  ///
  /// In pt, this message translates to:
  /// **'Inserir'**
  String get writeInsert;

  /// No description provided for @formatUnderline.
  ///
  /// In pt, this message translates to:
  /// **'Sublinhado'**
  String get formatUnderline;

  /// No description provided for @formatStrike.
  ///
  /// In pt, this message translates to:
  /// **'Riscado'**
  String get formatStrike;

  /// No description provided for @formatLeft.
  ///
  /// In pt, this message translates to:
  /// **'Alinhar à esquerda'**
  String get formatLeft;

  /// No description provided for @formatCenter.
  ///
  /// In pt, this message translates to:
  /// **'Centralizar'**
  String get formatCenter;

  /// No description provided for @formatRight.
  ///
  /// In pt, this message translates to:
  /// **'Alinhar à direita'**
  String get formatRight;

  /// No description provided for @formatJustify.
  ///
  /// In pt, this message translates to:
  /// **'Justificar'**
  String get formatJustify;

  /// No description provided for @formatJustifyNote.
  ///
  /// In pt, this message translates to:
  /// **'O livro fica justificado. Para ver assim no telefone, ligue “Alinhar como no livro” no tamanho do texto.'**
  String get formatJustifyNote;

  /// No description provided for @formatLocked.
  ///
  /// In pt, this message translates to:
  /// **'Aqui só há parágrafos que se mudam no computador.'**
  String get formatLocked;

  /// No description provided for @sceneNew.
  ///
  /// In pt, this message translates to:
  /// **'Nova cena'**
  String get sceneNew;

  /// No description provided for @sceneNewNote.
  ///
  /// In pt, this message translates to:
  /// **'Põe o separador depois deste parágrafo'**
  String get sceneNewNote;

  /// No description provided for @chapterSplit.
  ///
  /// In pt, this message translates to:
  /// **'Dividir o capítulo aqui'**
  String get chapterSplit;

  /// No description provided for @chapterSplitNote.
  ///
  /// In pt, this message translates to:
  /// **'Do cursor em diante, vira outro capítulo'**
  String get chapterSplitNote;

  /// No description provided for @chapterNewAfter.
  ///
  /// In pt, this message translates to:
  /// **'Novo capítulo depois deste'**
  String get chapterNewAfter;

  /// No description provided for @chapterNewAfterNote.
  ///
  /// In pt, this message translates to:
  /// **'Vazio, pronto para escrever'**
  String get chapterNewAfterNote;

  /// No description provided for @chapterNew.
  ///
  /// In pt, this message translates to:
  /// **'Novo capítulo'**
  String get chapterNew;

  /// No description provided for @chapterRename.
  ///
  /// In pt, this message translates to:
  /// **'Mudar o título'**
  String get chapterRename;

  /// No description provided for @chapterRenameDo.
  ///
  /// In pt, this message translates to:
  /// **'Mudar'**
  String get chapterRenameDo;

  /// No description provided for @chapterSplitDo.
  ///
  /// In pt, this message translates to:
  /// **'Dividir'**
  String get chapterSplitDo;

  /// No description provided for @chapterSplitDone.
  ///
  /// In pt, this message translates to:
  /// **'O resto agora está em “{title}”.'**
  String chapterSplitDone(String title);

  /// No description provided for @chapterSplitNothing.
  ///
  /// In pt, this message translates to:
  /// **'Precisa haver texto antes e depois do cursor para dividir.'**
  String get chapterSplitNothing;

  /// No description provided for @open.
  ///
  /// In pt, this message translates to:
  /// **'Abrir'**
  String get open;

  /// No description provided for @lostNewTitle.
  ///
  /// In pt, this message translates to:
  /// **'o título novo; ele também mudou no computador'**
  String get lostNewTitle;

  /// No description provided for @bookMenu.
  ///
  /// In pt, this message translates to:
  /// **'Estante, computador e letra'**
  String get bookMenu;

  /// No description provided for @statusEmpty.
  ///
  /// In pt, this message translates to:
  /// **'Vazio'**
  String get statusEmpty;

  /// No description provided for @noText.
  ///
  /// In pt, this message translates to:
  /// **'Ainda sem texto.'**
  String get noText;

  /// No description provided for @looseText.
  ///
  /// In pt, this message translates to:
  /// **'Fora do manuscrito.'**
  String get looseText;

  /// No description provided for @close.
  ///
  /// In pt, this message translates to:
  /// **'Fechar'**
  String get close;

  /// No description provided for @writeQuotes.
  ///
  /// In pt, this message translates to:
  /// **'Aspas'**
  String get writeQuotes;

  /// No description provided for @writeStyleShort.
  ///
  /// In pt, this message translates to:
  /// **'Estilo'**
  String get writeStyleShort;

  /// No description provided for @ideaFresh.
  ///
  /// In pt, this message translates to:
  /// **'Nova ideia'**
  String get ideaFresh;

  /// No description provided for @ideaHint.
  ///
  /// In pt, this message translates to:
  /// **'Escreva. A primeira linha vira o título.'**
  String get ideaHint;

  /// No description provided for @comments.
  ///
  /// In pt, this message translates to:
  /// **'Comentários'**
  String get comments;

  /// No description provided for @synopsisHint.
  ///
  /// In pt, this message translates to:
  /// **'O que acontece neste capítulo?'**
  String get synopsisHint;

  /// No description provided for @review.
  ///
  /// In pt, this message translates to:
  /// **'Revisão'**
  String get review;

  /// No description provided for @reviewLeft.
  ///
  /// In pt, this message translates to:
  /// **'{count, plural, =1{1 para rever} other{{count} para rever}}'**
  String reviewLeft(int count);

  /// No description provided for @reviewButton.
  ///
  /// In pt, this message translates to:
  /// **'Revisão: {count} para rever'**
  String reviewButton(int count);

  /// No description provided for @reviewNone.
  ///
  /// In pt, this message translates to:
  /// **'Este texto não tem nada por rever.'**
  String get reviewNone;

  /// No description provided for @reviewOf.
  ///
  /// In pt, this message translates to:
  /// **'{at} de {count}'**
  String reviewOf(int at, int count);

  /// No description provided for @reviewSeeList.
  ///
  /// In pt, this message translates to:
  /// **'Ver a lista'**
  String get reviewSeeList;

  /// No description provided for @reviewBefore.
  ///
  /// In pt, this message translates to:
  /// **'Anterior'**
  String get reviewBefore;

  /// No description provided for @reviewNext.
  ///
  /// In pt, this message translates to:
  /// **'Próxima'**
  String get reviewNext;

  /// No description provided for @reviewClean.
  ///
  /// In pt, this message translates to:
  /// **'Ver como fica'**
  String get reviewClean;

  /// No description provided for @reviewCleanTitle.
  ///
  /// In pt, this message translates to:
  /// **'Como fica'**
  String get reviewCleanTitle;

  /// No description provided for @reviewMarks.
  ///
  /// In pt, this message translates to:
  /// **'Mostrar as marcas'**
  String get reviewMarks;

  /// No description provided for @reviewInsert.
  ///
  /// In pt, this message translates to:
  /// **'Inserção'**
  String get reviewInsert;

  /// No description provided for @reviewDelete.
  ///
  /// In pt, this message translates to:
  /// **'Exclusão'**
  String get reviewDelete;

  /// No description provided for @reviewSwap.
  ///
  /// In pt, this message translates to:
  /// **'Troca'**
  String get reviewSwap;

  /// No description provided for @reviewMove.
  ///
  /// In pt, this message translates to:
  /// **'Texto movido'**
  String get reviewMove;

  /// No description provided for @reviewFormat.
  ///
  /// In pt, this message translates to:
  /// **'Formatação'**
  String get reviewFormat;

  /// No description provided for @reviewOther.
  ///
  /// In pt, this message translates to:
  /// **'Alteração'**
  String get reviewOther;

  /// No description provided for @reviewComment.
  ///
  /// In pt, this message translates to:
  /// **'Comentário'**
  String get reviewComment;

  /// No description provided for @reviewLineBreak.
  ///
  /// In pt, this message translates to:
  /// **'Uma quebra de parágrafo'**
  String get reviewLineBreak;

  /// No description provided for @reviewLot.
  ///
  /// In pt, this message translates to:
  /// **'Lote “{name}”'**
  String reviewLot(String name);

  /// No description provided for @reviewLotCount.
  ///
  /// In pt, this message translates to:
  /// **'{count, plural, =1{1 sugestão} other{{count} sugestões}}'**
  String reviewLotCount(int count);

  /// No description provided for @reviewAccept.
  ///
  /// In pt, this message translates to:
  /// **'Aceitar'**
  String get reviewAccept;

  /// No description provided for @reviewReject.
  ///
  /// In pt, this message translates to:
  /// **'Rejeitar'**
  String get reviewReject;

  /// No description provided for @reviewEdit.
  ///
  /// In pt, this message translates to:
  /// **'Editar antes de aceitar'**
  String get reviewEdit;

  /// No description provided for @reviewAcceptThis.
  ///
  /// In pt, this message translates to:
  /// **'Aceitar assim'**
  String get reviewAcceptThis;

  /// No description provided for @reviewAccepted.
  ///
  /// In pt, this message translates to:
  /// **'Aceita'**
  String get reviewAccepted;

  /// No description provided for @reviewAcceptedEdited.
  ///
  /// In pt, this message translates to:
  /// **'Aceita com a sua mudança'**
  String get reviewAcceptedEdited;

  /// No description provided for @reviewRejected.
  ///
  /// In pt, this message translates to:
  /// **'Rejeitada'**
  String get reviewRejected;

  /// No description provided for @reviewLotAccepted.
  ///
  /// In pt, this message translates to:
  /// **'Lote aceito'**
  String get reviewLotAccepted;

  /// No description provided for @reviewLotRejected.
  ///
  /// In pt, this message translates to:
  /// **'Lote rejeitado'**
  String get reviewLotRejected;

  /// No description provided for @reviewOldComputer.
  ///
  /// In pt, this message translates to:
  /// **'Para decidir daqui, abra a versão nova do Quill no computador.'**
  String get reviewOldComputer;

  /// No description provided for @reviewUndoLate.
  ///
  /// In pt, this message translates to:
  /// **'Essa decisão já foi para o computador.'**
  String get reviewUndoLate;

  /// No description provided for @reviewListTitle.
  ///
  /// In pt, this message translates to:
  /// **'O que falta rever'**
  String get reviewListTitle;

  /// No description provided for @reviewAll.
  ///
  /// In pt, this message translates to:
  /// **'Tudo {count}'**
  String reviewAll(int count);

  /// No description provided for @reviewSuggestions.
  ///
  /// In pt, this message translates to:
  /// **'Sugestões {count}'**
  String reviewSuggestions(int count);

  /// No description provided for @reviewComments.
  ///
  /// In pt, this message translates to:
  /// **'Comentários {count}'**
  String reviewComments(int count);

  /// No description provided for @reviewResolvedOnes.
  ///
  /// In pt, this message translates to:
  /// **'Resolvidos'**
  String get reviewResolvedOnes;

  /// No description provided for @reviewGoes.
  ///
  /// In pt, this message translates to:
  /// **'Sai: {text}'**
  String reviewGoes(String text);

  /// No description provided for @reviewDone.
  ///
  /// In pt, this message translates to:
  /// **'Capítulo revisto'**
  String get reviewDone;

  /// No description provided for @reviewDoneNote.
  ///
  /// In pt, this message translates to:
  /// **'Texto revisto'**
  String get reviewDoneNote;

  /// No description provided for @reviewSumYes.
  ///
  /// In pt, this message translates to:
  /// **'{count, plural, =1{1 aceita} other{{count} aceitas}}'**
  String reviewSumYes(int count);

  /// No description provided for @reviewSumNo.
  ///
  /// In pt, this message translates to:
  /// **'{count, plural, =1{1 rejeitada} other{{count} rejeitadas}}'**
  String reviewSumNo(int count);

  /// No description provided for @reviewSumResolved.
  ///
  /// In pt, this message translates to:
  /// **'{count, plural, =1{1 comentário resolvido} other{{count} comentários resolvidos}}'**
  String reviewSumResolved(int count);

  /// No description provided for @reviewSumRemoved.
  ///
  /// In pt, this message translates to:
  /// **'{count, plural, =1{1 comentário apagado} other{{count} comentários apagados}}'**
  String reviewSumRemoved(int count);

  /// No description provided for @reviewGoesNext.
  ///
  /// In pt, this message translates to:
  /// **'{sum}. Vão para o computador na próxima sincronização.'**
  String reviewGoesNext(String sum);

  /// No description provided for @reviewNothingLeft.
  ///
  /// In pt, this message translates to:
  /// **'Nada mais por rever aqui.'**
  String get reviewNothingLeft;

  /// No description provided for @reviewNextChapter.
  ///
  /// In pt, this message translates to:
  /// **'{title} · {count}'**
  String reviewNextChapter(String title, int count);

  /// No description provided for @reviewRead.
  ///
  /// In pt, this message translates to:
  /// **'Ler'**
  String get reviewRead;

  /// No description provided for @commentDo.
  ///
  /// In pt, this message translates to:
  /// **'Comentar'**
  String get commentDo;

  /// No description provided for @commentNew.
  ///
  /// In pt, this message translates to:
  /// **'Novo comentário'**
  String get commentNew;

  /// No description provided for @commentHint.
  ///
  /// In pt, this message translates to:
  /// **'O que você quer lembrar?'**
  String get commentHint;

  /// No description provided for @commentReplyHint.
  ///
  /// In pt, this message translates to:
  /// **'Sua resposta'**
  String get commentReplyHint;

  /// No description provided for @commentEdit.
  ///
  /// In pt, this message translates to:
  /// **'Editar o comentário'**
  String get commentEdit;

  /// No description provided for @commentRemove.
  ///
  /// In pt, this message translates to:
  /// **'Apagar o comentário'**
  String get commentRemove;

  /// No description provided for @commentSave.
  ///
  /// In pt, this message translates to:
  /// **'Guardar'**
  String get commentSave;

  /// No description provided for @commentResolvedDone.
  ///
  /// In pt, this message translates to:
  /// **'Resolvido'**
  String get commentResolvedDone;

  /// No description provided for @commentRemoved.
  ///
  /// In pt, this message translates to:
  /// **'Apagado'**
  String get commentRemoved;

  /// No description provided for @commentReopened.
  ///
  /// In pt, this message translates to:
  /// **'Reaberto'**
  String get commentReopened;

  /// No description provided for @lostReview.
  ///
  /// In pt, this message translates to:
  /// **'uma sugestão que não se pôde aplicar no computador'**
  String get lostReview;

  /// No description provided for @proposals.
  ///
  /// In pt, this message translates to:
  /// **'Propostas da IA'**
  String get proposals;

  /// No description provided for @proposalsLeft.
  ///
  /// In pt, this message translates to:
  /// **'{count, plural, =1{1 proposta da IA} other{{count} propostas da IA}}'**
  String proposalsLeft(int count);

  /// No description provided for @proposalsGoing.
  ///
  /// In pt, this message translates to:
  /// **'{count, plural, =1{1 resposta à espera do computador} other{{count} respostas à espera do computador}}'**
  String proposalsGoing(int count);

  /// No description provided for @proposalsAbout.
  ///
  /// In pt, this message translates to:
  /// **'O que a IA quer mudar no livro'**
  String get proposalsAbout;

  /// No description provided for @proposalsNone.
  ///
  /// In pt, this message translates to:
  /// **'Nenhuma proposta por enquanto. Quando a IA propuser uma mudança no livro, ela aparece aqui, e nada muda sem você aceitar.'**
  String get proposalsNone;

  /// No description provided for @proposalAi.
  ///
  /// In pt, this message translates to:
  /// **'IA'**
  String get proposalAi;

  /// No description provided for @proposalAiName.
  ///
  /// In pt, this message translates to:
  /// **'IA ({name})'**
  String proposalAiName(String name);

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

  /// No description provided for @proposalTree.
  ///
  /// In pt, this message translates to:
  /// **'Como o livro fica'**
  String get proposalTree;

  /// No description provided for @proposalGone.
  ///
  /// In pt, this message translates to:
  /// **'Sai: {title}'**
  String proposalGone(String title);

  /// No description provided for @proposalFresh.
  ///
  /// In pt, this message translates to:
  /// **'Entra: {title}'**
  String proposalFresh(String title);

  /// No description provided for @proposalSame.
  ///
  /// In pt, this message translates to:
  /// **'{count, plural, =1{1 linha igual} other{{count} linhas iguais}}'**
  String proposalSame(int count);

  /// No description provided for @proposalSafe.
  ///
  /// In pt, this message translates to:
  /// **'Antes de mexer num texto, o computador guarda uma versão dele. O que sai do livro vai para a lixeira.'**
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

  /// No description provided for @proposalMore.
  ///
  /// In pt, this message translates to:
  /// **'Mostrar tudo'**
  String get proposalMore;

  /// No description provided for @proposalLess.
  ///
  /// In pt, this message translates to:
  /// **'Mostrar menos'**
  String get proposalLess;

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
  /// **'Voltar atrás'**
  String get proposalUndo;

  /// No description provided for @proposalAccepted.
  ///
  /// In pt, this message translates to:
  /// **'Aceita. O computador muda o livro na próxima sincronização.'**
  String get proposalAccepted;

  /// No description provided for @proposalRefused.
  ///
  /// In pt, this message translates to:
  /// **'Recusada. Sai daqui na próxima sincronização.'**
  String get proposalRefused;

  /// No description provided for @proposalClosed.
  ///
  /// In pt, this message translates to:
  /// **'À espera: abra este livro no Quill do computador, e ela segue.'**
  String get proposalClosed;

  /// No description provided for @proposalStale.
  ///
  /// In pt, this message translates to:
  /// **'O livro mudou depois desta proposta, e ela não vale mais. Recuse-a, ou peça outra à IA.'**
  String get proposalStale;

  /// No description provided for @proposalTracked.
  ///
  /// In pt, this message translates to:
  /// **'Nada mudou: “{title}” tem alterações por aceitar, ou a Revisão está ligada. Decida essas primeiro.'**
  String proposalTracked(String title);

  /// No description provided for @proposalFailed.
  ///
  /// In pt, this message translates to:
  /// **'Nada mudou: o computador não conseguiu fazer isto sem risco para o texto.'**
  String get proposalFailed;

  /// No description provided for @proposalKindCharacter.
  ///
  /// In pt, this message translates to:
  /// **'Personagem'**
  String get proposalKindCharacter;

  /// No description provided for @proposalKindPlace.
  ///
  /// In pt, this message translates to:
  /// **'Lugar'**
  String get proposalKindPlace;

  /// No description provided for @proposalKindFaction.
  ///
  /// In pt, this message translates to:
  /// **'Facção'**
  String get proposalKindFaction;

  /// No description provided for @proposalKindTerm.
  ///
  /// In pt, this message translates to:
  /// **'Termo'**
  String get proposalKindTerm;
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
