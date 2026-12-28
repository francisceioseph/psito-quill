// Onde está o que se escreveu num texto (D-137): só aqui ou a caminho. Já no
// computador é o normal, e o normal não se diz (D-139).
import '../../l10n/gen/app_localizations.dart';
import '../pending.dart';

String? docStateText(AppLocalizations l10n, DocState s) => switch (s) {
  DocState.here => l10n.docHere,
  DocState.going => l10n.docGoing,
  DocState.there => null,
};
