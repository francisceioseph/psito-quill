# Ajustes do uso · Etapa 13 (o livro planejado: batidas, rascunhos, referência e notas como documentos)

Plano de execução para um agente implementar, testar e revisar a Etapa 13. Escrito em 07/12/2026, sobre o commit `5dcc36b` (`main`). As linhas citadas podem ter andado. Segue o molde das Etapas 1 a 12.

**O desenho** está no Claude Design: <https://claude.ai/artifact/UV2pNRiY8AmYVjjy1QifEy>. São seis telas, três no Moderno (claro e escuro) e três no Clássico 97 (claro e escuro):

| Tela | Tema | O que mostra |
|---|---|---|
| Capítulo com as batidas | Moderno claro | o fichário em seções, as abas por tipo, o painel Batidas, "Neste capítulo" |
| O mesmo | Clássico 97 | o menu Livro aberto, o fichário em árvore, as batidas num quadro com Subir/Descer, a sinopse |
| O Roteiro | Moderno escuro | todas as batidas, uma coluna por capítulo, arrastar entre capítulos |
| A nota como documento | Clássico 97 | a nota é um ODT na página; a ficha, "Aparece em" e "Citada por" ao lado |
| Importar um projeto | Moderno claro | a janela que diz o que cada arquivo vira |
| Promover um rascunho | Clássico 97 escuro | a faixa do rascunho e a janela "Promover a capítulo" |

O desenho é a direção, não a medida: as cores e os tamanhos saem dos tokens (`QuillTokens.of`), nunca do HTML.

## Contexto

O Francisco escreve dois livros (*Dustland*, *Silicon Gods*) e planeja cada um em projetos de fora do Quill, com cinco peças:
- a Bíblia;
- a lista de personagens;
- as batidas de cada capítulo;
- os rascunhos;
- as versões antigas.

Esta etapa traz as cinco para dentro do `.psitobook`, sem rede e sem dependência nova.

**O que já existe:**
- as notas (D-082): Markdown em `notas/`, editadas num campo do Flutter, com `[[Nome]]`;
- os instantâneos (D-081), que já são as "versões antigas";
- a cortiça (D-084), com a sinopse no cartão;
- as metas (D-083), cuja base do dia já aceita um capítulo que aparece no meio do dia;
- o importador de manuscritos (D-071, `docx_import.dart`): o Dart escreve um FODT temporário, e o motor o converte (`pqk_convert`).

**O problema, nas palavras dele:** "hoje temos campos de texto e etc e não me parece muito prático". Uma Bíblia de 7 mil palavras e uma ficha de personagem pedem título, negrito, lista e Ctrl+Z, ou seja, um documento.

**Decidido com o Francisco** (07/12/2026, nesta conversa), o desenho híbrido:
- **o texto longo é um ODT e abre numa aba**, como um capítulo, com o motor:
  - a referência (a Bíblia, as regras do mundo, o tom);
  - o corpo de cada nota;
  - os rascunhos;
- **o que é estrutura fica no `livro.json`**, editado no Flutter:
  - a ficha da nota (nome, tipo, apelidos);
  - as batidas de cada capítulo (uma lista de itens com "feita").

  É pequeno, é lista, aparece em vários lugares (o cartão, o painel, o Roteiro), e abrir um documento no motor para isso custaria memória e tempo;
- **as versões antigas são instantâneos.** O importador põe um arquivo antigo como instantâneo do capítulo;
- **o importador de projetos** lê uma pasta de `.md`, `.docx`, `.odt` e `.txt` e pergunta o que cada arquivo vira.

**O limite de oito abas** (D-054, `maxLoadedTabs`) conta só os documentos carregados no motor. Uma nota aberta é um documento, então entra na conta. A Fase 1 mede quanto custa uma nota. Separar o limite por tipo é uma pergunta aberta: não mude o limite sem a resposta.

## As causas e a mesma classe (a investigação)

**1. O que percorre "o livro" supõe que o livro é a árvore de capítulos.** O `Book.chapters` (`book.dart:143`) é lido em uns 15 arquivos:
- o compilar, a busca no livro, as metas e a contagem;
- a cortiça, o fichário, a paleta de comandos e o painel Localizar;
- o `chapter_files.dart` (D-100), o importador e o bench.

**O desenho mantém os rascunhos e a referência fora do `chapters`**, em listas próprias do `Book`, então esses leitores continuam vendo só o manuscrito, sem mudar. **A mesma classe ao contrário** são os lugares que precisam ver todos os documentos do livro, e hoje só veem os capítulos. Cada um ganha um teste:
- o título da aba (`DocTabs.titleOf` com o `chapterTitle`, D-100), que deve dizer "Bíblia" e "Rascunho · O fim na torre";
- renomear e apagar pelo `Workspace` (`renameChapter`, `removeChapter`, D-100), que devem fechar a aba de um rascunho ou de uma referência antes de mexer no arquivo;
- o acerto do nome do arquivo pelo número (`syncFileNames`, `findByNumber`). Um rascunho não tem número, e o acerto não pode renumerá-lo para dentro de `capitulos/`;
- a paleta de comandos ("Abrir…"), que deve achar a referência e as notas;
- a recuperação (`RecoveryStore`), que deve guardar uma nota ou uma referência modificada como guarda um capítulo;
- os instantâneos (`versoes/<id>`), que devem aceitar o id de uma referência e de uma nota, não só de capítulo.

**2. O que lê as notas supõe Markdown.** O `notes.dart` e o `notes_panel.dart` leem `notas/*.md`:
- as ligações `[[Nome]]` e as menções (`mentionsOf`);
- a linha do tempo (`timelineEvents`, pelas linhas `- quando: o quê`).

Com o corpo em ODT, os três passam a ler o `content.xml` (o `odt_zip.dart`, num isolate, como a busca no livro), e a linha do tempo passa a ler os itens de lista do ODT.

**3. Os `[[Nome]]` no ODT.** O Quill só abre links `http`, `https` e `mailto` (`document_flows.dart:86`). Uma ligação dentro de um documento precisa de um esquema interno, e a resposta depende do motor (a Fase 1):
- ele guarda um `text:a` com `xlink:href="quill:nota/<id>"`?
- ele diz esse link no callback do cursor (D-076)?

Se não, o `[[Nome]]` fica como texto, e o Ctrl+clique acha o nome pelo texto do parágrafo.

**4. As palavras.** Os rascunhos, a referência e as notas não contam no livro nem na meta. Hoje a meta conta pelo `chapters`, então isso já sai certo. O que falta é o teste que prova, e a barra de estado de uma aba que não é capítulo ("Nota · 214 palavras", "Fora da meta").

**5. A mesma classe que fica como está** (registre no D-111):
- o nome do arquivo da nota não segue o nome dela (D-082);
- as notas em `.md` de quem não migrar continuam legíveis só pela migração, sem dois formatos vivos.

## O desenho

### O `livro.json` (a versão do formato sobe)

```json
{
  "versao": 3,
  "arvore": [ { "id": "c7", "titulo": "O Poço", "arquivo": "capitulos/007-o-poco.odt",
                "batidas": [ { "texto": "A descida: 40 nós, sem Poeira", "feita": true } ] } ],
  "rascunhos":  [ { "id": "r1", "titulo": "O fim na torre", "arquivo": "rascunhos/o-fim-na-torre.odt" } ],
  "referencia": [ { "id": "f1", "titulo": "Bíblia", "arquivo": "referencia/biblia.odt", "fixa": true } ],
  "notas":      [ { "id": "n1", "nome": "Ana Ruiz", "tipo": "personagem",
                    "apelidos": ["Ana", "a Ruiva"], "arquivo": "notas/ana-ruiz.odt" } ]
}
```

- **O `BookNode` ganha `beats`** (`List<Beat>`, com `text` e `done`). Uma parte não tem batidas.
- **O `Book` ganha `drafts`, `references` e `notes`** (listas). Um rascunho e uma referência são `BookNode` de capítulo fora da árvore, então reaproveitam o título, o arquivo, as palavras e o status sem tipo novo.
- **Ler um `livro.json` antigo** (sem os campos) dá listas vazias. Gravar sempre escreve a versão nova.
- A ficha da nota sai do cabeçalho do `.md` e vai para o `livro.json`. O corpo vira `notas/<slug>.odt`.

### As batidas (D-112)

- **As regras puras** ficam em `lib/src/book/beats.dart`, com testes de unidade:
  - adicionar, marcar, editar, remover, subir e descer;
  - mover para outro capítulo, numa posição;
  - a contagem ("3/5");
  - o parse de um texto em batidas (para o importador): os títulos viram capítulos, e os itens de lista viram batidas.
- **O `BookController`** muda e grava de forma atômica, como hoje, a cada mudança. Remover avisa com "Desfazer" (a barra de aviso que já existe), porque o Ctrl+Z é do motor.
- **As telas:**
  - **o painel Batidas** (um `PanelId` novo, D-104) ao lado do capítulo da tela:
    - a lista com caixas de marcar;
    - o campo "Nova batida" (Enter adiciona);
    - arrastar para reordenar, e Alt+↑/↓ pelo teclado (WCAG 2.5.7);
    - o progresso;
  - **o cartão da cortiça e o fichário** mostram "3/5";
  - **a barra de estado** mostra "Batidas 3/5" com o capítulo na tela;
  - **o Roteiro** (`roteiro_view.dart`) toma o lugar da página, como a cortiça:
    - uma coluna por capítulo, agrupadas pela parte;
    - o filtro por texto, e "Todas" ou "Por fazer";
    - arrastar uma batida entre colunas, e o teclado tem "Mover para o capítulo…";
- **Os `[[Nome]]` numa batida** ligam a uma nota, pelo mesmo `findNote`.
- **"Neste capítulo"** (as notas citadas):
  - é calculado ao abrir o painel, pelo texto da cópia do capítulo da tela (a mesma da busca), contra os nomes e os apelidos das notas;
  - não fica guardado.
- **O Clássico** tem o mesmo pelo menu Livro (`classic_parity_test`), com o quadro de batidas e os botões Subir, Descer e Remover.

### Os rascunhos e a referência (D-113)

- **As pastas** são `rascunhos/` e `referencia/`. Os arquivos não têm número: o nome é o slug do título, e o acerto do D-100 os ignora.
- **O fichário** ganha as seções Manuscrito, Rascunhos, Referência, Notas e Versões antigas. No Moderno são cabeçalhos; no Clássico, nós da árvore. "Versões antigas" não é lista nova: abre o painel Instantâneos (D-081).
- **Abrir é uma aba**, com o ícone do tipo:
  - a aba de rascunho é em itálico, e o rascunho ganha uma faixa no topo: "fica fora do manuscrito…";
  - a referência marcada como `fixa` abre com o livro, numa aba que não descarrega (como uma aba modificada).

    **Pergunta aberta:** a fixa conta no limite?
- **Promover a capítulo** (`Workspace.promoteDraft`, uma Facade como o `joinWithNext`):
  1. escolhe onde;
  2. fecha a aba no motor (o `reloadTab` do D-100);
  3. move o arquivo para `capitulos/NNN-slug.odt`;
  4. põe o nó na árvore;
  5. grava;
  6. reabre no lugar.

  É uma Unidade de Trabalho: se o `livro.json` não grava, o arquivo volta.
  - **"No lugar de um capítulo"** (a terceira opção da janela) é a troca: o capítulo escolhido vira rascunho e o rascunho toma o lugar dele na árvore, numa unidade só.
  - As batidas do rascunho (se houver) vão junto, com a caixa marcada.
  - A meta não pula: o capítulo novo entra na base do dia com o que já tem (regra que já está no `goals.dart`).
  - **O contrário é "Mover para rascunhos"**, no menu do capítulo.
- **O compilar, a busca no livro e as metas** não mudam (leem o `chapters`). A busca ganha a opção "Também rascunhos e referência", desligada.

### As notas como documento (D-114, revê o D-082)

- **O corpo é um ODT** em `notas/`, e abre numa aba. Do lado, o painel Ficha mostra:
  - o nome, o tipo e os apelidos;
  - os campos do tipo;
  - "Aparece em" (os capítulos que citam o nome ou um apelido, pelo `content.xml`, num isolate, ao abrir a ficha);
  - "Citada por" (as notas e as referências que ligam a ela).
- **A lista de notas** (o painel Notas de hoje) continua, agrupada pelo tipo. A busca passa a ser pelo nome, pelos apelidos e pelo `content.xml`, num isolate, com a última pergunta valendo (como o `BookSearchRunner`).
- **As ligações** saem da Fase 1:
  - **(a)** um link `quill:nota/<id>` e `quill:capitulo/<id>`, aceito pelo `document_flows` (só esse esquema interno; abre a aba, sem perguntar);
  - **(b)** o `[[Nome]]` como texto, achado no parágrafo do cursor.

  A (a) é melhor se o motor guarda e diz o link.
  - **Inserir uma ligação** é o "Inserir › Ligação a uma nota…", com a lista das notas e dos capítulos.
- **A migração** sai ao abrir um livro com `notas/*.md`:
  1. o Dart escreve um FODT por nota, com os títulos, os parágrafos, as listas, o negrito e o itálico, e os `[[Nome]]` pelo caminho (a) ou (b);
  2. o motor converte (`pqk_convert`);
  3. a ficha vai para o `livro.json`;
  4. o `.md` vai para a `lixeira/` (nunca se apaga).

  As notas não têm instantâneos hoje: a volta é o `.md` na lixeira. Uma nota que falha fica em `.md`, e o aviso diz qual.
- **A linha do tempo** lê os itens de lista do `content.xml` no formato "quando: o quê".
- **O `notes_panel.dart`** (690 linhas) se parte: a lista, a ficha e as ligações em arquivos próprios, cada um com o dono do estado.

### O importador de projetos (D-115)

- **O "Livro › Importar um projeto…"** escolhe uma pasta e lista os arquivos `.md`, `.docx`, `.odt` e `.txt`. As regras puras ficam em `project_import.dart`, com testes. Cada arquivo ganha uma sugestão pelo nome e pelo conteúdo, e quem importa troca:

  | Sugestão | Pista | Vira |
  |---|---|---|
  | Referência | "biblia", "mundo", "regras", "tom" | `referencia/<slug>.odt` |
  | Notas, uma por título | "personagens", "elenco", com títulos `##` | uma nota por título, do tipo escolhido |
  | Batidas | "batidas", "beats", "roteiro", com títulos e listas | as batidas, ligadas aos capítulos pelo título (ou pelo número) |
  | Capítulos | "cap-NN", "capitulo" | o importador de hoje, um por arquivo |
  | Rascunho | "rascunho", "alternativo", "cortado" | `rascunhos/<slug>.odt` |
  | Versão antiga de… | "-v1", "antigo", "old" | um instantâneo do capítulo escolhido, com o nome do arquivo |
  | Não importar | o resto | fica de fora |
- **Batidas sem capítulo** viram capítulos novos e vazios, com o aviso (como na tela).
- **Os originais não mudam.** O Markdown passa pelo mesmo escritor de FODT da migração das notas. Um capítulo existente que muda ganha antes um instantâneo "antes de importar".
- **Três passos:**
  1. o que é cada arquivo;
  2. os personagens (o tipo de cada título, se o arquivo virar notas);
  3. conferir.

## Como trabalhar (vale para todas as fases)

- **BDD e TDD:** cada cenário (Dado / Quando / Então) vira um teste com o nome do cenário, em português. O teste falha primeiro, pelo motivo certo, e você anota a mensagem. Só então vem o código.
- **Ao fim de cada fase:** `flutter analyze` sem avisos, `./test.sh` verde, e o entregável conferido. Diga em uma ou duas linhas o que fechou.
- **Padrões, dizendo qual:**
  - Unidade de Trabalho (promover, migrar, importar);
  - Facade (`Workspace`);
  - Strategy (as sugestões do importador, uma regra por tipo);
  - Builder (o escritor de FODT);
  - Repository (o `livro.json`).

  Registre no `docs/ARCHITECTURE.md`.
- **Regras do CLAUDE.md, sem exceção:**
  - o motor só pela thread do kit;
  - o Dart nunca escreve ODT (escreve FODT, e o motor converte);
  - textos visíveis só nos `.arb`;
  - os widgets leem só os tokens;
  - um diálogo é um `WDialog`, uma linha é uma `WListRow`;
  - nenhum arquivo de `pages/` passa de 700 linhas;
  - nunca `xdotool`, nunca captura de tela;
  - **os testes de arquivo trabalham em pastas temporárias e em cópias**, nunca no Dustland nem no Silicon Gods de verdade;
  - commit só quando o Francisco pedir.
- **Memória:** nada fica na memória com o painel fechado. As batidas vivem no `Book` (já está na memória). "Aparece em", "Neste capítulo" e a busca nas notas são calculados ao abrir e soltos ao fechar.
- **Os números de decisão:** D-111 (o livro planejado: as seções e o formato), D-112 (as batidas e o Roteiro), D-113 (rascunhos e referência), D-114 (as notas como documento) e D-115 (o importador de projetos).

## Fase 0 · A linha de base

**Entregável:** a tabela "Antes" preenchida.

1. `git status` limpo, e `git log -1` igual a `5dcc36b` (ou anote o que mudou).
2. `flutter analyze` e `./test.sh`: anote quantos testes passam.
3. `tool/bench.sh` três vezes: anote a mediana do RSS.
4. Leia no `docs/DECISOES.md` o D-029, o D-054, o D-071, o D-076, o D-081, o D-082, o D-083, o D-084, o D-100 e o D-104.

## Fase 1 · As sondas (D-029)

Os roteiros ficam em `packages/psito_quill_kit/linux/tools/roteiros/e13-*.txt`, rodados numa cópia, com o `lok_script`.

| Roteiro | Pergunta | O que anotar |
|---|---|---|
| `e13-link` | Um FODT com `<text:a xlink:href="quill:nota/n1">Ana Ruiz</text:a>`, convertido para ODT e aberto: o link fica? Com o cursor nele, o callback 1 traz o `quill:nota/n1`? Depois de salvar, o `content.xml` ainda tem o `href`? | sim ou não, para cada um |
| `e13-link-clique` | Um clique com Ctrl num link `quill:` manda o `HYPERLINK_CLICKED`? O motor tenta abrir sozinho? | o callback; se o motor abre algo, é um bloqueio |
| `e13-md` | O FODT do escritor (um título, um parágrafo com negrito e itálico, uma lista com 3 itens, aspas curvas, um travessão, acentos) convertido pelo `pqk_convert`: o ODT abre igual? | o que mudou |
| `e13-nota` | A memória de abrir uma nota de 300 palavras numa aba (o `--bench`, numa cópia de livro): quanto cresce o RSS, e quanto ao fechar | MB, mediana de 3 |

**O portão de decisão:**
- se o `e13-link` disser sim nas três, as ligações vão pelo caminho (a);
- se não, vão pelo (b);
- se o motor abrir o `quill:` sozinho, pare e pergunte.

Se uma nota custar mais de ~4 MB, pare e pergunte antes da Fase 5: talvez a ficha deva abrir a nota numa vista só de leitura pela cópia.

**Entregável:** a tabela "Sondas" e o caminho das ligações decididos.

## Fase 2 · O formato do livro

Os testes ficam em `test/unit/book_test.dart`, `book_io_test.dart` e `beats_test.dart` (novo), em pastas temporárias.

| Cenário |
|---|
| Dado um `livro.json` da versão 2, quando leio, então as batidas, os rascunhos, a referência e as notas estão vazios, e a árvore é a mesma |
| Dado um livro com batidas, rascunhos, referência e notas, quando gravo e leio, então tudo volta igual (ida e volta) |
| Dado um capítulo com 5 batidas e 3 feitas, então a contagem é "3/5"; uma parte não tem contagem |
| `beats.dart`: adicionar, marcar, editar, remover, subir, descer; mover para outro capítulo na posição 2; mover para o mesmo capítulo é reordenar |
| `parseBeats`: "## Cap 7 – O Poço" com uma lista de 5 itens dá 5 batidas para o título "O Poço"; `- [x]` dá uma batida feita; um título sem lista dá zero batidas |
| Dado um rascunho e uma referência, então o `Book.chapters`, o `Book.words` e a meta do dia não os contam (o defeito 4) |
| Dado um rascunho sem número, quando o acerto do D-100 passa, então ele não é renumerado nem movido (a classe 1) |

**Entregável:** os cenários verdes, e o `Book.chapters` continua só com o manuscrito.

## Fase 3 · As batidas e o Roteiro

Os testes ficam em `test/widget/beats_panel_test.dart`, `roteiro_view_test.dart` (novos) e no teste da cortiça.

| Cenário |
|---|
| Dado o capítulo 7 na tela, quando abro o painel Batidas, então vejo as 5 batidas e "3 de 5" |
| Quando escrevo no "Nova batida" e aperto Enter, então a batida entra no fim e o `livro.json` é gravado |
| Quando marco uma batida, então o fichário, o cartão da cortiça e a barra de estado dizem "4/5" |
| Quando removo uma batida e aperto "Desfazer", então ela volta no mesmo lugar |
| Dada uma batida com foco, quando aperto Alt+↓, então ela desce uma posição (sem arrastar, WCAG 2.5.7) |
| Dado o Roteiro, quando arrasto uma batida do 6 para o 7, então ela sai do 6 e entra no 7, na posição solta |
| Dado o Roteiro, quando uso "Mover para o capítulo…" pelo teclado, então dá o mesmo |
| Dado o Roteiro com o filtro "Poeira", então só as batidas com "Poeira" aparecem, e as colunas vazias somem |
| Dado "Neste capítulo", então aparecem as notas cujo nome ou apelido está no texto do capítulo |
| Dado o Clássico 97, então o menu Livro tem "Batidas do capítulo" e "Roteiro do livro" (o `classic_parity_test`) |
| O painel Batidas e o Roteiro passam no `a11y_targets_test` e no `tokens_test` |

**Entregável:** os cenários verdes.

## Fase 4 · Os rascunhos e a referência

| Cenário |
|---|
| Dado o fichário, então há as seções Manuscrito, Rascunhos, Referência e Notas, e no Clássico são nós da árvore |
| Quando crio um rascunho, então nasce `rascunhos/<slug>.odt` (pelo `pqk_convert`, do `estilos.ott`) e abre numa aba em itálico, com a faixa |
| Dado um rascunho aberto e modificado, quando o promovo depois do capítulo 8, então o arquivo vai para `capitulos/009-<slug>.odt`, o nó entra na árvore, a aba fica no lugar, e a meta de hoje não pula |
| Dado que o `livro.json` não grava, quando promovo, então o arquivo volta a `rascunhos/` (Unidade de Trabalho) |
| Dado um capítulo, quando o movo para rascunhos, então ele sai da árvore e do compilar |
| Dada uma referência fixa, quando abro o livro, então ela abre numa aba, e o limite não a descarrega |
| Dados um rascunho e uma referência abertos, então as abas mostram "Rascunho · O fim na torre" e "Bíblia" (a classe 1) |
| Quando apago um rascunho aberto, então a aba fecha antes, e o arquivo vai para a lixeira (a classe 1, o `removeChapter`) |
| Dado um rascunho modificado e uma queda, então a recuperação o oferece (a classe 1) |
| Quando faço um instantâneo de uma referência, então ele vai para `versoes/<id>` (a classe 1) |
| Dada a busca no livro, então ela não acha texto de rascunho, a não ser com "Também rascunhos e referência" |
| Dado um capítulo e um rascunho, quando promovo "no lugar de" o capítulo, então o capítulo vai para `rascunhos/`, o rascunho para `capitulos/` com o número do capítulo, e uma falha desfaz os dois |
| Dado o nó "Versões antigas" no fichário, quando o abro, então o painel Instantâneos de hoje aparece, com os de todos os capítulos |

**Entregável:** os cenários verdes, e um `grep` mostra que todo lugar da lista da classe 1 foi tocado ou tem o teste que prova que não precisa.

## Fase 5 · As notas como documento

| Cenário |
|---|
| Dado um livro (cópia) com 3 notas em `.md`, quando abro, então há 3 ODT em `notas/`, as fichas no `livro.json`, e os `.md` na `lixeira/` |
| Dada uma nota `.md` com título, lista, negrito, itálico e `[[Teo]]`, quando migra, então o ODT tem os mesmos e a ligação pelo caminho da Fase 1 |
| Dada uma nota que não converte, então ela fica em `.md`, e o aviso diz o nome |
| Quando abro uma nota, então ela abre numa aba com o ícone do tipo, e a Ficha aparece ao lado |
| Quando mudo o nome na Ficha, então o título da aba e a lista mudam, e o arquivo não (D-082) |
| Dado "Aparece em", então ele lista os capítulos que citam o nome ou um apelido |
| Dado "Citada por", então ele lista as notas e as referências que ligam a ela |
| Dado o cursor numa ligação, quando dou Ctrl+clique, então a nota (ou o capítulo) abre numa aba, sem pergunta |
| Dado um link `quill:` para uma nota apagada, então o aviso diz "a nota não existe mais", e nada abre |
| Dada uma nota de linha do tempo em ODT, então os eventos saem dos itens de lista |
| Dada a busca nas notas, então ela acha pelo texto do ODT, e a última pergunta vale |
| A nota não conta no livro nem na meta; a barra de estado diz "Nota · N palavras" |

**Entregável:** os cenários verdes, e o `notes_panel.dart` partido, com nenhum arquivo acima de 700 linhas.

## Fase 6 · O importador de projetos

Os testes ficam em `test/unit/project_import_test.dart` (novo), com uma pasta de exemplo em `test/fixtures/projeto/` (texto original curto, nunca os livros dele).

| Cenário |
|---|
| `Biblia.md` → Referência; `Personagens.md` com `##` → Notas; `Batidas.md` → Batidas; `cap-03.docx` → Capítulos; `rascunho-final.md` → Rascunho; `cap-03-v1.docx` → Versão antiga; `notas-soltas.txt` → Não importar |
| Dado `Personagens.md` com 12 títulos, quando importo, então nascem 12 notas, do tipo escolhido no passo 2 |
| Dado `Batidas.md` com 2 títulos sem capítulo, então eles viram capítulos novos e vazios, e o aviso os lista |
| Dado um capítulo existente que ganha batidas, então ele ganha antes um instantâneo "antes de importar" |
| Dada uma versão antiga, então ela vira um instantâneo do capítulo escolhido, com o nome do arquivo |
| Dado que o importar falha no meio, então o `livro.json` fica como antes, e os arquivos novos vão para a lixeira (Unidade de Trabalho) |
| Os originais não mudam (a data e o tamanho) |

**Entregável:** os cenários verdes.

## Fase 7 · A integração

**Peça o aval do Francisco antes:** a integração abre uma janela. Use cópias dos livros.

Os cenários ficam em `integration_test/planned_book_test.dart` (novo), com o invariante da tela (D-097).

| Cenário |
|---|
| Dada uma cópia de livro com notas `.md`, quando abro, então elas migram, e uma abre numa aba com o texto certo na tela |
| Dada uma nota com uma ligação, quando dou Ctrl+clique nela, então a nota ligada abre |
| Dado um rascunho com texto digitado, quando o promovo, então o arquivo em `capitulos/` tem o texto, e o compilar o inclui |
| Dado o importador numa pasta de exemplo, então o livro ganha a referência, as notas, as batidas e o instantâneo |

Meça o tempo: se o arquivo passar de ~60 s, fale com o Francisco.

## Fase 8 · Fechar: memória, documentos e revisão cética

1. **A memória:** `tool/bench.sh` três vezes, mediana na tabela "Depois". Meça também um livro com a Bíblia fixa aberta e o painel Batidas aberto. Crescer mais de ~5 MB pede o `tool/mapas.py` e uma decisão.
2. **Os documentos:**
   - o `docs/DECISOES.md`, com o D-111 ao D-115 e as emendas ao D-054 (a aba fixa), ao D-081 (o instantâneo de referência e o "antes de importar"), ao D-082 (revisto pelo D-114), ao D-084 (o "3/5" no cartão) e ao D-100 (o acerto ignora os rascunhos);
   - o `CLAUDE.md`, no item do livro: as seções, as batidas no `livro.json`, as notas em ODT, e o importador;
   - o `docs/ARCHITECTURE.md`: os padrões;
   - o `docs/PLANO.md`: esta etapa antes da Fase 5.
3. **A revisão cética** (abaixo).
4. **Pare antes do commit.** São vários commits, um por fase que dá certo, em Conventional Commits. A mensagem é em português:
   - `feat: as batidas de cada capítulo e o Roteiro`;
   - `feat: rascunhos e referência no livro`;
   - `feat: as notas viram documentos`;
   - `feat: importar um projeto de fora`.

   Cada uma termina com o `Co-Authored-By`.

## A revisão cética (lista para o revisor)

Desconfie de cada linha. Para cada item, diga "conferido" com a prova (o teste, a linha ou o comando) ou abra uma pendência.

**O formato:**
- [ ] Um `livro.json` antigo abre, e um novo aberto pela build anterior não perde a árvore? Se perder as batidas, isso está escrito no D-111?
- [ ] Toda gravação é atômica (escreve ao lado e renomeia)?

**A classe 1 (o livro é mais que a árvore):**
- [ ] Cada item da lista tem um teste: o título da aba, renomear, apagar, o acerto do D-100, a paleta, a recuperação e os instantâneos?
- [ ] O compilar, a meta e a contagem não veem rascunho nem referência? Prove com um teste, não com a leitura do código.

**As notas:**
- [ ] A migração nunca apaga um `.md`: vai para a lixeira? Uma nota que falha fica em `.md`?
- [ ] O Dart escreve só FODT, e o motor converte? (`grep` por `.odt` aberto para escrita no Dart)
- [ ] O esquema `quill:` só abre dentro do livro, e nenhum outro esquema novo passou no `document_flows`?
- [ ] "Aparece em" e a busca nas notas rodam num isolate, e a última pergunta vale?

**As batidas:**
- [ ] Toda mudança grava o `livro.json` e redesenha só o que lê as batidas? Sem `notifyListeners` por tecla no campo "Nova batida"?
- [ ] Arrastar tem a alternativa pelo teclado, e cada caixa de marcar tem nome para o leitor de tela?
- [ ] A chave do memo (D-037) inclui o que a faixa e o painel leem das batidas?

**O importador:**
- [ ] Os originais não mudam? Há um teste que confere a data e o tamanho?
- [ ] Uma falha no meio deixa o livro como antes?

**As telas:**
- [ ] O Moderno e o Clássico têm os mesmos comandos (`classic_parity_test`)?
- [ ] O contraste de cada cor nova passa em cada variante (`a11y_contrast_test`), e os alvos têm 24 × 24 (`a11y_targets_test`)?
- [ ] Nenhum texto fora dos `.arb`, nenhuma cor fora dos tokens?

**Gerais:**
- [ ] `flutter analyze` limpo, `./test.sh` verde, a integração verde, o RSS dentro de ~5 MB da base?

## Arquivos que mudam

| Arquivo | O que muda |
|---|---|
| `lib/src/book/book.dart`, `book_io.dart`, `book_controller.dart` | as listas novas, as batidas, a versão do formato |
| `lib/src/book/beats.dart` (novo) | as regras das batidas e o `parseBeats` |
| `lib/src/book/notes.dart` | a ficha no `livro.json`, o corpo em ODT, a migração |
| `lib/src/book/fodt_writer.dart` (novo) | o Markdown simples em FODT (Builder) |
| `lib/src/book/project_import.dart` (novo) | as sugestões e o plano do importador |
| `lib/src/book/chapter_files.dart`, `snapshots.dart`, `lib/src/document/recovery.dart` | a classe 1 |
| `lib/src/document/workspace.dart` | `promoteDraft`, `demoteChapter`, a aba fixa, abrir nota e referência |
| `lib/src/ui/organisms/binder_panel.dart`, `corkboard.dart`, `notes_panel.dart` (partido), `beats_panel.dart`, `roteiro_view.dart`, `note_sheet_panel.dart`, `project_import_dialog.dart` (novos) | as telas |
| `lib/src/ui/pages/editor/document_flows.dart` | o esquema `quill:` (se a Fase 1 disser sim) |
| `lib/l10n/app_pt.arb`, `app_en.arb` | os textos |
| `packages/psito_quill_kit/linux/tools/roteiros/e13-*.txt` | as sondas |
| Os testes, `test/fixtures/projeto/`, `integration_test/planned_book_test.dart` | os cenários |
| `docs/DECISOES.md`, `ARCHITECTURE.md`, `PLANO.md`, `CLAUDE.md` | os registros |

## Pontos de parada

Pare e pergunte ao Francisco:
- se o motor abrir um link `quill:` sozinho;
- se uma nota aberta custar mais de ~4 MB;
- antes da Fase 7, para rodar a integração;
- se a memória (mediana de 3) crescer mais de ~5 MB;
- antes de qualquer commit ou push.

## Perguntas abertas para o Francisco

1. **As batidas** são uma lista de itens curtos (o desenho) ou um texto livre por capítulo? Nos seus projetos, elas são tópicos ou parágrafos?
2. **A referência fixa** conta no limite de oito abas, ou o limite passa a ser só dos capítulos (as notas e a referência com um limite próprio, menor)?
3. **Os campos da ficha** (idade, papel…): fixos por tipo, livres (chave e valor), ou só nome, tipo e apelidos como hoje?
4. **A busca no livro** inclui os rascunhos e a referência por padrão?

## Resultados (o executor preenche)

| | Antes | Depois |
|---|---|---|
| Testes (unidade + widget + nativo) | 1539 + 59 nativos (2 pulados), no `5dcc36b` | 1604 + 59 nativos (2 pulados) |
| Integração | não rodei no `5dcc36b` (10 arquivos) | 11 arquivos verdes e o fim a fim; o `planned_book_test` novo: 4 cenários de primeira, 15 s de cenários e 34 s com a compilação |
| RSS do bench, mediana de 3 | `5dcc36b` (worktree): 453,5 MB com o capítulo; 452,6 depois de rolar; 466,8 depois de digitar; 473,0 no fim; tecla p95 8,5 ms | 453,1 com o capítulo (−0,4); 456,6 depois de rolar (+4,0); 467,1 depois de digitar (+0,3); 473,1 no fim (+0,1); tecla p95 8,4 ms. Dentro do ruído do host (D-038): o bench abre um capítulo avulso, e nada do livro planejado roda nesse caminho |
| RSS com a Bíblia fixa e as Batidas abertas | — | Pares alternados no mesmo dia (`build/medicoes-e13`, o capítulo de 30 páginas; ao lado, a Bíblia fixa de ~7 mil palavras e 5 batidas no `livro.json`), mediana de 3: com o capítulo 457,6 contra 455,9 MB (+1,7); depois do `trimMemory` 457,3 contra 454,8 (+2,5); depois de digitar 462,8 contra 469,3; no fim 474,8 contra 474,9. A Bíblia é uma aba a mais no motor. **O painel Batidas não estava aberto:** o bench não abre painéis (pendência) |
| Uma nota aberta numa aba (MB) | — | abaixo do ruído: 441,3 MB com a nota, 450,3 só com o capítulo, 445,3 depois de fechar (mediana de 3, depois do `trimMemory`; a sonda e13-nota) |

**As sondas:**

| Roteiro | Resultado | Decisão |
|---|---|---|
| `e13-link` | **Sim nas três.** O `text:a` com `xlink:href="quill:nota/n1"` passa do FODT ao ODT pelo `convert`; com o cursor nele (clique sem Ctrl), o callback 1 traz `"hyperlink": {"text": "Ana Ruiz…", "link": "quill:nota\/n1"}`; depois do `save` em ODT, o `content.xml` ainda tem o `href` (o motor só acrescenta o `Internet_20_link`) | as ligações vão pelo **caminho (a)** |
| `e13-link-clique` | O Ctrl+clique (mod 8192) manda o callback 7 com `quill:nota/n1` (duas vezes, uma por clique), e nada mais: nenhum documento novo (`10002`), nenhum diálogo (`46`), nenhum processo filho (`ps` a cada segundo, sem `xdg-open` nem `gio`) | o motor **não** abre o `quill:` sozinho: sem bloqueio |
| `e13-md` | O negrito, o itálico, o negrito com itálico, a lista de 3 itens (o marcador •), as aspas curvas, o travessão, os acentos e a ligação `quill:nota/n2` ficam iguais. **Os estilos com nome que o FODT não declara somem:** o `Heading_20_1`, o `Text_20_body` e o `List_20_Bullet` viraram `Standard` (o título perdeu o estilo, e ficou só o nível). Com os três declarados num `office:styles` do FODT (com o `parent-style-name` de fábrica), ficam | o escritor (`fodt_writer.dart`) **declara os estilos com nome** que usa (`dados/e13-nota.fodt` é o molde). **Conferido de novo com a saída do escritor de verdade** (o `markdownToFodt` de uma nota com título, negrito, itálico, negrito com itálico, uma lista de marcadores, uma numerada e um `[[Teo]]`): tudo fica, com os estilos com nome e o link |
| `e13-nota` | O `--bench` num livro de cópia (`build/medicoes-e13/Bench.psitobook`: o capítulo de 30 páginas e uma nota de 300 palavras em `notas/`), com o passo novo do bench (`_note`: abre a nota numa aba ao lado do capítulo, mede depois do `trimMemory`, fecha e mede). Mediana de 3: só o capítulo 450,3 MB; **com a nota aberta 441,3 MB**; depois de fechá-la 445,3 MB (as rodadas: 445,0 / 444,1 / 447,6; 451,1 / 441,3 / 445,3; 450,3 / 440,6 / 444,8). O custo da nota fica dentro do ruído do `trimMemory` (o D-054 estimava ~4 MB por capítulo de texto; uma nota é bem menor) | **abaixo dos ~4 MB:** a nota abre numa aba, sem a vista só de leitura |

**A mesma classe:**

| Item | Vermelho antes? (mensagem) | Verde depois de |
|---|---|---|
| O título da aba (rascunho, referência, nota) | Sim: `The method 'docAt' isn't defined for the type 'BookController'` (o título vinha do `chapterAt`, que só vê o manuscrito: um rascunho mostrava `o-fim-na-torre.odt`) | `BookController.docAt` e `bookDocTitle` ("Rascunho · O fim na torre"), na aba, na janela e na recuperação (`drafts_references_test`, `notes_documents_test`) |
| Renomear e apagar pelo `Workspace` | Apagar, sim: `The method 'openBookDoc' isn't defined` (e o `removeChapter` usava o `book.find`, que não acha um rascunho: devolvia `true` sem fazer nada). Renomear: o teste veio depois da troca do `rename` para o `findAny`; não o vi vermelho | `findAny` no `removeChapter`, no `BookController.remove` e no `rename` (sem mudar o arquivo, que não tem número); `removeNote` fecha a aba antes |
| O acerto do D-100 ignora os rascunhos | **Não falhou:** o `pendingFileRenames` e o reparo pelo número já percorriam só o `chapters`, e o `newChapterFile` só lê `capitulos/` | o teste fica como guarda (`planned_book_format_test`) |
| A paleta acha referência e notas | Sim: `Error when reading 'lib/src/book/book_docs.dart'` — **a paleta não tinha "Abrir…" nenhum** (o plano supunha que tinha): a busca única achava texto e comandos | a seção "Documentos do livro" na busca única (`book_docs.dart`, `OpenBookDoc`; `book_docs_test`) |
| A recuperação de nota e referência | Só pela compilação (`openBookDoc`, `openNote`): a cópia de recuperação já guardava qualquer aba; o que faltava era o título "Livro — Nota", que vinha do `chapterAt` | `recoveryTitle` pelo `docAt` (`drafts_references_test`, `notes_documents_test`) |
| O instantâneo de referência | Sim: `The method 'snapshotNodeAt' isn't defined` (o `takeSnapshot` aceitava qualquer nó, mas o comando e a janela só se ligavam com um capítulo na tela) | `snapshotNodeAt` (capítulo, rascunho, referência e nota) no comando, na janela e no `book_flows` |
| Rascunho e referência fora da meta e do compilar | **Não falhou:** o `Book.words`, as metas (`GoalLog`) e o compilar já liam o `chapters` | o teste fica como guarda; a barra de estado ganhou "Fora da meta" e "Rascunho · N", "Nota · N" |

**A revisão cética** (item por item, com a prova):

*O formato*
- Um `livro.json` antigo abre: **conferido** (`planned_book_format_test`, "Dado um livro.json da versão 1"). O plano dizia "versão 2 → 3"; o de antes era a 1, e o novo é a 2. Um novo aberto pela build anterior **não perde a árvore, mas perde as batidas, os rascunhos, a referência e as fichas na primeira gravação dela**: escrito no D-111.
- Toda gravação é atômica: **conferido**. O `writeBook` escreve ao lado e renomeia; o `restore` e o `commit` passam por ele; os ODT novos são do motor.

*A classe 1*
- Cada item tem um teste: **conferido** (a tabela "A mesma classe" acima). A paleta é provada pela regra (`book_docs_test`); a seção na busca única não tem teste de tela.
- O compilar, a meta e a contagem não veem rascunho nem referência: **conferido** por teste (`planned_book_format_test`, `notes_documents_test`, "A nota não conta"); e a integração compila depois de promover e acha o texto do rascunho promovido.

*As notas*
- A migração nunca apaga um `.md` (vai para a lixeira), e uma nota que falha fica em `.md`: **conferido** (`notes_documents_test`, os três cenários da migração, e a integração).
- O Dart escreve só FODT: **conferido** pelo `grep` das escritas em `lib/src` (só JSON, FODT, o modelo de estilos e o falso); o ODT sai do `pqk_convert`.
- O `quill:` só abre dentro do livro e nenhum esquema novo passou: **conferido** (`document_flows.dart`: o `parseQuillLink` aceita só `quill:nota/<id>` e `quill:capitulo/<id>`, e o conjunto `http`, `https`, `mailto` não mudou).
- "Aparece em" e a busca nas notas rodam num isolate, e a última pergunta vale: **conferido** (`noteAppearances`, `noteCitations` e `searchNotesIn` com `Isolate.run`; `NoteSearchRunner`, testado em "a última pergunta vale").

*As batidas*
- Toda mudança grava e redesenha só o que lê as batidas, sem `notifyListeners` por tecla: **conferido** (`BookController.addBeat`… `_changed`; o campo "Nova batida" é um `TextEditingController` local e só vai ao controlador no Enter).
- Arrastar tem a alternativa pelo teclado, e cada caixa tem nome: **conferido** (Alt+↑/↓ no painel e no Roteiro, "Mover para o capítulo…"; `beats_panel_test` confere a semântica da caixa).
- A chave do memo inclui o que a faixa e o painel leem: **conferido** (o painel e a barra pela `books.revision`, que já está na `_memoKey`; o painel também pelo id do capítulo da tela).

*O importador*
- Os originais não mudam: **conferido** ("Os originais não mudam (a data e o tamanho)").
- Uma falha no meio deixa o livro como antes: **conferido** ("Dado que o importar falha no meio").

*As telas*
- O Moderno e o Clássico têm os mesmos comandos: **conferido** (`classic_parity_test` verde; os comandos novos estão no menu Livro e no Inserir).
- O contraste e os alvos: **conferido** para os alvos (`a11y_targets_test`: as Batidas, o Roteiro e a Ficha, nas quatro famílias). Nenhuma cor nova: o `a11y_contrast_test` não mudou.
- Nenhum texto fora dos `.arb`, nenhuma cor fora dos tokens: **conferido** (`tokens_test` e `ui_rules_test` verdes; os textos do editor de notas antigo saíram dos `.arb`).

*Gerais*
- `flutter analyze` limpo, `./test.sh` verde, a integração verde: **conferido** (abaixo). O RSS: na tabela "Depois".

**Pendências da revisão cética:**
- **A fileira de abas com duas abas** tem um alvo sem nome para o leitor de tela (o item arrastável do `ReorderableListView` fica com o toque e sem o nome da aba). Já existia; o teste novo o achou ao abrir duas abas. Ficou fora desta etapa, e o `a11y_targets_test` do livro planejado abre uma aba só.
- **"No Clássico, nós da árvore":** as seções aparecem como pastas, com o recuo, embaixo da árvore dos capítulos, mas não recolhem como um nó.
- **"Versões antigas" com os de todos os capítulos:** a janela dos instantâneos troca de documento por uma lista; não mostra todos juntos.
- **O TDD fora de ordem:** algumas telas da Fase 3 tiveram o teste escrito depois do código, e parte da Fase 2 veio antes de fechar as medidas das Fases 0 e 1 (por isso o "Antes" saiu de uma worktree do `5dcc36b`).
- **A medida com o painel Batidas aberto** não foi feita: o bench não abre painéis. Medi o livro com a Bíblia fixa e as batidas no `livro.json`.
- **A referência fixa com um documento já aberto:** abrir o livro com outro documento na tela abre a fixa por cima dele (o `_open` ativa a aba nova). Sem documento aberto (o caso da tela inicial), o capítulo fica na tela; isso foi achado na medida e tem teste.
- **As quatro perguntas abertas** seguiram o padrão do plano, como provisórias (D-112 a D-114).
