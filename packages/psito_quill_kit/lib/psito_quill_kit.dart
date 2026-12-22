/// O lado Dart do plugin nativo: uma casca fina sobre a API C.
///
/// Não interpreta nada: devolve os eventos crus (tipo e texto). Quem dá
/// sentido a eles é o `LokQuillKit` do app, que implementa a porta
/// `QuillKit`.
library;

import 'dart:async';
import 'dart:ffi';

import 'package:ffi/ffi.dart';

import 'src/quill_kit_bindings.g.dart';

export 'src/quill_kit_bindings.g.dart'
    show
        PqkEvent,
        LibreOfficeKitCallbackType,
        LibreOfficeKitExtTextInputType,
        LibreOfficeKitKeyEventType,
        LibreOfficeKitMouseEventType,
        LibreOfficeKitSetGraphicSelectionType;

/// Um evento do kit: os do LOK (tipo < 10000) e os do plugin ([PqkEvent]).
typedef _EventFn = Void Function(Int32 type, Pointer<Char> payload);

class RawKitEvent {
  const RawKitEvent(this.type, this.payload);
  final int type;
  final String payload;

  @override
  String toString() => 'RawKitEvent($type, $payload)';
}

/// Latência tecla → ladrilho pronto, medida no nativo.
class KeyLatency {
  const KeyLatency(this.samples, this.p50, this.p95, this.max);
  final int samples;
  final Duration p50, p95, max;
}

class NativeQuillKit {
  NativeQuillKit._(this._b);

  /// A biblioteca do plugin já está carregada pelo runner; abrir pelo nome
  /// devolve a mesma.
  factory NativeQuillKit.open() => NativeQuillKit._(
    QuillKitBindings(DynamicLibrary.open('libpsito_quill_kit_plugin.so')),
  );

  final QuillKitBindings _b;

  NativeCallable<_EventFn>? _callback;
  final _events = StreamController<RawKitEvent>.broadcast(sync: true);

  Stream<RawKitEvent> get events => _events.stream;

  /// Liga o motor. O fim chega como [PqkEvent.PQK_EVENT_READY] ou
  /// [PqkEvent.PQK_EVENT_INIT_FAILED].
  void init({
    required String installPath,
    required String profileUrl,
    required int tileSlots,
  }) {
    if (_callback != null) return;
    // listener: o nativo chama de qualquer thread; o Dart recebe na dele.
    final cb = NativeCallable<_EventFn>.listener(_onEvent);
    _callback = cb;
    using((arena) {
      _b.pqk_init(
        installPath.toNativeUtf8(allocator: arena).cast(),
        profileUrl.toNativeUtf8(allocator: arena).cast(),
        tileSlots,
        cb.nativeFunction,
      );
    });
  }

  void _onEvent(int type, Pointer<Char> payload) {
    final text = payload == nullptr ? '' : payload.cast<Utf8>().toDartString();
    _b.pqk_free_string(payload);
    _events.add(RawKitEvent(type, text));
  }

  void shutdown() {
    _b.pqk_shutdown();
    _callback?.close();
    _callback = null;
  }

  int get tileSlots => _b.pqk_tile_slots();
  int get tileSize => _b.pqk_tile_size();
  int textureId(int slot) => _b.pqk_tile_texture_id(slot);

  void open(String path) => _withString(path, _b.pqk_open);
  void activate(int id) => _b.pqk_activate(id);
  void close() => _b.pqk_close();
  void closeDocument(int id) => _b.pqk_close_document(id);

  void setViewport(int scaleMilli, int x, int y, int w, int h) =>
      _b.pqk_set_viewport(scaleMilli, x, y, w, h);

  void repaintAll() => _b.pqk_repaint_all();

  /// O papel escuro (D-074): 0xRRGGBB.
  void setPaperInvert(bool on, int paper, int ink, int srcPaper) =>
      _b.pqk_set_paper_invert(on, paper, ink, srcPaper);

  void setAccessibility(bool on) => _b.pqk_set_accessibility(on);
  void setAuthor(String name) =>
      using((a) => _b.pqk_set_author(name.toNativeUtf8(allocator: a).cast()));

  /// Os sons da máquina de escrever (D-095): `PQK_SOUND_KEY` a `_BELL`, com
  /// os sons gravados lidos de [samplesDir].
  void soundSet(bool enabled, double volume, String samplesDir) => using(
    (a) => _b.pqk_sound_set(
      enabled,
      volume,
      samplesDir.toNativeUtf8(allocator: a).cast(),
    ),
  );
  void soundPlay(int kind) => _b.pqk_sound_play(kind);

  void printPdf(String path, String title) => using(
    (a) => _b.pqk_print_pdf(
      path.toNativeUtf8(allocator: a).cast(),
      title.toNativeUtf8(allocator: a).cast(),
    ),
  );

  /// A janela de salvar (D-096). [filters] é "rótulo\textensão\n...".
  void pickSave(
    String title,
    String folder,
    String name,
    String filters,
    String accept,
    String cancel,
  ) => using(
    (a) => _b.pqk_pick_save(
      title.toNativeUtf8(allocator: a).cast(),
      folder.toNativeUtf8(allocator: a).cast(),
      name.toNativeUtf8(allocator: a).cast(),
      filters.toNativeUtf8(allocator: a).cast(),
      accept.toNativeUtf8(allocator: a).cast(),
      cancel.toNativeUtf8(allocator: a).cast(),
    ),
  );

  void convert(
    int id,
    String source,
    String target,
    String format, {
    String options = '',
    int flags = 0,
  }) => using(
    (a) => _b.pqk_convert(
      id,
      source.toNativeUtf8(allocator: a).cast(),
      target.toNativeUtf8(allocator: a).cast(),
      format.toNativeUtf8(allocator: a).cast(),
      options.toNativeUtf8(allocator: a).cast(),
      flags,
    ),
  );

  /// O [convert] com um comando antes de salvar (a troca no livro, D-120).
  void convertWith(
    int id,
    String source,
    String target,
    String format, {
    required String command,
    required String args,
  }) => using(
    (a) => _b.pqk_convert_with(
      id,
      source.toNativeUtf8(allocator: a).cast(),
      target.toNativeUtf8(allocator: a).cast(),
      format.toNativeUtf8(allocator: a).cast(),
      command.toNativeUtf8(allocator: a).cast(),
      args.toNativeUtf8(allocator: a).cast(),
    ),
  );

  void preloadSpelling(String path) => using(
    (a) => _b.pqk_preload_spelling(path.toNativeUtf8(allocator: a).cast()),
  );

  void postKey(int type, int charCode, int keyCode) =>
      _b.pqk_post_key(type, charCode, keyCode);

  void postMouse(
    int type,
    int x,
    int y,
    int count,
    int buttons,
    int modifier,
  ) => _b.pqk_post_mouse(type, x, y, count, buttons, modifier);

  void uno(String command, [String args = '']) => using((arena) {
    _b.pqk_uno(
      command.toNativeUtf8(allocator: arena).cast(),
      args.toNativeUtf8(allocator: arena).cast(),
    );
  });

  void saveAs(String path, String format, [String options = '']) =>
      using((arena) {
        _b.pqk_save_as(
          path.toNativeUtf8(allocator: arena).cast(),
          format.toNativeUtf8(allocator: arena).cast(),
          options.toNativeUtf8(allocator: arena).cast(),
        );
      });

  void commandValues(String command) =>
      _withString(command, _b.pqk_command_values);

  void luaRun(
    String source,
    String chunkName, {
    required int memoryLimit,
    required int instructionLimit,
  }) => using((arena) {
    _b.pqk_lua_run(
      source.toNativeUtf8(allocator: arena).cast(),
      chunkName.toNativeUtf8(allocator: arena).cast(),
      memoryLimit,
      instructionLimit,
    );
  });

  /// Entrada composta: [type] é um [LibreOfficeKitExtTextInputType].
  void extTextInput(int type, String text) => using((arena) {
    _b.pqk_ext_text_input(type, text.toNativeUtf8(allocator: arena).cast());
  });

  /// Responde com [PqkEvent.PQK_EVENT_TEXT_SELECTION].
  void textSelection(String mime) => _withString(mime, _b.pqk_text_selection);

  /// A área do sistema (D-099): a seleção vai a ela, e o plugin é o dono.
  void clipboardCopy() => _b.pqk_clipboard_copy();

  /// Lê a área; a resposta é um `PQK_EVENT_CLIPBOARD_READ`. false: o kit
  /// não está ligado, e não haverá resposta.
  bool clipboardRead({required bool rich}) => _b.pqk_clipboard_read(rich);

  /// Só os testes: [data] na área com outro dono.
  void debugClipboardOffer(String mime, String data) => using((arena) {
    _b.pqk_debug_clipboard_offer(
      mime.toNativeUtf8(allocator: arena).cast(),
      data.toNativeUtf8(allocator: arena).cast(),
    );
  });

  void paste(String mime, String data) => using((arena) {
    _b.pqk_paste(
      mime.toNativeUtf8(allocator: arena).cast(),
      data.toNativeUtf8(allocator: arena).cast(),
    );
  });

  void setGraphicSelection(int type, int x, int y) =>
      _b.pqk_set_graphic_selection(type, x, y);

  void trimMemory(int target) => _b.pqk_trim_memory(target);

  void setWindowTitle(String title) =>
      _withString(title, _b.pqk_set_window_title);

  void setFullscreen(bool on) => _b.pqk_set_fullscreen(on ? 1 : 0);

  int get residentBytes => _b.pqk_resident_bytes();

  /// As classes de cada fonte pelo fontconfig (1 mono, 2 com serifa, 4 sem
  /// serifa, 0 não instalada). Síncrona e sem a thread do kit: não toca no
  /// LibreOffice. Uma chamada para a lista toda.
  List<int> fontClasses(List<String> families) => using((arena) {
    final out = _b.pqk_font_classes(
      families.join('\n').toNativeUtf8(allocator: arena).cast(),
    );
    final text = out == nullptr ? '' : out.cast<Utf8>().toDartString();
    _b.pqk_free_string(out);
    final parts = text.isEmpty ? const <String>[] : text.split('\n');
    return [
      for (var i = 0; i < families.length; i++)
        i < parts.length ? int.tryParse(parts[i]) ?? 0 : 0,
    ];
  });

  KeyLatency keyLatency() => using((arena) {
    final p50 = arena<Int64>(), p95 = arena<Int64>(), max = arena<Int64>();
    final n = _b.pqk_key_latency(p50, p95, max);
    return KeyLatency(
      n,
      Duration(microseconds: p50.value),
      Duration(microseconds: p95.value),
      Duration(microseconds: max.value),
    );
  });

  void resetKeyLatency() => _b.pqk_reset_key_latency();

  /// Luminância média dos ladrilhos em uso (0–255), ou -1.
  double debugTilesLuma() => _b.pqk_debug_tiles_luma();

  /// Para os testes (C1): as vagas pintadas, uma por linha,
  /// "vaga,coluna,linha,escalaMilli,tinta", com a tinta contada contra
  /// [paper] (0xRRGGBB).
  String debugTiles(int paper, int tolerance) {
    final out = _b.pqk_debug_tiles(paper, tolerance);
    if (out == nullptr) return '';
    final text = out.cast<Utf8>().toDartString();
    _b.pqk_free_string(out);
    return text;
  }

  void _withString(String s, void Function(Pointer<Char>) fn) =>
      using((arena) => fn(s.toNativeUtf8(allocator: arena).cast()));
}
