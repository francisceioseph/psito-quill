import 'dart:async';

import 'package:flutter/material.dart';

import '../l10n/gen/app_localizations.dart';
import 'library.dart';
import 'pages/book_page.dart';
import 'pages/capture_sheet.dart';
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
      onHide: widget.sync.rest,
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
    widget.sync.rest();
    super.dispose();
  }

  bool _asking = false;

  /// O link do QR abriu o app: a tela do computador, e a pergunta por cima.
  Future<void> _onLink(String link) async {
    final nav = _navigator.currentState;
    if (nav == null || _asking) return;
    _asking = true;
    try {
      if (link == captureLink) return await _capture(nav);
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

  /// O widget ou o atalho do ícone (D-140): a folha de anotar por cima do que
  /// estiver na tela, para o último livro que recebe o que se escreve aqui.
  Future<void> _capture(NavigatorState nav) async {
    await WidgetsBinding.instance.endOfFrame;
    final top = nav.overlay?.context, library = widget.library;
    if (top == null || !top.mounted) return;
    final entry = library.entry;
    final book = [
      ?entry,
      ...library.books,
    ].where((b) => library.isLinked(nameOf(b.dir))).firstOrNull;
    if (book == null) {
      _messenger.currentState?.showSnackBar(
        SnackBar(content: Text(AppLocalizations.of(top).ideaNoBook)),
      );
      return;
    }
    await captureIdea(
      top,
      library: library,
      dir: book.dir,
      messenger: _messenger.currentState!,
      push: nav.push,
    );
  }

  final _messenger = GlobalKey<ScaffoldMessengerState>();

  @override
  Widget build(BuildContext context) => MaterialApp(
    scaffoldMessengerKey: _messenger,
    navigatorKey: _navigator,
    onGenerateTitle: (context) => AppLocalizations.of(context).appTitle,
    debugShowCheckedModeBanner: false,
    theme: bolsoTheme(Brightness.light),
    darkTheme: bolsoTheme(Brightness.dark),
    localizationsDelegates: AppLocalizations.localizationsDelegates,
    supportedLocales: AppLocalizations.supportedLocales,
    onGenerateRoute: (_) => _shelf(),
    // Direto no livro (D-140): a estante fica por baixo, no voltar.
    onGenerateInitialRoutes: (_) => [
      _shelf(),
      if (widget.library.entry case final b?)
        bookRoute(widget.library, widget.sync, b.dir),
    ],
  );

  Route<void> _shelf() => MaterialPageRoute(
    builder: (_) => LibraryPage(library: widget.library, sync: widget.sync),
  );
}
