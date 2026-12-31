# Arquitetura

O plano completo está no `PLANO.md`. Este documento descreve o que existe no código e os padrões usados.

## As camadas

```
Flutter (Dart)
  pages       EditorPage
  templates   EditorTemplate (abas de documentos, faixa ou menus 97, aviso, trilhos, painéis, régua,
              corpo, status, o véu de ocupado), UiZoom (o tamanho da interface)
  organisms   DocumentView (a página e o DocumentSemantics), Ribbon, ClassicMenuBar, ClassicToolbars,
              Inspector (Formatar), NavRail, OutlinePanel, StylesPanel, FindPanel, CommandPalette
              (a busca única), FontPicker, Ruler, DocTabStrip, ZenView, BusyScope, menu de contexto,
              diálogos (estilos, tabela, "salvar?", compilar, referências, parágrafo, marca d'água,
              atalho, modelos), CommentsPanel, ChangesPanel, ReadingView, FilePanel (os
              bastidores), StartScreen, RecentList, PreferencesView, StatusBar
  molecules   CommandButton, CommandMenu, CommandCheck, AdaptiveRibbon, RibbonGroup, StyleCard,
              SidePanel, PanelAction, InspectorSection, MeasureField, ColorMenuButton, InfoBanner
  atoms       WButton, WToggle, WTextButton, WBigButton, WDropdown, WTextField, WSegmented, WSwitch,
              WCheckbox, WSlider, WChip, WColorSwatch, WLabel, WSeparator
              ← só leem QuillTokens
  ─────────────────────────────────────────────
  fluxos      Workspace (novo, abrir, salvar, recentes, abas, sair)
  estado      DocumentController (com as abas, a Estrutura, a busca, o ocupado e a acessibilidade),
              CommandRegistry, Settings, RecentFiles, PluginHost
  portas      QuillKit ← LokQuillKit (FFI) | FakeQuillKit (testes)
              FileDialogs, TextClipboard, AppWindow, e o LockInspector (a trava)
                      │
          dart:ffi + NativeCallable.listener
                      │
packages/psito_quill_kit (C++)
  quill_kit_api.h      a API C (pqk_*), assíncrona
  plugin.cc            texturas (FlPixelBufferTexture) e o registro
  core/                sem GTK nem Flutter:
    task_queue         a thread do kit ("pqk-kit")
    lok_engine         o LibreOfficeKit atrás da fila
    tile_cache         vagas de ladrilho, LRU, memória fixa
    lua_sandbox        um lua_State com teto e limite de instruções (só no processo dos plugins)
    plugin_confine     as travas do processo de um plugin (D-121)
    plugin_wire        as mensagens dele com o Quill
    plugin_api.h       a API psito.*, em Lua, por cima de um pedido só (D-122)
    lua_json, json_scan  os valores entre o Lua e o Quill
  plugin/main.cc       o executável psito-quill-plugin
```

## As threads

| Thread | Quem | Faz |
|---|---|---|
| UI / plataforma | Flutter | Widgets e entrada. Só chama `pqk_*`, que põem uma tarefa na fila e voltam na hora |
| `pqk-kit` | `TaskQueue` | É a única que chama o LOK: abrir, teclas, `paintTile`, salvar |
| LibreOffice | o LOK | Roda o laço principal dele e chama os nossos callbacks (o de cada documento e o do escritório, com o progresso, D-066). O callback só repassa o evento e põe trabalho na fila |
| raster | Flutter | Chama o `copy_pixels` das texturas e copia a vaga sob o mutex dela |

## O caminho de uma tecla

1. O `DocumentView` recebe a tecla. Se for atalho do `CommandRegistry` (como `Ctrl+N`), roda o comando. Se não, o `routeKey` decide:
   - setas, Enter, Backspace: o `vclKeyFor` traduz para o VCL, e o `DocumentController.postKey` manda ao kit. O Tab, o Shift+Tab e o Backspace no x da primeira linha passam antes pelo `indentRouteFor` (D-102): vão à macro do recuo, que confere o começo do parágrafo; no meio do texto, a tecla vai direto;
   - texto: a tecla segue para o IME do sistema, que devolve o texto (já composto, como o `á`) pelo `TextInputClient`. O `DocumentController.insertText` manda como `LOK_EXT_TEXTINPUT` + `END`;
   - Ctrl+letra que não é atalho: engolida.
2. O `pqk_post_key` (ou o `pqk_ext_text_input`) põe a tecla na fila do kit, e a thread do kit a entrega ao LOK.
3. O LibreOffice manda o `LOK_CALLBACK_INVALIDATE_TILES` com o retângulo que mudou.
4. A fila marca sujas só as vagas tocadas e redesenha as visíveis, 4 por passada.
5. Para cada vaga redesenhada, o kit chama `mark_texture_frame_available`, e o Flutter mostra os pixels novos no próximo quadro. Nada passa pelo Dart.

Enquanto o ladrilho novo não chega, o velho continua na tela, sem quadro em branco.

## Os padrões

| Padrão | Onde | Por quê |
|---|---|---|
| Ports & Adapters | `QuillKit` com o `LokQuillKit` e o `FakeQuillKit`; `FileDialogs` (também `pickImage`), `SystemClipboard` (o `KitSystemClipboard`, com o plugin dono da área, D-099), `AppWindow` | A UI e quase todos os testes rodam sem o LibreOffice nem o GTK, e o motor pode ir para outro processo sem mudar a UI |
| Facade | `Workspace` | Os fluxos de arquivo (trava, recentes, "salvar?", salvar como) num lugar só; os comandos e a UI só chamam ele |
| Active Object | `TaskQueue` + `LokEngine` | O LOK não é thread-safe, e a UI nunca espera o motor |
| Command | `CommandRegistry` (`Command`: id, rótulo, ícone, atalhos por jogo, `isActive`, `canRun`; os atalhos escolhidos vão por cima do jogo, no `overrides`, D-093) | Uma fonte só para a faixa, os atalhos, os menus 97 (`editorMenus`), a paleta (Ctrl+K), o painel Formatar e, depois, os plugins |
| Command com receptor | `EditorViewActions` (`commands_view.dart`), implementado pela `EditorPage` | Os comandos que abrem uma tela (localizar, paleta, estilos, inserir imagem) só pedem; quem mostra é a página, e os testes trocam o receptor |
| Observer | Callbacks do LOK → `Stream<KitEvent>` tipado → `DocumentController` (`ChangeNotifier`) | O estado dos botões (negrito ligado) vem do motor, não é adivinhado |
| Flyweight + LRU | `TileCache`: vagas fixas, cada uma uma textura | A memória dos ladrilhos é fixa, seja qual for o documento |
| Strategy | `ComponentStyle` (moderno ou bisel) nos átomos | O mesmo átomo vira moderno ou Clássico 97 |
| Strategy por função | `RecentFiles.normalize(entryFor)`, com o `recentEntryFor` do livro (D-071, A3) | Os recentes não sabem de livros; a regra de trocar o capítulo pelo livro vem de fora |
| Strategy por função | `pasteActionFor` (D-099): o conteúdo da área e o pedido (com ou sem formatação) dão a ação | A regra do colar é pura e testada célula por célula; o controlador só despacha |
| Proxy de proteção | `PluginBroker` (D-122) | O plugin só chega ao Quill por ele: a permissão, o tamanho e o estado do documento, a cada pedido |
| Proxy de proteção | `AiBroker` (D-155) | A IA só chega ao livro por ele: a licença é por livro, conferida antes e depois de cada espera |
| Command com desfazer, Unidade de Trabalho | `planBook` e `StructureApply` (D-165) | Uma reorganização proposta é um plano puro, que se confere e se mostra antes; aplicada, entra inteira ou não entra, e volta |
| Unidade de Trabalho | `ChapterSwap` (D-157) | Trocar o arquivo de um capítulo sem a pessoa pedir (o telefone, as sugestões da IA): pausa, aba salva, instantâneo e troca atômica num lugar só |
| Decorator | `KitFileDialogs` por cima do `SystemFileDialogs` (D-096) | O "Salvar como" vai pela janela do plugin, que devolve o filtro; as outras janelas seguem no `file_selector` |
| Memoização | A `EditorPage` guarda a faixa, os painéis e a barra de status pela `stateRevision` e pela `statusRevision` (D-037) | A cada tecla, só a vista e o rodapé se refazem |
| Flyweight de arquivo | As cópias temporárias (D-044): a Estrutura, os estilos e a busca leem uma cópia FODT num isolate | O texto do livro não fica na memória do app |
| Atomic design + tokens | `lib/src/ui/` (atoms → molecules → organisms → templates → pages) e `QuillTokens` | Nenhuma cor literal fora de `tokens/themes/` (o `tokens_test` confere) |
| Decorator | `WListRow` (molécula): envolve o conteúdo de uma linha de painel | O clique, o clique direito, o Enter, o foco, o hover, o escolhido e o leitor de tela num lugar só; o conteúdo é de cada painel |
| Template Method | `WDialog` (molécula): o esqueleto é fixo, cada diálogo dá o conteúdo e as ações (`WDialogAction`) | O título, o Enter, o foco inicial e os botões iguais nos 21 diálogos; a ação que apaga (`danger`) nunca é alcançada pelo Enter |
| Composite | `ThemeFamily` (`families.dart`, D-105): a família agrupa a variante clara e a escura | As preferências guardam a família e o modo; quem desenha só vê um `QuillTokens` |
| Strategy por função | `resolveTheme` (D-105): o modo (claro, escuro, sistema) escolhe o brilho | A regra do tema é pura e testada sem tela |
| Observer | O `QuillApp` ouve o brilho do sistema (`didChangePlatformBrightness`) | Seguir o sistema sem consultar nem guardar nada; o papel só vai ao motor se mudou |
| Command + moléculas comuns | `CommandRegistry` e as moléculas de `ui/molecules` (D-106): a faixa e o Clássico 97 montam os mesmos comandos e os mesmos controles | O que a faixa faz, o Clássico também faz; o `classic_parity_test` falha se um id só da faixa aparece |
| Facade do livro | `BookController` (no `Workspace.book`) | O fichário, a cortiça, as metas e os comandos mexem no livro por um lugar só, e cada mudança grava o `livro.json` de forma atômica |
| Memento | Os instantâneos (`snapshots.dart`, D-081): uma cópia do capítulo em `versoes/`, restaurável | Voltar a uma versão sem mudar o documento aberto |
| Pipeline | O compilar (`compile.dart`, D-086): cada capítulo em FODT pelo motor → um isolate junta (`fodt_join.dart`) → o motor grava o formato | Um passo de cada vez, cancelável entre eles; só o último põe o livro inteiro no motor |
| Repository de arquivos | As notas (`notes.dart`), os instantâneos (`versoes.json`) e as metas (`metas.json`), cada um lido e gravado pelo seu módulo, de forma atômica | Nada do livro fica na memória por via das dúvidas: lê-se ao abrir o painel ou a janela e solta-se ao fechar |
| Adapter (macro) | As referências (D-090), o parágrafo avançado e as propriedades (D-091), e o Layout e o Inserir (D-092): `quill_macros.dart` grava um módulo Basic no perfil do Quill, e o `DocumentController` despacha `macro:///PsitoQuill.Referencias.…` pelo `postUnoCommand` | O que a 24.2 só faz por janela (o sumário, os índices, a legenda, a referência a um título) vira uma chamada sem janela, pela API do motor; os textos vão em hexadecimal, e as macros dos documentos continuam travadas |
| Prototype | Os modelos (`templates.dart`, D-093): um `.ott` com os estilos, sem o texto; o documento novo e o capítulo novo do livro nascem de uma cópia dele, convertida pelo motor | Abrir o `.ott` direto editaria o próprio modelo; a cópia deixa o modelo intocado |
| Observer | `PanelsController` (`pages/editor/`, D-107): um `ChangeNotifier` pequeno com o painel da esquerda, o Localizar, o Arquivo e a cortiça | As regras de abrir e fechar um painel são puras e testadas sem tela; a página só o ouve e se refaz (o `setState` fica nela) |
| Extract Class | `DocumentFlows`, `LayoutFlows`, `BookFlows` e `ViewFlows` (`pages/editor/`, D-107), com o `FlowScope` (o contexto, o `mounted` e o foco, por função) | Os fluxos de diálogo saíram do `State` sem levá-lo junto: depois de um `await` quem chama confere o `mounted`, como sempre |
| Strategy por função | `fieldKeepsKey` e `isEscapePress` (`page_keys.dart`, D-107): as regras das teclas da página | O Ctrl+Z do campo de texto, o Esc do zen e da Leitura são regras puras, testadas uma por linha |
| Repository | O `livro.json` (`book.dart`, `book_io.dart`, D-111): a árvore, as batidas, os rascunhos, a referência e as fichas das notas, lidos e gravados num lugar só, de forma atômica | O resto do app pede ao `BookController`; um livro antigo lê com as listas vazias, e gravar sempre escreve a versão nova |
| Unidade de Trabalho | Promover um rascunho e mover para rascunhos (`BookController.promoteDraft`, `demoteChapter`, D-113), migrar as notas (`migrateNotes`, D-114) importar um projeto (`ProjectImporter`, D-115) e substituir no livro, por capítulo (`BookReplacer`, D-120) | Os arquivos e o `livro.json` mudam juntos: se o `livro.json` não grava, os arquivos voltam, e os criados vão para a lixeira |
| Facade | `Workspace.promoteDraft`, `demoteChapter`, `newDraft`, `newNote`, `removeNote`, `openQuillLink`, `importProject` (D-113 a D-115) | As abas fecham no motor (o `reloadTab`) antes de o arquivo mudar, e reabrem no lugar; o fichário e os comandos só chamam o `Workspace` |
| Builder | O escritor de FODT (`fodt_writer.dart`, D-114): o corpo bloco a bloco (o título, o parágrafo, a lista) e o cabeçalho com os estilos com nome declarados | O Markdown das notas e do importador vira um FODT que o motor converte; o Dart nunca escreve ODT |
| Strategy | As sugestões do importador (`importRules` em `project_import.dart`, D-115): uma regra por tipo, a primeira que casa | Uma regra nova é uma linha da lista, testada sem disco |
| Command com receptor | `PlanViewActions` (`commands_plan.dart`), implementado pelo `PlanFlows` (D-111) | Os comandos do livro planejado não entram no estado da página, que não passa de 700 linhas |
| Template Method com vagas | O `EditorTemplate` tem as vagas e o `EditorSlots` (`pages/editor/`, D-107) as preenche, uma função cada (topo, trilhos, esquerda, direita, aviso, corpo e rodapé) | O `build` da página cabe numa tela; a chave do memo (D-037) continua num lugar só, a `_memoKey` |

## Pastas

```
lib/
  main.dart                  liga o perfil, o kit e o app (ou o --bench)
  l10n/                      app_pt.arb (modelo), app_en.arb → gen/
  src/app.dart               MaterialApp, tema das preferências, "salvar?" ao sair
  src/kit/                   quill_kit.dart (a porta), lok/ (adaptador; lo_styles.dart, gerado;
                             quill_macros.dart, a biblioteca Basic do perfil, D-090), fake/
  src/book/                  book.dart (o livro.json), book_io.dart, book_controller.dart, fodt_split.dart e
                             docx_import.dart (o importador), odt_zip.dart (lê o content.xml; D-071),
                             chapter_cut.dart (dividir, D-079), book_search.dart (D-080), snapshots.dart
                             (D-081), notes.dart (D-082), goals.dart (as metas, D-083), compile.dart e
                             fodt_join.dart (o compilar, D-086), compile_models.dart e
                             compile_style.dart (os modelos, D-087)
  src/document/              document_controller.dart, doc_tab.dart (as abas), workspace.dart, fodt.dart
                             (a cópia lida), outline.dart, search.dart, format_origin.dart,
                             text_clipboard.dart, doc_colors.dart, comments.dart (as conversas, D-088),
                             references.dart (D-090), paragraph_format.dart (D-091),
                             layout_format.dart (D-092), templates.dart (os modelos .ott, D-093)
  src/files/                 lo_lock.dart (a trava), recent_files.dart, file_dialogs.dart, app_window.dart,
                             open_folder.dart (xdg-open)
  src/settings/              settings.dart (tema, atalhos, painéis, acessibilidade), config_dir.dart
  src/commands/              command_registry.dart, commands_document.dart (os do documento),
                             commands_view.dart (os que abrem tela), commands_references.dart,
                             commands_layout.dart, menus.dart, palette_search.dart
  src/plugins/               plugin_host.dart, plugin_process.dart, plugin_wire.dart (os processos, D-121);
                             plugin_manifest.dart, plugin_store.dart, plugin_broker.dart, plugin_manager.dart (D-122)
  src/ai/                    ai_channel.dart (o socket local), ai_broker.dart (quem responde), ai_service.dart (ligar, os livros
                             liberados); do outro lado, o psito-quill-mcp do packages/psito_quill_kit/linux/mcp (D-155)
  src/bench/                 bench_runner.dart (medições da Fase 0)
  src/ui/tokens/             tokens.dart, themes/ (claro, escuro, sépia, alto contraste, clássico 97)
  src/ui/style_labels.dart, theme_labels.dart   os nomes dos estilos e dos temas
  src/ui/{atoms,molecules,organisms,templates,pages}/
packages/psito_quill_book/   o livro em Dart puro (D-127): book.dart, beats.dart, goals.dart, book_io.dart,
                             odf_text.dart, chapter_text.dart (o leitor do telefone), odt_zip.dart, accents.dart,
                             paragraphs.dart e merge.dart (a junção com o telefone, D-132, D-133), overlay.dart, text_look.dart (os estilos, D-136)
packages/psito_quill_sync/   o canal com o telefone (D-129): link.dart (o QR), wire.dart (as mensagens), manifest.dart
                             (os arquivos do livro), server.dart (o computador), client.dart (o telefone),
                             packet.dart (o que o telefone mudou, D-132), fonts.dart (a permissão da fonte, D-136),
                             watch.dart (esperar uma mudança, D-137)
lib/src/sync/                o lado do computador: phone_service.dart, identity.dart (GnuTLS), avahi.dart (mDNS); quem aplica as
                             mudanças é o src/document/phone_apply.dart, com o paragraph_ops.dart
apps/bolso/                  o app Android (D-128): lib/src/library.dart (os livros e o ponto da leitura),
                             pending.dart (o que ainda não foi, D-132), phone.dart (a porta do Android), pages/;
                             MainActivity.kt, PhoneBridge.kt, SyncJob.kt (o fundo, D-134),
                             ScanActivity.kt (o QR, D-135), fonts.dart e typeset.dart (a cara do livro, D-136); tool/medir.dart
packages/psito_quill_kit/
  ffigen.yaml                bindings → lib/src/quill_kit_bindings.g.dart
  linux/include/             psito_quill_kit_plugin.h, quill_kit_api.h
  linux/core/                o núcleo C++
  linux/test/                GoogleTest
  linux/tools/lok_probe.cc   o motor medido sem UI
  linux/tools/lok_script.cc  o motor perguntado por roteiro (D-029)
  linux/native/              CMake dos testes, do probe e do script
plugins/ola/                 um plugin de exemplo, para instalar pela tela Plugins
integration_test/            com o LibreOffice real
test/{unit,widget}/          com o kit falso
test/support/harness.dart    o kit falso montado com o Workspace, janelas e área de transferência falsas
test/fixtures/               capitulo-30p.docx
tool/                        native-test.sh, bench.sh, ab.py, mapas.py, make_fixture.py; os pacotes
                             (build-deb.sh, build-rpm.sh, build-tarball.sh) e os repositórios APT e DNF
                             (build-apt-repo.sh, build-dnf-repo.sh, create-apt-key.sh)
```

## A pirâmide de testes

| Nível | Ferramenta | Comando | O quê |
|---|---|---|---|
| Unidade | `flutter test` | `./test.sh` | Leitura dos callbacks e dos estados (busca, menu de contexto, imagem, tabela, estilos, medidas), teclas → VCL e a rota delas, comandos (sem atalho repetido), perfil do LO, a trava, recentes, preferências, controlador e `Workspace` com o kit falso, tokens, contraste e cores literais |
| Nativo | GoogleTest | `tool/native-test.sh` (também no `./test.sh`) | Fila do kit, cache LRU, caixa de areia do Lua, o processo de um plugin e as travas dele |
| Widget | `flutter test` | `./test.sh` | Átomos em cada tema e estilo, a página (IME, rotas das teclas, só leitura, zoom, alças da imagem), a faixa adaptável nos quatro tamanhos de tela, os menus 97, a busca única e o painel Localizar, o painel Formatar e os trilhos, a régua, a Estrutura, as abas, o zen, a barra de status, os bastidores e a tela inicial, a aba Exibir, o ocupado, a acessibilidade (alto contraste, a interface a 200 %, o leitor de tela) |
| Integração | `integration_test` | `./test.sh --integracao` | O LibreOffice real: abrir (com o progresso), status, digitar (também pelo IME), desfazer, negrito, copiar e colar, salvar DOCX e ODT (com o ocupado) e conferir o XML, a trava, Lua; ortografia, o menu de contexto, localizar e substituir, estilo novo, recuo, tabela, imagem, página; a acessibilidade |
| Ponta a ponta | `tool/bench.sh`, `tool/fechar-test.sh` | `tool/bench.sh`; o `fechar-test` roda no `./test.sh --integracao` | Memória, latência, rolagem, papel escuro: as metas da seção 8 do plano. Fechar a janela: código 0 e a trava apagada |

**Os limites dos testes.** O `./test.sh` roda 6 processos de teste (`TEST_JOBS`), num escopo do systemd com 6 GB de limite (`TEST_MEM`) e sem swap, como no Psito OS. Se passar do limite, só os testes morrem.

## A lista de conferência do eMAG (B3)

Uma referência para olhar o desenho, não uma regra que trava o código. O que o `tokens_test` já confere está marcado.

- **Contraste:** 4,5:1 no texto e no fundo de cada tema (os pares de texto e fundo; o `tokens_test`).
- **Alvos de clique:** 24 px no mínimo (o "Botões maiores" dá 44).
- **Nada só pela cor:** o estado de uma marca (a aba modificada, a tabulação com o foco, a escolha marcada) tem também forma, ponto ou texto.
- **Teclado e leitor de tela:** todo clique tem nome e caminho pelo teclado; o tamanho da interface vai de 80 % a 200 %, também pelo Ctrl+Alt++ e Ctrl+Alt+−.
