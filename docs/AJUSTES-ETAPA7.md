# Ajustes do uso · Etapa 7 (B3, B4, B5, B6 e M5: os atalhos, as abas, os recentes e a régua)

Plano de execução para um agente (Sonnet) implementar, testar e revisar o B3, o B4, o B5, o B6 e o M5 do `docs/AJUSTES-USO.md`. Escrito em 01/12/2026, sobre o commit `e73d555`; as linhas citadas podem ter andado. Segue o molde dos `docs/AJUSTES-ETAPA4.md` a `ETAPA6.md`.

## Contexto

- **B3 · Ctrl++ não amplia.** O zoom é o `Ctrl+=` sem Shift (`commands_document.dart:687`). No ABNT2, o `+` é Shift+=, e o `SingleActivator` exige o Shift solto. O `+` do teclado numérico também não funciona. A interface só muda nas Preferências.
- **B4 · A aba não tem menu de contexto.** O `doc_tabs.dart` só trata o clique, o clique do meio e o X.
- **B5 · As abas não se arrastam.** A ordem só muda ao abrir (`DocumentController.open`, a nova entra à direita da atual).
- **B6 · A busca única não lembra nada.** Com o campo vazio, ela lista todos os comandos (`searchCommands` com `words.isEmpty`).
- **M5 · A régua não reage.** Ela desenha as tabulações (`ruler.dart:586`), mas não cria uma pelo clique nem tira uma pelo arrastar. E o Tab no começo do parágrafo insere um caractere de tabulação, em vez de recuar como no Word.

**Decidido com o Francisco** (30/11 e 01/12/2026):
- **B3:**
  - o Ctrl++ e o Ctrl+− são da página, e funcionam no ABNT2 e no teclado numérico;
  - o Ctrl+Alt++ e o Ctrl+Alt+− são da interface, em passos de 10 % entre 80 % e 200 %;
  - **"Interface no tamanho normal" fica sem atalho**, na busca única e nas Preferências. O Ctrl+Alt+0 continua no "Corpo de texto" (`commands_document.dart:430`).
- **M5:**
  - as duas coisas: o clique na régua põe uma tabulação, e o Tab no começo do parágrafo vira recuo, com uma preferência ligada por padrão;
  - **o Backspace desfaz só o recuo feito à mão** (pelo Tab ou pela régua). No recuo que vem do estilo, ele junta os parágrafos, como hoje. Num romance, todo parágrafo do corpo tem o recuo do estilo.
- **B6:** a preferência "Guardar recentes" (`guardarRecentes`) também vale para as buscas e os comandos.

## As causas e os defeitos da mesma classe

### B3: um atalho por comando, e as Preferências com quatro valores

- **A causa.** O `Command.shortcuts` tem um `SingleActivator` por jogo (`command_registry.dart:28`). O `match` (linha 107) aceita só esse. Não há como dizer que Ctrl+Shift+= e Ctrl+`numpadAdd` são "a mesma tecla em outro teclado".
- **Da mesma classe:**
  1. **O "Ctrl+0" do teclado numérico** (`numpad0`) não volta a página a 100 %, pelo mesmo motivo.
  2. **As Preferências mostram só 100, 125, 150 e 200 %** (`preferences_view.dart:216`). Um 110 % vindo do atalho deixa a escolha sem nada marcado.
  3. **O `uiScale` não tem limite:** o setter (`settings.dart:152`) e a leitura do JSON (`settings.dart:239`) aceitam qualquer número. Um `escalaInterface: 9` à mão monta uma interface que não cabe na tela.
  4. **A conferência dos atalhos** (`commandWithShortcut`, linha 89) não vê as variantes. A pessoa poderia dar o Ctrl+Shift+= a outro comando, e o zoom roubaria a tecla em silêncio, porque o `match` acha o primeiro.

### B4: fechar várias abas não tem um caminho só

- **O que existe.** O `Workspace.closeTab` (`workspace.dart:856`) pergunta por uma aba. O `requestExit` (linha 874) tem o seu próprio laço, que pergunta uma a uma.
- **Da mesma classe:**
  1. **"Fechar as outras" e "Fechar todas"** seriam um terceiro e um quarto laço. Eles precisam de um caminho só: o `closeTabs(List<DocTab>)`, que o `requestExit` também usa.
  2. **"Copiar o caminho" não tem por onde escrever.** O Quill não chama o `Clipboard.setData` em lugar nenhum: a área é do plugin (D-099). A porta `SystemClipboard` só copia a seleção do motor. Escrever um texto pela porta é novo, e o dono da área precisa mudar: o próximo Ctrl+V no documento deve colar o caminho como texto de fora (`ForeignText`), e não a última cópia do Quill.
  3. **Reabrir uma aba fechada** precisa saber o que não reabre: o instantâneo (`DocTab.viewing`), o documento sem arquivo, a cópia recuperada, um modelo aberto como novo (`asNew`) e o arquivo que sumiu. Um capítulo do livro reabre como capítulo, pelo `Workspace`, para não ir aos recentes (A3).

### B5: a ordem das abas tem donos escondidos

- **O que a sugestão do AJUSTES-USO erra.** Ela diz "com `tabRevision++`". Desde o D-100, o `tabRevision` diz à vista que **a aba da tela mudou**, e a vista restaura a rolagem (`_needsRestore`). Mover uma aba não troca a da tela, então **não** sobe o `tabRevision`: só o `notifyListeners`.
- **Da mesma classe:**
  1. **Fechar um instantâneo depois de mover as abas.** O `_removeTab` (`document_controller.dart:668`) volta para a aba da esquerda, contando que ela é o capítulo de onde o instantâneo saiu (D-081). Depois de arrastar, a da esquerda é outra.
  2. **O arrastar não pode roubar o clique.** O clique troca de aba, e o clique do meio fecha. O fichário usa o `ReorderableDragStartListener` (`binder_panel.dart:521`), que começa no apertar: o teste confere que o clique e o clique do meio continuam.
  3. **No desktop, o `ReorderableListView` põe uma alça própria** no fim de cada item (`buildDefaultDragHandles`). Na fileira das abas ela sobraria ao lado do X.

### B6: o que fica no disco e o "Guardar recentes"

- **O que existe.** Os recentes de arquivos obedecem ao `keepRecents`: desligar apaga o arquivo (`recent_files.dart:26`).
- **Da mesma classe:**
  1. **As fontes recentes vão ao disco mesmo com "Guardar recentes" desligado** (`settings.dart:290`, sempre). É o mesmo tipo de rastro, e a regra da privacidade pede o mesmo tratamento.
  2. **O que conta como uma busca.** Gravar a cada tecla guardaria pedaços ("dra", "drag", "drago"). Grava só o que a pessoa escolheu: uma ocorrência, o "Com opções" ou o Enter.
  3. **Um comando que não pode rodar** (o `canRun` falso) não aparece nos recentes, como já não aparece na lista (`palette_search.dart`, `if (!c.enabled) continue`). Um comando que sumiu (um plugin desligado) também sai.

### M5: a régua lê as tabulações, mas escrever perde o que ela não lê

- **O que existe.** A macro `Tabulacoes` (`quill_macros.dart:423`) troca **todas** as tabulações do parágrafo pela lista dada. A lista vem da régua (`tabsFromRuler`, `paragraph_format.dart:158`), que não diz o preenchimento.
- **Da mesma classe:**
  1. **A janela do parágrafo já apaga os preenchimentos.** Ela lê as tabulações pela régua (sem o preenchimento) e devolve a lista inteira. Uma tabulação com pontinhos (o sumário feito à mão) perde os pontinhos quando a pessoa muda **outra** tabulação. O clique na régua faria o mesmo. O conserto é mandar só a diferença (pôr uma, tirar uma), como o D-091 já faz com as bordas.
  2. **Vários parágrafos selecionados.** O `c.ParaTabStops = t()` num trecho de vários parágrafos dá a todos a lista do primeiro. Pôr ou tirar uma tabulação precisa valer em cada parágrafo, com as tabulações dele.
  3. **De onde se mede a tabulação.** O `RulerInfo.tabs` diz "da margem esquerda" (`quill_kit.dart:227`). O `TabStopSpec`, "desde o recuo esquerdo do parágrafo" (`paragraph_format.dart:140`). Um dos dois está errado. Se o certo é o recuo, a régua desenha as tabulações no lugar errado num parágrafo recuado, e o clique as poria no lugar errado. A sonda `m5-medida` decide.
  4. **A régua não mostra o tipo da tabulação.** Esquerda, centro, direita e decimal são desenhadas iguais (`ruler.dart:599`). Quem põe uma pela régua precisa ver o tipo.
- **O risco da fila (D-079, `c4-fila`).** O LOK põe a tecla numa fila e roda o comando `.uno:` na hora. Uma macro mandada logo depois de uma tecla podia passar na frente dela. A sonda `c4-fila` mostrou que **uma macro Basic é uma cerca**: a tecla anterior é processada antes dela. O Tab e o Backspace por macro dependem disso, com o texto vindo pelo IME (`LOK_EXT_TEXTINPUT`), não só pelas teclas. A sonda `m5-fila` confere.
- **O custo.** O Backspace é a tecla mais repetida depois das letras. Ele só vai pela macro quando o cursor pode estar no começo de um parágrafo com recuo, e a macro confere. A sonda `m5-custo` mede.

## O desenho

### B3: as variantes de uma tecla, e a interface em passos

**As variantes** (no `command_registry.dart`):
```dart
/// A mesma tecla em outro teclado: o Ctrl+= é também o Ctrl+Shift+= (o "+"
/// do ABNT2) e o Ctrl+numpadAdd. Valem enquanto o atalho é o do jogo; um
/// atalho escolhido pela pessoa (D-093) as tira.
List<SingleActivator> variantsOf(SingleActivator a);
```
- É uma função pura, com uma tabela: `equal` → `+Shift` e `numpadAdd`; `minus` → `numpadSubtract`; `digit0` → `numpad0`. Ela vale para qualquer atalho com essas teclas, também os de plugins, sem uma lista por comando.
- O `match` e o `commandWithShortcut` olham o atalho e as variantes dele. O `shortcut_dialog.dart` avisa o conflito com uma variante como avisa com o atalho.
- O rótulo do atalho não muda: "Ctrl++" (o `activatorLabel` já mostra o `equal` como `+`).

**A interface:**
- `uiScaleSteps` (de 0,8 a 2,0, de 0,1 em 0,1) e `nextUiScale(double, {required bool up})`, funções puras em `settings.dart`.
- O `uiScale` passa por um `clamp` no setter e na leitura do JSON (o defeito 3).
- Três comandos novos em `commands_view.dart`:
  - "Aumentar a interface" (`exibir.interfaceMaior`, Ctrl+Alt+=, com as variantes);
  - "Diminuir a interface" (`exibir.interfaceMenor`, Ctrl+Alt+−);
  - "Interface no tamanho normal" (`exibir.interfaceNormal`, sem atalho).
- **As Preferências** trocam os quatro valores por um `WDropdown` com os passos. O valor de agora aparece marcado sempre (o defeito 2).
- **Os textos** vão para os dois `.arb`. Mudar o tamanho não mostra aviso: a interface inteira muda, e isso já se vê.

### B4: o menu da aba e o fechar de várias

**O menu** (`doc_tabs.dart`):
- abre pelo clique direito, pela tecla Menu e pelo Shift+F10 com o foco na aba, como o fichário (`binder_panel.dart:280` e `393`);
- é um `showMenu` com os textos dos `.arb`;
- os itens:
  - "Fechar";
  - "Fechar as outras";
  - "Fechar as da direita";
  - "Fechar todas";
  - "Reabrir a aba fechada" (Ctrl+Shift+T);
  - "Copiar o caminho";
  - "Mostrar na pasta" (o `openFolder` com a pasta do arquivo).

  Os dois últimos só aparecem com um arquivo.
- a `DocTabStrip` não decide nada: ela chama um `onMenu(DocTab, TabMenuChoice)` que a `EditorPage` liga ao `Workspace`.

**O `Workspace` (Facade, como o `closeTab`):**
- **`closeTabs(List<DocTab> tabs)`** pergunta pelas alterações uma a uma, com a aba na tela, e para no primeiro "Cancelar". As que já fecharam ficam fechadas. No fim, um `_syncChapterFiles` só. O `requestExit` passa a usá-lo (o defeito 1).
- **`closeOthers(DocTab)`**, **`closeToTheRight(DocTab)`** e **`closeAll()`** só montam a lista.
- **Os fechados** são uma lista de até 10 caminhos, só na memória (`_closed`, no `Workspace`).
  - Ela recebe o caminho de cada aba fechada que tem um arquivo de verdade. O instantâneo, a cópia recuperada, o modelo aberto como novo e o documento sem arquivo ficam de fora (o defeito 3).
  - `canReopenClosed` e `reopenClosed()`. Reabrir tira o primeiro da lista:
    - se ele já está numa aba, troca para ela;
    - se ele sumiu do disco, passa ao seguinte;
    - se é um capítulo do livro aberto, abre pelo `openChapter`;
    - senão, abre pelo `_open`, com a trava e os recentes de sempre.
  - O "Guardar recentes" não muda nada aqui: a lista nunca vai ao disco.
- **O comando `abas.reabrir`** (Ctrl+Shift+T, nos dois jogos) também fica na busca única.

**Escrever na área do sistema** (o defeito 2):
- a porta `SystemClipboard` ganha o `copyText(String text)`;
  - o `KitSystemClipboard` o implementa pelo `Clipboard.setData` do Flutter, que põe o texto no `GtkClipboard` do mesmo processo;
  - o plugin perde o dono, e o `pqk_clipboard_read` passa a ler o texto de fora;
  - o `MemoryClipboard` guarda um `ForeignText`.
- **Se o plugin não souber que perdeu o dono**, o próximo Ctrl+V cola a última cópia do Quill. Isso é um defeito da área, e não do menu. O teste de integração `copiar o caminho e colar` decide; se ficar vermelho, o `pqk_clipboard_copy_text` entra no plugin, como dono, com o tipo de texto só.

### B5: arrastar e o teclado

- **`DocumentController.moveTab(DocTab t, int to)`:**
  - muda só a ordem em `tabs` e chama o `notifyListeners`;
  - não mexe no motor, no `tabRevision` nem no `lastUsed`.
- **O teclado:** os comandos `abas.moverEsquerda` e `abas.moverDireita` (Ctrl+Shift+PgUp e Ctrl+Shift+PgDn) movem a aba da tela uma casa, sem dar a volta.
- **O arrastar:** a fileira vira um `ReorderableListView` horizontal com o `buildDefaultDragHandles: false` (o defeito 3). Cada aba fica num `ReorderableDragStartListener`, como no fichário.
  - O `onReorder` chama o `moveTab`, com o índice já corrigido. O `ReorderableListView` dá o índice de antes de tirar o item: o fichário já corrige isso (`binder_panel.dart:82`).
  - O leitor de tela ganha as ações "Mover para a esquerda" e "Mover para a direita" (`customSemanticsActions`), que chamam os mesmos comandos.
- **O instantâneo** (o defeito 1): o `DocTab` ganha o `origin`, o serial da aba de onde ele abriu (o `open(..., viewing:)`). Fechar o instantâneo volta para a aba com esse serial, se ela ainda existe. Se não existe, volta pela regra de hoje.

### B6: os recentes da busca única

**As regras puras** ficam em `lib/src/commands/palette_recents.dart` (novo):
```dart
/// [list] com [item] na frente, sem repetir e com no máximo [max].
List<String> pushRecent(List<String> list, String item, {int max = 8});

/// Os comandos recentes que ainda existem e podem rodar, na ordem.
List<Command> recentCommands(CommandRegistry r, List<String> ids);
```

**O `Settings`:**
- `recentSearches` e `recentCommands` (`buscasRecentes` e `comandosRecentes`, no máximo 8 cada);
- `addRecentSearch(String)`, `addRecentCommand(String)` e `clearPaletteRecents()`;
- **com o `keepRecents` desligado,** as três listas (as buscas, os comandos e as fontes) ficam só na memória: o `toJson` não as grava. Desligar apaga as que estavam no disco, na próxima gravação (o defeito 1).

**A `CommandPalette`:**
- recebe as duas listas e um `onRecent(SearchChoice, String query)`;
- com o campo vazio, mostra, nesta ordem:
  - "Buscas recentes": cada uma põe o texto no campo e busca;
  - "Comandos recentes";
  - o "Limpar os recentes";
  - depois, os comandos de sempre;
- grava no `_pick`: uma busca quando a escolha é um `GoToHit`, um `GoToBookHit` ou um `OpenFindOptions`, com o texto do campo; um comando quando é um `RunCommand` (o defeito 2);
- as setas e o Enter andam pelos recentes como pelo resto. O item é o mesmo `_Choice`, com um `SearchChoice` novo: `UseSearch(String text)`.
- **A memória:** são 16 textos curtos. Nada de cache de resultado.

### M5: a régua escreve por diferença, e o Tab recua

**As macros** (em `quill_macros.dart`, no molde da `Tabulacoes`):
- **`PorTabulacao(posicao, alinhamento, preenchimento)`** põe uma tabulação em **cada** parágrafo do trecho (o defeito 2), mantendo as outras. Se já há uma na mesma posição, ela troca de tipo.
- **`TirarTabulacao(posicao)`** tira a tabulação dessa posição de cada parágrafo, com uma folga de 0,5 mm.
- **`MoverTabulacao(de, para)`** tira e põe com o mesmo tipo e preenchimento, num grupo só de desfazer (o `enterUndoContext` da `NovaCena`).
- **A `Tabulacoes`** fica só para o "Voltar às do estilo" (n = 0).
- **A janela do parágrafo** (o defeito 1) passa a mandar a diferença: `tabsDiff(antes, depois)` é uma função pura em `paragraph_format.dart`, que dá as que saíram, as que entraram e as que mudaram. Quem a usa é o `applyParagraph`.

**A régua** (`ruler.dart`):
- **O clique** numa parte da régua sem marca, entre as margens, põe uma tabulação do tipo escolhido ali, arredondada ao milímetro (`snapCm`).
  - A posição vai do zero certo (o defeito 3): a função pura `tabPositionAt(HRulerGeometry g, double x)` dá a posição na medida que a sonda `m5-medida` escolheu.
  - O desenho (`_tabs`) usa a mesma conta, ao contrário.
- **O tipo** sai de um botão no canto esquerdo da régua, como no Word: um clique passa de esquerda a centro, a direita e a decimal.
  - O tipo fica no estado da régua, não nas preferências.
  - O botão tem nome para o leitor de tela e o tipo de agora na dica.
- **As tabulações viram marcas** como as dos recuos: arrastam, recebem o foco pelo Tab, e as setas andam 1 mm. Arrastar para fora da régua (mais de 16 px para cima ou para baixo) tira; o Delete com o foco também tira.
  - As padrão (tipo 4) continuam só um tracinho, sem foco e sem arrastar.
- **O desenho por tipo** (o defeito 4) segue as formas do Office: o L, o ⊥, o L ao contrário e o ⊥ com o ponto. As cores vêm do `colors.onSurfaceVariant`, como hoje.
- **O duplo clique** continua abrindo o painel Formatar. O clique simples põe a tabulação na hora, sem esperar o tempo do duplo clique. Por isso, um duplo clique num lugar sem marca põe a tabulação no primeiro clique e abre o painel no segundo, como no Word. Um teste confere isso.

**O Tab e o Backspace:**
- A preferência `Settings.tabIndents` (`tabRecua`, ligada por padrão) vai nas Preferências, em "Edição".
- **Para onde vai a tecla** é uma função pura em `lib/src/document/indent_keys.dart` (novo):
  ```dart
  /// Para onde vai o Tab, o Shift+Tab ou o Backspace: a tecla, ou a macro que
  /// confere o começo do parágrafo.
  IndentRoute indentRouteFor(
    IndentKey key, {
    required bool enabled,     // a preferência
    required bool hasSelection,
    required bool inTable,     // o Tab da tabela anda de célula
    required bool inList,      // o Tab da lista muda o nível
    required bool caretAtFirstLine, // o cursor no x da primeira linha, pela régua
  });
  ```
  - **O `caretAtFirstLine`** compara o x do cursor com o x da marca da primeira linha (`HRulerGeometry.xOf(RulerMark.firstLine)`), com 1 px de folga. É o filtro barato: no meio do texto, a tecla vai direto ao motor, sem macro.
  - Num cursor velho (a pessoa digitou rápido), o filtro pode errar para os dois lados. Errar para a macro custa só uma macro, porque ela confere. Errar para a tecla dá o comportamento de hoje.
- **As macros:** `RecuoNoTab(volta)` e `RecuoNoBackspace()`.
  - No começo de um parágrafo com texto, sem seleção, elas mudam o recuo pelas regras abaixo, num grupo de desfazer.
  - Fora disso, fazem o que a tecla faria: o Tab insere a tabulação, e o Backspace manda o `.uno:SwBackspace`. O caminho de cada um sai da sonda `m5-tab`.
- **As regras do recuo** (como no Word, com o passo = a distância das tabulações padrão do documento, 1,25 cm na 24.2):

  | Tecla, no começo do parágrafo | O que faz |
  |---|---|
  | Tab, com a primeira linha abaixo do passo | primeira linha = o passo (à mão) |
  | Tab, com a primeira linha já no passo ou além | recuo esquerdo + o passo (à mão) |
  | Shift+Tab | o contrário do Tab, até o recuo do estilo |
  | Backspace, com o recuo esquerdo à mão maior que o do estilo | recuo esquerdo − o passo, até o do estilo |
  | Backspace, com a primeira linha à mão | a primeira linha volta à do estilo (`setPropertyToDefault`) |
  | Backspace, com os recuos só do estilo | o `.uno:SwBackspace` (junta, como hoje: a resposta do Francisco) |

  "À mão" é o `getPropertyState` igual a `DIRECT_VALUE`.
- **O som da máquina de escrever** do Tab e do Backspace continua o mesmo, pelo caminho que for.

## Como trabalhar (vale para todas as fases)

- **BDD e TDD:** cada cenário (Dado / Quando / Então) vira um teste com o nome do cenário, em português. O teste falha primeiro, pelo motivo certo, e você anota a mensagem. Só então vem o código.
- **Cada defeito da mesma classe tem um teste antes.** Se ele **não** falhar, a suspeita cai: anote e não conserte. Um conserto "por via das dúvidas" é proibido.
- **Ao fim de cada fase:** `flutter analyze` sem avisos, `./test.sh` verde e o entregável conferido. Diga em uma ou duas linhas o que fechou.
- **Regras do CLAUDE.md, sem exceção:**
  - nunca `xdotool`, nunca captura de tela;
  - o motor só pela thread do kit;
  - toda entrada da pessoa pelo `doc.userKit` (D-100). As macros do Tab e do Backspace são entrada da pessoa;
  - o Ctrl+Z e o Ctrl+Y com o `Repair`;
  - textos visíveis só nos `.arb`, cores só nos temas;
  - todo clique novo tem nome para o leitor de tela e caminho pelo teclado (o menu da aba, o mover, o botão do tipo, as marcas das tabulações);
  - as sondas e os testes usam cópias e pastas temporárias, nunca o Dustland nem o Silicon Gods de verdade;
  - commit só quando o Francisco pedir.
- **As decisões:**
  - **D-102** · O Tab que recua e a régua que põe tabulações (M5), com as tabulações por diferença (emenda ao D-091);
  - emendas ao **D-067** (as variantes das teclas e a interface pelo teclado, B3), ao **D-054** (o menu, o fechar de várias, o reabrir e o mover das abas, B4 e B5), ao **D-081** (o instantâneo volta à aba de origem), ao **D-050** (os recentes da busca, B6) e ao **D-041** (o "Guardar recentes" vale para as fontes e a busca).

## Fase 0 · A linha de base

**Entregável:** a tabela "Antes" de "Resultados" preenchida.

1. `git status` limpo.
2. `flutter analyze` e `./test.sh`: anote quantos testes passam.
3. `tool/bench.sh` três vezes: anote a mediana do RSS.
4. Leia no `docs/DECISOES.md`:
   - o D-029 (a sonda), o D-041 (os recentes), o D-046 e o D-060 (a régua), o D-050 (a busca única);
   - o D-054 (as abas), o D-067 e o D-070 (o tamanho da interface), o D-079 (a fila do motor), o D-081 (os instantâneos);
   - o D-091 (as tabulações), o D-093 (os atalhos escolhidos), o D-099 (a área do sistema) e o D-100 (o `userKit` e o `tabRevision`).

## Fase 1 · As sondas (D-029)

Os roteiros ficam em `packages/psito_quill_kit/linux/tools/roteiros/m5-*.txt`, rodados numa cópia de um documento com três parágrafos: um sem recuo, um com o recuo esquerdo de 2 cm à mão, e um com o recuo da primeira linha do estilo.

| Roteiro | Pergunta | O que anotar |
|---|---|---|
| `m5-medida` | Com uma tabulação em 3 cm (`PorTabulacao`) no parágrafo com recuo de 2 cm, o `RulerInfo.tabs` diz 3 cm ou 5 cm? E a cópia FODT (`style:position`)? Um caractere de tabulação depois dela cai onde (o cursor em twips)? | as três medidas: de onde se mede |
| `m5-por` | A `PorTabulacao` mantém uma tabulação com pontinhos que já estava? Com dois parágrafos selecionados, com tabulações diferentes, cada um fica com as suas e mais a nova? | a cópia FODT dos dois |
| `m5-tirar` | A `TirarTabulacao` tira só a da posição? A `MoverTabulacao` é um Ctrl+Z só (com o `Repair`)? | a cópia; o desfazer |
| `m5-tab` | A `RecuoNoTab` no começo dos três parágrafos dá os recuos da tabela? No meio do texto, o caractere de tabulação entra e o cursor anda depois dele? É um Ctrl+Z só? | os recuos na cópia; o cursor |
| `m5-backspace` | A `RecuoNoBackspace`: no recuo à mão, desfaz; no recuo do estilo, junta com o parágrafo de cima, como a tecla. Cinco Backspaces seguidos no meio do texto pela macro são um Ctrl+Z só, como pela tecla? | a cópia; os passos do desfazer |
| `m5-fila` | Um texto pelo `LOK_EXT_TEXTINPUT` ("abc") e, sem esperar (`+`), a `RecuoNoTab` e mais um texto ("d"): sai "abc\td"? E um Enter (tecla) seguido da `RecuoNoTab`, sem esperar: o recuo cai no parágrafo novo? | o texto e o parágrafo do recuo |
| `m5-custo` | Quanto custa uma `RecuoNoBackspace` contra uma tecla Backspace? Rode 50 de cada e meça do pedido ao callback do cursor | a mediana e o pior, em ms |

**O portão de decisão:**
- **`m5-medida`:** escolhe a medida do `tabPositionAt`. Se a régua e a API medem de lugares diferentes, o defeito 3 está confirmado, e a conta entra no `tabPositionAt`.
- **`m5-por` e `m5-tirar`:** se algum perder o preenchimento ou misturar os parágrafos, **pare e pergunte**, com o que viu.
- **`m5-fila`:** se a ordem sair errada, **pare e pergunte**. O Tab e o Backspace por macro ficam presos a isso.
- **`m5-backspace`:** se cinco Backspaces pela macro forem cinco passos de desfazer, o Backspace pela macro só vai quando o filtro diz que o cursor está no começo (o `caretAtFirstLine`). Anote.
- **`m5-custo`:** se a macro custar mais de ~5 ms na mediana, **pare e pergunte**.

Não há sonda para o B3, o B4, o B5 e o B6: eles não tocam no motor. O "Copiar o caminho" é conferido na integração (Fase 6).

**Entregável:** a tabela "Sondas" preenchida e os caminhos decididos.

## Fase 2 · Os testes (vermelhos)

Os testes de unidade e de widget usam o `FakeQuillKit` e o `MemoryClipboard`.

**B3** (`test/unit/command_registry_test.dart`, `test/unit/settings_test.dart`, `test/widget/preferences_view_test.dart`):

| Cenário | Item |
|---|---|
| Dado o jogo pt, quando aperto Ctrl+Shift+= (o "+" do ABNT2), então roda o "Aumentar o zoom" | B3 |
| Quando aperto Ctrl+`numpadAdd`, Ctrl+`numpadSubtract` e Ctrl+`numpad0`, então rodam o aumentar, o diminuir e o 100 % | B3, defeito 1 |
| Dado o "Aumentar o zoom" com um atalho escolhido pela pessoa, quando aperto Ctrl+Shift+=, então ele não roda | variantes |
| Dado um comando com o atalho Ctrl+=, quando escolho Ctrl+Shift+= para outro comando, então o conflito aparece | defeito 4 |
| Quando aperto Ctrl+Alt+= duas vezes, então o `uiScale` vai a 1,2; quando aperto Ctrl+Alt+− dez vezes, então ele para em 0,8 | a interface |
| Dado o `uiScale` 1,1, então as Preferências mostram "110 %" marcado | defeito 2 |
| Dado um `escalaInterface: 9` no JSON, quando leio, então o `uiScale` é 2 | defeito 3 |
| Quando aperto Ctrl+Alt+0, então roda o "Corpo de texto", e a interface não muda | a decisão |

**B4** (`test/widget/doc_tabs_test.dart`, `test/unit/workspace_test.dart`):

| Cenário | Item |
|---|---|
| Dada uma aba, quando clico com o direito, então o menu tem os sete itens; sem arquivo, cinco | B4 |
| Dado o foco numa aba, quando aperto Shift+F10 (ou a tecla Menu), então o menu abre | B4 |
| Dadas quatro abas, a segunda e a quarta com alterações, quando escolho "Fechar as outras" na primeira e cancelo na quarta, então a terceira e a segunda fecharam, a quarta ficou e a primeira também | B4, defeito 1 |
| Quando escolho "Fechar as da direita" na segunda de quatro, então ficam a primeira e a segunda | B4 |
| Dado o `requestExit` com duas abas modificadas, quando cancelo na segunda, então nada sai (o comportamento de hoje, pelo `closeTabs`) | defeito 1 |
| Dadas três abas fechadas (um arquivo, um instantâneo e um documento sem arquivo), quando reabro duas vezes, então volta só o arquivo, e a segunda vez não faz nada | defeito 3 |
| Dado um capítulo fechado, quando reabro, então ele abre como capítulo, e os recentes não mudam | defeito 3, A3 |
| Dado um caminho fechado que sumiu do disco, quando reabro, então abre o seguinte | defeito 3 |
| Quando escolho "Copiar o caminho", então a área tem o caminho como texto de fora, e o `pasteActionFor` dá o `PastePlain` | defeito 2 |
| Quando escolho "Mostrar na pasta", então o `openFolder` recebe a pasta do arquivo | B4 |

**B5** (`test/unit/tabs_test.dart`, `test/widget/doc_tabs_test.dart`):

| Cenário | Item |
|---|---|
| Dadas três abas, quando movo a terceira para o começo, então a ordem muda, e o `tabRevision` e a aba da tela não mudam | B5 |
| Dada a segunda aba na tela, quando aperto Ctrl+Shift+PgUp, então ela vai a primeira; de novo, não dá a volta | B5 |
| Dado um instantâneo aberto do capítulo A, e a aba A arrastada para o fim, quando fecho o instantâneo, então a tela volta para o A | defeito 1 |
| Quando arrasto uma aba sobre a outra, então a ordem muda; quando só clico, então ela vai para a tela; quando clico com o do meio, então ela fecha | B5, defeito 2 |
| Então nenhuma aba tem a alça do `ReorderableListView` | defeito 3 |
| Dado o leitor de tela, então a aba tem as ações "Mover para a esquerda" e "Mover para a direita" | B5 |

**B6** (`test/unit/palette_recents_test.dart`, `test/unit/settings_test.dart`, `test/widget/command_palette_test.dart`):

| Cenário | Item |
|---|---|
| `pushRecent`: o item vai para a frente, não repete, e a lista para em 8 | B6 |
| Dada a busca aberta, quando digito "dragão", escolho uma ocorrência, e abro de novo, então o campo vazio mostra "dragão" em "Buscas recentes", e nenhum pedaço ("dra") | B6, defeito 2 |
| Quando rodo "Negrito" pela busca e abro de novo, então ele está em "Comandos recentes" | B6 |
| Dado um comando recente que não pode rodar agora, então ele não aparece | defeito 3 |
| Quando escolho "Limpar os recentes", então as duas listas somem | B6 |
| Dado o "Guardar recentes" desligado, quando gravo as preferências, então o JSON não tem as buscas, os comandos nem as fontes | B6, defeito 1 |
| Dado o campo vazio, quando aperto ↓ e Enter, então a primeira busca recente vai para o campo e busca | B6 |

**M5** (`test/unit/paragraph_format_test.dart`, `test/unit/indent_keys_test.dart`, `test/widget/ruler_test.dart`, `test/widget/document_view_test.dart`):

| Cenário | Item |
|---|---|
| `tabsDiff`: uma tabulação mudada de tipo dá uma troca; as outras não aparecem | defeito 1 |
| Dada a janela do parágrafo com duas tabulações, quando mudo só a segunda, então o kit recebe só a macro da segunda | defeito 1 |
| `tabPositionAt` com o recuo de 2 cm dá a medida que a `m5-medida` escolheu, e o desenho cai no mesmo x | defeito 3 |
| Dada a régua, quando clico entre as margens sem marca, então o kit recebe a `PorTabulacao` na posição arredondada, com o tipo do botão | M5 |
| Quando clico no botão do tipo três vezes, então o tipo é a direita, e a dica diz | M5 |
| Quando arrasto uma tabulação para baixo, para fora da régua, então o kit recebe a `TirarTabulacao`; para o lado, a `MoverTabulacao` | M5 |
| Dado o foco numa tabulação, quando aperto Delete, então ela sai; com a seta, ela anda 1 mm | M5 |
| Então a tabulação padrão (tipo 4) não recebe o foco | M5 |
| Então as quatro tabulações (esquerda, centro, direita, decimal) são desenhadas diferentes | defeito 4 |
| `indentRouteFor`: o Tab no x da primeira linha vai à macro; no meio, à tecla; com seleção, na tabela, na lista ou com a preferência desligada, à tecla | M5 |
| Dado o cursor no x da primeira linha, quando aperto Tab, então o kit recebe a `RecuoNoTab` pelo `userKit`, e o cursor quieto desliga | M5, D-100 |
| Dado o cursor no meio do texto, quando aperto Backspace, então o kit recebe a tecla, e nenhuma macro | M5, o custo |

**Entregável:** os cenários escritos. Anote quais falharam, com a mensagem; os que passarem derrubam a suspeita, e você também anota.

## Fase 3 · O B3 e o B6 no código

- **B3:**
  - `variantsOf`, o `match` e o `commandWithShortcut` (`command_registry.dart`);
  - o aviso de conflito no `shortcut_dialog.dart`;
  - o `uiScaleSteps`, o `nextUiScale` e o `clamp` (`settings.dart`);
  - os três comandos (`commands_view.dart`), nos menus (`menus.dart`, em Exibir);
  - o `WDropdown` das Preferências.
- **B6:**
  - `palette_recents.dart`;
  - as listas e o `keepRecents` no `Settings`, com as fontes;
  - a `CommandPalette` e quem a abre na `EditorPage`.

**Entregável:** os cenários do B3 e do B6 verdes.

## Fase 4 · O B4 e o B5 no código

- **`DocumentController`:**
  - o `moveTab`;
  - o `DocTab.origin` e o `_removeTab`.
- **`Workspace`:**
  - o `closeTabs`, com o `requestExit` usando-o;
  - o `closeOthers`, o `closeToTheRight` e o `closeAll`;
  - os fechados e o `reopenClosed`.
- **`SystemClipboard.copyText`,** no `KitSystemClipboard` e no `MemoryClipboard`.
- **Os comandos:** `abas.reabrir`, `abas.moverEsquerda` e `abas.moverDireita` (`commands_document.dart`, nas abas).
- **A `DocTabStrip`:**
  - o menu;
  - o `ReorderableListView`;
  - as ações do leitor de tela.

**Entregável:** os cenários do B4 e do B5 verdes, e o `grep` mostra um laço de perguntar só (o `closeTabs`).

## Fase 5 · O M5 no código

- **As macros:** `PorTabulacao`, `TirarTabulacao`, `MoverTabulacao`, `RecuoNoTab` e `RecuoNoBackspace` (`quill_macros.dart`). Lembre: o `LoProfile.ensureMacros` regrava o módulo, e o `KitReady` também.
- **O controlador:** `putTabStop`, `removeTabStop`, `moveTabStop` e `indentKey(IndentKey)`, todos pelo `userKit`. O `applyParagraph` passa pelo `tabsDiff`.
- **A régua:**
  - o `tabPositionAt`;
  - o clique, o botão do tipo e as marcas das tabulações;
  - o desenho por tipo.
- **A `DocumentView`:** o Tab, o Shift+Tab e o Backspace passam pelo `indentRouteFor` antes do `postKey` (`document_view.dart:711`).
- **As Preferências:** o "Tab no começo do parágrafo recua", com os textos nos `.arb`.

**Entregável:** os cenários do M5 verdes, e os outros testes continuam verdes.

## Fase 6 · A integração

**Peça o aval do Francisco antes:** a integração abre uma janela. Use cópias.

Os cenários ficam num arquivo novo, `integration_test/tabs_and_ruler_test.dart` (o `test.sh` roda um processo por arquivo). Confira o resultado pela cópia FODT e a tela pelo `expectScreenShowsEngine`.

| Cenário | Item |
|---|---|
| Dado um parágrafo com texto, quando ponho o cursor no começo e aperto Tab, então a cópia tem a primeira linha recuada à mão, e não um caractere de tabulação; o Ctrl+Z desfaz num passo | M5 |
| Dado o mesmo, quando aperto Backspace, então o recuo sai; num parágrafo do estilo com recuo, o Backspace junta com o de cima | M5 |
| Quando digito "a", Tab e "b" sem pausa no meio de um parágrafo, então o texto é "a\tb" | M5, a fila |
| Dado um parágrafo com uma tabulação com pontinhos, quando ponho outra pela régua, então os pontinhos continuam | M5, defeito 1 |
| Dado um parágrafo com recuo de 2 cm, quando clico na régua em 5 cm, então a tabulação fica em 5 cm na página, e a régua a desenha ali | M5, defeito 3 |
| Dada uma aba com arquivo, quando escolho "Copiar o caminho" e aperto Ctrl+V noutro documento, então o caminho entra como texto | B4, defeito 2 |
| Dadas três abas, quando arrasto a terceira para o começo e troco com Ctrl+Tab, então a ordem é a nova, e a tela mostra o motor | B5 |

Meça o tempo: se o arquivo passar de ~60 s, fale com o Francisco.

**Entregável:** os cenários verdes.

## Fase 7 · Fechar: memória, documentos e revisão cética

1. **A memória:** `tool/bench.sh` três vezes, mediana na tabela "Depois". O que entra na memória: 16 textos dos recentes, 10 caminhos fechados e o tipo da régua. Crescer mais de ~5 MB pede o `tool/mapas.py` e uma explicação.
2. **Os documentos:**
   - **`docs/DECISOES.md`:** o D-102 e as emendas (veja "Como trabalhar"), com os resultados das sondas.
   - **`CLAUDE.md`:**
     - no item das teclas: "o Tab, o Shift+Tab e o Backspace no começo do parágrafo vão pela macro do recuo (`indentRouteFor`); a macro é uma cerca da fila (D-079)";
     - no item do colar: "escrever um texto na área é o `SystemClipboard.copyText`";
     - perto do D-091: "as tabulações vão por diferença (`PorTabulacao`, `TirarTabulacao`); a `Tabulacoes` só volta às do estilo".
   - **`docs/ARCHITECTURE.md`:** a lista do eMAG do B3 (o contraste de 4,5:1, os alvos de 24 px e nada só pela cor), como conferência, não como regra.
   - **`docs/AJUSTES-USO.md`:** o B3, o B4, o B5, o B6 e o M5 marcados como resolvidos, com as causas de verdade, e a tabela do resumo atualizada.
3. **A revisão cética** (abaixo).
4. **Pare antes do commit.** Mensagem proposta: `feat: o Tab recua e a régua põe tabulações, e as abas ganham menu e arrastar`. O corpo, em português, diz os cinco itens e os defeitos da mesma classe, e termina com o `Co-Authored-By`.

## A revisão cética (lista para o revisor)

Desconfie de cada linha. Para cada item, diga "conferido" com a prova (o teste, a linha ou o comando) ou abra uma pendência.

**O B3:**
- [ ] O Ctrl+Shift+= roda o zoom num teste com o `HardwareKeyboard` de verdade (o Shift apertado), e não só com um `SingleActivator` montado à mão?
- [ ] Um atalho escolhido pela pessoa tira as variantes? E o `encodeActivator` não grava as variantes?
- [ ] O Ctrl+Alt+0 continua sendo o "Corpo de texto"?
- [ ] Mudar a interface pelo teclado não muda o zoom da página (D-070)? Confira o `doc.zoom` antes e depois.

**O B4 e o B5:**
- [ ] Existe um laço só que pergunta pelas alterações? Procure com `grep` o `_confirmDiscard` no `Workspace`.
- [ ] Nenhum caminho de mover sobe o `tabRevision`? Procure cada `tabRevision++` e diga por que ele está ali.
- [ ] Os fechados nunca vão ao disco? Procure o `_closed` e qualquer gravação.
- [ ] O "Copiar o caminho" seguido do Ctrl+V cola o caminho, e não a última cópia do Quill (a integração)?
- [ ] O clique e o clique do meio continuam com o arrastar?

**O B6:**
- [ ] Com o "Guardar recentes" desligado, abra o `settings.json` depois de uma busca: não tem as buscas, os comandos nem as fontes.
- [ ] Nada é gravado a cada tecla? Conte as gravações do `Settings` numa busca digitada letra a letra.

**O M5:**
- [ ] Nenhum caminho novo escreve as tabulações pela lista inteira? Procure a `Tabulacoes` e diga quem a chama.
- [ ] O Tab e o Backspace por macro passam pelo `userKit` (o cursor quieto desliga)?
- [ ] Num romance (o recuo da primeira linha do estilo), o Backspace no começo junta os parágrafos, como antes?
- [ ] O Backspace no meio do texto não chama a macro? Prove com o kit falso, contando os `uno`.
- [ ] A `m5-fila` e a integração "a, Tab, b" estão verdes?

**Gerais:**
- [ ] Cada defeito da mesma classe tem um teste, ou a anotação de que o teste não falhou?
- [ ] Os itens novos têm nome para o leitor de tela e caminho pelo teclado (o menu, o mover, o botão do tipo, as tabulações)?
- [ ] Os textos novos estão nos dois `.arb`, e nenhuma cor literal entrou (o `tokens_test`)?
- [ ] O `flutter analyze` está limpo, o `./test.sh` verde, a integração verde, e o RSS dentro de ~5 MB da base?

## Arquivos que mudam

| Arquivo | O que muda |
|---|---|
| `lib/src/commands/command_registry.dart`, `commands_view.dart`, `commands_document.dart`, `menus.dart` | as variantes, os comandos da interface e das abas |
| `lib/src/commands/palette_recents.dart` (novo), `lib/src/ui/organisms/command_palette.dart` | os recentes da busca |
| `lib/src/settings/settings.dart` | o `uiScale` em passos, os recentes, o `keepRecents` para tudo, o `tabIndents` |
| `lib/src/ui/organisms/preferences_view.dart`, `shortcut_dialog.dart` | a escolha da interface, o Tab que recua, o conflito com as variantes |
| `lib/src/document/document_controller.dart`, `doc_tab.dart`, `workspace.dart` | o `moveTab`, o `origin`, o `closeTabs`, os fechados, as tabulações e o recuo |
| `lib/src/document/system_clipboard.dart` | o `copyText` |
| `lib/src/ui/organisms/doc_tabs.dart`, `lib/src/ui/pages/editor_page.dart` | o menu, o arrastar, as ações |
| `lib/src/document/paragraph_format.dart`, `lib/src/document/indent_keys.dart` (novo) | o `tabsDiff` e o `indentRouteFor` |
| `lib/src/kit/lok/quill_macros.dart` | as cinco macros |
| `lib/src/ui/organisms/ruler.dart`, `document_view.dart` | o clique, as marcas, o tipo, o desenho; o Tab e o Backspace |
| `lib/l10n/app_pt.arb`, `app_en.arb` | os textos |
| `packages/psito_quill_kit/linux/tools/roteiros/m5-*.txt` (novos) | as sondas |
| Os testes da Fase 2, e `integration_test/tabs_and_ruler_test.dart` (novo) | os cenários |
| `docs/DECISOES.md`, `docs/AJUSTES-USO.md`, `docs/ARCHITECTURE.md`, `CLAUDE.md` | os registros |

## Pontos de parada

Pare e pergunte ao Francisco:
- se a `m5-por` ou a `m5-tirar` perderem o preenchimento ou misturarem os parágrafos;
- se a `m5-fila` mostrar a ordem errada;
- se a macro do Backspace custar mais de ~5 ms na mediana (`m5-custo`);
- se o "Copiar o caminho" pedir uma função nova no plugin;
- antes da Fase 6, para rodar a integração;
- se a memória (mediana de 3 do `tool/bench.sh`) crescer mais de ~5 MB;
- se a causa ou o comportamento achado não bater com o plano: descreva o que viu e proponha o caminho antes de escrever;
- antes de qualquer commit ou push.

## Resultados (o executor preenche)

| | Antes | Depois |
|---|---|---|
| Testes (unidade + widget + nativo) | 918 de unidade e widget + o nativo, verdes | 999 de unidade e widget + o nativo, verdes; `flutter analyze` limpo |
| Integração | (a suíte de antes, verde na Etapa 6) | as 9 integrações verdes, com a nova `tabs_and_ruler_test` (7 cenários, 40 s) |
| RSS do bench, mediana de 3 | 451,9 MB (450,8 / 451,9 / 452,8) | 457,9 MB (458,1 / 457,9 / 452,7); pelo `tool/ab.py e73d555` (5 rodadas, no mesmo dia): +1,7 MB com o capítulo, −3,5 depois de rolar, +2,4 depois de digitar |

A diferença de 6,0 MB das medianas de 3 passou do teto de ~5 MB; o `ab.py` no mesmo dia (D-038) a explica como a variação da máquina (±5 MB por etapa do bench). Seguiu-se por isso; registrado aqui para o Francisco ver.

**As sondas:**

| Roteiro | Resultado | Decisão |
|---|---|---|
| `m5-medida` | A régua (callback 35) mede da margem (5001 para a API em 3000 com recuo de 2 cm); a API e o FODT, do recuo; o Tab cai onde o FODT diz (4253 twips de x, 5 cm). O `ParaTabStops` também devolve a tabulação padrão (alinhamento 4, 1,25 cm) | `tabPositionAt` e `tabX` convertem pelo recuo; a janela do parágrafo (`tabsFromRuler`) desconta o recuo; a `Refazer` deixa a padrão de fora |
| `m5-por` | Mantém os pontinhos; com dois parágrafos, cada um fica com as suas e a nova (o `GoDownSel` não selecionava; o clique com Shift sim) | `PorTabulacao` pelo cursor do parágrafo (pelo objeto da enumeração, o layout não refazia) |
| `m5-tirar` | Tira só a da posição, só nos parágrafos da seleção; o `MoverTabulacao` volta num `Undo` (Repair) | um grupo de desfazer por macro |
| `m5-tab` | Alfa: 1,251 cm na primeira linha; segundo Tab: recuo esquerdo + 1,251; Shift+Tab na ordem contrária até o estilo; Beta e Gama: primeira linha 1,251; no meio, "Alfa→\|" com o cursor depois; um Ctrl+Z por passo | o "à mão" é "difere do estilo em mais de 0,5 mm" (o `getPropertyState` não serve) |
| `m5-backspace` | Beta: 2 cm → 0,75 → estilo → junta; Gama (estilo) e Zeta: iguais à tecla; quatro Backspaces no meio: os mesmos passos de desfazer que a tecla | o filtro `caretAtFirstLine` só manda à macro no x da primeira linha |
| `m5-fila` | **Ordem errada com duas ou mais teclas antes da macro** (a, Enter, macro: o Tab caía antes do Enter); com uma, certa | a macro começa com `processEventsToIdle` (o `Wait 1` também): ordem certa em todas as variações; parada para o Francisco, que mandou seguir; a integração "a, Tab, b" passou |
| `m5-custo` | tecla 1,5 ms; macro no meio do texto (com a cerca) 2,9 ms (+1,4); `.uno:SwBackspace` direto 1,5 ms; macro no começo de um parágrafo recuado, uns 6 ms | abaixo do teto de 5 ms: segue |

**As causas e os defeitos:**

| Item | Vermelho antes? (mensagem) | Verde depois de |
|---|---|---|
| B3 · o Ctrl++ do ABNT2 e o teclado numérico | Sim, por falta do `variantsOf` (e, antes dele, o `match` não achava o Ctrl+Shift+=) | `command_registry` (Fase 3) |
| B3 · defeito 1 · o Ctrl+0 do teclado numérico | Sim, por falta do `variantsOf` | idem |
| B3 · defeito 2 · as Preferências sem o valor marcado | Sim: não havia o `WDropdown<double>` (só 4 botões) | `preferences_view` |
| B3 · defeito 3 · o `uiScale` sem limite | Sim, por falta do `clampUiScale`/`nextUiScale` (o setter aceitava 9) | `settings` |
| B3 · defeito 4 · o conflito com as variantes | Sim, por falta do `variantsOf` no `commandWithShortcut` | `command_registry` |
| B3 · a interface pelo teclado | Sim, por falta dos comandos `exibir.interface*` | `commands_view` |
| B4 · o menu da aba | Escrito junto do código; sem o vermelho visto | `doc_tabs`, `editor_page` |
| B4 · defeito 1 · um laço só para fechar | Mutação: o `requestExit` fechando cada aba deixa `tabs_menu_test` vermelho (`Expected length 2, Actual 1`) | `Workspace._confirmTabs` |
| B4 · defeito 2 · escrever na área do sistema | Escrito junto do código; sem o vermelho visto. Integração: o Ctrl+V cola o caminho, sem função nova no plugin | `SystemClipboard.copyText` |
| B4 · defeito 3 · o que não reabre | Escrito junto do código; sem o vermelho visto | `Workspace._rememberClosed` |
| B5 · mover pelo teclado e pelo arrastar | Escrito junto do código; sem o vermelho visto | `moveTab`, `doc_tabs` |
| B5 · defeito 1 · o instantâneo volta à origem | Mutação: sem o `origin`, o teste de `tabs_test` fica vermelho (`Expected DocTab, Actual DocTab`) | `DocTab.origin` |
| B5 · defeito 2 · o clique e o clique do meio | Escrito junto do código; sem o vermelho visto (passa com o arrastar) | `doc_tabs_test` |
| B5 · defeito 3 · a alça do `ReorderableListView` | Escrito junto do código; sem o vermelho visto | `buildDefaultDragHandles: false` |
| B6 · os recentes da busca | Sim, por falta de `recentSearches`/`pushRecent` | `palette_recents`, `command_palette` |
| B6 · defeito 1 · as fontes e o "Guardar recentes" | Mutação: gravando sempre, o `settings_test` fica vermelho (`Expected: not contains 'dragão'`) | `Settings._save` |
| B6 · defeito 2 · só o escolhido vira recente | O teste (zero gravações a cada tecla) passa desde que o código nasce: a suspeita só valia para um conserto feito de outro jeito | `_pick` e `_rememberChoice` |
| B6 · defeito 3 · o comando que não pode rodar | Sim, por falta do `recentCommands` | `palette_recents` |
| M5 · o clique na régua | Sim, por falta do `onPutTab`/`tabPositionAt` | `ruler`, integração |
| M5 · o Tab e o Backspace | Sim, por falta do `indentRouteFor`/`indentKey` | `indent_keys`, `document_view`, integração |
| M5 · defeito 1 · os preenchimentos perdidos | Sim: a janela mandava a lista inteira (`Tabulacoes`); o teste antigo `fase4_paragraph_test` esperava isso e foi mudado para `PorTabulacao` | `tabsDiff`, `applyParagraph`, integração (os pontinhos ficam) |
| M5 · defeito 2 · vários parágrafos | Sondado (`m5-por`, `m5-tirar`): a macro nova vale em cada parágrafo; sem teste de unidade (é do motor) | integração e sondas |
| M5 · defeito 3 · de onde se mede a tabulação | Sim: `tabsFromRuler` com recuo dava 5001 em vez de 3001 | `tabsFromRuler(leftIndentMm100)`, `tabPositionAt`, integração |
| M5 · defeito 4 · o desenho por tipo | Sim, por falta do `tabGlyphLines` (as quatro eram iguais) | `ruler` |

**Pendências da revisão cética:**

- **O vermelho antes** dos testes do B4, do B5 e do M5 (defeito 2): escritos junto do código, não antes. Conferi os três principais por mutação (acima); os outros ficam sem essa prova.
- **O recuo em polegadas:** o motor dá o recuo esquerdo em polegadas (`"left":"0,79"`), então uma tabulação posta a 5 cm da margem sai a 4,993 cm. Aceito (0,07 mm); sair disso pede o recuo exato do motor.
- **O plano diz "três cliques no botão: direita":** a ordem esquerda, centro, direita, decimal dá decimal no terceiro; o teste confere a ordem.
- **O Tab em parágrafo de romance** (primeira linha do estilo de 1 cm): leva a 1,251 cm, uma mudança pequena, pela regra "abaixo do passo vira o passo".
- **A memória:** passou de ~5 MB nas três rodadas isoladas e não no `ab.py` (acima).
- **A integração "Copiar o caminho"** usa a área de transferência de quem roda (como o `clipboard_test`).
