// O que chega do telefone (D-132): o aviso, e o que não entrou nas
// Preferências, com o texto para copiar.
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:psito_quill/src/app.dart';
import 'package:psito_quill/src/document/system_clipboard.dart';
import 'package:psito_quill/src/sync/phone_service.dart';
import 'package:psito_quill/src/ui/organisms/phone_section.dart';
import 'package:psito_quill_book/merge.dart';
import 'package:psito_quill_sync/packet.dart';

import '../support/harness.dart';
import '../support/screens.dart' show fakePhone;

void main() {
  testWidgets('Dado um pacote com algo que não entrou, então a janela avisa, e '
      'as Preferências mostram o texto e o copiam', (tester) async {
    tester.view.physicalSize = const Size(1400, 1000);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final h = Harness(clipboard: MemoryClipboard());
    addTearDown(h.dispose);
    h.kit.start();
    final phone = fakePhone(h);
    Future<void> show() => tester.pumpWidget(
      QuillApp(
        workspace: h.workspace,
        settings: h.settings,
        window: h.window,
        showMemory: false,
        locale: const Locale('pt'),
      ),
    );
    await show();
    await tester.pumpAndSettle();
    expect(phone.applier, isNotNull, reason: 'a página junta');

    var answer = const <Conflict>[];
    phone.applier = (_, _) async => answer;
    final book = (id: 'l1', dir: '${h.dir.path}/Terra.psitobook');
    ChangePacket packet(String id) => ChangePacket(
      id,
      plans: const [(id: 'c', base: NodePlan(), now: NodePlan(synopsis: 'x'))],
    );
    await tester.runAsync(
      () => phone.applyChanges(book, List.filled(32, 1), packet('a')),
    );
    await tester.pump();
    expect(
      find.text('Veio do telefone: Terra foi atualizado.'),
      findsOneWidget,
    );

    answer = const [Conflict(ConflictKind.synopsis, 'O poço', 'Ana desce.')];
    await tester.runAsync(
      () => phone.applyChanges(book, List.filled(32, 1), packet('b')),
    );
    await tester.pumpAndSettle();
    expect(find.textContaining('uma mudança não entrou'), findsOneWidget);

    final section = PhoneSection(
      service: phone..state = PhoneServiceState.off,
      onCopy: h.doc.clipboard.copyText,
    );
    // Dentro do app, para ter os tokens e a língua.
    final nav = Navigator.of(tester.element(find.byType(Scaffold).first));
    nav.push(MaterialPageRoute<void>(builder: (_) => Material(child: section)));
    await tester.pumpAndSettle();
    expect(find.text('O poço: a sinopse'), findsOneWidget);
    expect(find.text('Ana desce.'), findsOneWidget);
    await tester.tap(find.text('Copiar'));
    expect(
      (h.doc.clipboard as MemoryClipboard).content,
      isA<ForeignText>().having((t) => t.text, 'texto', 'Ana desce.'),
    );
    await tester.tap(find.text('Já vi, limpar a lista'));
    await tester.pumpAndSettle();
    expect(find.text('Ana desce.'), findsNothing);
  });
}
