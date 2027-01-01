// Os avisos na tela (D-168): o canto, o sino e o painel.
import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:psito_quill/src/app.dart';
import 'package:psito_quill/src/document/document_controller.dart';
import 'package:psito_quill/src/notices/notice_center.dart';
import 'package:psito_quill/src/ui/molecules/notice_bell.dart';
import 'package:psito_quill/src/ui/molecules/notice_toast.dart';
import 'package:psito_quill/src/ui/organisms/document_view.dart';
import 'package:psito_quill/src/ui/organisms/notice_layer.dart';
import 'package:psito_quill/src/ui/organisms/notices_panel.dart';

import '../support/harness.dart';

void main() {
  late Harness h;

  Future<NoticeCenter> show(WidgetTester tester, {String? theme}) async {
    tester.view.physicalSize = const Size(1400, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    h = Harness();
    addTearDown(h.dispose);
    if (theme != null) h.settings.useTheme(theme);
    await tester.pumpWidget(
      QuillApp(
        workspace: h.workspace,
        settings: h.settings,
        window: h.window,
        showMemory: false,
        locale: const Locale('pt'),
      ),
    );
    h.doc.open('/livro/cap.odt');
    await tester.pumpAndSettle();
    return tester.widget<NoticeLayer>(find.byType(NoticeLayer)).center;
  }

  Finder inToast(String text) => find.descendant(
    of: find.byType(NoticeToast),
    matching: find.textContaining(text),
  );

  for (final theme in ['claro', 'classico97']) {
    testWidgets('$theme: o aviso fica no canto de cima, não toma o foco, some '
        'sozinho e espera no painel do sino', (tester) async {
      final center = await show(tester, theme: theme);
      final focus = FocusManager.instance.primaryFocus;
      final page = tester.getRect(find.byType(DocumentView));
      center.post('Veio do telefone.');
      await tester.pumpAndSettle();
      final box = tester.getRect(find.byType(NoticeToast));
      expect(box.right, greaterThan(1400 - 40));
      expect(box.top, lessThan(450));
      expect(FocusManager.instance.primaryFocus, focus);
      expect(find.byKey(NoticeBell.dotKey), findsOneWidget);

      await tester.pump(NoticeToast.stays);
      await tester.pump();
      expect(find.byType(NoticeToast), findsNothing);

      await tester.tap(find.bySemanticsLabel('Notificações: 1 não lida'));
      await tester.pumpAndSettle();
      expect(find.byType(NoticesPanel), findsOneWidget);
      expect(find.text('Veio do telefone.'), findsOneWidget);
      expect(find.byKey(NoticeBell.dotKey), findsNothing);
      // Por cima: a página não muda de lugar nem de largura.
      expect(tester.getRect(find.byType(DocumentView)), page);

      await tester.sendKeyEvent(LogicalKeyboardKey.escape);
      await tester.pumpAndSettle();
      expect(find.byType(NoticesPanel), findsNothing);
      expect(FocusManager.instance.primaryFocus?.debugLabel, 'documento');
    });
  }

  testWidgets('Com o mouse por cima, o aviso espera', (tester) async {
    final center = await show(tester);
    center.post('Leia com calma.');
    await tester.pump();
    final mouse = await tester.createGesture(kind: PointerDeviceKind.mouse);
    addTearDown(mouse.removePointer);
    await mouse.addPointer(
      location: tester.getCenter(find.byType(NoticeToast)),
    );
    await tester.pump();
    await tester.pump(NoticeToast.stays * 3);
    expect(find.byType(NoticeToast), findsOneWidget);
    await mouse.moveTo(const Offset(5, 890));
    await tester.pump();
    await tester.pump(NoticeToast.stays);
    await tester.pump();
    expect(find.byType(NoticeToast), findsNothing);
  });

  testWidgets('Salvar falhou: o aviso fica até salvar dar certo; "Salvo" não '
      'vira aviso', (tester) async {
    final center = await show(tester);
    h.kit.failSaves = true;
    h.doc.save();
    await tester.pumpAndSettle();
    expect(inToast('Não foi possível salvar cap.odt'), findsOneWidget);
    await tester.pump(const Duration(minutes: 5));
    expect(inToast('Não foi possível salvar'), findsOneWidget);

    h.kit.failSaves = false;
    h.doc.save();
    await tester.pumpAndSettle();
    expect(find.byType(NoticeToast), findsNothing);
    expect(center.items, hasLength(1), reason: 'só a falha fica no painel');
  });

  testWidgets('O que a barra de status diz não repete no canto; sem a barra, '
      'vai para ele', (tester) async {
    final center = await show(tester);
    h.doc.notice('Exportado.');
    await tester.pumpAndSettle();
    expect(find.byType(NoticeToast), findsNothing);
    expect(center.items.single.text, 'Exportado.');

    h.settings.statusBar = false;
    h.doc.notice('Impresso.');
    await tester.pumpAndSettle();
    expect(inToast('Impresso.'), findsOneWidget);
  });

  testWidgets('No zen só a falha aparece, e o painel aberto se fecha', (
    tester,
  ) async {
    final center = await show(tester);
    final dynamic page = tester.state(
      find.byWidgetPredicate((w) => w.runtimeType.toString() == 'EditorPage'),
    );
    page.toggleNotices();
    await tester.pumpAndSettle();
    page.toggleZen();
    await tester.pumpAndSettle();
    expect(center.open, isFalse);
    center.post('Veio do telefone.');
    await tester.pumpAndSettle();
    expect(find.byType(NoticeToast), findsNothing);
    center.post('Falhou.', problem: true);
    await tester.pumpAndSettle();
    expect(inToast('Falhou.'), findsOneWidget);
  });

  testWidgets('O botão roda e fecha o aviso; o de desfazer não fica no painel, '
      'e Limpar tudo esvazia', (tester) async {
    final center = await show(tester);
    var ran = 0;
    center.post(
      'Batida removida.',
      actionLabel: 'Desfazer',
      action: () => ran++,
      keepsAction: false,
    );
    await tester.pumpAndSettle();
    await tester.tap(
      find.descendant(
        of: find.byType(NoticeToast),
        matching: find.text('Desfazer'),
      ),
    );
    await tester.pumpAndSettle();
    expect(ran, 1);
    expect(find.byType(NoticeToast), findsNothing);

    center.post('A IA propôs.', actionLabel: 'Ver', action: () => ran++);
    await tester.tap(find.byType(NoticeBell));
    await tester.pumpAndSettle();
    Finder inPanel(String t) =>
        find.descendant(of: find.byType(NoticesPanel), matching: find.text(t));
    expect(inPanel('Desfazer'), findsNothing);
    await tester.tap(inPanel('Ver'));
    expect(ran, 2);
    await tester.tap(inPanel('Limpar tudo'));
    await tester.pumpAndSettle();
    expect(find.textContaining('Nada por aqui'), findsOneWidget);
  });
}
