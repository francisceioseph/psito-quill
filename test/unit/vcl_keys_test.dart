import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:psito_quill/src/kit/lok/vcl_keys.dart';

KeyDownEvent _down(
  LogicalKeyboardKey key,
  PhysicalKeyboardKey physical, {
  String? character,
}) => KeyDownEvent(
  physicalKey: physical,
  logicalKey: key,
  character: character,
  timeStamp: Duration.zero,
);

VclKeyStroke? _map(
  KeyEvent e, {
  bool shift = false,
  bool control = false,
  bool alt = false,
}) => vclKeyFor(e, shift: shift, control: control, alt: alt);

void main() {
  test('letra vira o caractere, já com acento e maiúscula do layout', () {
    expect(
      _map(
        _down(
          LogicalKeyboardKey.keyA,
          PhysicalKeyboardKey.keyA,
          character: 'a',
        ),
      ),
      const VclKeyStroke(0x61, 0),
    );
    expect(
      _map(
        _down(
          LogicalKeyboardKey.keyA,
          PhysicalKeyboardKey.keyA,
          character: 'A',
        ),
        shift: true,
      ),
      const VclKeyStroke(0x41, 0),
    );
    expect(
      _map(
        _down(
          LogicalKeyboardKey.semicolon,
          PhysicalKeyboardKey.semicolon,
          character: 'ç',
        ),
      ),
      const VclKeyStroke(0xE7, 0),
    );
  });

  test('espaço leva o código da tecla junto', () {
    expect(
      _map(
        _down(
          LogicalKeyboardKey.space,
          PhysicalKeyboardKey.space,
          character: ' ',
        ),
      ),
      const VclKeyStroke(0x20, VclKey.space),
    );
  });

  test('teclas especiais têm o código do VCL', () {
    expect(
      _map(_down(LogicalKeyboardKey.enter, PhysicalKeyboardKey.enter)),
      const VclKeyStroke(13, VclKey.enter),
    );
    expect(
      _map(_down(LogicalKeyboardKey.backspace, PhysicalKeyboardKey.backspace)),
      const VclKeyStroke(8, VclKey.backspace),
    );
    expect(
      _map(
        _down(LogicalKeyboardKey.arrowLeft, PhysicalKeyboardKey.arrowLeft),
        shift: true,
      ),
      const VclKeyStroke(0, VclKey.left | VclKey.shift),
    );
    expect(
      _map(_down(LogicalKeyboardKey.f5, PhysicalKeyboardKey.f5)),
      const VclKeyStroke(0, VclKey.f1 + 4),
    );
  });

  test('com Ctrl vai o código da letra, sem caractere', () {
    expect(
      _map(
        _down(
          LogicalKeyboardKey.keyZ,
          PhysicalKeyboardKey.keyZ,
          character: 'z',
        ),
        control: true,
      ),
      const VclKeyStroke(0, (VclKey.a + 25) | VclKey.mod1),
    );
    expect(
      _map(
        _down(
          LogicalKeyboardKey.digit1,
          PhysicalKeyboardKey.digit1,
          character: '1',
        ),
        control: true,
        alt: true,
      ),
      const VclKeyStroke(0, (VclKey.num0 + 1) | VclKey.mod1 | VclKey.mod2),
    );
  });

  test('modificador sozinho não vai para o motor', () {
    expect(
      _map(
        _down(LogicalKeyboardKey.shiftLeft, PhysicalKeyboardKey.shiftLeft),
        shift: true,
      ),
      isNull,
    );
  });

  group('para onde vai a tecla', () {
    KeyRoute route(
      KeyEvent e, {
      bool shift = false,
      bool control = false,
      bool alt = false,
    }) => routeKey(e, shift: shift, control: control, alt: alt);

    test('o Insert sozinho é engolido: abriria um diálogo invisível', () {
      final insert = _down(
        LogicalKeyboardKey.insert,
        PhysicalKeyboardKey.insert,
      );
      expect(route(insert), KeyRoute.swallow);
      expect(route(insert, alt: true), KeyRoute.swallow);
      expect(route(insert, shift: true), KeyRoute.engine);
      expect(route(insert, control: true), KeyRoute.engine);
    });

    test(
      'setas, Enter, Backspace e F-teclas vão ao motor, com ou sem Ctrl',
      () {
        expect(
          route(
            _down(LogicalKeyboardKey.arrowLeft, PhysicalKeyboardKey.arrowLeft),
          ),
          KeyRoute.engine,
        );
        expect(
          route(
            _down(LogicalKeyboardKey.arrowLeft, PhysicalKeyboardKey.arrowLeft),
            control: true,
          ),
          KeyRoute.engine,
        );
        expect(
          route(
            _down(LogicalKeyboardKey.enter, PhysicalKeyboardKey.enter),
            control: true,
          ),
          KeyRoute.engine,
        );
        expect(
          route(_down(LogicalKeyboardKey.f5, PhysicalKeyboardKey.f5)),
          KeyRoute.engine,
        );
      },
    );

    test('letra vai pelo IME', () {
      expect(
        route(
          _down(
            LogicalKeyboardKey.keyA,
            PhysicalKeyboardKey.keyA,
            character: 'a',
          ),
        ),
        KeyRoute.textInput,
      );
    });

    test('tecla morta (o ´ do ABNT2) vai pelo IME, que compõe', () {
      expect(
        route(
          _down(
            LogicalKeyboardKey.bracketLeft,
            PhysicalKeyboardKey.bracketLeft,
          ) /* sem caractere */,
        ),
        KeyRoute.textInput,
      );
    });

    test('Ctrl+letra que não é atalho é engolida', () {
      expect(
        route(
          _down(
            LogicalKeyboardKey.keyL,
            PhysicalKeyboardKey.keyL,
            character: 'l',
          ),
          control: true,
        ),
        KeyRoute.swallow,
      );
    });

    test('AltGr+Q do ABNT2 dá "/" e vai como texto; Alt+letra sem caractere é engolida', () {
      expect(
        route(
          _down(
            LogicalKeyboardKey.slash,
            PhysicalKeyboardKey.keyQ,
            character: '/',
          ),
          alt: true,
        ),
        KeyRoute.textInput,
      );
      expect(
        route(
          _down(LogicalKeyboardKey.keyF, PhysicalKeyboardKey.keyF),
          alt: true,
        ),
        KeyRoute.swallow,
      );
    });

    test('só as de andar valem no modo só leitura', () {
      expect(isNavigationKey(LogicalKeyboardKey.pageDown), isTrue);
      expect(isNavigationKey(LogicalKeyboardKey.backspace), isFalse);
    });
  });

  test('A tabela do vclModifiers (as 8 combinações)', () {
    const tabela = [
      (false, false, false, 0),
      (true, false, false, 4096),
      (false, true, false, 8192),
      (false, false, true, 16384),
      (true, true, false, 4096 | 8192),
      (true, false, true, 4096 | 16384),
      (false, true, true, 8192 | 16384),
      (true, true, true, 4096 | 8192 | 16384),
    ];
    for (final (shift, control, alt, esperado) in tabela) {
      expect(
        vclModifiers(shift: shift, control: control, alt: alt),
        esperado,
        reason: 'shift $shift, control $control, alt $alt',
      );
    }
  });
}
