// O que um plugin consegue pedir (Fase 5, Etapa 3, D-122): o PluginManager com
// um processo de mentira, que pede como o Lua pediria.
import 'dart:async';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:psito_quill/src/book/book.dart';
import 'package:psito_quill/src/diagnostics/diagnostic_log.dart';
import 'package:psito_quill/src/plugins/plugin_broker.dart';
import 'package:psito_quill/src/plugins/plugin_host.dart';
import 'package:psito_quill/src/plugins/plugin_manager.dart';

import '../support/fake_plugin_process.dart';
import '../support/harness.dart';
import '../support/odt_stub.dart';
import '../support/plugin_stub.dart';

class _Windows implements PluginWindows {
  final shown = <String>[];
  Completer<int?>? gate;
  int? answer = 1;
  String? path;

  @override
  Future<void> message(String plugin, String text) async =>
      shown.add('$plugin: $text');
  @override
  Future<int?> question(String plugin, String text, List<String> b) async {
    shown.add('$plugin: $text ${b.join('/')}');
    return gate == null ? answer : gate!.future;
  }

  @override
  Future<String?> exportPath(String name, String extension) async {
    shown.add('$name ($extension)');
    return path;
  }
}

const _all = [
  'documento:ler',
  'documento:propor',
  'livro:ler',
  'guardar',
  'exportar',
];

void main() {
  late Harness h;
  late _Windows windows;
  late PluginManager plugins;
  final opened = <FakePluginProcess>[];

  setUp(() {
    h = Harness();
    windows = _Windows();
    opened.clear();
  });
  tearDown(() {
    plugins.dispose();
    h.dispose();
  });

  void openBook() {
    final dir = '${h.dir.path}/b.psitobook';
    Directory('$dir/capitulos').createSync(recursive: true);
    BookNode chapter(String id, String title, List<String> text) {
      writeOdtStub('$dir/capitulos/$id.odt', text);
      return BookNode(
        id: id,
        kind: BookNodeKind.chapter,
        title: title,
        file: 'capitulos/$id.odt',
        words: 3,
      );
    }

    h.workspace.book.adopt(
      dir,
      Book(
        title: 'Terra',
        nodes: [
          chapter('c1', 'Pó', ['Um.', 'Dois.']),
          BookNode(
            id: 'p1',
            kind: BookNodeKind.part,
            title: 'Parte I',
            children: [
              chapter('c2', 'Sal', [for (var i = 0; i < 1200; i++) 'Linha $i']),
            ],
          ),
        ],
      ),
    );
  }

  /// Instala, liga e roda um plugin que faz [body].
  Future<PluginResult> run(
    Future<void> Function(FakePluginProcess p) body, {
    List<String> permissions = _all,
    PluginLimits limits = const PluginLimits(),
  }) {
    plugins = pluginManager(
      h,
      opened: opened,
      limits: limits,
      onCommand: (p, _) => unawaited(
        body(p).then(
          (_) => p.finish(),
          onError: (Object e) =>
              p.finish(e is PluginDenied ? e.message : 'teste: $e'),
        ),
      ),
    )..windows = windows;
    final files = plugins.inspect(
      writePlugin(
        Directory('${h.dir.path}/origem'),
        manifestJson(permissions: permissions),
      ),
    );
    plugins
      ..install(files)
      ..enable(files);
    return plugins.run('eu.contar', 'contar');
  }

  /// O que [name] responde.
  Future<Object?> ask(String name, [Object? args = const {}]) async {
    Object? got;
    final r = await run((p) async => got = await p.ask(name, args));
    if (!r.ok) throw PluginDenied(r.detail);
    return got;
  }

  Matcher denied(String text) => throwsA(
    isA<PluginDenied>().having((e) => e.message, 'message', contains(text)),
  );

  test('Dado um plugin sem a permissão, Quando ele pede, Então recebe um erro, '
      'e nenhum texto sai do Quill', () async {
    openBook();
    const needs = {
      'doc.selecao': 'documento:ler',
      'doc.paragrafos': 'documento:ler',
      'livro.capitulos': 'livro:ler',
      'livro.paragrafos': 'livro:ler',
      'guardar': 'guardar',
      'ler': 'guardar',
      'exportar': 'exportar',
    };
    for (final MapEntry(key: name, value: permission) in needs.entries) {
      final r = await run(
        (p) => p.ask(name, {'de': 1, 'capitulo': 'c1', 'texto': 'x'}),
        permissions: [
          for (final p in _all)
            if (p != permission) p,
        ],
      );
      expect(r.failure, PluginFailure.script, reason: name);
      expect(r.detail, contains('falta a permissão "$permission"'));
      plugins
        ..remove('eu.contar')
        ..dispose();
    }
    expect(windows.shown, isEmpty);
    plugins = pluginManager(h);
  });

  test('uma função que não existe', () async {
    for (final name in ['doc.uno', 'uno', '', 'exportar ']) {
      await expectLater(ask(name), denied('desconhecida'));
      plugins
        ..remove('eu.contar')
        ..dispose();
    }
    plugins = pluginManager(h);
  });

  test('os capítulos, com a parte, as palavras e o status', () async {
    openBook();
    expect(await ask('livro.capitulos'), [
      {'id': 'c1', 'titulo': 'Pó', 'palavras': 3, 'status': 'rascunho'},
      {
        'id': 'c2',
        'titulo': 'Sal',
        'parte': 'Parte I',
        'palavras': 3,
        'status': 'rascunho',
      },
    ]);
  });

  test('um capítulo grande chega em blocos, sem faltar parágrafo', () async {
    openBook();
    final texts = <Object?>[];
    var blocks = 0;
    final r = await run((p) async {
      Object? from = 1;
      while (from != null) {
        final b = await p.ask('livro.paragrafos', {
          'capitulo': 'c2',
          'de': from,
        }) as Map;
        blocks++;
        texts.addAll([for (final i in b['itens'] as List) (i as Map)['texto']]);
        from = b['proximo'];
      }
    });
    expect(r.detail, '');
    expect(blocks, 3);
    expect(texts, [for (var i = 0; i < 1200; i++) 'Linha $i']);
  });

  test('um capítulo que não é do livro, ou um caminho', () async {
    openBook();
    await expectLater(
      ask('livro.paragrafos', {'capitulo': '../../x', 'de': 1}),
      denied('não existe'),
    );
  });

  test('sem livro e sem documento', () async {
    await expectLater(ask('livro.capitulos'), denied('nenhum livro'));
    plugins
      ..remove('eu.contar')
      ..dispose();
    await expectLater(ask('doc.selecao'), denied('nenhum documento'));
    plugins
      ..remove('eu.contar')
      ..dispose();
    await expectLater(ask('ler'), denied('nenhum livro'));
  });

  test('guardar e ler, dentro do livro, até 64 KB', () async {
    openBook();
    final file = File('${h.dir.path}/b.psitobook/plugins/eu.contar.json');
    Object? back, before;
    final r = await run((p) async {
      before = await p.ask('ler');
      await p.ask('guardar', {
        'valor': {
          'ignorar': ['Ana'],
        },
      });
      back = await p.ask('ler');
      await p.ask('guardar', {'valor': 'x' * (65 << 10)});
    });
    expect(before, isNull);
    expect(back, {
      'ignorar': ['Ana'],
    });
    expect(r.detail, contains('64 KB'));
    expect(file.readAsStringSync(), '{"ignorar":["Ana"]}');
  });

  test('uma pasta plugins que é um link: não grava', () async {
    openBook();
    final outside = Directory('${h.dir.path}/fora')..createSync();
    Link('${h.dir.path}/b.psitobook/plugins').createSync(outside.path);
    await expectLater(ask('guardar', {'valor': 1}), denied('link'));
    expect(outside.listSync(), isEmpty);
  });

  test('as janelas dizem de quem são, e são poucas', () async {
    int? button;
    final r = await run((p) async {
      button = await p.ask('ui.perguntar', {
        'texto': 'Contar?',
        'botoes': ['Sim', 'Não'],
      }) as int?;
      while (true) {
        await p.ask('ui.mensagem', {'texto': 'oi'});
      }
    });
    expect(button, 2, reason: 'como no Lua, a partir de 1');
    expect(windows.shown, hasLength(PluginBroker.maxWindows));
    expect(windows.shown.first, 'Contador de falas: Contar? Sim/Não');
    expect(r.detail, contains('janelas demais'));
  });

  test('exportar: a pessoa escolhe onde, e só um arquivo de texto', () async {
    windows.path = '${h.dir.path}/saida.txt';
    Object? done;
    await run((p) async {
      done = await p.ask('exportar', {'nome': '../../.bashrc', 'texto': 'olá'});
      await p.ask('exportar', {'nome': 'a/b.md', 'texto': ''});
      await p.ask('exportar', {'nome': 'tudo.desktop', 'texto': ''});
    });
    expect(done, isTrue, reason: 'sem o caminho');
    expect(windows.shown, [
      '-..-.bashrc.txt (txt)',
      'a-b.md (md)',
      'tudo.desktop.txt (txt)',
    ]);
  });

  test('desistir de exportar não grava nada', () async {
    expect(await ask('exportar', {'nome': 'a', 'texto': 'b'}), isFalse);
  });

  test('argumentos de outro tipo dão um erro, e o processo segue', () async {
    openBook();
    final errors = <String>[];
    await run((p) async {
      for (final (name, args) in <(String, Object?)>[
        ('ui.mensagem', {'texto': 3}),
        ('ui.mensagem', ['a']),
        ('ui.perguntar', {'texto': 'a'}),
        ('ui.perguntar', {'texto': 'a', 'botoes': <Object?>[]}),
        (
          'ui.perguntar',
          {
            'texto': 'a',
            'botoes': ['1', '2', '3', '4'],
          },
        ),
        ('livro.paragrafos', {'capitulo': 'c1'}),
        ('livro.paragrafos', {'capitulo': 'c1', 'de': -1}),
        ('livro.paragrafos', {'capitulo': 'c1', 'de': 1, 'estilo': 2}),
        ('exportar', {'nome': 'a'}),
      ]) {
        try {
          await p.ask(name, args);
          errors.add('PASSOU $name $args');
        } on PluginDenied {
          // Era isto.
        }
      }
    });
    expect(errors, isEmpty);
    expect(windows.shown, isEmpty);
    expect(opened.single.killed, isFalse);
  });

  test('a espera pela pessoa não gasta o tempo do plugin', () async {
    windows.gate = Completer();
    final done = run(
      (p) => p.ask('ui.perguntar', {
        'texto': 'a',
        'botoes': ['ok'],
      }),
      limits: const PluginLimits(call: Duration(milliseconds: 40)),
    );
    await Future<void>.delayed(const Duration(milliseconds: 150));
    windows.gate!.complete(0);
    expect((await done).ok, isTrue);
  });

  test('mas o trabalho dele, em pedaços, gasta', () async {
    final r = await run((p) async {
      while (!p.killed) {
        await Future<void>.delayed(const Duration(milliseconds: 15));
        await p.ask('ui.mensagem', {'texto': 1}).catchError((_) => null);
      }
    }, limits: const PluginLimits(call: Duration(milliseconds: 60)));
    expect(r.failure, PluginFailure.timedOut);
  });

  test('pedidos sem fim matam o processo', () async {
    final r = await run((p) async {
      while (!p.killed) {
        await p.ask('x').catchError((_) => null);
      }
    }, limits: const PluginLimits(requests: 50));
    expect(r.failure, PluginFailure.badMessage);
  });

  test('Desligar mata o processo na hora, mesmo com uma janela aberta, e o que '
      'a pessoa responde depois não vai a lugar nenhum', () async {
    windows.gate = Completer();
    final done = run(
      (p) => p.ask('ui.perguntar', {
        'texto': 'a',
        'botoes': ['ok'],
      }),
    );
    await pumpEventQueue();
    expect(plugins.processes, ['eu.contar']);
    expect(
      (await plugins.run('eu.contar', 'contar')).failure,
      PluginFailure.busy,
    );
    plugins.disable('eu.contar');
    expect(opened.single.killed, isTrue);
    expect((await done).failure, PluginFailure.stopped);
    windows.gate!.complete(0);
    await pumpEventQueue();
    expect(
      (await plugins.run('eu.contar', 'contar')).failure,
      PluginFailure.stopped,
    );
    expect(opened, hasLength(1));
  });

  test('Dado um plugin ligado, Quando os arquivos mudam com o Quill aberto, '
      'Então o comando não roda, e ele espera a pessoa', () async {
    await run((_) async {});
    File('${plugins.store.folderOf('eu.contar').path}/plugin.lua')
        .writeAsStringSync('outra coisa');
    final r = await plugins.run('eu.contar', 'contar');
    expect(r.failure, PluginFailure.changed);
    expect(opened.single.killed, isTrue);
    expect(plugins.plugins.single.on, isFalse);
    plugins.enable(plugins.current('eu.contar'));
    expect((await plugins.run('eu.contar', 'contar')).ok, isTrue);
  });

  test('o código vai uma vez só por processo', () async {
    await run((_) async {});
    await plugins.run('eu.contar', 'contar');
    expect(opened.single.names, ['eu.contar/plugin.lua']);
  });

  test('as mensagens ficam na memória, só as últimas', () async {
    await run((p) async {
      for (var i = 0; i < 60; i++) {
        p.say('linha $i');
      }
    });
    expect(plugins.messagesOf('eu.contar'), hasLength(50));
    expect(plugins.messagesOf('eu.contar').last, 'linha 59');
  });

  test('Dado o registro ligado, Quando um plugin de fora roda e falha, Então '
      'nem o id nem o nome dele aparecem', () async {
    diagnostics = DiagnosticLog.start(Directory('${h.dir.path}/d'));
    addTearDown(() {
      diagnostics?.end();
      diagnostics = null;
    });
    diagnostics!.command('plugin:eu.contar/contar');
    await run((p) => p.ask('doc.uno'));
    final text = File('${h.dir.path}/d/atual.log').readAsStringSync();
    expect(text, contains('comando plugin\n'));
    expect(text, contains('plugin-falhou'));
    for (final s in ['contar', 'Contador', 'uno', 'Pessoa']) {
      expect(text, isNot(contains(s)));
    }
  });
}
