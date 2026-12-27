// O telefone falso e o livro dos testes: pastas de verdade, sem o Android.
import 'dart:io';

import 'package:bolso/src/app.dart';
import 'package:bolso/src/library.dart';
import 'package:bolso/src/phone.dart';
import 'package:bolso/src/sync.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:psito_quill_book/book.dart';
import 'package:psito_quill_book/book_io.dart';

import '../../../test/support/odt_stub.dart';

class FakePhone implements Phone {
  FakePhone(this.root);
  final String root;

  /// O que o próximo [pickBook] devolve ou lança.
  Future<BroughtBook?> Function() onPick = () async => null;

  @override
  Future<String> filesDir() async => root;

  @override
  Future<BroughtBook?> pickBook() => onPick();

  @override
  Future<String> deviceName() async => 'Pixel 8';

  /// Se o acerto no fundo está marcado, e o que o sistema chama.
  bool? scheduled;
  Future<void> Function() background = () async {};
  @override
  Future<void> scheduleSync(bool on) async => scheduled = on;
  @override
  void onBackground(Future<void> Function() sync) => background = sync;

  /// O que a câmera do app lê.
  Future<String?> Function() onScan = () async => null;
  @override
  Future<String?> scanCode(ScanTexts texts) => onScan();

  /// Um link que chega (a câmera).
  void Function(String) sendLink = (_) {};

  @override
  void onLink(void Function(String) listener) => sendLink = listener;

  /// Onde o computador se anuncia.
  ({String host, int port})? announced;
  final searched = <String>[];

  @override
  Future<({String host, int port})?> findComputer(String name) async {
    searched.add(name);
    return announced;
  }
}

/// Um `content.xml` com [body] e os estilos de que os testes precisam.
String contentXml(String body) =>
    '<office:document-content><office:automatic-styles>'
    '<style:style style:name="I" style:family="text">'
    '<style:text-properties fo:font-style="italic"/></style:style>'
    '</office:automatic-styles><office:body><office:text>$body'
    '</office:text></office:body></office:document-content>';

const _files = {
  'capitulos/001-a-poeira.odt':
      '<text:h text:outline-level="1">A poeira</text:h>'
      '<text:p>Ana olhou o <text:span text:style-name="I">poço</text:span>'
      '<text:note><text:note-citation>1</text:note-citation><text:note-body>'
      '<text:p>Seco há anos.</text:p></text:note-body></text:note>.</text:p>'
      '<text:p><text:a xlink:href="quill:nota/n1">Teo</text:a></text:p>'
      '<text:p><text:a xlink:href="quill:nota/sumiu">Ninguém</text:a></text:p>',
  'notas/teo.odt': '<text:p>Filho do balseiro.</text:p>',
  'rascunhos/fim.odt': '<text:p>O fim na torre.</text:p>',
};

/// Grava um livro pequeno em [dir]: dois capítulos numa parte, o segundo
/// longo, uma nota e um rascunho.
Book writeSmallBook(String dir, {String title = 'Terra de Poeira'}) {
  createBookDir(dir);
  for (final MapEntry(key: file, value: body) in _files.entries) {
    File('$dir/$file').parent.createSync(recursive: true);
    writeOdtWithContent('$dir/$file', contentXml(body));
  }
  writeOdtStub('$dir/capitulos/002-o-poco.odt', [
    for (var i = 0; i < 200; i++) 'Parágrafo $i do poço.',
  ]);
  final book = Book(
    title: title,
    author: 'F. S.',
    nodes: [
      BookNode(
        id: 'p1',
        kind: BookNodeKind.part,
        title: 'Parte um',
        children: [
          BookNode(
            id: 'c1',
            kind: BookNodeKind.chapter,
            title: 'A poeira',
            file: 'capitulos/001-a-poeira.odt',
            words: 1200,
            label: 1,
            synopsis: 'Ana chega ao poço.',
            beats: [Beat('Ana e [[Teo]] chegam', done: true), Beat('A corda')],
          ),
          BookNode(
            id: 'c2',
            kind: BookNodeKind.chapter,
            title: 'O poço',
            file: 'capitulos/002-o-poco.odt',
            words: 800,
            status: ChapterStatus.done,
          ),
        ],
      ),
    ],
    drafts: [
      BookNode(
        id: 'r1',
        kind: BookNodeKind.chapter,
        title: 'O fim',
        file: 'rascunhos/fim.odt',
      ),
    ],
    notes: [
      BookNote(
        id: 'n1',
        name: 'Teo',
        aliases: ['o Balseiro'],
        file: 'notas/teo.odt',
      ),
    ],
  );
  writeBook(dir, book);
  return book;
}

/// Uma pasta temporária, apagada no fim do teste.
String tempRoot() {
  final d = Directory.systemTemp.createTempSync('bolso-');
  addTearDown(() => d.deleteSync(recursive: true));
  return d.path;
}

/// O app com a biblioteca de [root], já lida.
Future<Library> pumpBolso(
  WidgetTester tester,
  FakePhone phone, {
  PhoneSync Function(Library)? sync,
}) async {
  final library = Library(phone, phone.root)..load();
  await tester.pumpWidget(
    BolsoApp(
      phone: phone,
      library: library,
      sync: sync?.call(library) ?? PhoneSync(phone, library, phone.root),
    ),
  );
  await tester.pumpAndSettle();
  return library;
}

/// O app abre no livro (D-140): a estante fica um voltar atrás.
Future<void> toShelf(WidgetTester tester) async {
  final back = find.byType(BackButton);
  if (back.evaluate().isNotEmpty) {
    await tester.tap(back.last);
  } else {
    // No livro, a estante está no menu do canto (D-149).
    await tester.tap(find.byTooltip('Estante, computador e letra'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Seus livros').last);
  }
  await tester.pumpAndSettle();
}

/// Toca em [f] e espera a leitura abrir.
Future<void> tapAndRead(WidgetTester tester, Finder f) async {
  await tester.ensureVisible(f);
  await tester.pumpAndSettle();
  await tester.tap(f);
  await waitReading(tester);
}

/// Espera a leitura do capítulo, que roda num isolate.
Future<void> waitReading(WidgetTester tester) async {
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 50));
  for (var i = 0; i < 100; i++) {
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 20)),
    );
    await tester.pump(const Duration(milliseconds: 20));
    if (i > 5 && find.byKey(const Key('leitura')).evaluate().isNotEmpty) break;
  }
  await tester.pumpAndSettle();
}

/// Um item do menu do texto. Os que não cabem ficam atrás dos três pontos.
Future<void> tapInMenu(WidgetTester tester, String label) async {
  if (find.text(label).evaluate().isEmpty) {
    await tester.tap(find.byIcon(Icons.more_vert).last);
    await tester.pumpAndSettle();
  }
  await tester.tap(find.text(label));
}
