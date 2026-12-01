# Ajustes do uso · Etapa 5 (C4, A4 e M4: as cenas e a busca)

Plano de execução para um agente (Sonnet) implementar, testar e revisar o C4, o A4 e o M4 do `docs/AJUSTES-USO.md`. Escrito em 30/11/2026, sobre o commit `04e400a`; as linhas citadas podem ter andado. Segue o molde dos `docs/AJUSTES-ETAPA1.md` a `ETAPA4.md`.

## Contexto

- **C4 · A cena salta para o parágrafo anterior.** Com o cursor numa linha vazia ou no fim de um parágrafo, a "Nova cena" põe o separador no fim do parágrafo de cima. No `lok_script`, a sequência do `insertScene` faz o certo, então o salto vem do caminho do app. O estado é "a reproduzir": o primeiro entregável é um teste que mostre o defeito.
- **A4 · A busca não percorre o livro.** A busca no livro (D-080) existe só no painel Localizar, no "No livro", que nasce desligado. A busca única (Ctrl+L, D-050), que é a que se usa, só vê o capítulo da tela.
- **M4 · Ctrl+U não leva a seleção à busca.** O `openFind` e o `openPalette` não semeiam o campo com a seleção.

**Decidido com o Francisco** (AJUSTES-USO, as respostas):
- **o parágrafo não se divide.** Numa linha vazia, a cena entra nela; no fim de um parágrafo, na linha seguinte; no meio, depois do parágrafo, como hoje;
- o salto para o parágrafo anterior é um defeito a reproduzir.

## As causas achadas na investigação

### C4: quatro caminhos podem tirar o cursor do lugar

O `insertScene` (`lib/src/document/scene_ops.dart:37`) faz assim:

```dart
if (!await ensureSceneStyle() || !canEdit) return false;   // pode ir à cópia
userKit.uno('.uno:GoToEndOfPara');
userKit.uno('.uno:InsertPara');
userKit.uno('.uno:InsertPara');
userKit.uno('.uno:GoUp');            // visual: a linha de cima na tela
userKit.uno('.uno:InsertText', '* * *');
applyParagraphStyle(sceneStyleName);
userKit.uno('.uno:GoDown');
```

As suspeitas, na ordem do que é mais provável:

1. **O `ensureSceneStyle` mexe no cursor.** Sem o estilo "Cena", o `patchStyles` (`page_format.dart:44`) grava a cópia (`exportTo`), converte e carrega o ODT pelo `.uno:LoadStyles` com `overwrite`, e depois grava uma cópia de cerca (`fence`). Ninguém conferiu onde o cursor fica depois disso. Isso explicaria por que acontece mais na **primeira** cena de um capítulo.
2. **O `GoUp` e o `GoDown` são visuais.** Eles andam por linhas da tela, não por parágrafos. Com o estilo "Cena" já aplicado embaixo (o espaço antes, o centralizado), ou com o parágrafo de cima quebrado em várias linhas, "subir uma linha" pode cair em outro lugar.
3. **Uma tecla ainda na fila do motor.** O `postKeyEvent` do LOK põe a tecla na fila da thread principal do LibreOffice, e o `postUnoCommand` roda na hora, na thread do kit (o comentário do `scene_ops.dart` já viu isso). Se o Enter que criou a linha vazia ainda não foi processado, a cena entra antes dele.
   - Na prática, a pessoa clica o botão centenas de milissegundos depois do Enter, então esta é a mais fraca. Ela só acontece com a thread principal ocupada (a cópia do salvamento automático, a ortografia).
   - O teste decide. Se ele não falhar, a suspeita cai.
4. **A linha vazia não vira a cena** (desenho, não defeito). Hoje, numa linha vazia, o separador vem **uma linha abaixo** e a vazia fica em cima. O pedido é que a linha vazia vire a cena.

**A mesma classe (o cursor depois de um caminho longo, e a cena como uma ação só):**

1. **A capitular** (`setDropCap`, `page_format.dart:140`) também aplica o estilo **depois** do `patchStyles`. Se a suspeita 1 se confirmar, a capitular vai para o parágrafo errado.
   - Isso toca o M6 (a capitular desenha errado, Etapa 6). Conserte aqui só o cursor, pelo mesmo caminho, e anote no M6 que uma das causas pode ter saído.
2. **O Ctrl+Z da cena** desfaz em pedaços. São quatro ações no motor (dois `InsertPara`, o `InsertText` e o `StyleApply`), então o primeiro Ctrl+Z tira só o estilo, e o separador fica como texto solto.
3. **O teste de integração que existe não confere o lugar.** Em `integration_test/engine_test.dart:958` ele conta as cenas (`scenes.length`), mas não diz onde o separador entrou.
4. **O teste de unidade amarra a sequência de comandos** (`test/unit/scene_flows_test.dart:72`). Ele vai mudar com o conserto, e isso é esperado: o que ele protege (nenhuma tecla, o estilo uma vez só) continua.
5. **Fora do corpo do texto** (numa tabela, numa nota de rodapé, no cabeçalho), a cena entra lá dentro. Uma cena não tem sentido nesses lugares.

### A4: a busca única não conhece o livro

- A busca única (`lib/src/ui/organisms/command_palette.dart`) tem duas seções, "No documento" (o `doc.searchText`) e "Comandos".
- O livro está no `FindPanel` (`find_panel.dart:79`, o `_inBook = false`), e ele volta desligado a cada vez que o painel abre.
- O `Workspace.searchBook` (`workspace.dart:389`) lê **todos** os capítulos num isolate, inclusive o da tela, pela cópia da busca (`searchCopy(fresh: true)`).
- A regra "um isolate de cada vez, e a última pergunta vale" está escrita **dentro** do `FindPanelState` (`_bookRunning`, `_bookAgain`, `_runBook`). Para a busca única usar a mesma regra, ela precisa sair dali, ou vai ser copiada.

**A mesma classe (a busca que perde o escopo ou a última pergunta):**

1. O `FindPanel` esquece o "No livro" a cada abertura. Esse é o próprio A4, no painel.
2. **O "Com opções" da busca única abre o painel sempre no capítulo**, mesmo quando a pessoa via os resultados do livro.
3. **Se o `searchBook` dá erro, o painel mostra "nenhuma ocorrência"** (`_runBook`, `on Object` → `empty`). Quem lê acha que o livro não tem a palavra. Mostre o aviso de erro em vez da lista vazia.
   - Confira antes se existe um texto pronto nos `.arb`; se não, crie.

### M4: o campo não recebe a seleção, e o semear se perde

- O `openFind` (`editor_page.dart:865`) só abre o painel. O `initialText` do `FindPanel` é o `_findSeed` ou a última busca, e ele é lido **só no `initState`** (`find_panel.dart:100`).
- O `requestTextSelection` existe na porta (`quill_kit.dart:614`, o falso responde o `selectedText`). Mas a resposta (`TextSelectionContent`) é **ignorada** no controlador (`document_controller.dart:2504`): ninguém mais a pede desde o D-099.

**A mesma classe:**

1. **Com o painel já aberto,** o `openFind` só devolve o foco (`_find == replace` → `focusField`) e **joga fora o `_findSeed`**. O "Com opções" da busca única com o painel já aberto perde o que foi digitado. Selecionar outra palavra e apertar Ctrl+U também não a leva.
2. A busca única (Ctrl+L, Ctrl+F) também não recebe a seleção.

## O desenho

### C4: a cena é uma macro do Quill, com o lugar guardado

**1. A cena vira uma macro (Command, como o `Colar` do D-098 e as do D-090).**
- Uma `Sub NovaCena(separador As String)` em `lib/src/kit/lok/quill_macros.dart`. Ela trabalha pela API do texto, por parágrafos e não por linhas da tela, e roda no motor, na ordem da fila:
  1. abre um contexto de desfazer: `ThisComponent.getUndoManager().enterUndoContext(...)`, com um nome que vem da Fase 1 (o nome do Ctrl+Z não aparece na interface do Quill);
  2. pega o cursor da vista. Se ele não está no corpo do texto (`vc.getText()` não é o `ThisComponent.getText()`, ou está numa tabela: `vc.TextTable`), sai sem fazer nada;
  3. recolhe a seleção para o fim e pega o parágrafo do cursor (um cursor de texto: `gotoStartOfParagraph` e `gotoEndOfParagraph`, com seleção);
  4. **com o parágrafo vazio:** escreve o separador nele, aplica o estilo "Cena" (`ParaStyleName`) e insere um parágrafo depois, no estilo do parágrafo que veio antes da cena (ou no estilo padrão do corpo, conforme a Fase 1);
  5. **com texto:** vai ao fim do parágrafo, insere um parágrafo com o separador no estilo "Cena", e mais um vazio depois;
  6. leva o cursor da vista ao parágrafo vazio de baixo;
  7. fecha o contexto de desfazer (`leaveUndoContext`), também em erro (`On Error Goto`).
- O separador vai como `MacroText` (hexadecimal), pela regra do D-090, mesmo sendo nosso (`sceneSeparatorText`).
- O `insertScene` fica assim:

  ```dart
  if (!await ensureSceneStyle() || !canEdit) return false;
  userKit.uno(quillMacro('NovaCena', [MacroText(sceneSeparatorText)]));
  ```

- **Por que uma macro, e não os comandos:**
  - acaba com o `GoUp` e o `GoDown` visuais (a suspeita 2);
  - sabe se o parágrafo está vazio sem perguntar ao motor e esperar a resposta (a suspeita 4);
  - é um Ctrl+Z só (o defeito 2);
  - recusa a tabela e a nota (o defeito 5).
- **O estilo do parágrafo de baixo:** hoje ele herda o "Cena" e é trocado pelo `InsertPara`, que aplica o "estilo seguinte". Na macro, use o estilo do parágrafo de onde a pessoa saiu (o de cima da cena). A Fase 1 confere que o `ParaStyleName` faz isso sem trazer o centralizado.

**2. O lugar do cursor sobrevive ao `patchStyles`, só se a Fase 1 mostrar que ele sai do lugar.**
- O conserto vai **no `patchStyles`**, não no `insertScene`. Assim, a cena, a capitular e o que vier depois ganham juntos.
- O caminho sai da Fase 1, entre dois:
  - **(a) uma macro guarda o lugar.** `Sub GuardarLugar()` põe o `vc.getStart()` numa `Global QuillLugar As Object`, e `Sub VoltarLugar()` faz `vc.gotoRange(QuillLugar, False)` e solta o objeto. Um `XTextRange` acompanha o texto, não entra no documento, nem no Ctrl+Z, nem no "modificado". É o preferido;
  - **(b) um marcador** (`.uno:InsertBookmark`, como o `markAndCopy`), se o (a) não sobreviver ao `LoadStyles`. Ele entra no documento e no Ctrl+Z, então é tirado logo depois.
- **Se a sonda mostrar que o cursor fica no lugar, nada disso entra.** A suspeita 1 cai, e a capitular continua como está.

**3. A tecla na fila (a suspeita 3), só se o teste falhar.**
- Se o teste "Enter e a cena logo depois" falhar, o kit ganha uma cerca antes dos comandos que dependem do cursor:
  - **o preferido:** a própria macro. Se a Fase 1 mostrar que o `postUnoCommand` de uma macro espera a fila de teclas (o Basic roda com o `SolarMutex` e reprocessa os eventos), a macro já resolve, e nada mais entra;
  - **senão:** o `LokEngine::uno` processa os eventos pendentes antes do comando. Isso pede a sonda do que a 24.2 oferece pelo LOK (por exemplo, um `postUnoCommand` sem efeito com `notifyWhenFinished`, esperando o `UNO_COMMAND_RESULT`).
- Se o teste passar, a suspeita cai e nada entra. Anote isso no D-079.

### A4: a busca única procura no livro

**1. A regra da busca no livro sai do painel e vira um objeto pequeno.**
- O padrão é o *single-flight* com a última pergunta guardada: uma busca roda, as perguntas que chegam no meio esperam, e só a última roda depois.
- O código vai em `lib/src/book/book_search.dart`, ou num `book_search_runner.dart` ao lado:

  ```dart
  /// Uma busca no livro de cada vez (D-080): a que chega enquanto outra roda
  /// espera, e só a última pergunta vale. Um isolate só, para a memória não
  /// dobrar enquanto se digita.
  class BookSearchRunner {
    BookSearchRunner(this._search);
    final Future<BookSearchResult> Function(SearchQuery q) _search;

    /// O resultado de [q], ou null se outra pergunta chegou depois dela.
    Future<BookSearchResult?> run(SearchQuery q);
  }
  ```

- O `FindPanel` passa a usar o runner (as variáveis `_bookRunning` e `_bookAgain` saem de lá), e a busca única usa o mesmo.
- Os testes de unidade do runner provam:
  - duas perguntas no meio de uma rodam só a última;
  - o erro vira um resultado de erro, não uma lista vazia (o defeito 3).

**2. O `Workspace.searchBook` aprende a pular o capítulo da tela.**
- Ele ganha o parâmetro `{bool skipCurrent = false}`. Com ele ligado, o capítulo que já está na tela fica de fora.
- A busca única já mostra esse capítulo na hora, pelo `searchText`, e uma segunda cópia do motor seria desperdício.

**3. A busca única, com um livro aberto:**
- `showCommandPalette(..., searchBook:)`, dado pela `EditorPage` só com `workspace.book.isOpen`.
- **As seções:**
  1. "Neste capítulo" (o nome atual "No documento" muda só com livro; sem livro, fica "No documento");
  2. "No livro", agrupado por capítulo na ordem do livro: o título e quantas há, e até **5 ocorrências por capítulo**, com a nota "Mais N em <capítulo>";
  3. os comandos;
  4. "Com opções".
- **O tempo:** o capítulo da tela vem depois de 250 ms, como hoje. O livro vem depois de 500 ms, pelo runner. Enquanto ele busca, a seção mostra "Buscando no livro…".
- **A escolha:** um `GoToBookHit(chapterId, hit)` novo no `SearchChoice`. A `EditorPage` chama o `workspace.openBookHit`, que já existe e já trata a aba de fundo e o capítulo fechado.
- **A memória:** o `searchSources` ganha um teto total (`bookHitsTotal = 500` trechos; depois disso, só conta). Assim um livro de 60 capítulos com uma palavra comum não guarda 1.800 trechos. A busca única só **mostra** 5 por capítulo, e a lista inteira fica no painel ("Com opções"), com o `ListView.builder` como hoje.
- **O "Com opções"** leva o escopo: o `OpenFindOptions(query, inBook: true)` quando a pessoa viu o livro. Isso conserta o defeito 2.
- **Sem livro,** nada muda.

**4. O painel Localizar lembra o "No livro".**
- Uma preferência nova, `Settings.findInBook`, gravada como `buscaNoLivro` e começando **ligada**.
- O painel abre com ela quando há livro e a grava quando a pessoa troca.
- A preferência não aparece na janela de Preferências: é o próprio botão do painel. Se isso não servir, pergunte.

### M4: a seleção vai ao campo, quando chega

**1. O controlador sabe pedir a seleção como texto.**
- Um método novo:

  ```dart
  /// A seleção como texto simples, ou null (sem seleção, ou o motor não
  /// respondeu em 1 s).
  Future<String?> selectedText();
  ```

- **O padrão:** uma fila de quem pediu (`Queue<Completer<String?>>`), atendida em ordem pelo `TextSelectionContent` (hoje ignorado em `document_controller.dart:2504`). É o mesmo molde do `_copyWaiters` do `exportTo`.
- Sem seleção (`!hasSelection`), ele responde null na hora, sem ir ao motor.

**2. A regra é uma função pura** (Strategy por função, testável sem tela):

```dart
/// O que a seleção põe no campo da busca: uma linha só, até 200 caracteres,
/// sem as pontas em branco. null: não semeia.
String? findSeedFrom(String? selection);
```

- Vazia, com quebra de parágrafo (`\n`, `\r` ou ` `), ou com mais de 200 caracteres: null.

**3. Quem abre semeia, sem esperar.**
- O `openFind` e o `openPalette` abrem o painel na hora e pedem a seleção.
- Quando ela chega, ela entra no campo, selecionada, **só se a pessoa ainda não digitou**: o campo ainda tem o texto com que abriu.
- **O padrão:** o `FindPanelState` e o `_CommandPaletteState` ganham o `seed(String text)`, chamado pela `EditorPage` pela `GlobalKey` (o `FindPanel` já tem a `_findKey`). A busca única recebe a seleção pelo construtor, como um `Future<String?>`. Use o que der menos código; os dois servem.
- **Com o painel já aberto** (o defeito 1 do M4): o Ctrl+U ou o Ctrl+H com uma seleção trocam o campo pela seleção. Sem seleção, só devolvem o foco, como hoje. O `_findSeed` do "Com opções" também passa a valer com o painel aberto.

## Como trabalhar (vale para todas as fases)

- **BDD e TDD:** cada cenário (Dado / Quando / Então) vira um teste com o nome do cenário, em português. O teste falha primeiro, pelo motivo certo, e você anota a mensagem. Só então vem o código.
- **O C4 é "a reproduzir".** Os testes de integração da Fase 2 vêm **antes** de qualquer mudança no `insertScene`.
  - Uma suspeita cujo teste não falhar cai: anote e não conserte.
  - Um conserto "por via das dúvidas" é proibido.
  - A exceção é a macro, porque ela é o comportamento pedido (a linha vazia vira a cena) e o Ctrl+Z inteiro. O teste desses dois falha hoje por desenho.
- **Ao fim de cada fase:** `flutter analyze` sem avisos, `./test.sh` verde e o entregável conferido. Diga em uma ou duas linhas o que fechou.
- **Regras do CLAUDE.md, sem exceção:**
  - nunca `xdotool`, nunca captura de tela;
  - o motor só pela thread do kit;
  - textos visíveis só nos `.arb`;
  - os testes trabalham em cópias, nunca no Dustland nem no Silicon Gods de verdade;
  - commit só quando o Francisco pedir.
- **As macros** seguem o D-090:
  - os argumentos entre aspas e os textos em `MacroText`;
  - o `LoProfile.ensureMacros` grava o módulo, e o módulo muda com o texto, então um perfil velho recebe a versão nova. Confira que ele regrava quando o texto muda, e não só quando falta.
- **As decisões:** emendas ao D-079 (a cena no cursor, pela macro), ao D-080 (a busca única no livro, o runner, o teto), ao D-050 (a seleção semeia a busca) e, se a Fase 1 confirmar a suspeita 1, ao D-075 (o `patchStyles` guarda o lugar). Uma decisão nova (D-101) só se algo não couber numa emenda.

## Fase 0 · A linha de base

**Entregável:** a tabela "Antes" de "Resultados" preenchida.

1. `git status` limpo.
2. `flutter analyze` e `./test.sh`: anote quantos testes passam.
3. `tool/bench.sh` três vezes: anote a mediana do RSS.
4. Leia no `docs/DECISOES.md`: o D-050, o D-075, o D-079, o D-080, o D-090, o D-098 e o D-029.

## Fase 1 · As sondas (D-029)

Os roteiros ficam em `packages/psito_quill_kit/linux/tools/roteiros/c4-*.txt`, rodados numa cópia de um capítulo com texto e uma linha vazia. Se faltar um passo ao `lok_script` (por exemplo, o de rodar uma macro do perfil, ou o de ler o cursor), acrescente-o, com o teste do nativo se houver.

| Roteiro | Pergunta | O que anotar |
|---|---|---|
| `c4-estilo` | Depois da sequência do `patchStyles` (o `saveAs` da cópia FODT, o `LoadStyles` com o ODT do estilo e o `overwrite`, e a cópia de cerca), o cursor fica no mesmo parágrafo e no mesmo lugar? Teste no fim de um parágrafo, numa linha vazia e no meio de um texto | o cursor antes e depois, em twips |
| `c4-lugar` | Uma `Global` com o `vc.getStart()`, guardada antes do `LoadStyles`, ainda leva ao lugar certo depois (`gotoRange`)? | sim ou não, e o cursor |
| `c4-macro` | A `NovaCena` nos três casos (linha vazia, fim de parágrafo, meio de parágrafo): onde fica o separador, com que estilo, e onde fica o cursor? Na tabela e na nota, ela não faz nada? | a cópia FODT depois, os parágrafos em volta |
| `c4-desfazer` | Um `.uno:Undo` depois da `NovaCena` tira a cena inteira? | a cópia antes e depois |
| `c4-fila` | Teclas (`key` Enter) e, sem esperar, a `NovaCena`: o Enter é processado antes da macro? E antes do `.uno:InsertPara`, para comparar? | a ordem dos parágrafos |
| `c4-estilo-baixo` | O parágrafo de baixo, com o `ParaStyleName` do parágrafo de cima, fica sem o centralizado e sem o espaço da "Cena"? | os atributos na cópia |

**O portão de decisão:**
- `c4-estilo` com o cursor no lugar: a suspeita 1 cai, e o `patchStyles` não muda;
- fora do lugar e `c4-lugar` funcionando: a macro guarda o lugar (o caminho a);
- fora do lugar e `c4-lugar` falhando: o marcador (o caminho b);
- `c4-fila` com o Enter **depois** da macro: a suspeita 3 vira um teste vermelho na Fase 2, e a cerca entra na Fase 3;
- `c4-macro` ou `c4-desfazer` falhando: **pare e pergunte**, com o que viu.

**Entregável:** a tabela "Sondas" preenchida e os caminhos decididos.

## Fase 2 · O C4 em testes (vermelhos)

**Na integração**, um arquivo novo, `integration_test/scenes_test.dart` (o `test.sh` roda um processo por arquivo). Ele confere o lugar pela cópia FODT (o `odfScenes` e o texto do parágrafo de cima e de baixo de cada separador), não só a contagem.

| Cenário (Dado / Quando / Então) | Suspeita |
|---|---|
| Dado um capítulo **sem** o estilo "Cena" e o cursor no fim do segundo parágrafo, quando uso Nova cena, então o separador vem logo depois do segundo parágrafo, e o cursor fica num parágrafo vazio embaixo dele | 1 e 2 |
| O mesmo **com** o estilo "Cena" já no documento | 2 |
| Dado o cursor numa linha vazia depois de um parágrafo, quando uso Nova cena, então a linha vazia vira o separador, e um parágrafo vazio vem embaixo, com o cursor nele | 4 (desenho) |
| Dado o cursor no meio de um parágrafo, quando uso Nova cena, então o parágrafo não se divide, e o separador vem depois dele | o comportamento de hoje |
| Dado o parágrafo de cima quebrado em três linhas na tela, quando uso Nova cena no fim dele, então o separador vem depois dele | 2 |
| Dado que digito um Enter e uso Nova cena logo depois, sem esperar, então o separador fica na linha nova | 3 |
| Dada uma cena nova, quando aperto Ctrl+Z uma vez, então o documento volta ao que era | defeito 2 |
| Dado o cursor numa célula de tabela, quando uso Nova cena, então nada muda, e o aviso aparece | defeito 5 |
| Dado o cursor num parágrafo, quando aplico a capitular de 2 linhas pela primeira vez (o `patchStyles`), então o estilo da capitular fica nesse parágrafo | defeito 1 (só se a suspeita 1 se confirmar) |

**Na unidade**, o `test/unit/scene_flows_test.dart` passa a esperar a macro: o `LoadStyles` uma vez só, a `NovaCena` com o separador em `MacroText`, e nenhuma tecla.
- O `FakeQuillKit` ganha o mínimo para isso: reconhecer a macro na lista de comandos. Ele não imita o motor.

**Entregável:** os cenários escritos. Anote quais falharam, com a mensagem. Os que passarem derrubam a suspeita, e você também anota.

## Fase 3 · O C4 no código

- **`quill_macros.dart`:** a `NovaCena`, com o desfazer e o `On Error`. Se a Fase 1 pedir, também a `GuardarLugar` e a `VoltarLugar`.
- **`scene_ops.dart`:**
  - o `insertScene` pela macro;
  - o comentário do topo do arquivo diz o porquê (os movimentos de linha, o desfazer, a linha vazia);
  - fora do corpo do texto, a cena não entra, e a `EditorPage` mostra o aviso que já existe (`scenesFailed`) ou um novo nos `.arb`.
- **Saber que a macro não fez nada:** o resultado da macro (o `UNO_COMMAND_RESULT`) diz se ela rodou, não se inseriu. Compare as cenas da cópia seguinte (`refreshSnapshot`) com as de antes. A Fase 1 diz se dá para o Basic devolver um erro de propósito; se der, use isso, que é mais simples.
- **`page_format.dart`:** o lugar guardado no `patchStyles`, só se a Fase 1 confirmou a suspeita 1.
- **A cerca da fila:** só se o cenário dela ficou vermelho.

**Entregável:** os cenários da Fase 2 que falharam estão verdes, e os outros testes continuam verdes.

## Fase 4 · O A4 e o M4 em testes (vermelhos)

**Unidade:** `test/unit/book_search_test.dart`, e um `test/unit/find_seed_test.dart` novo.

| Cenário |
|---|
| `BookSearchRunner`: três perguntas enquanto a primeira roda, então rodam só a primeira e a terceira, e a segunda volta null |
| `BookSearchRunner`: a busca dá erro, então o resultado diz erro, não uma lista vazia |
| `searchSources` com o teto: um termo em 60 capítulos com 30 ocorrências cada guarda até 500 trechos, e o total conta todas |
| `Workspace.searchBook(skipCurrent: true)` não lê o capítulo da tela e não faz a cópia do motor (o kit falso não recebe o `exportCopy`) |
| `findSeedFrom`: "Ana" dá "Ana"; "  Ana  " dá "Ana"; duas linhas dão null; 201 caracteres dão null; vazio dá null |
| `DocumentController.selectedText`: sem seleção, null sem ir ao kit; com seleção, o texto do kit falso; duas perguntas seguidas recebem cada uma a sua resposta, em ordem; sem resposta, null em 1 s |

**Widget:** `test/widget/fase2b_search_test.dart` (a busca única) e `test/widget/fase3_book_search_test.dart` (o painel), com o kit falso e um livro numa pasta temporária.

| Cenário |
|---|
| Dado um livro com três capítulos e "zumbizal" só no terceiro, quando busco "zumbizal" na busca única, então "No livro" mostra o terceiro capítulo, e Enter nele abre o capítulo e seleciona a ocorrência |
| Dado um livro, quando busco na busca única, então "Neste capítulo" aparece antes do "No livro", e o capítulo da tela não se repete no "No livro" |
| Dado um capítulo com 12 ocorrências noutro capítulo, então a busca única mostra 5, e a nota "Mais 7 em …" |
| Dado que digito "zum", "zumb", "zumbi" depressa, então roda uma busca no livro de cada vez, e a lista é a de "zumbi" |
| Dado nenhum livro, então a busca única é a de hoje (sem "No livro") |
| Dado um livro, quando abro o Localizar, então o "No livro" vem ligado; quando o desligo, fecho e abro de novo, ele vem desligado |
| Dado que vi o livro na busca única, quando escolho "Com opções", então o painel abre no "No livro", com o texto |
| Dada a seleção "Ana" no documento, quando aperto Ctrl+U, então o campo do Substituir vem com "Ana" selecionado |
| Dada a seleção "Ana", quando aperto Ctrl+L, então o campo da busca única vem com "Ana" |
| Dada uma seleção de dois parágrafos, quando aperto Ctrl+U, então o campo vem com a última busca, como hoje |
| Dado que o kit demora a responder a seleção e eu já digitei "Bia", quando a resposta chega, então o campo continua "Bia" |
| Dado o Localizar aberto com "Ana", quando seleciono "Bia" no texto e aperto Ctrl+U, então o campo vira "Bia" |
| Dado o Localizar aberto, quando a busca única manda "Com opções" com "Caio", então o campo vira "Caio" |

**Entregável:** os cenários escritos e vermelhos, com a mensagem anotada. Os de "como hoje" passam, e isso é esperado.

## Fase 5 · O A4 e o M4 no código

- **`book_search.dart`:** o `BookSearchRunner` e o teto total.
- **`workspace.dart`:** o `skipCurrent` no `searchBook`.
- **`find_panel.dart`:**
  - o runner no lugar do `_bookRunning` e do `_bookAgain`;
  - a preferência `findInBook`;
  - o `seed`;
  - o aviso de erro.
- **`command_palette.dart`:**
  - o `searchBook`, as seções, o `GoToBookHit`, os 5 por capítulo, o "Buscando no livro…" e o `inBook` no `OpenFindOptions`;
  - a linha do capítulo é um `_Header` com o título e quantas há;
  - a ocorrência reaproveita o `_HitRow`.
- **`settings.dart`:** o `findInBook` (`buscaNoLivro`), no molde do `keepRecents`.
- **`document_controller.dart`:** o `selectedText` e a fila de quem pediu.
- **`editor_page.dart`:**
  - o `openFind` e o `openPalette` semeiam;
  - o `openFind` com o painel aberto troca o campo;
  - o `GoToBookHit` vai ao `workspace.openBookHit`;
  - o `searchBook` só com livro.
- **Os textos** ("Neste capítulo", "No livro", "Buscando no livro…", "Mais {n} em {capitulo}", o erro) vão nos dois `.arb`.
- **Acessível:** cada linha de capítulo é um cabeçalho (`Semantics(header: true)`), e cada ocorrência diz o capítulo no nome para o leitor de tela (por exemplo, "zumbizal, capítulo O Poço, página 3").
- **A memória:** nada novo fica na memória depois que a busca fecha. O resultado do livro vive só enquanto a busca única está aberta.

**Entregável:** os cenários da Fase 4 verdes, e os outros testes continuam verdes.

## Fase 6 · A integração

**Peça o aval do Francisco antes:** a integração abre uma janela. Use cópias dos livros.

| Cenário | Item |
|---|---|
| O `integration_test/scenes_test.dart` da Fase 2, inteiro | C4 |
| Dada uma cópia de um livro, e um termo que só existe no terceiro capítulo (escrito pelo teste num capítulo fechado, pelo motor, e salvo), quando busco pela busca única com o primeiro capítulo na tela, então o "No livro" acha o terceiro, e escolher o resultado abre o capítulo e seleciona o termo | A4 |
| Dado o capítulo da tela com uma palavra nova, não salva, quando busco, então "Neste capítulo" a acha, e o "No livro" não a repete | A4 |
| Dada uma palavra selecionada no motor (pelo `.uno:SelectWord` ou pela busca), quando abro o Substituir, então o campo vem com ela | M4 |

Meça o tempo: se um arquivo passar de ~60 s, fale com o Francisco.

**Entregável:** os cenários verdes.

## Fase 7 · Fechar: memória, documentos e revisão cética

1. **A memória:** `tool/bench.sh` três vezes, com a mediana na tabela "Depois". Crescer mais de ~5 MB pede o `tool/mapas.py` e uma explicação. Uma busca no livro de 60 capítulos com uma palavra comum também vai na tabela: o RSS antes, durante (o pico) e depois de fechar a busca, num livro copiado.
2. **Os documentos:**
   - **`docs/DECISOES.md`:**
     - a emenda ao D-079: a cena é a macro `NovaCena`, a linha vazia vira a cena, um Ctrl+Z só, nada fora do corpo, e as suspeitas que caíram e as que ficaram;
     - a emenda ao D-080: a busca única no livro, o runner, o teto total e a preferência;
     - a emenda ao D-050: a seleção semeia a busca;
     - a emenda ao D-075, se o `patchStyles` passou a guardar o lugar.
   - **`CLAUDE.md`:**
     - no item das cenas: "a cena nova é a macro `NovaCena` (por parágrafos, um Ctrl+Z só); não use o `GoUp` e o `GoDown`, que andam pela tela";
     - no item da busca no livro: "a busca única também procura no livro (o `BookSearchRunner`, um de cada vez)".
   - **`docs/AJUSTES-USO.md`:**
     - o C4, o A4 e o M4 marcados como resolvidos, com as causas de verdade, e a tabela do resumo atualizada;
     - se a capitular mudou, uma linha no M6.
3. **A revisão cética** (abaixo).
4. **Pare antes do commit.** Mensagem proposta: `fix: a cena entra no lugar e a busca única procura no livro`. O corpo, em português, diz o C4, o A4, o M4 e os defeitos da mesma classe consertados, e termina com o `Co-Authored-By`.

## A revisão cética (lista para o revisor)

Desconfie de cada linha. Para cada item, diga "conferido" com a prova (o teste, a linha ou o comando) ou abra uma pendência.

**O C4:**
- [ ] O teste de integração confere **onde** o separador entrou, pelo texto em volta, e não só quantas cenas há? Prove: troque por um instante a macro pela sequência velha, veja um cenário ficar vermelho e desfaça.
- [ ] Algum conserto entrou para uma suspeita cujo teste não falhou antes? Se entrou, ele sai.
- [ ] A macro sai do contexto de desfazer também em erro? Um contexto aberto deixa o Ctrl+Z do documento quebrado até fechar.
- [ ] O separador vai em `MacroText`, e o nome do estilo é o `sceneStyleName`, não um "Cena" escrito de novo na macro sem comentário?
- [ ] Um perfil velho (com o módulo de macros antigo) recebe a `NovaCena`? Teste com um perfil copiado.
- [ ] Numa tabela, numa nota, no cabeçalho: nada muda, e a pessoa vê o aviso?
- [ ] A cena nova continua contando no fichário, na Estrutura e no `livro.json` (as cenas pela cópia)?

**O A4:**
- [ ] O `FindPanel` e a busca única usam o **mesmo** runner? O `grep` de `_bookRunning` não acha mais nada.
- [ ] O capítulo da tela não é lido duas vezes, e não aparece no "No livro"?
- [ ] Digitar depressa não abre dois isolates ao mesmo tempo? Prove com um contador no `search` falso.
- [ ] Um erro na busca do livro mostra o erro, não "nenhuma ocorrência"?
- [ ] O RSS volta depois de fechar a busca num livro grande?
- [ ] O teto de 500 trechos está num lugar só, e o total continua contando todas?

**O M4:**
- [ ] A resposta da seleção que chega depois de a pessoa digitar **não** apaga o que ela digitou?
- [ ] Sem seleção, nada vai ao motor?
- [ ] Uma seleção com quebra de parágrafo, ou longa, não entra?
- [ ] Duas perguntas seguidas não trocam as respostas?
- [ ] O `TextSelectionContent` não interfere no colar (o `KitSystemClipboard`) nem no copiar?

**Gerais:**
- [ ] Os textos novos estão nos dois `.arb`, com o nome para o leitor de tela e o caminho pelo teclado (as setas e o Enter chegam às ocorrências do livro)?
- [ ] Cada defeito da mesma classe tem um teste, ou a anotação de que o teste não falhou?
- [ ] O `flutter analyze` está limpo, o `./test.sh` verde, a integração verde, e o RSS dentro de ~5 MB da base?

## Arquivos que mudam

| Arquivo | O que muda |
|---|---|
| `lib/src/kit/lok/quill_macros.dart` | a `NovaCena` e, se a Fase 1 pedir, a `GuardarLugar` e a `VoltarLugar` |
| `lib/src/document/scene_ops.dart` | o `insertScene` pela macro |
| `lib/src/document/page_format.dart` | o lugar guardado no `patchStyles` (só se a suspeita 1 se confirmar) |
| `lib/src/document/document_controller.dart` | o `selectedText` |
| `lib/src/book/book_search.dart` (ou `book_search_runner.dart`, novo) | o `BookSearchRunner` e o teto total |
| `lib/src/document/workspace.dart` | o `skipCurrent` |
| `lib/src/ui/organisms/command_palette.dart`, `find_panel.dart` | o livro na busca única, o runner, o semear e o erro |
| `lib/src/ui/pages/editor_page.dart` | o `openFind`, o `openPalette` e o `GoToBookHit` |
| `lib/src/settings/settings.dart` | o `findInBook` |
| `lib/l10n/app_pt.arb`, `app_en.arb` | os textos |
| Se a Fase 1 pedir: `linux/tools/lok_script.cc`, `linux/core/lok_engine.cc` | o passo da sonda e a cerca da fila |
| `packages/psito_quill_kit/linux/tools/roteiros/c4-*.txt` (novos) | as sondas |
| Os testes: `scene_flows_test.dart`, `book_search_test.dart`, `find_seed_test.dart` (novo), `fase2b_search_test.dart`, `fase3_book_search_test.dart`, `integration_test/scenes_test.dart` (novo) | os cenários |
| `docs/DECISOES.md`, `docs/AJUSTES-USO.md`, `CLAUDE.md` | os registros |

## Pontos de parada

Pare e pergunte ao Francisco:
- se a `NovaCena` ou o desfazer dela não funcionarem na sonda;
- se nenhum dos dois caminhos guardar o lugar através do `LoadStyles`;
- antes da Fase 6, para rodar a integração;
- se a memória (mediana de 3 do `tool/bench.sh`) crescer mais de ~5 MB, ou o pico da busca no livro passar de ~30 MB acima da base;
- se a causa ou o comportamento achado não bater com o plano: descreva o que viu e proponha o caminho antes de escrever;
- antes de qualquer commit ou push.

## Resultados (o executor preenche)

| | Antes | Depois |
|---|---|---|
| Testes (unidade + widget + nativo) | 833 Dart, nativo verde | 863 Dart, nativo verde |
| Integração | 5 arquivos e o `fechar-test` (o `scenes_test` novo, escrito na Fase 2: 7 de 8 vermelhos) | 6 arquivos e o `fechar-test`, verdes (`scenes_test` 8/8, `book_search_test` 3/3, ~40 s cada) |
| RSS do bench, mediana de 3 (`app_rss_30p_mb`; pico do RSS) | 455,7 (452,7, 455,7, 455,9); pico 484,3 | 457,2 (453,6, 457,2, 457,6); pico 478,7: +1,5 MB, ruído |
| Busca no livro de 60 capítulos: RSS antes, pico e depois (MB) | 124,8 → 157,2 → 145,9 (pico +32,3; 1.800 trechos) | 126,4 → 157,7 → 157,2 (pico +31,2; 500 trechos) |

A busca no livro foi medida como no D-080: 60 cópias do `capitulo-30p` em ODT, num `flutter test` sem o motor, cinco buscas ("que", "a", "de", "ele", "que") pelo caminho da busca única (o runner e o teto), três rodadas alternadas com o código de antes (uma `git worktree` do `04e400a`), a mediana. O "depois" é 3 s depois da última busca, com o resultado solto: o heap do grupo de isolates não volta logo (D-080), nas duas versões.

**As sondas:**

| Roteiro | Resultado | Decisão |
|---|---|---|
| `c4-estilo` | O cursor fica no mesmo lugar depois da cópia, da conversão, do `LoadStyles` (o "Cena" chegou) e da cerca, nos três casos (o "|" igual ao do controle) | A suspeita 1 cai; o `patchStyles` não muda |
| `c4-lugar` | Não rodou: o portão o dispensa (o `c4-estilo` ficou no lugar) | Nem `GuardarLugar` nem marcador |
| `c4-macro` | Fim: Beta / Cena / "\|" / a vazia. Linha vazia: ela vira a Cena, e o "\|" vem embaixo. Meio: o parágrafo inteiro, depois a Cena. Fim do documento: a Cena e o "\|" no fim. Nota e tabela: nada muda (o "\|" fica no cursor, lá dentro) | A macro entra como está no plano |
| `c4-desfazer` | A cena entra como uma ação ("NovaCena", lida pelo `getUndoManager`), mas o `.uno:Undo` puro não faz nada, e o estado do Desfazer vem `disabled`. Com `{"Repair":true}`, sai inteira, e o Redo com `Repair` a devolve; o Ctrl+Z seguinte desfaz o que veio antes | **Parada:** o Francisco escolheu o `Repair` no Ctrl+Z e no Ctrl+Y, e o Desfazer ligado depois da cena |
| `c4-fila` | Com a macro, o Enter é processado antes dela (Beta / Cena / "\|" / a vazia original). Com o `.uno:InsertText`, depois ("BetaX" / "\|") | A macro é a cerca; nada entra no kit |
| `c4-estilo-baixo` | O parágrafo de baixo fica em "Text body" (um automático só com o rsid): sem o centralizado e sem o espaço da Cena | O `FollowStyle` do parágrafo de onde a pessoa saiu |
| `c4-fim-paragrafo` (novo) | O `.uno:GoToEndOfPara` no fim do Beta vai ao fim da linha vazia de baixo; na linha vazia, ao fim do Gama; no meio, fica no mesmo | **A causa de verdade do C4** (parada: o Francisco aprovou seguir com a macro) |

**As causas e os defeitos:**

| Item | Vermelho antes? (mensagem) | Verde depois de |
|---|---|---|
| C4 · a causa achada: o `GoToEndOfPara` no fim do parágrafo vai ao seguinte | Sim: integração, "sem o estilo" e "com o estilo", `Which: at location [2] is 'p:Gama…' instead of 'cena:* * *'` (a cena depois do parágrafo de baixo) | a macro `NovaCena` |
| C4 · 1 · o `patchStyles` mexe no cursor | Não: `c4-estilo` no lugar, e o cenário "sem o estilo" falhou igual ao "com o estilo" | caiu, sem conserto |
| C4 · 2 · o `GoUp` e o `GoDown` visuais | O cenário "três linhas" falhou, mas pela causa achada (a cena depois da linha vazia de baixo, como os outros) | caiu, sem conserto próprio; saiu com a sequência |
| C4 · 3 · a tecla na fila | Sim no código velho (`Actual: ['p:Beta…', 'p:', 'p:Gama…', 'cena:* * *']`), pela causa achada e pela fila; com a macro, o `c4-fila` mostra o Enter antes | a macro (nenhuma cerca no kit) |
| C4 · 4 · a linha vazia vira a cena | Sim (desenho): `Which: at location [1] is 'p:' instead of 'cena:* * *'` | a macro |
| C4 · defeito 1 · a capitular depois do `patchStyles` | Não testado: a suspeita 1 caiu, e o cenário só valia se ela se confirmasse | nada; uma linha no M6 |
| C4 · defeito 2 · o Ctrl+Z em pedaços | Sim: `Which: at location [3] is 'p:* * *' instead of 'p:'` (sobrou o separador como texto) | a macro com o contexto de desfazer e o `Repair` |
| C4 · defeito 5 · a cena na tabela ou na nota | Sim: `insertScene` `Expected: false Actual: <true>`; widget, o aviso não existia | a macro (o texto do cursor) e o `scenesOutsideText` |
| A4 · a busca única no livro | Sim: `Found 0 widgets with text "No livro"`, `"Neste capítulo"`, `"Três"`; unidade do `skipCurrent`, `kit.copies` não vazio | o `searchBook` na busca única, o `skipCurrent`, o runner e o teto (`Expected: <500> Actual: <1800>`) |
| A4 · o "No livro" lembrado | Sim: `Expected: true Actual: <false>` | `Settings.findInBook` |
| A4 · o "Com opções" perde o escopo | Sim: `Expected: true Actual: <false>` | o `OpenFindOptions(inBook:)` |
| A4 · o erro mostrado como "nenhuma" | Sim, na unidade do runner (o erro sem resultado de erro) | o `BookSearchResult.failure` e o `bookSearchFailed` |
| M4 · a seleção no Ctrl+U, no Ctrl+H e no Ctrl+L | Sim: `Expected: 'Ana' Actual: ''`; unidade do `selectedText` e do `findSeedFrom` | o `selectedText`, o `findSeedFrom` e o semear |
| M4 · o semear com o painel aberto | Sim: `Expected: 'Bia' Actual: 'Ana'` e `Expected: 'Caio' Actual: 'Ana'` | o `seed` do painel e o `_openFind` |

**Pendências da revisão cética:**

1. **O pico da busca no livro passa um pouco do limite de ~30 MB** (+31,2 MB, mediana), igual ao código de antes (+32,3 MB). É o heap do grupo de isolates do D-080 (que já media até +28 MB), não esta etapa: o teto de 500 trechos não muda o pico, que vem da leitura dos capítulos. **Aceito pelo Francisco (30/11/2026):** fica assim, como no D-080.
2. **Dois runners:** o painel e a busca única têm cada um o seu (`BookSearchRunner`, a mesma regra, sem cópia de código). Com o painel buscando no livro e a busca única aberta por cima, as duas buscas podem se sobrepor por menos de 1 s. Um runner só, no `Workspace`, pediria a pergunta com o `skipCurrent` junto.
3. **O Desfazer pode ficar ligado sem nada a desfazer** depois de uma cena (o `DocTab.macroUndo`). O Ctrl+Z a mais não faz nada. Saber de verdade pediria a lista do desfazer do motor.
4. **O relato dizia "o parágrafo anterior"; o que se viu foi o seguinte.** A causa achada (o `GoToEndOfPara`) explica os dois casos do relato (o fim do parágrafo e a linha vazia), mas não a direção. Se o salto para cima aparecer de novo depois deste conserto, é outro caminho.
5. **O Ctrl+H** usa o mesmo `openFind` que o Ctrl+U; o teste de widget aperta o Ctrl+U.
