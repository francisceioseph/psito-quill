// O PluginHost (D-121) com um processo de mentira: o processo de verdade é do
// plugin_process_test.cc, e os dois juntos, do engine_test da integração.
import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:psito_quill/src/diagnostics/diagnostic_log.dart';
import 'package:psito_quill/src/plugins/plugin_host.dart';
import 'package:psito_quill/src/plugins/plugin_process.dart';
import 'package:psito_quill/src/plugins/plugin_wire.dart';

import '../support/fake_plugin_process.dart';

void main() {
  final opened = <FakePluginProcess>[];
  final logs = <String>[];
  setUp(() {
    opened.clear();
    logs.clear();
  });

  PluginHost host(
    void Function(FakePluginProcess p, String source)? onRun, {
    PluginLimits limits = const PluginLimits(),
  }) {
    final h = PluginHost(
      launch: () async {
        final p = FakePluginProcess(onRun: onRun);
        opened.add(p);
        return p;
      },
      limits: limits,
      onLog: (id, text) => logs.add('$id: $text'),
      bundle: _Bundle('psito.log("olá")'),
    );
    addTearDown(h.dispose);
    return h;
  }

  void ok(FakePluginProcess p, String _) => p.finish();

  group('as mensagens', () {
    test('chegam inteiras, mesmo em pedaços de um byte', () {
      final bytes = [
        ...encodePluginMessage({'a': 'olá — 😀'}),
        ...encodePluginMessage({'b': 1}),
      ];
      final r = PluginMessageReader();
      final all = [
        for (final b in bytes) ...r.add([b]),
      ];
      expect(all, [
        {'a': 'olá — 😀'},
        {'b': 1},
      ]);
      expect(PluginMessageReader().add(bytes).toList(), all);
    });

    test('grande, vazia, quebrada ou que não é um objeto: erro', () {
      for (final bytes in [
        [0, 0, 0x20, 0],
        [0xff, 0xff, 0xff, 0xff],
        [0, 0, 0, 0],
        [1, 0, 0, 0, 0x7b],
        [2, 0, 0, 0, 0x5b, 0x5d],
        [1, 0, 0, 0, 0xff],
      ]) {
        expect(
          () => PluginMessageReader().add(bytes).toList(),
          throwsFormatException,
          reason: '$bytes',
        );
      }
      expect(
        () => encodePluginMessage({'a': 'x' * maxPluginMessage}),
        throwsFormatException,
      );
    });
  });

  test('o "olá" roda, e o log diz de quem é', () async {
    final h = host((p, source) {
      expect(source, 'psito.log("olá")');
      p
        ..say('olá')
        ..finish();
    });
    expect(h.running, isEmpty, reason: 'o processo só nasce no uso');
    expect((await h.runBundled('ola')).ok, isTrue);
    expect(logs, ['ola: olá']);
    expect(opened.single.names, ['ola/plugin.lua']);
  });

  test('um erro do script não mata o processo, e o seguinte o usa', () async {
    final h = host((p, s) => p.finish(s == 'ruim' ? 'quebrou' : null));
    final bad = await h.run('a', 'ruim');
    expect(bad.failure, PluginFailure.script);
    expect(bad.detail, 'quebrou');
    expect((await h.run('a', 'bom')).ok, isTrue);
    expect(opened, hasLength(1));
    await h.run('b', 'bom');
    expect(opened, hasLength(2), reason: 'cada plugin tem o seu processo');
  });

  test('duas chamadas juntas vão uma de cada vez', () async {
    final sent = <String>[];
    final h = host((_, s) => sent.add(s));
    final first = h.run('a', '1');
    final second = h.run('a', '2');
    await pumpEventQueue();
    expect(sent, ['1']);
    opened.single.finish();
    await first;
    await pumpEventQueue();
    expect(sent, ['1', '2']);
    opened.single.finish();
    expect((await second).ok, isTrue);
    expect(opened, hasLength(1));
  });

  test('quem passa do tempo é morto, e o seguinte abre outro', () async {
    final h = host(
      (p, s) => s == 'preso' ? null : p.finish(),
      limits: const PluginLimits(call: Duration(milliseconds: 20)),
    );
    expect((await h.run('a', 'preso')).failure, PluginFailure.timedOut);
    expect(opened.single.killed, isTrue);
    expect(h.running, isEmpty);
    expect((await h.run('a', 'bom')).ok, isTrue);
    expect(opened, hasLength(2));
  });

  test('parado, o processo sai', () async {
    final h = host(
      ok,
      limits: const PluginLimits(idle: Duration(milliseconds: 20)),
    );
    await h.run('a', '');
    expect(h.running, ['a']);
    await opened.single.exitCode;
    expect(opened.single.killed, isTrue);
    expect(h.running, isEmpty);
  });

  test('uma mensagem errada mata o processo', () async {
    final wrong = <String, void Function(FakePluginProcess)>{
      '2 MB': (p) => p.raw([0, 0, 0x20, 0]),
      'JSON quebrado': (p) => p.rawBody('{"tipo":'),
      'tipo desconhecido': (p) => p.reply({'tipo': 'uno', 'texto': 'x'}),
      'campo a mais': (p) => p.reply({'tipo': 'fim', 'x': 1}),
      'texto que não é texto': (p) => p.reply({'tipo': 'log', 'texto': 1}),
      'linhas demais': (p) {
        for (var i = 0; i < 1001; i++) {
          p.say('$i');
        }
      },
    };
    for (final MapEntry(key: name, value: send) in wrong.entries) {
      final h = host((p, _) => send(p));
      final r = await h.run('a', '');
      expect(r.failure, PluginFailure.badMessage, reason: name);
      expect(opened.last.killed, isTrue, reason: name);
      expect(h.running, isEmpty, reason: name);
    }
  });

  test('uma mensagem sem chamada mata o processo', () async {
    final h = host(ok);
    await h.run('a', '');
    opened.single.say('oi');
    await pumpEventQueue();
    expect(opened.single.killed, isTrue);
    expect(logs, isEmpty);
  });

  test('o processo que acaba no meio, ou que não abre', () async {
    var h = host((p, _) => p.exit(139));
    expect((await h.run('a', '')).failure, PluginFailure.died);
    h = host((p, _) => p.exit(pluginExitNotConfined));
    expect((await h.run('a', '')).failure, PluginFailure.notStarted);
    h = PluginHost(
      launch: () async => throw const ProcessException('/home/x', []),
    );
    expect((await h.run('a', '')).failure, PluginFailure.notStarted);
    expect(h.running, isEmpty);
  });

  test('parar e fechar matam o processo e respondem quem esperava', () async {
    final h = host((_, _) {});
    final a = h.run('a', '');
    final waiting = h.run('a', '');
    final b = h.run('b', '');
    await pumpEventQueue();
    h.stop('a');
    expect((await a).failure, PluginFailure.stopped);
    expect((await waiting).failure, PluginFailure.stopped);
    h.dispose();
    expect((await b).failure, PluginFailure.stopped);
    expect(opened.map((p) => p.killed), [true, true]);
    expect((await h.run('a', '')).failure, PluginFailure.stopped);
    expect(opened, hasLength(2));
  });

  test('o registro diz só que um plugin falhou', () async {
    final dir = Directory.systemTemp.createTempSync('quill-plugin-');
    diagnostics = DiagnosticLog.start(Directory('${dir.path}/d'));
    addTearDown(() {
      diagnostics?.end();
      diagnostics = null;
      dir.deleteSync(recursive: true);
    });
    final h = host(
      (p, _) => p
        ..say('Kaelen')
        ..finish('Dustland quebrou'),
    );
    await h.run('segredo', '');
    final text = File('${dir.path}/d/atual.log').readAsStringSync();
    expect(text, contains('plugin-falhou'));
    for (final s in ['Kaelen', 'Dustland', 'segredo']) {
      expect(text, isNot(contains(s)));
    }
  });
}

class _Bundle extends Fake implements AssetBundle {
  _Bundle(this.source);
  final String source;
  @override
  Future<String> loadString(String key, {bool cache = true}) async => source;
}
