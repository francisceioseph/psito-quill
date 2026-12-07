// O escritor de FODT (Etapa 13, D-114, o Builder): o Markdown simples das
// notas e do importador vira um ODT plano que o motor converte. O Dart
// nunca escreve ODT. A sonda e13-md mostrou que os estilos com nome têm de
// estar declarados no FODT, senão o motor os troca pelo "Standard".
import 'package:flutter_test/flutter_test.dart';
import 'package:psito_quill/src/book/fodt_writer.dart';
import 'package:psito_quill/src/document/fodt.dart';

void main() {
  test('Dada uma nota .md com título, lista, negrito, itálico e [[Teo]], '
      'quando migra, então o FODT tem os mesmos e a ligação pelo caminho (a)', () {
    const md = '''
# Ana Ruiz

Nasceu em **Poço Fundo**, filha de *mineiros* — “a última” — e mora com [[Teo]].

- Ano 1: a Poeira cai
- Ano 3: ela desce ao ***Poço***
* Ação & <coração>
''';
    final fodt = markdownToFodt(
      md,
      link: (name) => name == 'Teo' ? 'quill:nota/n2' : null,
    );
    // Os estilos com nome estão declarados (a sonda e13-md).
    for (final s in ['Heading_20_1', 'Text_20_body', 'List_20_Bullet']) {
      expect(fodt, contains('style:name="$s"'), reason: s);
    }
    expect(
      fodt,
      contains(
        '<text:h text:style-name="Heading_20_1" text:outline-level="1">Ana Ruiz</text:h>',
      ),
    );
    expect(
      fodt,
      contains(
        '<text:span text:style-name="QuillNegrito">Poço Fundo</text:span>',
      ),
    );
    expect(
      fodt,
      contains(
        '<text:span text:style-name="QuillItalico">mineiros</text:span>',
      ),
    );
    expect(
      fodt,
      contains(
        '<text:span text:style-name="QuillNegritoItalico">Poço</text:span>',
      ),
    );
    expect(
      fodt,
      contains(
        '<text:a xlink:type="simple" xlink:href="quill:nota/n2">Teo</text:a>',
      ),
    );
    expect(fodt, contains('Ação &amp; &lt;coração&gt;'));
    // Uma ligação dentro do negrito continua ligação.
    expect(
      markdownToFodt('**[[Teo]]**', link: (_) => 'quill:nota/n2'),
      contains(
        '<text:span text:style-name="QuillNegrito"><text:a xlink:type="simple" '
        'xlink:href="quill:nota/n2">Teo</text:a></text:span>',
      ),
    );
    expect(fodt, contains('— “a última” —'));
    expect('<text:list-item>'.allMatches(fodt).length, 3);
    // O texto, lido como o motor lerá.
    expect(odfBodyTexts(fodt).toList(), [
      'Ana Ruiz',
      'Nasceu em Poço Fundo, filha de mineiros — “a última” — e mora com Teo.',
      'Ano 1: a Poeira cai',
      'Ano 3: ela desce ao Poço',
      'Ação & <coração>',
    ]);
  });

  test(
    'uma ligação que não acha nada fica como texto [[Nome]]; '
    'parágrafos de várias linhas juntam; listas numeradas; títulos 1 a 3',
    () {
      const md = '''
## Lugares
linha um
continua aqui

1. primeiro
2. segundo [[Ninguém]]

### Fim
''';
      final fodt = markdownToFodt(md, link: (_) => null);
      expect(odfBodyTexts(fodt).toList(), [
        'Lugares',
        'linha um continua aqui',
        'primeiro',
        'segundo [[Ninguém]]',
        'Fim',
      ]);
      expect(fodt, contains('text:outline-level="2"'));
      expect(fodt, contains('text:outline-level="3"'));
      expect(fodt, contains('text:list-level-style-number'));
    },
  );

  test('o texto puro (.txt) vira parágrafos, sem marcas', () {
    final fodt = plainTextToFodt('um **não é negrito**\n\ndois');
    expect(odfBodyTexts(fodt).toList(), ['um **não é negrito**', 'dois']);
  });
}
