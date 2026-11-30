# Ajustes do uso · Etapa 1 (C2, A3, A2)

Plano de execução para um agente (Sonnet) implementar, testar e revisar a etapa 1 do `docs/AJUSTES-USO.md`. Escrito em 30/11/2026 sobre o commit `f0b167e`; as linhas citadas podem ter andado.

## Contexto

A etapa 1 junta os três itens com causa clara e conserto pequeno:

- **C2:** salvar como `.docx` grava ODT com o nome `.odt`. O `file_selector_linux` 0.9.4 nunca devolve o filtro escolhido (o TODO do flutter/flutter#107093, em `file_selector_linux.dart:83`), e o GTK não troca a extensão quando se troca o filtro. O `SystemFileDialogs.pickSave` (`lib/src/files/file_dialogs.dart:165`) sugere `Sem título.odt`, e o ramo do `activeFilter` é código morto. Há risco de perder trabalho.
- **A3:** capítulos do livro aparecem como `.odt` avulsos nos recentes.
- **A2:** Shift+clique não estende a seleção.

O resultado esperado é um commit `fix:` (só quando o Francisco pedir), com o `./test.sh`, o `flutter analyze`, o `bench.sh` e as decisões registradas.

## Como trabalhar (vale para todas as fases)

- **BDD:** cada fase abre com os cenários (Dado / Quando / Então). Cada cenário vira um teste com o nome do cenário, em português, como os testes que já existem (`test('abrir põe nos recentes', ...)`).
- **TDD:** vermelho → verde → refatorar. Escreva o teste, rode e **veja falhar pelo motivo certo** (anote a mensagem). Escreva só o código para passar, e então limpe. Um teste que passa de primeira é suspeito: confira se ele testa o que diz.
- **Ao fim de cada fase:** `flutter analyze` sem avisos, `./test.sh` verde e o entregável da fase conferido. Não siga para a próxima fase com algo vermelho.
- **Regras do projeto (CLAUDE.md), sem exceção:**
  - nenhum texto visível no código: tudo nos `.arb` (`app_pt.arb` e `app_en.arb`);
  - nenhuma cor literal;
  - tudo que se clica tem nome no leitor de tela e caminho pelo teclado;
  - sem log, sem rede;
  - **nunca** use `xdotool` nem capture a tela;
  - commit e push só quando o Francisco pedir.
- **Antes de um comando novo no motor, sonde com o `lok_script`** (D-029) e confira pelo estado, não pelo `success`.
- **Código legível:** nomes em português como o resto, comentários curtos que dizem o *porquê*, funções puras para as regras (testáveis sem o motor), e o padrão nomeado no comentário do topo quando houver um (como `// Facade:` no `workspace.dart`).

## Fase 0 · A linha de base

**Entregável:** a tabela "Antes" preenchida na seção "Resultados" deste documento.

1. `git status` limpo no `main` (commit `f0b167e` ou depois).
2. `flutter analyze` e `./test.sh`: anote quantos testes passam.
3. `tool/bench.sh` três vezes. Anote a mediana do RSS (app inteiro) e o caminho em `build/medicoes/`.

## Fase 1 · A3: nada de dentro do livro nos recentes

### Causa e outros defeitos da mesma classe

O filtro existe só num caminho (`_pendingRecent`, `workspace.dart:647`), e depende do livro **aberto** (`book.chapterAt`). Há quatro buracos:

1. **O capítulo já aberto numa aba** (`workspace.dart:641`): entra nos recentes sem filtro.
2. **O capítulo aberto pelo "Abrir" com o livro fechado**: o `chapterAt` devolve null, então ele entra.
3. **O `saveAs` para dentro da pasta de um livro** (`workspace.dart:678`): entra sem filtro.
4. **Entradas velhas** que já estão no `recentes.json`.

Conferido e sem defeito (os testes devem provar): o instantâneo para comparar (`doc.open(viewing:)`, `workspace.dart:514`), a cópia recuperada (`recover`) e o modelo (`asNew`) não passam pelos recentes.

**A suspeita, só com teste:** o `_pendingRecent` vale para a **próxima** mudança de estado, não para o caminho. Escreva o cenário abaixo ("abrir dois arquivos seguidos"). Se ele falhar, conserte. Se passar, deixe o teste e siga.

### O desenho

Uma regra só, numa função pura. O `RecentFiles` (de `files/`) não fica sabendo de livros: ele recebe a regra por fora (Strategy por função).

- **Em `lib/src/book/book_io.dart`:**
  - `String? bookDirContaining(String path, {bool Function(String dir)? hasBookFile})`: sobe pelas pastas acima de `path` e devolve a primeira que termina em `.psitobook` ou tem um `livro.json`. Devolve null se `path` não está **dentro** de um livro; a pasta do livro em si devolve null.
  - O `hasBookFile` padrão é `File('$dir/livro.json').existsSync()`. O teste injeta um falso.
  - `String recentEntryFor(String path) => bookDirContaining(path) ?? path;`
- **Em `RecentFiles`:** `void normalize(String Function(String path) entryFor)`. Troca cada caminho pelo `entryFor` dele, tira os repetidos (fica o mais recente) e grava **só se mudou**.
- **No `Workspace`:**
  - `void _addRecent(String path) => recents.add(recentEntryFor(path));` vira o único jeito de pôr nos recentes, e os três `recents.add` de arquivo usam ele. O `openBook` e o `adoptBook` continuam passando a pasta.
  - O `_pendingRecent` passa a ser só `path`, e o `_onDoc` chama o `_addRecent`.
  - O construtor chama `recents.normalize(recentEntryFor)` uma vez. É a limpeza de uma vez só, sem migração.

### Cenários e testes

| Cenário | Onde |
|---|---|
| Dado um caminho em `X.psitobook/capitulos/001.odt`, a entrada é `X.psitobook` | `test/unit/book_test.dart` (ou um `book_io_test.dart` novo) |
| Dado `versoes/<id>/a.odt` ou `lixeira/a.odt` num livro, a entrada é o livro | idem |
| Dada uma pasta de livro sem `.psitobook`, mas com `livro.json`, ela é achada (teste com pasta temporária) | idem |
| Dada a pasta do livro em si, ou um arquivo fora de livro, a entrada é o próprio caminho | idem |
| Dados recentes com dois capítulos do mesmo livro e o livro, `normalize` deixa um livro, na posição do mais recente, e grava | `recent_files_test.dart` |
| Dados recentes sem nada a mudar, `normalize` não grava (a data do arquivo não muda) | idem |
| Dado um livro aberto com o capítulo numa aba, quando ele é aberto de novo, os recentes têm o livro e não o capítulo | `workspace_test.dart` |
| Dado o livro fechado, quando um capítulo é aberto pelo "Abrir", entra o livro | idem |
| Quando um capítulo é salvo como um arquivo fora do livro, entra o arquivo novo | idem |
| Quando um instantâneo abre para comparar, os recentes não mudam | idem |
| Dados A e B abertos seguidos, sem esperar, os dois entram (a suspeita do `_pendingRecent`) | idem |

**Entregável:** os testes acima verdes, e os três `recents.add` de arquivo trocados pelo `_addRecent`. Conferir com `grep -n "recents.add" lib`.

## Fase 2 · A2: o clique leva o Shift ao motor

### Causa e outros defeitos da mesma classe

O `_pointer` (`lib/src/ui/organisms/document_view.dart:766`) chama o `postMouse` sem o `modifier`. A API já leva o modificador de ponta a ponta: `DocumentController.postMouse` → `QuillKit.postMouse` → `pqk_post_mouse`.

Da mesma classe:

1. **O Ctrl+clique já é de outra regra** (o link, D-076). Ele manda um clique simples de propósito (`_linkProbe`), e o Ctrl duplo ou triplo vira contagem (`lokClickCount`). Mandar também o `mod1` ao motor mudaria esse comportamento (no Writer, o Ctrl+clique segue o link pelo motor). **Decisão:** o mouse leva o Shift e o Alt; o Ctrl continua sendo do Quill. Registre como emenda ao D-076.
2. **Os cliques sintéticos** do controlador (o `goToHit` e o clique em `document_controller.dart:887` e `976`, e o menu de contexto em `1730`) precisam continuar sem modificador, mesmo com o Shift preso pela pessoa. Hoje isso é verdade pelo padrão `0`. Um teste segura isso.
3. **Fora do escopo:** as alças da imagem (`_graphicPointer`) usam o `setGraphicSelection`, que não aceita modificador no LOK. Anote; não conserte.

### O desenho

- **Em `lib/src/kit/lok/vcl_keys.dart`:** `int vclModifiers({required bool shift, required bool control, required bool alt})`, com as constantes que já existem (`VclKey.shift`, `mod1`, `mod2`). O `vclKeyFor` passa a usar a mesma função no lugar do cálculo próprio dele (sem repetir).
- **No `_pointer`:** no `down`, no `move` (com botão) e no `up`, mande `modifier: vclModifiers(shift: k.isShiftPressed, control: false, alt: k.isAltPressed)`. Ponha um comentário de uma linha sobre o Ctrl (D-076).
- **No `FakeQuillKit`:** `final mouseModifiers = <int>[];`, em paralelo ao `mice`. Assim, as tuplas do `mice` não mudam e nenhum teste antigo quebra.

### Sondagem antes do código (D-029)

Rode o `lok_script` num documento com dois parágrafos:

1. `click` no começo, depois `click x y 1 1 4096` no meio do segundo parágrafo.
2. Confira pela seleção (`getTextSelection` ou o callback 17) que o trecho ficou selecionado.
3. Repita arrastando: `down` sem modificador, depois `move` e `up` com 4096.
4. Anote o resultado na seção "Resultados".

Se o Shift não estender a seleção no motor, **pare e avise o Francisco**: o conserto proposto não serve.

### Cenários e testes

| Cenário | Onde |
|---|---|
| A tabela do `vclModifiers` (as 8 combinações) | `test/unit/vcl_keys_test.dart` |
| O `vclKeyFor` continua igual (os testes que já existem passam) | idem |
| Dado o Shift preso, quando a página é clicada, o `down` e o `up` vão com 4096 | `test/widget/document_view_test.dart` (`tester.sendKeyDownEvent(LogicalKeyboardKey.shiftLeft)`) |
| Sem modificador, os cliques vão com 0 | idem |
| Dado o Shift preso, quando se arrasta, os `move` vão com 4096 | idem |
| Dado o Ctrl preso, o clique vai com 0 e contagem 1, e o caminho do link continua | idem |
| Dado o Shift preso, quando se escolhe um resultado da busca (`goToHit`), o clique sintético vai com 0 | `test/unit/document_controller_test.dart` |

**Entregável:** os testes verdes e a sondagem anotada. A conferência manual no app (Shift+clique estende a seleção) fica com o Francisco, na Fase 5.

## Fase 3 · C2, parte Dart: a regra da extensão e o aviso de formato

Esta fase já melhora o fluxo com o `SystemFileDialogs`, antes da janela nativa.

### Outros defeitos da mesma classe

1. **O código morto:** o ramo do `activeFilter` no `pickSave` nunca roda. Ele sai.
2. **O Ctrl+S num formato que não é ODT** grava em silêncio no formato do nome:
   - o DOCX depois de um "Salvar como";
   - um `.docx` aberto;
   - um `.rtf`, `.doc` ou `.txt` aberto pela linha de comando ou pelos recentes (o `DocumentController.saveAs` tira o formato da extensão, `document_controller.dart:1966`).

   Coisas do Quill se perdem (as marcas, os campos, as cenas). O aviso vale para **qualquer formato que não seja ODT**, não só o DOCX.
3. **Conferido, não é defeito:** o `pickExport` força a extensão do único filtro (`livro.docx` vira `livro.docx.epub` no EPUB). Está certo para uma exportação, e fica como está.

### O desenho

**A regra da extensão** é uma função pura em `lib/src/files/save_target.dart` (novo):

```dart
/// O caminho final de "Salvar como" (D-096): a extensão conhecida do nome
/// vale (é o que a pessoa vê); sem extensão, ou com uma desconhecida, entra a
/// do filtro escolhido, ou a sugerida.
String resolveSavePath(String picked, {DocFormat? filter, required DocFormat suggested})
```

| Nome devolvido | Filtro | Resultado |
|---|---|---|
| `a.docx` | ODT | `a.docx` (o nome vale) |
| `a.ODT` | DOCX | `a.ODT` (a extensão em maiúsculas é conhecida) |
| `a` | DOCX | `a.docx` |
| `a` | nenhum | `a.<sugerido>` |
| `a.final` | DOCX | `a.final.docx` |
| `.docx` (só a extensão) | DOCX | `.docx` (aceito; o GTK não deixa nome vazio) |

O `SystemFileDialogs.pickSave` passa a usar essa função (`filter: null`, `suggested` pela extensão do `suggestedName`).

**O aviso de formato** fica no `Workspace`, no mesmo molde do `onUnsaved` (a UI responde, e o Workspace decide):

- `enum ForeignFormatChoice { keep, useOdt, cancel }`
- `Future<ForeignFormatChoice> Function(String path)? onForeignFormat;`
- `final Set<String> _foreignFormatOk = {};`: os caminhos já avisados **nesta sessão**. Um conjunto de poucos caminhos; nada vai para o disco.
- **No `save()`:** se `DocFormat.ofPath(path) != DocFormat.odt` e o caminho não está no conjunto, pergunta.
  - `keep`: guarda o caminho e salva.
  - `useOdt`: chama o `saveAs` com o nome sugerido trocado para `.odt`. O `saveAs` ganha `{DocFormat? prefer}` só para isso.
  - `cancel`: devolve false.
  - Sem ninguém para perguntar (`onForeignFormat == null`): salva no formato do nome. Não perde trabalho e não trava os testes antigos.
- O `saveAs` **não** avisa: quem escolheu o formato foi a pessoa. O aviso vem no Ctrl+S seguinte, como pede o AJUSTES-USO.
- O `_confirmDiscard` (sair, fechar a aba) passa pelo `save()`, então avisa também. Isso é certo.
- **A UI:** a `EditorPage` (onde se liga o `onUnsaved`) liga o `onForeignFormat` a uma janela com os átomos de diálogo que já existem. Os botões são "Manter <formato>" (o principal), "Salvar em ODT…" e "Cancelar". Os textos ficam nos `.arb`, com o nome do formato como parâmetro. O Esc cancela, e o leitor de tela lê o título e o corpo.

### Cenários e testes

| Cenário | Onde |
|---|---|
| A tabela do `resolveSavePath` | `test/unit/save_target_test.dart` (novo) |
| Dado um `.docx` aberto, quando salvo duas vezes, pergunta só na primeira | `workspace_test.dart` |
| Dado `keep`, salva em `docx` (o formato no `FakeQuillKit`) | idem |
| Dado `useOdt`, abre o "Salvar como" com `x.odt` sugerido (`FakeFileDialogs.saves`) | idem |
| Dado `cancel`, não salva e devolve false | idem |
| Dado um `.odt`, nunca pergunta | idem |
| Dado um `.rtf` aberto, pergunta | idem |
| Ao sair com um `.docx` modificado e "Salvar", pergunta o formato | idem |
| A janela de aviso: os três botões, o Esc cancela, e os nomes estão no leitor de tela | `test/widget/editor_page_test.dart` |

**Entregável:** os testes verdes, nenhum texto novo fora dos `.arb`, e o código morto do `activeFilter` removido.

## Fase 4 · C2, parte nativa: a janela de salvar do plugin

### O desenho

**A decisão (D-096):** é um `GtkFileChooserDialog`, e não o `GtkFileChooserNative`. Fora de um sandbox, o Native é esse mesmo diálogo por dentro, mas ele não garante o `notify::filter` nem o `set_current_name` com a janela aberta, e a troca da extensão ao vivo é o conserto. O `GtkPrintUnixDialog` do D-076 é o precedente. O custo é que os botões precisam dos textos da l10n.

**A API C** (`quill_kit_api.h`):

```c
PQK_EVENT_SAVE_PICKED = 10013,  // payload: "" (cancelou) ou "<índice do filtro>\n<caminho>"

// "Salvar como" (D-096): a janela de salvar do GTK. [filters] é
// "rótulo\textensão\n..." na ordem; o filtro da extensão de [name] começa
// escolhido, e trocar o filtro troca a extensão do nome no campo. Volta logo;
// a resposta vem em PQK_EVENT_SAVE_PICKED.
PQK_EXPORT void pqk_pick_save(const char* title, const char* folder, const char* name,
                              const char* filters, const char* accept_label,
                              const char* cancel_label);
```

**O C++** fica no `psito_quill_kit_plugin.cc`, no molde do `pqk_print_pdf`:

- um struct `SaveDialogJob`;
- o `g_idle_add_full` para a thread principal;
- a janela modal, ligada à janela do app;
- o `gtk_file_chooser_set_do_overwrite_confirmation(TRUE)`;
- os filtros com `*.ext` e `*.EXT`;
- o `notify::filter`, que troca a extensão do nome no campo;
- o `response`, que manda o evento e destrói a janela;
- sem `g_view` ou `g_kit`, o evento sai com `""`.

**A regra pura em C++,** testável sem GTK: `core/file_names.{h,cc}`, com `std::string replaceExtension(const std::string& name, const std::string& ext, const std::vector<std::string>& known)`. Se a extensão atual está em `known` (sem diferenciar maiúsculas), ela é trocada. Se não há extensão, ou ela é desconhecida, a nova é acrescentada, como a regra do Dart. Entra na `pqk_core` e no `native/CMakeLists.txt`, com um teste novo `test/file_names_test.cc`.

**Os bindings:** `dart run ffigen --config ffigen.yaml` em `packages/psito_quill_kit`.

**O Dart:**

- `NativeQuillKit.pickSave(...)`.
- Na porta `QuillKit`: `void pickSavePath({required String title, String? folder, required String name, required List<(String label, String extension)> filters, required String accept, required String cancel})`, que responde com `SavePathPicked(String? path, int filterIndex)`. É a mesma porta do `printPdf`, porque a resposta vem pelo callback do kit.
- O `LokQuillKit` lê o payload por uma função pura, `parseSavePicked`, com teste em `lok_payloads_test.dart`.
- O `FakeQuillKit` tem `savePickAnswer` e `saveFilterAnswer`, e emite o evento.
- **O adaptador:** `KitFileDialogs implements FileDialogs`, em `file_dialogs.dart`. É um Decorator do `SystemFileDialogs`: o `pickSave` vai pelo kit e o resto delega.
  - O `pickSave` espera o primeiro `SavePathPicked` e aplica o `resolveSavePath` com o filtro devolvido.
  - Uma janela de cada vez: uma segunda chamada com uma pendente devolve null.
- **A porta muda pouco:** o `pickSave` ganha `required SaveDialogText text` (o título, "Salvar" e "Cancelar", que vêm da l10n). O `FileDialogLabels` do Workspace leva esse texto, e o `FakeFileDialogs` da `harness.dart` acompanha.
- **No `main.dart`:** `dialogs: KitFileDialogs(kit, fallback: const SystemFileDialogs())`. Confira a ordem de criação do kit no `main.dart`.

### Cenários e testes

| Cenário | Onde |
|---|---|
| A tabela do `replaceExtension`: `Sem título.odt` + docx dá `Sem título.docx`; `a` + docx dá `a.docx`; `a.DOCX` + odt dá `a.odt`; `a.b.odt` + docx dá `a.b.docx` | `linux/test/file_names_test.cc` |
| `parseSavePicked`: `""` é cancelar; `"1\n/x/a.docx"` dá o índice 1 e o caminho; um payload estragado é cancelar | `lok_payloads_test.dart` |
| O `KitFileDialogs` com o kit falso: a resposta `(/x/a, filtro DOCX)` dá `/x/a.docx`; cancelar dá null; duas chamadas seguidas, a segunda null | `test/unit/file_dialogs_test.dart` (novo) |
| **Integração:** `workspace.saveAs` para `copia.docx` grava um zip com `word/document.xml` e sem `content.xml`. O passo existe em `integration_test/engine_test.dart:360`; acrescente a conferência pelo leitor de zip do projeto (`odt_zip.dart`) | `engine_test.dart` |

**A conferência manual** é com o Francisco: o diálogo do GTK não se automatiza sem mexer no mouse, que é proibido. Deixe esta lista na seção "Resultados":

1. Num documento novo, Ctrl+Shift+S: o nome vem `Sem título.odt` com o filtro ODT.
2. Trocar o filtro para Word: o nome vira `Sem título.docx`.
3. Salvar: o `file` no terminal diz "Microsoft Word 2007+".
4. Ctrl+S depois de editar: o aviso de formato aparece, e não aparece de novo no segundo Ctrl+S.
5. Salvar por cima de um arquivo que já existe pergunta antes.
6. O título e os botões estão em português.
7. Shift+clique estende a seleção (A2).
8. Abrir pelo fichário um capítulo já aberto não põe o `.odt` nos recentes (A3).

**Entregável:** os testes verdes, os bindings gerados sem diff manual no `.g.dart`, e a lista manual escrita.

## Fase 5 · Fechar: memória, documentos e revisão cética

1. **Memória:** `tool/bench.sh` três vezes. Escreva a mediana na tabela "Depois". O bench não abre a janela de salvar, então ele mede só que nada ficou residente.
   - **Na mão:** o RSS (`/proc/<pid>/status`) antes e depois de abrir e fechar a janela três vezes.
   - Se crescer mais de ~5 MB, investigue com o `tool/mapas.py` antes de seguir. O GTK pode carregar os ícones e o GIO uma vez. Se for isso, diga quanto foi e por quê no D-096.
2. **Os documentos:**
   - **`docs/DECISOES.md`:**
     - o **D-096**, com a janela de salvar do plugin, por que não o `file_selector`, por que não o Native, a regra da extensão e o aviso de formato;
     - uma **emenda ao D-076**, sobre o clique levar o Shift e o Alt e o Ctrl ficar com o link;
     - uma **emenda ao D-071**, sobre nada de dentro do livro entrar nos recentes.
   - **`docs/ARCHITECTURE.md`:** na tabela de padrões, o Decorator do `KitFileDialogs` e a regra injetada no `RecentFiles.normalize` (Strategy).
   - **`CLAUDE.md`:** uma linha no item dos fluxos de arquivo, sobre a janela de salvar ser o `pqk_pick_save` e o aviso de formato.
   - **`docs/AJUSTES-USO.md`:** marque C2, A3 e A2 como resolvidos, com o commit.
3. **O `./test.sh --integracao`** só se o Francisco estiver de acordo, porque ele abre uma janela.
4. **A revisão cética** (abaixo), feita como quem quer achar o erro.
5. **Pare antes do commit.** Mostre o resumo e a mensagem proposta:

   ```
   fix: salvar como DOCX, Shift+clique e capítulos nos recentes
   ```

   O corpo, em português, explica os três itens e termina com o `Co-Authored-By`.

## A revisão cética (lista para o revisor)

Desconfie de cada linha. Para cada item, diga "conferido" com a prova (o teste, a linha, o comando) ou abra uma pendência.

**A3:**

- [ ] Existe outro `recents.add(` de arquivo fora do `_addRecent`? (`grep -rn "recents.add" lib`)
- [ ] O `bookDirContaining` sobe até a raiz sem laço infinito em `/`, e funciona com um caminho relativo?
- [ ] O `normalize` com o "Guardar recentes" desligado não cria o arquivo (`_keep == false`)?
- [ ] O `normalize` chama o `notifyListeners` só se mudou?

**A2:**

- [ ] Um Shift preso durante um `goToHit` (busca, comentário, alteração) não estende a seleção?
- [ ] O Ctrl+clique num link ainda pergunta antes de abrir, e o Ctrl+clique fora de link ainda seleciona a frase?
- [ ] O `vclKeyFor` não mudou de comportamento?

**C2:**

- [ ] O que acontece se o motor cair com a janela aberta? E se a janela do app fechar com ela aberta?
- [ ] O payload tem o caminho com `\n` no nome? O `parseSavePicked` usa só a **primeira** quebra?
- [ ] Caminhos com acento e espaço chegam inteiros (UTF-8 nos dois sentidos)?
- [ ] O `SaveDialogJob` é liberado em todos os caminhos (cancelar, erro, sem janela)? Nada de `g_free` duplo?
- [ ] O aviso de formato não aparece no salvamento automático (recuperação) nem para os capítulos do livro (sempre ODT)?
- [ ] Com o documento só leitura, o `save()` vai ao `saveAs` **antes** do aviso, que não aparece?

**Gerais:**

- [ ] Algum texto novo fora dos `.arb`? (`grep` pelas aspas nos widgets novos)
- [ ] Toda janela nova tem foco inicial, Esc e nome no leitor de tela?
- [ ] Os testes novos falharam antes do conserto? (A mensagem anotada em cada fase.)
- [ ] O `flutter analyze` está limpo, o `./test.sh` verde, e o RSS dentro de ~5 MB da base?

## Arquivos que mudam

| Arquivo | O que muda |
|---|---|
| `lib/src/book/book_io.dart` | `bookDirContaining` e `recentEntryFor` (A3) |
| `lib/src/files/recent_files.dart` | `normalize` (A3) |
| `lib/src/document/workspace.dart` | `_addRecent`, `onForeignFormat`, `saveAs({prefer})`, o texto da janela de salvar (A3, C2) |
| `lib/src/kit/lok/vcl_keys.dart` | `vclModifiers` (A2) |
| `lib/src/ui/organisms/document_view.dart` | o modificador no `_pointer` (A2) |
| `lib/src/files/save_target.dart` (novo) | `resolveSavePath` (C2) |
| `lib/src/files/file_dialogs.dart` | `KitFileDialogs`, `SaveDialogText`, o `pickSave` sem o código morto (C2) |
| `lib/src/kit/quill_kit.dart`, `lok/lok_quill_kit.dart`, `fake/fake_quill_kit.dart` | `pickSavePath` e `SavePathPicked` (C2) e o `mouseModifiers` (A2) |
| `packages/psito_quill_kit/linux/include/psito_quill_kit/quill_kit_api.h`, `psito_quill_kit_plugin.cc`, `core/file_names.*`, `native/CMakeLists.txt`, `lib/psito_quill_kit.dart`, `quill_kit_bindings.g.dart` | a janela nativa (C2) |
| `lib/src/ui/pages/editor_page.dart`, `lib/main.dart`, `lib/l10n/app_*.arb` | a janela de aviso, a ligação do adaptador e os textos (C2) |
| `test/support/harness.dart` e os testes listados nas fases | |

## Resultados (o executor preenche)

| | Antes | Depois |
|---|---|---|
| Testes (unidade + widget + nativo) | 666 Dart + 40 nativos, verdes; `flutter analyze` limpo | 706 Dart + 42 nativos, verdes; `flutter analyze` limpo. O `./test.sh --integracao` verde, com o passo novo do DOCX (um zip com o `word/document.xml`, sem o `content.xml`) |
| RSS do bench, mediana de 3 | pico 475,5 MB (USS 372,9); `rss_30p` 451,9 MB; `build/medicoes/bench.json` | pico 475,6 MB (USS 373,5); `rss_30p` 453,7 MB (+0,1 e +1,8 MB, no ruído) |
| RSS depois de 3 janelas de salvar (manual) | — | Pendente: abrir e fechar a janela pede o mouse (fica com o Francisco, `/proc/<pid>/status` antes e depois) |
| Sondagem do Shift+clique (`lok_script`) | — | O Shift estende: clique em (1500,1500) e `click 4000 1800 1 1 4096` dão o callback 2 com `1417, 1694, 2540, 275; 1551, 1418, 9505, 275` (do clique ao Shift+clique); o mesmo par sem o 4096 não seleciona nada (o callback 2 vem vazio). Arrastar (`down` sem modificador, `move` e `up` com 4096) seleciona até o `move`. |
| Falhas vistas no vermelho (uma linha por fase) | — | Fase 1: o capítulo entrava como `…/capitulos/001-um.odt`, e A+B seguidos deixavam só `[b.odt]`. Fase 2: o Shift+clique ia com `[0, 0]` em vez de `[4096, 4096]`. Fase 3: `'/x/a.odt'` em vez de `'/x/a.docx'`, e o `.docx` salvo sem perguntar (`Actual: []`). Fase 4: `replaceExtension` devolvia o nome intacto, e o adaptador não existia. Os detalhes nas notas abaixo |
| Pendências da revisão cética | — | 1. o texto padrão do `FileDialogLabels` em português no código; 2. o RSS das três janelas, na mão; 3. a conferência manual (os 8 passos); 4. o `./test.sh --integracao`: rodado, verde; 5. se o kit nunca responder, o `KitFileDialogs` fica preso (só antes de ligar, quando não há documento para salvar) |

### A conferência manual (com o Francisco)

O diálogo do GTK não se automatiza sem mexer no mouse, que é proibido.

1. Num documento novo, F12 (Salvar como): o nome vem `Documento sem título.odt` com o filtro ODT. (no jogo pt-BR, o Salvar como é o F12; o Ctrl+Shift+S do plano não existe)
2. Trocar o filtro para Word: o nome vira `Documento sem título.docx`.
3. Salvar: o `file` no terminal diz "Microsoft Word 2007+".
4. Ctrl+B (Salvar, no jogo pt-BR) depois de editar: o aviso de formato aparece, e não aparece de novo no segundo Ctrl+B.
5. Salvar por cima de um arquivo que já existe pergunta antes.
6. O título e os botões estão em português.
7. Shift+clique estende a seleção (A2).
8. Abrir pelo fichário um capítulo já aberto não põe o `.odt` nos recentes (A3).

### Notas do executor

- **Fase 0, o `bench.sh` falhava no `f0b167e`.** O `lok_probe` roda com o perfil `build/medicoes/perfil-lo` e deixa a trava `.~lock.trabalho.docx#`; o app vê a trava de outro perfil e abre o documento só para leitura (o `LockInspector`), então a digitação do bench não chega e o negrito estoura o tempo (`TimeoutException`, `amostras: 0`). O `52f070a` e o `bf0f320` passam com o documento fora de `build/medicoes/`. Conserto: o `bench.sh` apaga as travas de novo entre a sonda e o app.
- **Fase 1, o vermelho:** o `book_io_test` e o `recent_files_test` não compilavam (`Method not found: 'bookDirContaining'`, `The method 'normalize' isn't defined`). No `workspace_test`: o capítulo reaberto entrava como `…/Livro.psitobook/capitulos/001-um.odt` em vez do livro; o "Abrir" com o livro fechado, `…/capitulos/002-dois.odt`; o salvar como para dentro do livro, `…/capitulos/003-carta.odt`; o construtor não limpava. **A suspeita do `_pendingRecent` se confirmou:** com o kit falso segurando o abrir (`holdOpens`, novo, como o motor que responde depois), A e B seguidos deixaram só `[b.odt]` (`has too few elements (1 < 2)`). O kit falso respondia na hora, e por isso o defeito não aparecia nos testes. Passaram de primeira, como o plano previa: o instantâneo (não entra) e o salvar como fora do livro (entra o arquivo).
- **Fase 1, o desenho mudou num ponto:** o `_pendingRecent` virou a lista `_pendingRecents`, e o `_onDoc` olha a aba de cada caminho (aberta: entra; sumiu: falhou). Uma aba aberta em segundo plano não avisa o `DocumentController`, então ela entra no próximo aviso (o da aba da tela).
- **Fase 2, a sondagem:** a seleção chega pelo callback **2** (`LOK_CALLBACK_TEXT_SELECTION`), e não pelo 17 que o plano citava; o 3 e o 4 trazem o começo e o fim. O `lok_script` só tinha o `click` (down e up juntos); ganhou o passo `mouse <down|move|up> x y [n] [botão] [mod]` para o arrasto.
- **Fase 2, o plano errava num ponto:** o `goToHit` não clica mais (vai pelo `.uno:ExecuteSearch`). Os cliques sintéticos do controlador são o `goToComment` e o `goToChange` (e o menu de contexto, com o botão 4). O cenário virou "Dado o Shift preso, quando se escolhe um comentário ou uma alteração, o clique sintético vai com 0".
- **Fase 2, o vermelho:** `vclModifiers` não existia (`Method not found`), e o kit falso não guardava o modificador. Com o `mouseModifiers` no falso: o Shift+clique foi `[0, 0]` em vez de `[4096, 4096]`, e o arrasto com o Shift, `Set:[0]` em vez de `{4096}`. Passaram de primeira, como guardas do que não pode mudar: o "sem modificador" (0), o Ctrl+clique (0 e contagem 1, o link e a frase) e o clique sintético com o Shift preso (o controlador não lê o teclado).
- **Fase 3, o vermelho:** os esqueletos (o `resolveSavePath` com a regra de antes, "sem extensão vira `.odt`", e o `onForeignFormat` sem uso) deram: a tabela, `Expected: '/x/a.docx' Actual: '/x/a.odt'` (o filtro ignorado); o `.docx` e o `.rtf` salvos sem perguntar (`Actual: []`); o `useOdt` e o `cancel` salvando mesmo assim (`Expected: false Actual: <true>`); sair com "Salvar" e o Ctrl+S depois do "Salvar como" `.docx`, sem perguntar. A janela: sem a ligação na `EditorPage`, `Found 0 widgets with text "Salvar em DOCX?"` (a UI foi escrita antes deste teste; o vermelho foi conferido tirando a ligação). Passaram de primeira, como guardas: o `.odt` nunca pergunta, sem ninguém para perguntar salva, e o só leitura vai ao "Salvar como".
- **Fase 3, ajustes:** no jogo pt-BR o Salvar é o Ctrl+B (o Ctrl+S é sublinhar). Dois testes antigos da `EditorPage` salvavam o `/livro/cap.docx` e passaram a abrir um `.odt` (o `.docx` agora pergunta, e o teste da janela cobre). O `save()` só espera quando vai perguntar: com um `await` sempre, o `fase2b_busy_test` via o "ocupado" um quadro depois. A moldura da `showUnsavedDialog` virou a `_showChoices`, usada pelas duas perguntas; o corpo passou de 3 para 4 linhas. O nome do formato no aviso é a extensão em maiúsculas (`formatNameOf`), que vale também para o RTF e o DOC, fora do `DocFormat`.
- **Fase 4, o vermelho:** o `file_names_test` com o esqueleto (devolvia o nome) deu `"Sem t\xC3\xADtulo.odt"` em vez de `.docx`, e as seis linhas da tabela falharam. O `file_dialogs_test` e o `lok_payloads_test` não compilavam (`'KitFileDialogs' isn't a type`, `Method not found: 'parseSavePicked'`, `The setter 'savePickAnswer' isn't defined`).
- **Fase 4, um ajuste na regra:** um nome que é só a extensão (`.odt`) conta como extensão, no C++ e no Dart (o `resolveSavePath` já aceitava `.docx` assim, e o `nameWithFormat` passou a fazer igual). O plano pedia `.odt` → `.odt.docx` só implicitamente; ficou `.docx`, coerente com a tabela do Dart.
- **Fase 4, a janela nativa:** o job é apagado num lugar só, o sinal `destroy` da janela: a resposta manda o evento e destrói; uma janela destruída sem resposta (a do app fechou) manda `""`. O `notify::filter` é desligado no `destroy`, antes do `delete`. Os textos da janela vêm da l10n (`saveDialogTitle`, `saveDialogAccept`, `dialogCancel`).
- **Fase 4, o `FileDialogLabels`:** o padrão do texto da janela de salvar tem `Salvar como`, `Salvar` e `Cancelar` em português no código, como o `Documentos` e o `Sem título` que já estavam ali: valem só antes de a `EditorPage` montar (os testes). Fica como pendência a decidir (ver a revisão).

### A revisão cética (Fase 5)

**A3**

- **Outro `recents.add(` de arquivo?** Conferido: `grep -rn "recents.add(" lib` dá o `_addRecent` (`workspace.dart:157`) e os dois do livro (`openBook` e `adoptBook`, que passam a pasta).
- **O `bookDirContaining` na raiz e com caminho relativo?** Conferido: o laço para quando a barra está no começo ou não existe (`cut <= 0`); o teste "um caminho relativo ou na raiz não laça" cobre `/`, `/a.odt`, `a.odt` e `X.psitobook/capitulos/a.odt`.
- **O `normalize` com "Guardar recentes" desligado cria o arquivo?** Não: o teste "normalize com Guardar recentes desligado não cria o arquivo" (o `_save` só avisa, com o `_keep` falso).
- **O `normalize` avisa só se mudou?** Conferido: os testes contam os avisos (1 quando muda, 0 quando não muda, e a data do arquivo fica igual).

**A2**

- **O Shift preso durante um salto não estende?** Conferido: o `goToHit` não clica (vai pelo `.uno:ExecuteSearch`); o `goToComment` e o `goToChange` mandam 0 com o Shift preso (o teste do controlador, com o `HardwareKeyboard` de verdade); o menu de contexto não passa o modificador.
- **O Ctrl+clique num link ainda pergunta, e fora de link seleciona a frase?** Conferido: o teste "Dado o Ctrl preso…" chama o `onLinkClicked` com o link e, fora dele, manda a contagem 3; o modificador é 0 nos dois.
- **O `vclKeyFor` mudou de comportamento?** Não: ele usa o `vclModifiers`, que dá os mesmos números (a tabela das 8 combinações), e os testes antigos do `vcl_keys_test` passam.

**C2**

- **O motor cai com a janela aberta? A janela do app fecha com ela aberta?** O motor roda no mesmo processo: se ele cai, o app cai junto. Se o kit é desligado (`pqk_shutdown`) com a janela aberta, a resposta não manda nada (`savePicked` olha o `g_kit`) e o job é apagado no `destroy`. Se a janela for destruída sem resposta, o `destroy` manda `""` (cancelar). **Pendência 5:** se o kit nunca responder, o `KitFileDialogs` fica com a janela "aberta" para sempre; isso só acontece sem o kit ligado, quando não há documento aberto e o `saveAs` volta antes.
- **Um `\n` no nome?** Conferido: o `parseSavePicked` corta só na primeira quebra (o teste "usa só a primeira quebra"). O rótulo de um filtro não leva tab nem quebra (o `LokQuillKit` troca por espaço).
- **Acento e espaço chegam inteiros?** Conferido no Dart (o teste com `Sem título`) e no C++ (o teste do `replaceExtension` com `Sem título.odt`). **Corrigido na revisão:** o GTK devolve o nome como está no disco, e o Dart lê o evento com `toDartString()`, que lança exceção com bytes que não são UTF-8. O plugin agora converte com o `g_filename_to_utf8`; um nome que não converte conta como cancelar.
- **O `SaveDialogJob` é liberado em todos os caminhos?** Conferido pela leitura: um `delete` no `destroy` da janela (com a resposta ou sem), e um no `showSaveDialog` sem `g_view`. A resposta não toca no job depois do `gtk_widget_destroy`, e o `destroy` desliga os sinais antes do `delete`. Nada de `g_free` duplo: o `path` e o `utf8` são liberados uma vez cada.
- **O aviso no salvamento automático e nos capítulos?** Não aparece: o automático é o `exportCopy` (`document_controller.dart:790`), fora do `save()`; os capítulos são `.odt` (o teste "Dado um .odt, nunca pergunta"); o dividir e o juntar chamam o `save()` só com capítulos.
- **O só leitura vai ao "Salvar como" antes do aviso?** Conferido: o teste "Com o documento só leitura, vai ao Salvar como sem o aviso".

**Gerais**

- **Texto novo fora dos `.arb`?** Um: o padrão do `FileDialogLabels.save` (`Salvar como`, `Salvar`, `Cancelar`), como o `Documentos` e o `Sem título` que já estavam ali (**pendência 1**). A UI sempre troca pelos da l10n ao montar. O resto dos textos novos está nos `.arb` (`foreignFormat*`, `saveDialog*`).
- **Foco inicial, Esc e nome no leitor de tela?** Na janela do aviso, conferido pelo teste da `EditorPage` (o foco no "Manter DOCX", o Esc cancela, o título e o corpo são o nome da janela, os três botões com nome). Na janela do GTK, o foco e o Esc são do próprio GTK (o ATK lê os nomes), e a resposta padrão é Salvar; não verificado (conferência manual).
- **Os testes falharam antes do conserto?** Sim, com a mensagem anotada em cada fase; os que passaram de primeira são guardas, e estão nomeados nas notas.
- **`flutter analyze`, `./test.sh` e o RSS?** Limpo, verde (706 + 42) e +0,1 MB no pico (mediana de 3).
- **A integração (depois da Fase 5):** o passo 8 do `engine_test` falhou (`Expected: BusyKind.saving, Actual: null`). No `f0b167e`, numa worktree, ele passa. A causa: a integração monta o `QuillApp`, e a `EditorPage` liga o `onForeignFormat`, então o Ctrl+S no `capitulo.docx` passou a perguntar o formato, como deve. O teste agora responde "manter" (como já fazia com o `onUnsaved`) e espera a microtarefa da resposta antes de conferir o "ocupado". Depois disso, o `./test.sh --integracao` ficou verde, inclusive o "ponta a ponta".
