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
      'Pair with the computer, and the books come by themselves. Or copy the .psitobook folder to the phone and open it here: Quill keeps a copy and does not touch it.';

  @override
  String get bringBook => 'Open a folder on the phone';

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
      'Only this copy is deleted. The book stays on the computer. If it came from there, you can bring it back on the Computer screen.';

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

  @override
  String get computer => 'Computer';

  @override
  String get computerPairTitle => 'Pair with the computer';

  @override
  String get computerPairHow =>
      'On the computer, with the book open in Psito Quill, choose Share, “Take to the phone…”, and point the phone camera at the code. Both must be on the same network.';

  @override
  String get computerPaste => 'Paste the code';

  @override
  String get computerPasteHow =>
      'If the camera only shows the text of the code, copy it and paste it here.';

  @override
  String get computerBadCode => 'That is not a Quill pairing code.';

  @override
  String get computerAsk => 'Pair with this computer?';

  @override
  String get computerAskBody =>
      'Only continue if you have just scanned the code on your own Quill\'s screen.';

  @override
  String get computerAskReplace =>
      'This phone stops syncing with the previous computer. The books already here stay.';

  @override
  String get computerPair => 'Pair';

  @override
  String get computerConnecting => 'Looking for the computer…';

  @override
  String get computerCheck =>
      'Check that the computer shows this number, and accept there:';

  @override
  String computerPaired(String name) {
    return 'Paired with $name';
  }

  @override
  String get computerSyncing => 'Syncing…';

  @override
  String get computerSyncNow => 'Sync now';

  @override
  String get computerNever => 'Has not synced yet';

  @override
  String get computerNothing =>
      'No book was chosen on the computer. Open the book there and choose Share, “Take to the phone…”.';

  @override
  String get computerAuto =>
      'With the app open and both on the same network, the books update by themselves.';

  @override
  String get computerForget => 'Forget the computer';

  @override
  String syncedAt(String hour) {
    return 'Updated at $hour';
  }

  @override
  String syncedOn(String day, String hour) {
    return 'Updated on $day, at $hour';
  }

  @override
  String syncAway(String last) {
    return 'Computer out of reach. $last';
  }

  @override
  String syncArrived(String title) {
    return '$title is on the phone';
  }

  @override
  String syncArrivedMany(String count) {
    return '$count books are on the phone';
  }

  @override
  String get computerBringBack => 'Bring back the removed books';

  @override
  String get computerPasteOther => 'Pair another computer with the code';

  @override
  String get libraryEmptyPaired =>
      'On the computer, open the book in Psito Quill and choose Share, “Take to the phone…”. It arrives here by itself.';

  @override
  String get computerForgetBody =>
      'The books stay here, but no longer update. To go back, pair again.';

  @override
  String get syncUnreachable =>
      'Could not find the computer. Check that Quill is open on it and that both are on the same network.';

  @override
  String get syncImpostor =>
      'What answered is not the paired computer. If you changed computers, pair again.';

  @override
  String get syncRefused =>
      'The computer did not accept this phone. Pair again.';

  @override
  String get syncVersion =>
      'Quill on the computer and on the phone are different versions. Update both.';

  @override
  String get syncBroken =>
      'The connection dropped midway. Nothing was lost; try again.';

  @override
  String get syncChanged =>
      'The book changed while it was coming. Try again in a moment.';

  @override
  String get syncDisk => 'Could not save the book. Check the free space.';
}
