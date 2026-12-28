// Uma data como se fala dela: hoje, ontem, ou o dia.
import 'package:flutter/material.dart' show DateUtils;
import 'package:intl/intl.dart';

import '../../l10n/gen/app_localizations.dart';

String whenText(AppLocalizations l10n, DateTime d, {DateTime? now}) {
  final today = now ?? DateTime.now(), hour = DateFormat.Hm(l10n.localeName);
  if (DateUtils.isSameDay(d, today)) return l10n.whenToday(hour.format(d));
  if (DateUtils.isSameDay(
    d,
    DateTime(today.year, today.month, today.day - 1),
  )) {
    return l10n.whenYesterday(hour.format(d));
  }
  return (d.year == today.year
          ? DateFormat.MMMMd(l10n.localeName)
          : DateFormat.yMMMMd(l10n.localeName))
      .format(d);
}
