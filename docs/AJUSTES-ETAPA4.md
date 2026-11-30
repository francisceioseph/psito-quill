# Ajustes do uso · Etapa 4 (A1 e C5: a aba volta onde estava, e o arquivo segue o nome)

Plano de execução para um agente (Sonnet) implementar, testar e revisar o A1 e o C5 do `docs/AJUSTES-USO.md`. Escrito em 30/11/2026, sobre o commit `e2a2285`; as linhas citadas podem ter andado. Segue o molde dos `docs/AJUSTES-ETAPA1.md` a `ETAPA3.md`.

## Contexto

**A1 · Trocar de aba volta ao início.** A rolagem de cada aba é guardada (`DocTab.scroll`, Memento no `_stash` e no `_restore` do `DocumentController`) e devolvida pela vista (`DocumentView._restoreTabScroll`). Mesmo assim, a tela volta ao começo do documento.

**C5 · O arquivo do capítulo não acompanha o nome.** O `BookController.rename` (`lib/src/book/book_controller.dart:328`) só troca o `title`. O arquivo nasce como `capitulos/007-o-poco.odt` (`newChapterFile`, `book_io.dart:139`) e fica com esse nome para sempre.

**As duas vão juntas** porque o C5, com o capítulo aberto, precisa fechar o documento no motor, renomear e reabrir **na mesma aba, com a rolagem e o cursor**. Isso é o que o A1 conserta.

**Decidido com o Francisco** (30/11/2026):
- com o capítulo aberto e modificado, o Quill pergunta se salva antes de renomear o arquivo (AJUSTES-USO, as respostas);
- **os livros que já existem são acertados ao abrir:** todo capítulo fechado cujo arquivo não bate com o título é renomeado, com o mesmo número;
- **a aba de um capítulo mostra o título do capítulo**, não o nome do arquivo. O caminho fica na dica.

## As causas achadas na investigação

### A1: três caminhos desfazem a rolagem, e não só o cursor

1. **O cursor depois de ativar** (a causa do AJUSTES-USO). Depois do `kit.activate`, o motor manda o cursor de novo. O `_onDoc` (`document_view.dart`, perto da linha 348) vê o cursor mudar e chama o `_revealCaret`, que rola até ele. Quem rolou para ler, sem clicar, tem o cursor lá no começo.
   - **A mesma classe:** no zen com a máquina de escrever, quem faz isso é o `_centerCaret`.
2. **A vista que nasce de novo começa em zero** (achado nesta investigação). A `EditorPage` troca a `DocumentView` por outra coisa:
   - por um rótulo, enquanto `!doc.isOpen || doc.documentSize.isEmpty`;
   - por um `SizedBox`, enquanto `busy == opening`;
   - pela cortiça, pelo painel Arquivo, pelo zen e pela Leitura (cada um monta uma `DocumentView` nova).

   A vista nova cria um `ScrollController` em zero. O `_lastTab` dela já começa igual ao `tabRevision`, então ela não restaura nada. E o primeiro `_pushViewport` grava `scrollPosition = 0` por cima do que estava guardado.
   - É isso que acontece com a aba que o limite descarregou (`maxLoadedTabs = 8`): ela reabre pelo `kit.open`, passa pelo rótulo "abrindo" e volta com uma vista nova. **Suspeita forte:** o mesmo acontece ao entrar e sair do zen, da Leitura, da cortiça e do painel Arquivo, mesmo sem trocar de aba.
3. **Duas abas com zooms diferentes.** Na troca, a geometria muda de zoom, e o `_keepAnchor` (perto da linha 580) agenda um `jumpTo` calculado pela rolagem **anterior**. Ele pode rodar depois do `_restoreTabScroll` e escrever por cima.
   - O cenário de teste decide se acontece.

### C5: o arquivo, e tudo o que mexe nele com a aba aberta

- **O que aponta para o arquivo, conferido:**
  - **mudam com o arquivo:** o caminho da aba (`DocTab.path`) e a cópia de recuperação (`RecoveryEntry.original`, o caminho);
  - **não mudam:** os instantâneos (`versoes/<id>`), as metas (`metas.json`, pelo id), o compilar e a busca no livro (pelo `pathOf`, na hora), os recentes (desde a Etapa 1, o capítulo vai como o livro) e as ligações das notas (pelo título).
- **A mesma classe (o arquivo muda debaixo de uma aba aberta):**
  1. **Apagar um capítulo aberto numa aba.** O `binder_panel.dart` (`_remove`, perto da linha 244) chama o `books.remove`, que move o arquivo para a `lixeira/` **com a aba aberta**. O LibreOffice continua com o caminho velho, então salvar a aba recria o arquivo em `capitulos/`, fora do `livro.json` (um órfão). O `joinWithNext` faz certo: fecha a aba antes.
  2. **Restaurar um instantâneo de um capítulo aberto** (`Workspace`, perto da linha 495). Ele fecha a aba e chama o `openChapter`, então a aba volta **no fim da fila** e no começo do documento. É o mesmo "reabrir no lugar" que o C5 precisa.
  3. **Uma queda no meio do renomear.** Se o arquivo foi renomeado e o `livro.json` não foi gravado (ou o contrário), o capítulo aponta para um arquivo que não existe. O número (`007-`) é a identidade estável, então dá para achar o arquivo pelo número ao abrir o livro.
  4. **O acerto ao abrir e a recuperação.** Um capítulo com uma cópia de recuperação (uma queda) que é renomeado ao abrir o livro deixa a cópia apontando para o caminho velho. Recuperar e salvar criaria um órfão.
- **A mesma classe, mas fica como está** (registre no D-100):
  - o nome do arquivo das notas não segue o nome da nota. Isso foi decidido no D-082: o nome de verdade é o do cabeçalho;
  - a pasta `.psitobook` não segue o título do livro.

## O desenho

### A1: a vista só segue o cursor que a pessoa moveu

**1. O cursor quieto depois de uma troca.** Quem sabe que houve uma troca é o controlador.
- O `DocumentController` ganha um estado `_cursorQuiet`:
  - **liga** no `activateTab` e no `open` de uma aba descarregada;
  - **desliga** na primeira ação da pessoa: `postKey`, `postMouse`, `extTextInput`, `uno`, `pasteText`, o colar.

  Desliga pela ação, não por tempo: é determinístico e testável.
- A vista lê `doc.cursorQuiet` e, quieta, só atualiza o `_lastCursor`, sem o `_revealCaret` nem o `_centerCaret`.
- O salto da Estrutura, a busca e o ir ao comentário são ações (`uno` e `postMouse`), então continuam levando a tela até o cursor.
- **Teste de widget:** com o `FakeQuillKit`, um cursor no topo logo depois do `DocumentActivated` não mexe na rolagem; uma seta depois mexe.

**2. A vista nasce na rolagem do controlador.** O controlador é a fonte da verdade (o Memento que já existe).
- No `initState`, a `DocumentView` marca `_needsRestore = true`.
- No primeiro quadro com a geometria pronta (o mesmo ponto em que hoje se chama o `_pushViewport`), ela chama o `_restoreTabScroll(doc.scrollPosition)`.
- Até restaurar, o `_pushViewport` **não grava** o `scrollPosition`.
- O mesmo caminho serve para a troca de aba: o `tabRevision` passa a só ligar o `_needsRestore`. Fica uma regra só em vez de duas.

**3. A troca de aba ganha do `_keepAnchor`.** Numa troca de aba, a mudança de zoom não chama o `_keepAnchor`, porque o zoom é o da aba, não um zoom da pessoa.

**4. O cursor da aba reaberta.** Uma aba que o limite descarregou volta com o cursor no começo. Depois do `DocumentOpened` dela:
- o controlador põe o cursor de volta onde estava (o `DocTab.cursor`, em twips), **antes** de liberar a vista;
- o caminho sai da Fase 1, entre dois:
  - (a) um clique quieto, como o `goToComment` (`document_controller.dart`, perto da linha 896);
  - (b) o `setTextSelection` com o `LOK_SETTEXTSELECTION_RESET`, que exigiria um `pqk_set_text_selection` novo.
- **Esse clique não é uma ação da pessoa:** não desliga o `_cursorQuiet` e não toca o som da máquina de escrever.
- A seleção não volta, só o cursor. Registre no D-100.

### C5: o arquivo segue o título, pelo número

**As regras puras** ficam em `lib/src/book/chapter_files.dart` (novo), com testes de unidade:

```dart
/// O arquivo do capítulo para [title]: o mesmo número de [current] (`007-`) e o
/// título pela regra do newChapterFile. Sem número (um livro antigo), pega o próximo.
String chapterFileFor(String current, String title, {required String dir});

/// Os capítulos fechados cujo arquivo não bate com o título: (nó, de, para).
List<FileRename> pendingFileRenames(Book book, {required bool Function(String file) isBusy});

/// O arquivo que sumiu, achado pelo número: `007-*.odt`, se só um tiver esse número.
String? findByNumber(String dir, String missing);
```

O `slugOf` e o `_numbered` de `book_io.dart` são reaproveitados, sem cópia.

**O `BookController` (a Unidade de Trabalho do arquivo):**
- `renameFile(BookNode node, String to)`:
  1. faz o `File.rename`;
  2. troca o `node.file`;
  3. grava o `livro.json`.

  Se o passo 3 falhar, desfaz o 1 e o 2. Não renomeia se o destino existe, ou se o `LockInspector` (`lo_lock.dart`) vê uma trava de **outro** perfil.
- `syncFileNames({required bool Function(String path) isBusy})`: aplica o `pendingFileRenames`. Um capítulo está ocupado quando tem uma aba aberta ou uma cópia de recuperação.
- `open(...)`: primeiro repara os arquivos que sumiram pelo `findByNumber`; depois chama o `syncFileNames` (a resposta do Francisco: acerta todos ao abrir).
- O `rename(id, title)` continua só com o título. Quem coordena com as abas é o `Workspace`.

**O `Workspace` coordena (Facade, como o `joinWithNext`):**
- **`renameChapter(String id, String title)`.** O fichário passa a chamar este, não o `books.rename`.
  1. Troca o título.
  2. Se nenhuma aba tem o arquivo, chama o `renameFile` na hora.
  3. Se uma aba tem o arquivo e **não** está modificada, chama o `doc.reloadTab(t, newPath, between: () => book.renameFile(...))`.
  4. Se está modificada, pergunta pelo `onRenameUnsaved` (novo, no molde do `onUnsaved`, com os textos nos `.arb`): "Salvar e renomear o arquivo?".
     - **Salvar:** salva e faz o passo 3.
     - **Agora não:** o título muda, e o arquivo fica para quando a aba fechar.
- **Ao fechar a aba de um capítulo** (`Workspace.closeTab`), e também no `requestExit`, ele chama o `book.syncFileNames` para o arquivo dela. O pendente sai do estado, sem marca guardada no `livro.json`: o arquivo diferente do título **é** a marca.
- **`removeChapter(String id)`** (o defeito 1). O fichário chama este:
  1. fecha a aba do capítulo antes, perguntando se há alterações, como o `closeTab`;
  2. depois chama o `books.remove`.

  Cancelar a pergunta cancela o apagar. Uma parte apagada não mexe em arquivo.
- **O restaurar instantâneo** (o defeito 2) passa pelo mesmo `reloadTab`: a aba fica no lugar.

**O `DocumentController.reloadTab(DocTab t, String newPath, {Future<bool> Function()? between})`:**
- é o "descarregar" do limite (`_enforceLimit`, perto da linha 526), mais o caminho novo:
  1. fecha no motor;
  2. espera o `DocumentClosed`, porque o LibreOffice só solta a trava `.~lock` aí;
  3. roda o `between`, que renomeia;
  4. troca o `t.path`;
  5. se `t` é a da tela, reabre pelo caminho da aba descarregada.
- A rolagem e o cursor voltam pelo desenho do A1. Uma aba de fundo fica descarregada e reabre quando voltar à tela.
- Se o `between` falhar, reabre o caminho velho e devolve `false`.

**A recuperação** (o defeito 4): o `RecoveryStore` ganha o `retarget(String from, String to)`, chamado pelo `renameFile`, e o `syncFileNames` pula os capítulos com uma cópia. As duas defesas, porque uma queda no meio deixaria uma das duas.

**O título na aba:**
- o `DocTabs.titleOf` recebe um `String? Function(String path) chapterTitle`, dado pela `EditorPage` a partir do `books.chapterAt`;
- com o título, a aba mostra "O Poço"; sem, o nome do arquivo, como hoje;
- a dica continua com o caminho;
- o `Semantics` da aba usa o mesmo nome.

## Como trabalhar (vale para todas as fases)

- **BDD e TDD:** cada cenário (Dado / Quando / Então) vira um teste com o nome do cenário, em português. O teste falha primeiro, pelo motivo certo, e você anota a mensagem. Só então vem o código.
- **As suspeitas da causa 2 e da causa 3 do A1:** escreva o teste antes.
  - Se ele **não** falhar, a suspeita cai: anote e não conserte.
  - Um conserto "por via das dúvidas" é proibido.
- **Ao fim de cada fase:** `flutter analyze` sem avisos, `./test.sh` verde e o entregável conferido. Diga em uma ou duas linhas o que fechou.
- **Regras do CLAUDE.md, sem exceção:**
  - nunca `xdotool`, nunca captura de tela;
  - o motor só pela thread do kit;
  - textos visíveis só nos `.arb`;
  - **os testes de arquivo trabalham em pastas temporárias e em cópias de livros**, nunca no Dustland nem no Silicon Gods de verdade;
  - commit só quando o Francisco pedir.
- **Os números de decisão:** o AJUSTES-USO previa o D-097 para o C5, mas ele já foi usado. Esta etapa registra o **D-100**.

## Fase 0 · A linha de base

**Entregável:** a tabela "Antes" de "Resultados" preenchida.

1. `git status` limpo.
2. `flutter analyze` e `./test.sh`: anote quantos testes passam.
3. `tool/bench.sh` três vezes: anote a mediana do RSS.
4. Leia no `docs/DECISOES.md`:
   - o D-054 (as abas e o limite), o D-071 (o livro), o D-072 (a vista segue o cursor) e o D-073 (a recuperação);
   - o D-081 (os instantâneos), o D-082 (o nome das notas) e o D-029 (a sonda).

## Fase 1 · As sondas (D-029)

Os roteiros ficam em `packages/psito_quill_kit/linux/tools/roteiros/a1-*.txt`, rodados numa cópia de um capítulo.

| Roteiro | Pergunta | O que anotar |
|---|---|---|
| `a1-cursor` | Depois de abrir um documento, um clique (`click x y 1 1 0`) no meio do texto põe o cursor lá? Quantos callbacks de cursor chegam até ele assentar? | o cursor final em twips; quantos eventos |
| `a1-link` | Num documento com um link, um clique **sem** Ctrl em cima do link abre o link (callback `HYPERLINK_CLICKED`) ou só põe o cursor? | o callback, sim ou não |
| `a1-selecao` | Se o `lok_script` ganhar o passo `cursorat x y` (`setTextSelection` com `RESET`): o cursor vai, sem callback de link? | o cursor final |
| `a1-ativar` | Depois do `activate`, quantos eventos de cursor o motor manda, e com que retângulo? | os eventos, com os twips |

**O portão de decisão:**
- se o clique num link abrir o link, o cursor da aba reaberta vai pelo `setTextSelection` (o `pqk_set_text_selection`, com o teste do nativo e os bindings);
- se não abrir, vai pelo clique, como o `goToComment`.

**Entregável:** a tabela "Sondas" preenchida e o caminho do cursor decidido.

## Fase 2 · O A1 em testes (vermelhos)

Os cenários ficam em `test/widget/document_view_test.dart` (ou no teste da `DocumentView` que existir) e em `test/unit/tabs_test.dart`, com o `FakeQuillKit`.

| Cenário (Dado / Quando / Então) | Causa |
|---|---|
| Dadas duas abas e a primeira rolada até o meio, quando vou à segunda e volto, e o motor manda o cursor no topo, então a rolagem é a do meio | 1 |
| Dada a aba rolada e quieta, quando aperto uma seta, então a tela segue o cursor (a regra do D-072 continua) | 1 |
| Dada a aba rolada, quando uso o salto da Estrutura logo depois de trocar, então a tela vai ao título | 1 |
| Dado o zen com a máquina de escrever, quando troco de aba e volto, então o cursor quieto não centraliza a tela | 1 |
| Dada a aba rolada, quando entro e saio do zen (ou da Leitura, ou da cortiça, ou do painel Arquivo), então a rolagem é a mesma | 2 |
| Dadas nove abas no kit falso, com a primeira rolada e descarregada pelo limite, quando volto a ela, então a rolagem volta e o kit recebe o cursor no lugar guardado | 2 e 4 |
| Dadas duas abas com zooms diferentes, a primeira rolada, quando vou e volto, então a rolagem é a guardada | 3 |
| Dado o cursor quieto, quando o controlador põe o cursor de volta na aba reaberta, então ele continua quieto e nenhum som toca | 4 |

**Entregável:** os cenários escritos. Anote quais falharam, com a mensagem; os que passarem derrubam a suspeita, e você também anota.

## Fase 3 · O A1 no código

- **`DocumentController`:**
  - o `cursorQuiet`, com o `_userActed()` chamado nas entradas da pessoa. Procure todas com `grep` (`kit.postKey`, `kit.postMouse`, `kit.uno`, `kit.extTextInput`, `kit.pasteText`, `kit.paste`) e passe-as por um ponto só, onde der;
  - o cursor de volta na aba reaberta (o caminho da Fase 1).
- **`DocumentView`:**
  - o `_needsRestore` no `initState` e no `tabRevision`;
  - o `_pushViewport` sem gravar antes de restaurar;
  - o `_keepAnchor` fora da troca de aba;
  - o `cursorQuiet` no `_onDoc`.
- **O que o `notifyListeners` não pode fazer:** o `cursorQuiet` não ganha um aviso próprio. Ele é lido no `_onDoc`, que já roda a cada cursor.

**Entregável:** os cenários da Fase 2 que falharam estão verdes, e os outros testes continuam verdes.

## Fase 4 · O C5 nas regras e no `BookController`

Os testes ficam em `test/unit/chapter_files_test.dart` (novo) e em `test/unit/book_controller_test.dart`, em pastas temporárias (`Directory.systemTemp.createTempSync`).

| Cenário |
|---|
| `chapterFileFor`: "O Poço" com `capitulos/007-capitulo-novo.odt` dá `capitulos/007-o-poco.odt`; o mesmo título dá o mesmo arquivo; os acentos, a pontuação e um título com mais de 40 letras seguem o `slugOf`; um arquivo sem número pega o próximo número da pasta |
| `pendingFileRenames`: só os capítulos fechados e diferentes; os ocupados ficam de fora; as partes ficam de fora |
| `findByNumber`: acha o `007-*.odt` único; dois com o mesmo número dão null; nenhum dá null |
| Dado um capítulo fechado, quando renomeio, então o arquivo e o `livro.json` mudam juntos |
| Dado que o `livro.json` não grava (a pasta só leitura), quando renomeio o arquivo, então o arquivo volta ao nome velho |
| Dado um arquivo com a trava de outro perfil, quando o acerto passa, então ele não é renomeado |
| Dado um livro com três capítulos de nomes velhos, quando abro, então os três são acertados, com o mesmo número (a resposta do Francisco) |
| Dado um `livro.json` que aponta para `007-velho.odt`, que não existe, e um `007-novo.odt` na pasta, quando abro, então o capítulo aponta para o `007-novo.odt` (o defeito 3) |
| Dado um capítulo com uma cópia de recuperação, quando o acerto passa ao abrir, então ele fica como está (o defeito 4) |
| `RecoveryStore.retarget`: a entrada passa a ter o caminho novo |

**Entregável:** os cenários verdes.

## Fase 5 · O C5 com as abas (`Workspace` e `DocumentController`)

Os testes ficam em `test/unit/workspace_test.dart` (ou onde o `joinWithNext` é testado) e em `test/unit/tabs_test.dart`.

| Cenário |
|---|
| Dado um capítulo aberto e sem alterações, quando o renomeio, então o arquivo muda, a aba continua no mesmo lugar e com o caminho novo, e a rolagem e o cursor voltam |
| Dado um capítulo aberto numa aba de fundo, quando o renomeio, então o arquivo muda, e a aba reabre quando volta à tela |
| Dado um capítulo aberto e modificado, quando o renomeio e escolho salvar, então salva, renomeia e reabre no mesmo lugar |
| Dado um capítulo aberto e modificado, quando o renomeio e escolho "agora não", então o título muda e o arquivo não; ao fechar a aba, o arquivo muda |
| Dado que o renomear do arquivo falha no meio do `reloadTab`, então a aba reabre o caminho velho, e o título fica o novo (o arquivo fica para o próximo acerto) |
| Dado um capítulo aberto, quando o apago no fichário, então a aba fecha antes, e o arquivo vai para a lixeira (o defeito 1) |
| Dado um capítulo aberto e modificado, quando o apago e cancelo a pergunta, então nada é apagado |
| Dado um capítulo aberto, quando restauro um instantâneo, então a aba fica no mesmo lugar, e a rolagem volta (o defeito 2) |
| Dado um capítulo do livro numa aba, então a aba mostra o título do capítulo, e a dica, o caminho |

**As telas.** O fichário (`binder_panel.dart`) chama o `workspace.renameChapter` e o `workspace.removeChapter`, e a `EditorPage` dá o `onRenameUnsaved`. A janela da pergunta é a mesma da `onUnsaved` com outros textos, que ficam nos dois `.arb`.

**Entregável:** os cenários verdes, e o `grep` mostra que ninguém mais chama o `books.rename` nem o `books.remove` direto das telas.

## Fase 6 · A integração

**Peça o aval do Francisco antes:** a integração abre uma janela. Use cópias dos livros.

Os cenários ficam num arquivo novo, `integration_test/tabs_and_files_test.dart` (o `test.sh` roda um processo por arquivo). Use o `pqk_debug_tiles` e o `expectScreenShowsEngine` para conferir que a tela mostra o motor depois de voltar.

| Cenário | Item |
|---|---|
| Dadas nove abas, com a primeira rolada até a metade, quando volto à primeira (reaberta pelo limite), então a rolagem e o cursor voltam, e a tela mostra o motor | A1 |
| Dada a aba rolada, quando entro e saio do zen, então a rolagem é a mesma | A1, a causa 2 |
| Dado um livro (uma cópia de um `.psitobook`) com um capítulo aberto e rolado, quando renomeio o capítulo, então o arquivo em `capitulos/` tem o nome novo, a trava velha não sobra, a aba está no mesmo lugar, e a rolagem voltou | C5 |
| Dado o mesmo, com o capítulo modificado e "Salvar", então o arquivo novo tem o texto digitado | C5 |
| Dada uma cópia de livro com os nomes velhos, quando abro, então os arquivos são acertados, e o compilar, a busca no livro e as metas continuam achando os capítulos | C5 |
| Dado um capítulo aberto, quando o apago, então não sobra arquivo dele em `capitulos/` depois de salvar outra aba | o defeito 1 |

Meça o tempo: se o arquivo passar de ~60 s, fale com o Francisco.

**Entregável:** os cenários verdes.

## Fase 7 · Fechar: memória, documentos e revisão cética

1. **A memória:** `tool/bench.sh` três vezes, mediana na tabela "Depois". Nada novo fica na memória: um `bool` no controlador e outro na vista. Crescer mais de ~5 MB pede o `tool/mapas.py` e uma explicação.
2. **Os documentos:**
   - **`docs/DECISOES.md`:**
     - o **D-100** ("A aba volta onde estava, e o arquivo do capítulo segue o título"): as três causas do A1 (as que os testes confirmaram), o cursor quieto, o caminho do cursor da aba reaberta (da Fase 1), o `reloadTab`, o acerto ao abrir, o reparo pelo número, a recuperação, o título na aba, e o que fica como está (as notas e a pasta do livro);
     - emendas ao D-054 (o `reloadTab`), ao D-071 (o arquivo segue o título), ao D-072 (o cursor quieto) e ao D-081 (o restaurar no lugar).
   - **`CLAUDE.md`:**
     - no item do livro: "o arquivo do capítulo segue o título pelo número (`chapter_files.dart`); renomear e apagar passam pelo `Workspace`";
     - no item das abas, ou perto do `DocumentView`: "a vista só segue o cursor que a pessoa moveu (`cursorQuiet`); a vista nova nasce na rolagem do controlador".
   - **`docs/AJUSTES-USO.md`:** o A1 e o C5 marcados como resolvidos, com as causas de verdade, e a tabela do resumo atualizada.
3. **A revisão cética** (abaixo).
4. **Pare antes do commit.** Mensagem proposta: `fix: a aba volta onde estava e o arquivo do capítulo segue o nome`. O corpo, em português, diz o A1, o C5 e os defeitos da mesma classe consertados, e termina com o `Co-Authored-By`.

## A revisão cética (lista para o revisor)

Desconfie de cada linha. Para cada item, diga "conferido" com a prova (o teste, a linha ou o comando) ou abra uma pendência.

**O A1:**
- [ ] Toda entrada da pessoa desliga o `cursorQuiet`? Procure com `grep` cada `kit.post*`, `kit.uno` e `kit.paste*` no controlador. Uma que escape deixa a tela parada enquanto a pessoa digita: é pior que o defeito.
- [ ] O clique que repõe o cursor não desliga o `cursorQuiet` nem toca o som?
- [ ] Algum conserto entrou para uma causa cujo teste não falhou antes? Se entrou, ele sai.
- [ ] A vista recém-nascida não grava `scrollPosition = 0` em nenhum caminho? Prove com o teste do zen.
- [ ] O D-072 continua: a busca, a Estrutura e as setas levam a tela até o cursor?

**O C5 e os arquivos:**
- [ ] O `renameFile` desfaz o arquivo quando o `livro.json` falha? Existe um teste que força a falha?
- [ ] Nenhum renomear roda com o documento ainda aberto no motor? O `reloadTab` espera o `DocumentClosed` antes do `between`?
- [ ] Depois do renomear com a aba aberta, sobra alguma trava `.~lock` velha na pasta?
- [ ] Um título que vira um slug vazio (só pontuação) dá um arquivo válido (`007.odt`)?
- [ ] Dois capítulos com o mesmo título não colidem (os números diferem)?
- [ ] O acerto ao abrir num livro grande é rápido? Meça num livro de 60 capítulos (uma cópia): os `rename` são baratos, mas o `LockInspector` lê um arquivo por capítulo.
- [ ] A recuperação: depois do renomear, a cópia de recuperação aponta para o arquivo novo?

**As telas:**
- [ ] A pergunta do renomear tem os textos nos `.arb`, com nome para o leitor de tela e caminho pelo teclado?
- [ ] A aba mostra o título do capítulo, a janela também, e o caminho fica na dica?

**Gerais:**
- [ ] Cada defeito da mesma classe (A1: causas 1 a 3, e o zen; C5: defeitos 1 a 4) tem um teste, ou a anotação de que o teste não falhou?
- [ ] O `flutter analyze` está limpo, o `./test.sh` verde, a integração verde, e o RSS dentro de ~5 MB da base?

## Arquivos que mudam

| Arquivo | O que muda |
|---|---|
| `lib/src/document/document_controller.dart` | o `cursorQuiet`, o cursor da aba reaberta e o `reloadTab` |
| `lib/src/ui/organisms/document_view.dart` | o `_needsRestore`, o `_pushViewport` e o `_keepAnchor` |
| `lib/src/book/chapter_files.dart` (novo), `book_controller.dart`, `book_io.dart` (só exporta o que for reaproveitado) | as regras e a Unidade de Trabalho do arquivo |
| `lib/src/document/recovery.dart` | o `retarget` |
| `lib/src/document/workspace.dart` | o `renameChapter`, o `removeChapter`, o acerto ao fechar e o restaurar no lugar |
| `lib/src/ui/organisms/binder_panel.dart`, `doc_tabs.dart`, `lib/src/ui/pages/editor_page.dart`, `lib/l10n/app_pt.arb`, `app_en.arb` | as telas e a pergunta |
| Se a Fase 1 pedir: `quill_kit_api.h`, `psito_quill_kit_plugin.cc`, `lok_engine.{h,cc}`, os bindings, `quill_kit.dart`, `lok_quill_kit.dart` e `fake_quill_kit.dart` | o `pqk_set_text_selection` |
| `packages/psito_quill_kit/linux/tools/lok_script.cc`, `roteiros/a1-*.txt` (novos) | as sondas |
| Os testes: `chapter_files_test.dart` (novo), `book_controller_test.dart`, `tabs_test.dart`, o teste do `Workspace`, o da `DocumentView`, e `integration_test/tabs_and_files_test.dart` (novo) | os cenários |
| `docs/DECISOES.md`, `docs/AJUSTES-USO.md`, `CLAUDE.md` | os registros |

## Pontos de parada

Pare e pergunte ao Francisco:
- se o clique num link abrir o link **e** o `setTextSelection` também não servir;
- antes da Fase 6, para rodar a integração;
- se o acerto ao abrir um livro de 60 capítulos passar de ~1 s;
- se a memória (mediana de 3 do `tool/bench.sh`) crescer mais de ~5 MB;
- antes de qualquer commit ou push.

## Resultados (o executor preenche)

| | Antes | Depois |
|---|---|---|
| Testes (unidade + widget + nativo) | 767 + 59 nativos, verdes; `flutter analyze` limpo | 833 + 59 nativos, verdes; `flutter analyze` limpo |
| Integração | (não rodada na base: abre uma janela) | os 4 arquivos e o fechar a janela verdes (369 s); o `tabs_and_files_test` sozinho, 6 cenários em 41 s (58 s com o build) |
| RSS do bench, mediana de 3 | 457,8 MB (460,2; 454,7; 457,8) | 452,2 MB (450,8; 456,5; 452,2): −5,6 MB, ruído |
| Acerto ao abrir, livro de 60 capítulos (ms) | — | 8 a 23 (três rodadas, cópias do `capitulo-30p`) |

**As sondas:**

| Roteiro | Resultado | Decisão |
|---|---|---|
| `a1-cursor` | O clique põe o cursor no lugar, com **um** callback 1 por clique (`click 4000 20000` → `4037, 19912, 0, 276`). Ao abrir, o motor já manda um cursor no começo (`1418, 1091`) | O cursor da aba reaberta volta por um clique |
| `a1-link` | Sem Ctrl, o clique no link **não** abre: só põe o cursor, com o link no JSON do callback 1. Com o Ctrl (8192), vem o callback 7 | Pelo clique, como o `goToComment` |
| `a1-selecao` | Não rodada: o portão decidiu pelo clique, e o `cursorat` pediria um `setTextSelection` no `LokEngine` que nada usaria | — |
| `a1-ativar` | **Nenhum** callback de cursor depois do `activate`, nem depois do `values .uno:ViewAnnotations`, da cópia FODT, do `ChangeTheme` com o `repaint` e do `a11y on` (só um `[5] true` depois da cópia) | A causa 1, como o plano a descreve, não acontece numa aba carregada |

**As causas e os defeitos:**

| Item | Vermelho antes? (mensagem) | Verde depois de |
|---|---|---|
| A1 · 1 · o cursor depois de ativar | Só com um cursor injetado (`Expected 1387.3, Actual 0.0`); sem ele, verde. A sonda `a1-ativar`: a 24.2 não manda cursor depois do `activate`. **A suspeita caiu**; o Francisco decidiu o cursor quieto só na reabertura | — (fica o teste sem a injeção, como guarda) |
| A1 · 1 · o zen com a máquina de escrever | Só com o cursor injetado (`Expected 1257.8, Actual 0.0`). **Caiu** com a causa 1 | — (guarda sem a injeção) |
| A1 · 2 · a vista nova (a aba reaberta) | Sim: `Expected 1367.3, Actual 0.0` (e o som: `Expected 1257.8, Actual 916.5`) | o `_needsRestore`, o `cursorQuiet` e o clique quieto (`_putCursorBack`) |
| A1 · 2 · a vista nova (o zen, a Leitura, a cortiça, o Arquivo) | Sim, os quatro: `Expected 1367.3, Actual 0.0` | o `_needsRestore`; o zen e a Leitura ainda pediram o `_lastCursor` nascendo com o cursor do controlador (a vista rolava até o cursor que já estava lá: achado no rastro, a pilha no `_centerCaret`) |
| A1 · 3 · os zooms diferentes | Sim: `Expected 1387.3, Actual 0.0` | o `_keepAnchor` fora da troca (`!_needsRestore`) |
| C5 · renomear fechado | Sim: não compilava (`renameFile` não existe) | `BookController.renameFile` e `Workspace.renameChapter` |
| C5 · renomear aberto, sem alterações | Sim: não compilava (`renameChapter`) | `reloadTab` |
| C5 · renomear aberto, modificado | Sim: não compilava (`onRenameUnsaved`) | `RenameUnsavedChoice`, o acerto no `closeTab` e no `requestExit` |
| C5 · acertar ao abrir | Sim: não compilava (`open(isBusy:)`) | `syncFileNames` no `BookController.open`; 60 capítulos em 8 a 23 ms |
| Defeito 1 · apagar um capítulo aberto | Sim: não compilava (`removeChapter`) | `Workspace.removeChapter`; o fichário passa por ele |
| Defeito 2 · restaurar um instantâneo no lugar | Sim: `Expected 0, Actual -1` (a aba saía da fileira) | o `restoreSnapshot` pelo `reloadTab` |
| Defeito 3 · o arquivo achado pelo número | Sim: não compilava (`findByNumber`) | `_repairMissing` no `open` |
| Defeito 4 · a recuperação | Sim: `Expected 001-velho.odt, Actual 001-um.odt` (o acerto renomeava o capítulo com a cópia) e o `retarget` não compilava | o `_chapterBusy` com as cópias de queda; `RecoveryStore.retarget` pelo `onFileRenamed` |

**A revisão cética** (a lista acima, item por item):

- **Toda entrada da pessoa desliga o `cursorQuiet`:** conferido. O grep de `kit.post*`, `kit.uno`, `kit.extTextInput`, `kit.paste*` e `kit.setGraphicSelection` fora do `userKit` acha só quatro, todas do Quill: o clique que repõe o cursor (`_putCursorBack`), as colunas pelo zoom (`setViewLayout`) e o `ChangeTheme`. O `tabs_test` passa por 18 entradas; trocar o `selectAll` para o `kit` deixou vermelho "quando a pessoa usa selecionar tudo" (`Expected: false, Actual: true`), e voltou.
- **O clique que repõe o cursor não desliga o quieto nem toca o som:** conferido (`_putCursorBack` usa o `kit`; os testes "o cursor quieto, quando o controlador põe o cursor de volta" e "volto a uma aba descarregada", e a integração confere `cursorQuiet` ainda ligado depois de reabrir).
- **Conserto sem teste vermelho antes:** a causa 1 não ganhou conserto (o quieto só liga na reabertura). O `numberedFile` passou a aceitar o `007.odt` sem um teste antes: escrevi "um arquivo só com o número (007.odt) mantém o número", que fica vermelho com a regra antiga (`Actual: 001-o-poco.odt`). Fica.
- **A vista recém-nascida não grava zero:** conferido pelos testes do zen, da Leitura, da cortiça e do Arquivo, e pela integração do zen. Tirar o `cursorQuiet` do `_onDoc` deixou vermelhos os dois da aba reaberta (`Expected 1367.3, Actual 0.0`; `Expected 1257.8, Actual 916.5`), e voltou.
- **O D-072 continua:** conferido ("Dada a aba reaberta e quieta, quando aperto uma seta" e "quando uso o salto da Estrutura", e os testes antigos do `fase2b_pages_test`).
- **O `renameFile` desfaz quando o `livro.json` falha:** conferido. O teste da pasta só leitura; tirar o desfazer o deixou vermelho (`Expected: true, Actual: false`), e voltou.
- **Nada renomeia com o documento aberto:** conferido. O `reloadTab` espera o `DocumentClosed` antes do `between`; sem a confirmação, não renomeia e reabre. O acerto pula as abas abertas (`_chapterBusy`).
- **A trava velha:** conferido na integração (`lockOf(old)` falso depois de renomear).
- **O slug vazio dá `007.odt`:** conferido ("um título que vira um slug vazio dá só o número").
- **O mesmo título não colide:** conferido ("dois capítulos com o mesmo título não colidem").
- **O acerto num livro grande:** 8 a 23 ms em 60 capítulos.
- **A recuperação aponta para o arquivo novo:** conferido (o `retarget`, e "Dada uma cópia de uma queda de um capítulo fechado, quando o renomeio").
- **A pergunta do renomear:** os textos nos dois `.arb`; o `capitulo_telas_test` acha os botões pelo nome do leitor de tela e responde pelo Enter (o principal tem o foco).
- **A aba e a janela:** a aba mostra o título, a dica o caminho; a janela já dizia "Livro — Capítulo".
- **Cada defeito tem um teste:** a tabela acima.
- **`analyze`, `./test.sh`, integração, RSS:** conferidos (a tabela Resultados).
- **As telas:** o grep de `books.rename` e `books.remove` em `lib/src/ui` e `lib/src/commands` não acha nada.

**Pendências da revisão cética:**

- O roteiro `a1-selecao` não rodou: o portão decidiu pelo clique, e o `cursorat` pediria um `setTextSelection` no motor que nada usaria.
- A seleção da aba reaberta não volta, só o cursor (como o plano previa).
- Um capítulo aberto que é renomeado com "Agora não" e cujo Quill cai antes de fechar a aba fica com o nome velho até o próximo acerto (ao abrir o livro): o desenho, sem marca no `livro.json`.
