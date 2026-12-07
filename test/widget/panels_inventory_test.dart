// O inventário dos painéis (Etapa 8 dos ajustes, Fase 1). Ele MEDE e imprime;
// não confere nada. Fica fora do ./test.sh (a tag `inventario`, no
// dart_test.yaml):
//   flutter test --run-skipped --tags inventario
@Tags(['inventario'])
library;

import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:psito_quill/src/app.dart';
import 'package:psito_quill/src/book/book.dart';
import 'package:psito_quill/src/book/book_io.dart';
import 'package:psito_quill/src/kit/quill_kit.dart';
import 'package:psito_quill/src/ui/atoms/w_dropdown.dart';
import 'package:psito_quill/src/ui/atoms/w_label.dart';
import 'package:psito_quill/src/ui/atoms/w_text_field.dart';
import 'package:psito_quill/src/ui/molecules/measure_field.dart';
import 'package:psito_quill/src/ui/organisms/nav_rail.dart';
import 'package:psito_quill/src/ui/molecules/style_card.dart';
import 'package:psito_quill/src/ui/organisms/binder_panel.dart';
import 'package:psito_quill/src/ui/organisms/changes_panel.dart';
import 'package:psito_quill/src/ui/organisms/comments_panel.dart';
import 'package:psito_quill/src/ui/organisms/document_view.dart';
import 'package:psito_quill/src/ui/organisms/file_panel.dart';
import 'package:psito_quill/src/ui/organisms/find_panel.dart';
import 'package:psito_quill/src/ui/organisms/inspector.dart';
import 'package:psito_quill/src/ui/organisms/notes_panel.dart';
import 'package:psito_quill/src/ui/organisms/outline_panel.dart';
import 'package:psito_quill/src/ui/organisms/styles_panel.dart';
import 'package:psito_quill/src/ui/pages/editor_page.dart';
import 'package:psito_quill/src/ui/templates/editor_template.dart';
import 'package:psito_quill/src/ui/templates/ui_zoom.dart';
import 'package:psito_quill/src/ui/tokens/themes/themes.dart';

import '../support/harness.dart';
import '../support/odt_stub.dart';
import '../support/real_fonts.dart';
import 'helpers.dart';

void main() {
  setUpAll(loadRealFonts);

  /// Os estouros de layout vistos desde a última leitura.
  final overflows = <String>[];

  /// Roda [body] juntando os erros do Flutter em vez de falhar neles. O
  /// tratador volta antes do fim do teste, como o Flutter exige.
  Future<void> watching(Future<void> Function() body) async {
    final before = FlutterError.onError;
    FlutterError.onError = (d) {
      // A primeira linha e o widget que estourou, quando o Flutter o diz.
      final full = d.toString();
      final at = RegExp(r'[a-z_0-9]+\.dart:\d+').firstMatch(full)?[0] ?? '';
      overflows.add('${d.exceptionAsString().split('\n').first} $at');
    };
    try {
      await body();
    } finally {
      FlutterError.onError = before;
    }
  }

  String takeOverflows() {
    final text = overflows.isEmpty
        ? 'sem estouro'
        : '${overflows.length} erro(s): ${overflows.toSet().join(' | ')}';
    overflows.clear();
    return text;
  }

  String makeBook(Harness h) {
    final dir = '${h.dir.path}/Teste.psitobook';
    createBookDir(dir);
    File('test/fixtures/capitulo-curto.odt')
        .copySync('$dir/capitulos/001-abertura.odt');
    writeBook(
      dir,
      Book(
        title: 'Um livro de teste',
        nodes: [
          BookNode(
            id: 'a',
            kind: BookNodeKind.chapter,
            title: 'Abertura',
            file: 'capitulos/001-abertura.odt',
            words: 2000,
            scenes: ['A estrada vazia', 'O vento parou'],
          ),
        ],
      ),
    );
    // As notas são documentos (D-114): a ficha no livro.json, o corpo num ODT.
    Directory('$dir/notas').createSync(recursive: true);
    writeOdtStub('$dir/notas/ana.odt', [
      '- Ano 1: sai de casa, ver [[Abertura]] e [[Bruno]]\n',
    ]);
    writeOdtStub('$dir/notas/bruno.odt', ['Amigo de [[Ana]].']);
    writeBook(
      dir,
      readBook(dir)
        ..notes.addAll([
          BookNote(
            id: 'n1',
            name: 'Ana',
            kind: NoteKind.timeline,
            aliases: const ['A viajante', 'Aninha'],
            file: 'notas/ana.odt',
          ),
          BookNote(
            id: 'n2',
            name: 'Bruno',
            kind: NoteKind.character,
            file: 'notas/bruno.odt',
          ),
        ]),
    );
    return dir;
  }

  Future<Harness> pumpApp(
    WidgetTester tester, {
    String theme = 'claro',
    Size size = const Size(1366, 768),
    double scale = 1,
    bool book = true,
  }) async {
    await tester.binding.setSurfaceSize(size);
    addTearDown(() => tester.binding.setSurfaceSize(null));
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = size;
    addTearDown(tester.view.reset);
    tester.platformDispatcher.localesTestValue = [const Locale('pt', 'BR')];
    addTearDown(tester.platformDispatcher.clearLocalesTestValue);

    final h = Harness();
    addTearDown(h.dispose);
    h.settings
      ..useTheme(theme)
      ..uiScale = scale
      ..inspector = false;
    h.kit.bodyParagraphs = ['O gato.', 'O cachorro.'];
    h.kit.comments.add(
      DocComment(
        id: '1',
        author: 'Ana',
        text: 'Rever este trecho.',
        date: DateTime(2026, 1, 2, 10),
      ),
    );
    h.kit.changes.add(
      const TrackedChange(
        index: 1,
        kind: TrackedChangeKind.insert,
        description: 'Inserir “um”',
      ),
    );
    await tester.pumpWidget(
      QuillApp(
        workspace: h.workspace,
        settings: h.settings,
        window: h.window,
        showMemory: false,
      ),
    );
    if (book) {
      final dir = makeBook(h);
      await tester.runAsync(() => h.workspace.openPath(dir));
    }
    h.doc.open('/livro/cap.odt');
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));
    return h;
  }

  // O estado da página é privado: o inventário chama as ações dele.
  dynamic page(WidgetTester tester) => tester.state(find.byType(EditorPage));

  /// "arquivo.dart:linha" de onde o widget foi criado.
  String origin(Element e) {
    final json = e.toDiagnosticsNode().toJsonMap(
      InspectorSerializationDelegate(service: WidgetInspectorService.instance),
    );
    final at = json['creationLocation'] as Map<String, Object?>?;
    if (at == null) return '?';
    return '${(at['file']! as String).split('/').last}:${at['line']}';
  }

  /// Cada texto à vista dentro de [panel]: o tamanho, o peso e a origem.
  void printTexts(WidgetTester tester, Finder panel) {
    final seen = <String>{};
    for (final e
        in find
            .descendant(of: panel, matching: find.byType(RichText))
            .evaluate()) {
      final rich = e.widget as RichText;
      final style = rich.text.style;
      final text = rich.text.toPlainText().replaceAll('\n', ' ');
      // Os ícones são texto de uma fonte de símbolos: ficam de fora.
      if (text.isEmpty || (style?.fontFamily ?? '').contains('Symbols')) {
        continue;
      }
      Element? label;
      Element? parent;
      e.visitAncestorElements((a) {
        parent ??= origin(a).startsWith('text.dart') ? null : a;
        if (a.widget is WLabel) label = a;
        return label == null;
      });
      final from = label != null
          ? 'WLabel ${origin(label!)}${' ${(label!.widget as WLabel).role.name}'}'
          : origin(parent ?? e);
      final line =
          '    ${style?.fontSize}/${style?.fontWeight?.value}  $from  "${text.length > 32 ? '${text.substring(0, 32)}…' : text}"';
      if (seen.add(line)) debugPrint(line);
    }
  }

  /// Os oito painéis: como abrir cada um e o tipo dele.
  final panels = <String, (Type, Future<void> Function(WidgetTester, Harness))>{
    'fichário': (
      BinderPanel,
      (tester, h) async {
        // Abrir um livro já abre o fichário.
        if (find.byType(BinderPanel).evaluate().isEmpty) {
          page(tester).toggleBinder();
        }
        await tester.pumpAndSettle();
        await tester.tap(find.text('Abertura').last);
        await tester.pumpAndSettle();
      },
    ),
    'notas (a nota aberta)': (
      NotesPanel,
      (tester, h) async {
        page(tester).toggleNotes();
        await tester.pumpAndSettle();
        h.workspace.openNote(h.workspace.book.noteById('n1')!);
        await tester.pumpAndSettle();
      },
    ),
    'estrutura': (
      OutlinePanel,
      (tester, h) async {
        page(tester).toggleOutline();
        await tester.pumpAndSettle();
      },
    ),
    'localizar': (
      FindPanel,
      (tester, h) async {
        page(tester).openFind(replace: true);
        await tester.pumpAndSettle();
      },
    ),
    'estilos': (
      StylesPanel,
      (tester, h) async {
        page(tester).toggleStylesPanel();
        await tester.pumpAndSettle();
      },
    ),
    'comentários': (
      CommentsPanel,
      (tester, h) async {
        page(tester).toggleComments();
        await tester.pumpAndSettle(const Duration(milliseconds: 400));
      },
    ),
    'alterações': (
      ChangesPanel,
      (tester, h) async {
        page(tester).toggleChanges();
        await tester.pumpAndSettle(const Duration(milliseconds: 400));
      },
    ),
    'formatar': (
      Inspector,
      (tester, h) async {
        h.settings.inspector = true;
        await tester.pumpAndSettle();
      },
    ),
  };

  for (final theme in ['claro', 'classico97']) {
    for (final MapEntry(key: name, value: (type, open)) in panels.entries) {
      testWidgets('textos: $name, tema $theme', (tester) async {
        await watching(() async {
          final h = await pumpApp(tester, theme: theme);
          await open(tester, h);
          debugPrint('\n== $name ($theme) · ${takeOverflows()}');
          printTexts(tester, find.byType(type));
        });
      });
    }
  }

  testWidgets('os campos nas larguras 240, 280, 320 e 480', (tester) async {
    await watching(() async {
      for (final MapEntry(key: name, value: (type, open)) in panels.entries) {
        final h = await pumpApp(tester);
        await open(tester, h);
        final panel = tester.widget(find.byType(type));
        for (final width in [240.0, 280.0, 320.0, 480.0]) {
          takeOverflows();
          // O painel sozinho, na largura pedida.
          await tester.pumpWidget(
            themed(
              Align(
                alignment: Alignment.topLeft,
                child: SizedBox(width: width, height: 700, child: panel),
              ),
              claro,
            ),
          );
          await tester.pump();
          if (name.startsWith('notas')) {
            h.workspace.openNote(h.workspace.book.noteById('n1')!);
            await tester.pump();
          }
          final fields = <String>[];
          for (final t in [WTextField, WDropdown, MeasureField]) {
            final f = find.byWidgetPredicate(
              (w) => switch (t) {
                const (WTextField) => w is WTextField,
                const (MeasureField) => w is MeasureField,
                _ => w is WDropdown,
              },
            );
            for (final e in f.evaluate()) {
              final w = e.widget;
              final label = switch (w) {
                WTextField() => w.label,
                MeasureField() => w.label,
                WDropdown() => w.label,
                _ => '',
              };
              fields.add(
                '$t "$label" ${tester.getSize(find.byWidget(w)).width.toStringAsFixed(1)}',
              );
            }
          }
          if (name == 'formatar') {
            await tester.pumpWidget(
              themed(
                Align(
                  alignment: Alignment.topLeft,
                  child: SizedBox(
                    width: width,
                    height: 700,
                    child: Inspector(
                      doc: h.doc,
                      commands: (panel as Inspector).commands,
                      reveal: false,
                      part: InspectorPart.paragraph,
                      sectionsInRail: true,
                    ),
                  ),
                ),
                claro,
              ),
            );
            await tester.pump();
            for (final e in find.byType(MeasureField).evaluate()) {
              final field = find.descendant(
                of: find.byWidget(e.widget),
                matching: find.byType(WTextField),
              );
              final painter = TextPainter(
                text: const TextSpan(
                  text: '-1,25',
                  style: TextStyle(fontFamily: 'Roboto', fontSize: 14),
                ),
                textDirection: TextDirection.ltr,
              )..layout();
              fields.add(
                'recuo "${(e.widget as MeasureField).label}" campo ${tester.getSize(find.byWidget(e.widget)).width.toStringAsFixed(1)}, '
                'caixa ${tester.getSize(field).width.toStringAsFixed(1)}, '
                'texto útil ${(tester.getSize(field).width - 16).toStringAsFixed(1)}, '
                '"-1,25" pede ${painter.width.toStringAsFixed(1)}',
              );
            }
          }
          debugPrint(
            '\n== campos: $name em $width · ${takeOverflows()}\n    ${fields.join('\n    ')}',
          );
        }
        await tester.pumpWidget(const SizedBox());
      }
    });
  });

  testWidgets('as Preferências com a interface em 200 %, em 1366×768', (
    tester,
  ) async {
    await watching(() async {
      for (final scale in [1.0, 2.0]) {
        await pumpApp(tester, scale: scale, book: false);
        page(tester).openFilePanel();
        await tester.pumpAndSettle();
        // Numa janela baixa, a lista dos bastidores precisa rolar.
        await tester.scrollUntilVisible(
          find.text('Preferências'),
          60,
          scrollable: find
              .descendant(
                of: find.byType(FilePanel),
                matching: find.byType(Scrollable),
              )
              .first,
        );
        await tester.ensureVisible(find.text('Preferências').first);
        await tester.pumpAndSettle();
        await tester.tap(find.text('Preferências').first);
        await tester.pumpAndSettle();
        debugPrint(
          '\n== preferências em $scale: ao entrar · ${takeOverflows()}',
        );
        for (final section in [
          'Geral',
          'Aparência',
          'Acessibilidade',
          'Privacidade',
          'Acesso rápido',
          'Atalhos de teclado',
        ]) {
          await tester.ensureVisible(find.text(section).last);
          await tester.tap(find.text(section).last, warnIfMissed: false);
          await tester.pumpAndSettle();
          debugPrint('    $section: ${takeOverflows()}');
        }
        await tester.pumpWidget(const SizedBox());
      }
    });
  });

  testWidgets('a página com os dois painéis em 480, 1366 a 150 %', (
    tester,
  ) async {
    await watching(() async {
      await tester.binding.setSurfaceSize(const Size(1366, 768));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      takeOverflows();
      for (final width in [240.0, 280.0, 480.0]) {
        const body = Key('página');
        await tester.pumpWidget(
          themed(
            UiZoom(
              zoom: 1.5,
              child: EditorTemplate(
                top: const SizedBox(height: 40),
                rail: const SizedBox(width: NavRail.width),
                leftPanel: SizedBox(width: width),
                sidePanel: SizedBox(width: width),
                rightRail: const SizedBox(width: NavRail.width),
                body: const SizedBox.expand(key: body),
              ),
            ),
            claro,
          ),
        );
        await tester.pump();
        debugPrint(
          '\n== dois painéis de $width, 1366 a 150 % (${(1366 / 1.5).toStringAsFixed(1)} lógicos, trilhos ${NavRail.width} cada): '
          'a página tem ${tester.getSize(find.byKey(body)).width.toStringAsFixed(1)} · ${takeOverflows()}',
        );
      }
    });
  });

  testWidgets('a área visível num arrastar de 20 passos', (tester) async {
    final h = await pumpApp(tester, book: false);
    h.settings.inspector = true;
    await tester.pumpAndSettle();
    final perStep = <int>[];
    var before = h.kit.viewports.length;
    final start = tester.getSize(find.byType(DocumentView)).width;
    // A página encolhe 4 px por quadro, como num arrastar de 80 px: o caminho
    // do motor é o mesmo (o LayoutBuilder do DocumentView).
    for (var i = 1; i <= 20; i++) {
      await tester.binding.setSurfaceSize(Size(1366 - 4.0 * i, 768));
      tester.view.physicalSize = Size(1366 - 4.0 * i, 768);
      await tester.pump(const Duration(milliseconds: 16));
      perStep.add(h.kit.viewports.length - before);
      before = h.kit.viewports.length;
    }
    final end = tester.getSize(find.byType(DocumentView)).width;
    await tester.pump(const Duration(seconds: 1));
    debugPrint(
      '\n== área visível em 20 passos (a página de $start para $end): '
      'por quadro $perStep, total ${perStep.fold(0, (a, b) => a + b)}, '
      'depois de parar +${h.kit.viewports.length - before}',
    );
  });

  for (final (theme, comfortable) in [
    ('claro', false),
    ('claro', true),
    ('classico97', false),
  ]) {
    testWidgets('o cartão de estilo: $theme, confortável $comfortable', (
      tester,
    ) async {
      await watching(() async {
        final h = await pumpApp(tester, theme: theme, book: false);
        h.settings.comfortable = comfortable;
        await tester.pumpAndSettle();
        void report(String where) {
          final cards = find.byType(StyleCard).evaluate().toList();
          debugPrint(
            '\n== cartões ($where, $theme, confortável $comfortable): ${cards.length} · ${takeOverflows()}',
          );
          var cut = 0;
          final lines = <String>{};
          for (final e in cards) {
            final card = e.widget as StyleCard;
            final box = find.byWidget(card);
            final name = find.descendant(
              of: box,
              matching: find.text(card.name),
            );
            final sample = find.descendant(
              of: box,
              matching: find.text(card.sample.text),
            );
            final style = tester.widget<Text>(name.last).style!;
            final paragraph = tester.renderObject<RenderParagraph>(
              find.descendant(of: name.last, matching: find.byType(RichText)),
            );
            if (paragraph.didExceedMaxLines) cut++;
            final bottom = tester.getRect(name.last).bottom;
            lines.add(
              '    cartão ${tester.getSize(box).width}×${tester.getSize(box).height}: '
              'amostra ${tester.getSize(sample.first).height.toStringAsFixed(1)} (escala ${card.sample.scale.toStringAsFixed(2)}) + '
              'nome ${tester.getSize(name.last).height.toStringAsFixed(1)} (letra ${style.fontSize}); '
              'folga embaixo ${(tester.getRect(box).bottom - bottom).toStringAsFixed(1)}; '
              '"${card.name}"${paragraph.didExceedMaxLines ? ' CORTADO' : ''}',
            );
          }
          debugPrint(
            '${lines.join('\n')}\n    nomes cortados: $cut de ${cards.length}',
          );
        }

        report('faixa');
        page(tester).manageStyles();
        await tester.pumpAndSettle();
        report('faixa + janela dos estilos');
      });
    });
  }
}
