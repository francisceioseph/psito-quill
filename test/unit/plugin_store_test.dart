// O plugin.json e a pasta dos plugins (Fase 5, Etapa 3, D-122).
import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:psito_quill/src/plugins/plugin_manifest.dart';
import 'package:psito_quill/src/plugins/plugin_store.dart';

import '../support/plugin_stub.dart';

Matcher refused(PluginProblem p) =>
    throwsA(isA<PluginRefused>().having((e) => e.problem, 'problem', p));

void main() {
  late Directory tmp;
  late PluginStore store;
  setUp(() {
    tmp = Directory.systemTemp.createTempSync('quill-plugins-');
    store = PluginStore(
      Directory('${tmp.path}/plugins'),
      File('${tmp.path}/plugins.json'),
    );
  });
  tearDown(() => tmp.deleteSync(recursive: true));

  Directory folder(String name) => Directory('${tmp.path}/$name');
  PluginFiles read(Map<String, Object?> manifest, [String name = 'origem']) =>
      PluginStore.read(Directory(writePlugin(folder(name), manifest)));

  group('o manifesto', () {
    PluginManifest parse(Map<String, Object?> m) =>
        PluginManifest.parse(jsonEncode(m));

    test('completo', () {
      final m = parse(manifestJson(permissions: ['livro:ler', 'guardar']));
      expect(m.id, 'eu.contar');
      expect(m.permissions, {PluginPermission.readBook, PluginPermission.keep});
      expect(m.commandId(m.commands.single), 'plugin:eu.contar/contar');
    });

    test('um caminho, um espaço ou uma maiúscula no id: recusa', () {
      for (final id in [
        '../fora', '/etc', 'a/b', 'a..b', '.a', 'a.', 'A', 'a b', '', 'á',
        'a\n', 7, 'x' * 65, //
      ]) {
        expect(
          () => parse(manifestJson(id: id)),
          refused(PluginProblem.badId),
          reason: '$id',
        );
        expect(
          () => parse(
            manifestJson(
              commands: [
                {'id': id, 'nome': 'x'},
              ],
            ),
          ),
          refused(PluginProblem.badId),
          reason: 'comando $id',
        );
      }
    });

    test('outra versão da API: recusa, mesmo com campos que não conheço', () {
      expect(() => parse({'api': 2}), refused(PluginProblem.otherApi));
    });

    test('dois comandos com o mesmo id: recusa', () {
      const c = {'id': 'a', 'nome': 'A'};
      expect(
        () => parse(manifestJson(commands: [c, c])),
        refused(PluginProblem.repeatedId),
      );
    });

    test('uma permissão que não existe: recusa', () {
      for (final p in ['rede', 'documento', 3, null]) {
        expect(
          () => parse(manifestJson(permissions: [p])),
          refused(PluginProblem.unknownPermission),
        );
      }
    });

    test('um campo que falta, ou de outro tipo: recusa', () {
      for (final key in manifestJson().keys) {
        for (final v in [null, <String, Object?>{}]) {
          expect(
            () => parse({...manifestJson(), key: v}),
            throwsA(isA<PluginRefused>()),
            reason: '$key: $v',
          );
        }
      }
      for (final text in ['', '[]', '1', '{']) {
        expect(
          () => PluginManifest.parse(text),
          refused(PluginProblem.badManifest),
        );
      }
    });

    test('os textos ficam numa linha, curtos e sem marcas escondidas', () {
      final m = parse(manifestJson(name: 'Sal\u202Eva\n\n  tudo\u0007'));
      expect(m.name, 'Salva tudo');
      expect(plainLine('😀' * 50, 60).length, lessThanOrEqualTo(120));
      expect(plainLine('a' * 99, 60), hasLength(60));
      expect(plainText('um\ndois', 60), 'um\ndois');
    });
  });

  group('instalar', () {
    test('copia, começa desligado, liga, desliga e remove', () {
      File('${folder('origem').path}/notas/leia.md')
        ..createSync(recursive: true)
        ..writeAsStringSync('oi');
      store.install(read(manifestJson()));
      expect(store.load().single.state, PluginState.off);
      expect(
        File('${tmp.path}/plugins/eu.contar/notas/leia.md').existsSync(),
        isTrue,
      );
      store.setMark('eu.contar', PluginStore.read(folder('origem')).mark);
      expect(store.load().single.state, PluginState.on);
      store.setMark('eu.contar', null);
      expect(store.load().single.state, PluginState.off);
      store.remove('eu.contar');
      expect(store.load(), isEmpty);
      expect(folder('plugins').listSync(), isEmpty);
      expect(folder('origem').existsSync(), isTrue);
    });

    test('Dado um plugin instalado, Quando um arquivo dele muda no disco, '
        'Então ele fica desligado', () {
      final files = read(manifestJson());
      store
        ..install(files)
        ..setMark('eu.contar', files.mark);
      final lua = File('${tmp.path}/plugins/eu.contar/plugin.lua')
        ..writeAsStringSync('psito.log(2)');
      expect(store.load().single.state, PluginState.changed);
      lua.writeAsStringSync('psito.log(1)');
      expect(store.load().single.state, PluginState.on);
      File('${tmp.path}/plugins/eu.contar/novo.txt').writeAsStringSync('');
      expect(store.load().single.state, PluginState.changed);
    });

    test('um id que já está instalado: recusa, e o de antes fica', () {
      store.install(read(manifestJson()));
      expect(
        () => store.install(read(manifestJson(name: 'Outro'), 'b')),
        refused(PluginProblem.repeatedId),
      );
      expect(store.load().single.manifest!.name, 'Contador de falas');
    });

    test('um link, em qualquer lugar da pasta: recusa', () {
      read(manifestJson());
      final link = Link('${folder('origem').path}/senhas')
        ..createSync('/etc/passwd');
      expect(
        () => PluginStore.read(folder('origem')),
        refused(PluginProblem.specialFile),
      );
      link.deleteSync();
      File('${folder('origem').path}/plugin.lua').deleteSync();
      Link('${folder('origem').path}/plugin.lua').createSync('/etc/passwd');
      expect(
        () => PluginStore.read(folder('origem')),
        refused(PluginProblem.specialFile),
      );
    });

    test('uma pasta sem plugin, grande ou com arquivos demais: recusa', () {
      folder('vazia').createSync();
      expect(
        () => PluginStore.read(folder('vazia')),
        refused(PluginProblem.notAPlugin),
      );
      read(manifestJson(), 'a');
      File('${folder('a').path}/x').writeAsBytesSync(List.filled(1 << 20, 0));
      expect(
        () => PluginStore.read(folder('a')),
        refused(PluginProblem.tooBig),
      );
      read(manifestJson(), 'b');
      for (var i = 0; i < 50; i++) {
        File('${folder('b').path}/$i').writeAsStringSync('');
      }
      expect(
        () => PluginStore.read(folder('b')),
        refused(PluginProblem.tooBig),
      );
    });

    test('uma pasta estragada aparece, para dar para remover', () {
      store.install(read(manifestJson()));
      File('${tmp.path}/plugins/eu.contar/plugin.json').writeAsStringSync('{');
      expect(store.load().single.state, PluginState.broken);
      store.remove('eu.contar');
      expect(store.load(), isEmpty);
    });

    test('o plugins.json estragado: todos desligados', () {
      final files = read(manifestJson());
      store
        ..install(files)
        ..setMark('eu.contar', files.mark);
      store.stateFile.writeAsStringSync('[');
      expect(store.load().single.state, PluginState.off);
    });
  });
}
