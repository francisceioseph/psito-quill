// O registro de diagnóstico (D-118): desligado por padrão, sem nada da pessoa,
// e só com as sessões que tiveram um problema.
import 'dart:io';

import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:psito_quill/src/commands/command_registry.dart';
import 'package:psito_quill/src/diagnostics/diagnostic_hooks.dart';
import 'package:psito_quill/src/diagnostics/diagnostic_log.dart';
import 'package:psito_quill/src/kit/quill_kit.dart';
import 'package:psito_quill/src/settings/settings.dart';

/// O que nunca pode aparecer: o nome, o caminho, o livro, o texto.
const secrets = [
  'Francisco',
  'francisco',
  '/home',
  'Dustland',
  'Kaelen',
  'a pedra trabalhada',
  '.odt',
];

void main() {
  late Directory dir;
  setUp(() {
    dir = Directory(
      '${Directory.systemTemp.createTempSync('quill-diag-').path}/d',
    );
  });
  tearDown(() {
    diagnostics?.end();
    diagnostics = null;
    dir.parent.deleteSync(recursive: true);
  });
  File current() => File('${dir.path}/atual.log');
  File kept(int n) => File('${dir.path}/problema-$n.log');
  DiagnosticLog start() =>
      diagnostics = DiagnosticLog.start(dir, appVersion: '0.29.1')!;

  test('começa desligado, e a preferência é guardada', () {
    final f = File('${dir.parent.path}/preferencias.json');
    expect(Settings(f).diagnosticLog, isFalse);
    expect(diagnostics, isNull);
    Settings(f).diagnosticLog = true;
    expect(Settings(f).diagnosticLog, isTrue);
  });

  test('desligado, nenhum arquivo nasce', () {
    logKitEvent(const SaveFailed('/home/francisco/x.odt'));
    setDiagnostics(false, dir: dir);
    expect(dir.existsSync(), isFalse);
  });

  test('os erros e o motor entram sem o texto, o caminho ou o nome', () {
    final log = start();
    log
      ..engineReady(
        '{"ProductName":"LibreOffice de Francisco","ProductVersion":"24.2",'
        '"ProductExtension":".7.2","BuildId":"abc"}',
      )
      ..command('arquivo.salvar')
      ..command('/home/francisco/Dustland')
      ..error(
        const FormatException('Kaelen viu a pedra trabalhada', 'Dustland'),
        StackTrace.fromString(
          '#0      jsonDecode (dart:convert/json.dart:1:1)\n'
          '#1      parse (package:psito_quill/src/book/book_io.dart:12:3)\n'
          '#2      main (file:///home/francisco/Dustland/a.dart:3:1)\n'
          '#3      run (package:flutter/src/widgets/binding.dart:9:9)\n',
        ),
      )
      ..error(
        const FileSystemException(
          'não abriu',
          '/home/francisco/Dustland.odt',
          OSError('Kaelen', 28),
        ),
        null,
      );
    const messages = '/home/francisco/Dustland.odt: Kaelen';
    for (final e in <KitEvent>[
      const KitFailed(messages),
      const DocumentOpenFailed(messages),
      const DocumentSaved(messages),
      const SaveFailed(messages),
      const CopyExported(messages, ok: false),
      const FileConverted(1, ok: false, error: messages),
      const Printed(PrintOutcome.failed, error: messages),
      const PluginFinished(ok: false, error: messages),
      const PluginLog(messages),
      const TextSelectionContent(messages),
      const ClipboardRead(ClipboardOrigin.foreign, 'text/plain', messages),
      const OtherKitEvent(1, messages),
    ]) {
      logKitEvent(e);
    }
    final text = current().readAsStringSync();
    for (final s in secrets) {
      expect(text, isNot(contains(s)), reason: s);
    }
    expect(text, contains('inicio quill=0.29.1'));
    expect(text, contains('motor-pronto versao=24.2'));
    expect(text, contains('comando arquivo.salvar'));
    expect(text, contains('comando ?'));
    expect(text, contains('FormatException'));
    expect(text, contains('psito_quill/src/book/book_io.dart:12'));
    expect(text, contains('errno=28'));
    expect(text, contains('nao-salvou'));
    // Cada linha é só o tempo da sessão, a etiqueta e o detalhe: sem data.
    for (final line in text.trim().split('\n')) {
      expect(line, matches(r'^\+\d+ [a-z-]+( .+)?$'));
      expect(line, isNot(matches(r'20\d\d-|\d\d:\d\d:\d\d')));
    }
  });

  test('todo comando do Quill tem um id que o registro aceita', () {
    final ids = RegExp(r"static const \w+ = '([a-z][A-Za-z0-9.]*\.[^']+)';");
    final bad = <String>[];
    final log = start();
    for (final f in Directory(
      'lib/src/commands',
    ).listSync().whereType<File>()) {
      for (final m in ids.allMatches(f.readAsStringSync())) {
        log.command(m[1]!);
        if (current().readAsLinesSync().last.endsWith('?')) bad.add(m[1]!);
      }
    }
    expect(bad, isEmpty);
  });

  test('uma sessão sem problema se apaga ao fechar', () {
    start()
      ..command('arquivo.salvar')
      ..end();
    expect(dir.listSync(), isEmpty);
  });

  test('com um problema (ou marcada pela pessoa), a sessão fica', () {
    start()
      ..event(DiagEvent.marked)
      ..end();
    expect(current().existsSync(), isFalse);
    expect(kept(1).readAsStringSync(), contains('marcado-pela-pessoa'));
    expect(DiagnosticLog.hasKept(dir), isTrue);
    DiagnosticLog.deleteKept(dir);
    expect(DiagnosticLog.hasKept(dir), isFalse);
  });

  test('a sessão que caiu vira um problema na próxima', () {
    dir.createSync(recursive: true);
    current().writeAsStringSync('+0 inicio quill=0.29.1\n+9 comando a.b\n');
    start();
    expect(kept(1).readAsStringSync(), endsWith('a-sessao-caiu\n'));
    expect(current().readAsStringSync(), isNot(contains('comando')));
  });

  test('ficam no máximo cinco, e a mais nova é a 1', () {
    for (var i = 0; i < 7; i++) {
      start()
        ..command('sessao.n$i')
        ..event(DiagEvent.marked)
        ..end();
    }
    expect(dir.listSync(), hasLength(DiagnosticLog.maxKept));
    expect(kept(1).readAsStringSync(), contains('sessao.n6'));
    expect(kept(5).readAsStringSync(), contains('sessao.n2'));
  });

  test('o arquivo tem teto: o começo sai, o fim e a versão ficam', () {
    final log = start();
    for (var i = 0; i < 5000; i++) {
      log.command('teste.comando$i');
    }
    final text = current().readAsStringSync();
    expect(text.length, lessThan(DiagnosticLog.maxBytes + 200));
    expect(text, startsWith('+0 inicio quill=0.29.1'));
    expect(text, contains('teste.comando4999'));
    expect(text, isNot(contains('teste.comando5\n')));
  });

  test('um erro que se repete a cada quadro não enche o arquivo', () {
    final log = start();
    for (var i = 0; i < 1000; i++) {
      log.error(StateError('x'), null);
    }
    expect('erro'.allMatches(current().readAsStringSync()), hasLength(4));
  });

  test('sem onde gravar, o Quill segue sem o registro', () {
    dir.parent.createSync();
    File(dir.path).writeAsStringSync('um arquivo no lugar da pasta');
    expect(DiagnosticLog.start(dir), isNull);
  });

  test('um comando rodado pelo CommandRegistry entra, uma vez, pelo id', () {
    start();
    var runs = 0;
    CommandRegistry()
      ..register(
        Command(
          id: 'arquivo.salvar',
          label: 'Salvar Dustland',
          icon: const IconData(0),
          run: () => runs++,
        ),
      )
      ..run('arquivo.salvar');
    expect(runs, 1);
    final text = current().readAsStringSync();
    expect('comando arquivo.salvar'.allMatches(text), hasLength(1));
    expect(text, isNot(contains('Dustland')));
  });
}
