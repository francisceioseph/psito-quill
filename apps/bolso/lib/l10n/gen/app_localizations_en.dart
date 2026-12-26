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
      zero: 'No text',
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
  String get textSize => 'Type and writing';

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
      'On the computer, with the book open in Psito Quill, choose Share, “Take to the phone…”, and scan the code that appears. Both must be on the same network.';

  @override
  String get computerPaste => 'Paste the code';

  @override
  String get computerScan => 'Scan the QR code';

  @override
  String get computerScanOther => 'Pair another computer';

  @override
  String get computerScanAim => 'Point at the code on the computer screen.';

  @override
  String get computerScanWrong =>
      'That code is not from Quill. On the computer, choose Share, “Take to the phone…”.';

  @override
  String get computerScanDenied =>
      'No access to the camera. Allow it in the Android settings, scan the code with the phone camera, or paste it here.';

  @override
  String get computerScanFailed =>
      'The camera could not be used. Scan the code with the phone camera, or paste it here.';

  @override
  String get computerPasteHow =>
      'If you cannot use the camera, copy the text of the code and paste it here.';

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

  @override
  String get write => 'Write';

  @override
  String get writeAppend => 'New paragraph at the end';

  @override
  String get writeTapHint => 'Tap to write here';

  @override
  String get writeEmpty => 'Empty paragraph';

  @override
  String get writeLocked =>
      'This paragraph can only be changed on the computer: it has a footnote, a link, a list, an image or a table.';

  @override
  String get writeTracked =>
      'This text has tracked changes to accept. Accept or reject them on the computer to write here.';

  @override
  String get writeBold => 'Bold';

  @override
  String get writeItalic => 'Italic';

  @override
  String get writeUndo => 'Undo';

  @override
  String get writeRedo => 'Redo';

  @override
  String get writeStyle => 'Paragraph style';

  @override
  String get writeBody => 'Text';

  @override
  String writeHeading(int level) {
    return 'Heading $level';
  }

  @override
  String get writeScene => 'Scene break';

  @override
  String get writeHideKeyboard => 'Close the keyboard';

  @override
  String get writeDisk =>
      'Could not save what you wrote. Free some space on the phone before leaving.';

  @override
  String get writeDiscard => 'Discard changes';

  @override
  String get writeDiscardTitle => 'Discard what you wrote here?';

  @override
  String get writeDiscardBody =>
      'The text goes back to what came from the computer. What you wrote and has not been sent is lost.';

  @override
  String get beatNew => 'New beat';

  @override
  String get beatDo => 'Mark as done';

  @override
  String get beatUndo => 'Mark as pending';

  @override
  String get beatRemove => 'Delete the beat';

  @override
  String get beatMove => 'Move';

  @override
  String get draftNew => 'New draft';

  @override
  String get draftTitle => 'Title';

  @override
  String get draftCreate => 'Create';

  @override
  String get draftFresh => 'Written here, not on the computer yet';

  @override
  String lostBanner(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count changes were left out of the book',
      one: 'One change was left out of the book',
    );
    return '$_temp0';
  }

  @override
  String get lostTitle => 'Left out of the book';

  @override
  String get lostBody =>
      'This changed here and on the computer. What was there stayed, and what you wrote is here to copy.';

  @override
  String get lostSynopsis => 'the synopsis';

  @override
  String get lostBeat => 'a beat';

  @override
  String get lostText =>
      'the text; your whole version is in the chapter\'s snapshots, on the computer';

  @override
  String get lostDeleted =>
      'was deleted on the computer; a chapter\'s text stays in the drafts there';

  @override
  String get lostDismiss => 'Got it, clear the list';

  @override
  String get copy => 'Copy';

  @override
  String pendingHere(String last) {
    return 'There are changes to send to the computer. $last';
  }

  @override
  String get removeBookUnsent =>
      'Some changes made here have not reached the computer. They will be lost.';

  @override
  String get syncBusy =>
      'The computer could not merge the changes now. What you wrote is still saved here and will go next time.';

  @override
  String get computerBackground => 'Sync with the app closed';

  @override
  String get computerBackgroundNote =>
      'From time to time, only on Wi-Fi and with enough battery. Android picks the moment.';

  @override
  String get lookBook => 'Book font';

  @override
  String get lookReading => 'Reading font';

  @override
  String fontAbsent(String name) {
    return 'The font $name is not on the computer. A similar one is shown here.';
  }

  @override
  String fontForbidden(String name) {
    return 'The font $name does not allow copying. A similar one is shown here.';
  }

  @override
  String fontNotYet(String name) {
    return 'The font $name has not come from the computer yet. A similar one is shown for now.';
  }

  @override
  String get alignBook => 'Align as in the book';

  @override
  String get alignBookNote =>
      'Justified text opens gaps between words on a narrow screen.';

  @override
  String get smartMarks => 'Book punctuation';

  @override
  String get smartMarksNote =>
      'As you write, “quotes” curl, -- becomes a dash and ... becomes an ellipsis. Undo goes back to what you typed.';

  @override
  String get docHere => 'Saved on the phone';

  @override
  String get docGoing => 'On its way to the computer…';

  @override
  String get writeDash => 'Dash';

  @override
  String get styleTextBody => 'Body text';

  @override
  String get styleTitle => 'Book title';

  @override
  String get styleSubtitle => 'Subtitle';

  @override
  String get styleQuote => 'Quote';

  @override
  String get styleStrongQuote => 'Strong quote';

  @override
  String get styleStandard => 'Default';

  @override
  String get styleNoSpacing => 'No spacing';
}
