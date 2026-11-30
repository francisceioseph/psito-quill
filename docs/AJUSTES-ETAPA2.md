# Ajustes do uso · Etapa 2 (C1: o documento em branco não mostra o texto)

Plano de execução para um agente (Sonnet) reproduzir, consertar, testar e revisar o C1 do `docs/AJUSTES-USO.md`. Foi escrito em 30/11/2026, sobre o commit `f0b167e`; as linhas citadas podem ter andado. Ele segue o molde do `docs/AJUSTES-ETAPA1.md`.

## Contexto

**O defeito.** Num documento novo, o texto digitado não aparece. O documento fica marcado como modificado, então a tecla chegou ao motor. O que falha é o caminho do ladrilho até a tela.

**O que já se sabe:**

- O `lok_script`, com um documento só, desenha o texto.
- O teste de integração (`engine_test.dart`, o passo "o documento novo") só confere a contagem de palavras, nunca os pixels. Por isso o defeito passa por ele.

**Por isso, esta etapa é primeiro um diagnóstico.** Nenhum conserto entra antes de um teste vermelho que mostre o defeito. O entregável principal é o **teste de invariante da tela**: o que o motor pintou numa vaga é o que o Dart mostra nela. Ele fica na integração para sempre.

## As hipóteses (da mais provável para a menos)

A investigação do código, feita para este plano, achou uma suspeita mais forte que as três do AJUSTES-USO. A lista abaixo é a nova ordem.

**H1 · Fechar um documento de fundo troca a vista corrente do LibreOffice.**

- O `LokEngine::destroyDoc` (`packages/psito_quill_kit/linux/core/lok_engine.cc`, perto da linha 194) destrói um documento que não é o ativo **sem** chamar o `focusView()` depois.
- O `convert` (`lok_engine.cc`, perto da linha 420) chama o `focusView()` depois de destruir o documento oculto, justamente porque o destroy mexe na vista corrente (`SfxViewShell::Current`).
- Sem a vista certa, os comandos, as invalidações ou a pintura podem ir para outro lugar. A tecla ainda marca "modificado".
- **Caminhos que caem nisso (a mesma classe):**
  - o "Novo" com uma aba em branco intocada: o `_replaceWhenOpened` fecha a velha logo depois de o novo abrir (`document_controller.dart`, perto da linha 2045);
  - o limite de abas (`_enforceLimit`, `maxLoadedTabs = 8`);
  - fechar uma aba de fundo (`Workspace.closeTab` de outra aba, e o `joinWithNext`, que fecha o próximo capítulo);
  - no futuro, o "Fechar as outras" do B4.

**H2 · A área visível que some na troca.**

- O `makeActive` zera o `viewport_` e confia que o Dart manda outro.
- O Dart manda pelo `_restoreTabScroll` (troca de aba) e pela mudança para `DocStatus.open` (abrir), mas só se o `setViewport` passar pelo `isOpen`.
- Se algum caminho trocar o documento sem um desses dois, o `renderPass` não pinta nada até a pessoa rolar a tela.
- Para conferir:
  - a aba que reabre depois do limite (`activateTab` sem `engineId` vai pelo `kit.open`);
  - duas trocas rápidas (A → B → A);
  - o `DocumentActivated` ignorado (`_current?.engineId != id`), que deixa o `_switching` ligado.

**H3 · O papel (D-074).**

- O `_syncPaper` (`lib/src/app.dart`, perto da linha 83) só aplica o esquema na passagem para `open`, e o `_onSettings` só no documento da tela.
- Se o `.uno:ChangeTheme` da 24.2 vale **por vista**:
  - uma aba de fundo fica com o esquema velho depois de trocar o tema;
  - a inversão (`invert_`, que é global no motor) é aplicada nela mesmo assim;
  - um papel claro invertido duas vezes, ou um papel escuro sem a inversão, pode dar tinta da cor do papel.
- O Francisco usa o tema escuro.

**H4 · A troca de vaga e o anúncio.**

- O `PQK_EVENT_TILE` só sai quando uma vaga muda de ladrilho (`announced_`).
- Se um anúncio do documento novo cair enquanto o Dart ainda descarta os eventos (`_switching`, no `_onEvent`), a vaga nunca é mostrada.
- Pela ordem dos eventos, isso não deveria acontecer. O teste de invariante pega se acontecer.

## Como trabalhar (vale para todas as fases)

- **BDD e TDD como na etapa 1:** um cenário (Dado / Quando / Então) vira um teste com o nome do cenário, em português. O teste falha primeiro, pelo motivo certo, e você anota a mensagem. Só então vem o código.
- **Aqui o vermelho é o diagnóstico.** Anote, para cada cenário, se falhou e qual hipótese ele confirma ou derruba.
  - **Não conserte uma hipótese que nenhum teste mostrou.** Um conserto "por via das dúvidas" é proibido, pela regra da memória e pela clareza.
  - Se nenhum cenário falhar, **pare e avise o Francisco**, com os resultados: falta um passo de reprodução que só ele sabe.
- **Ao fim de cada fase:** `flutter analyze`, `./test.sh` verde e o entregável conferido.
- **Regras do CLAUDE.md, sem exceção:**
  - nunca `xdotool`, nunca captura de tela: os pixels se conferem pelo `pqk_debug_*` e pelo `lok_script`;
  - o motor só pela thread do kit;
  - depois de mudar o `quill_kit_api.h`, rode o `ffigen`;
  - testes em cópias dos documentos;
  - commit só quando o Francisco pedir.
- **O `./test.sh --integracao` abre uma janela.** Peça o aval do Francisco uma vez, no começo da Fase 3, e avise antes de cada rodada.

## Fase 0 · A linha de base

**Entregável:** a tabela "Antes" de "Resultados" preenchida.

1. `git status` limpo.
2. `flutter analyze` e `./test.sh`: anote quantos testes passam.
3. `tool/bench.sh` três vezes: anote a mediana do RSS.
4. Leia o D-054 (as abas), o D-069 (o dicionário), o D-074 (o papel escuro) e o D-029 (a sonda) no `docs/DECISOES.md`.

## Fase 1 · Os instrumentos: ver o que o motor pintou e o que o Dart mostra

Sem isso, nenhum teste diz a verdade. O `pqk_debug_tiles_luma` que existe é uma média de todas as vagas: algumas palavras mal mexem nela, e ela não diz se o Dart mostra a vaga.

### O desenho

**A regra pura em C++,** em `core/tile_ink.{h,cc}` (novo):

```cpp
// Quantos pixels opacos de [rgba] (n pixels) ficam a mais de [tolerance] da
// cor do papel [paper] (0xRRGGBB): a "tinta" de um ladrilho, no papel claro
// ou no escuro.
int64_t countInk(const uint8_t* rgba, int n, uint32_t paper, int tolerance);
```

**A API C de depuração,** ao lado do `pqk_debug_tiles_luma`, no `quill_kit_api.h`. Ela só lê e não guarda nada:

```c
// Para os testes (C1): uma linha por vaga pintada, "vaga,coluna,linha,escalaMilli,tinta",
// com a tinta contada contra [paper]. O Dart devolve com pqk_free_string.
PQK_EXPORT char* pqk_debug_tiles(uint32_t paper, int32_t tolerance);
```

**O Dart:**

- `QuillKit.debugTiles(int paper, {int tolerance = 48})` devolve `List<DebugTile>`, com `slot`, a `TileKey` e a `ink`.
- O parser é puro (`parseDebugTiles`), em `lok_payloads`.
- O `FakeQuillKit` devolve uma lista configurável.

**O ajudante de teste,** em `integration_test/support/screen_invariant.dart` (novo):

- `expectScreenShowsEngine(DocumentController doc, QuillKit kit, {required int paper})`.
- Para cada vaga do motor com tinta e com o ladrilho dentro da área visível, o `doc.tiles` tem a mesma vaga com a **mesma** `TileKey`.
- A mensagem de falha diz quais vagas faltam, com os ladrilhos.
- `int inkOnScreen(...)` devolve a soma da tinta das vagas que o Dart mostra.

**O `lok_script` ganha passos,** para reproduzir as abas sem o app:

- `activate <id>`, que troca o ativo;
- `closedoc <id>`, que fecha um documento pelo número;
- o OPENED já imprime o id: confira.

### Cenários e testes

| Cenário | Onde |
|---|---|
| A tabela do `countInk`: um ladrilho todo papel dá 0; 10 pixels pretos dão 10; os transparentes não contam; papel escuro com tinta clara | `linux/test/tile_ink_test.cc` (novo), registrado no `native/CMakeLists.txt` |
| `parseDebugTiles`: o vazio, uma linha, várias, uma linha estragada sai | `test/unit/lok_payloads_test.dart` |
| O ajudante acusa quando o Dart não tem uma vaga com tinta, e passa quando tem (com o `FakeQuillKit`) | `test/unit/screen_invariant_test.dart` |

**Entregável:** os testes verdes, os bindings gerados e os passos novos do `lok_script` documentados no cabeçalho dele.

## Fase 2 · A reprodução no motor sozinho (`lok_script`)

Esta fase separa o motor do app. Se o defeito aparece aqui, ele é do nativo (H1); se não, é do Dart (H2 a H4).

Grave cada roteiro em `packages/psito_quill_kit/linux/tools/roteiros/c1-<nome>.txt` (novo). Eles servem de registro e de repetição. Rode com a `color ffffff 8` (o papel claro) antes e depois do `type`, e anote as contagens.

| Roteiro | Passos | Esperado (sem o defeito) |
|---|---|---|
| `c1-um` | `open -`, `view`, `type Olá mundo`, `wait 500` | o branco diminui (o controle, que já funciona) |
| `c1-substitui` | `open -` (A), `view`, `open -` (B), `view`, `closedoc <A>`, `type ...`, `wait` | o branco diminui em B |
| `c1-fundo` | abre A e B, `activate <A>`, `view`, `closedoc <B>`, `type ...` | o branco diminui em A |
| `c1-troca` | abre A e B, `activate <A>`, `view`, `activate <B>`, `view`, `type ...` | o branco diminui em B |
| `c1-escuro` | `invert` ligado, `uno .uno:ChangeTheme` com o `PsitoQuillClaro`, abre A e B, digita em B, conta contra a cor do papel escuro do tema | a tinta aparece em B |
| `c1-tema-fundo` | abre A e B, troca o tema em B, `activate <A>`, `view`, conta | o papel de A é o esquema novo (a H3) |

**Para o `c1-escuro` e o `c1-tema-fundo`,** use uma **cópia** do perfil do Quill (`~/.config/psito-quill/lo-profile`), como fez a sondagem do AJUSTES-USO. O `lok_script` aceita o perfil? Se não aceitar, anote e deixe esses dois para a integração.

**Entregável:** a tabela de "Resultados" com cada roteiro, as contagens e a hipótese que ele confirma ou derruba.

## Fase 3 · A reprodução no app (integração, o teste que fica)

Um grupo novo em `integration_test/engine_test.dart`, ou um arquivo `integration_test/blank_document_test.dart`, se o `engine_test` já estiver longo. Use as cópias dos documentos e o `Workspace` como os passos que já existem.

Em cada cenário:

1. Espere o `doc.tiles` não vazio e a tela assentar (`until`, como nos outros passos).
2. Guarde o `inkOnScreen`.
3. Digite com o `doc.insertText`.
4. Espere a contagem de palavras.
5. Espere até 2 s pela tinta.
6. Confira **as duas coisas**: o `expectScreenShowsEngine` e a tinta na tela maior que antes.

| Cenário (Dado / Quando / Então) | Hipótese |
|---|---|
| Dada a tela inicial com o dicionário pré-carregado (`preloadSpelling`, como o app faz), quando "Novo" e digito, então o texto aparece | controle, D-069 |
| Dado um documento novo intocado na tela, quando "Novo" de novo (a substituição) e digito, então o texto aparece | H1 |
| Dado um documento aberto e modificado, quando "Novo" e digito, então o texto aparece | H2 |
| Dadas duas abas, quando fecho a de fundo e digito na da tela, então o texto aparece | H1 |
| Dadas duas abas, quando vou e volto (A → B → A, sem esperar) e digito, então o texto aparece | H2 e H4 |
| Dadas nove abas (o limite), quando volto à primeira (reaberta) e digito, então o texto aparece | H1 e H2 |
| Dado o tema escuro (`setPaperScheme` com a inversão, como o `_applyPaper`), quando "Novo" e digito, então o texto aparece, contado contra o papel escuro do tema | H3 |
| Dadas duas abas no tema claro, quando troco para o escuro e volto à de fundo, então o papel dela é o escuro, e o texto digitado aparece | H3 |

As nove abas do limite podem ser documentos novos vazios. Meça o tempo: se o cenário passar de ~30 s, fale com o Francisco antes de deixá-lo na suíte.

**Entregável:** os cenários escritos e rodados. A tabela "Resultados" diz quais ficaram vermelhos, e cada vermelho aponta uma hipótese.

## Fase 4 · Os consertos, só os que um teste mostrou

Cada conserto entra **com** o cenário que estava vermelho, e o cenário fica verde. Os desenhos abaixo são para as hipóteses previstas. Uma causa diferente pede um desenho seu, explicado na decisão.

**Se a H1 (`c1-substitui`, `c1-fundo` ou os cenários de fechar uma aba falharem):**

- No `LokEngine::destroyDoc`: depois de destruir um documento que **não** era o ativo, chame o `focusView()`, como faz o `convert`.
- Comente o porquê em uma linha: o destroy troca a vista corrente do LibreOffice.
- Confira também o `shutdown` e o `preloadSpelling` (o `spellDoc_` destruído no `open`).
- **Teste:** os roteiros e os cenários ficam verdes. Escreva também uma emenda ao D-054.

**Se a H2 (a tela só aparece depois de rolar):**

- O contrato fica explícito num lugar só. Todo `DocumentOpened` e `DocumentActivated` da aba da tela faz o `DocumentController` pedir à vista que mande a área visível de novo, por um contador que a `DocumentView` ouve, como o `tabRevision`.
- Hoje, isso depende de dois caminhos separados na `DocumentView` (`_onDoc`).
- Não mude o nativo para lembrar a área: o D-054 decidiu que ela é do Dart.
- **Teste de widget** com o `FakeQuillKit`: depois de um `DocumentActivated` sem mudar o tamanho, o kit recebe um `setViewport`.

**Se a H3 (o papel na aba de fundo):**

- O papel aplicado passa a ser lembrado por aba (`DocTab.paper`, só o objeto `EnginePaper` que já existe).
- No `DocumentActivated`, se o papel da aba não é o do tema atual, aplica-se (`setPaperScheme` e `repaintAll`, como no D-074).
- O `_syncPaper` do `app.dart` passa a ser chamado também nessa troca, não só na passagem para `open`.
- Fica uma regra só: "a aba da tela tem o papel do tema", num método só, no lugar de três pontos com a mesma conta. Hoje esses três pontos são o `_syncPaper`, o `_onSettings` e o `_applyPaper`.
- **Teste de widget:** o kit falso recebe o `ChangeTheme` na troca de aba depois de mudar o tema, e não o recebe numa troca sem mudança de tema (sem trabalho à toa).

**Se a H4 (uma vaga anunciada e perdida):**

- O `_switching` passa a descartar só os eventos de **antes** da confirmação, que é o que ele diz.
- Confira se algum caminho manda um `TILE` antes do `OPENED` ou do `ACTIVATED`, pelo log do `lok_script` (sem filtro).
- O conserto possível é reanunciar as vagas no nativo depois do `ACTIVATED`: um `repaintAll` não basta, porque ele não limpa o `announced_`.
- Escreva primeiro um teste unitário do `DocumentController` com a ordem que falhou.

**O conserto de reserva do AJUSTES-USO** (fechar a aba substituída só depois do primeiro ladrilho do novo) só entra se a H1 se confirmar e o `focusView` não bastar.

**Entregável:** todos os cenários das Fases 2 e 3 verdes. Para cada conserto: o diff, o cenário que ele resolveu e uma linha no `DECISOES.md`.

## Fase 5 · Fechar: memória, documentos e revisão cética

1. **Memória:** `tool/bench.sh` três vezes, mediana na tabela "Depois". Os instrumentos são só de depuração (nada em uso), e os consertos previstos não guardam nada. Crescer mais de ~5 MB pede o `tool/mapas.py` e uma explicação.
2. **Os documentos:**
   - **`docs/DECISOES.md`:**
     - uma emenda ao D-054 (H1 ou H2), e ao D-074 (H3), conforme o que se confirmou;
     - o teste de invariante da tela registrado como a regra de "pixels na integração".
   - **`docs/AJUSTES-USO.md`:** o C1 marcado como resolvido, com a causa achada de verdade.
   - **`CLAUDE.md`:**
     - uma linha no item dos ladrilhos sobre o `pqk_debug_tiles` e o invariante da tela;
     - se a H1 se confirmou, uma frase no item do motor: "fechar um documento de fundo troca a vista corrente; o `destroyDoc` volta à do ativo".
3. **A revisão cética** (abaixo).
4. **Pare antes do commit.** Mensagem proposta: `fix: texto digitado não aparece no documento novo`. O corpo, em português, diz a causa confirmada e termina com o `Co-Authored-By`.

## A revisão cética (lista para o revisor)

Desconfie de cada linha. Para cada item, diga "conferido" com a prova ou abra uma pendência.

**O diagnóstico:**

- [ ] Cada conserto tem um cenário que estava **vermelho antes**, com a mensagem anotada? Existe algum conserto sem teste? Se existe, ele sai.
- [ ] A causa escrita no DECISOES é a que os testes mostraram, ou a que o plano previa? Elas batem?
- [ ] O teste de invariante falharia se o Dart deixasse de mostrar **uma** vaga? Prove: comente uma linha do `TilePlaced` e veja ficar vermelho. Depois desfaça.
- [ ] A tinta antes e depois foi medida na **mesma** área visível? (Uma rolagem no meio muda a contagem.)

**O nativo:**

- [ ] O `pqk_debug_tiles` trava a `slot.mutex` como o `pqk_debug_tiles_luma`? E libera a string em todos os caminhos?
- [ ] O `focusView()` depois do destroy roda na thread do kit? Ele é seguro com `doc_ == nullptr`, isto é, quando não sobra documento?
- [ ] Algum outro destroy de documento esquece a vista (o `convert` com erro, o `shutdown`, o `spellDoc_`)?

**O Dart:**

- [ ] A H2: o pedido novo de área visível não vira um `setViewport` a cada evento? Conte as chamadas no kit falso numa troca de aba: devem ser 1 ou 2.
- [ ] A H3: o `ChangeTheme` não é mandado numa troca de aba sem mudança de tema?
- [ ] Nenhum `notifyListeners` novo por ladrilho ou por evento de documento (regra da memória)?

**Gerais:**

- [ ] Os roteiros do `lok_script` estão no repositório e rodam de novo?
- [ ] O `flutter analyze` está limpo, o `./test.sh` verde, a integração verde, e o RSS dentro de ~5 MB da base?

## Arquivos que mudam

| Arquivo | O que muda |
|---|---|
| `packages/psito_quill_kit/linux/core/tile_ink.{h,cc}` (novo), `linux/test/tile_ink_test.cc` (novo), `linux/native/CMakeLists.txt` | a contagem da tinta |
| `packages/psito_quill_kit/linux/include/psito_quill_kit/quill_kit_api.h`, `linux/psito_quill_kit_plugin.cc`, `lib/psito_quill_kit.dart`, `lib/src/quill_kit_bindings.g.dart` | o `pqk_debug_tiles` |
| `packages/psito_quill_kit/linux/tools/lok_script.cc`, `linux/tools/roteiros/c1-*.txt` (novo) | o `activate`, o `closedoc` e os roteiros |
| `lib/src/kit/quill_kit.dart`, `lok/lok_quill_kit.dart`, `fake/fake_quill_kit.dart`, `lok/lok_payloads.dart` (onde estiverem os parsers) | o `debugTiles` e o `DebugTile` |
| `integration_test/support/screen_invariant.dart` (novo), `integration_test/engine_test.dart` ou `blank_document_test.dart` (novo) | o invariante e os cenários |
| Conforme o que os testes mostrarem: `linux/core/lok_engine.cc` (H1), `lib/src/document/document_controller.dart` e `lib/src/ui/organisms/document_view.dart` (H2), `lib/src/app.dart` e `DocTab` (H3) | os consertos |
| `docs/DECISOES.md`, `docs/AJUSTES-USO.md`, `CLAUDE.md` | os registros |

## Resultados (o executor preenche)

| | Antes | Depois |
|---|---|---|
| Testes (unidade + widget + nativo) | 706 Dart + 42 nativos, verdes | 720 Dart + 47 nativos, verdes |
| Integração | (não rodada na base; o `blank_document_test` novo: 8 cenários verdes, 2 rodadas seguidas) | `blank_document_test`, 9 cenários verdes; `engine_test` verde (rodado sozinho: na suíte, o `flutter test` não lançou o segundo app, "Error waiting for a debug connection"); `fechar-test` verde |
| RSS do bench, mediana de 3 | 453,3 MB (`app_rss_30p_mb`: 457,4 / 453,1 / 453,3; pico 476,3) | 456,6 MB (456,6 / 455,9 / 458,2; pico 476,7). O USS do pico subiu de ~292 para ~375 com o RSS igual: na base, um outro Quill do Francisco dividia as bibliotecas do LibreOffice. Lado a lado (`ab.py 526ea38`): anônima +1,7 com o capítulo, +5,4 depois de rolar, −2,7 depois de digitar |

| Roteiro ou cenário | Vermelho? (mensagem) | Hipótese | Verde depois de |
|---|---|---|---|
| `c1-um` | não: tinta 1174 → 2960 (`type`) → 3877 (12 teclas) | controle | — |
| `c1-substitui` | não: 1174 → 2960 → 3877, depois de fechar o A de fundo | H1 derrubada no motor | — |
| `c1-fundo` | não: 1174 → 2960 → 3877 | H1 derrubada no motor | — |
| `c1-troca` | não: 1174 → 2960 → 3877 | H2 e H4 derrubadas no motor | — |
| `c1-escuro` | não: contra o papel escuro, 1148 → 2793 (cópia do perfil do Quill) | H3 derrubada no motor | — |
| `c1-tema-fundo` | **sim, no que ele esperava:** o papel da A ficou branco depois do `PsitoQuillEscuro` na B (contra `1e2025`: 892 785; contra `ffffff`: 1174). O `ChangeTheme` vale por documento, não para o programa (o D-054 supunha o contrário). Mas o texto aparece: 1174 → 2924 | premissa da H3 confirmada; o C1 não | — |
| Integração: tela inicial | não (2,5 s) | controle | — |
| Integração: substituição | não (3,9 s) | H1 derrubada | — |
| Integração: com outra aba | não (1,9 s) | H2 derrubada | — |
| Integração: fechar a de fundo | não (4,7 s) | H1 derrubada | — |
| Integração: A → B → A | não (2,7 s) | H2 e H4 derrubadas | — |
| Integração: nove abas | não (11,9 s) | H1 e H2 derrubadas | — |
| Integração: tema escuro | não (2,5 s) | H3 derrubada | — |
| Integração: tema trocado, aba de fundo | não (5,5 s); o papel da A é o escuro (a inversão é global, e claro e escuro usam o mesmo esquema) | H3 derrubada | — |
| `c1-colar` (o passo do Francisco: copiar de um capítulo, colar numa aba nova) | **sim:** com o `.uno:Paste`, `ModifiedStatus=true` e a tinta parada em 1174 (o capítulo tem 25 936) | nenhuma das quatro: a área de transferência do LOK é de cada documento | `LokEngine::pasteFrom`: 25 926, as mesmas 143 palavras e estilos |
| Integração: copiar de um capítulo e colar numa aba nova | **sim:** "esperou demais: o texto colado na contagem (palavras 0 de 143; modificado true)" | a mesma | `pasteRoute` + `pasteFrom`: verde |
| Unidade: colar numa aba nova / com a origem fechada (`tabs_test`), `paste_route_test` | **sim:** "Expected: [1], Actual: []"; "Expected: ['um trecho'], Actual: []"; a regra dava `engine` | a mesma | verdes |

**Vermelhos que eram do teste, não do app** (corrigidos no teste):

- o "fechar a de fundo" travou no `closeAll`: a `EditorPage`, ao montar, põe a janela de pergunta no `onUnsaved`, que esperava um clique;
- o "tema escuro" falhou no `closeAll` depois das nove abas: a vizinha da aba fechada estava reabrindo (o limite), e o `DocumentController.closeTab` ignora uma aba em `_pendingOpens`. No app, um Ctrl+W durante a reabertura também é ignorado (fora do C1);
- o "tema trocado" falhou às vezes na contagem: o "A" da preparação grudava na primeira palavra digitada.

**A causa confirmada:** não é a tela, e não é nenhuma das quatro hipóteses. O texto era colado, de um capítulo numa aba nova. O colar do Quill usava o `.uno:Paste`, e a área de transferência do LibreOfficeKit é de cada documento: na aba nova, nada entrava, e o motor marcava o documento como modificado. O conserto passa a área da aba de origem para a da tela antes de colar (D-097).

**A revisão cética, item por item:**

- *Cada conserto tem um cenário vermelho antes?* Conferido. Há um conserto só (o colar entre abas), e três vermelhos anotados: o `c1-colar` (a tinta parada em 1174), a integração ("palavras 0 de 143; modificado true") e as unidades (`Expected: [1], Actual: []`; a regra dava `engine`). O `pqk_debug_tiles` e os passos do `lok_script` são instrumentos, não consertos. Nenhum conserto das H1 a H4 entrou.
- *A causa no DECISOES é a dos testes?* Conferido: o D-097 diz que os testes derrubaram as quatro hipóteses, e a causa escrita é a do `c1-colar`. A previsão do plano (a tela) está lá só como o que se supunha.
- *O invariante falharia sem uma vaga?* Conferido, com uma mutação mais fina que comentar a linha. Comentar a linha inteira do `TilePlaced` esvazia a tela, e o teste cairia antes, na espera pelos ladrilhos, sem passar pelo invariante. Com `if (slot % 7 == 3) return;` no `TilePlaced`, ficaram vermelhos os cenários com texto na vaga 3: "o motor pintou 1 vaga(s) com tinta que a tela não mostra: vaga 3: TileKey(0, 1, 1.0x), tinta 7041; o Dart tem nada". Desfeito (`grep MUTAÇÃO` dá 0). Os de documento em branco passaram, porque a vaga 3 ali é papel, e a tinta digitada estava em outra vaga, mostrada.
- *A tinta antes e depois na mesma área?* Nos cenários de digitar, conferido pelo `expect(doc.scrollPosition, scroll)`. No do colar, não era: o cursor ia ao fim do texto colado, e a vista rolava. **Corrigido:** o cenário dá Ctrl+Home e espera a mesma rolagem antes de contar.
- *O `pqk_debug_tiles` trava a `slot.mutex` e libera a string?* Trava, como o `pqk_debug_tiles_luma`, e devolve sempre um `strdup`, que o Dart solta com o `pqk_free_string` (e trata o `nullptr`). **Pendência:** o `assigned`, o `dirty` e a `key` da vaga são escritos pela thread do kit sem essa mutex (o `luma` tem o mesmo). Com o motor pintando no meio da leitura, uma linha pode sair com um ladrilho trocado; os testes leem depois de assentar a tela.
- *O `focusView()` depois do destroy?* Não entrou: a H1 não se confirmou (`c1-substitui`, `c1-fundo` e os cenários de fechar a de fundo e de nove abas, verdes). O `pasteFrom` roda na thread do kit, volta à vista do ativo depois do `getClipboard` e não faz nada com `doc_ == nullptr`.
- *Outro destroy esquece a vista?* Não mudado, e nenhum teste mostrou efeito.
- *A H2 (setViewport a cada evento) e a H3 (ChangeTheme a cada troca)?* Não se aplicam: nenhum conserto delas entrou.
- *Algum `notifyListeners` novo?* Nenhum: o colar só ganhou o `_copiedFrom` e a regra.
- *Os roteiros estão no repositório e rodam de novo?* Sim, em `linux/tools/roteiros/c1-*.txt`. O `c1-colar` pede trocar `CAPITULO` pelo caminho de uma cópia (o cabeçalho diz como); os do papel pedem uma cópia do perfil em `<pasta>/perfil-lo`.
- *Analyze, testes, integração e memória?* `flutter analyze` limpo; `./test.sh` verde; integração verde (o `engine_test`, sozinho); a memória dentro dos ~5 MB, salvo o "depois de rolar" (+5,4 de anônima), explicado acima.

**Pendências da revisão cética** (todas atacadas depois, no D-098):

- ~~**Se o `getClipboard` falhar**, o `pasteFrom` cai no `.uno:Paste`, que não cola nada.~~ Pior que isso: o `getClipboard` volta vazio em toda vista que existia quando algum documento fechou (o `c1-fechar`), o que no app acontece logo. **Resolvido:** o colar passa pelas macros `Copiar` e `Colar` (`getTransferable`/`insertTransferable`), sem a área do LOK.
- ~~**Colar de uma aba que saiu do motor** cola só o texto.~~ **Resolvido** pelo mesmo caminho: a seleção guardada vale com a origem fechada.
- ~~**O papel de uma aba de fundo** entre temas de esquemas diferentes.~~ **Resolvido:** o controlador manda o papel a cada aba que abre ou volta para a tela (`DocTab.paperScheme`).
- ~~**O Ctrl+W numa aba que está reabrindo** é ignorado.~~ **Resolvido:** o `closeTab` espera abrir e fecha.
- ~~**A suíte de integração** não lançou o segundo app (o `engine_test`).~~ **Resolvido:** repetia sempre; é a ferramenta do Flutter com vários arquivos de desktop numa invocação só. O `test.sh` roda um por vez.
- ~~**O livro de verdade.**~~ **Resolvido:** um cenário abre um `.psitobook`.
- ~~**O `pqk_debug_tiles` lê a vaga sem trava.**~~ **Resolvido:** a leitura roda na thread do kit (`TaskQueue::runSync`).
