# Ajustes do uso · Etapa 10 (partir o `editor_page.dart`, sem mudar nada que se veja)

Plano de execução para um agente implementar, testar e revisar a Etapa 10. Escrito em 06/12/2026, sobre o commit da Etapa 9 (`a8eb36e`, em `main`). As linhas citadas podem ter andado. Segue o molde dos `docs/AJUSTES-ETAPA8.md` e `ETAPA9.md`.

Esta etapa é só `refactor:`. Não há motor, tela nem comportamento novos. O que a pessoa vê, as teclas, os comandos e a memória ficam como estão. Não há sondas do `lok_script`.

## Contexto

O `lib/src/ui/pages/editor_page.dart` tem 2418 linhas, 152 métodos e uma classe de estado (`_EditorPageState`) que faz de tudo. Ele passou a ser o lugar onde cada etapa nova encosta o que precisa de um `BuildContext`. Medido na partida:

| Parte | Linhas (aprox.) | O que é |
|---|---|---|
| Fluxos de diálogo e de arquivo | 151 a 435 | exportar PDF, imprimir, link, marcadores, referência cruzada, modelos, marca d'água, parágrafo, caractere especial |
| O livro | 436 a 835 | livro novo e aberto, importar, capítulo, cenas, dividir e juntar, instantâneos, metas, compilar, cortiça |
| Ações da vista (`EditorViewActions` e as outras quatro interfaces) | 903 a 1235 | Localizar, painéis, zen, zoom, faixa, barra de estado, sobre |
| Estado dos painéis | espalhado | `_left`, `_find`, `_fileSection`, `_fileOpen`, `_reveal`, as sementes do Localizar |
| Comandos de tema | 1311 a 1390 | `_registerThemeCommands`, `_themeMenu` |
| Teclas da página | 1460 a 1507 | `_onPageKey`, `_fieldKeeps`, `_readingEscape`, `_zenEscape` |
| `build` | 1508 a 2116 (608 linhas) | as cinco vagas do `EditorTemplate`, cada uma memoizada |
| Menus da barra de estado e telas (zen, leitura, abas, réguas) | 2116 a 2418 | `_goalFields`, `_wordsMenu`, `_languageMenu`, `_zoomMenu`, `_zenView`, `_withTabs`, `_withRulers`, `_statusText` |

Os números de linha vêm de um `grep`; a Fase 1 os confirma por inventário.

**Decidido:**
- **Sem `part` e sem herança.** Cada pedaço vira uma classe ou um widget em arquivo próprio, em `lib/src/ui/pages/editor/`, por composição. O `part of` esconde a mesma classe grande em vários arquivos.
- **Nenhum comportamento muda.** Os testes de hoje são a rede. Um teste só muda de linha se ele importava algo que se moveu (o `import`, e no máximo o nome do tipo); qualquer outra mudança num teste existente pede uma frase nos Resultados.
- **A memória não cresce** além do ruído. As classes novas vivem enquanto a página vive e não guardam cópia de nada.
- **O `EditorPage` fica com o que é dele:** criar os controladores, o ciclo de vida, a montagem do `EditorTemplate` e o memo (D-037).
- **Pontos de parada:** a memória acima de ~5 MB; um teste existente que muda além do `import`; uma extração que obriga a mexer no comportamento.

## O desenho

### Os alvos

| Novo | Arquivo | O que recebe | Padrão |
|---|---|---|---|
| `PanelsController` | `editor/panels_controller.dart` | `_left`, `_find`, `_fileOpen`, `_fileSection`, `_reveal`, as sementes do Localizar, `_leftPanelId`, a regra de abrir e fechar | Observer (um `ChangeNotifier` pequeno; a página o ouve) |
| `DocumentFlows` | `editor/document_flows.dart` | PDF, imprimir, links, modelos, caractere especial | Extract Class, com um `BuildContext Function()` e o `Workspace` |
| `BookFlows` | `editor/book_flows.dart` | livro, capítulo, cenas, instantâneos, metas, compilar | Extract Class |
| `LayoutFlows` | `editor/layout_flows.dart` | marca d'água, parágrafo, referência cruzada, marcadores, layout | Extract Class |
| `registerThemeCommands` | `editor/theme_commands.dart` | os comandos e o menu do tema | função pura de registro, como as outras `register*Commands` |
| `PageKeys` | `editor/page_keys.dart` | o roteamento das teclas da página, com as saídas do zen e da Leitura | Strategy por função (cada regra é pura e testada sem tela) |
| `StatusMenus` | `editor/status_menus.dart` | `_goalFields`, `_wordsMenu`, `_languageMenu`, `_zoomMenu`, `_statusText`, `_statusTone` | funções que leem o controlador |
| `EditorSlots` | `editor/editor_slots.dart` | as cinco vagas do `build` (topo, trilho, esquerda, direita, rodapé), uma função cada | Template Method já existe (`EditorTemplate`); aqui só se parte quem o preenche |
| `ZenScreen` e `ReadingScreen` | `editor/` | `_zenView`, `_readingView`, `_withTabs`, `_withRulers` | widgets com `const` e chave do memo própria |

A forma de cada um é um ponto de partida: o executor confere na Fase 1 o que cada método lê do estado e ajusta a fronteira (um método que lê cinco campos não vai para uma classe que não os tem).

### As regras da extração

1. **Um passo, um commit local de trabalho:** uma extração por vez, com `flutter analyze` e os testes do que ela toca a cada passo (a lista na Fase 3).
2. **O `setState` fica na página.** Uma classe extraída pede à página que se refaça por um `VoidCallback`, ou é um `ChangeNotifier` que a página ouve; nunca guarda o `State`.
3. **O contexto vem por função** (`BuildContext Function()`), e depois de um `await` quem chama confere o `mounted` antes de usá-lo, como hoje.
4. **A chave do memo (D-037) não muda.** Se uma vaga passa a ler algo de outro objeto, esse algo entra na chave: o defeito da classe é o widget velho.
5. **Os métodos do `EditorViewActions` e das outras quatro interfaces** continuam implementados pela página, que repassa. O que importa é a página perder o corpo, não o nome.

### Os defeitos da mesma classe

O corte põe à vista o que o arquivo grande escondia. O executor procura, e cada achado vira teste vermelho antes de conserto:

- **`setState` depois de `await` sem `mounted`** nos fluxos (hoje há 17 `setState` na página);
- **estado que sobra ao fechar:** campo da página que não volta a nulo quando o documento ou o painel fecha (as sementes do Localizar, o `_bookDir`);
- **dois jeitos de abrir o mesmo painel** (o trilho, o comando e a paleta) que divergem;
- **`dispose` que esquece** um `FocusNode`, um `ValueNotifier` ou um ouvinte.

Uma suspeita cujo teste não falha cai, sem conserto.

## Como trabalhar

- **BDD e TDD:** o teste vem antes do código, com o nome do cenário, e falha pelo motivo certo. Aqui o vermelho de uma extração é a **regra de tamanho** (Fase 2) e, nos achados, o teste do defeito.
- **Código para gente ler:** nomes que dizem o papel, funções curtas, comentários em português que dizem o porquê.
- **Padrões novos** (o Observer do `PanelsController`, o Extract Class dos fluxos) entram na tabela do `docs/ARCHITECTURE.md`, com o motivo.
- **Ao fim de cada fase:** `flutter analyze` limpo, `./test.sh` verde, o entregável conferido, e os Resultados dessa fase preenchidos aqui antes de seguir. Depois de uma compactação, releia o plano e os Resultados.
- **Nunca** use `xdotool`, capture a tela ou mude o tema do sistema.
- **Sem commit nem push** até o Francisco pedir; a Fase 6 para antes do commit e mostra a mensagem.

## Fase 0 · A linha de base

1. `git status` limpo, partindo do commit da Etapa 9.
2. `flutter analyze` e `./test.sh`: anote as contagens.
3. `tool/bench.sh` três vezes, a mediana na tabela "Antes".
4. Meça o `editor_page.dart`: linhas, métodos, `setState`, campos da classe de estado, e o maior método (o `build`).

## Fase 1 · O inventário

Por método do `_EditorPageState`: o que ele lê e escreve do estado da página, se usa `context`, se tem `await`, e a que alvo da tabela vai. Salve a tabela nos Resultados.

- **O corte só vale se for fino:** um método que lê mais de quatro campos fica na página, ou o alvo ganha esses campos.
- **Ache os candidatos aos defeitos** da seção acima e anote cada um com o arquivo e a linha.

## Fase 2 · Os testes (vermelhos)

1. **A regra de tamanho** (`test/unit/page_size_test.dart`): nenhum arquivo de `lib/src/ui/pages/` passa de 700 linhas, e nenhum método passa de 120. Vermelho: `Expected: a value less than or equal to <700> Actual: <2418>`. Anote a mensagem.
2. **Os cenários do `PanelsController`:** abrir um painel fecha o outro; o Localizar fica por cima do painel aberto; o painel Arquivo fecha os painéis; fechar o documento limpa as sementes; o `leftPanelId` sai do estado.
3. **As regras de `PageKeys`**, uma por linha: as teclas do zen, da Leitura e do campo de texto.
4. **Um teste de caracterização de abrir e fechar** cada painel pela página inteira (se o `editor_page_test` não o cobre), verde desde o início: ele é a guarda das fases seguintes.
5. **Um cenário por defeito achado** na Fase 1.

## Fase 3 · Os painéis e as teclas

Primeiro o `PanelsController` e o `PageKeys`, que têm estado e regras e nenhum diálogo. Depois de cada um: `test/widget/editor_page_test.dart`, `fase2b_*` e `panels_*` verdes.

## Fase 4 · Os fluxos

`DocumentFlows`, `BookFlows` e `LayoutFlows`, um de cada vez, na ordem do menor risco. Depois de cada um: os `fase3_*` e `fase4_*` do que ele toca.

## Fase 5 · O `build` e as telas

As vagas do `build`, o zen, a Leitura, as abas, as réguas, os menus da barra de estado e os comandos de tema. A regra de tamanho fica verde aqui. Depois da fase: o `./test.sh --integracao`, com o aval do Francisco (abre uma janela), porque o `build` é o que o teste de widget cobre pior.

## Fase 6 · Fechar

1. **A memória:** `tool/bench.sh` três vezes e o `tool/ab.py a8eb36e`. Crescer mais de ~5 MB para tudo e pede o `tool/mapas.py`.
2. **Os documentos:** `docs/ARCHITECTURE.md` (os padrões novos), `docs/DECISOES.md` (o D-107, "O editor partido", com o tamanho antes e depois e a regra do tamanho), e o `CLAUDE.md` (uma linha: onde moram os fluxos e os painéis, e a regra de tamanho).
3. **A revisão cética**, item por item, com a prova: cada método que saiu da página tem o dono novo e um teste que o alcança; nenhum teste existente mudou além do `import`; `git diff --stat` dos testes anexado.
4. **Pare antes do commit.** Mensagem proposta: `refactor: o editor é partido em painéis, fluxos e vagas, sem mudar o que se vê`.

## Arquivos que mudam

- `lib/src/ui/pages/editor_page.dart` (encolhe)
- `lib/src/ui/pages/editor/*.dart` (novos)
- `test/unit/page_size_test.dart` e os testes novos dos alvos
- `docs/ARCHITECTURE.md`, `docs/DECISOES.md`, `CLAUDE.md`, este arquivo

## Resultados (o executor preenche)

| | Antes | Depois |
|---|---|---|
| Linhas do `editor_page.dart` | 2418 | 695 |
| Métodos / `setState` na classe de estado | 152 / 17 | cerca de 80 / 4 |
| Maior método (o `build`) | 608 linhas | cerca de 45 (o maior de `pages/` é o `_trailing`, 78) |
| Testes | 1509 de Dart e o nativo, verdes | 1528 de Dart (+19 novos) e o nativo, verdes |
| RSS do bench, mediana de 3 (`ab.py a8eb36e`, depois de digitar) | 467,5 MB | 468,0 MB (+0,5; anônima 255,0 → 255,5) |

**Pendências da revisão cética:**

- O `./test.sh --integracao` rodou com o aval do Francisco: os 10 testes com o LibreOffice real e o ponta a ponta passaram.

### Notas das fases

- **Fases 0 a 2:** a regra de tamanho nasceu vermelha (`Actual: {'lib/src/ui/pages/editor_page.dart': 2344}` e `{'…editor_page.dart:build': 605}`); os cenários do `PanelsController`, do `PageKeys` e do descarte da página também.
- **Defeito achado (Fase 2):** o `_backToDocument` chamava `setState` depois do `dispose`. O `PanelsController` ignora a notificação depois de descartado (`editor_page_disposal_test`, vermelho antes).
- **Fases 3 a 5:** `PanelsController`, `PageKeys`, `DocumentFlows`, `BookFlows`, `LayoutFlows`, `ViewFlows`, `ViewSync`, `EditorScreens`, `EditorSlots` (com `LeftSlot`, `PanelFrame`, `StatusSlot`) e `registerThemeCommands`.
- **Desvio do plano:** o `StatusMenus` virou o `StatusSlot` (a barra e os menus dela no mesmo lugar, 353 linhas); o `ZenScreen`/`ReadingScreen` são métodos do `EditorScreens`, não widgets, porque a chave do memo (D-037) não podia mudar.
- **Testes existentes:** nenhum mudou (nem o `import`). Só o `test/support/harness.dart` ganhou o `imageGate`, para o teste de descarte.
- **Revisão cética:** cada um dos 200 nomes de método da página antiga tem dono (três só mudaram de nome: `_print`→`printDocument`, `_layoutDialog`→`_dialog`, `_seedFindFromSelection`→`_seedFromSelection`).
- **Memória:** `tool/ab.py a8eb36e`, mediana de 3: com o capítulo 202,9 → 200,9 MB (anônima), depois de rolar −4,1, depois de digitar +0,5; abrir 846 → 926 ms (ruído da máquina; o bench não mexe em abrir), rolar 59,5 fps nos dois, latência da tecla p95 8,6 ms nos dois. Dentro do ruído (D-038).
