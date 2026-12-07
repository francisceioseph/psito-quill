// "Neste capítulo" (Etapa 13, D-112): as notas cujo nome ou apelido está no
// texto do capítulo, sem acento nem maiúscula, pela palavra inteira.
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:psito_quill/src/book/book.dart';
import 'package:psito_quill/src/book/notes.dart';

void main() {
  final notas = [
    BookNote(
      id: 'n1',
      name: 'Ana Ruiz',
      aliases: const ['a Ruiva'],
      file: 'notas/a.odt',
    ),
    BookNote(id: 'n2', name: 'Teo', file: 'notas/t.odt'),
    BookNote(
      id: 'n3',
      name: 'Poço Fundo',
      kind: NoteKind.place,
      file: 'notas/p.odt',
    ),
    BookNote(
      id: 'n4',
      name: 'Os Construtores',
      kind: NoteKind.faction,
      file: 'notas/c.odt',
    ),
  ];

  test('Dado "Neste capítulo", então aparecem as notas cujo nome ou apelido '
      'está no texto do capítulo', () {
    final ids = notesMentionedIn([
      'A RUIVA contava os nós.',
      '— Quarenta — disse Teodoro, e não Teo? Sim, Teo.',
      'Lá embaixo, o poco fundo.',
    ], notas);
    expect(ids, {'n1', 'n2', 'n3'});
    // "Teodoro" sozinho não é o Teo: a palavra inteira.
    expect(notesMentionedIn(['Teodoro desceu.'], notas), isEmpty);
  });

  test('o arquivo da cópia é lido num isolate', () async {
    final tmp = Directory.systemTemp.createTempSync('quill-mencoes-');
    addTearDown(() => tmp.deleteSync(recursive: true));
    final f = File('${tmp.path}/c.fodt')
      ..writeAsStringSync(
        '<office:document><office:body><office:text>'
        '<text:p>Os <text:span>Construtores</text:span> deixaram a pedra.</text:p>'
        '</office:text></office:body></office:document>',
      );
    expect(await notesMentionedInFile(f.path, flat: true, notes: notas), {
      'n4',
    });
    expect(
      await notesMentionedInFile(
        '${tmp.path}/sumiu.fodt',
        flat: true,
        notes: notas,
      ),
      isEmpty,
    );
  });
}
