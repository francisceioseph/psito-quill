# Ajustes do uso · Etapa 12 (a auditoria de acessibilidade)

Plano de execução para um agente implementar, testar e revisar a Etapa 12. Escrito em 06/12/2026, sobre o commit `2fb97c5` (`main`). As linhas citadas podem ter andado. Vem depois da Etapa 11 (o splash), que a auditoria também cobre.

Esta etapa é uma **auditoria**: ela produz uma tabela de critérios com uma prova cada, e conserta o que a prova mostrar quebrado. Não traz recurso novo. Os consertos são `fix:`; a tabela e os testes de regra são `test:` e `docs:`.

## Contexto

Decidido com o Francisco (05/12/2026): uma auditoria com a **WCAG 2.2 nível AA**, aplicada a um app de desktop (como na nota WCAG2ICT), com o **eMAG 3.1** e a **ABNT NBR 17060** como referência brasileira onde valem. Cada critério ganha uma **prova**: um teste, uma linha de código, ou o motivo de não se aplicar.

O que já existe (D-067, Fase 2B): o leitor de tela recebe o parágrafo do cursor pelos callbacks 62 e 63 (`DocumentSemantics`); os temas de alto contraste; o `UiZoom`; "reduzir movimento"; `Semantics`, `Tooltip` e `FocusableActionDetector` nos átomos; `fase2b_a11y_test.dart`. O que falta é **medir tudo contra um critério**, e não só confiar que os átomos bastam.

**Pontos já conhecidos a conferir:**
- **O tamanho do alvo, 24 px** (WCAG 2.5.8). Os controles do Clássico têm 26 px, mas há ícones menores (a seta do fichário, a grade da tabela, as alças) e densidades menores.
- **O foco visível em todo diálogo** (2.4.7, 2.4.11).
- **A cor nunca é o único sinal** (1.4.1): os rótulos do fichário, as cores da Revisão (`changeInsert`, `changeDelete`), a marca dos comentários, o ortográfico.
- **O contraste** do texto (4.5:1) e do que não é texto (3:1, 1.4.11) em **cada** variante de cada família (D-105), inclusive o Sépia escuro e o Clássico escuro, e nos estados desligado, foco e pressionado (o desligado de propósito mais claro, como no último ajuste: ele **tem** isenção na WCAG, mas a prova deve dizê-lo).
- **O teste real com o Orca**, pendente desde a Fase 2B: os testes conferem o nome e a dica, não o que o Orca fala.

## O que a auditoria entrega

1. **`docs/ACESSIBILIDADE.md`**: a tabela dos critérios, uma linha cada. Colunas: critério, nível, "vale?" (sim, não, em parte), prova (teste, arquivo:linha, ou motivo), situação (passa, consertado, aberto, para o Francisco ver à mão).
2. **Testes de regra** que seguram o que a tabela afirma, para uma tela nova não estragar (como o `ui_rules_test`):
   - o contraste de cada par de cor dos tokens, em cada variante;
   - o alvo mínimo dos controles e dos botões só de ícone;
   - todo clicável tem `Semantics` com nome;
   - todo diálogo e painel tem o foco visível e a ordem do Tab.
3. **Os consertos** do que a prova achar.
4. **Um roteiro do Orca** (`docs/ACESSIBILIDADE-ORCA.md`) para o Francisco ou outra pessoa seguir à mão, com o que deve ser falado em cada tela.

## Os critérios (o recorte)

A WCAG tem critérios para páginas da web que **não valem** num app de desktop (por exemplo, "saltar blocos", "várias vias", "título da página"). A tabela diz isso, com o motivo. Os que valem e importam aqui:

| Grupo | Critérios | O que olhar |
|---|---|---|
| Perceptível | 1.1.1, 1.3.1, 1.3.2, 1.3.4, 1.4.1, 1.4.3, 1.4.4, 1.4.10, 1.4.11, 1.4.12, 1.4.13 | nome de ícones; estrutura; cor como sinal; contraste; ampliar a 200 % (`UiZoom`); texto que não corta; o que aparece ao passar o mouse |
| Operável | 2.1.1, 2.1.2, 2.1.4, 2.2.2, 2.3.3, 2.4.3, 2.4.7, 2.4.11, 2.5.2, 2.5.3, 2.5.7, 2.5.8 | tudo pelo teclado; sem armadilha de foco; atalhos que se podem trocar (já há o `shortcut_dialog`); movimento; ordem do foco; foco visível e não coberto; alvo de 24 px; alternativa ao arrastar |
| Compreensível | 3.1.1, 3.1.2, 3.2.1, 3.2.2, 3.3.1, 3.3.2, 3.3.3 | o idioma (pt-BR e en); nada muda sozinho; erro dito em texto, com a saída |
| Robusto | 4.1.2, 4.1.3 | nome, papel e valor; as mensagens de estado (a barra de estado, o "salvo", o contador de palavras) chegam ao leitor |

O **eMAG 3.1** acrescenta o que a NBR/BR pede e a WCAG não: o foco, o teclado, o contraste, a identificação do idioma e o "dar controle" (nada que pisca, nada de tempo curto). A tabela marca, por linha, qual recomendação do eMAG corresponde.

**Fora do recorte, dito na tabela:** o texto **dentro do documento** (os ladrilhos do motor) é imagem para o Flutter. O leitor de tela lê só o parágrafo do cursor (D-067). Isso é uma limitação do motor, já conhecida e dita no README; a tabela a registra como "em parte" e não promete mais do que a Fase 2B entrega.

## Como trabalhar

Como nas etapas anteriores, mais:
- **a prova vem antes do conserto.** Um critério só vira "passa" com um teste ou uma linha citada;
- **nunca** mexer no teclado ou no mouse da sessão do usuário, nem capturar a tela (a regra do projeto); o Orca só **à mão**, pelo Francisco;
- **o desligado** (D-106, o último ajuste) é isento de contraste na WCAG (1.4.3 não vale para o que está inativo). Manter mais claro, e dizê-lo na tabela;
- os consertos não podem piorar a memória (+0 MB esperado);
- `docs/DECISOES.md` ganha o **D-109** (a auditoria e as regras novas).

## Fase 0 · A linha de base

- `git status` limpo, `flutter analyze` e `./test.sh` verdes.
- Ler `fase2b_a11y_test.dart`, `ui_rules_test`, `tokens_test` e `theme_families_test` para não repetir o que já está provado.

## Fase 1 · Os inventários (medir, sem consertar)

Quatro inventários, cada um em um teste que **imprime** o achado (como os `*_inventory_test.dart`):
1. **O contraste:** para cada família e modo, os pares texto/fundo e controle/fundo dos tokens, com a razão. O que ficar abaixo de 4,5 (texto) ou 3 (não texto) entra na lista.
2. **Os alvos:** com `tester.getSize`, todo controle clicável e seu tamanho; o que for menor que 24 × 24 entra na lista (com a densidade e o `UiZoom` de cada caso).
3. **Os nomes:** todo nó clicável sem `Semantics.label`; todo campo sem nome.
4. **O foco:** o Tab percorre cada diálogo e cada painel; o foco aparece, não fica preso e volta ao ponto de partida ao fechar.

A saída é o rascunho da tabela.

## Fase 2 · A tabela e os testes (vermelhos)

- `docs/ACESSIBILIDADE.md` preenchida com o que a Fase 1 mostrou, **com as linhas ainda "aberto"**.
- Os testes de regra (contraste, alvo, nome, foco) escritos e **vermelhos** onde a Fase 1 achou falha.

## Fase 3 · Os consertos

Por grupo, um commit `fix:` pequeno de cada vez, em ordem de gravidade:
1. o que impede o uso pelo teclado ou pelo leitor (uma armadilha de foco, um clicável sem nome);
2. o contraste abaixo do mínimo (mexe nos tokens das variantes, **não** em cor literal);
3. o alvo menor que 24 px (a área de toque cresce sem o desenho crescer: `constraints` e `Padding`, não o ícone);
4. o foco que some, o que depende só da cor.

Cada conserto fecha uma linha da tabela e um teste.

## Fase 4 · O roteiro do Orca

- `docs/ACESSIBILIDADE-ORCA.md`: tela por tela (a tela inicial, o editor, o Localizar, o fichário, as Preferências, a janela de salvar), o que se faz e o que o Orca deve falar. O splash da Etapa 11 entra.
- **Quem executa é o Francisco**, à mão; o resultado volta para a tabela.

## Fase 5 · Fechar

- `D-109`, `CLAUDE.md` (a regra: "todo clicável tem alvo de 24 px e nome" já existe em parte; uma linha sobre `ACESSIBILIDADE.md`), a memória do projeto.
- Revisão cética (abaixo).

## A revisão cética

1. Algum "passa" na tabela sem teste nem linha citada?
2. O contraste foi medido em **todas** as variantes (inclusive o Sépia escuro e o Clássico escuro), e nos estados foco, pressionado e desligado?
3. Um conserto de contraste mudou uma cor literal fora de `tokens/`?
4. O alvo de 24 px foi atendido crescendo a área clicável, e não só o ícone?
5. Um critério que **não vale** num desktop foi marcado como "passa" em vez de "não se aplica"?
6. O que depende do Orca está marcado "para o Francisco ver à mão", e não "passa"?
7. A limitação do texto do documento (ladrilhos) está dita sem prometer mais?
8. A memória cresceu?

## Arquivos que mudam

- Novos: `docs/ACESSIBILIDADE.md`, `docs/ACESSIBILIDADE-ORCA.md`, `test/widget/a11y_audit_test.dart` (e os inventários), `docs/AJUSTES-ETAPA12.md` (este).
- Mudam: os tokens das variantes que falharem o contraste, os átomos e as moléculas que falharem o alvo ou o nome, `docs/DECISOES.md`, `CLAUDE.md`.

## Pontos de parada

- Um conserto que pede mudar a **aparência** de uma família inteira (por exemplo, subir o contraste do Sépia): perguntar ao Francisco antes, porque é decisão de design.
- Um critério que só se resolve mudando o motor (o texto dos ladrilhos): registrar como limitação, não tentar.
- A memória acima de +1 MB.
- Um teste existente que muda além do necessário.

## Resultados (primeira passada, 06/12/2026)

- **Contraste (Fase 1):** 21 pares nas 8 variantes. Passa tudo, menos o `primary` como texto no Clássico 97 escuro (3,02:1) e o `outline` do Clássico claro (2,17:1) e escuro (2,70:1). O bisel não foi medido.
- **Alvos e nomes:** 93 a 94 clicáveis na tela do editor, nas 4 variantes: nenhum menor que 24 px, nenhum sem nome. A busca por `GestureDetector` achou uma só falha real: a grade do "Inserir tabela" (22 px), consertada.
- **Feito:** `test/unit/a11y_contrast_test.dart`, `test/widget/a11y_targets_test.dart`, `docs/ACESSIBILIDADE.md`, `docs/ACESSIBILIDADE-ORCA.md`, D-109 e a linha do `CLAUDE.md`.
- **Não feito (segunda passada):** o inventário do foco por diálogo e painel; os alvos e nomes dos painéis e diálogos abertos; o par do bisel; o Orca (à mão, do Francisco).
- **Decidido pelo Francisco:** clarear o azul do Clássico 97 escuro. `primary` `#6F8FF7` e `onPrimary` `#101010`; a lacuna saiu da lista do `a11y_contrast_test`.
