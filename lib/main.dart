import 'dart:async';
import 'dart:io';
import 'dart:ui' show PlatformDispatcher, Size;

import 'package:flutter/material.dart';

import 'src/book/book_places.dart';
import 'src/ai/ai_service.dart';
import 'src/app.dart';
import 'src/bench/bench_runner.dart';
import 'src/diagnostics/diagnostic_hooks.dart';
import 'src/diagnostics/diagnostic_log.dart';
import 'src/document/document_controller.dart';
import 'src/document/recovery.dart';
import 'src/document/workspace.dart';
import 'src/files/app_window.dart';
import 'src/files/file_dialogs.dart';
import 'src/files/lo_lock.dart';
import 'src/files/recent_files.dart';
import 'src/kit/lok/lo_profile.dart';
import 'src/kit/lok/lok_quill_kit.dart';
import 'src/kit/quill_kit.dart';
import 'src/plugins/plugin_manager.dart';
import 'src/plugins/plugin_store.dart';
import 'src/settings/config_dir.dart';
import 'src/settings/settings.dart';
import 'src/sync/phone_service.dart';
import 'src/ui/tokens/themes/themes.dart';

/// `psito-quill [arquivo]`
/// `psito-quill --bench capitulo.docx saida.json` (as medições)
void main(List<String> args) {
  final rssAtStart = ProcessInfo.currentRss;
  WidgetsFlutterBinding.ensureInitialized();

  final bench = args.isNotEmpty && args.first == '--bench';
  final config = quillConfigDir();
  final settings = Settings(
    bench ? null : File('${config.path}/preferencias.json'),
  );
  // As medições são sempre no Claro, para comparar entre máquinas e dias.
  if (bench) settings.useTheme(claro.id);
  final profile = LoProfile.standard()
    ..ensureSettings(
      paperSchemes(builtInThemes, spell: spellMarkColors[settings.spellColor]),
      current: enginePaper(
        resolveTheme(
          settings.themeFamily,
          settings.themeMode,
          PlatformDispatcher.instance.platformBrightness,
        ),
      ).scheme,
      spellUpperCase: !settings.spellIgnoreUpper,
      spellWithDigits: !settings.spellIgnoreDigits,
    );
  // Cópias temporárias de uma sessão que caiu (D-044): têm o texto do livro.
  DocumentController.cleanStaleCopies();
  final kit = LokQuillKit(
    profile: profile,
    tileSlots: tileSlotsFor(_largestDisplay()),
  );
  // O registro de diagnóstico (D-118), só se a pessoa ligou nas Preferências.
  if (!bench) {
    final engine = EngineDiagnostics(kit.events);
    void sync() {
      setDiagnostics(settings.diagnosticLog);
      engine.sync();
    }

    hookErrors();
    sync();
    settings.addListener(sync);
  }
  final doc = DocumentController(kit, deferOpenWork: true);
  // O nome nos comentários (D-088).
  String author() =>
      settings.authorName.isEmpty ? systemUserName() : settings.authorName;
  doc.author = author();
  settings.addListener(() => doc.author = author());
  // As cópias de recuperação (D-073). O --bench não grava nenhuma.
  if (!bench) {
    doc
      ..recovery = RecoveryStore.standard()
      ..autosave = settings.autosave;
    settings.addListener(() => doc.autosave = settings.autosave);
  }
  final recents = RecentFiles(
    File('${config.path}/recentes.json'),
    keep: settings.keepRecents,
  );
  settings.addListener(() => recents.keep = settings.keepRecents);
  // Onde a pessoa parou em cada livro (D-119), com a regra dos recentes.
  final places = bench
      ? null
      : BookPlaces(
          File('${config.path}/lugares.json'),
          keep: settings.keepRecents,
        );
  settings.addListener(() => places?.keep = settings.keepRecents);
  final workspace =
      Workspace(
          doc: doc,
          recents: recents,
          // A janela de salvar é a do plugin (D-096); as outras, a do file_selector.
          dialogs: KitFileDialogs(kit, fallback: const SystemFileDialogs()),
          locks: LockInspector(profileUrl: profile.url),
        )
        ..autoSnapshots = settings.autoSnapshots
        ..places = places;
  settings.addListener(() => workspace.autoSnapshots = settings.autoSnapshots);
  if (!bench) {
    workspace
      ..loadRecoverable()
      ..plugins = PluginManager(
        PluginStore(
          Directory('${config.path}/plugins'),
          File('${config.path}/plugins.json'),
        ),
        workspace,
      );
    // O telefone (D-129): sem a pessoa ligar, nenhuma porta é aberta.
    final phone = workspace.phone = PhoneService(
      Directory('${config.path}/telefone'),
      isBusy: () => doc.busy != null,
    );
    unawaited(phone.resume());
    // A integração com IA (D-155): sem a pessoa ligar, nenhum socket.
    final ai = workspace.ai = AiService(
      File('${config.path}/ia.json'),
      workspace,
    );
    unawaited(ai.resume());
  }
  final scroll = ScrollController();
  final app = GlobalKey<QuillAppState>();

  if (bench) {
    BenchRunner(
      doc: doc,
      scroll: scroll,
      app: app,
      documentPath: File(args[1]).absolute.path,
      outputPath: File(args[2]).absolute.path,
      rssAtStart: rssAtStart,
      workspace: workspace,
    ).run();
  } else {
    final path = args.isEmpty ? null : File(args.first).absolute.path;
    late final void Function(KitEvent) onReady;
    final sub = kit.events.listen((e) => onReady(e));
    onReady = (e) {
      if (e is! KitReady) return;
      sub.cancel();
      // A trava só pode ser julgada com o motor ligado (ele segura o perfil).
      if (path == null) {
        // A tela inicial (D-064) é o editor sem documento.
        // Na tela inicial, o dicionário carrega enquanto se escolhe o
        // capítulo (D-069). O documento em branco não precisa dele.
        // Com cópias de uma queda, a tela inicial, para oferecê-las.
        if (settings.startScreen || workspace.recoverable.isNotEmpty) {
          doc.preloadSpelling();
        } else {
          doc.open('');
        }
      } else {
        workspace.openPath(path);
      }
    };
  }

  doc.start();
  runApp(
    QuillApp(
      key: app,
      workspace: workspace,
      settings: settings,
      window: NativeAppWindow(),
      scrollController: scroll,
    ),
  );
}

/// O maior monitor, em pixels físicos (para dimensionar os ladrilhos).
Size _largestDisplay() {
  var best = Size.zero;
  for (final d in PlatformDispatcher.instance.displays) {
    if (d.size.width * d.size.height > best.width * best.height) best = d.size;
  }
  if (best.isEmpty) {
    for (final v in PlatformDispatcher.instance.views) {
      final s = v.physicalSize;
      if (s.width * s.height > best.width * best.height) best = s;
    }
  }
  return best;
}
