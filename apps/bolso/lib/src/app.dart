import 'dart:async';

import 'package:flutter/material.dart';

import '../l10n/gen/app_localizations.dart';
import 'library.dart';
import 'pages/computer_page.dart';
import 'pages/library_page.dart';
import 'phone.dart';
import 'sync.dart';
import 'theme.dart';

class BolsoApp extends StatefulWidget {
  const BolsoApp({
    super.key,
    required this.phone,
    required this.library,
    required this.sync,
  });
  final Phone phone;
  final Library library;
  final PhoneSync sync;

  @override
  State<BolsoApp> createState() => _BolsoAppState();
}

class _BolsoAppState extends State<BolsoApp> {
  final _navigator = GlobalKey<NavigatorState>();
  late final AppLifecycleListener _life;

  @override
  void initState() {
    super.initState();
    _life = AppLifecycleListener(
      onResume: widget.sync.resume,
      onHide: widget.sync.pause,
    );
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      widget.phone
        ..onLink((l) => unawaited(_onLink(l)))
        ..onBackground(widget.sync.syncInBackground);
      widget.sync.resume();
    });
  }

  @override
  void dispose() {
    _life.dispose();
    widget.sync.pause();
    super.dispose();
  }

  bool _asking = false;

  /// O link do QR abriu o app: a tela do computador, e a pergunta por cima.
  Future<void> _onLink(String link) async {
    final nav = _navigator.currentState;
    if (nav == null || _asking) return;
    _asking = true;
    try {
      nav.popUntil((r) => r.isFirst);
      unawaited(nav.push(computerRoute(widget.sync)));
      await WidgetsBinding.instance.endOfFrame;
      // O contexto de dentro do Navigator: o dele não o tem acima.
      final top = nav.overlay?.context;
      if (top != null && top.mounted) await pairWith(top, widget.sync, link);
    } finally {
      _asking = false;
    }
  }

  @override
  Widget build(BuildContext context) => MaterialApp(
    navigatorKey: _navigator,
    onGenerateTitle: (context) => AppLocalizations.of(context).appTitle,
    debugShowCheckedModeBanner: false,
    theme: bolsoTheme(Brightness.light),
    darkTheme: bolsoTheme(Brightness.dark),
    localizationsDelegates: AppLocalizations.localizationsDelegates,
    supportedLocales: AppLocalizations.supportedLocales,
    home: LibraryPage(library: widget.library, sync: widget.sync),
  );
}
