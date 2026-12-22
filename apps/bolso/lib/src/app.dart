import 'package:flutter/material.dart';

import '../l10n/gen/app_localizations.dart';
import 'library.dart';
import 'pages/library_page.dart';
import 'theme.dart';

class BolsoApp extends StatelessWidget {
  const BolsoApp({super.key, required this.library});
  final Library library;

  @override
  Widget build(BuildContext context) => MaterialApp(
    onGenerateTitle: (context) => AppLocalizations.of(context).appTitle,
    debugShowCheckedModeBanner: false,
    theme: bolsoTheme(Brightness.light),
    darkTheme: bolsoTheme(Brightness.dark),
    localizationsDelegates: AppLocalizations.localizationsDelegates,
    supportedLocales: AppLocalizations.supportedLocales,
    home: LibraryPage(library: library),
  );
}
