// A janela de salvar do plugin (C2, D-096): o KitFileDialogs leva o
// pickSave ao kit e aplica a regra da extensão com o filtro devolvido.
import 'package:flutter_test/flutter_test.dart';
import 'package:psito_quill/src/files/file_dialogs.dart';
import 'package:psito_quill/src/kit/fake/fake_quill_kit.dart';

import '../support/harness.dart';

void main() {
  late FakeQuillKit kit;
  late FakeFileDialogs reserva;
  late KitFileDialogs dialogs;
  const texto = SaveDialogText(
    title: 'Salvar como',
    accept: 'Salvar',
    cancel: 'Cancelar',
  );
  const rotulos = {
    DocFormat.odt: 'Documento ODF (.odt)',
    DocFormat.docx: 'Documento do Word (.docx)',
  };

  setUp(() {
    kit = FakeQuillKit();
    reserva = FakeFileDialogs();
    dialogs = KitFileDialogs(kit, fallback: reserva);
  });

  Future<String?> salvar() => dialogs.pickSave(
    suggestedName: 'Sem título.odt',
    initialDirectory: '/x',
    labels: rotulos,
    text: texto,
  );

  test('a resposta (/x/a, filtro DOCX) dá /x/a.docx', () async {
    kit
      ..savePickAnswer = '/x/a'
      ..saveFilterAnswer = 1;
    expect(await salvar(), '/x/a.docx');
    final pedido = kit.savePicks.single;
    expect(pedido.name, 'Sem título.odt');
    expect(pedido.folder, '/x');
    expect(pedido.filters, [
      ('Documento ODF (.odt)', 'odt'),
      ('Documento do Word (.docx)', 'docx'),
    ]);
    expect(
      (pedido.title, pedido.accept, pedido.cancel),
      ('Salvar como', 'Salvar', 'Cancelar'),
    );
    expect(reserva.saves, isEmpty, reason: 'não foi pelo file_selector');
  });

  test('cancelar dá null', () async {
    kit.savePickAnswer = null;
    expect(await salvar(), isNull);
  });

  test('duas chamadas seguidas, a segunda null', () async {
    kit
      ..holdSavePicks = true
      ..savePickAnswer = '/x/a.odt';
    final primeira = salvar();
    expect(await salvar(), isNull);
    expect(kit.savePicks, hasLength(1));
    kit.finishSavePick();
    expect(await primeira, '/x/a.odt');
    // Livre de novo.
    kit.holdSavePicks = false;
    expect(await salvar(), '/x/a.odt');
  });

  test('o resto vai à janela de reserva', () async {
    reserva.openAnswer = '/x/b.odt';
    expect(await dialogs.pickOpen(label: 'Documentos'), '/x/b.odt');
    expect(reserva.opens, ['Documentos']);
  });
}
