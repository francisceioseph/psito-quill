// ignore: unused_import
import 'package:intl/intl.dart' as intl;

import 'app_localizations.dart';

// ignore_for_file: type=lint

/// The translations for Portuguese (`pt`).
class AppLocalizationsPt extends AppLocalizations {
  AppLocalizationsPt([String locale = 'pt']) : super(locale);

  @override
  String get appTitle => 'Psito Quill';

  @override
  String get libraryTitle => 'Seus livros';

  @override
  String get libraryEmptyTitle => 'Nenhum livro aqui ainda';

  @override
  String get libraryEmptyBody =>
      'Pareie com o computador, e os livros vêm sozinhos. Ou copie a pasta .psitobook para o telefone e abra-a aqui: o Quill guarda uma cópia e não mexe nela.';

  @override
  String get bringBook => 'Abrir uma pasta do telefone';

  @override
  String get bringing => 'Copiando o livro…';

  @override
  String bringDone(String title) {
    return '$title está no telefone';
  }

  @override
  String get bringNotABook =>
      'Essa pasta não é um livro do Quill. Escolha a pasta que termina em .psitobook.';

  @override
  String get bringFailed =>
      'Não foi possível copiar o livro. Confira o espaço livre e tente de novo.';

  @override
  String get removeBook => 'Tirar do telefone';

  @override
  String removeBookTitle(String title) {
    return 'Tirar $title do telefone?';
  }

  @override
  String get removeBookBody =>
      'Só esta cópia é apagada. O livro continua no computador. Se ele veio de lá, dá para trazê-lo de volta na tela Computador.';

  @override
  String get cancel => 'Cancelar';

  @override
  String get moreOptions => 'Mais opções';

  @override
  String get bookUnreadable => 'Este livro não abre. Traga-o de novo.';

  @override
  String get tabNotes => 'Notas';

  @override
  String words(int count) {
    final intl.NumberFormat countNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String countString = countNumberFormat.format(count);

    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$countString palavras',
      one: '1 palavra',
      zero: 'Sem texto',
    );
    return '$_temp0';
  }

  @override
  String beatsProgress(int done, int total) {
    return '$done de $total batidas';
  }

  @override
  String get statusDraft => 'Rascunho';

  @override
  String get statusRevision => 'Revisão';

  @override
  String get statusDone => 'Pronto';

  @override
  String get drafts => 'Rascunhos';

  @override
  String get references => 'Referência';

  @override
  String get noChapters => 'O livro ainda não tem capítulos.';

  @override
  String get noNotes => 'O livro ainda não tem notas.';

  @override
  String get kindCharacter => 'Personagens';

  @override
  String get kindPlace => 'Lugares';

  @override
  String get kindFaction => 'Facções';

  @override
  String get kindTerm => 'Termos';

  @override
  String get kindTimeline => 'Linha do tempo';

  @override
  String get plan => 'Plano do capítulo';

  @override
  String get synopsis => 'Sinopse';

  @override
  String get beats => 'Batidas';

  @override
  String get noPlan => 'Este capítulo não tem sinopse nem batidas.';

  @override
  String get beatDone => 'feita';

  @override
  String get beatPending => 'por fazer';

  @override
  String footnote(String number) {
    return 'Nota $number';
  }

  @override
  String get textSize => 'Letra e escrita';

  @override
  String get smaller => 'Diminuir o texto';

  @override
  String get larger => 'Aumentar o texto';

  @override
  String get image => 'Imagem';

  @override
  String get chapterEmpty => 'Este capítulo está vazio.';

  @override
  String get chapterUnreadable =>
      'O texto deste capítulo não está na cópia. Traga o livro de novo.';

  @override
  String get nextChapter => 'Próximo capítulo';

  @override
  String get previousChapter => 'Capítulo anterior';

  @override
  String get endOfBook => 'Fim do manuscrito';

  @override
  String aliases(String names) {
    return 'Também: $names';
  }

  @override
  String get linkGone => 'O destino desta ligação não está no livro.';

  @override
  String get computer => 'Computador';

  @override
  String get computerPairTitle => 'Parear com o computador';

  @override
  String get computerPairHow =>
      'No computador, com o livro aberto no Psito Quill, escolha Compartilhar, “Levar para o telefone…”, e leia o código que aparece. Os dois precisam estar na mesma rede.';

  @override
  String get computerPaste => 'Colar o código';

  @override
  String get computerScan => 'Ler o código QR';

  @override
  String get computerScanOther => 'Parear outro computador';

  @override
  String get computerScanAim => 'Aponte para o código na tela do computador.';

  @override
  String get computerScanWrong =>
      'Esse código não é do Quill. No computador, escolha Compartilhar, “Levar para o telefone…”.';

  @override
  String get computerScanDenied =>
      'Sem acesso à câmera. Dê a permissão nas configurações do Android, leia o código com a câmera do telefone ou cole-o aqui.';

  @override
  String get computerScanFailed =>
      'Não foi possível usar a câmera. Leia o código com a câmera do telefone ou cole-o aqui.';

  @override
  String get computerPasteHow =>
      'Se não der para usar a câmera, copie o texto do código e cole aqui.';

  @override
  String get computerBadCode => 'Isso não é um código de parear do Quill.';

  @override
  String get computerAsk => 'Parear com este computador?';

  @override
  String get computerAskBody =>
      'Só continue se você acabou de ler o código na tela do seu Quill.';

  @override
  String get computerAskReplace =>
      'Este telefone deixa de se acertar com o computador de antes. Os livros que já estão aqui continuam.';

  @override
  String get computerPair => 'Parear';

  @override
  String get computerConnecting => 'Procurando o computador…';

  @override
  String get computerCheck =>
      'Confira se o computador mostra este número e aceite lá:';

  @override
  String computerPaired(String name) {
    return 'Pareado com $name';
  }

  @override
  String get computerSyncing => 'Sincronizando…';

  @override
  String get computerSyncNow => 'Sincronizar agora';

  @override
  String get computerNever => 'Ainda não sincronizou';

  @override
  String get computerNothing =>
      'Nenhum livro foi escolhido no computador. Abra o livro lá e escolha Compartilhar, “Levar para o telefone…”.';

  @override
  String get computerAuto =>
      'Com o app aberto e os dois na mesma rede, os livros se atualizam sozinhos.';

  @override
  String get computerForget => 'Esquecer o computador';

  @override
  String syncedAt(String hour) {
    return 'Atualizado às $hour';
  }

  @override
  String syncedOn(String day, String hour) {
    return 'Atualizado em $day, às $hour';
  }

  @override
  String syncAway(String last) {
    return 'Computador fora de alcance. $last';
  }

  @override
  String syncArrived(String title) {
    return '$title chegou ao telefone';
  }

  @override
  String syncArrivedMany(String count) {
    return '$count livros chegaram ao telefone';
  }

  @override
  String get computerBringBack => 'Trazer de volta os livros tirados';

  @override
  String get computerPasteOther => 'Parear outro computador pelo código';

  @override
  String get libraryEmptyPaired =>
      'No computador, abra o livro no Psito Quill e escolha Compartilhar, “Levar para o telefone…”. Ele chega aqui sozinho.';

  @override
  String get computerForgetBody =>
      'Os livros continuam aqui, mas não se atualizam mais. Para voltar, pareie de novo.';

  @override
  String get syncUnreachable =>
      'Não achei o computador. Confira se o Quill está aberto nele e se os dois estão na mesma rede.';

  @override
  String get syncImpostor =>
      'Quem respondeu não é o computador pareado. Se você trocou de computador, pareie de novo.';

  @override
  String get syncRefused =>
      'O computador não aceitou este telefone. Pareie de novo.';

  @override
  String get syncVersion =>
      'O Quill do computador e o do telefone são de versões diferentes. Atualize os dois.';

  @override
  String get syncBroken =>
      'A conexão caiu no meio. Nada foi perdido; tente de novo.';

  @override
  String get syncChanged =>
      'O livro mudou enquanto vinha. Tente de novo em um instante.';

  @override
  String get syncDisk =>
      'Não foi possível gravar o livro. Confira o espaço livre.';

  @override
  String get write => 'Escrever';

  @override
  String get writeAppend => 'Novo parágrafo no fim';

  @override
  String get writeTapHint => 'Toque para escrever aqui';

  @override
  String get writeEmpty => 'Parágrafo vazio';

  @override
  String get writeLocked =>
      'Este parágrafo só se muda no computador: tem uma nota, um link, uma lista, uma imagem ou uma tabela.';

  @override
  String get writeTracked =>
      'Este texto tem sugestões por rever. Decida-as na Revisão, aqui ou no computador, e sincronize para escrever.';

  @override
  String get writeBold => 'Negrito';

  @override
  String get writeItalic => 'Itálico';

  @override
  String get writeUndo => 'Desfazer';

  @override
  String get writeRedo => 'Refazer';

  @override
  String get writeBody => 'Texto';

  @override
  String writeHeading(int level) {
    return 'Título $level';
  }

  @override
  String get writeScene => 'Separador de cena';

  @override
  String get writeHideKeyboard => 'Fechar o teclado';

  @override
  String get writeDisk =>
      'Não foi possível guardar o que você escreveu. Libere espaço no telefone antes de sair daqui.';

  @override
  String get writeDiscard => 'Desistir das mudanças';

  @override
  String get writeDiscardTitle => 'Desistir do que você escreveu aqui?';

  @override
  String get writeDiscardBody =>
      'O texto volta a ser o que veio do computador. O que você escreveu e ainda não foi para lá se perde.';

  @override
  String get beatNew => 'Nova batida';

  @override
  String get beatDo => 'Marcar como feita';

  @override
  String get beatUndo => 'Marcar como por fazer';

  @override
  String get beatRemove => 'Apagar a batida';

  @override
  String get beatMove => 'Mudar de lugar';

  @override
  String get draftNew => 'Novo rascunho';

  @override
  String get draftTitle => 'Título';

  @override
  String get draftCreate => 'Criar';

  @override
  String get draftFresh => 'Escrito aqui, ainda não foi para o computador';

  @override
  String lostBanner(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count mudanças não entraram no livro',
      one: 'Uma mudança não entrou no livro',
    );
    return '$_temp0';
  }

  @override
  String get lostTitle => 'Não entrou no livro';

  @override
  String get lostBody =>
      'Estas mudanças não couberam no livro do computador. Ficou o que estava lá, e o que você escreveu está aqui para copiar.';

  @override
  String get lostSynopsis => 'a sinopse';

  @override
  String get lostBeat => 'uma batida';

  @override
  String get lostText =>
      'o texto; a sua versão inteira está nos instantâneos do capítulo, no computador';

  @override
  String get lostDeleted =>
      'foi apagado no computador; o texto de um capítulo fica nos rascunhos de lá';

  @override
  String get lostDismiss => 'Já vi, limpar a lista';

  @override
  String get copy => 'Copiar';

  @override
  String pendingHere(String last) {
    return 'Há mudanças para mandar ao computador. $last';
  }

  @override
  String get removeBookUnsent =>
      'Há mudanças feitas aqui que ainda não foram para o computador. Elas se perdem.';

  @override
  String get syncBusy =>
      'O computador não pôde juntar as mudanças agora. O que você escreveu continua guardado aqui, e vai na próxima vez.';

  @override
  String get computerBackground => 'Sincronizar com o app fechado';

  @override
  String get computerBackgroundNote =>
      'De tempos em tempos, só no Wi-Fi e com a bateria boa. Quem escolhe a hora é o Android.';

  @override
  String get lookBook => 'Fonte do livro';

  @override
  String get lookReading => 'Fonte de leitura';

  @override
  String fontAbsent(String name) {
    return 'A fonte $name não está no computador. Aqui aparece uma parecida.';
  }

  @override
  String fontForbidden(String name) {
    return 'A fonte $name não permite cópia. Aqui aparece uma parecida.';
  }

  @override
  String fontNotYet(String name) {
    return 'A fonte $name ainda não veio do computador. Por ora, aparece uma parecida.';
  }

  @override
  String get alignBook => 'Alinhar como no livro';

  @override
  String get alignBookNote =>
      'Um texto justificado abre buracos entre as palavras numa tela estreita.';

  @override
  String get smartMarks => 'Pontuação de livro';

  @override
  String get smartMarksNote =>
      'Ao escrever, “aspas” curvas, -- vira travessão e ... vira reticências. Desfazer volta ao que você digitou.';

  @override
  String get docHere => 'Guardado no telefone';

  @override
  String get docGoing => 'Indo para o computador…';

  @override
  String get docThere => 'Tudo no computador';

  @override
  String get writeDash => 'Travessão';

  @override
  String get styleTextBody => 'Corpo do texto';

  @override
  String get styleTitle => 'Título do livro';

  @override
  String get styleSubtitle => 'Subtítulo';

  @override
  String get styleQuote => 'Citação';

  @override
  String get styleStrongQuote => 'Citação forte';

  @override
  String get styleStandard => 'Padrão';

  @override
  String get styleNoSpacing => 'Sem espaço';

  @override
  String get continueIn => 'Continuar em';

  @override
  String get tabBook => 'Livro';

  @override
  String get find => 'Buscar';

  @override
  String get findInBook => 'Buscar no livro';

  @override
  String get findHint => 'Capítulos, notas e batidas';

  @override
  String get findClear => 'Limpar a busca';

  @override
  String findCount(int count) {
    final intl.NumberFormat countNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String countString = countNumberFormat.format(count);

    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$countString resultados',
      one: '1 resultado',
      zero: 'Nada encontrado',
    );
    return '$_temp0';
  }

  @override
  String findMany(int shown, int total) {
    final intl.NumberFormat shownNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String shownString = shownNumberFormat.format(shown);
    final intl.NumberFormat totalNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String totalString = totalNumberFormat.format(total);

    return 'Os primeiros $shownString de $totalString resultados';
  }

  @override
  String get findInTitle => 'no título';

  @override
  String get ideaNew => 'Anotar uma ideia';

  @override
  String get ideaDraft => 'Rascunho';

  @override
  String get ideaNote => 'Nota';

  @override
  String get ideaBeat => 'Batida';

  @override
  String ideaBeatHow(String title) {
    return 'Entra no plano de $title.';
  }

  @override
  String get ideaKeep => 'Guardar';

  @override
  String get ideaOpen => 'Abrir';

  @override
  String get ideaInDrafts => 'Guardada nos rascunhos';

  @override
  String get ideaInNotes => 'Guardada nas notas';

  @override
  String ideaInBeats(String title) {
    return 'Guardada nas batidas de $title';
  }

  @override
  String get ideaNoBook => 'Para anotar, traga um livro do computador pareado.';

  @override
  String colorLabel(String name) {
    return 'Rótulo $name';
  }

  @override
  String get colorRed => 'vermelho';

  @override
  String get colorOrange => 'laranja';

  @override
  String get colorGreen => 'verde';

  @override
  String get colorBlue => 'azul';

  @override
  String get colorPurple => 'roxo';

  @override
  String wordsToday(int count) {
    final intl.NumberFormat countNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String countString = countNumberFormat.format(count);

    return '$countString hoje';
  }

  @override
  String wordsTodayOf(int count, int goal) {
    final intl.NumberFormat countNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String countString = countNumberFormat.format(count);
    final intl.NumberFormat goalNumberFormat = intl.NumberFormat.decimalPattern(
      localeName,
    );
    final String goalString = goalNumberFormat.format(goal);

    return '$countString de $goalString hoje';
  }

  @override
  String wordsNow(int count) {
    final intl.NumberFormat countNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String countString = countNumberFormat.format(count);

    return '$countString agora';
  }

  @override
  String get focusMode => 'Foco no parágrafo';

  @override
  String get focusModeNote => 'Ao escrever, os outros parágrafos se apagam.';

  @override
  String get lostComment =>
      'um comentário que não achou mais o lugar dele no texto';

  @override
  String commentCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count comentários',
      one: '1 comentário',
    );
    return '$_temp0';
  }

  @override
  String get commentsOldComputer =>
      'Para responder daqui, abra a versão nova do Quill no computador.';

  @override
  String get commentResolve => 'Resolver';

  @override
  String get commentReopen => 'Reabrir';

  @override
  String get commentResolved => 'Resolvido';

  @override
  String get commentReply => 'Responder';

  @override
  String get commentDelete => 'Apagar a resposta';

  @override
  String get commentYou => 'Você';

  @override
  String get commentWaiting => 'vai na próxima sincronização';

  @override
  String whenToday(String hour) {
    return 'hoje, $hour';
  }

  @override
  String whenYesterday(String hour) {
    return 'ontem, $hour';
  }

  @override
  String get versions => 'Versões';

  @override
  String versionsOf(String title) {
    return 'Versões de $title';
  }

  @override
  String get versionsNone =>
      'O computador ainda não guardou nenhuma versão deste texto.';

  @override
  String get versionAuto => 'Guardada sozinha';

  @override
  String get versionGone =>
      'O computador não tem mais essa versão, ou ela não se lê.';

  @override
  String get versionRetry => 'Tentar de novo';

  @override
  String get versionSame => 'Esta versão é igual ao texto de agora.';

  @override
  String versionFolded(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count parágrafos iguais',
      one: '1 parágrafo igual',
    );
    return '$_temp0';
  }

  @override
  String get versionLegendBack => 'O que volta';

  @override
  String get versionLegendGone => 'O que sai';

  @override
  String get versionRestore => 'Voltar a esta versão';

  @override
  String get versionRestoreAsk => 'Voltar a esta versão?';

  @override
  String get versionRestoreHow =>
      'O computador troca o texto e guarda o de agora entre as versões.';

  @override
  String get versionRestoreYes => 'Voltar';

  @override
  String get versionRestored => 'O texto voltou. O de antes está nas versões.';

  @override
  String get versionBusy =>
      'O computador não pôde trocar o texto agora, e nada mudou. Tente de novo daqui a pouco.';

  @override
  String get selectionCut => 'Cortar';

  @override
  String get selectionCopy => 'Copiar';

  @override
  String get selectionDelete => 'Apagar';

  @override
  String get selectWord => 'Selecionar';

  @override
  String get selectionRemoved => 'Apagado';

  @override
  String get selectionLocked =>
      'Este trecho tem um parágrafo que só se muda no computador: uma nota, um link, uma lista, uma imagem, uma tabela ou um comentário. Você ainda pode copiá-lo.';

  @override
  String get writeFormat => 'Formatar';

  @override
  String get writeInsert => 'Inserir';

  @override
  String get formatUnderline => 'Sublinhado';

  @override
  String get formatStrike => 'Riscado';

  @override
  String get formatLeft => 'Alinhar à esquerda';

  @override
  String get formatCenter => 'Centralizar';

  @override
  String get formatRight => 'Alinhar à direita';

  @override
  String get formatJustify => 'Justificar';

  @override
  String get formatJustifyNote =>
      'O livro fica justificado. Para ver assim no telefone, ligue “Alinhar como no livro” no tamanho do texto.';

  @override
  String get formatLocked =>
      'Aqui só há parágrafos que se mudam no computador.';

  @override
  String get sceneNew => 'Nova cena';

  @override
  String get sceneNewNote => 'Põe o separador depois deste parágrafo';

  @override
  String get chapterSplit => 'Dividir o capítulo aqui';

  @override
  String get chapterSplitNote => 'Do cursor em diante, vira outro capítulo';

  @override
  String get chapterNewAfter => 'Novo capítulo depois deste';

  @override
  String get chapterNewAfterNote => 'Vazio, pronto para escrever';

  @override
  String get chapterNew => 'Novo capítulo';

  @override
  String get chapterRename => 'Mudar o título';

  @override
  String get chapterRenameDo => 'Mudar';

  @override
  String get chapterSplitDo => 'Dividir';

  @override
  String chapterSplitDone(String title) {
    return 'O resto agora está em “$title”.';
  }

  @override
  String get chapterSplitNothing =>
      'Precisa haver texto antes e depois do cursor para dividir.';

  @override
  String get open => 'Abrir';

  @override
  String get lostNewTitle => 'o título novo; ele também mudou no computador';

  @override
  String get bookMenu => 'Estante, computador e letra';

  @override
  String get statusEmpty => 'Vazio';

  @override
  String get noText => 'Ainda sem texto.';

  @override
  String get looseText => 'Fora do manuscrito.';

  @override
  String get close => 'Fechar';

  @override
  String get writeQuotes => 'Aspas';

  @override
  String get writeStyleShort => 'Estilo';

  @override
  String get ideaFresh => 'Nova ideia';

  @override
  String get ideaHint => 'Escreva. A primeira linha vira o título.';

  @override
  String get comments => 'Comentários';

  @override
  String get synopsisHint => 'O que acontece neste capítulo?';

  @override
  String get review => 'Revisão';

  @override
  String reviewLeft(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count para rever',
      one: '1 para rever',
    );
    return '$_temp0';
  }

  @override
  String reviewButton(int count) {
    return 'Revisão: $count para rever';
  }

  @override
  String get reviewNone => 'Este texto não tem nada por rever.';

  @override
  String reviewOf(int at, int count) {
    return '$at de $count';
  }

  @override
  String get reviewSeeList => 'Ver a lista';

  @override
  String get reviewBefore => 'Anterior';

  @override
  String get reviewNext => 'Próxima';

  @override
  String get reviewClean => 'Ver como fica';

  @override
  String get reviewCleanTitle => 'Como fica';

  @override
  String get reviewMarks => 'Mostrar as marcas';

  @override
  String get reviewInsert => 'Inserção';

  @override
  String get reviewDelete => 'Exclusão';

  @override
  String get reviewSwap => 'Troca';

  @override
  String get reviewMove => 'Texto movido';

  @override
  String get reviewFormat => 'Formatação';

  @override
  String get reviewOther => 'Alteração';

  @override
  String get reviewComment => 'Comentário';

  @override
  String get reviewLineBreak => 'Uma quebra de parágrafo';

  @override
  String reviewLot(String name) {
    return 'Lote “$name”';
  }

  @override
  String reviewLotCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count sugestões',
      one: '1 sugestão',
    );
    return '$_temp0';
  }

  @override
  String get reviewAccept => 'Aceitar';

  @override
  String get reviewReject => 'Rejeitar';

  @override
  String get reviewEdit => 'Editar antes de aceitar';

  @override
  String get reviewAcceptThis => 'Aceitar assim';

  @override
  String get reviewAccepted => 'Aceita';

  @override
  String get reviewAcceptedEdited => 'Aceita com a sua mudança';

  @override
  String get reviewRejected => 'Rejeitada';

  @override
  String get reviewLotAccepted => 'Lote aceito';

  @override
  String get reviewLotRejected => 'Lote rejeitado';

  @override
  String get reviewOldComputer =>
      'Para decidir daqui, abra a versão nova do Quill no computador.';

  @override
  String get reviewUndoLate => 'Essa decisão já foi para o computador.';

  @override
  String get reviewListTitle => 'O que falta rever';

  @override
  String reviewAll(int count) {
    return 'Tudo $count';
  }

  @override
  String reviewSuggestions(int count) {
    return 'Sugestões $count';
  }

  @override
  String reviewComments(int count) {
    return 'Comentários $count';
  }

  @override
  String get reviewResolvedOnes => 'Resolvidos';

  @override
  String reviewGoes(String text) {
    return 'Sai: $text';
  }

  @override
  String get reviewDone => 'Capítulo revisto';

  @override
  String get reviewDoneNote => 'Texto revisto';

  @override
  String reviewSumYes(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count aceitas',
      one: '1 aceita',
    );
    return '$_temp0';
  }

  @override
  String reviewSumNo(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count rejeitadas',
      one: '1 rejeitada',
    );
    return '$_temp0';
  }

  @override
  String reviewSumResolved(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count comentários resolvidos',
      one: '1 comentário resolvido',
    );
    return '$_temp0';
  }

  @override
  String reviewSumRemoved(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count comentários apagados',
      one: '1 comentário apagado',
    );
    return '$_temp0';
  }

  @override
  String reviewGoesNext(String sum) {
    return '$sum. Vão para o computador na próxima sincronização.';
  }

  @override
  String get reviewNothingLeft => 'Nada mais por rever aqui.';

  @override
  String reviewNextChapter(String title, int count) {
    return '$title · $count';
  }

  @override
  String get reviewRead => 'Ler';

  @override
  String get commentDo => 'Comentar';

  @override
  String get commentNew => 'Novo comentário';

  @override
  String get commentHint => 'O que você quer lembrar?';

  @override
  String get commentReplyHint => 'Sua resposta';

  @override
  String get commentEdit => 'Editar o comentário';

  @override
  String get commentRemove => 'Apagar o comentário';

  @override
  String get commentSave => 'Guardar';

  @override
  String get commentResolvedDone => 'Resolvido';

  @override
  String get commentRemoved => 'Apagado';

  @override
  String get commentReopened => 'Reaberto';

  @override
  String get lostReview => 'uma sugestão que não se pôde aplicar no computador';

  @override
  String get proposals => 'Propostas da IA';

  @override
  String proposalsLeft(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count propostas da IA',
      one: '1 proposta da IA',
    );
    return '$_temp0';
  }

  @override
  String proposalsGoing(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count respostas à espera do computador',
      one: '1 resposta à espera do computador',
    );
    return '$_temp0';
  }

  @override
  String get proposalsAbout => 'O que a IA quer mudar no livro';

  @override
  String get proposalsNone =>
      'Nenhuma proposta por enquanto. Quando a IA propuser uma mudança no livro, ela aparece aqui, e nada muda sem você aceitar.';

  @override
  String get proposalAi => 'IA';

  @override
  String proposalAiName(String name) {
    return 'IA ($name)';
  }

  @override
  String get proposalStructure => 'Reorganizar o livro';

  @override
  String proposalBeats(String title) {
    return 'Batidas para “$title”';
  }

  @override
  String get proposalBeatsBare => 'Batidas para um capítulo';

  @override
  String get proposalNoteNew => 'Nova ficha';

  @override
  String get proposalNoteMore => 'Completar uma ficha';

  @override
  String proposalCreate(String title) {
    return 'Cria “$title”, um capítulo vazio';
  }

  @override
  String proposalCreateBeats(String title, int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count batidas',
      one: '1 batida',
    );
    return 'Cria “$title”, um capítulo vazio com $_temp0';
  }

  @override
  String proposalSplit(String title, String fresh, String opening) {
    return 'Parte “$title” em dois: “$fresh” começa em “$opening”';
  }

  @override
  String proposalMerge(String gone, String title) {
    return 'Junta “$gone” no fim de “$title”';
  }

  @override
  String proposalDraft(String title) {
    return 'Manda “$title” para os rascunhos';
  }

  @override
  String get proposalTree => 'Como o livro fica';

  @override
  String proposalGone(String title) {
    return 'Sai: $title';
  }

  @override
  String proposalFresh(String title) {
    return 'Entra: $title';
  }

  @override
  String proposalSame(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count linhas iguais',
      one: '1 linha igual',
    );
    return '$_temp0';
  }

  @override
  String get proposalSafe =>
      'Antes de mexer num texto, o computador guarda uma versão dele. O que sai do livro vai para a lixeira.';

  @override
  String get proposalBeatsReplace => 'No lugar das de agora:';

  @override
  String get proposalBeatsAdd => 'No fim das que já há:';

  @override
  String proposalAliases(String names) {
    return 'Apelidos: $names';
  }

  @override
  String get proposalMore => 'Mostrar tudo';

  @override
  String get proposalLess => 'Mostrar menos';

  @override
  String get proposalAccept => 'Aceitar';

  @override
  String get proposalRefuse => 'Recusar';

  @override
  String get proposalUndo => 'Voltar atrás';

  @override
  String get proposalAccepted =>
      'Aceita. O computador muda o livro na próxima sincronização.';

  @override
  String get proposalRefused => 'Recusada. Sai daqui na próxima sincronização.';

  @override
  String get proposalClosed =>
      'À espera: abra este livro no Quill do computador, e ela segue.';

  @override
  String get proposalStale =>
      'O livro mudou depois desta proposta, e ela não vale mais. Recuse-a, ou peça outra à IA.';

  @override
  String proposalTracked(String title) {
    return 'Nada mudou: “$title” tem alterações por aceitar, ou a Revisão está ligada. Decida essas primeiro.';
  }

  @override
  String get proposalFailed =>
      'Nada mudou: o computador não conseguiu fazer isto sem risco para o texto.';

  @override
  String get proposalKindCharacter => 'Personagem';

  @override
  String get proposalKindPlace => 'Lugar';

  @override
  String get proposalKindFaction => 'Facção';

  @override
  String get proposalKindTerm => 'Termo';
}
