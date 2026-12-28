// A privacidade (D-041): o perfil do motor trava o que fala para fora, os
// recentes podem ficar só na memória, e só o acerto com o telefone (D-129) abre
// a rede, a local.
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:psito_quill/src/files/recent_files.dart';
import 'package:psito_quill/src/kit/lok/lo_profile.dart';
import 'package:psito_quill/src/settings/settings.dart';
import 'package:psito_quill/src/ui/tokens/themes/themes.dart';

void main() {
  late Directory dir;
  setUp(() => dir = Directory.systemTemp.createTempSync('quill-privacidade-'));
  tearDown(() => dir.deleteSync(recursive: true));

  group('o perfil do motor', () {
    File registry() => File('${dir.path}/user/registrymodifications.xcu');

    test('trava relatório de falha, links de fora, macros e o histórico', () {
      LoProfile(dir).ensureSettings(paperSchemes(builtInThemes));
      final text = registry().readAsStringSync();
      for (final (path, name, value) in LoProfile.privacy) {
        expect(
          text,
          contains(
            '<item oor:path="$path"><prop oor:name="$name" oor:op="fuse"><value>$value</value></prop></item>',
          ),
          reason: name,
        );
      }
      expect(text, contains('"CrashReport"'));
      expect(text, contains('"DisableMacrosExecution"'));
    });

    test('regravado pelo LibreOffice (sem os comentários), não duplica', () {
      final p = LoProfile(dir)..ensureSettings(paperSchemes(builtInThemes));
      final file = registry();
      file.writeAsStringSync(
        file.readAsStringSync().replaceAll(RegExp(r'<!--[^>]*-->\n'), ''),
      );
      p.ensureSettings(paperSchemes(builtInThemes));
      expect('"CrashReport"'.allMatches(file.readAsStringSync()).length, 1);
    });
  });

  group('os recentes', () {
    test('desligado: não grava e apaga o que havia', () {
      final store = File('${dir.path}/recentes.json');
      RecentFiles(store).add('/a.odt');
      expect(store.existsSync(), isTrue);
      final r = RecentFiles(store, keep: false)..add('/b.odt');
      expect(store.existsSync(), isFalse);
      expect(r.paths, ['/b.odt']);
    });

    test('religar grava a lista da sessão', () {
      final store = File('${dir.path}/recentes.json');
      final r = RecentFiles(store, keep: false)..add('/c.odt');
      r.keep = true;
      expect(RecentFiles(store).paths, ['/c.odt']);
      r.keep = false;
      expect(store.existsSync(), isFalse);
    });

    test('a preferência é guardada', () {
      final f = File('${dir.path}/preferencias.json');
      expect(Settings(f).keepRecents, isTrue);
      Settings(f).keepRecents = false;
      expect(Settings(f).keepRecents, isFalse);
    });
  });

  /// O que abre a rede, ou fala com ela por outro nome.
  const network = [
    'HttpClient',
    'HttpServer',
    'WebSocket',
    'Socket.connect',
    'Socket.bind',
    'ServerSocket',
    'RawSocket',
    'RawDatagramSocket',
    'SecureSocket',
    'InternetAddress.lookup',
    'package:http/',
    'dart:html',
  ];

  Map<String, Set<String>> networkIn(String dir) {
    final hits = <String, Set<String>>{};
    for (final f in Directory(dir).listSync(recursive: true)) {
      if (f is! File || !f.path.endsWith('.dart')) continue;
      final text = f.readAsStringSync();
      for (final n in network) {
        if (text.contains(n)) (hits[f.path] ??= {}).add(n);
      }
    }
    return hits;
  }

  test('o código do app não abre a rede', () {
    // O canal da integração com IA (D-155) é um socket do sistema de arquivos.
    const channel = 'lib/src/ai/ai_channel.dart';
    expect(networkIn('lib').keys, [channel]);
    final text = File(channel).readAsStringSync();
    expect(text, contains('InternetAddressType.unix'));
    final reaches = RegExp(r'(?:Socket\.connect|Socket\.bind)\((\w+)');
    expect(reaches.allMatches(text).map((m) => m[1]).toSet(), {'address'});
    expect('InternetAddress('.allMatches(text), hasLength(1));
    expect(networkIn('packages/psito_quill_book/lib'), isEmpty);
    expect(networkIn('apps/bolso/lib'), isEmpty);
  });

  test('o canal do telefone (D-129) é o único com a rede: sem HTTP, sem nomes '
      'da internet, e só quem é do acerto o usa', () {
    const sync = 'packages/psito_quill_sync/lib';
    final hits = networkIn(sync);
    expect(hits.keys, everyElement(startsWith(sync)));
    expect(hits.values.expand((v) => v).toSet(), {
      'Socket.connect',
      'Socket.bind',
      'ServerSocket',
      'RawSocket',
      'SecureSocket',
    });
    final users = [
      for (final f in Directory('lib').listSync(recursive: true))
        if (f is File &&
            f.path.endsWith('.dart') &&
            f.readAsStringSync().contains('package:psito_quill_sync/server'))
          f.path,
    ];
    expect(users, ['lib/src/sync/phone_service.dart']);
  });

  test('o núcleo nativo não abre a rede nem grava arquivo', () {
    // As ferramentas de medição (linux/tools) gravam PPMs: não entram no app.
    // O plugin_process_test tenta abrir a rede para provar que o processo de um
    // plugin não consegue (D-121). O psito-quill-mcp só usa um socket do
    // sistema de arquivos (D-155): o teste a seguir confere.
    final core = Directory('packages/psito_quill_kit/linux');
    final writes = RegExp(
      r'fopen\([^)]*"[wa]|ofstream|<sys/socket\.h>|curl|SAL_LOG_FILE',
    );
    final hits = <String>[];
    for (final f
        in core
            .listSync(recursive: true)
            .whereType<File>()
            .where(
              (f) =>
                  !f.path.contains('/tools/') &&
                  !f.path.endsWith('/test/plugin_process_test.cc') &&
                  !f.path.endsWith('/test/mcp_test.cc') &&
                  !f.path.endsWith('/mcp/main.cc') &&
                  (f.path.endsWith('.cc') || f.path.endsWith('.h')),
            )) {
      final m = writes.firstMatch(f.readAsStringSync());
      if (m != null) hits.add('${f.path}: ${m[0]}');
    }
    expect(hits, isEmpty);
  });

  test('o programa que a IA abre só fala com o socket do Quill (D-155)', () {
    final text = File('packages/psito_quill_kit/linux/mcp/main.cc')
        .readAsStringSync();
    expect(RegExp(r'\bAF_\w+').allMatches(text).map((m) => m[0]).toSet(), {
      'AF_UNIX',
    });
    expect(text, isNot(contains(RegExp(r'netinet|arpa/|netdb|fopen|fstream'))));
  });
}
