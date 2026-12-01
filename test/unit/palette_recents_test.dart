// Os recentes da busca única (B6, D-050): as regras puras.
import 'package:flutter_test/flutter_test.dart';
import 'package:material_symbols_icons/symbols.dart';
import 'package:psito_quill/src/commands/command_registry.dart';
import 'package:psito_quill/src/commands/palette_recents.dart';

void main() {
  test('pushRecent: o item vai para a frente, não repete, e a lista para em '
      '8', () {
    var l = <String>[];
    for (var i = 0; i < 10; i++) {
      l = pushRecent(l, 'busca $i');
    }
    expect(l.length, 8);
    expect(l.first, 'busca 9');
    expect(l.last, 'busca 2');
    // Repetido sobe, sem duplicar.
    l = pushRecent(l, 'busca 5');
    expect(l.first, 'busca 5');
    expect(l.where((e) => e == 'busca 5').length, 1);
    expect(l.length, 8);
    // Um texto vazio não entra.
    expect(pushRecent(l, '   '), l);
  });

  test('pushRecent não muda a lista que recebeu', () {
    final l = List<String>.unmodifiable(['a']);
    expect(() => pushRecent(l, 'b'), returnsNormally);
    expect(l, ['a']);
  });

  Command cmd(String id, {bool Function()? canRun}) => Command(
    id: id,
    label: id,
    icon: Symbols.circle_rounded,
    run: () {},
    canRun: canRun,
  );

  test('recentCommands: só os que ainda existem e podem rodar, na ordem '
      '(B6, defeito 3)', () {
    var ok = true;
    final r = CommandRegistry()
      ..register(cmd('a'))
      ..register(cmd('b', canRun: () => ok))
      ..register(cmd('c'));
    expect(recentCommands(r, ['c', 'sumiu', 'b', 'a']).map((c) => c.id), [
      'c',
      'b',
      'a',
    ]);
    ok = false;
    expect(recentCommands(r, ['c', 'sumiu', 'b', 'a']).map((c) => c.id), [
      'c',
      'a',
    ]);
  });
}
