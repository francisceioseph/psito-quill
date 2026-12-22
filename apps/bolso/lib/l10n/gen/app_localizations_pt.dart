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
      'Copie a pasta .psitobook do computador para o telefone e escolha-a aqui. O Quill guarda uma cópia e não mexe na pasta escolhida.';

  @override
  String get bringBook => 'Trazer um livro';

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
      'Só esta cópia é apagada. O livro continua no computador.';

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
  String get textSize => 'Tamanho do texto';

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
}
