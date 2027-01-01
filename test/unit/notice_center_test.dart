// O centro dos avisos (D-168), sem tela.
import 'package:flutter_test/flutter_test.dart';
import 'package:psito_quill/src/notices/notice_center.dart';

void main() {
  late NoticeCenter c;
  setUp(() => c = NoticeCenter());
  List<String> shown() => [for (final n in c.toasts) n.text];
  List<String> kept() => [for (final n in c.items) n.text];

  test('Dois avisos comuns: só o último na tela, os dois no painel', () {
    c
      ..post('um')
      ..post('dois');
    expect(shown(), ['dois']);
    expect(kept(), ['dois', 'um']);
    expect(c.unread, 2);
  });

  test('Uma falha não some com o aviso seguinte; cabem duas na tela', () {
    c
      ..post('falhou a', problem: true)
      ..post('comum')
      ..post('falhou b', problem: true);
    expect(shown(), ['falhou b', 'comum', 'falhou a']);
    c.post('falhou c', problem: true);
    expect(shown(), ['falhou c', 'falhou b', 'comum']);
    expect(c.unreadProblem, isTrue);
  });

  test('O repetido vira um só, no alto, com a conta e a hora novas', () {
    var now = DateTime(2027, 1, 1, 10);
    c = NoticeCenter(now: () => now)
      ..post('veio')
      ..post('outro');
    now = DateTime(2027, 1, 1, 11);
    c.post('veio');
    expect(kept(), ['veio', 'outro']);
    expect(c.items.first.count, 2);
    expect(c.items.first.at.hour, 11);
  });

  test('Com o painel aberto, o que chega já está visto e não vai ao canto', () {
    c
      ..post('antes', problem: true)
      ..open = true;
    expect(c.unread, 0);
    expect(shown(), isEmpty);
    c.post('agora');
    expect(c.unread, 0);
    expect(shown(), isEmpty);
    expect(kept(), ['agora', 'antes']);
  });

  test('O que passa do limite sai, e as falhas ficam', () {
    c.post('falha', problem: true);
    for (var i = 0; i < NoticeCenter.limit + 10; i++) {
      c.post('$i');
    }
    expect(c.items.length, NoticeCenter.limit);
    expect(kept(), contains('falha'));
  });

  test('Resolver tira a falha do assunto da tela, e só ela', () {
    c
      ..post('a', problem: true, key: 'salvar:a')
      ..post('b', problem: true, key: 'salvar:b')
      ..resolve('salvar:a');
    expect(shown(), ['b']);
    expect(kept(), ['b', 'a']);
  });

  test('Sumir sozinho deixa por ver; fechar conta como visto', () {
    c.post('a');
    c.dismiss(c.items.first);
    expect(c.unread, 1);
    c.post('b');
    c.dismiss(c.items.first, seen: true);
    expect(c.unread, 1);
    c.clear();
    expect(c.items, isEmpty);
  });
}
