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
  String get tabManuscript => 'Manuscrito';

  @override
  String get tabNotes => 'Notas';

  @override
  String get tabOthers => 'Outros';

  @override
  String get continueReading => 'Continuar lendo';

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
  String get noOthers => 'O livro não tem rascunhos nem referência.';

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
      'Este texto tem alterações por aceitar na Revisão. Aceite-as ou rejeite-as no computador para escrever aqui.';

  @override
  String get writeBold => 'Negrito';

  @override
  String get writeItalic => 'Itálico';

  @override
  String get writeUndo => 'Desfazer';

  @override
  String get writeRedo => 'Refazer';

  @override
  String get writeStyle => 'Estilo do parágrafo';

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
      'Isto mudou aqui e no computador. Ficou o que estava lá, e o que você escreveu está aqui para copiar.';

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
}
