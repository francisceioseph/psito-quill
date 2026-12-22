// ignore: unused_import
import 'package:intl/intl.dart' as intl;

import 'app_localizations.dart';

// ignore_for_file: type=lint

/// The translations for English (`en`).
class AppLocalizationsEn extends AppLocalizations {
  AppLocalizationsEn([String locale = 'en']) : super(locale);

  @override
  String get appTitle => 'Psito Quill';

  @override
  String get libraryTitle => 'Your books';

  @override
  String get libraryEmptyTitle => 'No books here yet';

  @override
  String get libraryEmptyBody =>
      'Copy the .psitobook folder from your computer to the phone and choose it here. Quill keeps a copy and leaves the chosen folder alone.';

  @override
  String get bringBook => 'Bring a book';

  @override
  String get bringing => 'Copying the book…';

  @override
  String bringDone(String title) {
    return '$title is on the phone';
  }

  @override
  String get bringNotABook =>
      'That folder isn\'t a Quill book. Choose the folder that ends in .psitobook.';

  @override
  String get bringFailed =>
      'The book couldn\'t be copied. Check the free space and try again.';

  @override
  String get removeBook => 'Remove from phone';

  @override
  String removeBookTitle(String title) {
    return 'Remove $title from the phone?';
  }

  @override
  String get removeBookBody =>
      'Only this copy is deleted. The book stays on your computer.';

  @override
  String get cancel => 'Cancel';

  @override
  String get moreOptions => 'More options';

  @override
  String get bookUnreadable => 'This book won\'t open. Bring it again.';

  @override
  String get tabManuscript => 'Manuscript';

  @override
  String get tabNotes => 'Notes';

  @override
  String get tabOthers => 'Other';

  @override
  String get continueReading => 'Continue reading';

  @override
  String words(int count) {
    final intl.NumberFormat countNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String countString = countNumberFormat.format(count);

    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$countString words',
      one: '1 word',
    );
    return '$_temp0';
  }

  @override
  String beatsProgress(int done, int total) {
    return '$done of $total beats';
  }

  @override
  String get statusDraft => 'Draft';

  @override
  String get statusRevision => 'Revision';

  @override
  String get statusDone => 'Done';

  @override
  String get drafts => 'Drafts';

  @override
  String get references => 'Reference';

  @override
  String get noChapters => 'The book has no chapters yet.';

  @override
  String get noNotes => 'The book has no notes yet.';

  @override
  String get noOthers => 'The book has no drafts or reference.';

  @override
  String get kindCharacter => 'Characters';

  @override
  String get kindPlace => 'Places';

  @override
  String get kindFaction => 'Factions';

  @override
  String get kindTerm => 'Terms';

  @override
  String get kindTimeline => 'Timeline';

  @override
  String get plan => 'Chapter plan';

  @override
  String get synopsis => 'Synopsis';

  @override
  String get beats => 'Beats';

  @override
  String get noPlan => 'This chapter has no synopsis or beats.';

  @override
  String get beatDone => 'done';

  @override
  String get beatPending => 'to do';

  @override
  String footnote(String number) {
    return 'Note $number';
  }

  @override
  String get textSize => 'Text size';

  @override
  String get smaller => 'Smaller text';

  @override
  String get larger => 'Larger text';

  @override
  String get image => 'Image';

  @override
  String get chapterEmpty => 'This chapter is empty.';

  @override
  String get chapterUnreadable =>
      'This chapter\'s text isn\'t in the copy. Bring the book again.';

  @override
  String get nextChapter => 'Next chapter';

  @override
  String get previousChapter => 'Previous chapter';

  @override
  String get endOfBook => 'End of the manuscript';

  @override
  String aliases(String names) {
    return 'Also: $names';
  }

  @override
  String get linkGone => 'What this link points to isn\'t in the book.';
}
