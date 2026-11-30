// A regra da extensão de "Salvar como" (C2, D-096): o nome que a pessoa vê
// vale; sem extensão conhecida, entra a do filtro, ou a sugerida.
import 'package:flutter_test/flutter_test.dart';
import 'package:psito_quill/src/files/file_dialogs.dart';
import 'package:psito_quill/src/files/save_target.dart';

void main() {
  test('A tabela do resolveSavePath', () {
    const odt = DocFormat.odt, docx = DocFormat.docx;
    final tabela = <(String, DocFormat?, String)>[
      ('/x/a.docx', odt, '/x/a.docx'),
      ('/x/a.ODT', docx, '/x/a.ODT'),
      ('/x/a', docx, '/x/a.docx'),
      ('/x/a', null, '/x/a.odt'),
      ('/x/a.final', docx, '/x/a.final.docx'),
      ('/x/.docx', docx, '/x/.docx'),
    ];
    for (final (nome, filtro, esperado) in tabela) {
      expect(
        resolveSavePath(nome, filter: filtro, suggested: odt),
        esperado,
        reason: '$nome com o filtro $filtro',
      );
    }
    expect(
      resolveSavePath('/x/a', suggested: docx),
      '/x/a.docx',
      reason: 'sem filtro, a sugerida',
    );
  });
}
