// As fontes do livro para o telefone (D-136): o que o arquivo permite, o que o
// computador cita, e a espera por uma mudança (D-137).
import 'dart:async';
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:psito_quill/src/sync/book_fonts.dart';
import 'package:psito_quill_book/book.dart';
import 'package:psito_quill_book/book_io.dart';
import 'package:psito_quill_sync/fonts.dart';
import 'package:psito_quill_sync/watch.dart';

import '../support/odt_stub.dart';

const _real = 'apps/bolso/assets/fontes/Gelasio.ttf';

/// A fonte de verdade com outra permissão.
Uint8List withType(int type) {
  final b = File(_real).readAsBytesSync(), d = ByteData.sublistView(b);
  for (var i = 0; i < d.getUint16(4); i++) {
    if (d.getUint32(12 + 16 * i) == 0x4F532F32) {
      d.setUint16(d.getUint32(12 + 16 * i + 8) + 8, type);
      return b;
    }
  }
  throw StateError('sem OS/2');
}

void main() {
  late Directory tmp;
  setUp(() => tmp = Directory.systemTemp.createTempSync('fontes-'));
  tearDown(() => tmp.deleteSync(recursive: true));

  test('Dado o que a fonte diz, então se sabe o que pode', () {
    expect(fontRight(withType(0)), FontRight.edit);
    expect(fontRight(withType(8)), FontRight.edit);
    expect(fontRight(withType(4)), FontRight.view);
    expect(fontRight(withType(2)), FontRight.none);
    // Com dois, o que permite mais; só os bitmaps não serve.
    expect(fontRight(withType(2 | 8)), FontRight.edit);
    expect(fontRight(withType(0x200)), FontRight.none);
  });

  test(
    'Dado um arquivo que não é fonte ou está cortado, então não se sabe',
    () {
      expect(fontRight(Uint8List(0)), isNull);
      expect(
        fontRight(Uint8List.fromList('wOF2 qualquer coisa'.codeUnits)),
        isNull,
      );
      final b = File(_real).readAsBytesSync();
      for (final n in [4, 12, 40, 200]) {
        expect(fontRight(Uint8List.sublistView(b, 0, n)), isNull);
      }
    },
  );

  String makeBook() {
    final dir = '${tmp.path}/L.psitobook';
    createBookDir(dir);
    String p(String style, String t) =>
        '<text:p text:style-name="$style">$t</text:p>';
    String s(String n, String f) =>
        '<style:style style:name="$n" style:family="paragraph">'
        '<style:text-properties fo:font-family="$f"/></style:style>';
    writeOdtWithContent(
      '$dir/capitulos/001-um.odt',
      '<office:document-content><office:automatic-styles>'
          '${s('A', 'Boa')}${s('B', 'Fechada')}${s('C', 'Sumida')}${s('D', 'Vista')}'
          '${s('E', 'Nunca usada')}</office:automatic-styles><office:body><office:text>'
          '${p('A', 'um')}${p('B', 'dois')}${p('C', 'três')}${p('D', 'quatro')}'
          '</office:text></office:body></office:document-content>',
    );
    writeBook(
      dir,
      Book(
        title: 'L',
        nodes: [
          BookNode(
            id: 'c1',
            kind: BookNodeKind.chapter,
            title: 'Um',
            file: 'capitulos/001-um.odt',
          ),
        ],
      ),
    );
    return dir;
  }

  test('Dado um livro, então só vão as fontes que o texto usa e que se deixam '
      'copiar, e as outras dizem por quê', () async {
    final dir = makeBook(), at = tmp.path;
    for (final (n, t) in [('boa', 0), ('fechada', 2), ('vista', 4)]) {
      File('$at/$n.ttf').writeAsBytesSync(withType(t));
    }
    final fonts = BookFonts(installed: _fake(at));
    final got = {for (final f in await fonts.of(dir)) f.family: f};
    expect(got.keys, ['Boa', 'Fechada', 'Sumida', 'Vista']);
    expect(got['Fechada']!.gap, FontGap.forbidden);
    expect(got['Sumida']!.gap, FontGap.absent);
    expect(got['Vista']!.viewOnly, isTrue);
    final file = got['Boa']!.files.single;
    expect(fonts.file(file.hash)!.path, '$at/boa.ttf');
    expect(fonts.file('0' * 64), isNull);
    // Pelo canal, a mesma coisa; um resumo que não é um resumo não passa.
    final j = got['Boa']!.toJson();
    expect(BookFont.fromJson(j)!.files, [file]);
    expect(
      BookFont.fromJson({
        'f': 'X',
        'arquivos': [
          {'h': '../../etc/passwd', 't': 3},
        ],
      }),
      isNull,
    );
  });

  test(
    'Dado um livro vigiado, então só um arquivo dele acorda a espera',
    () async {
      final dir = makeBook();
      final before = booksMark([dir]);
      final stop = Completer<void>();
      var done = false;
      final wait = waitBooks(
        [dir],
        stop: stop.future,
        limit: const Duration(seconds: 5),
        settle: const Duration(milliseconds: 50),
      ).then((_) => done = true);
      await Future<void>.delayed(const Duration(milliseconds: 100));
      File('$dir/lugares.json').writeAsStringSync('{}');
      await Future<void>.delayed(const Duration(milliseconds: 200));
      expect(done, isFalse);
      expect(booksMark([dir]), before);
      writeOdtStub('$dir/capitulos/001-um.odt', ['novo']);
      await wait.timeout(const Duration(seconds: 2));
      expect(booksMark([dir]), isNot(before));
    },
  );
}

/// Estático, para ir ao isolate.
List<InstalledFont> Function(String) _fake(String at) => (family) {
  final path = '$at/${family.toLowerCase()}.ttf';
  return File(path).existsSync()
      ? [(path: path, weight: 80, slanted: false)]
      : const [];
};
