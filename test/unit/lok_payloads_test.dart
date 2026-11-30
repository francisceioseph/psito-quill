import 'dart:ui';

import 'package:flutter_test/flutter_test.dart';
import 'package:psito_quill/src/kit/lok/lok_payloads.dart';
import 'package:psito_quill/src/kit/lok/lok_quill_kit.dart';
import 'package:psito_quill/src/kit/quill_kit.dart';
import 'package:psito_quill_kit/psito_quill_kit.dart';

void main() {
  group('retângulos', () {
    test('lê "x, y, w, h" e ignora parte e modo', () {
      expect(
        parseLokRect('1440, 2880, 300, 276, 0, 0'),
        const Rect.fromLTWH(1440, 2880, 300, 276),
      );
    });

    test('EMPTY e vazio dão null', () {
      expect(parseLokRect('EMPTY, 0, 0'), isNull);
      expect(parseLokRect(''), isNull);
      expect(parseLokRect('1, 2'), isNull);
    });

    test('cursor aceita texto e o JSON com rectangle', () {
      expect(
        parseCursor('10, 20, 30, 40'),
        const Rect.fromLTWH(10, 20, 30, 40),
      );
      expect(
        parseCursor('{"viewId":"0","rectangle":"10, 20, 30, 40"}'),
        const Rect.fromLTWH(10, 20, 30, 40),
      );
      expect(parseCursor('EMPTY'), Rect.zero);
    });

    test('seleção com vários retângulos, sem os vazios', () {
      expect(
        parseSelection('0, 0, 100, 200; 0, 200, 50, 200; 5, 5, 0, 0'),
        const [Rect.fromLTWH(0, 0, 100, 200), Rect.fromLTWH(0, 200, 50, 200)],
      );
      expect(parseSelection(''), isEmpty);
    });
  });

  test('estado de comando nos dois formatos', () {
    expect(parseCommandState('.uno:Bold=true'), ('.uno:Bold', 'true'));
    expect(parseCommandState('.uno:PageStatus=Página 3 de 30'), (
      '.uno:PageStatus',
      'Página 3 de 30',
    ));
    expect(parseCommandState('{"commandName":".uno:Italic","state":"false"}'), (
      '.uno:Italic',
      'false',
    ));
    expect(parseCommandState('lixo'), isNull);
  });

  test('tamanho do documento e ladrilho', () {
    expect(parseDocumentSize('12474, 513944'), const Size(12474, 513944));
    final t = parseTilePlaced('7,1,3,1250')!;
    expect(t.slot, 7);
    expect(t.key, const TileKey(1, 3, 1250));
    expect(parseTilePlaced('1,2'), isNull);
    expect(
      parseOpened('{"width":12474,"height":513944,"parts":1}'),
      const Size(12474, 513944),
    );
  });

  group('parseDebugTiles (C1)', () {
    test('o vazio não tem vagas', () {
      expect(parseDebugTiles(''), isEmpty);
      expect(parseDebugTiles('\n'), isEmpty);
    });

    test('uma linha é uma vaga com o ladrilho e a tinta', () {
      final t = parseDebugTiles('7,1,3,1250,420').single;
      expect(t.slot, 7);
      expect(t.key, const TileKey(1, 3, 1250));
      expect(t.ink, 420);
    });

    test('várias linhas, na ordem', () {
      final ts = parseDebugTiles('0,0,0,1000,0\n3,1,0,1000,12\n');
      expect(ts.map((t) => t.slot), [0, 3]);
      expect(ts.last.ink, 12);
    });

    test('uma linha estragada sai, e as outras ficam', () {
      final ts = parseDebugTiles('1,2,3\n2,0,1,1000,5\nx,0,0,1000,1');
      expect(ts.single.slot, 2);
    });
  });

  group('LokQuillKit.translate', () {
    test('eventos do plugin', () {
      expect(
        LokQuillKit.translate(PqkEvent.PQK_EVENT_READY, 'v'),
        isA<KitReady>(),
      );
      expect(
        LokQuillKit.translate(PqkEvent.PQK_EVENT_TILE, '0,0,0,1000'),
        isA<TilePlaced>(),
      );
      final done = LokQuillKit.translate(
        PqkEvent.PQK_EVENT_LUA_DONE,
        '{"ok":false,"error":"teto"}',
      );
      expect(
        done,
        isA<PluginFinished>()
            .having((e) => e.ok, 'ok', false)
            .having((e) => e.error, 'erro', 'teto'),
      );
    });

    test('callbacks do LOK', () {
      expect(
        LokQuillKit.translate(
          LibreOfficeKitCallbackType.LOK_CALLBACK_STATE_CHANGED,
          '.uno:Bold=true',
        ),
        isA<CommandStateChanged>().having((e) => e.value, 'valor', 'true'),
      );
      expect(
        LokQuillKit.translate(
          LibreOfficeKitCallbackType.LOK_CALLBACK_CURSOR_VISIBLE,
          'true',
        ),
        isA<CursorVisibility>().having((e) => e.visible, 'visível', true),
      );
      expect(
        LokQuillKit.translate(
          LibreOfficeKitCallbackType.LOK_CALLBACK_TEXT_SELECTION,
          '',
        ),
        isA<SelectionChanged>().having((e) => e.rects, 'retângulos', isEmpty),
      );
      expect(LokQuillKit.translate(9999, 'x'), isA<OtherKitEvent>());
    });
  });

  group('estados da barra de status', () {
    test('página: os dois primeiros números, em qualquer idioma', () {
      expect(parsePageStatus('Página 3 de 30'), (3, 30));
      expect(parsePageStatus('Page 12 of 1.204'), (12, 1204));
      expect(parsePageStatus('Página 3 de 30 (Página 5)'), (3, 30));
      expect(parsePageStatus(null), isNull);
      expect(parsePageStatus('Página'), isNull);
    });

    test('palavras: milhar com ponto, e a seleção com dois-pontos', () {
      expect(parseWordCount('21.069 palavras, 117.537 caracteres'), (
        words: 21069,
        characters: 117537,
        selection: false,
      ));
      expect(parseWordCount('Selecionado: 1 palavra, 4 caracteres'), (
        words: 1,
        characters: 4,
        selection: true,
      ));
      expect(parseWordCount('1,234 words, 5,678 characters'), (
        words: 1234,
        characters: 5678,
        selection: false,
      ));
    });

    test('fontes: do JSON do getCommandValues, em ordem, sem vazias', () {
      const json =
          '{"commandName":".uno:CharFontName","commandValues":{"":{"Noto Serif":["12"],"aqua":["10"],"":[]}}}';
      expect(parseFontList(json), ['aqua', 'Noto Serif']);
      expect(parseFontList('{"commandValues":{"Liberation Sans":[]}}'), [
        'Liberation Sans',
      ]);
      expect(parseFontList('não é json'), isEmpty);
    });
  });

  test('a seleção como texto e os valores de um comando viram eventos', () {
    expect(
      (LokQuillKit.translate(
        PqkEvent.PQK_EVENT_TEXT_SELECTION,
        'text/plain\nolá\nmundo',
      ) as TextSelectionContent).text,
      'olá\nmundo',
    );
    final v = LokQuillKit.translate(
      PqkEvent.PQK_EVENT_COMMAND_VALUES,
      '.uno:CharFontName\n{}',
    ) as CommandValues;
    expect((v.command, v.json), ('.uno:CharFontName', '{}'));
  });

  test('vagas de ladrilho: cobrem a tela, com margem, dentro dos limites', () {
    expect(tileSlotsFor(const Size(1920, 1080)), 9 * 8);
    expect(tileSlotsFor(const Size(800, 600)), 48, reason: 'mínimo');
    expect(tileSlotsFor(const Size(7680, 4320)), 256, reason: 'máximo');
    expect(tileSlotsFor(Size.zero), 128, reason: 'sem saber a tela');
  });

  test(
    'o LibreOffice do sistema: /usr/lib no Debian, /usr/lib64 no Fedora',
    () {
      expect(
        libreOfficeProgramDir(
          exists: (p) => p == '/usr/lib/libreoffice/program/libmergedlo.so',
        ),
        '/usr/lib/libreoffice/program',
      );
      expect(
        libreOfficeProgramDir(
          exists: (p) => p == '/usr/lib64/libreoffice/program/libsofficeapp.so',
        ),
        '/usr/lib64/libreoffice/program',
      );
      expect(
        libreOfficeProgramDir(exists: (_) => false),
        '/usr/lib/libreoffice/program',
        reason: 'sem nenhum',
      );
    },
  );

  group('a janela de salvar (C2)', () {
    test('parseSavePicked: "" é cancelar; "1\\n/x/a.docx" dá o índice 1 e o '
        'caminho; um payload estragado é cancelar', () {
      final cancelou = parseSavePicked('');
      expect(cancelou.path, isNull);
      final escolheu = parseSavePicked('1\n/x/a.docx');
      expect(escolheu.path, '/x/a.docx');
      expect(escolheu.filterIndex, 1);
      for (final estragado in ['1', 'x\n/x/a.docx', '\n/x/a', '1\n']) {
        expect(parseSavePicked(estragado).path, isNull, reason: estragado);
      }
    });

    test(
      'parseSavePicked usa só a primeira quebra, e o acento chega inteiro',
      () {
        final p = parseSavePicked('0\n/x/Sem título\ncom quebra.odt');
        expect(p.path, '/x/Sem título\ncom quebra.odt');
        expect(p.filterIndex, 0);
      },
    );

    test('o LokQuillKit traduz o PQK_EVENT_SAVE_PICKED', () {
      final e = LokQuillKit.translate(
        PqkEvent.PQK_EVENT_SAVE_PICKED,
        '1\n/x/a.docx',
      );
      expect(e, isA<SavePathPicked>());
      expect((e! as SavePathPicked).path, '/x/a.docx');
    });
  });

  group('a área do sistema (C3, D-099)', () {
    test('parseClipboardRead: as três origens', () {
      expect(
        parseClipboardRead('quill\ntext/plain;charset=utf-8\ntrecho'),
        isA<ClipboardRead>()
            .having((r) => r.origin, 'origem', ClipboardOrigin.quill)
            .having((r) => r.data, 'dados', 'trecho'),
      );
      expect(
        parseClipboardRead('fora\ntext/html\n<b>x</b>'),
        isA<ClipboardRead>()
            .having((r) => r.origin, 'origem', ClipboardOrigin.foreign)
            .having((r) => r.mime, 'mime', 'text/html')
            .having((r) => r.data, 'dados', '<b>x</b>'),
      );
      expect(parseClipboardRead('vazio\n\n').origin, ClipboardOrigin.empty);
    });

    test('parseClipboardRead: o dado com quebras chega inteiro, e o vazio '
        'ou estragado é "vazio"', () {
      final r = parseClipboardRead(
        'fora\ntext/plain;charset=utf-8\num\ndois\n',
      );
      expect(r.data, 'um\ndois\n');
      for (final estragado in [
        '',
        'quill',
        'quill\ntext/plain',
        'outra\nx\ny',
      ]) {
        expect(
          parseClipboardRead(estragado).origin,
          ClipboardOrigin.empty,
          reason: estragado,
        );
      }
    });

    test('o LokQuillKit traduz o PQK_EVENT_CLIPBOARD_READ', () {
      final e = LokQuillKit.translate(
        PqkEvent.PQK_EVENT_CLIPBOARD_READ,
        'quill\ntext/plain;charset=utf-8\nx',
      );
      expect(e, isA<ClipboardRead>());
    });
  });
}
