import 'dart:async';
import 'dart:ui' show AppExitResponse;

import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';

import '../l10n/gen/app_localizations.dart';
import 'diagnostics/diagnostic_log.dart';
import 'document/document_controller.dart';
import 'document/workspace.dart';
import 'files/app_window.dart';
import 'settings/settings.dart';
import 'ui/pages/editor_page.dart';
import 'ui/atoms/bevel_scrollbar.dart';
import 'ui/templates/ui_zoom.dart';
import 'ui/tokens/themes/themes.dart';
import 'ui/tokens/tokens.dart';

class QuillApp extends StatefulWidget {
  const QuillApp({
    super.key,
    required this.workspace,
    required this.settings,
    this.window,
    this.scrollController,
    this.showMemory = true,
    this.locale,
  });

  final Workspace workspace;
  final Settings settings;
  final AppWindow? window;
  final ScrollController? scrollController;
  final bool showMemory;

  /// null: o do sistema.
  final Locale? locale;

  @override
  State<QuillApp> createState() => QuillAppState();
}

class QuillAppState extends State<QuillApp> with WidgetsBindingObserver {
  late final AppLifecycleListener _lifecycle;

  DocumentController get doc => widget.workspace.doc;

  /// O tema da interface; no modo zen, a família do papel escolhido para ele
  /// (a janela inteira fica da cor do papel). O brilho do sistema é lido na
  /// hora: nada dele é guardado.
  QuillTokens get theme {
    final s = widget.settings;
    final t = resolveTheme(
      s.zen ? s.zenFamily : s.themeFamily,
      s.themeMode,
      WidgetsBinding.instance.platformDispatcher.platformBrightness,
    );
    // Acessibilidade (D-067): os botões maiores e sem animação.
    return t.copyWith(
      density: s.comfortable ? QuillDensity.comfortable : null,
      motion: s.reduceMotion ? QuillMotion.none : null,
    );
  }

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _applyPaper();
    doc.pasteKeepsFormat = widget.settings.pasteKeepsFormat;
    doc.tabIndents = widget.settings.tabIndents;
    widget.settings.addListener(_onSettings);
    // Fechar a janela: pergunta se há alterações e fecha o documento no motor
    // (tira a trava .~lock).
    _lifecycle = AppLifecycleListener(
      onExitRequested: () async {
        if (!await widget.workspace.requestExit()) {
          return AppExitResponse.cancel;
        }
        diagnostics?.end();
        return AppExitResponse.exit;
      },
      // A janela perdeu o foco: a pessoa pode copiar outra coisa em outro
      // programa, e a troca do colar leria a área nova (M3, o defeito 2).
      onInactive: doc.dismissPasteChoice,
      // A janela voltou: outro programa pode ter mudado o arquivo (D-152).
      onResume: () => unawaited(widget.workspace.outside.check()),
    );
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _lifecycle.dispose();
    widget.settings.removeListener(_onSettings);
    super.dispose();
  }

  Object? _paper;

  /// O papel segue o tema: o esquema (e, num tema escuro, a inversão,
  /// D-074). O controlador manda o esquema a cada aba que vem para a tela.
  void _applyPaper() {
    final p = enginePaper(theme);
    _paper = p;
    doc.setPaperScheme(p.scheme, invert: p.invert);
  }

  void _onSettings() {
    doc.pasteKeepsFormat = widget.settings.pasteKeepsFormat;
    doc.tabIndents = widget.settings.tabIndents;
    _retheme();
  }

  /// O sistema trocou entre claro e escuro (Observer): só interessa a quem
  /// escolheu segui-lo.
  @override
  void didChangePlatformBrightness() {
    if (widget.settings.themeMode == QuillThemeMode.sistema) _retheme();
  }

  /// Redesenha e, só se o papel mudou, o manda ao motor.
  void _retheme() {
    setState(() {});
    if (enginePaper(theme) != _paper) _applyPaper();
  }

  /// Fixa o tema (e o papel). O bench usa.
  void setTheme(QuillTokens t) => widget.settings.useTheme(t.id);

  @override
  Widget build(BuildContext context) => MaterialApp(
    scrollBehavior: const QuillScrollBehavior(),
    debugShowCheckedModeBanner: false,
    locale: widget.locale,
    onGenerateTitle: (context) => AppLocalizations.of(context).appTitle,
    theme: theme.toThemeData(),
    // O tamanho da interface (o do texto do sistema vezes a preferência)
    // vira um zoom da interface inteira, e reduzir movimento (D-067).
    builder: (context, child) {
      final mq = MediaQuery.of(context);
      final s = widget.settings;
      final zoom = s.uiScale * mq.textScaler.scale(100) / 100;
      return MediaQuery(
        data: mq.copyWith(
          textScaler: TextScaler.noScaling,
          disableAnimations: mq.disableAnimations || s.reduceMotion,
        ),
        child: UiZoom(zoom: zoom, child: child!),
      );
    },
    localizationsDelegates: const [
      AppLocalizations.delegate,
      GlobalMaterialLocalizations.delegate,
      GlobalWidgetsLocalizations.delegate,
      GlobalCupertinoLocalizations.delegate,
    ],
    supportedLocales: AppLocalizations.supportedLocales,
    home: Scaffold(
      body: EditorPage(
        workspace: widget.workspace,
        settings: widget.settings,
        window: widget.window,
        scrollController: widget.scrollController,
        showMemory: widget.showMemory,
      ),
    ),
  );
}
