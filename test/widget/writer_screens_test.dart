// As telas de quem escreve um livro longo, desenhadas pelo Flutter em PNG (sem
// capturar a tela de ninguém): build/telas/<tema>-<tela>.png. Só desenha, para
// olhar; fica fora do ./test.sh. Para refazer:
//   flutter test --run-skipped --tags telas
@Tags(['telas'])
library;

import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_symbols_icons/symbols.dart';
import 'package:psito_quill/src/app.dart';
import 'package:psito_quill/src/commands/command_registry.dart';
import 'package:psito_quill/src/document/document_controller.dart';
import 'package:psito_quill/src/kit/quill_kit.dart';
import 'package:psito_quill/src/ui/organisms/binder_panel.dart';
import 'package:psito_quill/src/ui/organisms/classic_bars.dart';
import 'package:psito_quill/src/ui/organisms/file_panel.dart';
import 'package:psito_quill/src/ui/organisms/notice_layer.dart';
import 'package:psito_quill/src/ui/organisms/ribbon.dart';

import '../support/harness.dart';
import '../support/screens.dart'
    show addProposals, addReviewSample, fakeAi, hoverReview;
import '../support/real_fonts.dart';
import '../support/writer_book.dart';

final _root = GlobalKey();

Future<void> _shot(WidgetTester tester, String name) async {
  final box =
      _root.currentContext!.findRenderObject()! as RenderRepaintBoundary;
  await tester.runAsync(() async {
    final image = await box.toImage();
    final png = await image.toByteData(format: ui.ImageByteFormat.png);
    File('build/telas/$name.png')
      ..createSync(recursive: true)
      ..writeAsBytesSync(png!.buffer.asUint8List());
    image.dispose();
  });
}

Future<void> _settle(WidgetTester tester) async {
  for (var i = 0; i < 4; i++) {
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 60)),
    );
    await tester.pump(const Duration(milliseconds: 400));
  }
}

CommandRegistry _commands(WidgetTester tester) =>
    (tester.widget(
          find
              .byWidgetPredicate((w) => w is Ribbon || w is ClassicMenuBar)
              .first,
        ) as dynamic).commands
        as CommandRegistry;

void main() {
  setUpAll(() async {
    await loadRealFonts();
    final icons = Directory(
      '${Platform.environment['HOME']}/.pub-cache/hosted/pub.dev',
    ).listSync().firstWhere((d) => d.path.contains('material_symbols_icons-'));
    final loader =
        FontLoader('packages/material_symbols_icons/MaterialSymbolsRounded')
          ..addFont(
            File('${icons.path}/lib/fonts/MaterialSymbolsRounded.ttf')
                .readAsBytes()
                .then(ByteData.sublistView),
          );
    await loader.load();
  });

  for (final theme in ['claro', 'escuro', 'classico97', 'classico97Escuro']) {
    testWidgets('telas $theme', (tester) async {
      const size = Size(1366, 768);
      tester.view
        ..devicePixelRatio = 1
        ..physicalSize = size;
      addTearDown(tester.view.reset);
      tester.platformDispatcher.localesTestValue = [const Locale('pt', 'BR')];
      addTearDown(tester.platformDispatcher.clearLocalesTestValue);
      final h = Harness();
      addTearDown(h.dispose);
      h.settings.useTheme(theme);
      h.kit
        ..bodyParagraphs = ['A poeira subia da estrada.', 'Ana contou.']
        ..headings = [(1, 'O poço')];
      h.recents.add(h.file('conto.odt'));
      fakeAi(h);
      await tester.pumpWidget(
        RepaintBoundary(
          key: _root,
          child: QuillApp(
            workspace: h.workspace,
            settings: h.settings,
            window: h.window,
            showMemory: false,
          ),
        ),
      );
      await _settle(tester);
      await _shot(tester, '$theme-01-inicio');
      final dir = writeWriterBook(h.dir.path);
      await tester.runAsync(() => h.workspace.openPath(dir));
      await _settle(tester);
      h.workspace.openChapter(h.workspace.book.book!.findAny('c17')!);
      await _settle(tester);
      await _shot(tester, '$theme-02-capitulo');
      // Uma sinopse comprida e os rascunhos abertos (D-167).
      h.workspace.book.setSynopsis(
        'c17',
        'Os dois jantam no posto velho. O capítulo faz duas coisas ao mesmo '
            'tempo: mostra que Ana confia no Teo, uma semana antes da descida, '
            'e cria o primeiro segredo dela diante dele. O fecho é curto.',
      );
      final binder = find.byType(BinderPanel);
      Finder section(String s) => find.descendant(
        of: binder,
        matching: find.text(theme.startsWith('classico') ? s : s.toUpperCase()),
      );
      await tester.tap(
        find.descendant(
          of: binder,
          matching: find.text(h.workspace.book.book!.findAny('c17')!.title),
        ),
      );
      await tester.tap(section('Rascunhos'));
      await _settle(tester);
      // O escolhido segue inteiro à vista, com a árvore mais baixa.
      final list = find.descendant(
        of: binder,
        matching: find.byType(ReorderableListView),
      );
      final tree = tester.getRect(list);
      final row = tester.getRect(
        find.descendant(
          of: binder,
          matching: find.text(h.workspace.book.book!.findAny('c17')!.title),
        ),
      );
      expect(
        row.top >= tree.top && row.bottom <= tree.bottom,
        isTrue,
        reason: '$row em $tree',
      );
      await _shot(tester, '$theme-02c-detalhes');
      await tester.tap(section('Detalhes'));
      await _settle(tester);
      await _shot(tester, '$theme-02d-sem-detalhes');
      await tester.tap(section('Detalhes'));
      await tester.tap(section('Rascunhos'));
      await _settle(tester);
      // A lista rolou para mostrar o escolhido: volta às pastas.
      tester.widget<ReorderableListView>(list).scrollController!.jumpTo(0);
      await _settle(tester);
      // As partes recolhidas (D-156).
      final folders = find.byIcon(Symbols.folder_rounded);
      await tester.tap(folders.first, buttons: kSecondaryButton);
      await _settle(tester);
      await tester.tap(find.text('Recolher todas as partes'));
      await _settle(tester);
      await _shot(tester, '$theme-02b-partes');
      await tester.tap(folders.first, buttons: kSecondaryButton);
      await _settle(tester);
      await tester.tap(find.text('Expandir todas as partes'));
      await _settle(tester);

      Future<void> command(String id, String shot, {bool again = true}) async {
        _commands(tester).run(id);
        await _settle(tester);
        await _shot(tester, '$theme-$shot');
        if (again) {
          _commands(tester).run(id);
          await _settle(tester);
        }
      }

      Future<void> dialog(String id, String shot) async {
        await command(id, shot, again: false);
        await tester.sendKeyEvent(LogicalKeyboardKey.escape);
        await _settle(tester);
      }

      await command('livro.batidas', '03-batidas');
      await command('livro.roteiro', '04-roteiro');
      await command('livro.cortica', '05-cortica');
      await command('livro.notas', '06-notas', again: false);
      h.workspace.openNote(h.workspace.book.noteById('n0')!);
      await _settle(tester);
      await _shot(tester, '$theme-07-ficha');
      h.workspace.openChapter(h.workspace.book.book!.findAny('c17')!);
      await _settle(tester);
      h.kit.comments.add(
        DocComment(
          id: '1',
          author: 'Ana',
          text: 'Rever este trecho.',
          date: DateTime(2026, 1, 2, 10),
        ),
      );
      await command('revisar.comentarios', '08-comentarios', again: false);
      // Um comentário comprido, fechado e aberto.
      const said =
          'O cachorro aparece aqui sem ter entrado na cena, e o leitor vai '
          'voltar a página para procurar. Talvez baste uma linha antes. ';
      h.doc.insertComment(said * 6);
      await _settle(tester);
      await _shot(tester, '$theme-09d-comentario');
      await tester.tap(find.text('Mostrar tudo').first);
      await _settle(tester);
      await _shot(tester, '$theme-09e-comentario-aberto');
      addReviewSample(h, why: said * 3);
      h.kit.emitState('.uno:AcceptAllTrackedChanges', 'enabled');
      h.doc.refreshSnapshot();
      await _settle(tester);
      await command('revisar.alteracoes', '09b-alteracoes', again: false);
      h.doc.pickReview(h.doc.review[1]);
      await _settle(tester);
      final mouse = await hoverReview(tester, h, const Offset(3000, 3400));
      await _shot(tester, '$theme-09c-escolhida');
      await tester.tap(find.text('Mostrar tudo').last);
      await _settle(tester);
      await _shot(tester, '$theme-09f-motivo-aberto');
      await mouse.removePointer();
      await command('editar.substituir', '09-localizar', again: false);
      await tester.sendKeyEvent(LogicalKeyboardKey.escape);
      await _settle(tester);
      addProposals(h);
      await _settle(tester);
      await dialog('ferramentas.propostasIa', '09g-propostas');
      await dialog('livro.metas', '10-metas');
      await dialog('livro.compilar', '11-compilar');
      await dialog('livro.instantaneos', '12-instantaneos');
      await dialog('exibir.paleta', '13-paleta');
      await command('arquivo.painel', '14-arquivo', again: false);
      await tester.scrollUntilVisible(
        find.text('Preferências'),
        200,
        scrollable: find
            .descendant(
              of: find.byType(FilePanel),
              matching: find.byType(Scrollable),
            )
            .first,
      );
      await tester.tap(find.text('Preferências').first);
      await _settle(tester);
      await _shot(tester, '$theme-15-preferencias');
      await tester.tap(find.text('Privacidade').last, warnIfMissed: false);
      await _settle(tester);
      await _shot(tester, '$theme-16-privacidade');
      await tester.tap(find.text('Integração com IA').last);
      await _settle(tester);
      await _shot(tester, '$theme-16b-ia');
      await tester.sendKeyEvent(LogicalKeyboardKey.escape);
      await _settle(tester);
      // Os avisos (D-168): no canto, e no painel que os guarda.
      final notices = tester
          .widget<NoticeLayer>(find.byType(NoticeLayer))
          .center;
      h.doc.notice('3 separadores de cena convertidos.');
      h.doc.notice('3 separadores de cena convertidos.');
      notices
        ..post(
          'Não foi possível salvar O poço: o disco está cheio',
          problem: true,
        )
        ..post(
          'A IA sugeriu mudanças em 3 parágrafos de “O poço”.',
          actionLabel: 'Ver',
          action: () {},
        );
      await _settle(tester);
      await _shot(tester, '$theme-18-aviso');
      await command('exibir.notificacoes', '19-notificacoes');
      await command('exibir.zen', '17-zen', again: false);
    });
  }
}
