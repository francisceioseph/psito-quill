// De onde o registro de diagnóstico (D-118) ouve: os erros que ninguém pegou e
// o que o motor respondeu. Observer: quem é ouvido não sabe do registro.
import 'dart:async';

import 'package:flutter/foundation.dart';

import '../kit/quill_kit.dart';
import 'diagnostic_log.dart';

/// Os erros sem dono. Sempre ligado (o registro pode ligar no meio da sessão),
/// e sem mudar o que o Flutter já fazia com eles.
void hookErrors() {
  final before = FlutterError.onError;
  FlutterError.onError = (details) {
    diagnostics?.error(details.exception, details.stack);
    before?.call(details);
  };
  final platform = PlatformDispatcher.instance;
  final beforeAsync = platform.onError;
  platform.onError = (error, stack) {
    diagnostics?.error(error, stack);
    return beforeAsync?.call(error, stack) ?? false;
  };
}

/// Só enquanto o registro está ligado: os eventos do motor são muitos (cada
/// tecla), e desligado não passa nenhum por aqui.
class EngineDiagnostics {
  EngineDiagnostics(this._events);
  final Stream<KitEvent> _events;
  StreamSubscription<KitEvent>? _sub;

  void sync() {
    if (diagnostics == null) {
      _sub?.cancel();
      _sub = null;
    } else {
      _sub ??= _events.listen(logKitEvent);
    }
  }
}

/// O evento do motor, sem a mensagem dele (que traz o caminho do arquivo).
@visibleForTesting
void logKitEvent(KitEvent e) {
  final log = diagnostics;
  if (log == null) return;
  if (e is KitReady) return log.engineReady(e.version);
  final event = switch (e) {
    KitFailed() => DiagEvent.engineFailed,
    DocumentOpened() => DiagEvent.opened,
    DocumentActivated() => DiagEvent.activated,
    DocumentClosed() => DiagEvent.closed,
    DocumentOpenFailed() => DiagEvent.openFailed,
    DocumentSaved() => DiagEvent.saved,
    SaveFailed() => DiagEvent.saveFailed,
    CopyExported(ok: false) => DiagEvent.copyFailed,
    FileConverted(ok: false) => DiagEvent.convertFailed,
    Printed(outcome: PrintOutcome.failed) => DiagEvent.printFailed,
    PluginFinished(ok: false) => DiagEvent.pluginFailed,
    _ => null,
  };
  if (event != null) log.event(event);
}
