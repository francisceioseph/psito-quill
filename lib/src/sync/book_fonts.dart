// As fontes que um livro usa, para o telefone (D-136): lê os capítulos, acha
// cada família no fontconfig do sistema (por FFI, a mesma biblioteca que o
// motor usa) e só cita os arquivos que se deixam incorporar.
import 'dart:ffi';
import 'dart:io';
import 'dart:isolate';

import 'package:ffi/ffi.dart';
import 'package:psito_quill_book/chapter_text.dart';
import 'package:psito_quill_sync/fonts.dart';
import 'package:psito_quill_sync/manifest.dart';

/// Um arquivo de fonte instalado, com o peso (80 é o normal, 200 o negrito)
/// e a inclinação.
typedef InstalledFont = ({String path, int weight, bool slanted});

/// O que se sabe de um documento já lido.
typedef _Seen = ({int size, DateTime at, List<String> fonts});

class BookFonts {
  BookFonts({this.installed = installedFonts});

  /// Os arquivos da família, sem trocar por outra parecida.
  final List<InstalledFont> Function(String family) installed;

  final _seen = <String, _Seen>{};
  final _files = <String, String>{};

  File? file(String hash) => switch (_files[hash]) {
    final String p => File(p),
    _ => null,
  };

  /// As famílias do livro da pasta [dir], num isolate.
  Future<List<BookFont>> of(String dir) async {
    final (seen, fonts, files) = await _run(dir, Map.of(_seen), installed);
    _seen
      ..removeWhere((k, _) => k.startsWith('$dir/'))
      ..addAll(seen);
    _files.addAll(files);
    return fonts;
  }

  /// Estático, para o isolate não levar o objeto junto.
  static Future<(Map<String, _Seen>, List<BookFont>, Map<String, String>)> _run(
    String dir,
    Map<String, _Seen> known,
    List<InstalledFont> Function(String) installed,
  ) => Isolate.run(() {
    final seen = <String, _Seen>{};
    for (final p in bookPaths(dir)) {
      if (!p.endsWith('.odt')) continue;
      final path = '$dir/$p', s = FileStat.statSync(path);
      final before = known[path];
      seen[path] =
          before != null && before.size == s.size && before.at == s.modified
          ? before
          : (
              size: s.size,
              at: s.modified,
              fonts: [...?readChapterText(path)?.fonts],
            );
    }
    final files = <String, String>{};
    final families = {for (final s in seen.values) ...s.fonts};
    return (
      seen,
      [
        for (final f in families.take(BookFont.maxFamilies))
          _describe(f, installed(f), files),
      ],
      files,
    );
  });

  static BookFont _describe(
    String family,
    List<InstalledFont> found,
    Map<String, String> files,
  ) {
    if (found.isEmpty) return BookFont(family, gap: FontGap.absent);
    final out = <FontFile>[];
    var viewOnly = false;
    for (final path in _fourOf(found)) {
      final f = File(path);
      if (!f.existsSync() || f.lengthSync() > BookFont.maxFile) continue;
      final bytes = f.readAsBytesSync();
      switch (fontRight(bytes)) {
        case null || FontRight.none:
          continue;
        case FontRight.view:
          viewOnly = true;
        case FontRight.edit:
      }
      final hash = fontHash(bytes);
      if (files.containsKey(hash) && out.any((x) => x.hash == hash)) continue;
      files[hash] = path;
      out.add((hash: hash, size: bytes.length));
    }
    return out.isEmpty
        ? BookFont(family, gap: FontGap.forbidden)
        : BookFont(family, files: out, viewOnly: viewOnly);
  }

  /// O normal, o negrito, o itálico e os dois juntos, o que houver.
  static Set<String> _fourOf(List<InstalledFont> all) {
    String? near(bool slanted, bool bold) {
      InstalledFont? best;
      for (final f in all) {
        if (f.slanted != slanted || (f.weight >= 180) != bold) continue;
        int far(InstalledFont x) => (x.weight - (bold ? 200 : 80)).abs();
        if (best == null || far(f) < far(best)) best = f;
      }
      return best?.path;
    }

    return {
      ?near(false, false),
      ?near(false, true),
      ?near(true, false),
      ?near(true, true),
    };
  }
}

typedef _P = Pointer<Void>;

final class _FontSet extends Struct {
  @Int32()
  external int count;
  @Int32()
  external int room;
  external Pointer<_P> fonts;
}

/// Os arquivos instalados da família [family], pelo fontconfig. Vazio se não
/// está, ou sem o fontconfig.
List<InstalledFont> installedFonts(String family) {
  final DynamicLibrary fc;
  try {
    fc = DynamicLibrary.open('libfontconfig.so.1');
  } on ArgumentError {
    return const [];
  }
  final create = fc.lookupFunction<_P Function(), _P Function()>(
    'FcPatternCreate',
  );
  final add = fc
      .lookupFunction<
        Int32 Function(_P, Pointer<Utf8>, Pointer<Utf8>),
        int Function(_P, Pointer<Utf8>, Pointer<Utf8>)
      >('FcPatternAddString');
  final setCreate = fc.lookupFunction<_P Function(), _P Function()>(
    'FcObjectSetCreate',
  );
  final setAdd = fc
      .lookupFunction<
        Int32 Function(_P, Pointer<Utf8>),
        int Function(_P, Pointer<Utf8>)
      >('FcObjectSetAdd');
  final list = fc
      .lookupFunction<
        Pointer<_FontSet> Function(_P, _P, _P),
        Pointer<_FontSet> Function(_P, _P, _P)
      >('FcFontList');
  final getString = fc
      .lookupFunction<
        Int32 Function(_P, Pointer<Utf8>, Int32, Pointer<Pointer<Utf8>>),
        int Function(_P, Pointer<Utf8>, int, Pointer<Pointer<Utf8>>)
      >('FcPatternGetString');
  final getInt = fc
      .lookupFunction<
        Int32 Function(_P, Pointer<Utf8>, Int32, Pointer<Int32>),
        int Function(_P, Pointer<Utf8>, int, Pointer<Int32>)
      >('FcPatternGetInteger');
  final freePattern = fc.lookupFunction<Void Function(_P), void Function(_P)>(
    'FcPatternDestroy',
  );
  final freeSet = fc.lookupFunction<Void Function(_P), void Function(_P)>(
    'FcObjectSetDestroy',
  );
  final freeFonts = fc
      .lookupFunction<
        Void Function(Pointer<_FontSet>),
        void Function(Pointer<_FontSet>)
      >('FcFontSetDestroy');

  return using((arena) {
    Pointer<Utf8> s(String v) => v.toNativeUtf8(allocator: arena);
    final pattern = create(), wanted = setCreate();
    add(pattern, s('family'), s(family));
    for (final o in const ['file', 'weight', 'slant', 'width', 'index']) {
      setAdd(wanted, s(o));
    }
    final found = list(nullptr, pattern, wanted);
    final out = <InstalledFont>[];
    if (found != nullptr) {
      final text = arena<Pointer<Utf8>>(), n = arena<Int32>();
      int number(_P p, String what, int missing) =>
          getInt(p, s(what), 0, n) == 0 ? n.value : missing;
      for (var i = 0; i < found.ref.count; i++) {
        final p = found.ref.fonts[i];
        if (getString(p, s('file'), 0, text) != 0) continue;
        // Nem a condensada, nem a de dentro de uma coleção.
        if (number(p, 'width', 100) != 100) continue;
        if (number(p, 'index', 0) & 0xFFFF != 0) continue;
        out.add((
          path: text.value.toDartString(),
          weight: number(p, 'weight', 80),
          slanted: number(p, 'slant', 0) > 0,
        ));
      }
      freeFonts(found);
    }
    freeSet(wanted);
    freePattern(pattern);
    return out;
  });
}
