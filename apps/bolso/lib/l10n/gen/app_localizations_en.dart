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
  String get tabNotes => 'Notes';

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
      'This text has suggestions to review. Decide on them in Review, here or on the computer, and sync to write.';

  @override
  String get writeBold => 'Bold';

  @override
  String get writeItalic => 'Italic';

  @override
  String get writeUndo => 'Undo';

  @override
  String get writeRedo => 'Redo';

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
      'These changes did not fit in the book on the computer. It kept what it had, and what you wrote is here to copy.';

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
  String get docThere => 'Everything is on the computer';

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

  @override
  String get continueIn => 'Continue in';

  @override
  String get tabBook => 'Book';

  @override
  String get find => 'Search';

  @override
  String get findInBook => 'Search the book';

  @override
  String get findHint => 'Chapters, notes and beats';

  @override
  String get findClear => 'Clear the search';

  @override
  String findCount(int count) {
    final intl.NumberFormat countNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String countString = countNumberFormat.format(count);

    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$countString results',
      one: '1 result',
      zero: 'Nothing found',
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

    return 'The first $shownString of $totalString results';
  }

  @override
  String get findInTitle => 'in the title';

  @override
  String get ideaNew => 'Jot down an idea';

  @override
  String get ideaDraft => 'Draft';

  @override
  String get ideaNote => 'Note';

  @override
  String get ideaBeat => 'Beat';

  @override
  String ideaBeatHow(String title) {
    return 'It goes to the plan of $title.';
  }

  @override
  String get ideaKeep => 'Save';

  @override
  String get ideaOpen => 'Open';

  @override
  String get ideaInDrafts => 'Saved to the drafts';

  @override
  String get ideaInNotes => 'Saved to the notes';

  @override
  String ideaInBeats(String title) {
    return 'Saved to the beats of $title';
  }

  @override
  String get ideaNoBook =>
      'To jot down ideas, bring a book from the paired computer.';

  @override
  String colorLabel(String name) {
    return '$name label';
  }

  @override
  String get colorRed => 'red';

  @override
  String get colorOrange => 'orange';

  @override
  String get colorGreen => 'green';

  @override
  String get colorBlue => 'blue';

  @override
  String get colorPurple => 'purple';

  @override
  String wordsToday(int count) {
    final intl.NumberFormat countNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String countString = countNumberFormat.format(count);

    return '$countString today';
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

    return '$countString of $goalString today';
  }

  @override
  String wordsNow(int count) {
    final intl.NumberFormat countNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String countString = countNumberFormat.format(count);

    return '$countString now';
  }

  @override
  String get focusMode => 'Focus on the paragraph';

  @override
  String get focusModeNote => 'While you write, the other paragraphs fade.';

  @override
  String get lostComment => 'a comment that no longer has a place in the text';

  @override
  String commentCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count comments',
      one: '1 comment',
    );
    return '$_temp0';
  }

  @override
  String get commentsOldComputer =>
      'To reply from here, open the new version of Quill on the computer.';

  @override
  String get commentResolve => 'Resolve';

  @override
  String get commentReopen => 'Reopen';

  @override
  String get commentResolved => 'Resolved';

  @override
  String get commentReply => 'Reply';

  @override
  String get commentDelete => 'Delete the reply';

  @override
  String get commentYou => 'You';

  @override
  String get commentWaiting => 'goes with the next sync';

  @override
  String whenToday(String hour) {
    return 'today, $hour';
  }

  @override
  String whenYesterday(String hour) {
    return 'yesterday, $hour';
  }

  @override
  String get versions => 'Versions';

  @override
  String versionsOf(String title) {
    return 'Versions of $title';
  }

  @override
  String get versionsNone =>
      'The computer has not saved any version of this text yet.';

  @override
  String get versionAuto => 'Saved automatically';

  @override
  String get versionGone =>
      'The computer no longer has that version, or it cannot be read.';

  @override
  String get versionRetry => 'Try again';

  @override
  String get versionSame => 'This version is the same as the current text.';

  @override
  String versionFolded(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count unchanged paragraphs',
      one: '1 unchanged paragraph',
    );
    return '$_temp0';
  }

  @override
  String get versionLegendBack => 'What comes back';

  @override
  String get versionLegendGone => 'What goes away';

  @override
  String get versionRestore => 'Restore this version';

  @override
  String get versionRestoreAsk => 'Restore this version?';

  @override
  String get versionRestoreHow =>
      'The computer replaces the text and keeps the current one among the versions.';

  @override
  String get versionRestoreYes => 'Restore';

  @override
  String get versionRestored =>
      'The text is back. The previous one is in the versions.';

  @override
  String get versionBusy =>
      'The computer could not replace the text now, and nothing changed. Try again in a moment.';

  @override
  String get selectionCut => 'Cut';

  @override
  String get selectionCopy => 'Copy';

  @override
  String get selectionDelete => 'Delete';

  @override
  String get selectWord => 'Select';

  @override
  String get selectionRemoved => 'Deleted';

  @override
  String get selectionLocked =>
      'Part of this can only be changed on the computer: a footnote, a link, a list, an image, a table or a comment. You can still copy it.';

  @override
  String get writeFormat => 'Format';

  @override
  String get writeInsert => 'Insert';

  @override
  String get formatUnderline => 'Underline';

  @override
  String get formatStrike => 'Strikethrough';

  @override
  String get formatLeft => 'Align left';

  @override
  String get formatCenter => 'Center';

  @override
  String get formatRight => 'Align right';

  @override
  String get formatJustify => 'Justify';

  @override
  String get formatJustifyNote =>
      'The book is justified. To see it here, turn on “Align as in the book” in the text size panel.';

  @override
  String get formatLocked =>
      'These paragraphs can only be changed on the computer.';

  @override
  String get sceneNew => 'New scene';

  @override
  String get sceneNewNote => 'Adds the separator after this paragraph';

  @override
  String get chapterSplit => 'Split the chapter here';

  @override
  String get chapterSplitNote => 'From the cursor on becomes another chapter';

  @override
  String get chapterNewAfter => 'New chapter after this one';

  @override
  String get chapterNewAfterNote => 'Empty, ready to write';

  @override
  String get chapterNew => 'New chapter';

  @override
  String get chapterRename => 'Change the title';

  @override
  String get chapterRenameDo => 'Change';

  @override
  String get chapterSplitDo => 'Split';

  @override
  String chapterSplitDone(String title) {
    return 'The rest is now in “$title”.';
  }

  @override
  String get chapterSplitNothing =>
      'There must be text before and after the cursor to split.';

  @override
  String get open => 'Open';

  @override
  String get lostNewTitle => 'the new title; it also changed on the computer';

  @override
  String get bookMenu => 'Shelf, computer and text';

  @override
  String get statusEmpty => 'Empty';

  @override
  String get noText => 'No text yet.';

  @override
  String get looseText => 'Outside the manuscript.';

  @override
  String get close => 'Close';

  @override
  String get writeQuotes => 'Quotation marks';

  @override
  String get writeStyleShort => 'Style';

  @override
  String get ideaFresh => 'New idea';

  @override
  String get ideaHint => 'Write. The first line becomes the title.';

  @override
  String get comments => 'Comments';

  @override
  String get synopsisHint => 'What happens in this chapter?';

  @override
  String get review => 'Review';

  @override
  String reviewLeft(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count to review',
      one: '1 to review',
    );
    return '$_temp0';
  }

  @override
  String reviewButton(int count) {
    return 'Review: $count to review';
  }

  @override
  String get reviewNone => 'This text has nothing to review.';

  @override
  String reviewOf(int at, int count) {
    return '$at of $count';
  }

  @override
  String get reviewSeeList => 'See the list';

  @override
  String get reviewBefore => 'Previous';

  @override
  String get reviewNext => 'Next';

  @override
  String get reviewClean => 'See the result';

  @override
  String get reviewCleanTitle => 'The result';

  @override
  String get reviewMarks => 'Show the marks';

  @override
  String get reviewInsert => 'Insertion';

  @override
  String get reviewDelete => 'Deletion';

  @override
  String get reviewSwap => 'Replacement';

  @override
  String get reviewMove => 'Moved text';

  @override
  String get reviewFormat => 'Formatting';

  @override
  String get reviewOther => 'Change';

  @override
  String get reviewComment => 'Comment';

  @override
  String get reviewLineBreak => 'A paragraph break';

  @override
  String reviewLot(String name) {
    return 'Batch “$name”';
  }

  @override
  String reviewLotCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count suggestions',
      one: '1 suggestion',
    );
    return '$_temp0';
  }

  @override
  String get reviewAccept => 'Accept';

  @override
  String get reviewReject => 'Reject';

  @override
  String get reviewEdit => 'Edit before accepting';

  @override
  String get reviewAcceptThis => 'Accept this';

  @override
  String get reviewAccepted => 'Accepted';

  @override
  String get reviewAcceptedEdited => 'Accepted with your change';

  @override
  String get reviewRejected => 'Rejected';

  @override
  String get reviewLotAccepted => 'Batch accepted';

  @override
  String get reviewLotRejected => 'Batch rejected';

  @override
  String get reviewOldComputer =>
      'To decide from here, open the new version of Quill on the computer.';

  @override
  String get reviewUndoLate =>
      'That decision has already gone to the computer.';

  @override
  String get reviewListTitle => 'Left to review';

  @override
  String reviewAll(int count) {
    return 'All $count';
  }

  @override
  String reviewSuggestions(int count) {
    return 'Suggestions $count';
  }

  @override
  String reviewComments(int count) {
    return 'Comments $count';
  }

  @override
  String get reviewResolvedOnes => 'Resolved';

  @override
  String reviewGoes(String text) {
    return 'Out: $text';
  }

  @override
  String get reviewDone => 'Chapter reviewed';

  @override
  String get reviewDoneNote => 'Text reviewed';

  @override
  String reviewSumYes(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count accepted',
      one: '1 accepted',
    );
    return '$_temp0';
  }

  @override
  String reviewSumNo(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count rejected',
      one: '1 rejected',
    );
    return '$_temp0';
  }

  @override
  String reviewSumResolved(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count comments resolved',
      one: '1 comment resolved',
    );
    return '$_temp0';
  }

  @override
  String reviewSumRemoved(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count comments deleted',
      one: '1 comment deleted',
    );
    return '$_temp0';
  }

  @override
  String reviewGoesNext(String sum) {
    return '$sum. They go to the computer with the next sync.';
  }

  @override
  String get reviewNothingLeft => 'Nothing left to review here.';

  @override
  String reviewNextChapter(String title, int count) {
    return '$title · $count';
  }

  @override
  String get reviewRead => 'Read';

  @override
  String get commentDo => 'Comment';

  @override
  String get commentNew => 'New comment';

  @override
  String get commentHint => 'What do you want to remember?';

  @override
  String get commentReplyHint => 'Your reply';

  @override
  String get commentEdit => 'Edit the comment';

  @override
  String get commentRemove => 'Delete the comment';

  @override
  String get commentSave => 'Save';

  @override
  String get commentResolvedDone => 'Resolved';

  @override
  String get commentRemoved => 'Deleted';

  @override
  String get commentReopened => 'Reopened';

  @override
  String get lostReview =>
      'a suggestion that could not be applied on the computer';

  @override
  String get proposals => 'AI proposals';

  @override
  String proposalsLeft(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count AI proposals',
      one: '1 AI proposal',
    );
    return '$_temp0';
  }

  @override
  String proposalsGoing(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count answers waiting for the computer',
      one: '1 answer waiting for the computer',
    );
    return '$_temp0';
  }

  @override
  String get proposalsAbout => 'What the AI wants to change in the book';

  @override
  String get proposalsNone =>
      'No proposals for now. When the AI proposes a change to the book, it shows up here, and nothing changes unless you accept it.';

  @override
  String get proposalAi => 'AI';

  @override
  String proposalAiName(String name) {
    return 'AI ($name)';
  }

  @override
  String get proposalStructure => 'Reorganize the book';

  @override
  String proposalBeats(String title) {
    return 'Beats for “$title”';
  }

  @override
  String get proposalBeatsBare => 'Beats for a chapter';

  @override
  String get proposalNoteNew => 'New note card';

  @override
  String get proposalNoteMore => 'Add to a note card';

  @override
  String proposalCreate(String title) {
    return 'Creates “$title”, an empty chapter';
  }

  @override
  String proposalCreateBeats(String title, int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count beats',
      one: '1 beat',
    );
    return 'Creates “$title”, an empty chapter with $_temp0';
  }

  @override
  String proposalSplit(String title, String fresh, String opening) {
    return 'Splits “$title” in two: “$fresh” starts at “$opening”';
  }

  @override
  String proposalMerge(String gone, String title) {
    return 'Joins “$gone” to the end of “$title”';
  }

  @override
  String proposalDraft(String title) {
    return 'Sends “$title” to the drafts';
  }

  @override
  String get proposalTree => 'How the book ends up';

  @override
  String proposalGone(String title) {
    return 'Goes: $title';
  }

  @override
  String proposalFresh(String title) {
    return 'Comes in: $title';
  }

  @override
  String proposalSame(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count unchanged lines',
      one: '1 unchanged line',
    );
    return '$_temp0';
  }

  @override
  String get proposalSafe =>
      'Before touching a text, the computer keeps a version of it. What leaves the book goes to the trash.';

  @override
  String get proposalBeatsReplace => 'In place of the current ones:';

  @override
  String get proposalBeatsAdd => 'After the ones already there:';

  @override
  String proposalAliases(String names) {
    return 'Aliases: $names';
  }

  @override
  String get proposalMore => 'Show all';

  @override
  String get proposalLess => 'Show less';

  @override
  String get proposalAccept => 'Accept';

  @override
  String get proposalRefuse => 'Decline';

  @override
  String get proposalUndo => 'Take it back';

  @override
  String get proposalAccepted =>
      'Accepted. The computer changes the book at the next sync.';

  @override
  String get proposalRefused =>
      'Declined. It leaves this list at the next sync.';

  @override
  String get proposalClosed =>
      'Waiting: open this book in Quill on the computer, and it goes ahead.';

  @override
  String get proposalStale =>
      'The book changed after this proposal, and it no longer applies. Decline it, or ask the AI for another.';

  @override
  String proposalTracked(String title) {
    return 'Nothing changed: “$title” has changes to accept, or Review is on. Decide those first.';
  }

  @override
  String get proposalFailed =>
      'Nothing changed: the computer could not do this without risk to the text.';

  @override
  String get proposalKindCharacter => 'Character';

  @override
  String get proposalKindPlace => 'Place';

  @override
  String get proposalKindFaction => 'Faction';

  @override
  String get proposalKindTerm => 'Term';
}
