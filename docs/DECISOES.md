# Decisões

Cada decisão nova entra aqui, com a data, o porquê e o que foi descartado. As grandes, anteriores ao código, estão no `PLANO.md` (seção 1).

## D-001 · Versões de partida (22/11/2026)

- **Flutter 3.47.4 estável e Dart 3.13.3**, as últimas estáveis no dia.
- **O LibreOffice 24.2.7 do Ubuntu 24.04**, pela `libmergedlo.so`. Não existe `libsofficeapp.so` no Ubuntu, e o `lok_init` cai na mesclada sozinho.
- **O Lua 5.4.6** e o **GoogleTest 1.14**, também do sistema.

Os pacotes de desenvolvimento são `libreofficekit-dev`, `liblua5.4-dev`, `libgtest-dev` e `libclang-18-dev` (este para o ffigen).

## D-002 · O plugin nativo é um pacote local, `packages/psito_quill_kit`

O plugin nativo é um plugin Flutter de Linux, com o C++ em `linux/` e uma casca Dart fina (`NativeQuillKit`). O app adapta essa casca à porta `QuillKit` em `lib/src/kit/lok/`.

**Por quê:**
- O plugin precisa do `FlTextureRegistrar` para as texturas, e por isso não pode ser um `plugin_ffi` puro.
- Separar o motor num pacote mantém o adaptador trocável. É o caminho para o `psito-quill-kit` em outro processo (PLANO 1.2).

**Descartado:** pôr o C++ direto no runner do app, porque misturaria o motor com a janela.

## D-003 · O ffigen gera só a nossa API C e os enums do LOK

O plano pede os bindings do `LibreOfficeKit.h` pelo ffigen. Gerar as funções do LOK para o Dart seria um convite a chamá-las da thread da UI, e o LOK não é thread-safe.

O ffigen gera:
- a API C do kit, `quill_kit_api.h` (`pqk_*`), que só põe tarefas na fila;
- os enums do `LibreOfficeKitEnums.h`: os tipos de callback, de tecla e de mouse.

O Dart nunca chama o LOK direto. A config está em YAML (`ffigen.yaml`), que o ffigen 23 já marca como obsoleto. Migrar para a API Dart do ffigen quando o YAML sair.

## D-004 · O núcleo C++ não conhece o GTK

`linux/core/` (fila, cache de ladrilhos, motor e Lua) é C++20 puro.

**Por quê:** compila também nos testes do GoogleTest e no `lok_probe`, sem o Flutter. A cola com o GTK fica num arquivo só, o `psito_quill_kit_plugin.cc`.

## D-005 · Os ladrilhos são vagas fixas, cada vaga uma textura

- A `TileCache` tem N vagas de 256×256 (Flyweight + LRU), 128 por padrão, ou 32 MB. Cada vaga é uma `FlPixelBufferTexture`.
- O Dart posiciona as texturas pela grade em twips. Rolar só move widgets.
- Um redesenho no lugar (digitação) não passa pelo Dart: o nativo marca a textura, e pronto.
- O Dart só recebe um evento quando uma vaga passa a mostrar outro ladrilho.

**Descartado:** uma textura do tamanho da tela, montada no nativo. Rolar exigiria remontar e copiar a cada quadro, e a posição da textura chegaria um quadro atrasada.

**Detalhe:** a textura copia a vaga sob o mutex para um buffer de apoio único. O raster popula uma textura por vez e sobe para a GPU logo em seguida. O LOK pinta em BGRA, e o kit converte para RGBA.

## D-006 · Desenho fatiado para as teclas passarem na frente

Cada passada de desenho pinta no máximo 4 ladrilhos e se repõe no fim da fila. Uma tecla que chega no meio de uma tela inteira para desenhar não espera a tela toda.

## D-007 · Um perfil do LibreOffice só do Quill, com os esquemas de cor dos temas

O perfil fica em `~/.config/psito-quill/lo-profile`.

**Por quê:**
- não brigar com a trava do perfil de um LibreOffice aberto pelo usuário, nem mudar as configurações dele;
- o papel escuro: a 24.2 aceita o `.uno:ChangeTheme`, mas não traz nenhum esquema escuro. O `LoProfile.ensureSchemes` registra `PsitoQuillClaro` e `PsitoQuillEscuro`, com o papel, a tinta e o fundo tirados dos tokens dos temas.

Medido: a luminância dos ladrilhos vai de 232 a 51 (FASE0-RESULTADOS).

**Esquisitices:** o comando responde `success: false` mesmo funcionando, e não invalida os ladrilhos. O app pede o `repaintAll` depois.

## D-008 · O kit limpa o buffer antes de cada `paintTile`

O LOK não pinta fora das páginas. A limpeza é para transparente, e o fundo do tema aparece atrás.

## D-009 · Fechar a janela fecha o documento antes de sair

É o `AppLifecycleListener.onExitRequested` → `DocumentController.close()`, que espera o `PQK_EVENT_CLOSED` por até 3 s.

**Por quê:** a trava `.~lock` que sobra de um processo morto faz o LibreOffice abrir o arquivo só para leitura, em silêncio, com outro perfil. Isso aconteceu nas medições.

A Fase 1 ainda precisa detectar o modo só leitura e limpar as travas velhas.

## D-010 · Na caixa de areia Lua, o limite de instruções não se engole com `pcall`

Depois do limite, o hook de contagem passa a rodar a cada instrução. Sem isso, um `pcall` em volta de um laço infinito pegava o erro, e o plugin ganhava mais 1000 instruções para sempre. Um teste pegou esse caso.

Também saem da caixa de areia:
- `collectgarbage`, que mexeria no teto;
- `string.dump`, que gera bytecode;
- o `load` de bytecode: ele é trocado por um `load` só de texto.

## D-011 · Os tokens do `quill_ui` são classes Dart por enquanto

Os temas são `const QuillTokens` em `lib/src/ui/tokens/themes/`. O tema em JSON (PLANO 5.3) fica para quando houver temas de fora (`~/.config/psito-quill/themes/`, plugins). O formato JSON vai espelhar estas classes.

O `ComponentStyle` (moderno ou bisel) já existe nos átomos. Os testes exercitam o bisel com um tema de teste, porque o Clássico 97 só entra na Fase 2.

## D-012 · O jogo de atalhos padrão é o do Word em português

`Ctrl+N` é negrito e `Ctrl+B` é salvar, como no Word em português (PLANO 5.4). O do Word em inglês já existe no `CommandRegistry` (`ShortcutScheme.wordEn`). A escolha nas configurações vem na Fase 1.

## D-013 · Textos da interface na l10n desde o início

`lib/l10n/app_pt.arb` (o modelo) e `app_en.arb`, gerados em `lib/l10n/gen/`. Nenhum texto que quem usa lê fica no código, como no Player.

## D-014 · A medição tem dois lados: o `lok_probe` e o `--bench`

- O **`lok_probe`** (C++) mede o motor sem a UI.
- O **`psito-quill --bench`** mede o app inteiro e sai sozinho.

Separar mostra o custo do Flutter (~90 MB) e o do motor. Os dois trabalham numa cópia do documento, por causa da trava (D-009). O `tool/bench.sh` roda os dois.

## D-015 · O texto entra pelo IME do sistema; as teclas de edição vão direto

O `DocumentView` é um `TextInputClient` do Flutter. Com o foco e um documento editável, a conexão com o IME (o do GTK) fica aberta.

- **O texto** vem pelo IME. É o único jeito de `´` + `a` virar `á` no ABNT2: a tecla morta não traz caractere, e quem compõe é o IME.
  - A pré-edição (o `´` sozinho) vai ao motor como `LOK_EXT_TEXTINPUT` e aparece no documento.
  - A confirmação vai como `LOK_EXT_TEXTINPUT` com o texto final, seguido de um `LOK_EXT_TEXTINPUT_END` vazio. Medido na 24.2: o `END` ignora o texto que vem com ele.
  - O valor de edição do Flutter fica sempre vazio: o que o IME manda é o texto novo.
- **Setas, Enter, Backspace, Delete, Tab e F-teclas** vão direto ao motor, como teclas do VCL, com os modificadores (Ctrl+Seta anda por palavra).
- **Ctrl+letra que não é atalho do Quill é engolida.** Sem isso, o Ctrl+U (sublinhado no LibreOffice) passaria no jogo em português, onde o Ctrl+U é Substituir. Os atalhos são só os do `CommandRegistry`.
- **O AltGr do ABNT2 conta como Alt**, mas traz caractere (AltGr+Q = `/`). Tecla com caractere vai como texto, com ou sem Alt.
- O Insert sozinho é engolido (22/12/2026): na 24.2 ele abre um diálogo que o Quill não mostra ("Confirmar modo de sobrescrever"), e o Quill não tem o modo de sobrescrever.
- Durante uma composição, todas as teclas são do IME (o Backspace apaga a pré-edição, não o documento).

O `routeKey` (`vcl_keys.dart`) decide a rota, e é testado sem o motor.

**Descartado:** mandar cada `KeyEvent` como caractere (o que a Fase 0 fazia). Não compõe acentos.

## D-016 · Copiar e colar: o motor guarda a formatação, o sistema recebe o texto

- **Copiar** manda `.uno:Copy` (a área do motor, com a formatação) e pede a seleção como texto simples (`getTextSelection`), que vai para a área de transferência do sistema.
- **Colar:** se o sistema ainda tem o que o Quill copiou, cola o do motor (`.uno:Paste`, com a formatação). Se não, cola o texto que veio de fora (`paste` com `text/plain`).
- **Recortar** pede o texto antes do `.uno:Cut`. A fila do motor garante a ordem.

A área do sistema é uma porta (`TextClipboard`). Os testes usam uma na memória, e a integração também: não toca na área de transferência do usuário.

**Fica para depois:** colar HTML de outro app com a formatação. A API de clipboard do Flutter só dá texto simples.

## D-017 · A trava do LibreOffice: a velha do próprio Quill some, a dos outros vira só leitura

Antes de abrir, o `LockInspector` lê o `.~lock.<arquivo>#`, cujo formato é `nome,usuário,máquina,data,perfil;`.

- **Trava do nosso perfil, nesta máquina:** é velha, e é apagada. O perfil do LibreOffice só aceita um processo de cada vez (um segundo LOK com o mesmo perfil morre com "User installation could not be completed"), e esse processo somos nós. A conferência só roda com o motor já ligado.
- **Qualquer outra trava** (um LibreOffice aberto, outro computador numa pasta em rede): abre só para leitura, com um aviso que diz quem está com o arquivo. Medido: o LibreOffice também recusa as teclas nesse caso.
  - O app também não edita (o `DocumentController.canEdit`). Só deixa andar e copiar.
  - "Salvar uma cópia…" salva com outro nome e reabre a cópia, editável.

**Descartado:** "Abrir mesmo assim" (apagar a trava dos outros). Dois programas escrevendo o mesmo arquivo perdem trabalho. O Francisco confirmou: fica só leitura, mais simples e mais seguro.

## D-018 · O `Workspace` junta os fluxos de arquivo (Facade)

Novo, abrir, salvar, salvar como, os recentes, "salvar as alterações?" e sair moram num lugar só: `lib/src/document/workspace.dart`. Os comandos e a UI só chamam o `Workspace`.

Ele depende de portas, e por isso tudo roda nos testes sem GTK nem LibreOffice:
- `FileDialogs`: o app usa o `file_selector`, que abre o seletor do GTK;
- `TextClipboard`;
- `AppWindow`: o título da janela, que o Flutter no Linux não muda. O plugin nativo ganhou o `pqk_set_window_title`, que passa pelo laço do GTK.

A pergunta "salvar as alterações?" é um callback que a página põe no `Workspace`. Sem ninguém para perguntar, ele cancela: nunca descarta em silêncio.

## D-019 · Salvar com `TakeOwnership`

O `saveAs` do LOK, sem opções, exporta uma cópia, e o documento continua apontando para o arquivo antigo. Com `TakeOwnership`, o documento passa a ser o arquivo novo, mesmo em outro formato. Assim, "Salvar como ODT" e depois Ctrl+B salvam no ODT. A integração confere isso.

O "modificado" vem do motor (`.uno:ModifiedStatus`), não é adivinhado no Dart.

## D-020 · Ladrilhos: só a largura do documento, e vagas pelo tamanho da tela

- **A área pedida ao motor é só o documento.** Até a Fase 0, ela tinha a largura da janela, e o motor pintava ladrilhos vazios dos lados da página. O `PageGeometry.visibleTwips` agora corta nas bordas do documento.
- **O número de vagas sai do maior monitor:** as colunas da tela, mais uma, vezes as linhas, mais três (`tileSlotsFor`), entre 48 e 256. Numa tela de 1920×1080 são 72 vagas (18 MB) em vez de 128 (32 MB), e a tela ainda fica coberta com zoom de 300 %.

Medido: uns 20 MB a menos com o capítulo aberto (FASE1-RESULTADOS).

## D-021 · O `trimMemory` do LibreOffice não ajuda: fica fora do app

Medido com o alvo 2000 (acima de 1000 o LibreOffice limpa os caches da VCL e chama o `malloc_trim`): o RSS não mudou. O método fica na porta, e o bench continua medindo. Um "aparar quando ocioso" só entra se uma versão do LibreOffice mudar isso.

## D-022 · Estilos rápidos por uma lista fixa, com os nomes do LibreOffice

O `getCommandValues(".uno:StyleFamilies")` volta vazio na 24.2. A galeria usa uma lista fixa: Padrão, Corpo de texto, Título do livro, Subtítulo, Título 1 a 3 e Citação.
- Aplica pelo nome interno do LibreOffice (`Heading 1`), que vale em ODT e em DOCX.
- O rótulo vem da l10n do app.
- O campo mostra o nome que o motor manda no estado (`.uno:StyleApply`), já no idioma do LibreOffice.

**O idioma do LibreOffice é o pt-BR** (`Language=pt-BR` ao abrir), também para os documentos novos (a ortografia). Os textos de status do motor ("Página 3 de 30") só servem pelos números. A frase final é da l10n do app (`parsePageStatus`, `parseWordCount`).

As fontes vêm do motor (`.uno:CharFontName`), uma vez por sessão.

## D-023 · A faixa da Fase 1: Arquivo e Início, e o acesso rápido

- **As abas:** Arquivo e Início. As outras entram com o que elas fazem.
- **O acesso rápido**, ao lado das abas: Salvar, Desfazer e Refazer, como no Word.
- **A aba Início:**
  - área de transferência (Colar, Recortar, Copiar);
  - o estilo de parágrafo;
  - a fonte (nome, tamanho, negrito, itálico, sublinhado, tachado);
  - o parágrafo (os quatro alinhamentos, marcadores, numeração).
  - A cor da fonte fica para o inspetor Formatar (Fase 2).
- **O painel Arquivo** é como o "backstage" do Word: Novo, Abrir, Salvar, Salvar como, os recentes e as preferências (tema e jogo de atalhos). O Esc volta.
- **Clicar na faixa não tira o foco do documento.** Os botões só ganham foco pelo Tab. Depois de um comando ou de fechar uma lista, o foco volta à página.

As preferências ficam em `~/.config/psito-quill/preferencias.json`, e os recentes (10) em `recentes.json`.

## D-024 · Os atalhos do Word, nos dois jogos

| Comando | Word em português | Word em inglês |
|---|---|---|
| Negrito, itálico, sublinhado | Ctrl+N, Ctrl+I, Ctrl+S | Ctrl+B, Ctrl+I, Ctrl+U |
| Salvar, Salvar como | Ctrl+B, F12 | Ctrl+S, F12 |
| Novo, Abrir | Ctrl+O, Ctrl+A | Ctrl+N, Ctrl+O |
| Desfazer, Refazer | Ctrl+Z, Ctrl+R | Ctrl+Z, Ctrl+Y |
| Selecionar tudo | Ctrl+T | Ctrl+A |
| Esquerda, centro, direita, justificar | Ctrl+Q, Ctrl+E, Ctrl+G, Ctrl+J | Ctrl+L, Ctrl+E, Ctrl+R, Ctrl+J |
| Recortar, copiar, colar | Ctrl+X, Ctrl+C, Ctrl+V | os mesmos |
| Título 1 a 3, corpo de texto | Ctrl+Alt+1 a 3, Ctrl+Alt+0 | os mesmos |
| Zoom | Ctrl+=, Ctrl+−, Ctrl+0, Ctrl+roda | os mesmos |

Um teste confere que nenhum jogo tem atalho repetido. O Ctrl+L (Localizar) e o Ctrl+U (Substituir) do jogo em português ficam livres para a Fase 2.

## D-025 · Metas de memória revistas; as de rapidez ficam

O Francisco aprovou rever as metas de memória para algo razoável, "sem perder o ethos de um app rápido e responsivo".

- **Memória (RSS, mediana de 3 ou mais execuções):** ≤ 340 MB vazio, ≤ 380 MB com o capítulo, ≤ 400 MB com o livro. O piso medido é o Flutter com o Impeller (uns 126 MB) mais o Writer vazio (uns 210 MB).
- **Ficam como estavam:** tecla → ladrilho ≤ 16 ms no p95, rolar a 60 fps, abrir o capítulo em ≤ 400 ms, e não crescer mais de 30 MB em 4 horas. A rapidez é a razão do Quill existir, e a meta de abrir continua aberta (515 ms).

A tabela está no PLANO, seção 8. O Skia contra o Impeller e o perfil enxuto do LibreOffice continuam como ideias, se a memória voltar a apertar.

## D-026 · O Windows fica para depois da Fase 6

Resposta à pergunta 2 da seção 12 do PLANO. Até lá, o Quill pode usar o que for só do Linux (GTK, `/proc`, o LOK do sistema), sempre atrás das portas.

## D-027 · O app sai com `_exit`, sem os destrutores estáticos

Fechar a janela derrubava o app com `SIGSEGV` (e um núcleo de ~20 MB) depois que o `main` terminava. Os destrutores estáticos do LibreOfficeKit (`LocaleDataWrapper`) rodavam no `exit()` com o motor ainda carregado. Na Fase 0 já havia um `SIGABRT` igual.

Agora o `linux/runner/main.cc` chama `fflush` e `_exit(status)` depois do `g_application_run`. Nessa hora, o documento já foi fechado no motor pelo `Workspace.requestExit`: a trava foi apagada e não há nada a gravar.

**Descartado:** chamar o `destroy` do LOK antes de sair. Na Fase 0 ele às vezes demorava, e um LOK destruído não religa no mesmo processo.

O `tool/fechar-test.sh` (no `./test.sh --integracao`) abre o app de verdade, fecha a janela pelo `wmctrl` e confere o código 0 e a trava apagada. Com o runner antigo, ele falha (código 139).

## D-028 · Cliques como no Word, e um zoom que não pula

**Cliques.** Medido na 24.2: no Writer, 2 cliques selecionam a palavra, 3 a frase e 4 o parágrafo. No Word, o clique triplo é o parágrafo. O Quill segue o Word:
- o clique triplo vai ao motor como 4 (parágrafo);
- o Ctrl+clique vai como 3 (frase), como no Word.

A série de cliques aceita até 500 ms entre um e outro (o GTK usa 400 ms) e 6 px de folga. A lógica fica no `ClickCounter`, testada sem a tela.

**Zoom.** Três coisas faziam a página pular:
- **A rolagem não acompanhava a escala.** Agora o ponto do documento sob a âncora fica no lugar. A âncora é o ponteiro, no Ctrl+roda, ou o centro da tela, nos botões e atalhos (`PageGeometry.scrollFor`).
- **Os ladrilhos sumiam até os novos chegarem.** Os da escala anterior ficam por baixo, esticados (`DocumentController.staleTiles`), como o plano pedia na seção 4. Eles saem quando a vaga é reusada.
- **Não havia rolagem horizontal.** Com zoom alto, a página fica mais larga que a janela. Agora a vista rola nas duas direções, e a área pedida ao motor acompanha.

## D-029 · O `lok_script`, uma sonda do motor por roteiro

A Fase 2 dependia de dezenas de comandos `.uno:` cujos argumentos e estados a 24.2 não documenta direito. Cada um foi medido antes de virar código, com o `lok_script` (`packages/psito_quill_kit/linux/tools/`). Ele lê um roteiro de passos (`open`, `uno`, `values`, `type`, `key`, `click`, `gsel`, `sel`, `save`, `wait`) e imprime os callbacks e os estados, com um filtro opcional.

**Por quê:** subir o app inteiro para cada pergunta custa um minuto e não mostra os callbacks crus. O `lok_probe` (Fase 0) mede, e o `lok_script` pergunta.

**O que ele mostrou na 24.2:**
- Muitos comandos respondem `success: false` e funcionam: `StyleNewByExample`, `InsertTable`, os da página, `Color`. O Quill não confia no `success` e confere pelo estado.
- O `.uno:StyleDelete` não faz nada.
- Recuos: `.uno:LeftRightParaMargin` com `LRSpace.LeftMargin`, `RightMargin` e `FirstLineIndent` (1/100 mm). Entrelinha: `.uno:LineSpacing` com `LineSpacing.Mode=0` e `LineSpacing.Height` (%).
- O `.uno:ULSpacing` com valores não funciona. Só o `ParaspaceIncrease` e o `ParaspaceDecrease`, por isso o espaço entre parágrafos anda em degraus (D-032).
- Página: `.uno:AttributePageSize` (largura e altura em 1/100 mm), `.uno:AttributePage` com `Landscape`, `.uno:PageLRMargin` e `.uno:PageULMargin`.
- Imagem: o callback 6 dá o retângulo e as alças. Um `setGraphicSelection` que começa numa alça redimensiona (mantendo a proporção). Um que começa dentro da imagem a move.
- Tabela: o callback 44 dá `{ }` fora e um JSON dentro.

## D-030 · Estilos: o estado vem traduzido, a lista vem com os nomes de programa

O estado do `.uno:StyleApply` traz o nome da interface em português ("Título 1", "Estilo de parágrafo Padrão"). O `getCommandValues(.uno:StyleApply)` dá os nomes de programa (126 de parágrafo e 27 de caractere). O Quill guarda o nome de programa e mapeia o estado de volta pela tabela gerada `lo_styles.dart` (`styleIdFromState`). Um estilo criado pelo usuário tem o mesmo nome nos dois.

- **A galeria** (na faixa Início) mostra os estilos de livro (`bookStyles`) e os do usuário, não os 126.
- **Criar a partir da seleção** é o `StyleNewByExample`; **atualizar**, o `StyleUpdateByExample`.
- **Apagar estilo fica de fora:** o `StyleDelete` não funciona na 24.2. A prévia do estilo desenhada pelo motor também fica para depois.

## D-031 · Localizar e substituir: a contagem vem antes

O `.uno:ExecuteSearch` (0 próxima, 1 todas, 2 substituir, 3 substituir todas; `AlgorithmType2=2` é expressão regular, `TransliterateFlags=256` ignora maiúsculas) responde pelo callback 15 com os retângulos, ou pelo 12 quando não acha. O "substituir todas" não diz quantas trocou. O Quill pede "achar todas" antes, guarda a contagem e depois manda o "substituir todas". A barra diz "3 substituídas".

A barra fica em cima da página, sem janela por cima do texto. Os atalhos são os do Word: Ctrl+L e Ctrl+U em português, Ctrl+F e Ctrl+H em inglês.

## D-032 · O espaço entre parágrafos anda em degraus

Como o `.uno:ULSpacing` com valores não funciona na 24.2 (D-029), o painel Formatar oferece "mais espaço" e "menos espaço" (os degraus do LibreOffice), e mostra os valores lidos do estado. Recuos e entrelinha aceitam números. Os estados do `ULSpacing` e do `LeftRightParaMargin` vêm em JSON, em polegadas com vírgula decimal. O `parseMeasures` converte para cm.

## D-033 · Ortografia: a lista de idiomas e um mistério no teste de integração

- **Sem a variável `LOK_ALLOWLIST_LANGUAGES`, o LOK desliga os idiomas** ("No language allowlisted"). O `LokEngine::init` a define (sem sobrescrever) com pt-BR, pt-PT, en-US, en-GB, es, fr, de e it.
- **As sugestões vêm pelo menu de contexto do motor.** O clique direito vai como mouse com o botão 4. O callback 23 traz o menu em JSON, com `.uno:SpellCheckApplySuggestion`, `SpellCheckIgnore` e `SpellCheckIgnoreAll`. O Quill desenha esse menu com os próprios widgets (`engine_context_menu.dart`), e cada item roda o comando do motor.
- **Depois de um "substituir todas", as marcas de ortografia somem** até a próxima tecla. É do motor.
- **O mistério:** no `lok_script`, o clique direito numa palavra errada traz as sugestões. Dentro do `integration_test` (o processo do Flutter), com a mesma sequência de chamadas, o mesmo perfil, a mesma variável, o mesmo `setlocale`, o pt-BR na lista do `LanguageStatus` e o `SpellOnline` ligado, o menu vem sem sugestões. Foram descartados: o plugin `svp`, ligar e desligar o `SpellOnline`, esperar sem bombear eventos e o tamanho da vista. O teste de integração prova o resto do caminho (o idioma ligado, o menu chega à tela e o Esc fecha). **Falta conferir à mão no app de verdade.**

## D-034 · O tema Clássico 97

O terceiro tema embutido, com a barra de menus completa e as barras Padrão e Formatação no lugar da faixa. A fonte é a Liberation Sans (vem com o LibreOffice e tem as métricas da Arial), e os controles têm bisel (o `WControlSurface` escolhe o desenho pela estratégia do tema). Os menus saem de `editorMenus` (`lib/src/commands/menus.dart`), só com ids do `CommandRegistry`, e a paleta (Ctrl+K) usa os mesmos menus para mostrar de onde vem cada comando. O papel do motor tem o esquema próprio `PsitoQuillClassico`, registrado no perfil como os outros (D-007).

- **Emenda (Etapa 9, D-105):** o Clássico 97 é uma família com o claro de sempre e um escuro novo (cinza-carvão #2D2D2D, bisel, destaque azul-marinho). O destaque dos menus no bisel usa o `primaryContainer`: no 97 claro passou do cinza #D4D0C8 ao azul claro #A6CAF0. O Clássico passou a fazer tudo o que a faixa faz (D-106).

## D-035 · O painel Formatar, o menu de contexto e as alças da imagem

- **O painel Formatar** fica à direita e muda com a seleção: imagem, tabela, caractere, parágrafo e página. F10 mostra e esconde, e a escolha fica nas preferências (`painelFormatar`, ligado por padrão). "Revelar formatação" (Shift+F1, como no Word) põe em cima o que vale no cursor, lido dos estados do motor, como no WordPerfect.
- **As abas de contexto** (Tabela, Imagem) aparecem na faixa só quando o cursor está numa tabela ou há uma imagem selecionada, como no Word.
- **As alças da imagem são do Flutter**, como o cursor e a seleção. Arrastar mostra uma prévia e, ao soltar, manda o `setGraphicSelection` de início e fim. O motor redesenha uma vez só.
- **Menu de contexto:** o do motor (D-033), desenhado pelo Quill.
- **Não conferido:** o Ctrl+Shift+8 (marcas de formatação) no teclado ABNT2, e se o Ctrl+Espaço (limpar formatação) briga com a troca de idioma do sistema.

## D-036 · Deitar a página troca a largura e a altura

Na 24.2, o `.uno:AttributePage` com `Landscape` só muda a marca (`print-orientation`), e a página continua em pé. Trocar só o tamanho também não basta, porque a marca fica "retrato". O Quill faz como o painel lateral do LibreOffice: manda o tamanho trocado e depois a marca. O teste de integração pegou isso, conferindo o XML salvo.

O motor não diz o tamanho da página: o `getCommandValues` do `AttributePageSize` vem vazio. O `DocumentController.pageSizeMm100` tira do tamanho do documento. No LOK, o Writer põe 284 twips em volta e entre as páginas (medido com o `lok_script`), e o número de páginas vem do `StatePageNumber`. Vale para documentos com um tamanho de página só. Os twips arredondam: 14800 (1/100 mm) volta como 14801 e fica nisso, e o ODT grava "14.801cm".

## D-037 · A faixa e o painel só se refazem quando os estados mudam

A primeira medição da Fase 2 rolou a 54 fps, com 5 quadros acima de 16 ms. Sem o painel Formatar, voltava a 58,7. Cada evento do motor (até um ladrilho novo ao rolar) chamava o `notifyListeners`, e a página refazia a faixa e o painel inteiros.

Agora o `DocumentController.stateRevision` sobe a cada mudança, menos as que são só da vista: ladrilho, cursor e seleção. A `EditorPage` memoiza a faixa (ou os menus 97) e o painel pela chave: a revisão, o jogo de atalhos, o tema aplicado (o dos tokens, não o das preferências, que muda um quadro antes), a aba, o painel Arquivo, o "Revelar" e a barra de localizar. Com a chave igual, devolve o mesmo widget, e o Flutter não o refaz. A barra de status e a página continuam se refazendo a cada evento (são leves).

**O ganho** (mediana de 3): rolar a 59,7 fps com 0 quadros lentos; tecla → ladrilho p95 de 13,6 para 9,3 ms; abrir de 479 para 356 ms. Um teste de unidade confere que o cursor não sobe a revisão.

## D-038 · Para onde foram os 46 MB da Fase 2

Medido com o `tool/mapas.py` (o `smaps` do app amostrado a cada 0,5 s e somado por tipo de mapeamento), comparando com a build da Fase 1 no mesmo dia e na mesma máquina, numa cópia do commit `1413dbb` (`git worktree`). Os números absolutos mudam de um dia para outro: a Fase 1 deu 383 MB de RSS com o capítulo nesse dia, não os 364 da medição antiga. **Só vale comparar duas builds medidas lado a lado.**

O RSS engana. As páginas de código das bibliotecas (o `libmergedlo.so`, por exemplo) contam no RSS, mas são do arquivo, e o kernel as devolve quando falta memória. Quase nada mudou nelas. O que cresceu foi a **memória anônima** (heap, malloc), com o capítulo aberto: de 186 MB para 232 MB (+46 MB, ±1 MB entre execuções). A divisão:

| Causa | MB | Como foi medido |
|---|---|---|
| O dicionário pt-BR do Hunspell | ~35 | Sem ortografia: 197 MB. O Hunspell sozinho, carregando o `pt_BR.dic` (4,4 MB em disco), pega 36 MB; o en-US, 7 MB |
| O serviço de idiomas, sem dicionário | ~3 | Com a lista de idiomas vazia em vez de um idioma falso |
| O painel Formatar | ~3,5 | Com o painel escondido |
| O resto (código novo, o heap do Dart) | ~4 | |

**Descartados, medidos:**
- `MALLOC_ARENA_MAX=2`: dentro do ruído.
- Só o pt-BR na lista (sem o en-US): dentro do ruído. O LibreOffice só carrega o dicionário do idioma que aparece no texto.
- O tcmalloc (`LD_PRELOAD`): economiza 7,6 MB no Hunspell sozinho, mas o app inteiro fica com 5 MB a mais.

**O que sobra para decidir:** a ortografia em português custa uns 35 MB, e é o preço do Hunspell. Não há ajuste que o reduza. O painel Formatar entra no redesenho mostrando uma seção de cada vez.

## D-039 · A ortografia começa ligada

Resposta do Francisco (23/11/2026) ao D-038: a ortografia fica ligada por padrão, e os ~35 MB do dicionário pt-BR do Hunspell são o preço aceito. As metas de memória do PLANO (seção 8) não mudam. A economia tem de vir de outro lugar: o painel Formatar com uma seção de cada vez no redesenho, e cada coisa nova medida antes e depois (CLAUDE.md).

## D-040 · A Fase 2B: a interface nova em Material 3, em etapas

O Francisco aprovou (23/11/2026) os desenhos do canvas "Psito Quill — nova interface" e o plano em 9 etapas (PLANO, seção 10). Escolhas dele:
- **Material 3 com densidade de desktop** (como o Google Docs) e os ícones Material Symbols Rounded. O Yaru e o fluent_ui foram descartados: um parece o app de configurações do GNOME, o outro é estranho no Linux e pesado.
- **A barra de título continua a do GTK.** A pesquisa Ctrl+K vai para a ponta da fileira de abas. Uma barra desenhada pelo Quill traria risco no X11 (sombra, redimensionar, arrastar) por pouco ganho.
- **A fonte da interface é a do sistema**, sem a Roboto embutida: nada a mais no pacote nem na memória.
- **A IA local fica para a Fase 5**, como plugin com permissões.

Cada etapa tem um orçamento de ~5 MB de memória anônima, medido lado a lado com a build anterior (D-038).

## D-041 · Privacidade: o perfil do motor trava o que fala para fora

Pedido do Francisco: nada de rede, de telemetria ou de log, tudo no computador. O app em Dart já não abre a rede; o risco estava no LibreOffice. O `LoProfile.ensureSettings` (antes `ensureSchemes`) grava, junto dos esquemas de cor, estas travas no `registrymodifications.xcu` (nomes conferidos no `main.xcd` da 24.2):

| Chave | Valor | Por quê |
|---|---|---|
| `Office.Common/Misc/CrashReport` | false | Sem relatório de falha enviado à TDF |
| `Office.Common/Security/Scripting/BlockUntrustedRefererLinks` | true | Um documento não busca imagens e links de fora sozinho |
| `Office.Common/Security/Scripting/DisableMacrosExecution` | true | Macro de documento não roda (poderia abrir a rede ou gravar arquivos) |
| `Office.Common/History/PickListSize` | 0 | O motor não guarda a lista de recentes dele |
| `Office.Common/History/RecentDocsThumbnail` | false | Nem as miniaturas |
| `Office.Common/Save/Document/GenerateThumbnail` | false | O arquivo salvo não leva a miniatura da primeira página |

- **Os logs da UNO** já vêm desligados (o `LogLevel` padrão é o máximo, ou seja, nada). A 24.2 do Ubuntu não tem verificação de atualizações, nem a coleta de uso.
- **Os avisos do LibreOffice** iam para o terminal. O `LokEngine::init` define `SAL_LOG=-WARN-INFO` sem sobrescrever: quem depura define a variável antes.
- **Os recentes do Quill:** a preferência "Guardar a lista de arquivos recentes" (ligada por padrão). Desligada, a lista vale só enquanto o Quill está aberto e o `recentes.json` é apagado.
- **Um teste** (`test/unit/privacy_test.dart`) confere as travas no perfil, que nada em `lib/` usa `HttpClient`, `Socket` ou parecido, e que o núcleo nativo (fora das ferramentas de medição) não abre a rede nem grava arquivo.

Ficam de fora, de propósito: a cópia de segurança do LibreOffice (`CreateBackup`), que fica no perfil, no próprio computador, e é útil num livro longo.
- **Emenda (01/12/2026, a Etapa 7 dos ajustes, B6): o "Guardar recentes" vale para tudo o que é recente.** Desligado, o `Settings` não grava no `preferencias.json` os arquivos (já era assim), as buscas e os comandos da busca única, nem as fontes recentes (que iam ao disco sempre). As listas valem só nesta sessão, e as que estavam no disco saem na próxima gravação; ao abrir com ele desligado, o que sobrou de antes não entra.

## D-042 · Os tokens do Material 3 e os átomos novos (Etapa 1 da Fase 2B)

- **Os tons ficam prontos nos arquivos de tema**, copiados do desenho (o Material Theme Builder com a semente #415F91). O `toThemeData` monta o `ColorScheme` com eles, sem o `ColorScheme.fromSeed`: o mesmo resultado, sem calcular paleta ao trocar de tema, e o Clássico 97 continua com os cinzas dele.
- **Os nomes antigos do `QuillColors` ficam** (`frame`, `accent`, `accentSoft`...), agora com o papel do M3 escrito ao lado (`frame` é o `surface`, `accentSoft` é o `secondaryContainer`). Entram os que faltavam: `onAccentSoft`, `accentContainer`, `tertiary` e o container (as abas de contexto), os cinco tons de superfície, `outline` e o container de erro. Trocar todos os nomes num commit só mexeria em 44 lugares sem mudar nada na tela; os organismos novos da Etapa 2 já usam os papéis certos.
- **O ligado é tonal:** o fundo `secondaryContainer`, o texto `onSecondaryContainer` e o ícone preenchido (o eixo FILL do Material Symbols). O realce do mouse é o `surfaceContainerHigh`; apertado, o `Highest`.
- **Densidade:** `QuillDensity.compact` (32 px, o padrão) e `.comfortable` (44 px, ícone de 24). A preferência entra na Etapa 8.
- **Ícones:** o pacote `material_symbols_icons`, estilo Rounded. Os 78 ícones do app passaram de `Icons.x_outlined` para `Symbols.x_rounded`.
- **Átomos novos:** `WSegmented`, `WSwitch`, `WSlider` (o `Slider` do Flutter, que já traz teclado e leitor de tela) e `WChip`. Cada um tem o desenho bisel do Clássico 97 pelo `ComponentStyle`.
- **O `tokens_test`** confere 4,5:1 nos pares novos e 3:1 no contorno e na cor da marca sobre a superfície (WCAG 1.4.11) nos temas modernos.

**Emenda (05/12/2026, a Etapa 8, D-104):** o `QuillFont` ganhou o `group` (o rótulo de um grupo: 13 e peso 600) e os tamanhos que estavam escritos à mão nos widgets: `ruler` (9), `badge` (10), `sample` (15), `glyph` (20) e `stylePreview` (13). O `WLabel` troca o `small` por um papel (`WLabelRole`), e o `tokens_test` recusa um tamanho de letra literal fora dos temas.

## D-043 · A casca do editor da Fase 2B (Etapa 2)

- **A fileira de abas** fica sobre o `surfaceContainer`: o Arquivo preenchido (a cor da marca), as abas Início, Inserir, Layout, **Estilos** (nova), Revisão e Exibir em pílula, as de contexto (Tabela, Imagem) no terciário. Na ponta direita: salvar, desfazer, refazer, o tema escuro, a pesquisa (abre a paleta Ctrl+K) e o **Recolher** (Ctrl+F1, guardado nas preferências). Numa janela com menos de 1100 px a pesquisa vira só o ícone, e as abas rolam em vez de estourar.
- **A faixa** é um cartão de cantos de 16 px. Os grupos têm uma ou duas linhas, o nome embaixo e a divisória à direita (`RibbonGroup.firstRow`, `secondRow`, `leading`). Início: Colar grande; Fonte com − e + (andam pela lista de tamanhos, sem comando novo), a cor da fonte e o realce em menus de amostras; Parágrafo com o menu de entrelinhas; os cartões de estilo; Localizar e Substituir em chips.
- **Os cartões de estilo** (`StyleCard`) mostram uma amostra genérica pelo tipo (título maior e em negrito, citação em itálico). As propriedades de verdade entram na Etapa 3.
- **O trilho** (`NavRail`), à esquerda: Estrutura, Localizar (abre a barra de localizar) e Estilos. Clicar no aberto fecha. A Estrutura recebe os títulos na Etapa 5; até lá, diz onde eles vão aparecer. O painel Estilos lista os de parágrafo (lista preguiçosa) e aplica ao clicar.
- **O painel Formatar** tem as seções Texto, Parágrafo e Página num `WSegmented`, mais Imagem e Tabela com a seleção. **Só a seção escolhida é construída** (o D-038 mediu ~3,5 MB para o painel inteiro).
- **A barra de status:** a mensagem, a página, as palavras, o idioma com o ícone da ortografia, o estilo atual e o zoom (−, o controle deslizante, + e a porcentagem). **Arrastar o zoom só muda o número**; o motor recebe o zoom ao soltar. O RSS virou um widget próprio (`MemoryLabel`): antes, o relógio de 2 s refazia a página inteira quando o número mudava.
- **A barra de status e o trilho também são memoizados** pela chave da faixa (D-037), que ganhou o painel da esquerda, a seção do Formatar e o Recolher.
- **O tamanho da imagem em cm** (aba Imagem, grupo Tamanho). Sondado no `lok_script`: o `.uno:Size` com valores e o `.uno:TransformWidth` não fazem nada na 24.2. O que funciona são as alças, pelo `setGraphicSelection`:
  - a do canto **sempre mantém a proporção** (pedir 3000 × 2500 twips num 6000 × 3000 deu 5001 × 2500);
  - a da direita muda só a largura, e a de baixo só a altura, com precisão de uns 5 twips.
  Por isso: com o cadeado, vai a alça do canto pela largura; sem, a da direita e, quando o retângulo novo chega, a de baixo (`DocumentController.setGraphicSizeCm`).
- **Ficam de fora, sondados:** "Original" (o `.uno:OriginalSize` não volta ao tamanho original depois de redimensionar) e "Legenda" (o `.uno:InsertCaptionDialog` só abre um diálogo, que o LOK não entrega). Voltam com a Fase 3, se houver outro caminho.

## D-044 · As prévias de estilo: a cópia temporária, e nada de prévia no texto

**A cópia temporária (sondada no `lok_script`).** O motor não diz as propriedades de um estilo nos estados. Um `saveAs` sem `TakeOwnership`, em ODT plano (`fodt`, um XML só, sem zip), grava uma cópia sem mudar o documento: o caminho continua o mesmo e o "modificado" continua ligado. No capítulo de 30 páginas a cópia tem 173 KB, com os 23 estilos (`style:style`, com `style:text-properties` e `style:paragraph-properties`) e os títulos com o nível (`text:h text:outline-level`), que a Etapa 5 usa para a Estrutura. A cópia vai para o `$XDG_RUNTIME_DIR` (memória, só do usuário), é lida num isolate e apagada na hora. O ODT plano dispensa uma biblioteca de zip.

**Sem prévia ao vivo no texto.** Aplicar e desfazer devolve o "modificado" a falso, mas **liga o Refazer**: passar o mouse num estilo trocaria o que o autor tinha para refazer (uma edição dele que ele desfez) pela prévia. A LOK não tem como limpar o Refazer. Por isso a prévia fica nos cartões e na lista de fontes, desenhada pelo Flutter, e o texto só muda ao clicar.

## D-045 · A lista de fontes na própria fonte, com filtros do fontconfig

- **A lista é do Quill** (`FontPicker`), não um menu simples: cada nome desenhado na própria fonte, a busca, os filtros Com serifa, Sem serifa e Mono, e as seções "Neste documento" (as fontes declaradas na cópia temporária, D-044), "Recentes" (as 5 últimas escolhidas, nas preferências) e "Todas". Enter na busca aplica a primeira que sobrou.
- **Preguiçosa:** um `ListView.builder` de altura fixa. Só as fontes visíveis (umas 12) são construídas e só elas carregam o arquivo da fonte. O sistema de teste tem 299 famílias.
- **Os filtros vêm do fontconfig**, numa função nativa pequena (`pqk_font_classes`, `core/font_info.cc`), uma chamada para a lista inteira quando ela chega do motor. Não passa pela thread do kit: não é o LibreOffice. A classe é a primeira família genérica que as regras do sistema acrescentam (`45-latin.conf`), e o mono vem do espaçamento da fonte de verdade. **Limite conhecido:** uma fonte que as regras não conhecem ganha "sem serifa" (o `49-sansserif.conf` faz isso). É só um filtro: ela continua em "Todas".
- **A galeria aberta** ("Gerenciar estilos…") virou cartões com as prévias, a busca, Parágrafo ou Caractere, "Do livro" e "Do LibreOffice", e o atalho de cada estilo (os títulos têm Ctrl+Alt+1 a 3).
- **"Revelar formatação" diz de onde vem cada coisa:** compara os estados do motor no cursor com as propriedades do estilo do parágrafo (a cópia): "estilo" ou "direto" ao lado de cada valor, também para o leitor de tela. "Tirar o que é direto" é o `.uno:ResetAttributes` que já existia (Limpar a formatação).

## D-046 · A régua: o callback 35, a cópia para a vertical, e nada se reconstrói ao rolar

**Sondado no `lok_script`:** o `LOK_CALLBACK_RULER_UPDATE` (35) chega sozinho ao abrir, sem pedir nada: `margin1` (o recuo esquerdo), `margin2` (a largura do texto), `leftOffset` (a margem esquerda), `pageWidth` e as tabulações, em centésimos de mm. As tabulações vêm com a chave repetida (`""`), que o `jsonDecode` juntaria numa só: o `parseRuler` lê por expressões regulares. Não vêm o recuo da primeira linha nem o direito: esses saem do estado `.uno:LeftRightParaMargin`, que o Quill já lia. Não há estado das margens de cima e de baixo (nem `.uno:PageULMargin`, nem `getCommandValues`): a régua vertical as lê do estilo de página da cópia temporária (D-044), que se refaz depois de mudar o tamanho, a orientação ou as margens da página.

**Também aprendido:** o `.uno:LeftRightParaMargin` com um argumento de nome errado abre o diálogo Parágrafo (o callback 46). Os nomes certos são os `LRSpace.*` que o `setIndents` já usa.

**Desenho e memória:**
- O `DocumentView` publica onde a página está (a borda, o topo, a escala) num `ValueNotifier<DocViewport>`, a cada rolagem e zoom. Cada régua é um `CustomPaint` com esse notifier como `repaint`: a rolagem repinta a régua, sem reconstruir widget nenhum.
- As marcas que recebem o foco (o teclado e o leitor de tela) são caixas transparentes sobre o desenho. Elas só se refazem quando a parte horizontal muda (zoom, rolagem para os lados, outro parágrafo), nunca com a rolagem vertical.
- Arrastar mexe só em notifiers locais (a marca e a linha tracejada sobre a página); o motor recebe o recuo ao soltar, já arredondado para o milímetro. Arrastar o recuo esquerdo leva a primeira linha junto, como no Word.
- Pelo teclado: Tab até a marca, as setas andam 1 mm, Shift + setas 1 cm. O leitor de tela tem o nome, o valor em cm e as ações de aumentar e diminuir.
- O duplo clique abre o painel Formatar na seção Parágrafo. Exibir › Régua liga e desliga (guardado), e a unidade (cm, mm, pol, pt) fica nas preferências (`unidadeRegua`; a tela de preferências entra na Etapa 8).

**Ficam para depois:** criar e mover tabulações pela régua (e o seletor do tipo no canto) e arrastar as margens da página pela régua. A régua mostra as tabulações, mas o comando para criá-las não foi sondado ainda.

## D-047 · Várias páginas pelo ViewLayout, e a Estrutura pela cópia

- **A disposição das páginas** fica na barra de status: Uma página, Várias páginas e Livro (pares), guardada nas preferências (`paginas`). É o `.uno:ViewLayout` (`ViewLayout.Columns`, `ViewLayout.BookMode`), sondado na Fase 2: com 3 colunas, o documento fica com 3 páginas de largura, e o `DocumentView` não precisa mudar (a área pedida ao motor continua sendo a visível).
- **Em "Várias", as colunas saem do zoom e da largura da área**: o quanto cabe de páginas (a largura da régua do motor mais o espaço de 284 twips). O cálculo roda quando o `DocViewport` muda, e o motor só recebe o comando quando o número muda.
- **O zoom mínimo caiu de 50 % para 20 %**, para caber o capítulo.
- **A régua vertical some** com mais de uma coluna (não há uma pilha só); a horizontal segue a primeira coluna.
- **A Estrutura** são os títulos da cópia temporária (D-044), com o nível. A página de cada título vem das quebras que o LibreOffice escreve no ODT (`text:soft-page-break`): o título atual é o último que começa na página do cursor ou antes. É uma aproximação: a página é a da última cópia.
- **A cópia só se refaz ao vivo com a Estrutura aberta**: uma pausa de 2 s na digitação refaz a cópia; com o painel fechado, nenhuma (ninguém paga pelo que não vê). Abrir o painel depois de editar refaz na hora.
- **Ir para um título** é a busca do texto dele, com maiúsculas: a 24.2 não tem um comando de ir para um título pela LOK. O título fica selecionado. Dois títulos com o mesmo texto levam ao próximo depois do cursor.

## D-048 · O modo zen: tela cheia do GTK, Sépia, e o foco por faixa de linhas

- **A tela cheia é a do GTK** (`gtk_window_fullscreen`, pela porta `AppWindow`). Ela é de verdade: cobre o painel do sistema, e o gerenciador de janelas devolve o tamanho de antes ao sair.
- **O Esc sai do zen** por um tratador do `HardwareKeyboard` que só existe enquanto o zen está aberto. Assim, os usos que o Esc já tinha no editor continuam iguais fora do zen.
- **O papel padrão do zen é o Sépia**, um tema novo e completo (também escolhível para a interface). O papel do zen fica nas preferências, separado do tema da interface. O modo zen em si não é guardado: o Quill sempre abre fora dele.
- **O foco escurece por faixa de linhas** (2 acima e 2 abaixo do cursor), e não pelo parágrafo. O retângulo do parágrafo viria dos callbacks de acessibilidade do motor, que custam memória e trabalho a cada tecla. Eles ficam para a Etapa 9, ligados só para quem usa leitor de tela.
- **Nada se refaz sem precisar:**
  - a barrinha de opções usa um `Timer` e um `ValueNotifier`;
  - o relógio da sessão muda uma vez por minuto e só refaz o rótulo;
  - a máquina de escrever só rola o Flutter.

## D-049 · A interface que respira: uma etapa nova antes de "ocupado"

**O retorno.** O Francisco testou a casca das Etapas 2 a 5 e achou os comandos densos, mal distribuídos no Início e difíceis de ver e de clicar. A interface não aproveitava as telas grandes (nem maximizada), e os menus eram pobres. Ele mandou capturas do OnlyOffice como referência.

**A decisão.** Uma Etapa 7 nova, "a interface que respira" (`docs/fase2b/etapa-7-espaco.md`). "Ocupado sem janelas" vira a 8 e "acessibilidade" a 9. Ela vem antes porque é o que ele sente a cada minuto de uso. Seguimos os padrões de layout do OnlyOffice e do Office, sem copiar a cara.

**O que muda:**
- **Na densidade padrão:** de 32 para 36 px, com texto de 14 px. O desenho do Claude Design pedia 32 px "como o Google Docs", mas o Docs tem poucos comandos por linha, e a nossa faixa tem muitos.
- **Na faixa:** os grupos passam a ter quatro tamanhos, do grande com nome ao recolhido num menu, escolhidos pela largura. É o que o Office faz desde 2007, e resolve ao mesmo tempo a densidade, a distribuição e as telas grandes e pequenas.
- **No menu de contexto:** passa a ser do Quill, com as sugestões do motor dentro dele. Antes era só o que o motor mandava (D-033).
- **No Arquivo:** vira bastidores na janela inteira, e as Preferências nascem ali.

**O que não muda:** os comandos continuam saindo do `CommandRegistry` (o Clássico 97 continua com os mesmos), e só a seção visível é construída.

## D-050 · Uma busca só: o texto e os comandos no mesmo campo

**O retorno.** O Francisco achou confuso ter "Pesquisar comandos" e "Localizar" lado a lado, com a mesma lupa. Escolheu uma busca só.

**Como ficou:**
- **Um campo,** na ponta direita da fileira de abas: "Pesquisar no texto e nos comandos". O Ctrl+L, o Ctrl+F, o Ctrl+K e o botão Localizar da faixa abrem esse campo.
- **Duas seções nos resultados:**
  - "No documento": as ocorrências, com o trecho em volta (o achado em negrito) e a página, e a contagem;
  - "Comandos": como a antiga paleta.
- **O último item** é "Localizar e substituir, com opções…". Ele abre o painel com a palavra digitada. O painel continua no Ctrl+H/Ctrl+U e no trilho, que agora se chama "Localizar e substituir".

**De onde vêm as ocorrências:**
- **A cópia temporária** (D-044) é feita na primeira busca no texto e apagada quando a busca fecha. A busca é modal, e o documento não muda enquanto ela está aberta, então uma cópia basta.
- **A cada pausa de 250 ms** na digitação, a cópia é lida num isolate: o texto do livro nunca fica na memória do app, e só as primeiras 50 ocorrências voltam.
- **A página** sai das quebras que o LibreOffice escreve na cópia (`text:soft-page-break`). Ela foi conferida no capítulo de 30 páginas: 29 quebras.

**Ir a uma ocorrência** é uma busca por expressão regular com o contexto: `(?<=antes)achado(?=depois)`. O lookbehind e o lookahead do ICU foram sondados no `lok_script` (24.2). A busca seleciona só a ocorrência pedida, mesmo com outras iguais antes dela, e dá a volta do fim para o começo sozinha. A integração confere o salto a uma ocorrência da página 5 ou mais.
- **Emenda (30/11/2026, a Etapa 5 dos ajustes, M4): a seleção semeia a busca.** O Ctrl+U, o Ctrl+H, o Ctrl+F e o Ctrl+L abrem na hora e pedem a seleção ao motor (`DocumentController.selectedText`, o `requestTextSelection`, que ninguém pedia desde o D-099). A resposta entra no campo, selecionada, só se o campo ainda está como abriu: a seleção que chega depois de a pessoa digitar não apaga o que ela digitou.
  - **A regra é uma função pura** (`findSeedFrom`, em `search.dart`): uma linha só, até 200 caracteres, sem as pontas em branco. Uma seleção de parágrafos (`\n`, `\r` ou U+2029), longa ou vazia não semeia, e o campo fica com a última busca, como antes.
  - **Sem seleção, nada vai ao motor.** Os pedidos esperam numa fila (`Queue<Completer>`, o molde do `_copyWaiters`), e o motor responde na ordem. Depois de 1 s sem resposta, quem pediu recebe null, mas continua na fila até a resposta dele chegar, para ela não ir à pergunta seguinte.
  - **Com o painel já aberto,** o Ctrl+U com uma seleção troca o campo; sem seleção, só devolve o foco. O "Com opções" da busca única também troca o campo do painel aberto (antes, o texto se perdia).
  - O `TextSelectionContent` só serve a essa fila: o copiar e o colar continuam pela área do sistema (D-099).
- **Emenda (01/12/2026, a Etapa 7, B6): os recentes na busca.** Com o campo vazio, a busca única mostra "Buscas recentes" (até 8), "Comandos recentes" (até 8) e o "Limpar os recentes", e depois os comandos de sempre. Só o que a pessoa escolhe entra: uma ocorrência, o "Com opções" ou um comando, nunca cada tecla (o `Settings` não grava a cada letra: testado). Uma busca recente (`UseSearch`) volta ao campo e busca, sem fechar a janela. As regras são puras (`palette_recents.dart`: `pushRecent`, `recentCommands`); um comando que sumiu ou que não pode rodar agora não aparece. Memória: 16 textos curtos.

## D-051 · Abas de documentos, leves: só o ativo (e os não salvos) no motor

**O pedido.** O Francisco quer abrir documentos em abas.

**As opções que ele viu:**
- **Abas completas:** todos os documentos carregados no motor. Seria ~50 MB por capítulo de 30 páginas (o bench: 180 MB vazio, 230 MB com o capítulo), e 10 capítulos passariam de 500 MB.
- **Abas leves:** só o documento ativo carregado.
- **Esperar o Fichário** da Fase 3.

**A escolha: abas leves.**
- **O que fica guardado:** uma aba inativa é só o caminho e a posição (o cursor, a rolagem e o zoom). Trocar de aba reabre o documento, o que leva ~0,3 s num capítulo (o `abrir_ms` do bench).
- **Documento não salvo:** fica carregado até ser salvo ou fechado, porque descartar alterações ao trocar de aba seria inaceitável. Para isso, o kit passa a aceitar mais de um documento. A sonda vem antes: dois documentos no mesmo processo LOK na 24.2, e quanto custa o segundo.
- **Na Fase 3,** os capítulos abertos do Fichário usam as mesmas abas.

## D-052 · A página e as palavras não refazem a faixa; o "+9,4 MB depois de digitar" era ruído

**A investigação.** A medida dos passos 1 a 3 da Etapa 7 deu +9,4 MB de memória anônima depois de digitar. O `tool/mapas.py` e o `tool/ab.py` passaram a separar também a etapa "depois de rolar" e a mostrar os grupos de mapeamento em cada etapa com o capítulo. Com o mesmo código, três A/B de 3 rodadas deram, depois de digitar, +9,4, −1,2 e +5,6 MB. A diferença está toda no grupo `anon`, onde o Dart guarda o heap dele: o número depende de quando o coletor rodou perto da amostra. O `heap` (malloc) fica estável em +2 MB, e o RSS a mais é quase todo de arquivo (fontes +2,6 MB, libmergedlo +3 MB), que o kernel devolve.

**O desperdício que apareceu no caminho.** A página atual e a contagem de palavras chegam como estados do motor. Elas mudam a cada página na rolagem e a cada tecla, e cada uma subia a `stateRevision`, refazendo a faixa, o painel Formatar e o trilho. Só a barra de status e a Estrutura as leem.

**A decisão:**
- **`.uno:StatePageNumber` e `.uno:StateWordCount`** (os `statusOnlyStates` do `DocumentController`) sobem só a nova `statusRevision`. Qualquer outra mudança sobe as duas.
- **A barra de status e o painel da esquerda** são memoizados pela chave com a `statusRevision`. A faixa, o trilho e o painel Formatar continuam na `stateRevision`.
- **Na hora de medir** uma etapa, o que conta é o grupo `heap` e a tendência de mais de uma rodada do A/B. Uma variação do `anon` de ±5 MB entre rodadas, sozinha, é o coletor do Dart.

**O resultado** (A/B de 3 rodadas contra a Fase 2, com a correção): anônima +3,3 MB com o capítulo, +1,0 depois de rolar e +5,6 depois de digitar; rolar a 59,5 fps, tecla → ladrilho p95 9,4 ms, abrir 277 ms. O teste: `fase2_controller_test` ("a página e as palavras sobem só a revisão da barra de status").

## D-053 · A sonda das abas: dois documentos no mesmo motor funcionam, e o segundo custa ~4 MB

O `lok_two_docs` (D-051, passo 9 da Etapa 7) abriu dois capítulos de 30 páginas no mesmo processo do LibreOffice 24.2. A entrada, os callbacks, os ladrilhos e o salvar de cada um ficaram separados, sem `setView`. O segundo capítulo custou +3,9 MB de memória anônima; fechar e reabrir levou ~90 ms e não deixou memória para trás depois da terceira vez. Os números estão no `docs/fase2b/etapa-7-espaco.md`.

**Consequência:** o kit pode guardar vários documentos (um `LibreOfficeKitDocument` por aba, todos na thread `pqk-kit`). A suposição do D-051 (~50 MB por capítulo) estava errada; ela era o custo do Writer subir. A escolha entre manter as abas carregadas ou reabrir ao trocar volta para o Francisco.

## D-054 · Abas de documentos: todas carregadas no motor, com um limite

**A escolha.** Com a sonda (D-053), o Francisco trocou as abas leves do D-051 por abas todas carregadas: a troca é na hora, e cada documento guarda o próprio desfazer.

**Como fica no kit:**
- O motor guarda vários `LibreOfficeKitDocument`, cada um com um número, e só um ativo. Todas as chamadas (teclas, comandos, salvar, ladrilhos) vão ao ativo.
- O callback de cada documento sabe o número dele. O que chega de um documento que não é o ativo é descartado na thread do kit: ele não recebe entrada, então não tem nada a dizer.
- `pqk_open` abre mais um documento e o ativa, sem fechar os outros. `pqk_activate(id)` troca o ativo: limpa as vagas de ladrilho e repinta. `pqk_close_document(id)` fecha um só.
- O `PQK_EVENT_OPENED` e o novo `PQK_EVENT_ACTIVATED` levam o número e o tamanho, e o `PQK_EVENT_CLOSED` leva o número.

**Como fica no Dart:**
- O `DocumentController` continua um só, a fachada do documento ativo, para a interface não precisar trocar de ouvinte. O estado de cada documento (os estados do motor, o cursor, a estrutura, o zoom, a posição da rolagem) fica num `DocTab`.
- Os eventos do motor vão para o `DocTab` que o motor tem ativo. A interface mostra o da aba escolhida, que passa a ser o do motor quando chega o `DocumentActivated`. Assim, um evento atrasado do documento anterior não cai no novo.

**Os fluxos:**
- Novo, Abrir e os recentes abrem numa aba nova. Um documento novo, vazio e sem alterações dá lugar ao que se abre. Um arquivo que já está aberto só ganha o foco.
- Fechar a aba pergunta se há alterações, como fechar o documento. Sair pergunta por aba, cada uma com o foco.

**O limite:** 8 abas carregadas. Passou disso, a aba salva usada há mais tempo é fechada no motor e guarda só o caminho, o zoom e a rolagem. Ao voltar, ela reabre (~0,3 s). Uma aba com alterações nunca é fechada assim. 8 capítulos de texto custam uns 30 MB no motor.

**A fileira de abas** fica acima da faixa e aparece só com 2 abas ou mais, para não gastar altura com um documento só. Os atalhos: Ctrl+Tab e Ctrl+Shift+Tab trocam, Ctrl+W fecha, e o clique do meio também fecha.

**O que ficou de fora ou não foi conferido:**
- **O Ctrl+Tab é das abas.** Numa tabela, ele não insere mais uma tabulação (o Writer usa o Ctrl+Tab para isso). Se fizer falta, a tabulação na tabela pode ir para outro atalho.
- **O papel nas abas fora da tela:** o `.uno:ChangeTheme` vai ao documento da tela. Ao voltar a outra aba, o motor repinta tudo, e na 24.2 o esquema de cores parece ser do programa inteiro, mas isso não foi conferido com duas abas e uma troca de tema no meio.
  - **Emenda (D-097, sondado no `c1-tema-fundo`):** o esquema **não** é do programa inteiro: vale só para o documento em que o `ChangeTheme` foi aplicado, e a aba de fundo continua com o papel antigo. Entre o Claro e o Escuro não aparece, porque os dois pedem o mesmo esquema (`PsitoQuillClaro`, D-074) e a inversão é do motor inteiro. Entre temas de esquemas diferentes (o Sépia e o Claro, por exemplo), a aba de fundo ficava com o papel do tema anterior (o `_syncPaper` só aplicava ao abrir). **Consertado no D-098:** o `DocumentController` lembra o esquema escolhido e o de cada aba (`DocTab.paperScheme`), e manda o `ChangeTheme` quando a aba abre ou volta para a tela, só se o dela for outro.
- **Colar entre abas** (D-097): a área de transferência do LOK é de cada documento; o colar de outra aba passa pelo `pasteFrom`.
- **O motor, ao abrir,** entrega o `OPENED` antes de qualquer callback do documento novo: os que chegam antes ficam guardados e saem logo depois dele (`LokEngine::Doc::early`). Sem isso, o Dart, que descarta os eventos de documento até o `OPENED`, perdia o cursor.
- **Os testes:** `test/unit/tabs_test.dart` (o controlador), `test/unit/workspace_test.dart` (os fluxos), `test/widget/fase2b_tabs_test.dart` (a fileira e os atalhos) e o passo 13b da integração (três documentos no motor, o desfazer de cada um, salvar o certo, fechar a do meio).
- **Emenda (D-100): o `reloadTab`.** Uma aba pode fechar no motor e reabrir no mesmo lugar da fileira, com um caminho novo: o descarregar do limite mais o caminho (o arquivo do capítulo que mudou de nome, o instantâneo restaurado). A aba que reabre, pelo limite ou pelo `reloadTab`, volta com a rolagem, o zoom e o cursor (um clique quieto no cursor guardado).
- **Emenda (01/12/2026, a Etapa 7, B4 e B5): o menu da aba, o fechar de várias e o mover.**
  - **O menu** (clique direito, tecla Menu e Shift+F10 com o foco na aba; molde do fichário): Fechar, Fechar as outras, Fechar as da direita, Fechar todas, Reabrir a aba fechada, e, com arquivo, Copiar o caminho e Mostrar na pasta. A `DocTabStrip` não decide nada: chama o `onMenu`, que a `EditorPage` liga ao `Workspace`.
  - **Um laço só que pergunta** pelas alterações: o `Workspace._confirmTabs`. O `closeTab`, o `closeTabs` (`closeOthers`, `closeToTheRight`, `closeAll`) e o `requestExit` passam por ele. Fechar várias pergunta uma a uma, com a aba na tela, e para no primeiro "Cancelar" (as que já fecharam ficam fechadas); o sair só pergunta e não fecha nada se a pessoa cancela.
  - **Os fechados** (Ctrl+Shift+T): até 10 caminhos, só na memória. Não entram o instantâneo, a cópia recuperada, o modelo aberto como novo nem o documento sem arquivo. Um capítulo do livro reabre como capítulo (e não vai aos recentes, A3); um caminho que sumiu passa ao seguinte.
  - **"Copiar o caminho"** é o `SystemClipboard.copyText` (o `Clipboard.setData` do Flutter): o próximo Ctrl+V cola o caminho como texto de fora, conferido na integração com a área de verdade. O plugin não precisou de função nova.
  - **Mover** (B5): `moveTab` muda só a ordem e **não sobe o `tabRevision`** (ele diz à vista que a aba da tela mudou, e ela restauraria a rolagem). Arrastar é um `ReorderableListView` horizontal sem a alça própria, cada aba num `ReorderableDragStartListener`; o clique e o clique do meio continuam. Ctrl+Shift+PgUp e PgDn movem uma casa, sem dar a volta; o leitor de tela ganha "Mover para a esquerda" e "Mover para a direita".
- **Emenda (07/12/2026, a Etapa 13, D-113): a referência fixa.** O limite não descarrega a referência marcada como fixa (`DocumentController.keepLoaded`, pelo `BookController.isPinned`), como não descarrega uma aba modificada. Ela conta no limite de oito (a pergunta aberta 2, provisória).

## D-055 · A galeria de estilos do Início desce com o ▾, com as prévias

**O retorno.** O Francisco notou que os estilos do Início não abriam como lista: eram só os cartões que cabiam e, ao lado, um ícone que abria "Gerenciar estilos" numa janela. Ele escolheu a galeria com as prévias, que desce.

**Como ficou:**
- **Ao lado dos cartões,** o ▾ ("Mais estilos") desce a galeria inteira por cima da galeria da faixa, a partir do canto dela, como o "Mais" do Word. Ela tem os mesmos cartões com as prévias da cópia temporária, a busca, Parágrafo ou Caractere, "Do livro" e "Do LibreOffice", e Novo e Atualizar.
- **Escolher um estilo aplica e fecha.** Esc ou o clique fora também fecham.
- **O corpo é o mesmo da janela "Gerenciar estilos…"** (`StylesDialog`, com `dropdown: true`): um widget só, sem lista duplicada na memória. Ele só existe enquanto a lista está aberta.
- **"Gerenciar estilos…"** saiu do lado da galeria e ganhou um botão com nome na aba Estilos, ao lado de "Novo estilo". Continua nos menus do Clássico 97, no painel Estilos e na busca.

**O teste:** `fase2b_previews_test` ("o ▾ da galeria do Início desce todos os estilos; escolher aplica e fecha").

## D-056 · A contagem de palavras às vezes não vem ao abrir: vale a da cópia

**O que se viu.** A integração passou a falhar no passo 2 ("página, palavras, fontes") durante as abas. O LibreOffice 24.2 nem gera a `.uno:StateWordCount` depois de abrir o capítulo, em 60 s; o resto (a página, as fontes, os estados) chega. Abrir o capítulo direto no app, sem o bench, deu o mesmo: a barra de status ficava sem as palavras.

**A causa não é do Quill.** Uma bisseção com a Fase 2 (ac8a2d6) numa `git worktree` pareceu apontar arquivos (o motor de várias abas, depois só o `quill_kit_api.h`, que só declara funções). Repetida em A-B-A, a mesma configuração passou e falhou. É uma corrida dentro do LibreOffice: a contagem sai de uma tarefa de fundo (o Idle de estatísticas do Writer), que às vezes não avisa. A Fase 2 também está sujeita a ela, só que passou mais vezes.

**A decisão:** enquanto o motor não manda a contagem, a barra de status usa a da cópia temporária que o Quill já faz ao abrir e ao salvar (D-044): o LibreOffice grava `meta:document-statistic` com as palavras e os caracteres (no capítulo, os mesmos 21.069 da barra). O `FodtSnapshot` lê o `words` e o `characters`; o `DocumentController.wordCount` usa o do motor quando ele vem e o da cópia até lá. Não custa memória nem trabalho a mais: a cópia já era lida num isolate.

**O limite:** se o motor não mandar nada, a contagem da cópia fica parada até a próxima cópia (salvar, mudar um estilo, ou uma pausa de 2 s com a Estrutura aberta). O teste: `fodt_test` ("as palavras e os caracteres vêm do meta:document-statistic") e `fase2_controller_test` ("sem a contagem do motor, as palavras vêm da cópia").


## D-057 · Os painéis na largura que têm: ações na largura toda e cores numa linha

**O retorno.** No Formatar e no painel Estilos, as ações eram chips de larguras diferentes, que cortavam os nomes longos ("Novo estilo a partir da se…"). As amostras de cor (36 px cada) não cabiam na largura do painel: a última cor caía sozinha na linha de baixo, e "Limpar formatação" ficava solta embaixo do realce.

**Como ficou:**
- **`PanelAction`** (molécula): um botão com contorno na largura toda do painel, com o ícone e o nome do comando, e a dica com o nome inteiro e o atalho. No Formatar: "Atualizar estilo pela seleção", "Novo estilo a partir da seleção…" e "Limpar formatação"; no painel Estilos: "Novo estilo" e "Gerenciar estilos…".
- **`SwatchRow`** (molécula): a fileira de cores divide a largura que tem, e cada botão encolhe até 28 px para tudo caber numa linha. Abaixo disso, quebra a linha como antes.
- **A barra de status:** os campos do documento ficam à esquerda; a mensagem ("Salvo"), no meio, só quando existe; a vista (memória, disposição das páginas e zoom), à direita. O seletor da disposição usa o `WSegmented` compacto, na altura da barra.

**O teste:** `fase2b_panels_test` (em 1366 e 1920 px: cada fileira de cores numa linha, e as três ações com a mesma largura).

**Emenda (05/12/2026, a Etapa 8, D-104):** a largura de cada painel deixou de ser fixa. A de hoje (280) é o padrão de quem nunca arrastou.

## D-058 · Rodapé office profissional e equilíbrio dos painéis

**O retorno.** As melhorias de espaçamento no rodapé precisavam fechar tanto em tela pequena (sem estourar ou truncar campos) quanto em tela maximizada (com o controle deslizante de zoom ativo nos tamanhos padrão de laptop e desktop). Os painéis laterais precisavam de respiro simétrico e larguras proporcionais para não cortar ações e títulos.

**Como ficou:**
- **No rodapé (`StatusBar`):**
  - O limiar do controle deslizante de zoom (`WSlider`) baixou de 1500 para 1050 px: agora telas como 1366×768 (o laptop maximizado) e 1080p exibem o slider completo, enquanto janelas estreitas (< 1050 px) usam o modo compacto (`[-] 100% [+]`) sem poluição.
  - Priorização responsiva dos campos em telas estreitas: página e contagem de palavras têm prioridade 1 (sempre visíveis sem reticências desnecessárias); idioma e status (somente leitura, modificado) entram a partir de 750 px; estilo entra a partir de 980 px.
  - Campos clicáveis (`_StatusButton`) com destaque suave ao passar o mouse: clicar na página abre o painel Estrutura; clicar no estilo abre o painel Estilos.
  - Borda superior de 1 px separando o rodapé da folha e dos painéis.
- **Nos painéis laterais (`SidePanel`):**
  - `SidePanel` com margens horizontais balanceadas (16 px de cada lado) e divisória sutil na borda interna, definindo o limite contra a área da página.
  - Os painéis Estrutura e Estilos passaram de 240 para 280 px de largura, dando espaço natural para títulos longos de capítulos e para as ações ("Novo estilo a partir da seleção…").
  - O `WSegmented` ganhou o modo `expanded: true` no topo do painel Formatar, distribuindo as seções proporcionalmente na largura total.
  - O `WDropdown` de estilos no Formatar acompanha a largura total via `LayoutBuilder`, alinhando-se perfeitamente com os botões `PanelAction`.

**Os testes:** `fase2b_space_test` (testes de rodapé em 800×600, 1024×768, 1366×768, 1920×1080 e 2560×1440, mais cliques nos campos) e `fase2b_panels_test` (largura de 280 px dos painéis e alinhamento de ações e dropdown).

**Emenda (05/12/2026, a Etapa 8, D-104):** o `SidePanel` não diz mais a própria largura: quem a dá é a moldura (`ResizableSide`). O respiro fica como está.

## D-057b · O respiro dos painéis

**O retorno.** O Francisco achou que o maior problema dos painéis (Formatar, Estilos) era a falta de respiro entre os elementos: 4 px entre um controle e o seguinte, 2 px entre os ícones e as cores, 8 px de margem. O rótulo de um grupo ("Cor da fonte") ficava tão perto do controle de cima quanto do seu.

**Como ficou** (só nos painéis; a faixa tem o layout medido dela, D-049):
- **A `InspectorSection`:** 12 px entre um controle e o seguinte, e 4 px entre o rótulo de um grupo e o controle dele. O rótulo fica colado no que nomeia e longe do grupo de cima. Há 12 px depois do título e 20 px no fim da seção.
- **O `SidePanel`:** 20 px de margem à esquerda e 12 px à direita.
- **Os ícones, os chips e as cores:** 4 px entre eles.
- **No painel Estilos:** a lista com 4 px entre os itens, e as ações com 12 px em cima e 20 px embaixo.

## D-058b · A régua segue a página do cursor; a vista da barra de status colada à direita

- **A régua no modo Livro e no Várias:** o callback 35 manda o `pageOffset`, onde começa a página do cursor, em centésimos de mm (sondado na 24.2: 501 com uma página por linha, que é o vão entre as páginas, e 21502 no Livro, com a primeira página na coluna da direita). A régua horizontal fica em "área da página + (`pageOffset` − vão)": com uma página por linha não muda nada, e no Livro e no Várias ela acompanha a página do cursor. Antes, ela ficava sempre na primeira coluna, longe da página.
- **A barra de status:** os campos do documento e a mensagem ficam numa fileira que ocupa toda a sobra, e a vista (memória, disposição, zoom) fica colada à direita. Com os campos flexíveis direto na fileira de fora, a parte que eles não usavam ficava vazia no fim da barra.
- **O trilho:** "Localizar", curto (cortava "Localizar e substituir"). O nome inteiro e o atalho ficam na dica.

## D-059 · A régua no modo Livro: a página inteira e a régua vertical por fileira

- **O `pageOffset` é a posição da página no documento, e o vão não se desconta.** Os dois valores sondados na 24.2 batem assim: 501 (o vão de 284 twips) com uma página por linha, e 21502 (o vão mais a largura de uma página) no Livro, em que as duas páginas de um par se encostam. O D-058b descontava o vão, e a régua ficava 284 twips à esquerda da página em todas as disposições (19 px a 100 %); a margem da régua não batia com a do papel.
- **A borda direita da régua sai da esquerda** (`pageLeft + largura`). Antes, ela ficava na primeira coluna: com o cursor numa página da direita, a faixa se fechava, e a régua sumia.
- **A régua vertical mede fileiras, não páginas** (`pageRows`): uma coluna, uma página por fileira; várias, `colunas` por fileira; no Livro, a primeira sozinha e depois os pares. Antes, ela se desligava com mais de uma coluna. A altura sai de `(altura − vão) / fileiras − vão`, a mesma pilha do D-036.
- **O `pageSizeMm100` (o paisagem) segue as fileiras,** e, com mais de uma coluna, tira a largura da régua do motor. Sem isso, virar a página no Livro mandaria a largura de duas páginas.
- **Não conferido:** a pilha das fileiras no Livro e no Várias (o vão entre elas) ficou por conta da mesma regra do D-036; o `lok_script` não mostrou a mudança de tamanho depois do `.uno:ViewLayout`. A conferência é a olho, no app.

## D-060 · As marcas da régua no desenho do Office, refinado

- **Escolhido pelo Francisco entre três** (Office refinado, Docs e alças Material): a ampulheta do Word, que quem escreve livro já conhece. Em cima, a primeira linha; embaixo, o recuo esquerdo com a caixinha (que leva a primeira linha junto); à direita, o triângulo do recuo direito.
- **O desenho:** 14 px de largura (antes 10), preenchidas na cor do papel com contorno de 1 px, cantos arredondados no estilo moderno e retos no bisel do Clássico 97. Cabem inteiras na régua (antes saíam da borda e pareciam cortadas). Com o foco do teclado ou arrastando, o fundo vai para o `accentContainer` e o contorno para o `accent`.
- **A área de clique** acompanha: 10 px para cada lado da marca (antes 9).

## D-061 · O menu de contexto do Quill, com os submenus Estilo e Parágrafo

- **O menu é um `MenuAnchor`** numa camada do `Overlay` que só existe enquanto ele está aberto (antes, o `showMenu`, sem submenus). Os itens são os mesmos dos menus de comandos da faixa (`commandMenuItems`): ícone, nome, atalho à direita. Teclado e leitor de tela vêm do `MenuAnchor`.
- **A ordem:** as sugestões de ortografia do motor (com o "Ignorar"); Recortar, Copiar, Colar; os de tabela ou de imagem, quando é o caso; **Estilo ›** (Novo a partir da seleção, Atualizar, Gerenciar); **Parágrafo ›** (o fluxo entre as páginas); Limpar formatação; Selecionar tudo.
- **O fluxo do parágrafo, sondado na 24.2 com o `lok_script`** e conferido no XML salvo:
  - `.uno:ParaKeepTogether` com `true`/`false` liga e desliga o `fo:keep-with-next` ("Manter com o próximo");
  - `.uno:ParaSplit` com `false`/`true` liga e desliga o `fo:keep-together` ("Manter as linhas juntas");
  - sem o argumento, os dois não fazem nada (não alternam);
  - o motor não diz o estado (o `values` volta vazio, e não há callback de estado);
  - o `.uno:ParaWidows` com valor não mudou nada; o `.uno:PageBreak` (a quebra antes, como atributo) também não.
- **Por isso, pares, sem a marca de ligado** (escolhido pelo Francisco): "Manter com o próximo" e "Permitir separar do próximo", "Manter as linhas juntas" e "Permitir dividir as linhas". Cada item faz uma coisa só. A "quebra de página antes" fica como "Quebra de página" (inserir, o que já existia).
- **Os quatro são comandos do registro:** entram no menu Formatar do Clássico 97 e na paleta Ctrl+K.

## D-062 · Os trilhos dos dois lados, os rótulos em cima e o Localizar com a lista

O passo 5 da Etapa 7, a partir das capturas do OnlyOffice (D-049).

- **O trilho da direita** tem as seções do Formatar: Texto, Parágrafo, Página e, com a seleção, Imagem e Tabela. Escolher uma abre o painel nela, e escolher a aberta fecha, como no trilho da esquerda. O seletor de seções sai do painel, que fica com mais altura para os controles. No Clássico 97, que não tem trilhos, o seletor continua. O trilho é memoizado pela mesma chave da faixa, que agora inclui se o Formatar está aberto.
- **Os rótulos em cima:** o `LabeledRow` põe o nome em cima do controle (antes, o nome à esquerda e o controle espremido à direita). Os três recuos ficam lado a lado sob "Recuos", cada um com um rótulo curto (Esquerda, 1ª linha, Direita). O nome inteiro ("Recuo à esquerda") continua sendo o do campo para o leitor de tela; o teste pegou isso, porque o rótulo curto não lê e o campo não tinha nome próprio. Na faixa, o `MeasureField` continua numa linha.
- **O Localizar é um painel à esquerda** (`FindPanel`), no lugar da barra em cima da página. Os campos e as opções ficam em cima, e a lista de ocorrências embaixo, com a página e o trecho. O clique leva à ocorrência e o painel continua aberto. A lista sai da cópia da busca única (D-050), com até 50 linhas, e só as visíveis são construídas (`ListView.builder`). O painel abre por cima do painel da esquerda que estiver aberto, e esse volta quando ele fecha.
- **A cópia se renova quando o texto muda:** a busca única é modal e uma cópia bastava, mas o painel fica aberto enquanto se escreve. O `searchText(fresh: true)` refaz a cópia se a contagem de palavras e caracteres mudou desde ela. Usar a `statusRevision` refazia a cópia também ao rolar e ao saltar a uma ocorrência, o que o teste mostrou. Quem esperava uma cópia descartada recebe "sem resultado", em vez de esperar para sempre.
- **Limite conhecido:** a lista é a busca simples do texto. Diferenciar maiúsculas, palavra inteira e expressão regular valem para as setas, "Todas" e substituir, que vão pelo motor, mas não para a lista.

**Emenda (05/12/2026, a Etapa 8, D-104):** o Localizar (320) e o Formatar (300) também arrastam, cada um com a sua largura guardada. O Localizar fecha, e o painel de baixo volta com a dele. Abaixo de 280, os três recuos quebram em duas linhas.

## D-063 · A barra de status clicável: o idioma, as estatísticas e o zoom

O passo 6 da Etapa 7 (D-049).

- **Cada campo é um botão de verdade:** recebe o foco pelo Tab, abre com Enter ou Espaço, tem o anel de foco, e o leitor de tela lê o texto do campo com a dica (antes, lia só a dica, e não havia caminho pelo teclado). Os campos com menu abrem um `MenuAnchor` no lugar, e os itens só são construídos enquanto o menu está aberto. O Esc fecha, também nos menus só de leitura.
- **As palavras** abrem as estatísticas: páginas, palavras (ou as selecionadas) e caracteres.
- **O idioma** abre a lista dos idiomas com ortografia instalada, "Sem verificação de ortografia", "Voltar ao idioma do estilo" e a ortografia ao digitar. A troca vale para a seleção ou, sem seleção, para o parágrafo.
- **Sondado na 24.2 com o `lok_script`:**
  - o `.uno:LanguageStatus` aceita `Current_<nome>` (a seleção), `Paragraph_<nome>`, `Paragraph_LANGUAGE_NONE` e `Paragraph_RESET_LANGUAGES`;
  - o nome é o da interface do LibreOffice ("Inglês (EUA)"), e não a etiqueta: `Current_en-US` e `Paragraph_es-ES` não fizeram nada;
  - o `getCommandValues(".uno:LanguageStatus")` dá a lista dos idiomas com ortografia instalada, no mesmo formato do estado ("Inglês (EUA);en-US"). O Quill pede a lista uma vez, ao abrir, e usa os nomes que o motor deu. Assim, o nome muda com a língua do sistema sem quebrar nada;
  - o `.uno:GotoPage` com valor abre uma janela e trava o roteiro. A página continua abrindo a Estrutura.
- **O zoom** (a porcentagem) abre as medidas comuns (50 a 200 %), Ajustar à largura e Ajustar à página. Os dois ajustes são comandos do registro (`exibir.ajustarLargura`, `exibir.ajustarPagina`), na paleta e na aba Exibir. O cálculo é o `fitZoom` (`document_view.dart`): a largura da fileira de páginas, ou a altura de uma página, na área do documento, arredondado para baixo em passos de 5 %.
- **"Modificado"** salva no clique.

## D-064 · Os bastidores do Arquivo e a tela inicial

O passo 7 da Etapa 7, a partir das capturas do OnlyOffice (D-049).

- **Os bastidores:** uma lista à esquerda, com itens altos (44 px), e o conteúdo à direita. Na lista: Voltar ao documento; Novo e Abrir; Recentes; Informações; Salvar, Salvar como e Fechar; Preferências e Sobre. Os comandos rodam e voltam ao documento; as seções (Recentes, Informações, Preferências) mudam o lado direito, e só a aberta é construída, como no painel Formatar (D-038).
- **A seção ao entrar:** Informações quando o documento tem arquivo, e Recentes quando não tem. "Mais informações…", no menu das palavras da barra de status, entra direto nas Informações.
- **Informações:** o nome, a pasta, o tamanho e quando o arquivo mudou (lidos do disco ao abrir a seção), as páginas, as palavras e os caracteres (do motor), e "Abrir a pasta do arquivo". A pasta abre pelo `xdg-open` (o padrão do freedesktop), sem o Quill saber qual gerenciador de arquivos existe. Nada sai do computador.
- **Recentes numa tabela:** o nome, a pasta e quando mudou. Um arquivo que sumiu fica apagado, com "Não encontrado". A data é lida do disco só quando a tabela é construída (no máximo 10 arquivos).
- **A tela inicial:** sem documento aberto, o lugar da página mostra dois cartões grandes (Documento em branco, com o foco, e Abrir um arquivo…) e os recentes na mesma tabela. Ela aparece ao fechar a última aba e, sem um arquivo na linha de comando, ao abrir o Quill.
- **A preferência "Ao abrir o Quill sem um arquivo":** Tela inicial (o padrão) ou Documento em branco (o de antes). Fica nas preferências (`telaInicial`).
- **As Preferências** saíram do painel para um widget próprio (`PreferencesView`), que a Etapa 9 divide em seções.

## D-065 · A aba Exibir com as caixas, a disposição e os ajustes do zoom

O passo 8 da Etapa 7, a partir da aba Ver do OnlyOffice e do Word (D-049).

- **Mostrar, em caixas de seleção:** Régua, Barra de status, Marcas de formatação, Estrutura, Painel Formatar e Revelar formatação. Cada caixa é um comando de ligar e desligar do registro (`CommandCheck`), com o estado "marcado" para o leitor de tela. Antes, eram seis ícones soltos, sem nome.
- **A barra de status pode sumir** (`exibir.barraStatus`, guardado nas preferências como `barraStatus`). Escondida, ela não é construída.
- **Páginas:** Uma página, Várias páginas e Livro (pares), botões grandes. São os mesmos três da barra de status (D-047), agora também comandos (`exibir.umaPagina`, `exibir.variasPaginas`, `exibir.livro`), na paleta e no Clássico 97.
- **Zoom:** 100 %, Ajustar à página e Ajustar à largura, grandes; + e − pequenos ao lado. Os ajustes são os do D-063.
- **Modos:** o zen. **Janela:** a paleta e Recolher a faixa.
- **A chave da memoização da faixa** (D-037) ganhou a régua e a barra de status: as caixas leem preferências que não vêm do motor. Sem isso, a caixa da Régua já ficava velha antes desta etapa.

## D-066 · Ocupado sem janelas: o véu, as teclas paradas e o progresso no rodapé

A Etapa 8 da Fase 2B.

- **A sonda (24.2, `lok_script`):** o progresso vem pelo callback do **escritório** (o `registerCallback` do `LibreOfficeKit`, sem documento), que o kit não registrava.
  - Abrir um documento grande (391 páginas) manda `STATUS_INDICATOR_START` ("Carregando: "), `SET_VALUE` 0, 25, 50, 75 e `FINISH`, antes do documento aberto.
  - Um capítulo de 30 páginas manda só o `FINISH`.
  - Salvar (ODT ou DOCX, pelo `saveAs` do LOK) não manda nada.
- **O kit registra o callback do escritório** (`LokEngine::officeCallback`) e passa só o 9, o 10 e o 11. Com o callback registrado, um documento com senha faria o motor esperar a senha para sempre: o kit responde "sem senha" na hora, e abrir falha como antes. Pedir a senha fica para depois.
- **Os eventos** `ProgressStarted`, `ProgressValue` e `ProgressFinished` (`quill_kit.dart`). O controlador guarda o `progress` e refaz só a barra de status (a `statusRevision`), não a faixa.
- **O que trava (`DocumentController.busy`):** abrir o documento da tela (do pedido até o motor responder) e salvar (do pedido até "salvo" ou "falhou"). Se o motor não responder ao salvar em 90 s, a tela destrava. As cópias de leitura (a Estrutura, a busca) não travam: o usuário não pediu, e elas não mudam o documento.
- **O `BusyScope`** (no `EditorTemplate`, por cima de tudo menos o rodapé): o `AbsorbPointer`, o cursor de espera e um véu leve na cor da moldura. A árvore é a mesma com e sem o véu, para a página não ser remontada.
- **As teclas param:** a página e o documento engolem as teclas, também os atalhos; o controlador ignora texto e teclas enquanto está ocupado (o IME poderia confirmar no meio).
- **O rodapé:** "Abrindo… 50 %" com a barra determinada quando o motor manda números; "Salvando…" com a barra que corre (sem animação pedida, ela fica parada pela metade). É uma região viva para o leitor de tela.
- **Um trabalho com progresso que não é abrir nem salvar** aparece no rodapé com o nome que o motor dá, sem travar nada.
- **Sem "Cancelar":** o LOK não cancela um carregamento.
- **Saem os avisos que piscavam:** o "Abrindo…" no meio da página (o lugar fica vazio, e o progresso vai no rodapé) e o "Abrindo…" como mensagem do rodapé.

## D-067 · Acessibilidade: alto contraste, o tamanho da interface, o cursor e o documento no leitor de tela

A Etapa 9 da Fase 2B.

- **Dois temas de alto contraste,** escuro (preto, branco e amarelo) e claro (branco, preto e azul-escuro), com bordas fortes e o papel no mesmo contraste. O `tokens_test` exige 7:1 no texto, nos pares do Material 3, nas bordas e no papel, e 4,5:1 no anel de foco. Cada um tem o seu esquema de papel no perfil do LibreOffice. O Sépia já existia (D-048).
- **O tamanho da interface faz tudo crescer junto,** e não só o texto. O plano pedia o `MediaQuery.textScaler`, mas, a 200 %, o texto vazava dos controles de altura fixa da faixa e do painel (o teste mostrou: cinco estouros em 1366 px). Agora o `UiZoom` (`lib/src/ui/templates/ui_zoom.dart`) monta a interface numa área menor (a janela dividida pelo zoom) e a desenha ampliada, com a densidade de pixels multiplicada: a faixa se adapta como numa tela menor, e os ladrilhos do motor continuam nítidos. O tamanho de texto do sistema entra no mesmo zoom. A página também crescia; desde o D-070, o zoom da página compensa. As opções são 100, 125, 150 e 200 %.
- **Botões maiores:** a densidade confortável (44 px) da Etapa 1.
- **O cursor do texto:** a espessura (1, 2 ou 3 px; o padrão passou de 1,5 para 2) e se pisca. Sem piscar, não há relógio nenhum.
- **Reduzir movimento:** as durações dos tokens vão a zero e o `disableAnimations` liga (também segue o pedido do sistema). A barra de progresso sem número fica parada pela metade.
- **O foco visível:** os átomos já desenham o anel de 2 px ao navegar pelo teclado; nos temas de alto contraste, ele tem pelo menos 4,5:1.
- **A cor da marca de ortografia,** sondada na 24.2 (o `lok_script` ganhou o `color`, que conta os pixels de uma cor nos ladrilhos):
  - a entrada `Spell` do esquema de cores muda o ondulado (com ela azul, 54 pixels azuis e nenhum vermelho);
  - o motor lê a cor ao ligar: trocar de esquema com ele ligado muda o papel e não muda o ondulado;
  - por isso a cor (vermelho, azul ou laranja) vai em todos os esquemas do Quill ao abrir, e o perfil passa a ter o esquema do tema como o atual (`CurrentColorScheme`). Sem isso, na primeira vez valeria o esquema do LibreOffice. A preferência avisa que vale na próxima vez que o Quill abrir.
- **O documento no leitor de tela,** sondado na 24.2:
  - com o `setAccessibilityState` ligado, o motor manda o parágrafo do cursor (callback 62: o texto e a posição) e o cursor dentro dele (63). Desligado, não manda nada;
  - a API nova `pqk_set_accessibility` liga e desliga, e o kit religa a cada documento aberto ou trocado;
  - o `DocumentSemantics` (`document_view.dart`) é um campo de texto de várias linhas cujo valor é o parágrafo e cuja seleção é o cursor nele;
  - liga com a preferência ou com um leitor de tela ativo (`accessibleNavigation`), porque custa trabalho ao motor a cada tecla. Os eventos só refazem a vista.
  - O Orca no app de verdade fica para o Francisco conferir à mão.
- **O zoom ao abrir:** 100 %, Ajustar à largura ou Ajustar à página, uma vez por aba.
- **As Preferências** ganharam as seções Geral (a abertura, o zoom ao abrir), Aparência (o tema), Acessibilidade, Privacidade e Atalhos. Só a seção aberta é construída.
- **Dois nós de leitor de tela consertados:** a régua vertical e o controle deslizante do zoom não tinham nó próprio, e o nome deles se juntava ao da janela.
- **Emenda (01/12/2026, a Etapa 7, B3): as variantes das teclas e a interface pelo teclado.**
  - **`variantsOf`** (pura): o Ctrl+= é também o Ctrl+Shift+=, o Ctrl+`add` (o "+" do ABNT2 chega do GTK como `add`) e o Ctrl+numpadAdd; o "-" e o "0" têm o teclado numérico. Valem enquanto o atalho é o do jogo (um escolhido pela pessoa as tira), e o `match` e o `commandWithShortcut` as veem, então o conflito com uma variante aparece.
  - **O Ctrl++ e o Ctrl+− são da página; o Ctrl+Alt++ e o Ctrl+Alt+− são da interface**, em passos de 10 % entre 80 % e 200 % (`uiScaleSteps`, `nextUiScale`). "Interface no tamanho normal" fica sem atalho (o Ctrl+Alt+0 é o "Corpo de texto"). O `uiScale` ganhou limite (`clampUiScale`, no setter e na leitura do JSON), e as Preferências mostram um menu com os 13 passos, sempre com o valor de agora.

**Emenda (05/12/2026, a Etapa 8, D-104):** as larguras dos painéis são lógicas, dentro do `UiZoom`: a 200 %, um painel de 240 tem 480 pixels da tela, e os limites contam a largura lógica da janela. A 200 %, as Preferências (o Acesso rápido e os Atalhos) e as Informações dos bastidores deixaram de estourar.

- **Emenda (Etapa 9, D-105):** o alto contraste deixou de ser dois temas soltos: é uma família com o claro e o escuro, escolhida pelo modo. Os nomes "Alto contraste escuro" e "claro" saíram da interface.

## D-068 · Abrir: o "854 ms" era o dicionário da ortografia, e o trabalho de abrir espera o primeiro ladrilho

A investigação da lentidão ao abrir que o fecho da Fase 2B achou (369 ms na Fase 2, 854 ms no fim da 2B).

- **Onde estava o tempo:** marcando cada chamada do `LokEngine::open`, o pico ficou todo no `initializeForRendering`, que às vezes levava 800 ms (e 5 ms nas outras). Com o `gdb` parando o processo no meio do pico, a thread do kit esperava a trava global do LibreOffice (o SolarMutex). Quem a segurava era a thread principal do LibreOffice, rodando a ortografia automática do capítulo recém-aberto (`SwViewShell::LayoutIdle` → `SwTextFrame::AutoSpell_`), que carregava o dicionário pt-BR (`Hunspell::Hunspell`). Isso acontece uma vez por processo, na primeira verificação de texto. Sem a ortografia (`LOK_ALLOWLIST_LANGUAGES=xx_XX`), os picos de 800 ms sumiram.
- **Não era nenhuma mudança da 2B em si:** nem o callback do escritório (D-066), nem o `SAL_LOG`, nem os documentos que continuam carregados (D-054). Os três foram desligados um de cada vez, e os picos continuaram.
- **O que a medida mostrava:** o carregamento do dicionário às vezes cai antes do "aberto" e às vezes depois, e o bench mede só até o "aberto". Na Fase 2, ele caía depois (o primeiro ladrilho vinha em 709 ms, contra 356 do "aberto"). Medidas lado a lado no mesmo dia, as duas builds do app, alternadas, 4 vezes cada:
  - o "aberto": Fase 2 de 529 a 695 ms, Fase 2B de 574 a 748 ms (o host estava mais lento que na medida do fecho);
  - o **primeiro ladrilho**, que é o que quem escreve sente: Fase 2 ~1320 ms, Fase 2B ~1520 ms. Essa era a perda real, uns 200 ms.
- **A correção:** ao abrir, o Quill pedia ao motor, de uma vez, a cópia do documento (a Estrutura e os estilos, D-044), a lista de fontes, a de estilos e a de idiomas. Tudo isso roda na thread do motor e passava na frente dos ladrilhos. Agora espera o primeiro ladrilho chegar (ou 1 s, sem vista). Depois da correção, o primeiro ladrilho foi a ~1430 ms (Fase 2 a ~1315 na mesma rodada): uns 90 ms recuperados, e ~120 ms ainda acima da Fase 2.
- **Nos testes,** o adiamento é uma opção do `DocumentController` (`deferOpenWork`), ligada no app e na integração. Os testes de unidade e de widget continuam com o trabalho na hora; o `open_work_test` confere o adiamento.
- **O que sobra:** a meta de abrir em 400 ms não se cumpre com o dicionário carregando junto. Carregar o dicionário antes, com o Quill ainda na tela inicial, tiraria os 800 ms do primeiro capítulo aberto depois. Feito depois, com a decisão do Francisco: D-069.

## D-069 · O dicionário carrega na tela inicial

O que sobrou do D-068: o primeiro capítulo aberto esperava ~800 ms pelo dicionário pt-BR. O Francisco decidiu carregar o dicionário logo que o Quill abre, enquanto ele está na tela inicial.

- **Como:** o `DocumentController.preloadSpelling` escreve um documento pequeno (uma frase, com o idioma pt-BR) nas cópias (`$XDG_RUNTIME_DIR`, com o prefixo delas). Ele pede ao motor `pqk_preload_spelling`, e o `LokEngine` abre o documento sem vista nem callback e apaga o arquivo. A ortografia automática do LibreOffice faz o resto na thread principal dele.
- **O documento oculto fecha** quando outro abre (o `LokEngine::open` o destrói antes de carregar). O dicionário fica no serviço de ortografia do processo, e não com o documento. Não há relógio nem thread a mais.
- **Só na tela inicial:**
  - Com outro documento aberto, o motor ignora o pedido. Um segundo documento mudaria a vista atual do LOK.
  - O documento em branco (`startScreen` desligado) não pede: não tem texto para verificar.
  - O `--bench` também não pede, e continua medindo o pior caso.
- **Medido no `lok_script`** (o motor sozinho, o `capitulo-30p.docx`, 2 rodadas):
  - o primeiro ladrilho do capítulo foi de ~1630 ms para ~975 ms;
  - o "aberto" foi de ~840 ms para ~585 ms.
  - Parte do ganho é o Writer, que já fica iniciado; o resto é o dicionário.
- **Memória** (3 rodadas, iguais):
  - com o capítulo aberto, +1 MB anônima e +3 MB de RSS;
  - na tela inicial, +87 MB anônima (de 45 para 132): o Writer e o dicionário carregam antes. É o mesmo custo de abrir qualquer documento, só que adiantado. Abaixo do teto do D-038 e aceito pelo Francisco.
- **Testes:**
  - o `preload_spelling_test` confere o arquivo (o prefixo das cópias e o idioma) e que nada é pedido com documento aberto;
  - a integração pede o dicionário antes do primeiro capítulo, espera o arquivo sumir e abre por cima.

## D-070 · As respostas do fecho da Fase 2B: a tela inicial, a página que não cresce e o plugin "olá"

As três perguntas do `FASE2B-RESULTADOS.md`, respondidas pelo Francisco.

- **A tela inicial continua o padrão** ao abrir o Quill sem um arquivo (D-064). A preferência Geral › "Ao abrir o Quill sem um arquivo" continua para quem quer o documento em branco.
- **O zoom da página sempre compensa o tamanho da interface:**
  - Com a interface a 200 % (D-067), a página continua do tamanho que o zoom diz: 100 % é a folha no tamanho real, como antes de aumentar a interface.
  - O `UiZoom` passa o fator para baixo (`UiZoom.of`), e o `DocumentView` divide o zoom da página por ele. A escala pedida ao motor fica igual (a densidade subiu na mesma proporção), e os ladrilhos continuam nítidos.
  - As réguas leem a mesma geometria e acompanham.
  - Os ajustes à largura e à página medem nos pixels da vista e multiplicam o resultado pelo fator.
  - O `fase2b_a11y_test` confere a 100 e a 200 %: a mesma escala no motor e o mesmo tamanho do ladrilho na tela.
- **O plugin "olá" fica só para os testes:**
  - O app não roda mais o `plugins/ola` ao abrir, e a mensagem "Plugin: olá do Lua" sumiu da barra de status.
  - O plugin continua nos assets: a integração o roda pelo `PluginHost`, como o app rodava, e confere o texto. Os plugins de verdade vêm na Fase 5.


## D-071 · O livro: a pasta `.psitobook`, o importador de DOCX e o fichário

A Etapa 1 da Fase 3. O Francisco escolheu a pasta com um ODT por capítulo, e os livros dele estão em DOCX.

- **O formato:**
  - `livro.json`: o formato e a versão, o título, e a árvore de partes e capítulos, com o status, o rótulo de cor, a sinopse e as palavras de cada capítulo;
  - `capitulos/NNN-slug.odt`: a ordem é a do `livro.json`, e o número é só para quem olha a pasta;
  - `lixeira/`: apagar no fichário move o arquivo para lá, nunca apaga de vez.
  - O `livro.json` é gravado a cada mudança, de forma atômica (escreve ao lado e renomeia).
- **O motor converte sem tocar nas abas:** `pqk_convert(id, src, dst, formato)` abre o arquivo sem vista, salva e fecha. A resposta é o `PQK_EVENT_CONVERTED`, com o número de quem pediu. Sondado no `lok_script`: com um documento aberto e editado no meio, a edição de antes e a de depois ficam nele, e a conversão não muda o ativo. O livro novo usa a mesma chamada, com a origem vazia (um documento novo).
- **O importador:**
  - o motor salva o DOCX em ODT plano nas cópias temporárias;
  - o Dart lê o `office:text` como uma lista de blocos de primeiro nível e corta antes dos títulos do nível escolhido. Cada pedaço leva o cabeçalho inteiro do manuscrito (as fontes, os estilos, os automáticos e as páginas), e o motor o salva em ODT;
  - **o nível sugerido** é o mais alto que dá mais de um capítulo. O `capitulo-30p.docx` só tem títulos de nível 2, e um livro com "Parte I" no nível 1 corta no 2;
  - **os títulos acima do nível** viram partes no fichário. O título da parte e o que vem depois dele ficam no começo do primeiro capítulo da parte, para nada se perder;
  - **o que vem antes do primeiro título** (a dedicatória) vira um capítulo "Abertura", se tiver palavras;
  - a janela mostra os capítulos achados, com as palavras, e o nível para trocar, antes de gravar. Depois mostra o progresso.
- **A sonda do corte** (`livro-teste.docx`, feito pelo motor com listas, nota de rodapé, imagem embutida, tabela e um marcador que atravessa dois capítulos):
  - a nota, a imagem (que vai para `Pictures/` no ODT), a lista e a tabela sobrevivem;
  - **o marcador que atravessa** é jogado fora pelo motor: o começo fica num capítulo e o fim no outro. Agora o começo sozinho vira um marcador de ponto, e o fim sozinho sai. As outras marcas de intervalo (referências, índices) e os comentários que atravessam perdem o fim;
  - **uma lista que continua** depois de um título recomeça a numeração no capítulo novo. Fica assim: cada capítulo é um documento.
- **O leitor de zip é nosso** (`odt_zip.dart`): o diretório central, o cabeçalho local e o deflate cru do `dart:io`. Lê só o `content.xml`, sem pacote novo. O Dart nunca escreve ODT.
- **As palavras** dos capítulos fechados saem do `content.xml`, num isolate. Os fins de parágrafo, as tabulações e os espaços do ODF separam palavras; as outras marcas não. Ficam no `livro.json` com a data do arquivo, e só se reconta o que mudou. Salvar um capítulo reconta o dele. A contagem é a do Quill, não a do LibreOffice, e pode diferir um pouco dela.
- **O fichário:**
  - é o primeiro item do trilho da esquerda, com um livro aberto, e aparece sozinho ao abrir o livro. Ele fica também sem documento aberto, na tela inicial;
  - a lista monta só as linhas visíveis. O clique abre o capítulo numa aba (D-054);
  - arrastar reordena: um capítulo solto logo abaixo de uma parte entra nela, e uma parte vai sempre para o primeiro nível;
  - pelo teclado: as setas andam, Alt+setas movem (na ponta de uma parte, sai dela; ao passar por uma parte, entra), Enter abre, F2 renomeia, Delete manda para a lixeira (com confirmação), e o menu do item abre com a tecla Menu ou Shift+F10;
  - embaixo, o item escolhido: o status (Rascunho, Revisão, Pronto), o rótulo e a sinopse, gravada 600 ms depois de parar de digitar;
  - é memoizado pela `revision` do livro (D-037).
- **Os rótulos de cor** são um token novo, `labels` (vermelho, laranja, verde, azul e roxo), em cada tema.
- **Os fluxos:**
  - os livros entram nos recentes (com o ícone de livro e a data do `livro.json`), e os capítulos não;
  - o título da janela é "Livro — Capítulo";
  - a barra de status mostra as palavras do livro, com o capítulo da tela pela contagem do motor;
  - a tela inicial e os bastidores ganham Novo livro, Abrir livro e Importar um manuscrito, e o menu Livro do Clássico 97 tem todos os comandos;
  - fechar o livro fecha as abas dele, perguntando se há alterações.
- **O `--bench` aceita um livro:** com uma pasta `.psitobook`, abre o livro e mede o primeiro capítulo.
- **A medida** (a build de release, 3 rodadas alternadas, a mediana): o livro de 60 capítulos (o `capitulo-30p` em ODT, 60 vezes), com o primeiro aberto e o fichário na tela, contra o mesmo capítulo avulso.
  - RSS com o capítulo: 448,4 MB no livro e 445,1 MB avulso (+3,3 MB). Depois do `trimMemory`: 443,9 MB nos dois.
  - Abrir: 544 a 759 ms no livro e 552 a 695 ms avulso, dentro do ruído do host.
  - O livro não cresce com o número de capítulos: o que fica na memória é a árvore do `livro.json` e as linhas visíveis do fichário. A recontagem dos 60 capítulos ao abrir roda num isolate, que é solto depois.
  - A meta antiga da seção 8 (≤ 400 MB com o livro) foi escrita antes de medir: o capítulo avulso já está em 445 MB (452 MB no fecho da 2B). O que vale é o livro não somar ao capítulo.
  - O `tool/ab.py` contra a Fase 2B não foi rodado nesta etapa: a abertura de um documento avulso não passa pelo código do livro (ele só escuta o salvar).
- **Os testes:**
  - unidade, `book_test`: o zip, o corte, o `livro.json`, o controlador e o importador com o falso;
  - widget, `fase3_book_test`: o fichário, o teclado, os detalhes, a tela inicial, os recentes e o `binderDrop`;
  - integração, passo 22: importar o DOCX de teste pelo motor, a nota no capítulo, abrir pelo fichário, salvar e recontar.
- **Emenda (30/11/2026, a Etapa 1 dos ajustes, A3): nada de dentro do livro entra nos recentes; entra o livro.** Antes, o filtro (`_pendingRecent`) valia só ao abrir e dependia do livro aberto: o capítulo já aberto numa aba, o capítulo pelo "Abrir" com o livro fechado e o "Salvar como" para dentro do livro entravam como `.odt`. Agora a regra é uma função pura (`recentEntryFor`, `bookDirContaining` em `book_io.dart`), que sobe pelas pastas até a `.psitobook` ou a que tem um `livro.json`, e o `Workspace._addRecent` é o único jeito de pôr um arquivo nos recentes. O `RecentFiles` não sabe de livros: recebe a regra pelo `normalize` (Strategy por função), que o `Workspace` chama ao montar para limpar de uma vez o que já estava lá (grava só se mudou). O `_pendingRecent` virou uma lista: o motor responde ao abrir depois, e um segundo "abrir" seguido apagava o primeiro (o kit falso respondia na hora e escondia isso; ele ganhou o `holdOpens`).
- **Emenda (D-100): o arquivo segue o título.** Renomear um capítulo renomeia o arquivo, com o mesmo número (`chapter_files.dart`); ao abrir o livro, os fechados que não batem são acertados, e um arquivo que sumiu é achado pelo número. O número na frente passa a ser a identidade estável do arquivo, para quem olha a pasta. Renomear e apagar passam pelo `Workspace` (`renameChapter`, `removeChapter`), que fecha ou reabre a aba do capítulo antes. A aba mostra o título do capítulo.

## D-072 · A Estrutura leva ao título: a vista segue o cursor, e o salto conta as ocorrências

O Francisco viu que, num DOCX, clicar num título da Estrutura não levava até ele.

- **A causa principal: a vista não seguia o cursor.** O salto funcionava no motor: a busca selecionava o título, e a página da barra de status mudava. Mas o `DocumentView` só rolava sozinho na máquina de escrever. Fora dela, o cursor ia para longe e a tela ficava parada. O mesmo valia para o Localizar e para as setas na beira da página. O passo 2d da integração não pegou, porque conferia a página do motor, não a rolagem.
  - **Agora,** quando o cursor muda e sai da área, a vista rola até ele. Perto, só o bastante para caber, com uma margem de 16 px. Longe (mais de uma tela), com ele no meio.
  - Rolar com a roda não move o cursor, então não puxa a vista de volta. Trocar de aba guarda a rolagem da aba (D-054), sem saltar ao cursor.
- **A segunda causa: o salto parava no lugar errado.** A busca do texto do título, a partir do cursor, para no primeiro parágrafo com aquele texto. Isso pode ser um parágrafo que cita o título, outro título igual, ou "Cena 10" quando o título é "Cena 1" (o capítulo de teste tem os dois).
  - **Agora,** a cópia conta, para cada título, quantas vezes a chave de busca dele aparece no texto antes dele. O salto vai ao começo (`.uno:GoToStartOfDoc`, sondado na 24.2) e procura uma vez a mais que isso.
  - **A chave** é o texto do título como está no parágrafo, até a primeira tabulação ou quebra de linha, porque a busca do motor não acha pelo espaço que a Estrutura mostra. As notas de rodapé dentro do título ficam de fora.
  - As respostas dessas buscas não acendem o Localizar nem marcam as ocorrências.
- **Um travamento ao abrir, achado no meio:** o teste de ponta a ponta caiu uma vez com SIGSEGV em `getenv`, dentro do fontconfig, na thread do GTK. O motor definia o `LOK_ALLOWLIST_LANGUAGES` e o `SAL_LOG` com `setenv` na thread dele enquanto o GTK lia o ambiente, e o `setenv` com outra thread lendo derruba o processo. Os despejos de 22/11 eram parecidos.
  - **Agora,** o `main` do app chama o `pqk_prepare_environment()` antes de qualquer thread. No motor, o `setenv` sem sobrescrever não escreve nada quando a variável já existe, e continua lá para as ferramentas.
  - Depois disso, o fechamento passou 5 vezes em 5, mas uma falha às vezes não se prova com repetições.
- **Os testes:**
  - `fodt_test`: a chave, as ocorrências (com "Cena 10", um título repetido, a tabulação e a nota);
  - `fase2b_pages_test`: o salto manda o começo e a busca sem acender o Localizar, e a vista rola até o cursor longe, sem puxar de volta depois da roda;
  - integração, passo 2d: o título com mais ocorrências antes dele fica selecionado, exatamente ele.
- **Emenda (D-100): a vista só segue o cursor que a pessoa moveu.** Numa aba que reabre no motor, o cursor do abrir e o clique que o repõe não levam a página até eles (`cursorQuiet`, desligado na primeira ação da pessoa). A busca, a Estrutura, as setas e o ir ao comentário são ações da pessoa e continuam levando a página até o cursor. A vista nova (o zen, a Leitura, a cortiça, o painel Arquivo) nasce na rolagem do controlador e com o cursor dele.

## D-073 · O salvamento automático numa cópia de recuperação

Fase 3, Etapa 2. O motor roda dentro do processo: se o LibreOffice cai, o Quill cai junto, e perde-se o que não foi salvo.

- **A cópia é a do D-044:** o `exportCopy` em ODT, que não muda o documento, o caminho nem o "modificado". O motor grava, e o Dart só troca o nome do arquivo e escreve um JSON pequeno ao lado.
- **Onde:** `~/.config/psito-quill/recuperacao/`, uma pasta só do usuário (700), nunca ao lado do arquivo. Por aba: `<sessão>-<aba>.odt` e `<sessão>-<aba>.json`, com o arquivo de onde veio, o nome que a aba mostrava ("Dustland — A poeira", no livro) e a hora.
  - A sessão é um carimbo da hora de abrir o Quill, não o pid: o pid se repete depois de reiniciar o computador.
  - O motor grava ao lado (`.gravando.odt`), e só o `rename` troca a cópia. Uma queda no meio não estraga a cópia anterior, e uma gravação pela metade some ao listar.
- **Quando:** depois de uma alteração, conta 60 s. Se a pessoa digitou nos últimos 2 s, espera uma pausa de 2 s, porque a cópia ocupa a fila do motor e a tecla espera atrás dela. Sem alteração, não grava nada. O cronômetro é um `Timer` só, que não refaz a interface.
  - A sonda no `lok_script` (24/11): a cópia leva ~0,27 s no capítulo de 30 páginas e ~0,65 s num documento de 300 páginas (a primeira, ~1,6 s).
  - Sair de uma aba com alterações (trocar, ou abrir outra) grava a cópia dela na hora. Ela vai para a fila antes da troca, então é do documento certo.
  - "Alteração" é a digitação, um comando do motor pelo `uno` ou o "modificado" ligando. Se o "modificado" desligou (desfez tudo), a cópia sai: o arquivo já é o documento.
- **Quando sai:** salvar a aba, fechar a aba e sair do Quill apagam as cópias da sessão. Uma aba que fecha no meio de uma gravação não deixa cópia. Desligar a preferência também apaga as da sessão.
- **Recuperar:** o que sobra na pasta é de uma sessão que caiu. A tela inicial mostra "Recuperar arquivos" antes dos cartões, com o nome, a pasta e a hora de cada cópia. Mesmo com a preferência "documento em branco", o Quill abre na tela inicial quando há cópias.
  - **Recuperar** abre a cópia como um documento novo: sem arquivo, "(recuperado)" no nome e modificado até ser salvo, para fechar perguntar. Salvar sugere o nome e a pasta de onde veio, sem sobrescrever sozinho. A cópia abre no lugar e fica até a aba ser salva ou fechada, ou até a primeira cópia nova dela (que tem tudo).
  - **Descartar** pergunta antes e apaga. As cópias que a pessoa não escolheu ficam para a próxima vez: nenhuma sai sem ela decidir.
- **A preferência:** Preferências › Geral › Salvamento automático, ligada por padrão. O `--bench` não grava cópias.
- **A memória:** nada novo fica na memória além de um `Timer` e de um mapa das gravações na fila (uma por aba, no máximo). O texto vai do motor para o disco sem passar pelo Dart. O `tool/ab.py` não foi rodado: o `--bench` não liga a recuperação, e a cópia em si é o mesmo `saveAs` das cópias do D-044, que o motor solta ao terminar.
- **Os testes:**
  - unidade, `recovery_test`: a pasta (as sessões, a gravação pela metade), o intervalo e a pausa, salvar e fechar, trocar de aba, desfazer tudo, desligar, a aba que fecha no meio, recuperar (o documento novo, o nome sugerido, a cópia que sai), descartar e sair;
  - widget, `fase3_recovery_test`: a lista na tela inicial, o nome para o leitor de tela, Recuperar e o "(recuperado)" no título, e Descartar com a pergunta;
  - integração, passo 23: a cópia do motor é um ODT com o texto novo, o documento segue no mesmo arquivo e modificado, e a cópia recuperada abre editável, sem arquivo.

## D-074 · O papel escuro desenhado pelo Quill: a luminosidade invertida, o tom mantido

O Francisco viu, no modo escuro, o texto de um DOCX quase sumir no papel escuro, e os cartões de estilo da faixa também.

- **A causa:** o esquema escuro do LibreOffice (`PsitoQuillEscuro`) só troca a cor do texto **automático**. Esse DOCX pinta o corpo com uma cor fixa (um cinza-escuro), que fica escura no papel escuro. Os títulos vermelhos apareciam porque o vermelho é claro o bastante.
- **As opções, sondadas no `lok_script` (24/11):**
  - a opção do LibreOffice "cor automática para o texto na tela" (`Accessibility/IsAutomaticFontColor`) clareia o cinza, mas apaga todas as cores: o vermelho dos títulos foi a 0 pixels;
  - **a escolhida, pelo Francisco:** o motor pinta o papel claro, e o plugin nativo inverte a luminosidade de cada ladrilho mantendo o tom.
- **A conta** (`LokEngine::invertPixels`, ao copiar o ladrilho para a vaga, na thread do kit):
  - a luminosidade de cada pixel vai por uma reta: a do papel claro do motor vira a cor do papel do tema escuro, e o preto vira a tinta do tema;
  - a diferença de cada canal para a luminosidade é somada de volta, então o tom fica: o vermelho escuro vira um vermelho claro, e o cinza-escuro, um cinza-claro;
  - os pixels transparentes (fora das páginas) não mudam, e os meio transparentes são tirados do pré-multiplicado e postos de volta.
  - Com o documento de teste: o papel virou o do tema, o cinza #333 virou ~#ccc e o vermelho #c00000 virou ~#ff8080.
- **Os temas:** um tema escuro pede ao motor o esquema do tema claro irmão (o Escuro pede o Claro; o Alto contraste escuro, o Alto contraste claro) e liga a inversão com o papel e a tinta dele (`enginePaper`, `pqk_set_paper_invert`). Os temas claros não invertem. O modo zen com o papel escuro usa o tema Escuro e vem junto.
- **Os cartões de estilo da faixa** usam a mesma conta em Dart (`PaperInvert.apply`), para mostrar a cor como a página mostra.
- **O preço:**
  - as imagens do documento também ficam invertidas no modo escuro (como num "modo leitura escura" de navegador). O arquivo não muda;
  - o ondulado da ortografia vem invertido junto (um vermelho mais claro).
  - **A memória:** nenhuma; a tabela tem 768 bytes. A conta é um laço sobre os 65.536 pixels de cada ladrilho pintado, na thread do kit, depois do `paintTile` do motor (que custa muito mais).
- **Os testes:** `paper_invert_test.cc` (o papel, a tinta, o cinza, o vermelho, o transparente e o meio transparente), `paper_invert_test.dart` (a mesma conta em Dart e o mapa dos temas) e o `fase2b_a11y_test` (o tema escuro manda o esquema claro e a inversão).

- **Emenda (Etapa 9, D-105):** o `enginePaper` parte da família, sem id escrito à mão: o escuro pede ao motor o esquema do claro da mesma família e inverte a partir do papel dele. O Sépia escuro inverte do papel do Sépia claro, e não do branco. Os esquemas do perfil são oito (`PsitoQuill*`), regravados uma vez cada.

## D-075 · A página do livro: o cabeçalho, os campos, a hifenização e a capitular, e os estilos mudados pela cópia

A Fase 3, Etapa 3. Os itens vieram do OnlyOffice (os prints do Francisco): o cabeçalho e o rodapé, o número da página e os campos, a primeira página e as pares diferentes, a hifenização, a capitular e as quebras.

- **O que a 24.2 faz pelo `.uno:`** (sondado no `lok_script`, 24/11):
  - `.uno:InsertPageHeader` e `.uno:InsertPageFooter` com `{"On":true}` e **sem** o nome do estilo ligam em todos os estilos de página, e o cursor vai para o cabeçalho. Com o nome do estilo (`PageStyle`), não fazem nada;
  - `.uno:JumpToHeader` e `.uno:JumpToFooter` levam o cursor até ele;
  - os campos: `.uno:InsertPageNumberField`, `.uno:InsertPageCountField`, `.uno:InsertDateField` e `.uno:InsertTimeField`;
  - a hifenização de um parágrafo: `.uno:SetHyphenZone` com o booleano (formatação direta);
  - `.uno:InsertColumnBreak` funciona.
- **O que não funciona pelo `.uno:`:**
  - com `On:false`, o motor abre a janela "apagar o cabeçalho?" e o LOK trava;
  - `.uno:Hyphenate` trava (a janela da hifenização);
  - `.uno:FormatDropcap` com argumentos que ele não conhece também trava, e sem eles abre a janela;
  - `InsertBlankPage`, `InsertSection`, `InsertBreak` e `InsertTitleField` não fazem nada na 24.2. A página em branco são duas quebras de página.
- **O caminho que sobra: mudar os estilos pela cópia** (`style_patch.dart`, `PageFormat.patchStyles`):
  1. o motor grava a cópia FODT do documento, a mesma do D-044;
  2. o Dart, num isolate, tira o texto dela (`stylesOnly`: o capítulo de 30 páginas vai de ~1 MB a ~30 KB) e muda só o XML que precisa;
  3. o motor converte o FODT para ODT (`KitConverter`, D-071), porque o `.uno:LoadStyles` não lê o FODT;
  4. o `.uno:LoadStyles` com os tipos (`Flags`: parágrafo 1, página 4) e a sobrescrita (16) carrega os estilos por cima. Como a cópia tem todos os estilos do próprio documento, os outros voltam iguais.
  - **A vista certa** (achado na integração): o `postUnoCommand` despacha pelo quadro "atual" do LibreOffice, que é global. Depois da conversão (o motor abre o FODT oculto, salva e fecha), esse quadro deixa de ser o do documento, e o `LoadStyles` não fazia nada, em silêncio. Agora o `LokEngine` guarda a vista de cada documento ao abrir (`getView`) e chama o `setView` ao ativar uma aba e antes de cada `postUnoCommand` e `getCommandValues` (`focusView`). Isso também protege as abas (D-054) e o documento oculto do dicionário (D-069).
  - Uma cópia a mais, depois do `LoadStyles` na fila, diz quando ele terminou, e refaz a Estrutura, os estilos e o estado da página (`FodtSnapshot.page`, `parsePageSetup`). As cópias temporárias são apagadas.
  - **O tempo:** a cópia ODT do capítulo de 30 páginas leva ~0,27 s, e a de 300 páginas ~0,65 s. Somado à cópia FODT, uma mudança leva perto de 1 s num livro grande. Não é para digitar, mas é aceitável para um botão.
  - **O preço:** essas mudanças não passam pelo desfazer do motor (o `LoadStyles` não entra no Ctrl+Z). O caminho certo é a API UNO, que o LOK não expõe sem um script Basic ou Python, e eles estão desligados no perfil por privacidade e segurança.
- **As mudanças:**
  - **desligar o cabeçalho (ou o rodapé):** tira o bloco de todos os estilos de página, com as versões da primeira página e das pares, e o espaço dele no leiaute;
  - **a primeira página diferente:** um `style:header-first` (e `footer-first`) vazio onde houver cabeçalho;
  - **as pares diferentes:** um `style:header-left` que começa igual ao das ímpares;
  - **a hifenização do documento:** liga no estilo padrão de parágrafo e nos estilos que a desligavam por conta própria, menos os títulos (os de nível de estrutura), que não se hifenizam;
  - **a capitular** é do parágrafo, e o Writer só a muda pelo estilo ou pela janela. Então o Quill cria um estilo filho do estilo do parágrafo, "Corpo de texto · capitular 2", com a capitular, e o aplica. Tirar a capitular volta ao estilo de base. O estilo fica no documento.
  - O nome do estilo pai sai da própria cópia (`paragraphStyleXmlName`), porque o LibreOffice guarda as letras com acento no nome do XML ("Citação") e codifica o resto ("Text_20_body").
- **A interface:** a aba Inserir ganhou os grupos Páginas, Cabeçalho e rodapé, Notas, Links e Tipografia; a aba Layout, a Hifenização. Tudo também no menu Clássico 97 (Inserir e Formatar).
- **Os testes:** `style_patch_test.dart` (o XML de cada mudança), `fase3_page_test.dart` e o passo 24 da integração (ligar, mudar e desligar no motor real, e o ODT salvo).
- **Nota (01/12/2026, a Etapa 6 dos ajustes, M6): o `patchStyles` não deixa ladrilhos velhos.** A suspeita do M6 (a capitular desenhada errado) era que o `LoadStyles`, como o `ChangeTheme`, não invalidasse as linhas de baixo. As sondas `m6-capitular` e `m6-outros` (o `dump` dos ladrilhos logo depois e depois de um `repaint`) e a integração (`revision_and_paste_test`, a tinta de cada ladrilho antes e depois de um `repaintAll` forçado, e o invariante da tela) dão os mesmos pixels na capitular de 2 e de 3 linhas, em tirar o cabeçalho, na primeira página diferente e na hifenização do documento. O motor desenha a capitular certa, e o cursor da linha 2 fica à direita da letra. **Por isso o `patchStyles` não ganhou um `repaintAll`.** Duas esquisitices do LibreOffice ficam anotadas: com o cursor antes da letra grande, ele tem a altura das linhas da capitular, e a seta para baixo não sai dali (a direita anda).

## D-076 · O PDF, a impressão, as notas, os links e os caracteres especiais

A Fase 3, Etapa 4.

- **O PDF:** a cópia do D-044 no formato `pdf` (`exportTo`), com a janela de onde gravar (`pickExportPdf`). Os títulos viram marcadores do PDF, como o motor faz.
- **Imprimir (Ctrl+P):**
  - o motor grava um PDF temporário, e o plugin nativo abre a janela de impressão do GTK (`GtkPrintUnixDialog`, sem bloquear) e manda o PDF pronto à impressora (`GtkPrintJob`, `pqk_print_pdf`). O resultado volta como `PQK_EVENT_PRINTED` ("ok", "cancelado" ou o erro), e o PDF é apagado em todos os caminhos;
  - **o preço:** a janela não tem prévia, porque o GTK só mostra a prévia quando ele mesmo desenha as páginas. Uma impressora que não aceita PDF recebe um aviso.
  - A impressão é local (a fila do CUPS), sem rede do Quill.
- **As notas:** `.uno:InsertFootnote` (Ctrl+Alt+F) e `.uno:InsertEndnote` (Ctrl+Alt+D), os atalhos do Word. `.uno:JumpToFootnoteOrAnchor` vai do número ao texto e de volta.
- **Os links:**
  - **inserir e trocar:** `.uno:SetHyperlink` com o texto e o endereço; tirar: `.uno:RemoveHyperlink`;
  - **saber se o cursor está num link:** o callback 7 (`LOK_CALLBACK_HYPERLINK_CLICKED`) não chegou nas sondas. O que funciona é ligar o `LOK_FEATURE_VIEWID_IN_VISCURSOR_INVALIDATION_CALLBACK` no `LokEngine::init`: o callback 1 passa a ser um JSON com o `hyperlink` do cursor (`parseCursorLink`, `DocumentController.link`);
  - **Ctrl+clique:** como no Word. Um clique simples leva o cursor; se ele parar num link, o Quill **pergunta antes de abrir** ("Abrir o link?", com o endereço) e só então chama o `xdg-open`. Senão, faz a seleção da frase de sempre (o clique triplo do motor). O Quill não abre nada sozinho;
  - **só a web e o e-mail** (`http`, `https`, `mailto`). Um link `file:` levaria o `xdg-open` a rodar um script ou um `.desktop` do disco, então ele não abre, com um aviso.
- **Os caracteres especiais:** uma janela com os 46 mais usados num livro (o travessão, as aspas curvas, as reticências, o espaço sem quebra, o hífen opcional, as setas, os símbolos), com a busca pelo nome sem acento. A lista é fixa e pequena, sem a tabela Unicode inteira (que pesaria na memória e não ajuda quem escreve).
- **As aspas curvas e o travessão automáticos:** o autocorrigir do LibreOffice só age nas teclas, e o texto do IME chegava como `LOK_EXT_TEXTINPUT`, que ele não vê. Agora um caractere confirmado sozinho, sem pré-edição, vai ao motor como tecla (`postKey`). A composição do IME (`´` + `a`) continua pelo `TextInput`. Com uma imagem selecionada, a letra continua como texto: o Writer ignora a tecla nesse caso, e o texto tira a seleção e digita (o passo 21 da integração pegou isso). O "completar palavras" do LibreOffice ficou desligado no perfil, porque com as teclas ele passaria a sugerir no meio do texto.
  - **A memória** (`tool/ab.py f546027`, mediana de 3, 24/11): abrir, rolar e a latência da tecla ficaram iguais, mas **depois de digitar a memória anônima subiu +8,9 MB**. É o autocorrigir do motor, que só acorda com as teclas e carrega as regras dele: no `lok_script`, 60 palavras digitadas como teclas custam +2,6 MB de memória anônima (+5,7 MB de RSS) a mais que como texto. O resto deve ser ruído (só rolar variou +3,4 MB). **Aceito:** a outra saída seria o Quill fazer as aspas e o travessão sozinho, sem o custo, mas ele não sabe a letra antes do cursor depois de um clique no meio do texto, e a aspa de abrir e a de fechar sairiam trocadas.
- **Os testes:** `fase3_page_test.dart` (a impressão, a nota, o caractere especial, a janela do link, a pergunta e o `file:` recusado), o `document_view_test` (a letra vai como tecla) e o passo 24 da integração (a nota, o link no cursor, o ODT e o PDF).
- **Emenda (30/11/2026, a Etapa 1 dos ajustes, A2): o clique leva o Shift e o Alt ao motor; o Ctrl fica com o Quill.** O `DocumentView._pointer` manda o modificador do VCL (`vclModifiers`, em `vcl_keys.dart`, o mesmo do `vclKeyFor`) no `down`, no `move` e no `up`, e o Writer estende a seleção com o Shift (sondado com o `lok_script`, que ganhou o passo `mouse`: a seleção chega pelo callback 2). O Ctrl não vai: o Ctrl+clique continua sendo o link e a frase deste D-076, e o motor seguiria o link sozinho. Os cliques sintéticos do controlador (o `goToComment`, o `goToChange` e o menu de contexto) seguem sem modificador, mesmo com o Shift preso. **Fora do escopo:** as alças da imagem (`setGraphicSelection`) não aceitam modificador no LOK.

## D-077 · O ícone, os pacotes, o CI e as versões

Como no Psito Player (o mesmo modelo de scripts e de workflows).

- **O ícone:** gerado no Gemini (`assets/icon/icon-source.jpg`: uma pena sobre um livro aberto, no azul-marinho do tema claro) e vetorizado em quatro camadas de cor com o potrace (`tool/vectorize_icon.py` → `icon.svg`, 13 KB). Os PNGs de 48 a 512 px saem do SVG (`tool/render_icons.py`) e vão para o `hicolor` de cada tamanho, junto com o SVG.
  - **Trocado em 24/11:** o Francisco preferiu outra versão: a pena azul-clara sobre o livro aberto creme, num quadrado arredondado azul-marinho com borda escura. O `vectorize_icon.py` agora recorta a margem branca da imagem, faz a borda e o fundo como dois retângulos arredondados medidos nela (a borda de 16 px e o raio de 175 px) e traça o creme e o azul. O `icon.svg` tem 9 KB, e o ícone fica transparente em volta do quadrado.
- **Os pacotes** (`tool/build-deb.sh`, `build-rpm.sh`, `build-tarball.sh`, com os arquivos montados pelo `stage-package.sh`):
  - o bundle inteiro em `/usr/lib/psito-quill`, o `/usr/bin/psito-quill`, o atalho `org.psito.quill.desktop` (ODT e DOCX) e o ícone;
  - **o motor é o LibreOffice do sistema**, aberto por `dlopen`: o ldd não o mostra, então a dependência vai à mão (`libreoffice-writer >= 24.2`, no Debian `4:` e no Fedora `1:`). O fontconfig, o GTK, a GLib 2.80 (o símbolo do Ubuntu 24.04 do CI), o EGL e o GLES também. O dicionário pt-BR é recomendado, não exigido;
  - **o Fedora** põe o LibreOffice em `/usr/lib64/libreoffice/program`. O `libreOfficeProgramDir()` procura os dois lugares;
  - **o Lua vai no bundle:** a VM do Fedora mostrou que o plugin não carregava lá, porque ele pedia a `liblua5.4.so.0` (o nome do Debian), e o Fedora tem a `liblua-5.4.so`. Agora a `liblua5.4.so.0` da build (265 KB, só libc e libm) vai em `lib/` ao lado do plugin (`psito_quill_kit_bundled_libraries`, com o rpath `$ORIGIN` no plugin), e os pacotes não dependem do Lua da distribuição. A memória é a mesma: a biblioteca já era carregada. A licença (MIT) vai em `LUA-LICENSE`;
  - **sem Windows:** o plugin do motor é só Linux (o LibreOfficeKit do sistema, o GTK e a impressão do GTK). O Player tem o instalador do Inno Setup porque o Flutter dele não depende de nada do sistema.
- **O teste nas VMs** (`tool/vm-test.sh <imagem-de-nuvem> <pacote>`): uma cópia descartável da imagem de nuvem, com o cloud-init e uma chave só da VM. O apt ou o dnf instalam o pacote e resolvem as dependências, o atalho passa no `desktop-file-validate`, o ldd não acha biblioteca faltando, e o `psito-quill --bench` abre o `capitulo-30p.docx` num Xvfb pelo motor do sistema (abrir, rolar, digitar, negrito, salvar, o papel escuro e o Lua). Depois, remove.
  - **Os resultados** (24/11, o pacote 0.11.0): o Ubuntu 24.04 (LibreOffice 24.2.7), o Debian 13 (25.2.3) e o Fedora 43 (25.8.7) instalaram, abriram o capítulo (~400 ms para abrir, ~500 ms até o primeiro ladrilho, num Xvfb sem GPU) e removeram. O motor mais novo que o 24.2 das medições passou no `--bench` inteiro, mas a interface não foi conferida à mão nele.
  - O `--bench` passou a tornar absolutos os caminhos que recebe: com um caminho relativo, o motor não abria nem salvava.
- **O CI** (`.github/workflows/ci.yml`, Ubuntu 24.04, com o LibreOffice 24.2 do próprio Ubuntu):
  - `check`: o `flutter analyze`, as traduções geradas iguais aos `.arb`, a unidade e o widget, o GoogleTest e a build de release;
  - `integration`: o `integration_test` com o motor real e o `fechar-test.sh`, num Xvfb com o Openbox (o teste fecha a janela pelo gerenciador de janelas);
  - `release`: o semantic-release, só no push da `main`, depois dos dois;
  - `packages` (`packages.yml`, também à mão por `workflow_dispatch`): o .deb, o .rpm e o tar.gz anexados à release.
- **As versões** são do semantic-release (`.releaserc.json`): os commits seguem o **Conventional Commits** (`feat:` sobe o minor, `fix:` e `perf:` o patch, `BREAKING CHANGE` o major; `docs:`, `ci:`, `chore:`, `test:` e `refactor:` não geram versão). A descrição continua em português. O commit da versão (`chore(release): x.y.z [skip ci]`) volta para a `main` com o `pubspec.yaml`.
- **As tags retroativas:** os commits de antes não seguiam a convenção, então as tags foram postas à mão, como o semantic-release teria feito se cada um tivesse o tipo certo (as datas das tags são as dos commits):

  | tag | commit | tipo |
  |---|---|---|
  | v0.1.0 | c526f52 | feat: a prova do motor (Fase 0) |
  | v0.2.0 | 1413dbb | feat: o editor básico (Fase 1) |
  | v0.3.0 | 39f468d | feat: a formatação (Fase 2) |
  | v0.4.0 | dfb7498 | feat: a nova interface, Etapas 0 a 7 (Fase 2B) |
  | v0.5.0 | c513a6b | feat: os trilhos e o Localizar com a lista |
  | v0.6.0 | 6370706 | feat: a barra de status, os bastidores e a aba Exibir |
  | v0.7.0 | 595937f | feat: ocupado sem janelas |
  | v0.8.0 | cd31c5f | feat: a acessibilidade |
  | v0.8.1 | c0508ea | perf: o primeiro ladrilho antes da cópia (D-068) |
  | v0.8.2 | 6c15c87 | perf: o dicionário na tela inicial (D-069) |
  | v0.8.3 | fa3e6da | fix: a página não cresce com a interface (D-070) |
  | v0.9.0 | 59e1262 | feat: o livro, o importador e o fichário (D-071) |
  | v0.9.1 | 2b92b41 | fix: a Estrutura leva ao título; o ambiente antes das threads (D-072) |
  | v0.10.0 | f546027 | feat: o salvamento automático (D-073) |
  | v0.11.0 | 970e8ad | feat: a página do livro, o PDF, a impressão, as notas e os links (D-074 a D-076) |

  Os commits só de documentação (a licença, os planos, o fecho da Fase 2B) não ganharam versão. O `pubspec.yaml` passa a 0.11.0, e o primeiro `feat:` depois disso sai como 0.12.0, já com os pacotes.
- **Ainda não:** o repositório APT e DNF no GitHub Pages, como o do Player. Ele precisa de uma chave de assinatura própria do Quill (o segredo `APT_SIGNING_KEY`), que é do Francisco criar.

## D-078 · A sonda do LibreOfficeKit no Windows

O Francisco perguntou pela versão Windows (24/11). O plugin do motor é só Linux (D-077), e antes de portar era preciso saber se o LibreOffice comum do Windows serve de motor pelo LibreOfficeKit.

- **A sonda** (`tool/windows-probe/lok_win_probe.cc`, compilada no Linux com o MinGW num contêiner, `build.sh`): sem Flutter e sem nada do Quill, faz o que o plugin faz. Liga o motor com um perfil próprio, abre o `capitulo-30p.docx`, desenha ladrilhos, digita por teclas e pelo texto do IME, liga o negrito e espera o estado, pede as fontes e salva em ODT e PDF. Ela conta os callbacks por tipo.
- **Onde:** a VM de Windows do Player, numa camada qcow2 por cima do disco dele (`~/vms/psito-quill-windows`, o disco do Player não muda), com o LibreOffice 25.8.7 oficial (o MSI da The Document Foundation, conferido pelo SHA-256), instalado em silêncio.
- **O que funciona no Windows:**
  - o `lok_init_2` acha o `mergedlo.dll` sozinho (o `LibreOfficeKitInit.h` já tem o caminho do Windows): ~1,1 a 2,1 s para ligar;
  - abrir o DOCX (~3,2 a 4,5 s na VM, contra ~0,6 s no Linux), o tamanho, os ladrilhos (o texto certo, com as fontes; ~25 a 40 ms o primeiro);
  - as teclas e o texto do IME entram ("ção" com acento), o negrito volta pelo estado (callback 8), as fontes (27 KB de JSON), o ODT e o PDF.
- **O que não funciona:** **o motor não manda nenhuma invalidação de ladrilho** (o callback 0) no Windows, nem depois de digitar, nem com a área visível e o zoom do cliente como o Quill faz, nem chamando o motor de novo por 5 s. O texto muda (o ladrilho desenhado de novo tem outra tinta), mas o aviso não vem. No Linux, a mesma sonda recebe a invalidação, e o `--bench` do D-077 mediu a tecla até o ladrilho no LibreOffice 25.8 do Fedora. Então é do LibreOfficeKit no Windows, não da versão.
  - **Por que pesa:** o Quill inteiro redesenha pela invalidação (a `TileCache`, D-005): sem ela, a página não mudaria ao digitar.
- **As saídas, se o Windows for adiante:**
  1. **redesenhar sem o aviso:** depois de cada tecla, comando ou estado, o Quill pede de novo os ladrilhos da tela a partir do parágrafo do cursor (o callback 1 chega). Custa CPU (~25 ms por ladrilho na VM, 72 na tela) e pode perder mudanças fora da tela (um título que muda a numeração);
  2. **descobrir por que o Windows não manda:** ler o `desktop/source/lib/init.cxx` e o fluxo das invalidações no Windows (o Collabora Office para desktop usa o LOK no Windows, com builds próprios), e ver se uma opção ou um build do LibreOffice resolve;
  3. **ficar só Linux.**
- **Fica como está:** o Quill continua só Linux até o Francisco decidir. O resto do porte (as texturas do Flutter no Windows, a impressão, as fontes, o perfil, as travas) não foi começado.

### D-078, continuação · Como o Collabora faz no Windows (24/11)

- **O caminho da invalidação no LibreOffice 25.8** (`desktop/source/lib/init.cxx`, `sw/source/core/view/viewsh.cxx`): o Writer junta os retângulos em `AddPendingLOKInvalidation`. O `CallbackFlushHandler` esvazia tudo num `PostUserEvent`, e o `SwViewShell::FlushPendingLOKInvalidateTiles` chama o `vcl::Window::Invalidate`. Depois, o `SwEditWin::LogicInvalidate` chama o `SfxLokHelper::notifyInvalidation`. A fila só passa a invalidação que cai dentro da área já pintada pelo cliente (`m_aPaintedTiles`). Não há nenhum `#ifdef _WIN32` nesse caminho.
- **A hipótese da área pintada caiu:** a sonda ganhou um ladrilho que cobre o documento inteiro (`PROBE_PINTAR_TUDO=1`) e teclas no começo do documento. Mesmo assim, chegaram 0 invalidações. As outras chegam pela mesma fila (o cursor, o estado e a seleção), então a fila roda. É o Writer que não chama o `notifyInvalidation` no Windows, ou chama durante uma pintura (o `isTiledPainting` descarta).
- **A diferença do Windows:** o LibreOffice oficial do Windows não tem o plugin headless (svp). O `SAL_USE_VCLPLUGIN=svp` do `lo_initialize` não vale lá, e o motor usa o `vclplug_win`, com janelas Win32 de verdade, escondidas. Uma janela de verdade pinta sozinha (o `PaintImmediately` do `ImplEndAction` vira um `WM_PAINT`), e o svp não. O LOK foi feito e testado sobre o svp.
- **O Collabora não usa o LibreOffice oficial no Windows.** O Collabora Office para Windows (CODA-W) compila o próprio motor com `--with-distro=CODAWindows` (`distro-configs/CODAWindows.conf` no ramo `distro/collabora/co-26.04`):
  - `--enable-headless`: o svp também no Windows, com cairo, fontconfig e freetype compilados junto, sem o `vclplug_win`. Veio do commit `fbcabd7e2d` do Tor Lillqvist (02/2025), que também está no `master` do LibreOffice, mas a configuração oficial do Windows (`LibreOfficeWin64.conf`) não liga;
  - `--enable-lok-always-active`, `--enable-cairo-rgba`, `--disable-skia`, `--disable-opengl`;
  - o build é o Visual Studio com o MSYS2, dentro do repositório `online` (o motor está em `engine/`).
- **O que isso muda nas saídas:** a saída 2 vira "usar um motor headless no Windows", em vez do LibreOffice instalado. Há dois jeitos:
  - **o motor do Collabora:** o snapshot do Collabora Office para Windows (`CollaboraOffice-Winx64-26.04.6.2-138.zip`, 364 MB, MPL) traz o motor headless junto. Um teste barato é apontar a sonda para a pasta `program` dele. Se a invalidação chegar, a causa é o `vclplug_win`. O Quill então levaria o motor no instalador (centenas de MB), porque o usuário não teria ele instalado;
  - **compilar o nosso:** o LibreOffice com `--enable-headless` no Windows, pelo CI. São horas de build e um motor nosso para manter.
- **O teste com o motor do Collabora (24/11), parado no meio:** o snapshot `CollaboraOffice-Winx64-26.04.6.2-138.zip` (364 MB, SHA-256 `29522bbb…0e9d8f`; o site não publica checksum) traz o `mergedlo.dll` headless, com o `cairo.dll` e sem o `vclplug_win`. Na VM, ele não carrega: o Windows devolve o erro 1114 (a inicialização da DLL falhou). As dependências carregam uma a uma, e o `COConvert.exe` do próprio zip falha igual. O registro do Windows mostra o motor quebrando dentro do `MSVCP140.dll` 14.29 da VM, um runtime do Visual C++ velho demais para um motor compilado com um Visual Studio recente. O teste pede o `VC_redist.x64.exe` atual, e o Francisco preferiu parar aqui. **A pergunta "o motor headless manda a invalidação no Windows?" fica sem resposta.** Se o Windows for adiante com esse motor, o instalador do Quill também leva o runtime do Visual C++.
- **Com o runtime novo (24/11):** o Francisco autorizou o `VC_redist.x64.exe` da Microsoft (25 MB; o SHA-256 `cc0ff0eb…b713b` bate com o da URL de download, e a assinatura Authenticode é válida, da Microsoft Corporation). Instalado na VM, o `MSVCP140.dll` foi a 14.44, e o `mergedlo.dll` do Collabora carrega. Mas o `lok_init_2` não liga o motor: **o Collabora trocou o LibreOfficeKit pelo COKit.**
  - A entrada é `cokit_hook_2` (não `libreofficekit_hook_2`), e o cabeçalho é `engine/include/COKit/COKit.hxx`, no repositório `online` (o motor do ramo `distro/collabora/co-26.04` do LibreOffice ainda era LOK; o do snapshot 26.04.6.2 já não é).
  - O COKit não é uma tabela de funções em C, como o LOK: é uma interface C++ com métodos virtuais que devolvem `std::string` e `std::vector`. Só fala com quem é compilado pelo MSVC, com a mesma STL. A sonda (MinGW) não serve, e o plugin do Quill precisaria de uma camada própria para o COKit no Windows, separada da do LOK no Linux.
  - O `COConvert.exe` do zip abre o fontconfig e sai com -1, sem gerar o PDF. Não foi investigado.
  - **Ainda sem resposta:** se o motor headless manda a invalidação no Windows. O próprio app do Collabora desenha pelas invalidações, o que sugere que sim, mas não foi medido.
- **Decisão (24/11, Francisco):** o Quill segue **só Linux**. O Windows fica registrado para depois (o `PLANO.md`, seção 10, "Depois"), e provavelmente vai pedir algo mais elaborado: um motor headless próprio ou o COKit do Collabora, com uma camada nativa e um instalador próprios. O que vale guardar para essa hora:
  - a sonda (`tool/windows-probe/`) e o `build.sh` (MinGW num contêiner), que servem para o LibreOffice oficial;
  - a VM de teste (`~/vms/psito-quill-windows`, uma camada por cima do disco do Player), já com o LibreOffice 25.8.7, o runtime do Visual C++ 14.44 e o snapshot do Collabora em `C:\Users\psito\co`;
  - para o COKit, a sonda precisa ser reescrita em C++ e compilada pelo MSVC.

## D-079 · As cenas: o estilo "Cena", o fichário, nova cena, dividir e juntar

A Etapa 5 da Fase 3. O Francisco decidiu (24/11) que os separadores dos manuscritos ("* * *") viram o estilo "Cena", em vez de só serem reconhecidos.

- **O separador de cena** é um parágrafo no estilo de parágrafo "Cena" (ou num automático filho dele, que é como o LibreOffice grava a formatação direta).
  - O estilo é centrado, sem recuo, com 0,42 cm em cima e embaixo, e preso ao parágrafo seguinte. Ele é filho do "Padrão", para usar a fonte do livro.
  - O texto do separador é livre. A cena nova usa "* * *".
  - O que se reconhece como separador solto: só asteriscos, cerquilhas ou o asterismo, com espaços, até 16 caracteres ("* * *", "***", "#", "⁂").
- **O importador converte:** no corte do manuscrito (`fodt_split.dart`), cada parágrafo separador passa para o estilo "Cena", e o estilo entra no cabeçalho de todos os capítulos. A janela do importador diz quantos separadores vão virar cena.
- **"Converter os separadores em cenas"**, para os capítulos que já estão no livro (os da Etapa 1) e para qualquer documento:
  - a cópia conta os separadores soltos;
  - o estilo vem pela cópia (D-075), se faltar;
  - uma busca por expressão regular com "Selecionar tudo" pega todos, e um `StyleApply` vale para todos (sondado na 24.2). Entra no Ctrl+Z.
- **As cenas** saem da cópia do documento (`odfScenes`, na leitura do D-044) e do `content.xml` dos capítulos fechados, lido com as palavras.
  - Cada cena tem o começo do primeiro parágrafo de texto (até 80 caracteres) e a chave do salto.
  - A cena antes do primeiro separador entra se tiver texto. Um capítulo sem nenhum separador não lista cenas.
  - Um separador vazio não conta, porque a busca não o acharia.
  - **No `content.xml`, o "Cena" não vem declarado** (os estilos com nome ficam no `styles.xml`). Ele conta pelo nome; achado na integração.
  - O `livro.json` guarda o começo de cada cena (`cenas`) junto das palavras. O fichário mostra as cenas dos capítulos fechados sem abri-los: uns 80 bytes por cena.
- **O fichário:**
  - as cenas ficam embaixo do capítulo, recuadas, com o número e o começo do texto;
  - as do capítulo da tela vêm da cópia, ao vivo, e começam à mostra. O fichário aberto liga a cópia nas pausas da digitação, como a Estrutura (D-047);
  - as dos outros capítulos vêm do `livro.json` e começam escondidas. A seta ou → mostra, e ← esconde (numa cena, volta ao capítulo);
  - o clique (ou Enter) numa cena abre o capítulo e salta. Num capítulo que ainda vai abrir, o salto espera a cópia dele;
  - arrastar ignora as linhas de cena. Elas vão com o capítulo delas, e soltar entre as cenas de outro cai depois dele.
- **O salto** vai ao começo e procura o texto do separador, contando as ocorrências antes dele, como a Estrutura (D-072). A primeira cena vai ao começo do documento.
- **Nova cena** (Inserir e menu Livro): no fim do parágrafo do cursor, um separador "* * *" no estilo "Cena" e um parágrafo vazio embaixo, com o cursor nele. O estilo vem pela cópia, se faltar.
- **Tudo por comandos, nunca por teclas:**
  - o LOK põe a tecla numa fila do motor e roda o comando `.uno:` na hora. O Enter mandado antes de um `.uno:GoUp` chegava depois dele, e o estilo caía no parágrafo de texto;
  - a integração achou isso. O `lok_script` não mostrava, porque espera entre os passos;
  - agora vão o `.uno:InsertPara`, o `.uno:InsertText` e o `.uno:SwBackspace`, sondados na 24.2.
- **Juntar com o próximo capítulo** (menu Livro, com confirmação):
  - o `.uno:InsertDoc` com o arquivo do próximo insere o texto dele no fim, num parágrafo novo, sem janela. Os estilos, as notas (renumeradas) e as imagens vêm junto, e entra no Ctrl+Z;
  - o capítulo da tela é salvo, e o arquivo do próximo vai para a lixeira do livro;
  - um próximo aberto numa aba fecha antes; se ele tem alterações, não junta.
- **Dividir o capítulo aqui** (menu Livro):
  - um marcador no cursor (o `.uno:InsertBookmark` com o nome não abre janela) e a cópia;
  - o Dart corta a cópia no marcador (`chapter_cut.dart`): sai o texto antes dele, e os elementos em volta (o parágrafo, um negrito, uma lista) são reabertos no começo. As declarações vão inteiras;
  - o motor salva o resto como o capítulo novo, logo depois do da tela. O nome é o título que abre o resto, ou "<capítulo> (continuação)";
  - no capítulo da tela, o motor apaga do cursor ao fim (o `.uno:EndOfDocumentSel` e o `.uno:Delete`), tira o marcador e salva. Se o cursor estava no começo de um parágrafo depois de outro, o vazio que sobra sai pelo `.uno:SwBackspace` (depois de uma tabela, não);
  - **com texto selecionado** (como depois do salto a uma cena), o marcador vira um intervalo. O corte cai no começo dele, e a seleção sai junto com o resto;
  - **no separador de uma cena,** o capítulo novo começa na cena, sem o separador. Juntar depois não devolve o separador (as duas cenas viram uma);
  - sem texto antes ou depois do cursor, não divide, e o marcador sai. Se o motor não grava o capítulo novo, nada muda no da tela;
  - a tela trava enquanto isso (o `BusyKind.working`, D-066), para uma tecla não cair entre a cópia e o corte;
  - **o Ctrl+Z** desfaz o corte no capítulo da tela, mas o capítulo novo fica: o texto aparece nos dois.
- **A medida** (`tool/ab.py afa5d3b`, a build de release, 3 rodadas alternadas, a mediana; o `capitulo-30p.docx` avulso, sem livro nem cenas):
  - **a primeira rodada deu +5,7 MB de memória anônima depois de digitar.** A leitura das cenas, que roda em toda cópia, percorria o documento inteiro e guardava o texto de cada parágrafo para contar as ocorrências. O isolate do `Isolate.run` é do mesmo grupo e divide o heap com o app;
  - **agora:** sem "Cena" no XML, nada é lido. Com cenas, uma primeira passada acha os textos dos separadores (poucos), e a segunda conta as ocorrências de cada um no caminho, sem guardar texto;
  - **a segunda rodada,** com o capítulo: −3,2 MB de anônima (441,3 contra 444,5 MB de RSS). Depois de rolar, −1,2 MB; depois de digitar, +3,8 MB. Tudo dentro do ruído de uma rodada para outra, e abaixo do teto de ~5 MB;
  - a latência da tecla até o ladrilho (p95) foi de 12,8 para 14,3 ms, e o fps de rolar ficou em 59,5. Abrir variou de 612 para 386 ms, que é ruído do host.
- **Os testes:**
  - unidade, `scenes_test`: o separador, as cenas na cópia e no `content.xml`, o estilo, o importador e o corte (o meio do negrito, o começo, o título, a tabela, a nota, a lista, o intervalo, o separador e o capítulo de teste inteiro);
  - unidade, `scene_flows_test`, com o motor falso: a nova cena, converter, saltar, juntar e dividir;
  - widget, `fase3_scenes_test`: as cenas no fichário, o teclado, o clique, os menus e o soltar;
  - integração, passo 25: importar o `capitulo-30p.docx`, as cenas da cópia iguais às do `content.xml`, dividir na segunda cena, juntar de volta e a cena nova.
- **Emenda (30/11/2026, a Etapa 5 dos ajustes, C4): a cena nova é a macro `NovaCena`, por parágrafos.**
  - **A causa do salto** (o roteiro `c4-fim-paragrafo`, e a integração `scenes_test`, vermelha antes): o `.uno:GoToEndOfPara`, primeiro comando da cena, leva o cursor ao fim do parágrafo **seguinte** quando ele já está no fim de um parágrafo ou numa linha vazia. A cena caía um parágrafo abaixo, justo nos dois casos do relato. O `lok_script` que "fazia o certo" punha o cursor antes do fim.
  - **As suspeitas que caíram:** o `patchStyles` não tira o cursor do lugar (o `c4-estilo`: no fim, na linha vazia e no meio, o cursor fica igual depois da cópia, da conversão, do `LoadStyles` e da cerca), então o D-075 não muda e a capitular também não (o M6 segue com as suspeitas dele). O `GoUp`/`GoDown` visuais saíram com a sequência, sem teste próprio que falhasse por eles. A fila de teclas: com a macro, o Enter que veio antes chega antes dela (`c4-fila`; com o `.uno:InsertText`, ele chega depois, como este D-079 já dizia), e nenhuma cerca entrou no kit.
  - **A macro** (`quill_macros.dart`) trabalha pela API do texto: numa linha vazia, ela vira o separador; com texto, o separador vem depois do parágrafo, que não se divide. Embaixo vem um parágrafo vazio, no estilo seguinte do parágrafo de onde a pessoa saiu (o `FollowStyle`, como o Enter: sem o centralizado e o espaço da cena, `c4-estilo-baixo`), com o cursor. O separador e o nome do estilo (`sceneStyleName`) vão em `MacroText`.
  - **Fora do corpo do texto** (tabela, nota, cabeçalho, quadro: o texto do cursor não é o do documento), a macro não faz nada. O Basic não devolve erro pelo `postUnoCommand`, então o `insertScene` compara as cenas de uma cópia antes (ou a cópia que já existe, se nada mudou) e de uma depois. Sem cena nova, a página avisa (`scenesOutsideText`).
  - **Um Ctrl+Z só:** a macro abre um contexto de desfazer (`enterUndoContext`) e o fecha também em erro (`On Error Goto`). Achado na sonda (`c4-desfazer`): o grupo entra como uma ação ("NovaCena"), mas não leva a vista, e o LOK o trata como de outra vista. O `.uno:Undo` puro não o desfaz, e o estado do Desfazer vem `disabled`. Com `{"Repair":true}`, sai inteiro, e o Redo com `Repair` o devolve. Decidido com o Francisco: **o Ctrl+Z e o Ctrl+Y do Quill vão sempre com o `Repair`** (o Quill tem uma vista por documento, e o `Repair` só tira a trava entre vistas), e a aba que recebeu uma cena mantém o Desfazer ligado (`DocTab.macroUndo`). O preço: depois de desfazer tudo, o botão pode ficar ligado sem nada a desfazer, e o Ctrl+Z a mais não faz nada.
  - **Os testes:** a integração `scenes_test` (os oito cenários, pelo texto em volta de cada separador e um "|" no cursor), a unidade `scene_flows_test` (a macro, nenhuma tecla, o `LoadStyles` uma vez, o `Repair`) e o widget `fase3_scenes_test` (o aviso na tabela). Os roteiros `c4-*.txt` e o `c4-paragrafos.py` ficam em `linux/tools/roteiros/`; o `lok_script` ganhou o prefixo `+` (o passo sem esperar).

## D-080 · A busca no livro inteiro

A Etapa 6 da Fase 3: "No livro" no painel Localizar.

- **O painel** ganha, em cima, "Neste capítulo" e "No livro" (só com um livro aberto). No livro, a lista vem agrupada por capítulo, na ordem do livro: o nome e quantas há, e as ocorrências com a página e o trecho. As setas, "Todas" e Substituir continuam no capítulo da tela.
  - **O clique** abre o capítulo (ou lhe dá a tela, se já está numa aba) e seleciona a ocorrência pela expressão com o contexto (D-050). Num capítulo que ainda vai abrir, o salto espera a cópia dele, como o das cenas (D-079).
  - **Até 30 ocorrências por capítulo** vêm com o trecho; as outras só contam ("Mais 12 neste capítulo: abra-o e busque nele"). A lista monta só as linhas visíveis.
  - **Substituir no livro todo** fica para depois, como o plano previa: substituir num capítulo fechado exige abri-lo no motor.
- **De onde vem cada capítulo:**
  - **o capítulo da tela** vem sempre pela cópia do motor (a mesma do Localizar, um ODT plano). Primeiro era só com alterações, mas o "modificado" do motor chega depois da edição, e a integração achou o capítulo sendo lido do disco, sem a palavra nova;
  - **uma aba de fundo com alterações** vem pela última cópia de recuperação dela (D-073). O motor só copia o documento da tela, e uma aba de fundo não muda: sair dela gravou a cópia (o `_flushRecovery`). Com o salvamento automático desligado, vale o arquivo;
  - **o "modificado" do motor chega tarde, e isso mexeu no D-073.** Na integração, depois de uma cena nova, de uma palavra nova e de segundos de espera, o `.uno:ModifiedStatus` ainda dizia "sem alterações"; ele só mudou depois da cópia da busca. A cópia do intervalo via "sem alterações", não gravava e tirava a marca de edição; sair da aba depois disso também não gravava, e uma queda perderia o que foi escrito antes da troca. Agora:
    - a cópia do intervalo que vê "sem alterações" não tira a marca. Quando o aviso do motor chega, a cópia sai;
    - sair da aba grava se há a marca, sem esperar o motor. Se a aba tinha desfeito tudo, a próxima cópia, quando ela voltar à tela, apaga. Salvar tira a marca. A busca usa a cópia da aba de fundo se ela existir, porque salvar e fechar a apagam;
  - **os outros** vêm pelo `content.xml` do ODT (o leitor de zip do D-071).
- **Quem busca é o Dart,** num isolate, um capítulo de cada vez: lê, busca e solta o texto antes do próximo. Só voltam os trechos.
  - **As opções do Localizar valem** (`searchOdfText`): maiúsculas, palavra inteira e expressão regular. A palavra inteira olha as letras do Unicode (`\p{L}`), porque o `\b` do Dart só conhece o ASCII e cortaria o "ç" de "ação". Uma expressão que não vale avisa no painel, e uma que casa o vazio não conta.
  - **"Neste capítulo" também passou a usar as opções** na lista (antes, a lista ignorava maiúsculas sempre, e só o motor respeitava as opções).
  - **Uma busca no livro de cada vez:** se o texto muda no meio, a próxima espera a que está rodando, para não haver dois isolates lendo o livro ao mesmo tempo. A pausa da digitação é de 500 ms (no capítulo, 300).
- **A cópia da busca fica velha** pela contagem de palavras do motor e, agora, também por um contador de edições do controlador: a contagem chega depois, pelo callback.
- **A medida** (60 cópias do `capitulo-30p` em ODT, 1.800 páginas, mais que um livro de verdade; num `flutter test`, o processo de teste, sem o motor):
  - **o tempo:** de 0,32 a 0,47 s por busca, e uns 0,7 s na primeira, com o disco frio;
  - **a memória:** a primeira busca sobe o RSS uns 7 MB. Buscas seguidas sobem até uns 28 MB acima do início e param aí: o RSS oscila entre +16 e +28 MB, e não cresce mais depois da sexta busca. É o heap do grupo de isolates (o isolate divide o heap com o app, D-079), que o coletor reusa mas não devolve logo;
  - **a contagem das palavras ao abrir o livro** (`countChapterWords`, D-071) custa o mesmo: +21 MB ao ler os 60 capítulos. Depois dela, a busca soma só de 1 a 3 MB;
  - **um corte:** a busca percorria uma cópia do corpo do XML (`substring`); agora percorre o texto do lugar onde o corpo começa. A primeira busca foi de +18 para +7 MB;
  - **o app sem buscar no livro** (`tool/ab.py fc33e64`, a build de release, 3 rodadas alternadas, a mediana; o `capitulo-30p.docx` avulso): na primeira medida, −6,1 MB de memória anônima com o capítulo, −4,6 depois de rolar e +8,0 depois de digitar. No caminho de digitar só entrou o contador de edições, então medi de novo: −3,3, +2,8 e −0,5 MB. Era ruído. A latência da tecla (p95) ficou em 13,6 ms, e o fps de rolar, em 59,5;
  - **passa do teto de ~5 MB, e fica assim:** o custo só aparece quando se busca no livro, tem limite e não cresce com as buscas. Um processo à parte, que devolveria a memória ao sair, custaria mais a cada busca. A contagem das palavras pode ganhar o mesmo corte depois.
- **Os testes:**
  - unidade, `book_search_test`: as opções (as maiúsculas com acento, a palavra inteira com o "ç", a expressão e a que não vale) e a leitura dos capítulos (o ODT, o ODT plano, um arquivo que sumiu e um que não é zip);
  - widget, `fase3_book_search_test`: "No livro" agrupa, o clique abre o outro capítulo e seleciona, o capítulo da tela vem do motor, a expressão que não vale avisa, e a volta a "Neste capítulo";
  - unidade, `recovery_test`: trocar de aba logo depois de editar, com o "modificado" atrasado e depois da cópia do intervalo, grava a cópia (o teste falha no código antigo);
  - integração, passo 26: a palavra nova só no capítulo da tela; os fechados pelo `content.xml`; a aba de fundo pela cópia de recuperação; e o clique que volta ao capítulo e seleciona.
- **Emenda (30/11/2026, a Etapa 5 dos ajustes, A4): a busca única procura no livro.**
  - **Com um livro aberto,** a busca única (D-050) tem "Neste capítulo" (o `searchText`, depois de 250 ms) e "No livro" (depois de 500 ms): os outros capítulos, agrupados na ordem do livro, com o nome e quantas há, até 5 ocorrências cada e "Mais N em <capítulo>". Enquanto busca, "Buscando no livro…". Escolher uma ocorrência é o `GoToBookHit`, e a `EditorPage` chama o `Workspace.openBookHit`. Cada ocorrência diz o capítulo ao leitor de tela.
  - **O capítulo da tela não é lido duas vezes:** o `searchBook(skipCurrent: true)` o deixa de fora, sem a cópia do motor.
  - **Uma busca de cada vez saiu do painel e virou o `BookSearchRunner`** (`book_search.dart`), o *single-flight* com a última pergunta guardada: uma busca roda, as que chegam no meio esperam, e só a última roda depois (as outras voltam null). O painel e a busca única usam o mesmo, cada um o seu, que some com eles. Um erro vira o `BookSearchResult.failure`, e quem mostra diz "Não deu para buscar no livro" em vez de "nenhuma ocorrência".
  - **O teto do livro:** além dos 30 por capítulo, o `searchSources` guarda no máximo 500 trechos no total (`bookHitsTotal`); depois, os capítulos só contam.
  - **O painel lembra o "No livro"** (`Settings.findInBook`, gravado como `buscaNoLivro`, começa ligado). O "Com opções" da busca única abre o painel no livro quando a pessoa via o livro.
  - **A memória:** o resultado vive só enquanto a busca está aberta. Pelo `tool/bench.sh` (mediana de 3, sem livro), o `app_rss_30p_mb` foi de 455,7 para 457,2 MB, o ruído de uma rodada. Na busca em 60 capítulos (como a medida de cima, cinco buscas, três rodadas alternadas com o código de antes), o pico ficou em +31,2 MB acima do início, contra +32,3 antes: o teto tira trechos (1.800 → 500), mas o pico é o da leitura dos capítulos, que não mudou. Passa um pouco dos ~30 MB da etapa, e o Francisco aceitou (30/11/2026). A tabela está no `docs/AJUSTES-ETAPA5.md`.

## D-081 · Os instantâneos dos capítulos

A Etapa 7 da Fase 3: guardar um capítulo como está, para ver ou voltar a ele depois.

- **Onde ficam:** em `versoes/<id do capítulo>/` dentro do livro, um ODT por instantâneo (`20261124-140210.odt`) e um índice pequeno, o `versoes.json` (a data, o nome, as palavras e se é automático), gravado de forma atômica como o `livro.json`. A pasta é pelo id do capítulo, porque o arquivo pode mudar de nome (`snapshots.dart`).
- **De onde vem o texto:**
  - **o capítulo da tela** sai do motor (`exportTo`, ODT), com o que ainda não foi salvo, sem mudar o documento;
  - **uma aba de fundo** sai da última cópia de recuperação dela, se houver (D-080). Um capítulo fechado é o arquivo copiado;
  - o Dart nunca escreve ODT. As palavras saem do `content.xml` da cópia, num isolate.
- **A janela "Instantâneos do capítulo"** (menu Livro e menu do item no fichário) tem um nome opcional e "Guardar agora", e a lista. Cada linha tem três ações: abrir ao lado, restaurar e apagar. O plano punha a lista no painel do fichário, mas ele já tem o status, o rótulo e a sinopse num espaço de 280 px. Na janela, nada fica na memória quando ela fecha. "Guardar um instantâneo do capítulo" também está no menu Livro, sem janela.
- **Comparar não é pelo motor.** A sonda do `.uno:CompareDocuments` com a URL do instantâneo funcionou: o que mudou aparece marcado como alteração, "rejeitar todas" volta ao instantâneo, e o Ctrl+Z desfaz tudo. O problema vem depois:
  - o motor abre junto o "Gerenciar alterações" como diálogo do LOK (callback 46), mesmo com `NoAcceptDialog`;
  - na 24.2, fechar o documento depois disso derruba o LibreOffice ("Unspecified Application Error"). Reproduzi no `lok_script` com um perfil novo (ele ganhou o passo `close`), e a integração caiu no restaurar. Desligar a janela com o `.uno:AcceptTrackedChanges` também derruba. Sem comparar, fechar não cai;
  - o perfil guarda a janela como aberta, então o risco ficaria para os documentos seguintes;
  - **o caminho alternativo, que o plano já previa:** o instantâneo abre numa aba ao lado, só para leitura (`viewing`, que trava o `canEdit` no Dart). A aba se chama "Instantâneo: Capítulo, data". A faixa diz que é só leitura e tem "Fechar o instantâneo". Fechar volta ao capítulo de onde ele abriu (a aba fica logo à direita dele). Comparar é passar de uma aba para a outra. Uma comparação de verdade, se vier, será no Dart, pelos parágrafos dos dois `content.xml`.
- **Restaurar** pergunta antes. Primeiro guarda o texto atual num instantâneo "Antes de restaurar", com o que não foi salvo. Depois fecha a aba do capítulo sem perguntar (o "antes" já tem tudo), troca o arquivo (copia ao lado e renomeia) e abre o capítulo de novo, na tela. As palavras do fichário são recontadas.
- **Apagar** manda o ODT para a `lixeira/` do livro, como o fichário: nada se apaga de vez, exceto os automáticos além do limite.
- **O automático**, um por dia de cada capítulo: no primeiro salvamento do dia, o arquivo é copiado antes de o motor gravar por cima. Ficam os 30 últimos de cada capítulo; os com nome nunca saem sozinhos. O plano dizia "ao fechar o livro", mas a cópia feita ali seria igual ao arquivo, e só serviria no dia seguinte. Antes do salvamento, ela guarda como o capítulo estava de manhã, mesmo que o Quill caia. Dividir e juntar capítulos salvam, então também ganham o automático. Uma preferência desliga ("Instantâneo automático dos capítulos").
- **A memória:** os instantâneos não ficam na memória. A janela lê o índice ao abrir e depois de cada ação. Uma aba de instantâneo custa o mesmo que outra aba (D-051) e respeita o limite do D-054.
  - **O app sem instantâneos** (`tool/ab.py ef9ce99`, a build de release, o `capitulo-30p.docx` avulso, 3 rodadas, a mediana): na primeira medida, +1,3 MB de memória anônima com o capítulo, +6,0 depois de rolar e +4,2 depois de digitar. Nada novo roda nesse caminho, então medi de novo: +1,0, +1,6 e −3,6 MB. Era ruído. A latência da tecla (p95) ficou em 12,4 ms, e o fps de rolar, em 59,5.
- **Os testes:**
  - unidade, `snapshots_test`: a ordem, dois no mesmo segundo, o limite dos automáticos, apagar para a lixeira, o automático do dia, e o índice estragado ou o arquivo que sumiu;
  - widget, `fase3_snapshots_test`: guardar com nome e restaurar um capítulo fechado (com o "Antes de restaurar"); abrir ao lado só para leitura, com a aba, a faixa e a volta ao capítulo; e o automático (um por dia, desligável);
  - integração, passo 27: o instantâneo do motor leva o que não foi salvo e não muda o arquivo; a aba ao lado é só leitura e tem o texto de antes; a trava sai ao fechar; e restaurar volta o texto, com o "antes" guardando o que não foi salvo.
- **Emenda (D-100): restaurar no lugar.** Restaurar o instantâneo de um capítulo aberto não fecha a aba: o `reloadTab` a fecha no motor, troca o arquivo e a reabre no mesmo lugar da fileira, com a rolagem, na tela.
- **Emenda (01/12/2026, a Etapa 7, B5): o instantâneo volta à origem.** O `DocTab.origin` guarda o serial da aba de onde o instantâneo abriu; fechá-lo volta para ela, onde quer que esteja na fileira depois de arrastar. Se ela já fechou, vale a regra de antes (a da esquerda).
- **Emenda (07/12/2026, a Etapa 13, D-113 e D-115):** o instantâneo aceita o id de um rascunho, de uma referência e de uma nota (`BookController.snapshotNodeAt`), não só de um capítulo; a janela troca de documento quando abre pelas "Versões antigas" do fichário; e o importador de projetos guarda um "antes de importar" de cada capítulo que ganha batidas, e põe uma versão antiga de fora como instantâneo, com o nome do arquivo.

## D-082 · As notas do livro

A Etapa 8 da Fase 3: as fichas do livro (personagens, lugares, facções, termos e a linha do tempo), ao lado do capítulo.

- **Onde ficam:** em `notas/` dentro do livro, um Markdown por nota (`notas/ana-ruiz.md`), gravado de forma atômica (escreve ao lado e renomeia). Um cabeçalho simples, uma linha por campo, entre dois `---`: `nome`, `tipo` (`personagem`, `lugar`, `faccao`, `termo`, `linha-do-tempo`) e `apelidos` (separados por vírgula). Não é um leitor de YAML: é o nosso código, em `notes.dart`, sem pacote novo. Um `.md` sem cabeçalho também abre (o nome é o do arquivo), para quem escreve as notas em outro editor.
- **O nome do arquivo sai do nome na criação e não muda depois.** O nome de verdade é o do cabeçalho, como a ordem dos capítulos é a do `livro.json` (D-071). Dois com o mesmo nome ganham `-2`.
- **Editadas no Flutter, sem o motor.** O texto é um campo do Flutter com várias linhas (o IME, a seleção, o Ctrl+Z e o leitor de tela de graça), não uma aba do LibreOffice. A nota custa o texto dela, e não a memória de um documento no motor (D-051). O Markdown não é desenhado: é texto puro, com os `[[...]]` em destaque. Notas com formatação ficariam no motor, como outra aba. Não fiz isso.
- **As ligações `[[Nome]]`:**
  - ligam a uma nota, pelo nome ou por um apelido, sem acento nem maiúscula; ou a um capítulo, pelo título. O capítulo de um evento da linha do tempo é um `[[Título]]`;
  - ficam destacadas no texto (um `TextEditingController` que monta os trechos; durante a pré-edição do IME, o desenho normal);
  - o clique não é dentro do texto: um campo de texto do Flutter não tem trecho clicável, e o clique ali é para pôr o cursor. Embaixo do texto vem "Ligações", um botão para cada uma, com o teclado e o nome para o leitor de tela. A nota abre, o capítulo abre numa aba, e uma ligação que não existe vira "Criar Nome";
  - "Mencionada em" lista as notas que ligam a esta.
- **O painel Notas** fica no trilho, depois do fichário, quando há um livro. Ele também abre pelo menu Livro (Notas do livro e Nova nota). São duas vistas no mesmo painel, de 320 px:
  - **a lista:** a busca (pelo nome, pelos apelidos e pelo texto), os filtros por tipo e as notas, montando só as linhas visíveis. "Nova nota" usa o que está na busca como o nome e o filtro como o tipo;
  - **a nota:** o nome, o tipo, os apelidos e o texto, com "Voltar às notas" e "Mandar para a lixeira".
  - O plano falava em "Abrir ao lado", dividindo a área da página. O painel já fica ao lado da página, então não fiz a divisão.
- **A linha do tempo** é uma nota do tipo "Linha do tempo". Os eventos são as linhas de lista do texto, `- quando: o quê` (ou com um travessão). Com eventos, a nota abre na vista "Linha do tempo", a lista dos eventos; "Texto" volta ao campo. A ordem é a do texto, e não a das datas, porque as datas do mundo do livro não se ordenam sozinhas ("antes da Poeira", "Ano 3").
- **Gravar** é sozinho: 1 s depois da última tecla, e também ao voltar à lista, ao abrir outra nota ou ao fechar o painel. Apagar manda o `.md` para a `lixeira/` do livro.
- **As teclas num campo de texto:** os atalhos do Quill valiam com o foco em qualquer lugar, e a página os pegava antes do campo. Ctrl+Z numa nota desfazia o capítulo, e Ctrl+A selecionava o documento. Isso já acontecia na busca e na sinopse. Agora, com o foco num campo de texto, ficam com o campo:
  - Ctrl com A, C, V, X, Z, Y, Backspace, Delete, as setas, Home e End;
  - qualquer tecla sem Ctrl, menos as F-teclas e o Esc.
  - Os outros atalhos (salvar, os painéis, as F-teclas) continuam valendo.
- **A memória:** com o painel fechado, nada das notas fica na memória. A lista, com o texto das notas (pequeno), é lida quando o painel abre e solta quando ele fecha. A busca e as menções usam essa lista, sem cache à parte.
  - **O app sem as notas** (`tool/ab.py d8d487e`, o `capitulo-30p.docx` avulso, 3 rodadas, a mediana): +0,3 MB de memória anônima com o capítulo, +1,1 depois de rolar e −0,7 depois de digitar. A latência da tecla (p95) ficou em 9,4 ms, e o fps de rolar, em 59,5. O tempo de abrir deu 353 contra 738 ms, mas as rodadas das duas builds alternam entre ~350 e ~740 ms (A: 743, 353 e 329; B: 356, 738 e 746). É a máquina, não a etapa: nada do abrir mudou.
- **Os testes:**
  - unidade, `notes_test`: o cabeçalho de ida e volta (e sem cabeçalho), criar e gravar com o nome repetido, a ordem sem acento, a lixeira, as ligações e os trechos, a nota pelo apelido, as menções, a busca e os eventos da linha do tempo;
  - widget, `fase3_notes_test`: pelo trilho, a nota nova com o nome da busca, gravar sozinho, o Ctrl+Z que fica no campo, criar pela ligação, as menções, abrir o capítulo pela ligação, o filtro e a busca pelo apelido; a linha do tempo, mandar para a lixeira e o menu Livro do Clássico 97.
  - A integração não ganhou passo: as notas não passam pelo motor.

**Emenda (05/12/2026, a Etapa 8, D-104):** a nota aberta tem as abas Texto, Ligações (n) e, nas de linha do tempo, Linha do tempo, no lugar da caixa de 160 px embaixo do texto e da escolha de duas vistas. **A nota sempre abre em Texto**, também a linha do tempo com eventos, e a aba escolhida não é guardada.
**Emenda (07/12/2026, a Etapa 13): revisto pelo D-114.** O corpo da nota passou a ser um ODT numa aba, com o motor, e a ficha (nome, tipo, apelidos) foi para o `livro.json`. Os `.md` migram ao abrir o livro e vão para a lixeira. O campo do Flutter, as abas Texto, Ligações e Linha do tempo, e o gravar sozinho saíram.

## D-083 · As metas do livro

A Etapa 9 da Fase 3: as palavras do livro com prazo, as do dia e as da sessão, o histórico e o gráfico.

- **Onde ficam:**
  - as metas do livro e do dia ficam no `livro.json`, numa chave `metas` (`livro`, `prazo` como `aaaa-mm-dd` e `dia`), só quando há alguma;
  - a meta da sessão fica só na memória (o `BookController`). Ela começa quando é posta e acaba ao fechar o livro;
  - o histórico fica em `metas.json`, ao lado, gravado de forma atômica: as palavras de cada dia (um número por dia) e a base do dia (as palavras de cada capítulo no começo dele). Sem pacote novo (`goals.dart`).
- **As palavras de hoje** são a soma, por capítulo, do que ele cresceu desde a base do dia:
  - um capítulo que encolheu conta zero, e não negativo. Cortar 300 palavras numa revisão não apaga as 300 escritas em outro capítulo;
  - o capítulo da tela conta pelo que o motor diz agora (como as palavras do livro na barra, D-071); os outros, pelo `livro.json`;
  - a base do dia sai na primeira contagem das palavras depois de abrir o livro (o `refreshWords`), e não antes, senão um capítulo mudado fora do Quill contaria como escrito. Até lá, a barra não mostra a meta;
  - um capítulo que aparece no meio do dia (dividido, importado) entra na base com o que já tem. Um capítulo novo e vazio entra com zero, então o que se escreve nele conta;
  - o dia vira quando a data muda, também com o livro aberto: a base passa a ser o que está no `livro.json`. O que foi digitado antes da meia-noite e só salvo depois conta no dia novo;
  - o dia é gravado no `metas.json` a cada contagem (ao salvar um capítulo, ao abrir o livro), e não a cada tecla.
- **A barra de status** mostra "meta hoje 640/1.000" (e "sessão 120/500", com a meta da sessão). O clique abre as metas.
- **A janela das metas** (menu Livro › Metas…, e o clique na barra):
  - os campos das palavras do livro, por dia e da sessão (vazio: sem meta) e o prazo, pela janela de datas do Flutter;
  - o progresso do livro, o ritmo até o prazo ("Faltam 32.680 palavras: 884 por dia · faltam 37 dias", contando hoje e pelos dias do calendário) e o de hoje e da sessão, que acompanham o que se digita nos campos;
  - o gráfico dos últimos 30 dias, num `CustomPainter` (`goals_chart.dart`), sem pacote de gráficos: uma barra por dia, na cor da meta alcançada quando chega lá, e a linha tracejada da meta do dia. O leitor de tela ouve o total e o melhor dia.
  - **O plano punha o progresso e o gráfico no alto do fichário.** Ficaram na janela: o fichário é estreito para o gráfico, e assim ele não se refaz a cada tecla.
- **O modo zen** mostra a meta do dia ao lado das palavras ("1.234 palavras · meta 640/1.000").
- **A memória:** o histórico é um mapa de números (uns 20 bytes por dia) e a base, um número por capítulo. O gráfico só existe com a janela aberta.
  - **O app com as metas** (`tool/ab.py 2b8cbdd`, o `capitulo-30p.docx` avulso, 3 rodadas, a mediana): −5,9 MB de memória anônima com o capítulo, +1,2 depois de rolar e −2,3 depois de digitar; +2,0 com a janela vazia. É o ruído: o bench abre um capítulo avulso, sem livro, e as metas só existem com um livro aberto. A latência da tecla (p95) ficou em 9,4 ms, o fps de rolar em 59,5 e o abrir em 806 contra 808 ms.
- **Os testes:**
  - unidade, `goals_test`: as metas no `livro.json` de ida e volta (e os valores inválidos), as palavras de hoje (cortar não desconta, o capítulo da tela pelo motor, o capítulo que aparece no meio do dia, a virada do dia), o `metas.json` de ida e volta e quebrado, os últimos dias (também na virada do mês) e o ritmo até o prazo;
  - widget, `fase3_goals_test`: a meta do dia na barra com o capítulo da tela pelo motor, o clique que abre a janela, o gráfico com ontem do `metas.json` e hoje ao vivo, gravar as metas no `livro.json`, a sessão só na memória (e esquecida ao fechar o livro), a base do dia no `metas.json` e o menu Livro do Clássico 97.

## D-084 · A cortiça

A Etapa 10 da Fase 3: os capítulos como cartões, para reorganizar a história.

- **Onde fica:** no lugar da página, pelo botão no alto do fichário, pelo menu Livro e pelo Exibir (Clássico 97), e na faixa Exibir, em Modos. Esc, "Voltar à página" ou o mesmo comando voltam. Ela fecha sozinha quando o livro fecha.
- **É a mesma árvore do fichário.** Não há um arquivo da cortiça: os cartões são os capítulos do `livro.json`, na ordem dele, e mexer nos cartões mexe no fichário (o `BookController.move`, que grava na hora).
  - Os cartões são os capítulos do livro inteiro ou, pelo "Os cartões de", só os de uma parte. O plano falava em "as cenas de uma parte"; as cenas não têm título nem sinopse no `livro.json` (só o começo), então os cartões são só os capítulos.
  - Soltar um cartão no lugar de outro: indo para a frente, ele fica depois do destino; para trás, antes. Ele entra na parte do destino (`corkDrop`), então arrastar entre as partes muda a parte.
- **O cartão:** a faixa do rótulo de cor, o título, o status e as palavras, e a sinopse. O capítulo da tela tem a borda na cor de destaque.
- **A sinopse se edita no cartão**, pelo lápis ou F2: sair do campo ou Ctrl+Enter grava, Esc desiste. Enter no campo é uma linha nova, como na sinopse do fichário.
- **Pelo teclado:** as setas andam pela grade (para cima e para baixo, uma fileira), Home e End vão às pontas, Alt+setas movem o cartão, Enter abre o capítulo e F2 edita a sinopse. O duplo clique também abre, e a página volta à tela.
- **A memória:** a grade monta só os cartões visíveis (`GridView.builder`, colunas de pelo menos 240 px), e os nós de foco são só dos capítulos da lista. Com a cortiça na tela, a página sai da árvore e nada passa pelo motor; o capítulo continua aberto na aba.
- **A medida** (o livro de 60 capítulos do `docs/FASE3-RESULTADOS.md`, com as notas, as metas e um ano de histórico; a build de release, 3 rodadas alternadas, a mediana, contra a build da Etapa 8 no mesmo livro): o RSS com o capítulo deu 453,8 contra 446,8 MB, depois de digitar 461,3 contra 459,7, e no fim 457,1 contra 461,4. É o ruído do host (D-038): a cortiça só existe com ela na tela, e o bench não a abre. A tecla (p95) ficou em 8,5 ms. O quadro ao digitar no livro ficou de 4,8 para 5,1 ms (build, p95): é a meta do dia na barra de status, refeita a cada tecla com as palavras do motor, e fica longe dos 16 ms.
- **Os testes:** widget, `fase3_corkboard_test`: a cortiça pelo fichário no lugar da página, os cartões com a sinopse, arrastar um cartão para outra parte, Alt+→, a ordem gravada no `livro.json`, F2 e Ctrl+Enter na sinopse, o Esc que volta, o escopo de uma parte, o duplo clique que abre o capítulo, o `corkDrop` e o menu Livro do Clássico 97.
- **Emenda (07/12/2026, a Etapa 13, D-112):** o cartão mostra as batidas do capítulo ("Batidas 3/5") ao lado das palavras, e o Roteiro toma o lugar da página como a cortiça (um fecha o outro).

## D-085 · As respostas do fecho da Fase 3: a cortiça, a meta do dia e a memória do livro

O Francisco respondeu às três perguntas do `docs/FASE3-RESULTADOS.md` (24/11/2026):

- **A cortiça fica com os capítulos.** Não haverá cartões por cena, nem um título e uma sinopse por cena no `livro.json` (D-084).
- **Cortar texto conta zero na meta do dia,** como está: as palavras de hoje são o que cada capítulo cresceu desde a base do dia, sem o saldo (D-083).
- **A meta de memória do livro** da seção 8 deixa de ser "≤ 400 MB com um capítulo aberto", escrita antes de medir (o capítulo avulso já passa de 440 MB). Passa a ser: o livro soma ≤ ~10 MB ao capítulo aberto e não cresce com o número de capítulos. O livro de 60 capítulos mediu +3,8 MB.

## D-086 · O compilar do livro

A Etapa 1 da Fase 4: o livro inteiro num PDF, num EPUB, num DOCX ou num ODT.

- **Onde fica:** o menu Livro (o Clássico 97 também) e o Arquivo da faixa, ao lado de "Importar". A janela Compilar tem:
  - os capítulos, na árvore do fichário com caixas de marcar ("Todos", "Só os prontos", "Nenhum"; a parte marca ou desmarca os dela). Guardam-se os de fora, para um capítulo novo entrar sozinho;
  - a folha de rosto (o título, o subtítulo e o autor) e o sumário (com o título dele);
  - as quebras de página antes de cada capítulo, o título de cada parte numa página, e o título do capítulo quando ele não começa por um título (um capítulo novo do Quill é vazio);
  - o separador de cena: como está (o estilo "Cena"), `* * *` ou `#`;
  - o formato. "Compilar…" pergunta onde gravar (`FileDialogs.pickExport`), mostra o andamento e o Cancelar para no próximo passo.
- **O caminho, pelas sondas na 24.2:**
  1. Cada capítulo sai em FODT pelo motor (o `pqk_convert`, oculto, um de cada vez). O da tela vai pela cópia do Localizar, com o que não foi salvo, e uma aba de fundo com alterações vai pela cópia de recuperação, como na busca no livro (D-080).
  2. Um isolate junta as cópias (`fodt_join.dart`, o inverso do `fodt_split`):
     - o cabeçalho, as páginas e as configurações vêm do primeiro capítulo, e os estilos com nome e as fontes que só os outros têm entram junto;
     - os automáticos dos outros capítulos ganham um prefixo (`q3_P1`), porque o "P1" de um não é o "P1" do outro; os do primeiro ficam como estão, porque os cabeçalhos e rodapés usam os dele. As páginas (`style:page-layout`) dos outros saem;
     - os ids (as notas, `xml:id`) também ganham o prefixo, para não colidirem;
     - a quebra de página vai no primeiro parágrafo do capítulo: um automático novo, copiado do dele com o `fo:break-before="page"` (ou filho do estilo dele). Assim, um "Título 1" que já quebra a página não deixa uma página em branco;
     - a folha de rosto, o sumário (`text:table-of-content`, até o nível do título que abre os capítulos, com os links) e as partes usam automáticos filhos dos estilos que o LibreOffice sempre tem (Título, Subtítulo, Título 1, Título do sumário);
     - o título e o autor vão no `office:meta`: o PDF e o EPUB os levam (as opções `RVNGTitle` do filtro do EPUB não fazem nada pelo LOK);
     - o corpo vai para um arquivo ao lado, um capítulo de cada vez, e só os estilos ficam na memória.
  3. O motor abre o FODT juntado oculto, atualiza o sumário (`.uno:UpdateAllIndexes`), grava no formato (o PDF com o `ExportBookmarks`) e fecha. Depois, o `trimMemory`.
- **O `pqk_convert` ganhou as opções do filtro e um `PQK_CONVERT_UPDATE_INDEXES`.** O `UpdateAllIndexes` no documento oculto:
  - só vale na vista dele (`getViewIds`, e `setView` antes);
  - roda na thread do LOK, depois do `postUnoCommand`: salvar logo em seguida grava o sumário vazio. O convert espera o `UNO_COMMAND_RESULT` pelo callback do documento oculto (até 120 s), e a vista da aba volta depois (`focusView`).
- **O EPUB não leva o sumário:** o LibreOffice tira o índice e monta o dele (`toc.xhtml`) pelos títulos, um arquivo por capítulo. O DOCX leva o sumário como campo (`TOC`), já com as páginas.
- **A memória:** compilar é a única hora em que o livro inteiro entra no motor (o plano da Fase 4). Medido com o `lok_script` (60 cópias do `capitulo-30p`, 1.866 páginas, um FODT de 8,3 MB): juntar leva 0,9 s; gravar leva 23 s no PDF, 20 s no EPUB e 19 s no DOCX, e o pico do processo vai a 341, 365 e 351 MB, contra 112 MB do motor parado. É só durante o compilar, e o documento oculto fecha no fim. Fora dele, o compilar não guarda nada: o código só roda com a janela aberta.
  - **O app** (`tool/ab.py 5f937e8`, o `capitulo-30p.docx` avulso, 3 rodadas, a mediana): −1,2 MB de memória anônima com o capítulo, −0,4 depois de rolar e +2,5 depois de digitar; a janela vazia deu +6,5, como o +7,4 do fecho da Fase 3, sem nada do compilar montado (é a mesma medida que já oscilava, e fica para investigar com o `mapas.py`). A tecla (p95) ficou em 9,6 ms, o rolar em 59,5 fps e o abrir em 734 ms.
- **Não verificado:**
  - quanto da memória volta ao sistema depois do `trimMemory`, no app;
  - o EPUB num leitor de verdade;
  - o *Dustland* de verdade.
- **Os testes:**
  - unidade, `fodt_join_test`: a ordem (o rosto, o sumário, a parte, os capítulos), o título e o autor no `office:meta`, nenhum automático repetido, nenhum estilo sem declaração, os ids das notas sem colisão, o título que falta, as quebras ligadas e desligadas, o automático copiado com a quebra e os separadores de cena;
  - unidade, `compile_test`: os capítulos na ordem, sem os de fora, as cópias pelo motor, o sumário só quando pedido, o capítulo da tela pela cópia, o cancelar, a falha que diz o capítulo e a limpeza das temporárias;
  - widget, `fase4_compile_test`: a janela, "Só os prontos", a parte que marca os dela, o leitor de tela das caixas, o livro compilado com o aviso e o menu Livro;
  - integração (o passo 28): o livro das cenas, com uma palavra só no motor, em PDF (o sumário com as páginas, pelo `pdftotext`), EPUB (o título no `content.opf`), DOCX e ODT, sem tocar nas abas.

## D-087 · Os modelos de compilação

A Etapa 2 da Fase 4: a janela Compilar ganha os modelos e a aparência do livro.

- **O `compilar.json` no livro** (decidido com o Francisco): viaja com o `.psitobook`. Ele guarda:
  - os modelos de quem escreve;
  - o último usado (`ultimo`);
  - a janela da última vez (`escolhas`): a janela abre como ficou, e os capítulos que já não existem saem da lista dos de fora.

  É gravado de forma atômica, como o `livro.json`. Um arquivo estragado vira um livro sem modelos.
- **Um modelo guarda as escolhas da janela, menos o que é do livro:** os capítulos, o título, o subtítulo, o autor e a capa ficam. Escolher um modelo troca o resto, e mexer numa escolha marca "(alterado)". "Salvar como modelo…", "Renomear…" e "Apagar o modelo" (estes dois, só nos de quem escreve) gravam na hora.
- **Os três que vêm prontos** (no código, `BuiltInModel`; não se apagam):
  - **Manuscrito:** A4, Times New Roman 12, espaço duplo, sem espaço entre os parágrafos, o recuo de 1,27 cm, o cabeçalho "Sobrenome / TÍTULO / página" à direita, o `#` nas cenas, sem sumário, em DOCX;
  - **Livro 6×9:** 15,24 × 22,86 cm com as margens espelhadas (2,2 cm por dentro, 1,6 cm por fora), os cabeçalhos alternados (nas pares, o número e o título do livro; nas ímpares, o título do capítulo, pelo campo `text:chapter`, e o número) e cada capítulo e parte numa página ímpar, em PDF;
  - **E-book:** EPUB, sem cabeçalhos, com o sumário sem números de página.
- **A aparência** (a seção nova da janela; "A do capítulo" é não tocar): a página (A4, Carta, A5, 6×9), a fonte e o tamanho do corpo, o espaçamento, o recuo da primeira linha, os cabeçalhos, "Cada capítulo começa numa página ímpar" e a capa.
- **Como entra no livro** (`compile_style.dart`, contas no texto do XML como as do `style_patch.dart`, chamadas pelo `fodt_join.dart`):
  - a página muda os `style:page-layout` do primeiro capítulo, e os cabeçalhos trocam os de todos os estilos de página (os rodapés ficam);
  - o corpo:
    - a fonte vai no estilo padrão de parágrafo e no "Padrão" (`Standard`), com a declaração da fonte, se falta;
    - o espaçamento e o recuo vão neles e no "Corpo do texto";
    - os automáticos do corpo e os estilos de texto perdem o que mudaria isso (o direto do capítulo; o itálico e o negrito ficam);
    - os títulos, os cabeçalhos, o sumário, a cena e os do Quill não ganham o recuo;
  - **a página ímpar**, pela sonda: um estilo de página da abertura (`QuillAbertura`), só das ímpares, sem cabeçalho, com o rodapé do corpo, e que passa para o corpo depois. A parte e o capítulo começam nele (`style:master-page-name`), e o motor põe a página em branco que faltar. O PDF pula as páginas em branco sem o `IsSkipEmptyPages` falso, que o compilar manda nesse caso;
  - **a capa:** a imagem (PNG ou JPEG) embutida no FODT (`office:binary-data`), numa página antes da folha de rosto. Ela tem 12 cm de largura, ou menos para caber em 18 cm de altura.
- **O que a sonda mostrou no filtro do EPUB:** pelo LOK, na 24.2, ele ignora todas as opções (`EPUBVersion`, `EPUBSplitMethod`, `RVNGCoverImage`, `RVNGMediaDir`). A versão continua 3.0, e a capa não entra. Por isso, a capa vai como a primeira imagem do livro: o leitor a mostra na primeira página, mas o `content.opf` não a marca como capa (`cover-image`).
- **Não feito:** os títulos (a fonte e o tamanho deles) ficam como estão no capítulo; o modelo não os troca.
- **A memória:** o compilar não guarda nada fora da janela (o `compilar.json` é lido quando ela abre). Pelo `tool/ab.py a4402d4` (o `capitulo-30p.docx` avulso, 3 rodadas, a mediana), a memória anônima variou de −0,2 a +1,9 MB: +1,5 na janela vazia, +1,3 com o capítulo, +1,9 depois de rolar e −0,1 depois de digitar. A tecla (p95) foi de 13,5 para 13,7 ms, e o rolar ficou em 59,5 fps. O abrir subiu de 594 para 679 ms, mas nada do caminho de abrir mudou, então deve ser a variação entre as rodadas. Fica para ver no fecho.
- **Os testes:**
  - unidade, `compile_style_test`:
    - a página (o 6×9 espelhado, o "manter", sem cabeçalho);
    - a abertura;
    - os cabeçalhos (o manuscrito, os alternados, o rodapé que fica);
    - o corpo (o padrão, os automáticos, os títulos);
    - o tamanho da imagem;
    - os três modelos no livro juntado (a fonte declarada, a quebra pela abertura, a capa antes do rosto, o sumário sem páginas);
    - o `compilar.json` (gravar, ler, renomear, apagar, o arquivo estragado);
    - aplicar um modelo sem perder o que é do livro;
  - widget, `fase4_compile_test`: escolher o Livro 6×9, o "(alterado)", salvar como modelo no `compilar.json`, a janela da última vez (o modelo, os de fora, o formato) e apagar;
  - integração (o passo 29):
    - o 6×9 em PDF, em 432 × 648 pt, com o título do livro no cabeçalho das pares;
    - o Manuscrito em DOCX, com o espaço duplo (`w:line="480"`), a Times e o cabeçalho "Tal / CENAS / ".

## D-088 · Os comentários

A Etapa 3 da Fase 4: comentar o texto, responder, resolver e excluir, num painel do trilho.

- **Quem desenha:** o motor já liga o `LOK_FEATURE_NO_TILED_ANNOTATIONS`, então os comentários não entram nos ladrilhos. Pela sonda (`lok_script`, na 24.2):
  - cada mudança chega no callback 32 (`LOK_CALLBACK_COMMENT`): `Add`, `Modify`, `Resolve` e `Remove`, com o id, o pai, o autor, o texto, o resolvido, a data e o trecho (`textRange`, um retângulo por linha, em twips);
  - o trecho acompanha o texto: digitar antes dele manda um `Modify` com o lugar novo;
  - a lista vem pelo `getCommandValues(".uno:ViewAnnotations")`, com os ids em número. Ao abrir não chega callback, então o Quill pede a lista ao abrir e ao trocar de aba (o motor descarta os callbacks das abas de fundo).
- **Os comandos**, todos conferidos pelo estado, com o `Id` em texto:
  - `.uno:InsertAnnotation` com o `Text`, na seleção (ou no cursor);
  - `.uno:ReplyComment`;
  - `.uno:ResolveComment`, que alterna (resolver de novo reabre);
  - `.uno:EditAnnotation` (no controlador, ainda sem botão);
  - `.uno:DeleteComment`.

  O Ctrl+Z desfaz o resolver. Salvar em ODT e reabrir mantém as respostas (`loext:parent-name`) e o resolvido (`loext:resolved`).
- **O autor:** a 24.2 não tem como trocar o autor de um documento aberto. Ele vai no `.uno:Author` do `initializeForRendering`, guardado no motor (`pqk_set_author`) e usado em cada documento aberto depois. O nome vem das Preferências (Geral, "Seu nome nos comentários"). Vazio, vale o nome da conta, lido do `/etc/passwd` (o GECOS) ou o login. Nada sai do computador.
- **A marca na página:** o Quill desenha os trechos dos comentários abertos por cima dos ladrilhos, como a seleção e a busca, com o `tertiaryContainer` do tema e um traço embaixo. Os resolvidos não são marcados.
- **O painel Comentários** (no trilho, como a Estrutura):
  - o campo "Novo comentário" e o botão Comentar;
  - as conversas na ordem do texto (pela linha, depois pela coluna), com o autor, a data e as respostas recuadas. Uma resposta a uma resposta entra na conversa de cima;
  - Responder, Resolver ou Reabrir, e "Excluir a conversa", que apaga as respostas e depois o comentário;
  - os resolvidos escondidos, com a caixa "Mostrar os resolvidos (n)";
  - o clique ou o Enter numa conversa leva o cursor ao começo do trecho (um clique do motor ali; a vista rola até o cursor);
  - no modo só leitura, só a lista.

  O painel é memoizado como os outros, com a `commentRevision` do controlador na chave.
- **Os comandos do Quill:** "Novo comentário" (Ctrl+Alt+C, livre nos dois jogos de atalhos), que abre o painel com o foco no campo, e "Painel Comentários". Eles estão no menu Revisar (novo, no Clássico 97), na faixa Revisão (o grupo Comentários) e no menu de contexto.
- **No livro:** o fichário mostra os comentários abertos de cada capítulo (os de cima, sem os resolvidos), contados com as palavras e as cenas no `content.xml` (`openCommentsInContent`) e guardados no `livro.json` (`comentarios`). O capítulo da tela conta pelo motor. Um `livro.json` de antes não tem o campo, então reconta tudo uma vez.
- **A memória:** o controlador guarda só a lista que o motor manda (vazia num capítulo sem comentários), e o painel só existe aberto. Pelo `tool/ab.py b38da96` (o `capitulo-30p.docx`, sem comentários), a primeira medição, com 3 rodadas, deu +8,9 MB depois de rolar. Só que as rodadas da build nova foram de 448,9 a 459,8 MB, e a diferença caía para +0,7 MB (RSS) depois de digitar. Com 5 rodadas (a mediana), a memória anônima variou de −3,7 a +2,2 MB: −3,2 com o capítulo, +2,2 depois de rolar e −2,4 depois de digitar. A tecla (p95) ficou em 9,5 ms, e o rolar em 59,5 fps. Era a variação entre as rodadas.
- **Os testes:**
  - unidade, `comments_test`: o callback 32 (o novo, o apagado, o trecho em duas linhas, o estragado), a lista, as conversas (a ordem, as respostas de respostas, a solta), aplicar o callback, os argumentos, a contagem do `content.xml` e o `livro.json`;
  - nativo: o JSON do autor, com as aspas e a barra escapadas;
  - widget, `fase4_comments_test`: o Ctrl+Alt+C com o foco, comentar, a marca, responder, ir ao trecho, resolver e os resolvidos, reabrir, excluir, o modo só leitura e a contagem no fichário;
  - integração (o passo 30): o autor com aspas, comentar a primeira palavra (o trecho), responder, resolver, salvar, a contagem do `content.xml`, reabrir com a conversa na ordem do texto, e excluir.

## D-089 · O controle de alterações e o modo Leitura

A Etapa 4 da Fase 4: os três modos (Editando, Revisão e Leitura) e o painel Alterações. A comparação de documentos fica de fora, pela sonda.

- **A sonda** (`lok_script`, na 24.2), conferida pelo estado:
  - `.uno:TrackChanges` liga e desliga a Revisão, e `.uno:ShowTrackedChanges` mostra ou esconde as marcas do motor na página. Os dois mandam o estado (`true`/`false`);
  - a lista vem pelo `getCommandValues(".uno:AcceptTrackedChanges")`: o índice, o autor (o mesmo `.uno:Author` dos comentários, D-088), o tipo (`Insert`, `Delete`, os de formatação), a descrição do motor ("Inserir “Ele miava.”"), a data e o trecho (`textRange`, em twips). Ela vem na ordem do motor, não na do texto;
  - `.uno:AcceptTrackedChange` e `.uno:RejectTrackedChange` aceitam ou rejeitam a do cursor sem argumento, ou uma pelo índice (`{"AcceptTrackedChange": {"type": "unsigned short", "value": n}}`). Os "todas" funcionam;
  - `.uno:NextTrackedChange` e `.uno:PreviousTrackedChange` selecionam a seguinte ou a anterior;
  - os estados `AcceptAllTrackedChanges` e `AcceptTrackedChange` (`enabled`/`disabled`) dizem se há alterações e se há uma no cursor;
  - os callbacks 30 e 31 (`REDLINE_TABLE_SIZE_CHANGED` e `REDLINE_TABLE_ENTRY_MODIFIED`) chegam a cada mudança, inclusive a cada tecla na Revisão;
  - apagar, na Revisão, um trecho inserido na própria Revisão some com ele (não vira exclusão);
  - salvar em ODT guarda as alterações (`text:tracked-changes`).
- **A lista só com o painel aberto** (`DocumentController.liveChanges`): os callbacks 30 e 31 viram um aviso só (`TrackedChangesChanged`), e o controlador pede a lista numa pausa de 300 ms. Com o painel fechado, o aviso é ignorado, e a lista não fica na memória. Os estados do motor bastam para os comandos.
- **Os três modos**, na barra de status (três botões), no menu Revisar e na faixa Revisão:
  - **Editando:** o normal;
  - **Revisão:** o controle de alterações ligado no motor (Ctrl+Shift+E, como no Word, livre nos dois jogos de atalhos). O modo é o estado do motor, então segue o documento: cada aba tem a sua Revisão, e um DOCX revisado abre nela;
  - **Leitura:** a página sozinha, com uma barrinha em cima (o título, a página, "As setas e o Page Down folheiam" e "Sair da leitura (Esc)"). Sem a faixa, o trilho, os painéis e as réguas. O controlador fica em `reading`, que tira o `canEdit`: nada se digita, apaga ou aceita. As setas, o espaço e o Page Up/Down vão ao motor como Page Up/Down. O Esc sai por um tratador do teclado, como no zen, e volta ao modo de antes (a Revisão continua ligada, se estava). A Leitura vale para a tela, não para o documento.
- **O painel Alterações** (no trilho):
  - a chave "Revisão: marcar o que eu mudar" e "Mostrar na página";
  - a anterior e a próxima, "Aceitar todas" e "Rejeitar todas";
  - a lista na ordem do texto, com o tipo, o autor, a data e a descrição do motor, e Aceitar e Rejeitar em cada uma, pelo índice;
  - o clique leva ao começo do trecho, como nos comentários.
- **Os comandos:** os três modos, o painel, mostrar, a anterior, a próxima, aceitar e rejeitar a do cursor, e todas. Eles estão no menu Revisar e na faixa (os grupos Controle, Alterações e Leitura).
- **O trilho rola:** com o Comentários e o Alterações, ele passou da altura de uma janela baixa com a interface a 200%.
- **Comparar e combinar** (a sonda num documento à parte, como o plano pedia):
  - o `.uno:CompareDocuments` com a `URL` marca as diferenças, mas fechar o documento depois derruba o LibreOffice ("Unspecified Application Error"), como no D-081;
  - o `.uno:MergeDocuments` trava (deve esperar uma janela do motor);
  - **uma saída possível:** comparar num processo à parte. Abrir, comparar, gravar o ODT e sair sem fechar o documento dá um arquivo com as diferenças marcadas, que o Quill abriria numa aba com o painel Alterações. Custa um segundo LibreOffice durante a comparação. Fica para o Francisco decidir.
- **A memória:** com o painel fechado, nada novo fica guardado (a lista é solta ao fechar). Pelo `tool/ab.py 09b5994` (o `capitulo-30p.docx`, 5 rodadas, a mediana), a memória anônima variou de −3,6 a +3,9 MB: +1,1 com o capítulo, +2,0 depois de rolar e +3,9 depois de digitar. A tecla (p95) foi de 9,5 para 9,6 ms, e o rolar ficou em 59,5 fps. O caminho de digitar não mudou fora da Leitura (um `if` no `DocumentView`), então deve ser a variação entre as rodadas, como no D-088.
- **Os testes:**
  - unidade, `track_changes_test`: a lista (os tipos, a data, o trecho, a vazia, a estragada), os callbacks 30 e 31, a ordem do texto;
  - widget, `fase4_review_test`: o Ctrl+Shift+E, a lista só com o painel e na pausa, ir ao trecho, aceitar pelo índice, rejeitar todas, mostrar na página, a chave da Revisão, fechar o painel; a Leitura (sem a faixa, nada se digita, as setas folheiam, o Esc sai); a Leitura que guarda a Revisão;
  - integração (o passo 31): a Revisão marca a exclusão e as duas inserções, com o autor; aceitar uma pelo índice, rejeitar as outras; na Leitura, nada se aceita; o ODT salvo guarda a pendente.
- **Emenda (01/12/2026, a Etapa 6 dos ajustes, M7): as cores da Revisão saem dos tokens.** A inserção e a deleção saíam na mesma cor, a do autor: o perfil não dizia nada em `/org.openoffice.Office.Writer/Revision/TextDisplay`, e o `Color` -1 da 24.2 é "a cor do autor".
  - **As sondas** (`roteiros/m7-*.txt`, num perfil copiado; os ladrilhos pelo passo novo `dump` do `lok_script` e lidos pelo `m7-linhas.py`): com o `Insert/Color` azul e o `Delete/Color` vermelho no `registrymodifications.xcu`, a inserção sai azul e sublinhada e a deleção vermelha e riscada (o `Attribute` 3 de cada grupo já é o sublinhado e o riscado: não entra no perfil). O negrito marcado (`ChangedAttribute`) também saía na cor do autor. A barra das linhas alteradas (`LinesChanged`) é preta por padrão. No papel escuro (D-074), os dois tons continuam distintos.
  - **O motor só lê ao ligar** (`m7-vivo`): uma macro pela `ConfigurationUpdateAccess` grava a configuração (lida de volta), mas o Writer não a relê, nem no documento aberto nem num aberto depois. Como a cor da ortografia (D-067), vale o par do tema com que o Quill abriu; trocar de tema muda as cores da Revisão na próxima vez. Sem macro.
  - **O que mudou:** os tokens `changeInsert` e `changeDelete` em cada tema (o alto contraste com os dele); o `PaperScheme.insert` e o `delete` (o `paperSchemes`); o `LoProfile.ensureSettings` escreve o `Color` do `Insert`, do `Delete` e do `ChangedAttribute` (este com a cor da inserção) a partir do esquema `current`, que num tema escuro já é o claro irmão; o `_removeOurItems` os tira antes de regravar. A barra fica preta: é a tinta nos papéis claros e vira a tinta clara na inversão. Os ícones do painel Alterações usam os mesmos tokens (`changeKindColor`), e o texto do cartão fica na cor de sempre.
  - **Os testes:** `revision_colors_test` (o perfil, o claro irmão, três gravações sem repetir, e, para cada tema, os tons a pelo menos 60° e o contraste de 3:1 contra o papel como a pessoa vê, depois do `PaperInvert.apply`), o `fase4_review_test` (os ícones) e a integração `revision_and_paste_test` (os pixels das duas cores, no claro e no escuro, contados pelo `pqk_debug_tiles`).

## D-090 · As referências

A Etapa 5 da Fase 4: o sumário no capítulo, as legendas, os índices de figuras e de tabelas, os marcadores, a referência cruzada e o índice remissivo, também no compilar.

- **A sonda** (`lok_script`, na 24.2), conferida pelo arquivo gravado:
  - **nativos, sem janela:**
    - `.uno:InsertBookmark` com o `Bookmark` insere (responde `success: false`), e `.uno:DeleteBookmark` apaga, como no D-079;
    - `getCommandValues(".uno:Bookmarks")` lista os marcadores da pessoa;
    - o `.uno:InsertField` com o `Type` 13 (o `GetRef`) faz a referência a um marcador (`SubType` 2, o `Name`) ou a uma legenda (`SubType` 1, o `Name` da sequência e o número interno no `Content`). O `Format` é a parte: 0 a página, 2 o texto, 3 acima/abaixo e 5 a categoria com o número. O `TypeName` não serve;
    - o `Type` 23 é o campo de sequência (a legenda). Ele só entra na sequência que o LibreOffice já tem pelo nome da interface do motor, que é pt-BR (`Language=pt-BR` no `LokEngine`): "Figura" e "Tabela". Pelo nome do arquivo ("Figure"), nasce uma segunda sequência, que o índice de figuras não vê;
  - **só por janela** (travam o LOK): o sumário (`.uno:InsertMultiIndex`), a legenda (`InsertCaptionDialog`) e a entrada do índice (`InsertIndexesEntry`);
  - **o `.uno:JumpToMark` não vai** a um marcador;
  - **o `.uno:UpdateAllIndexes` numa aba aberta trava a edição:** depois dele, o motor manda um `DeleteSection` estranho, e nada mais se digita. O `UpdateCurIndex` vai bem, mas só atualiza o índice do cursor. No documento oculto do compilar (D-086), o `UpdateAllIndexes` continua bom.
- **As macros do perfil:** uma biblioteca Basic do Quill (`PsitoQuill`, o módulo `Referencias`, em `quill_macros.dart`), no perfil que é só dele.
  - Ela é gravada pelo `LoProfile.ensureMacros` a cada vez que o motor liga, e registrada no `user/basic/script.xlc`. Num perfil novo, o motor troca a lista ao ligar (copia a dele), então o `LokQuillKit` grava de novo no `KitReady`, antes do primeiro documento. Pela sonda, a lista é lida quando o primeiro documento abre.
  - O `DocumentController` despacha `macro:///PsitoQuill.Referencias.Sub(args)` pelo `postUnoCommand`. A macro age no documento da aba da tela (o `ThisComponent` do quadro que despachou). A integração confere que a outra aba não muda.
  - **Os argumentos vão no endereço,** e o Basic avalia a chamada. Por isso:
    - todos entre aspas: na 24.2, um número sem aspas antes de um texto entre aspas faz a chamada não acontecer;
    - o texto, em hexadecimal (`MacroText`, decodificado pelo `De` com o `Chr`; o `ChrW` só existe no modo VBA);
    - os nomes que o Quill gera, só com letras sem acento, números e `_` (`MacroName`).
    - Nada que a pessoa escreveu vai cru.
  - **A segurança:** o `DisableMacrosExecution` (D-041) continua travando as macros dos documentos. As da biblioteca do perfil ("Minhas macros") rodam com ele ligado, e foi conferido. O teste confere que o Basic não abre arquivo nem rede nem roda programa: o único serviço que ele cria é o `DispatchHelper`.
  - **As macros:**
    - **`Sumario`, `Figuras` e `Remissivo`:** o índice no começo do parágrafo do cursor, já preenchido. O sumário precisa do `CreateFromOutline`, que na API vem desligado;
    - **`Atualizar`:** todos os índices e os campos, no lugar do `UpdateAllIndexes`;
    - **`MarcarEntrada`:** a seleção, ou com "todas", cada ocorrência da palavra inteira, com as mesmas maiúsculas;
    - **`Legenda`:** o parágrafo novo no estilo Legenda, depois da imagem selecionada ou da tabela do cursor, com "Figura " e o campo nativo (o `Type` 23, pelo `DispatchHelper`; o campo da API fica sem número).
      - O parágrafo entra sem partir o da imagem nem apagar nada: com um parágrafo depois, um vazio antes dele; no fim do texto, um acrescentado (`finishParagraph`). Partir no fim de um parágrafo vazio levava a âncora da imagem para o novo, e o truque de um "x" provisório levava junto um marcador no mesmo ponto (a integração pegou).
      - Com a imagem selecionada, o motor só troca para o modo de texto num temporizador (uns 150 ms na sonda): a macro espera 500 ms antes do campo, só nesse caso;
    - **`RefTitulo`:** a referência a um título da Estrutura, pelo índice e conferida pelo texto (se não bate, vale o primeiro título com o texto).
      - O título ganha um marcador `__RefHeading__quill_…`, como os da janela do LibreOffice. Eles não entram no `getBookmarks()`, então o que o título já tem é achado pelas porções do parágrafo. A 24.2 aceita um só por título;
    - **`IrMarcador`:** leva o cursor até o marcador.
- **As listas da referência cruzada** saem da cópia da Estrutura (`FodtSnapshot.bookmarks` e `captions`), pedida ao abrir a janela.
  - Os marcadores que começam por `_` (os dos títulos, o `_GoBack` do Word) ficam de fora.
  - A legenda guarda o número interno (o do `ref-name`, `refFigure0`) e o texto. Sem o número calculado na cópia, a conta é pela ordem.
  - Num livro, os marcadores dos outros capítulos (lidos do `content.xml`, num isolate) também entram: a referência mostra o erro do motor no capítulo e vale no livro compilado.
- **A interface:**
  - **a faixa Referências** tem os grupos Sumário (inserir e atualizar), Legendas (a legenda e os índices de figuras e de tabelas), Marcadores (o marcador e a referência cruzada), Índice remissivo (marcar, marcar todas e inserir) e Notas (as da Etapa 4 da Fase 3);
  - **o menu Referências** tem o mesmo, menos as notas, que ficam no Inserir;
  - **a janela dos marcadores** (Ctrl+Shift+F5, como no Word): um novo com o nome, conferido (vazio, os caracteres que o LibreOffice recusa, repetido), e a lista com Ir e Excluir;
  - **a janela da referência cruzada:** Títulos, Marcadores ou Legendas, e "Inserir como" (o texto, ou "Figura e número" nas legendas; a página; acima ou abaixo);
  - **Marcar a entrada do índice:** Alt+Shift+X, como no Word.
- **No compilar** (`fodt_join.dart`):
  - o índice de figuras depois do sumário e o remissivo no fim, cada um numa página, como opções da janela e do `compilar.json` (`figuras`, `indiceRemissivo`). O EPUB não leva o remissivo, que precisa das páginas. O `UpdateAllIndexes` do documento oculto os preenche;
  - o sumário e os índices de dentro de um capítulo saem, porque no livro juntado eles virariam os do livro inteiro;
  - **um erro do D-086 consertado:** o prefixo dos ids ia também no `ref-name` das referências a marcadores, que deixavam de achar o marcador (que fica sem prefixo). Agora só as legendas e as notas ganham o prefixo.
- **A memória:** as macros não ficam na memória do Quill, e nada novo é guardado fora da cópia que já existia (as duas listas). Pelo `tool/ab.py a02c1c2` (o `capitulo-30p.docx`, 5 rodadas, a mediana), a memória anônima variou de −2,4 a +0,8 MB. A tecla (p95) ficou em 9,4 ms, e o rolar em 59,5 fps. **Não medido:** o motor carrega o Basic na primeira macro, e o `--bench` não roda nenhuma.
- **Os testes:**
  - unidade, `references_test`:
    - o endereço da macro, o hexadecimal e os nomes recusados;
    - o módulo no XML, sem `ChrW` e sem nada que abra arquivo, rede ou programa;
    - o perfil (a biblioteca, e a lista com ela uma vez só, também depois de o motor trocá-la);
    - os marcadores e as legendas da cópia;
    - os argumentos das referências e o nome do marcador;
    - o livro juntado (os índices dos capítulos fora, os do compilar dentro, os prefixos, sem páginas) e as opções no `compilar.json`;
  - widget, `fase4_references_test`:
    - a faixa (o sumário, os índices, atualizar, a legenda só com a tabela);
    - os marcadores (inserir, o nome que não serve, ir, excluir);
    - a referência cruzada a um título pela página, a um marcador e a uma legenda;
  - integração (o passo 32, num perfil novo e com outra aba aberta):
    - marcar a entrada em todas, o marcador e as duas legendas ("Tabela 1: Léguas", "Figura 1: O rio");
    - as três referências, o remissivo, o sumário e o índice de figuras, atualizar, ir ao marcador e digitar depois;
    - o ODT salvo com tudo preenchido, e a outra aba intocada;
    - no compilar, o ODT com o índice de figuras e o remissivo.

## D-091 · Os ajustes da Estrutura, do parágrafo e das Informações

A Etapa 6 da Fase 4, com o que o Francisco viu no OnlyOffice: a Estrutura com o "Início do documento", o nível e recolher; a cor de fundo do parágrafo, "Não adicionar intervalo entre parágrafos do mesmo estilo", as bordas e as tabulações; e, nas Informações, os parágrafos, os caracteres com e sem espaços e as propriedades editáveis.

- **A sonda** (`lok_script`, na 24.2), conferida pelo FODT gravado:
  - **a cor de fundo:** o `.uno:BackgroundColor` com o `BackgroundColor` (RGB; −1 tira) vale para os parágrafos da seleção e responde `success: false`. O motor manda o estado só depois de mudar a cor, não ao mover o cursor: o botão não mostra a cor atual. O `ParaBackColor` pela API não fez nada;
  - **o resto não tem comando sem janela.** O `.uno:ParaContextMargin` não faz nada. Vão por macros da biblioteca do D-090, num cursor de texto sobre a seleção (valem para cada parágrafo dela):
    - **`Intervalo`:** o `ParaContextMargin`;
    - **`Bordas`:** os lados, a largura, a cor e a distância. Só o `BorderLine2` com o `LineWidth` vale, e os nomes são `TopBorder`, `BottomBorder`, `LeftBorder`, `RightBorder` e `BorderDistance`: os com `Para` na frente e o `BorderLine` antigo não fazem nada, em silêncio. E, no Basic, um `Dim` com dois `As New` na mesma linha faz a macro inteira não rodar;
    - **`Tabulacoes`:** a posição, o alinhamento (o `TabAlign`) e o preenchimento pelo código do caractere (um texto no `FillChar` some). Sem nenhuma, o `setPropertyToDefault` volta às do estilo;
    - **`Propriedades`:** o título, o assunto, o autor (o `meta:initial-creator`, não quem salvou por último), as etiquetas e o comentário, e o documento fica modificado. Não entra no Ctrl+Z;
  - **o que o motor diz do parágrafo do cursor:** os lados com borda (o estado `.uno:BorderOuter`) e as tabulações (a régua, o callback 35, no `SvxTabAdjust`: 0 esquerda, 1 direita, 2 decimal, 3 centro, 4 automáticas). A largura e a cor da borda, o preenchimento das tabulações e o intervalo, não. O `.uno:ULSpacing` também não traz o intervalo.
- **A janela do parágrafo** ("Parágrafo…", no menu Formatar, no grupo Parágrafo da faixa e no painel Formatar), com Fundo, Intervalo, Bordas e Tabulações, **devolve só o que a pessoa mudou** (`ParagraphChanges`), para não desfazer a formatação que ela não consegue ler. O intervalo começa como o estilo do parágrafo tem (`style:contextual-spacing` na cópia, `StyleProps.noSpaceSameStyle`), e a janela avisa. As tabulações começam pelas da régua, sem o preenchimento.
  - **Não conferido:** se a régua conta as tabulações da margem ou do recuo do parágrafo. Num parágrafo sem recuo, dá igual (a sonda); com recuo, a sonda não recebeu a régua. Se for da margem, mudar as tabulações num parágrafo recuado as desloca pelo recuo.
- **A cor de fundo também fica direto** no grupo Parágrafo da faixa (um `ColorMenuButton` sem a cor atual, `knowsCurrent: false`) e no painel Formatar, com as cores claras do realce.
- **A Estrutura:** "Início do documento" em cima (o `.uno:GoToStartOfDoc`, também só para leitura), "Mostrar até o nível" (1 a 9, ou todos), recolher e expandir cada título com filhos, e expandir e recolher tudo. Os recolhidos ficam só no painel, pelo índice, e voltam abertos quando muda o número de títulos. Com o título atual escondido, fica marcado o de fora que o contém.
- **As Informações:** as palavras e os caracteres com espaços (do motor), os caracteres sem espaços e os parágrafos (do `meta:document-statistic` da cópia), e as propriedades num formulário, da cópia (`odfProperties`, o `office:meta`). "Aplicar as propriedades" manda a macro e pede uma cópia nova; com o documento só para leitura, os campos ficam desligados.
- **A memória:** nada novo é guardado além de seis campos na cópia que já existia, e a lista da Estrutura continua preguiçosa (os recolhidos são um conjunto de índices). Pelo `tool/ab.py 9098f86` (o `capitulo-30p.docx`, 5 rodadas, a mediana), a memória anônima cresceu +2,9 MB com o capítulo, +4,4 MB depois de rolar e +1,5 MB depois de digitar: abaixo do teto de ~5 MB, mas acima do que a Etapa 5 variou (−2,4 a +0,8). O `--bench` não abre a janela do parágrafo, a Estrutura nem as Informações; o que muda na tela dele é só a faixa (o fundo do parágrafo, a janela e um tamanho a mais no grupo Parágrafo). **Não investigado com o `mapas.py`.** A tecla (p95) ficou em 9,6 ms, e o rolar em 59,5 fps.
- **Os testes:**
  - unidade, `paragraph_format_test`: o estado das bordas, as tabulações da régua, os argumentos das macros (as tabulações em ordem, o hexadecimal das propriedades), as propriedades, as contagens e o intervalo do estilo na cópia, e o módulo Basic;
  - widget, `fase4_paragraph_test`: a Estrutura (o início, recolher, expandir, o nível), a janela do parágrafo (nada sem mudança, só o fundo, as bordas, as tabulações pela régua) e as Informações (as contagens, as propriedades);
  - integração (o passo 33): o fundo, o intervalo, as bordas e as tabulações nos dois parágrafos da seleção, as propriedades no `meta.xml` e de volta na cópia, e tirar as bordas e as tabulações.
- **Emenda (01/12/2026, a Etapa 7, M5, D-102): as tabulações vão por diferença.** A janela do parágrafo e a régua mandam `PorTabulacao`, `TirarTabulacao` e `MoverTabulacao`; a `Tabulacoes` só volta às do estilo. Com isso, o preenchimento que a régua não lê (os pontinhos do sumário feito à mão) não se perde quando se muda outra tabulação, e um trecho de vários parágrafos põe ou tira a tabulação em cada um, com as dele. **A medida:** o motor diz as tabulações da margem esquerda, e a API e o FODT as medem do recuo do parágrafo (a sonda `m5-medida`); a janela, que lia as da régua como se fossem do recuo, mostrava um parágrafo recuado com as tabulações deslocadas (o "Não conferido" acima: era da margem).

## D-092 · Os ajustes da Página Inicial, do Layout e do Inserir

A Etapa 7 da Fase 4, com o que o Francisco viu no OnlyOffice: o pincel, o Aa e as listas de vários níveis; as colunas, os números de linha, a cor da página, a marca d'água e organizar as imagens; a caixa de texto e a data e a hora.

- **A sonda** (`lok_script`, na 24.2), conferida pelo FODT gravado:
  - **nativos, sem janela** (todos respondem `success: false` e funcionam):
    - **o pincel:** o `.uno:FormatPaintbrush` liga, e a próxima seleção pelo mouse ganha a formatação. O motor diz o estado (`true`/`false`). No Quill, o mouse vai ao motor, então vale; a seleção pelo teclado não aplica, como no LibreOffice;
    - **o Aa:** os `.uno:ChangeCaseToSentenceCase`, `ToLower`, `ToUpper`, `ToTitleCase` e `ToToggleCase`. O `ChangeCaseRotateCase` não fez nada;
    - **as listas de vários níveis:** o `.uno:SetOutline` com um número de 1 a 8 (os modelos da barra lateral). A sonda leu os três primeiros níveis de cada: 1 é "I. A. 1.", 2 é "A. 1. a.", 3 é "1. 1. 1.", 4 é "1. 1.1. a)", 5 é "A. I. a.", 6 é "1) a) 1)", 7 é "1 1.1 1.1.1" e 8 são marcadores. Ficaram o 7, o 1, o 2, o 6 e o 8;
    - **descer e subir o nível:** o `.uno:DecrementLevel` desce, e o `IncrementLevel` sobe. O `.uno:DemoteList` não faz nada;
    - **as colunas:** o `.uno:PageColumnType` com 1, 2 ou 3, no estilo de página do cursor. O motor diz o estado;
    - **a marca d'água:** o `.uno:Watermark` com o `Text`, o `Angle`, a `Transparency` e a `Color`. O motor a põe no cabeçalho de cada estilo de página, como uma forma `PowerPlusWaterMarkObject`, e liga o cabeçalho. O `Text` vazio tira;
    - **a ordem da imagem:** o `.uno:BringToFront`, o `SendToBack`, o `ObjectForwardOne` e o `ObjectBackOne` ficam ligados com a imagem selecionada. **O efeito não foi conferido:** com uma imagem só, a ordem não muda nada no arquivo, e a segunda inserida trocou a primeira, que estava selecionada;
    - **agrupar:** o `.uno:FormatGroup` fica desligado com uma imagem: a 24.2 só agrupa formas de desenho, e o Quill não tem formas. **Ficou de fora;**
  - **por macro** (a biblioteca do D-090):
    - **os números de linha (`Linhas`):** o `LineNumberingProperties`, de 5 em 5, sem contar as linhas vazias;
    - **a cor da página (`CorPagina`):** o `FillStyle` e o `FillColor` do estilo de página do cursor; o `NONE` tira. O `.uno:FillPageColor` da 24.2 ignora a cor e põe o azul padrão;
    - **a caixa de texto (`Caixa`):** um `TextFrame` de 6 cm no parágrafo do cursor, com o cursor dentro dela. O `.uno:DrawText` pede um arrasto do mouse, e o `InsertFrame` abre uma janela;
  - **a data e a hora** já eram campos (D-075); agora estão também no grupo Texto do Inserir.
- **O que a cópia diz da página** (`PageSetup`): os números de linha (o `text:linenumbering-configuration`, ligado sem o `number-lines="false"`), a cor do estilo Standard e o texto da marca d'água. O botão da cor e o "Tirar a marca d'água" leem dali.
- **A interface:**
  - **a faixa Início:**
    - o pincel na Área de transferência, em todos os tamanhos. No do meio, o recortar sai (fica no Ctrl+X, no Editar e no menu de contexto). No menor, o colar e o pincel ficam pequenos, um sobre o outro;
    - o Aa na primeira linha da Fonte, depois do tamanho, como no OnlyOffice: a lista de fontes fica um botão mais estreita, e o grupo não cresce;
    - a lista de vários níveis no Parágrafo, com descer e subir um nível;
  - **a faixa Layout:** as Colunas (o menu e os números de linha), o Fundo da página (a cor e a marca d'água), e a Ordem (a ordem e o alinhamento da imagem). A faixa Layout rola de lado quando falta espaço;
  - **a aba Imagem** ganhou a Ordem;
  - **o Inserir:** o grupo Texto, com a caixa de texto e a data e a hora;
  - **os menus:** o Formatar tem o pincel, o Aa, as listas, as colunas, os números de linha, a marca d'água e a ordem; o Inserir tem a caixa de texto;
  - **a janela da marca d'água:** o texto, a cor (cinzas e claras) e a direção (diagonal ou horizontal), com 50 % de transparência. A janela avisa que ela vai no cabeçalho: tirar o cabeçalho a tira junto.
- **Um erro consertado:** os comandos que pedem uma seleção (o Aa, e o "Marcar a entrada" do D-090) ficavam com o estado velho na faixa memoizada (D-037), porque a seleção não mudava a `stateRevision`. Agora ela muda quando a seleção aparece ou some, não a cada retângulo de um arrasto.
- **As cores** da página e da marca d'água são do documento: ficam no `doc_colors.dart`, como as do realce.
- **A memória:** nada novo fica guardado além de três campos na cópia que já existia. Pelo `tool/ab.py 6ffeb24` (o `capitulo-30p.docx`, 5 rodadas, a mediana), a memória anônima variou de −1,2 a +1,4 MB. A tecla (p95) ficou em 9,6 ms, e o rolar em 59,5 fps. **Não medido:** o motor fazendo a marca d'água e as colunas, que o `--bench` não liga.
- **Os testes:**
  - unidade, `layout_format_test`: a cor do Standard, a marca d'água e os números de linha na cópia, os modelos de lista e as macros novas;
  - widget, `fase4_layout_test`: o pincel e o estado dele, o Aa com uma seleção, a lista de vários níveis e descer um nível; as colunas e o estado, os números de linha, a cor da página e a janela da marca d'água; a ordem só com uma imagem; a caixa de texto;
  - integração (o passo 34): maiúsculas, a lista com o subitem, duas colunas, os números de linha, a cor da página, a marca d'água, a ordem da imagem e a caixa de texto no ODT gravado (o `content.xml` e o `styles.xml`), e tirar tudo de volta pela cópia.

## D-093 · As Preferências e os modelos

A Etapa 8 da Fase 4, com o que o Francisco viu no OnlyOffice: as regras da ortografia, personalizar o acesso rápido, escolher cada atalho e "Novo a partir do modelo".

- **A sonda** (`lok_script`, na 24.2):
  - **a ortografia:** o `IsSpellUpperCase` e o `IsSpellWithDigits` (`/org.openoffice.Office.Linguistic/SpellChecking`).
    - Mudar com o motor ligado, pela `LinguProperties` de uma macro, grava no perfil, mas não refaz a verificação: as palavras já marcadas continuam, mesmo desligando e religando o `.uno:SpellOnline`.
    - Com o valor no perfil antes de ligar, "XPTOZQ" e "abcqz123" deixam de ser marcadas (o menu de contexto vem sem a ortografia).
    - Por isso, a regra vai no perfil a cada vez que o Quill liga (`LoProfile.ensureSettings`, como as travas do D-041), e as Preferências avisam que vale na próxima abertura. O LibreOffice regrava o arquivo com o valor da sessão; o Quill tira o dele e põe o das Preferências;
  - **o modelo:**
    - o motor grava um `.ott` (o formato `ott`, o `mimetype` de modelo);
    - **abrir o `.ott` direto edita o próprio modelo,** com a trava ao lado dele, e não um documento novo. Por isso, o "Novo a partir do modelo" converte o modelo numa cópia (o `pqk_convert`, no documento oculto), na pasta das cópias, e abre a cópia sem arquivo.
- **O acesso rápido** (Preferências › Acesso rápido): os botões antes do Arquivo, na faixa, até 12, na ordem que a pessoa escolhe (adicionar qualquer comando, subir, descer, tirar, voltar ao padrão). Ficam nas preferências (`acessoRapido`).
- **Os atalhos** (Preferências › Atalhos de teclado): cada comando pode ter o seu, por cima do jogo escolhido (`atalhosProprios`, o id e o atalho; vazio tira o do jogo).
  - O `CommandRegistry.overrides` vale para a tecla, para as dicas dos botões e para os menus.
  - A janela captura a próxima combinação. Ela precisa de Ctrl ou Alt, ou ser uma tecla F: uma letra sozinha, ou com Shift, é texto.
  - Quando a combinação já é de outro comando, a janela avisa, e atribuir a tira dele. "O do jogo" devolve o padrão (e tira o atalho de quem estava com ele), "Sem atalho" tira, e o igual ao do jogo não fica guardado.
  - A lista tem um campo de procurar, pelo nome ou pelo atalho, e "Voltar todos ao jogo".
- **Os modelos** (`templates.dart`):
  - **"Salvar como modelo…"** (no Arquivo) grava os estilos do documento da tela, sem o texto, na pasta de modelos do Quill (`~/.config/psito-quill/modelos`). Sai da cópia FODT (`stylesOnly`, como no D-075), e o motor converte para `.ott`;
  - **"Salvar os estilos como modelo do livro"** (no Livro) grava o `estilos.ott` na pasta do livro. Ele é o primeiro do "Novo a partir do modelo", e **o capítulo novo do livro nasce dele** (o `BookController.addChapterFrom`, sem texto), como o `PLANO.md` previa. Um capítulo dividido continua vindo do resto do texto;
  - **"Novo a partir do modelo…"** abre a janela com o do livro e os da pasta, e "Abrir a pasta dos modelos". O documento novo é uma aba sem arquivo (`DocTab.asNew`): salvar pede o nome, e a aba não mostra o nome da cópia. A cópia fica na pasta das cópias, que a limpeza do início apaga (D-044).
- **A memória:** nada fica guardado além de duas listas pequenas nas preferências; a lista dos atalhos só existe com a seção aberta. Pelo `tool/ab.py beb1c92` (o `capitulo-30p.docx`, 5 rodadas, a mediana), a memória anônima variou de −2,1 a 0,0 MB. O rolar ficou em 59,5 fps. A tecla (p95) subiu para 13,6 ms na build anterior e 13,8 ms nesta, nas duas igual: a máquina estava mais ocupada nesse dia.
- **Os testes:**
  - unidade, `preferences_templates_test`: o atalho guardado e lido, o escolhido por cima do jogo, atribuir o de outro, voltar ao jogo, uma letra sozinha, as preferências novas no arquivo, as regras no perfil (sem repetir depois de o LibreOffice regravar), a lista e o nome dos modelos; e, no `book_test`, o capítulo novo do `estilos.ott`;
  - widget, `fase4_preferences_test`: o atalho com o aviso de conflito (e o Ctrl+N passa a pôr itálico), o acesso rápido (tirar, subir, voltar ao padrão), a regra da ortografia, o novo a partir do modelo sem arquivo e salvar como modelo (o nome repetido);
  - integração (o passo 35): os estilos de um capítulo num `.ott` sem o texto, o novo a partir dele sem arquivo e sem trava ao lado do modelo, e o modelo intocado.

## D-094 · O zoom da barra de status sem o controle deslizante

O Francisco viu, depois da Fase 4 (25/11/2026), que o controle deslizante não fazia mais sentido.

- **O zoom é a lupa −, a porcentagem e a lupa +** (`ZoomControl`, no lugar do controle deslizante do D-043 e do limiar de 1050 px do D-058). Os botões são os comandos de antes (de 10 em 10 %, com o Ctrl+- e o Ctrl+=), e a porcentagem continua abrindo o menu (100 %, ajustar à largura, à página). A porcentagem tem largura fixa, para os botões não pularem quando o número muda.
- **Por quê:** o controle deslizante ocupava a barra, sumia nas janelas estreitas e não dava um valor exato; os botões e o menu já faziam tudo.
- **A memória:** o `ZoomControl` virou um `StatelessWidget`, sem o estado do arrasto. O texto `zoomSlider` saiu dos `.arb`.
- **Os testes:** widget, `fase2b_space_test` (− % + nessa ordem, em cada tamanho de tela, sem o controle deslizante) e `fase2b_shell_test` (as lupas vão de 10 em 10 %, e o número acompanha).

## D-095 · Os sons da máquina de escrever

O Francisco pediu, depois da Fase 4 (25/11/2026): o modo máquina de escrever com o som das teclas, e o sino como numa máquina de verdade, perto da margem.

- **Quando tocam:** onde houver a máquina de escrever, que hoje é o zen com ela ligada (`zenTypewriter`), e só com a preferência ligada (Preferências › Geral, "Sons da máquina de escrever", ou o botão Som da barrinha do zen). Começam desligados. O volume é Baixo, Médio ou Alto (0,3, 0,6 e 1).
- **Os sons** (`typewriter_sound.dart`, `soundForText` e `soundForVclKey`):
  - a tecla, a cada texto confirmado (o caractere ou o IME), em rodízio entre seis batidas, para não soar como a mesma repetida;
  - o espaço (e o Tab), entre duas batidas mais graves;
  - o Backspace e o Delete, a batida grave mais baixa;
  - o Enter, o retorno do carro;
  - as setas e o resto não fazem som.
- **O sino perto da margem** (`MarginBell`): numa máquina, ele toca uns oito caracteres antes do fim da linha. Aqui, quando o cursor passa a meia polegada (720 twips) da margem direita digitando, uma vez por linha; uma linha nova (a palavra quebrou, ou o Enter) arma de novo. A margem sai da régua do motor (o `pageOffset`, a margem esquerda e a largura do texto), que chega mesmo com a régua escondida. O recuo direito do parágrafo não conta.
- **As teclas são gravações; o sino é sintetizado** (`core/typewriter_sound.cc`, `assets/sons/`):
  - a primeira versão sintetizava tudo (um ruído passado por ressonadores; depois, as batidas do dedo, da haste, do escape e da volta da tecla). O sino ficou bom; as teclas, para o Francisco, não pareciam uma máquina;
  - as teclas, os espaços e o retorno são cortes da gravação de uma Smith Corona Corsair, de megashroom no Freesound, em domínio público (CC0), escolhida pelo Francisco entre duas máquinas e três retornos. Saíram da prévia em MP3 (o original pede uma conta), decodificada pelo GStreamer, com as batidas achadas pela subida do volume e escolhidas entre as isoladas, todas com o mesmo volume. Os créditos ficam em `assets/sons/LEIA-ME.md` e no `README`;
  - os WAVs (PCM de 16 bits, mono, 44,1 kHz, 304 KB) vão nos assets do app; o plugin os lê ao ligar (um leitor de WAV mínimo, que recusa outro formato) e os solta ao desligar. Sem os arquivos, só o sino toca. Com o som ligado, os sons ocupam uns 450 KB;
  - o sino são as parciais de um sino pequeno (1, 2,76 e 5,40 da fundamental), sintetizadas ao ligar.
- **Tocados pelo PulseAudio** (o PipeWire fala com ele), numa thread própria (`pqk-som`), que mistura as vozes em pedaços de 5 ms. A `libpulse-simple.so.0` é aberta por `dlopen` no primeiro som, com as poucas declarações da API simples escritas no código: não há dependência nova para compilar, e o pacote só a recomenda (`libpulse0`, `pulseaudio-libs`). Sem a biblioteca ou sem servidor, o som fica mudo, sem erro, e o tocador só tenta de novo depois de 5 s. A saída fecha depois de 10 s sem som.
  - **A sonda:** abrir a saída leva 20 ms, a latência é de 10 ms (20 ms no buffer, tocando a partir de 5 ms), e a biblioteca carregada soma uns 3,6 MB num processo vazio.
- **A memória:** o plugin só liga os sons no zen com a máquina de escrever e a preferência; fora disso, desliga e solta os sons. Com o som desligado (o padrão), nada é criado: nem a thread, nem os sons, nem a biblioteca. Pelo `tool/ab.py 53106cb` (o `capitulo-30p.docx`, 5 rodadas, a mediana, com o som desligado), a memória anônima variou de −2,0 a +1,0 MB; a tecla (p95) foi de 12,1 para 12,4 ms, e o rolar ficou em 59,5 fps. **Não medido:** o app com o som ligado (o `--bench` não entra no zen); pela sonda, a biblioteca soma uns 3,6 MB, mais os 450 KB dos sons.
- **Os testes:**
  - nativo, `typewriter_sound_test`: os sons gravados lidos da pasta (seis teclas, dois espaços, o retorno) e o sino, o rodízio e o retrocesso, sem os arquivos só o sino, o leitor de WAV (recusa o que não é WAV e o estéreo), o misturador (a saturação, o teto de vozes), e o tocador com uma saída falsa (desligado não abre, ligado toca no volume, fecha depois do silêncio, reabre, e sem servidor fica mudo sem tentar a cada tecla);
  - unidade, `typewriter_sound_test`: o som de cada texto e tecla, a margem pela régua, o sino uma vez por linha, as preferências;
  - widget, `typewriter_sound_test`: fora do zen nada liga; no zen, a tecla, o espaço, o Backspace e o retorno; o sino perto da margem, uma vez; o botão Som; sair do zen ou desligar a máquina de escrever desliga o plugin.
- **Não verificado:** os sons nos alto-falantes de verdade (os testes usam uma saída falsa) e a latência sentida ao digitar.

## D-096 · A janela de salvar do plugin e o aviso de formato

A Etapa 1 dos ajustes do uso (C2, 30/11/2026). Escolher "Documento do Word (.docx)" no "Salvar como" gravava um ODT com o nome `.odt`: o `file_selector_linux` 0.9.4 nunca devolve o filtro escolhido (o TODO do flutter/flutter#107093), e o GTK não troca a extensão do nome quando se troca o filtro. O ramo do `activeFilter` no `pickSave` era código morto.

- **A janela de salvar é do plugin** (`pqk_pick_save`, `PQK_EVENT_SAVE_PICKED`), no molde do `pqk_print_pdf` do D-076: um `GtkFileChooserDialog` modal, ligado à janela do app, com a confirmação de sobrescrever, os filtros com `*.ext` e `*.EXT`, e o filtro da extensão do nome escolhido no começo. O `notify::filter` troca a extensão do nome no campo (`replaceExtension`, em `core/file_names.cc`, pura e com teste nativo), e a resposta traz o índice do filtro e o caminho. O job vive enquanto a janela existe e é apagado no `destroy` dela; uma janela destruída sem resposta conta como cancelar. O caminho vai em UTF-8 (`g_filename_to_utf8`): um nome no disco que não converte também conta como cancelar, em vez de quebrar a leitura do evento.
  - **Por que não o `file_selector`:** ele não devolve o filtro, e não há como trocar a extensão com a janela aberta.
  - **Por que não o `GtkFileChooserNative`:** fora de um sandbox, ele é este mesmo diálogo por dentro, mas não garante o `notify::filter` nem o `set_current_name` com a janela aberta, e a troca ao vivo é o conserto. O custo: os textos (o título, Salvar, Cancelar) vêm da l10n (`SaveDialogText`).
  - **O adaptador** é o `KitFileDialogs` (Decorator do `SystemFileDialogs`): o `pickSave` vai pelo kit, e o resto delega. Uma janela de cada vez: uma segunda chamada com uma aberta devolve null.
- **A regra da extensão** (`resolveSavePath`, em `files/save_target.dart`): a extensão conhecida do nome vale (é o que a pessoa vê); sem extensão, ou com uma desconhecida, entra a do filtro, ou a sugerida. Um nome que é só a extensão (`.docx`) conta como extensão.
- **O aviso de formato:** salvar como DOCX e seguir editando deixa o documento no `.docx`, e o Ctrl+S seguinte gravaria DOCX em silêncio, perdendo o que só o ODT guarda (as marcas do Quill, os campos, as cenas). O mesmo vale para um `.docx`, `.rtf`, `.doc` ou `.txt` aberto. O `Workspace.save()` pergunta uma vez por arquivo, por sessão (`onForeignFormat`; os caminhos ficam só na memória): "Manter <formato>", "Salvar em ODT…" (o "Salvar como" com o nome em `.odt`) ou "Cancelar". O "Salvar como" não avisa (quem escolheu o formato foi a pessoa); o só leitura vai ao "Salvar como" antes; sem ninguém para perguntar, salva no formato do nome. Fechar a aba e sair passam pelo `save()`, e avisam também. O salvamento automático (o `exportCopy`) e os capítulos (ODT) não avisam.
- **A memória:** a janela só existe aberta; do lado do Dart, um `bool` e o conjunto dos arquivos avisados. Pelo `tool/bench.sh` (mediana de 3, o mesmo dia), o pico do RSS foi de 475,5 para 475,6 MB, e o `rss_30p`, de 451,9 para 453,7 MB. **Não medido:** o RSS depois de abrir e fechar a janela três vezes (o bench não abre a janela; fica com o Francisco).
- **Os testes:** nativo, `file_names_test`; unidade, `save_target_test`, `file_dialogs_test` (o adaptador com o kit falso), `lok_payloads_test` (o `parseSavePicked`, que usa só a primeira quebra) e `workspace_test` (o aviso: uma vez, manter, ODT, cancelar, o RTF, sair, depois do "Salvar como", o só leitura); widget, `editor_page_test` (a janela do aviso: os três botões, o Esc, os nomes no leitor de tela); integração, o passo 10 do `engine_test` confere que o `.docx` é um zip com o `word/document.xml`. **Não verificado:** a janela do GTK em si (a troca da extensão, a sobrescrita), que não se automatiza sem mexer no mouse.

## D-097 · Colar entre abas passa a área de transferência do motor (o C1)

> **Substituído em parte pelo D-098:** o `pasteFrom` saiu. O `getClipboard` volta vazio nas vistas que existiam quando algum documento fechou, o que acontece logo no app. O colar do Quill agora passa pelas macros `Copiar` e `Colar`. A causa, a investigação e o invariante da tela continuam valendo.

A Etapa 2 dos ajustes do uso (C1, 30/11/2026). O relato era "o texto digitado não aparece no documento novo, que fica marcado como modificado". O plano (`docs/AJUSTES-ETAPA2.md`) supunha um defeito da tela, entre os ladrilhos e o Dart, com quatro hipóteses (a vista do LOK depois de fechar uma aba de fundo, a área visível na troca, o papel, o anúncio das vagas). **Os testes derrubaram as quatro**: nos roteiros do `lok_script` e nos oito cenários da integração, o texto digitado aparece. O passo que faltava veio do Francisco: o texto não era digitado, era **colado**, de um capítulo do livro, numa aba nova (Ctrl+O). E o arquivo salvo abria em branco: o texto nunca entrava.

- **A causa** (o roteiro `c1-colar`): o colar do Quill usa o `.uno:Paste` quando a área do sistema ainda tem o que o próprio Quill copiou, para manter a formatação. Mas a área de transferência do LibreOfficeKit é **de cada vista**, e cada aba é um documento com a sua. O `.uno:Paste` na aba nova não cola nada e, mesmo assim, marca o documento como modificado. No mesmo documento, cola. O capítulo de origem não muda.
- **O conserto, escolhido pelo Francisco entre três** (passar a área do motor; guardar a seleção em RTF ao copiar; colar só o texto):
  - o `DocumentController` lembra em que documento se copiou (`_copiedFrom`, o número no motor), e a regra pura `pasteRoute` (`document/paste_route.dart`) decide: o mesmo documento vai pelo `.uno:Paste`, como antes; outra aba ainda no motor vai pelo `QuillKit.pasteFrom`; o que veio de fora, ou de uma aba que já saiu do motor (fechada, ou o limite do D-054), vai como texto simples;
  - o `LokEngine::pasteFrom` (`pqk_paste_from`), na thread do kit, lê todos os formatos da área da origem na vista dela (`getClipboard`), volta à vista do ativo (o `getClipboard` troca a vista corrente), põe a área nele (`setClipboard`) e despacha o `.uno:Paste`.
  - **Por que este:** a formatação vai inteira. No roteiro, o colado tem as mesmas 143 palavras e os mesmos estilos da origem, e a tinta na tela é a do capítulo (25 926 contra 25 936). Nada fica guardado no Dart, e o custo é só na hora de colar. O RTF guardaria uma cópia 2 a 3 vezes o texto e perderia os estilos de parágrafo (virou "Padrão"); o texto simples perderia tudo.
  - **O que fica:** colar de uma aba que já saiu do motor cola só o texto. O formato ODF interno (`application/x-openoffice-embed-source-xml`) não cola pelo `paste` do LOK (5 bytes), mas o `setClipboard` leva todos os formatos.
- **O que a investigação deixou** (a Etapa 2 previa e ficam):
  - **O invariante da tela** (`integration_test/support/screen_invariant.dart`): o que o motor pintou numa vaga, com tinta, é o que o Dart mostra nela, e a tinta mostrada cresce depois de digitar. Sai do `pqk_debug_tiles` (uma linha por vaga pintada, com a tinta contada por `countInk`, `core/tile_ink.cc`, contra a cor do papel), lido sob o mutex de cada vaga e sem guardar nada. A regra: um teste de integração que edita confere os pixels, não só a contagem de palavras. Ele não vê a posição em que o Dart desenha uma vaga, nem uma textura que não recebe o `markFrameAvailable`.
  - **O `lok_script`** ganhou `activate`, `closedoc`, `ink`, `selas`, `pastesel`, `pastetext` e `pastefrom`, e os roteiros ficam em `linux/tools/roteiros/c1-*.txt`.
  - **O `.uno:ChangeTheme` vale por documento** (`c1-tema-fundo`): depois do `PsitoQuillEscuro` numa aba, a outra continua com o papel branco. O D-054 supunha o contrário (emenda abaixo).
- **A memória:** nada novo em uso. O `pqk_debug_tiles` só roda nos testes, o `pasteFrom` só ao colar de outra aba (a área passa de um documento ao outro e os buffers do `getClipboard` são soltos na hora), e o Dart ganhou um `int`. Pelo `tool/ab.py 526ea38` (3 rodadas, o mesmo dia, a mediana), a memória anônima com o capítulo variou +1,7 MB (RSS +2,2), depois de digitar −2,7 (RSS −0,1), e depois de rolar +5,4 (RSS +6,7). Nenhuma linha nova roda ao rolar: é a variação entre rodadas (as etapas vizinhas vão de −3 a +5). Pelo `tool/bench.sh` (mediana de 3), o `rss_30p` foi de 453,3 para 456,6 MB e o pico do RSS, de 476,3 para 476,7. **Não medido:** o pico ao colar um capítulo grande de outra aba (a área existe duas vezes no motor por um instante).
- **Os testes:** nativo, `tile_ink_test`; unidade, `paste_route_test` (a regra), `tabs_test` (colar numa aba nova passa a área do motor; na mesma aba, o `.uno:Paste`; com a origem fechada, o texto), `lok_payloads_test` (o `parseDebugTiles`) e `screen_invariant_test` (o ajudante acusa uma vaga que falta ou um ladrilho trocado); integração, o `blank_document_test`, com os oito cenários do plano e o do relato (copiar de um capítulo, colar numa aba nova: a contagem chega à do capítulo, a tinta cresce, e o arquivo salvo tem o texto). Antes do conserto, ele falhava com "palavras 0 de 143; modificado true".

## D-098 · As pendências do C1: o colar pela macro, o papel de cada aba e a leitura das vagas

> **Emenda (D-099):** o `_lastCopied` saiu. O Quill não compara mais o texto da área com o que copiou: o plugin é o dono da área do sistema, e o dono decide. As macros `Copiar` e `Colar` continuam.

A revisão cética do D-097 deixou sete pendências (`docs/AJUSTES-ETAPA2.md`). Atacadas em sequência, com teste vermelho antes de cada conserto (30/11/2026).

- **O colar entre abas (as pendências 2 e 4, e um defeito novo):**
  - **O achado** (o roteiro `c1-fechar`): na 24.2, depois que **qualquer** documento fecha, o `getClipboard` das vistas que já existiam volta vazio, um `text/plain` de 0 bytes, mesmo para uma cópia feita depois. O `.uno:Paste` na própria vista continua colando. Tudo indica que o LOK guarda as áreas num mapa por vista e o esvazia ao destruir um documento, enquanto cada janela continua com a dela. No app isso acontece logo: o capítulo que abre fecha o documento novo intocado. Então o `pasteFrom` do D-097 só funcionava sem nenhum fechamento antes, como no teste de integração (que fechava tudo e só então abria o capítulo). O `convert` (documento oculto) e o salvar não estragam a área.
  - **O conserto:** o Quill não usa mais a área de transferência do LOK. Copiar e recortar guardam a seleção por uma macro do perfil (`PsitoQuill.Referencias.Copiar`: `getCurrentController().getTransferable()`, num `Global` do Basic, D-090). Colar o que o Quill copiou usa a `Colar` (`insertTransferable`), na mesma aba ou em outra, e até com a origem fechada. O recortar é a `Copiar` e um `.uno:Delete` (o motor dá o mesmo resultado do `.uno:Cut`). O que veio de fora continua como texto simples. Saíram o `pqk_paste_from`, o `paste_route.dart` e o `_copiedFrom`.
  - **Por que este:** é o mesmo objeto que o `.uno:Copy` poria na área (o `SwTransferable`, com o documento de recorte e todos os formatos), sem passar pelo mapa do LOK. Nos roteiros, a aba nova recebe as 143 palavras e os mesmos estilos automáticos e a mesma lista da origem, também depois de um fechamento e com a origem fechada. A `getTextSelection` no formato interno corta no primeiro byte zero (5 bytes), e o RTF e o HTML perdem os estilos de parágrafo.
  - **A memória:** uma seleção guardada, a última copiada, no lugar da que o `.uno:Copy` guardava (que não é mais chamado). Nada no Dart. Pelo `tool/bench.sh` (mediana de 3, que não copia), o `rss_30p` foi de 456,6 para 457,8 MB e o pico do RSS, de 476,7 para 475,7: a variação entre rodadas.
  - **O "não fez nada e ficou modificado"** (a pendência 4) não existe mais: não há `setClipboard` vazio nem `.uno:Paste` sem área.
- **O papel da aba de fundo (a pendência 1):** a emenda do D-054. O `app.dart` só escolhe o papel do tema (`setPaperScheme`), e o controlador aplica a cada aba no `DocumentOpened` e no `DocumentActivated`, se o dela é outro. Uma aba que o limite descarregou esquece o dela e recebe o papel ao reabrir. Trocar de aba sem mudar o tema não manda nada.
- **Fechar uma aba que está reabrindo (a pendência 3):** o `DocumentController.closeTab` espera o motor responder ao abrir e fecha depois, em vez de ignorar. Pelo teclado, a tela fica ocupada enquanto abre (D-066). Quem esbarrava nisso era o `closeAll` da integração.
- **A leitura das vagas (a pendência 5):** o `pqk_debug_tiles` e o `pqk_debug_tiles_luma` liam a chave, o `assigned` e o `dirty` de outra thread, sem trava. Agora rodam na thread do kit, que é a única que escreve: `TaskQueue::runSync` põe a tarefa na fila e espera, roda direto dentro da fila, e volta falso, sem travar, depois do `stop`. O `ink` do `lok_script` passa pelo mesmo caminho. Só os testes chamam.
- **O segundo app que não lançava (a pendência 6):** repetiu nas três rodadas da suíte inteira. O primeiro app sai normalmente, e o segundo nem chega a existir: o erro ("Error waiting for a debug connection") vem 11 ms depois do build, sem lançar nada. É a ferramenta do Flutter, que reaproveita no desktop o leitor de log do primeiro app, já parado. O `test.sh --integracao` agora roda um `flutter test` por arquivo de integração (o LOK também só liga uma vez por processo).
- **O livro de verdade (a pendência 7):** um cenário da integração abre um `.psitobook`, abre o capítulo no lugar do documento novo, copia, cola numa aba nova, salva, fecha e abre de novo.
- **Os testes:** nativo, `task_queue_test` (o `runSync`); unidade, `tabs_test` (o papel das abas de fundo, colar pela macro em outra aba e com a origem fechada, fechar uma aba reabrindo) e `document_controller_test` (copiar e recortar pela macro); integração, o `blank_document_test`, com o Sépia na aba de fundo, o capítulo no lugar do documento novo, a origem fechada e o livro.

## D-099 · A área do sistema é do plugin: o colar com formatação e o Ctrl+Shift+V

A Etapa 3 dos ajustes do uso (C3, M1 e M2, 30/11/2026, `docs/AJUSTES-ETAPA3.md`). Depois do D-098, colar de uma aba do Quill em outra já levava a formatação. Faltava a área do sistema: o que vinha de fora entrava como texto simples, o que saía do Quill chegava aos outros programas sem formatação, e não havia como colar só o texto. A investigação achou sete defeitos da mesma classe, e todos vinham de uma causa: o Quill não sabia quem era o dono da área e comparava o texto.

- **As sondas** (`lok_script`, D-029, os roteiros `c3-*.txt` e os `roteiros/dados/`; o passo novo `pastefile <mime> <arquivo>`, e o `selstat`, com os bytes e os ms da seleção):
  - **O `text/html` é o primeiro formato rico.** O HTML do LibreOffice entra com o título, os parágrafos em "Corpo de texto", o negrito, o itálico e a lista. O de um navegador (`<span style="font-weight:bold">`) entra com o negrito.
  - **O `text/rtf` fica em segundo:** os parágrafos e o negrito entram, mas o corpo vira "Padrão", e a lista some.
  - **A rede:** colar uma `<img src="http://127.0.0.1:8765/…">` fez 5 pedidos ao servidor de teste (`OPTIONS`, `HEAD` e 3 `GET`). O mesmo HTML sem o `src` fez 0. Um RTF com um campo `INCLUDEPICTURE` remoto fez 0 (o campo vira um parágrafo vazio).
  - **O texto:** com `\n`, cada linha vira um parágrafo. Com `\r\n`, cada linha também vira um parágrafo, mas o `\r` fica no fim dele. Com `\r` sozinho, as linhas viram **um parágrafo só**.
  - **A seleção de um capítulo:** o `capitulo-30p` tem 134 KB em HTML (25 ms) e 120 KB em texto (10 ms). Um capítulo do Dustland tem 24 KB em HTML (11 ms).
  - **Uma imagem sozinha:** o texto vem com 0 bytes, e o HTML traz a imagem embutida (`data:`).
  - **Desfazer:** um Ctrl+Z desfaz o colar inteiro, tanto o da macro `Colar` quanto o do HTML.
- **O plugin é o dono da área** (`pqk_clipboard_copy`, `pqk_clipboard_read`, `PQK_EVENT_CLIPBOARD_READ`):
  - **Copiar:** o `LokEngine::copySelection`, na fila do kit, lê a seleção em `text/html` e em texto. O par vai à thread principal (`g_idle_add`), e o plugin faz o `gtk_clipboard_set_with_owner` com um objeto dono próprio. Os alvos são o `text/html` e os de texto, com o `set_can_store` (ao sair, o `GtkApplication` entrega a cópia ao gerenciador da área, se houver um). Sem seleção, a área não muda.
  - **Por que o HTML na hora de copiar,** e não quando outro programa pede: o pedido do GTK é síncrono, na thread principal, e esperar a fila do kit congelaria a janela. Além disso, a seleção pode mudar entre o copiar e o colar.
  - **Ler:** o pedido passa pela fila do kit e depois pela fila do `g_idle`, e as duas são FIFO. Um colar logo depois de um copiar lê a cópia nova (o defeito 2). Com o Quill dono, a resposta é `quill` e o texto da cópia. Com outro dono, vem o `request_targets` e, depois, o primeiro rico da ordem (`pickRichTarget`) ou o texto. Se o dono anuncia o formato e não o entrega, vale o texto.
  - **Os bytes de fora** passam pelo `clipboardToUtf8` (`core/clipboard_bytes.cc`, puro): o UTF-16 com BOM vira UTF-8, e saem o BOM do UTF-8 e os zeros do fim.
  - **Cada pedido aceito recebe exatamente uma resposta.** Sem a janela, a resposta é "vazio". O `pqk_clipboard_read` devolve `false` sem o kit ligado: aí não haverá resposta, e o Dart responde "vazio" na hora. Isto é uma mudança do plano, que previa `void`. Uma geração (`g_kitGeneration`) impede que a resposta pedida a um kit desligado chegue ao seguinte.
  - **O desligar** (`pqk_shutdown`) solta a cópia e limpa a área, se o Quill ainda for o dono, na thread principal.
  - **Só os testes:** o `pqk_debug_clipboard_offer(mime, data)` põe um conteúdo com outro dono, como outro programa. Ele passa pela fila do kit, como o copiar.
- **O Dart** (`system_clipboard.dart`, `paste_plan.dart` e `paste_text.dart`):
  - **A porta `SystemClipboard`** (Ports & Adapters) substitui o `TextClipboard`, que saiu.
    - O adaptador do app é o `KitSystemClipboard`, no molde do `KitFileDialogs`. Os pedidos esperam numa fila de `Completer`s, e cada resposta vai ao mais antigo (um `firstWhere` daria a mesma resposta a dois colares seguidos).
    - Depois de 2 s, o pedido responde "vazio", mas fica na fila: a resposta atrasada é dele, e não do pedido seguinte. Ao descartar o adaptador, ou se o motor fecha os eventos, os pedidos que esperam respondem "vazio".
    - O `MemoryClipboard` serve aos testes. A integração que não testa a área usa o `EngineMemoryClipboard` (`integration_test/support/`), que pede o texto ao motor e não toca a área de quem roda os testes.
  - **A decisão é o `pasteActionFor`,** uma Strategy por função, pura:

    | O que a área tem | Ctrl+V | Ctrl+Shift+V |
    |---|---|---|
    | Uma cópia do Quill | a macro `Colar` | o texto da cópia |
    | Um HTML de fora | o HTML limpo | nada (esse colar pede só o texto) |
    | Um texto de fora | o texto com `\n` | o texto com `\n` |
    | Nada | nada | nada |

  - **O `sanitizePastedHtml`** é obrigatório: a sonda mostrou o acesso à rede.
    - Saem o `<script>`, o `<style>`, o `<iframe>`, o `<object>`, o `<svg>` e os parecidos, com o que têm dentro. Sai também um desses sem o fim, até o fim do texto.
    - Saem o `<link>`, o `<base>` (que faria um endereço relativo virar remoto), o `<embed>`, o `<frame>` e o `<source>`.
    - Saem os atributos que buscam (`src`, `srcset`, `background`, `poster`, `lowsrc`, `dynsrc`, `data`), a não ser os de `data:`, e o `url()` do CSS que não é `data:`.
    - Na dúvida, sai: um endereço relativo e o `file:` também saem. O link (`href`) fica, porque não busca nada.
    - O RTF não é limpo, porque a sonda não mostrou acesso à rede. Pode ser preciso rever isso numa versão nova do LibreOffice.
  - **O `normalizeNewlines`** troca o `\r\n` e o `\r` por `\n`. O plano supunha parágrafos vazios a mais; a sonda mostrou o `\r` sobrando e as linhas juntas, e o conserto é o mesmo.
  - **O `DocumentController`:**
    - **Copiar** é a macro `Copiar` mais o `clipboard.copySelection()`.
    - **Recortar** faz o mesmo e depois o `.uno:Delete`; a ordem na fila do kit lê a seleção antes do corte.
    - **Colar e colar só o texto** leem a área, decidem pelo `pasteActionFor` e despacham. Depois da leitura, conferem de novo se a aba ainda é editável.
    - Saíram o `_lastCopied`, o `_awaitingCopy` e o tratamento do `TextSelectionContent`: o `requestTextSelection` é de quem o pede (o defeito 3).
    - **O `canCopy`** vale para um texto selecionado ou para só uma imagem. O `hasSelection` era falso com só a imagem, e o copiar nem rodava (o defeito 4, também no controlador).
  - **O M2:** o comando `editar.colarSemFormatacao` ("Colar sem formatação") vai no Ctrl+Shift+V nos dois jogos de atalhos, só com o documento editável. Ele entra no menu Editar, depois do Colar, e no menu de contexto; a paleta o pega sozinha. O texto entra no estilo do parágrafo do cursor. **Na faixa, não entra:** o botão dividido do Colar vai com o M3 (Etapa 6). Com o foco num campo de texto, o próprio campo fica com a tecla.
- **Os defeitos da mesma classe:**
  - **1, o falso "veio do Quill":** o dono decide.
  - **2, a corrida entre copiar e colar:** as duas filas FIFO.
  - **3, o `_awaitingCopy`:** saiu.
  - **4, a imagem sozinha:** o `canCopy` e o dono, mesmo com o texto vazio.
  - **5, fechar leva a cópia:** o `set_can_store`, que depende de haver um gerenciador da área (fica na lista manual).
  - **6, a rede:** o `sanitizePastedHtml`.
  - **7, o `\r\n`:** o `normalizeNewlines`.
- **A memória:**
  - O plugin guarda uma cópia do HTML e do texto, só enquanto o Quill é o dono, e a solta no `clear_func` e ao desligar. Do lado do Dart, só a fila dos pedidos.
  - Copiar o `capitulo-30p` inteiro guarda uns 250 KB. Na integração, o RSS foi de 724 MB antes para 713 MB com o Quill dono, e 716 MB depois de perder a área: a variação do processo, muito acima dos 250 KB.
  - Pelo `tool/bench.sh` (mediana de 3; a base medida numa worktree do `d52f108`, no mesmo dia), o pico do RSS foi de 476,7 para 478,7 MB, e o `rss_30p`, de 453,4 para 456,1 MB. O bench não copia: é a variação entre rodadas.
- **Os testes:**
  - **nativo:** `clipboard_bytes_test`;
  - **unidade:** `paste_text_test`, `paste_plan_test` (as oito células), `clipboard_paste_test` (os cenários do controlador e do adaptador: o dono, os defeitos 1 a 4, a fila, o tempo-limite, o motor desligado), `lok_payloads_test` (o `parseClipboardRead`), `command_registry_test` (o atalho, o conflito e o menu de contexto), `document_controller_test` e `tabs_test` (atualizados);
  - **widget:** `editor_page_test` (o Ctrl+Shift+V nos dois jogos, o campo de texto) e `fase2_test` (o menu Editar);
  - **integração:** o `clipboard_test`, com o motor e o GTK de verdade, numa área de verdade:
    - o C3 entre capítulos, o HTML de fora, o `\r\n` e a volta (um processo à parte lê o `text/html`, o `support/ler_area.py`);
    - os defeitos 1, 2 (pela ordem real das duas filas) e 4, e o recortar;
    - a rede: um servidor no 127.0.0.1 recebe 0 pedidos, e o colar dura 934 ms;
    - o M2 e a memória.
- **Não verificado automaticamente:** colar do Firefox, do Chromium e do Writer, colar no Writer, e o `can_store` ao fechar. Ficam na lista manual do `AJUSTES-ETAPA3.md`.


## D-100 · A aba volta onde estava, e o arquivo do capítulo segue o título

A Etapa 4 dos ajustes do uso (A1 e C5, 30/11/2026, `docs/AJUSTES-ETAPA4.md`). O A1: trocar de aba levava a página ao começo. O C5: o arquivo do capítulo nascia com o título (`007-o-poco.odt`) e ficava com esse nome para sempre. As duas vão juntas: renomear o arquivo de um capítulo aberto fecha o documento no motor e o reabre na mesma aba, com a rolagem e o cursor, que é o que o A1 conserta.

- **As sondas** (`lok_script`, D-029, os roteiros `a1-*.txt` e o `roteiros/dados/a1-link.fodt`):
  - **`a1-ativar`: o motor não manda cursor depois do `activate`,** nem depois do que o app pede em seguida (os comentários, a cópia da Estrutura, o `ChangeTheme` com o `repaint`, a acessibilidade). Só ao abrir: o cursor no começo (`1418, 1091`).
  - **`a1-cursor`:** um clique põe o cursor no lugar, com um callback 1 por clique.
  - **`a1-link`:** sem o Ctrl, o clique num link **não** o abre: só põe o cursor, com o link no JSON. Com o Ctrl, vem o callback 7. Por isso o cursor da aba reaberta volta por um clique, como o `goToComment`, e o `setTextSelection` não foi preciso (o `a1-selecao` não rodou).
- **As causas do A1, pelos testes** (`test/widget/aba_volta_test.dart`):
  - **1, o cursor depois de ativar: a suspeita caiu.** O teste só ficava vermelho com um cursor injetado que a 24.2 não manda; trocar e voltar sem ele guarda a rolagem. O Francisco decidiu: o cursor quieto vale só na reabertura. Os dois testes (a troca e o zen com a máquina de escrever) ficam, sem o cursor injetado, como guarda.
  - **2, a vista que nasce de novo** (o zen, a Leitura, a cortiça, o painel Arquivo e a aba que reabre): o `ScrollController` novo começa em zero, e o primeiro `_pushViewport` gravava zero por cima da rolagem guardada. No zen e na Leitura havia ainda um segundo caminho: a vista nascia com o `_lastCursor` em `Rect.zero`, então o cursor que já estava lá parecia novo, e ela rolava até ele (o zen centralizava). **Agora** a vista nasce com o `_needsRestore`, restaura a rolagem do controlador no primeiro quadro com a geometria pronta, e até lá não grava nem pede a área ao motor; nasce também com o cursor do controlador. A troca de aba usa o mesmo caminho (uma regra só).
  - **3, os zooms diferentes:** a mudança de zoom da troca chamava o `_keepAnchor`, que rolava pela rolagem da aba anterior por cima da restaurada. **Agora**, com uma restauração pendente, o zoom é o da aba, e o `_keepAnchor` não roda.
  - **4, a aba reaberta:** o motor manda o cursor no começo ao abrir, e a vista rolava até ele.
- **O cursor quieto** (`DocumentController.cursorQuiet`): liga quando uma aba reabre no motor (a que o limite descarregou, e o `reloadTab`), e desliga na primeira ação da pessoa, nunca por tempo. Quieta, a vista só anota o cursor, sem o `_revealCaret` nem o `_centerCaret`. Sem aviso próprio: a vista o lê quando o cursor muda.
  - **Um ponto só para as entradas da pessoa:** o `userKit`, um getter que desliga o cursor quieto e devolve o kit. As teclas, o texto, a pré-edição, os cliques, o clique direito, os comandos (`uno`), a busca, as ocorrências, o salto da Estrutura, os marcadores, o menu do motor, as alterações, copiar, recortar e colar passam por ele, também nas extensões (`scene_ops`, `page_format`) e no `.uno:ControlCodes`. O que o Quill pede sozinho (as listas, o papel, as colunas pelo zoom, as cópias, o clique que repõe o cursor) vai pelo `kit`. O `tabs_test` passa por cada entrada.
  - **O cursor da aba reaberta:** depois do `DocumentOpened`, um clique no cursor guardado (`DocTab.cursor`), pelo `kit`: não desliga o cursor quieto e não toca o som da máquina de escrever. A seleção não volta, só o cursor.
- **O C5: o arquivo segue o título, pelo número** (`lib/src/book/chapter_files.dart`, as regras puras):
  - `chapterFileFor`: o mesmo número (`007-`) e o título pela regra do capítulo novo (`chapterFileName`, `slugOf`). Um título só de pontuação dá `007.odt`; dois capítulos com o mesmo título não colidem, porque os números diferem. Sem número (um livro antigo), o próximo da pasta.
  - O `numberedFile` (o antigo `_numbered` do `book_io.dart`, agora público) passou a reconhecer também o `007.odt`: sem isso, o capítulo novo não contava esse número e podia repeti-lo.
  - `pendingFileRenames`: os capítulos que não batem com o título, menos os ocupados. `findByNumber`: o arquivo que sumiu, pelo número, se só um tiver esse número.
- **A unidade de trabalho do arquivo** (`BookController.renameFile` e `syncFileNames`): renomeia cada arquivo, troca o `node.file` e grava o `livro.json` uma vez. Se ele não gravar, tudo volta ao nome velho. Não renomeia se o destino existe, nem se o `LockInspector` vê a trava de outro perfil (a nossa é velha e sai). O `onFileRenamed` avisa a recuperação (`RecoveryStore.retarget`).
- **Ao abrir o livro** (a resposta do Francisco): primeiro, os capítulos cujo arquivo sumiu apontam para o que tem o mesmo número (uma queda entre o rename e o `livro.json`); depois, todo capítulo fechado que não bate com o título é renomeado. Ficam como estão os ocupados: uma aba aberta, ou uma cópia de recuperação de uma queda (recuperar e salvar criaria um órfão). O livro de 60 capítulos acerta em 8 a 23 ms.
- **Com a aba aberta, o `Workspace` coordena** (Facade, como o `joinWithNext`):
  - **`renameChapter`:** fechado, o arquivo muda na hora; aberto e sem alterações, o `doc.reloadTab`; modificado, pergunta "Salvar e renomear o arquivo?" (`onRenameUnsaved`). Salvar salva e faz o `reloadTab`; "Agora não" (e o Esc) deixa o arquivo com o nome velho até a aba fechar.
  - **Ao fechar a aba e ao sair**, o `syncFileNames`. O arquivo diferente do título é a própria marca: nada fica guardado no `livro.json`.
  - **`removeChapter`:** a aba do capítulo fecha antes, perguntando se há alterações; cancelar cancela o apagar.
  - O fichário chama estes dois, nunca o `books.rename` nem o `books.remove`.
- **O `DocumentController.reloadTab`** é o descarregar do limite (D-054) com um caminho novo: fecha no motor, espera o `DocumentClosed` (o LibreOffice só solta a trava aí: nenhum arquivo é renomeado aberto), roda o `between`, troca o caminho e, se é a aba da tela, reabre (com o cursor quieto e o clique). Uma de fundo fica descarregada e reabre quando voltar. Se o `between` falhar, a aba reabre o caminho velho. A cópia de recuperação da aba sai: o que ela tinha sem salvar saiu com o documento.
- **Os defeitos da mesma classe:**
  - **1, apagar um capítulo aberto:** movia o arquivo para a `lixeira/` com o LibreOffice nele, e salvar a aba recriava um órfão em `capitulos/`. Agora passa pelo `removeChapter`.
  - **2, restaurar um instantâneo de um capítulo aberto:** a aba fechava e voltava no fim da fila, no começo do documento. Agora passa pelo `reloadTab`: fica no lugar, com a rolagem.
  - **3, uma queda no meio do renomear:** o reparo pelo número, ao abrir.
  - **4, a recuperação:** o `retarget` e o acerto que pula os capítulos com uma cópia.
- **O título na aba:** a aba de um capítulo mostra o título dele (o `DocTabStrip.titleOf` recebe o `chapterTitle`, da `EditorPage`); fora do livro, o nome do arquivo. A dica continua com o caminho, e o leitor de tela lê o mesmo nome. A janela já dizia "Livro — Capítulo".
- **Fica como está:** o nome do arquivo das notas não segue o nome da nota (D-082: o nome de verdade é o do cabeçalho), e a pasta `.psitobook` não segue o título do livro.
- **A memória:** um `bool` e um `Rect?` no controlador, um `bool` na vista; nada fica guardado. Pelo `tool/bench.sh` (mediana de 3, no mesmo dia), o `rss_30p` foi de 457,8 para 452,2 MB: a variação entre rodadas.
- **Os testes:** `test/widget/aba_volta_test.dart` (o A1), `test/unit/tabs_test.dart` (o cursor quieto e cada entrada da pessoa), `test/unit/chapter_files_test.dart`, `test/unit/book_controller_test.dart`, o `retarget` no `recovery_test`, `test/unit/chapter_rename_flow_test.dart` (o `Workspace`), `test/widget/capitulo_telas_test.dart` (a aba e a pergunta) e a integração `integration_test/tabs_and_files_test.dart`.
- **Emenda (07/12/2026, a Etapa 13, D-113):** o acerto pelo número só percorre o manuscrito (`Book.chapters`): os rascunhos e a referência não têm número, e renomear um deles muda só o título. Apagar e renomear pelo `Workspace` também valem para eles (o `findAny`).

## D-101 · As opções de colar

A Etapa 6 dos ajustes do uso (M3, e o resto do M2, 01/12/2026, `docs/AJUSTES-ETAPA6.md`). Depois de colar não havia como escolher "só o texto", e a faixa não tinha o colar só o texto.

- **As sondas** (`roteiros/m3-*.txt`, lidas pelo `m3-compara.py`):
  - a macro `Colar` (D-098), o `paste` do HTML e o do texto entram como **uma** ação no desfazer ("Colar área de transferência"), e um Undo com o `Repair` volta à lista de antes;
  - o `getCommandValues(".uno:Undo")` dá a lista (`actions`, a mais nova primeiro, cada uma com o `comment` traduzido e uma `dateTime` única). Pedida logo atrás do colar na fila, o topo já é o colar;
  - colar o HTML, desfazer e colar o texto dá o mesmo documento que colar o texto direto (e o contrário, e a cópia do Quill trocada pelo texto dela).
- **O que se lembra:** o `DocumentController.lastPaste` (`PasteUndoable`): se entrou como texto, o cursor de depois e a `dateTime` do colar no desfazer. **Nunca o conteúdo:** a troca lê a área de novo.
- **Quando há escolha** (`offersPasteChoice`, pura): só quando a área tinha as duas formas (uma cópia do Quill com texto, ou um formato rico de fora). Um texto de fora, a área vazia e o Ctrl+Shift+V não oferecem nada.
- **Quando some:** na primeira ação da pessoa (o `userKit` apaga, como o cursor quieto do D-100), ao trocar de aba, abrir ou fechar (o `_clearTransient`), ao perder o foco da janela (o `onInactive` do `AppLifecycleListener`: a pessoa pode copiar outra coisa noutro programa) com o Esc, e ao entrar na Leitura (achado na revisão: a Leitura não passa pelo `userKit`, e o Esc que sai dela ficaria preso na escolha escondida).
- **A troca** (`repasteAs`): pede a lista do desfazer pelo `kit` e só desfaz se o topo ainda é a `dateTime` do colar; sem resposta em 1 s, ou com outro topo, nada vai ao motor e a escolha some. Depois, o `undo()` (com o `Repair`, C4) e o colar na outra forma, que oferece a escolha de novo, com a outra marcada (como no Word: o menu fecha, o botão fica).
- **Na tela:** a molécula `WPasteOptions` ao lado do cursor, no `Stack` do `DocumentView`, pela mesma conta de twips para pixels. Abre "Manter a formatação" e "Só o texto" como rádios (o leitor de tela diz a marcada), e ao aparecer anuncia "Opções de colar: Ctrl". Um clique nela não vai ao motor.
  - **O Ctrl sozinho** (`CtrlTap`, pura): o Ctrl apertado e solto sem nada no meio abre; um atalho, uma tecla já descida ou um Ctrl+clique não. O comando `editar.opcoesDeColar` (sem atalho) também abre, e entra na busca única.
  - **Um defeito achado no caminho:** o menu de um `MenuAnchor` fica abaixo da vista na árvore de foco, e o Enter de um item subia ao `_onKey` do documento e ia ao motor. Agora o documento só trata a tecla quando o foco é dele (`node.hasPrimaryFocus`).
- **A preferência** `Settings.pasteKeepsFormat` (`colarComFormatacao`, ligada por padrão, decidido com o Francisco), nas Preferências, em Geral. Desligada, o Ctrl+V cola só o texto e a escolha oferece "Manter a formatação". O Ctrl+Shift+V é sempre só o texto.
- **A faixa:** o Colar virou um botão dividido (`CommandSplitButton`): a parte grande é o Ctrl+V, e a seta ("Mais formas de colar") abre o Colar e o Colar sem formatação, nos três tamanhos do grupo. A seta é uma tira estreita: o `WControlSurface` tem a largura mínima da altura, e ela transbordava o nível médio em 54 px (o teste pegou). **Achado à parte:** em português, o grupo nunca usa o nível médio, porque não fica mais estreito que o nome ("Área de transferência"); em inglês, sim.
- **A memória:** um objeto pequeno (`PasteUndoable`) e um widget que só existe com a escolha na tela; nada de `notifyListeners` por cursor (a escolha lê o `lastPaste` no build que o cursor já provoca).
- **Os testes:** `ctrl_tap_test`, `paste_options_test` (o controlador: os defeitos 1 a 4, a preferência, o motor que não responde), `paste_options_widget_test` (a escolha, o Ctrl sozinho, o Esc, o foco da janela, o anúncio, a faixa nos três tamanhos), `settings_test` e a integração `revision_and_paste_test` (o HTML com negrito trocado pelo texto: a cópia sem o negrito e com o texto uma vez).

## D-102 · O Tab que recua e a régua que põe tabulações

A Etapa 7 dos ajustes do uso (M5, 01/12/2026, `docs/AJUSTES-ETAPA7.md`), com as emendas ao D-041, D-050, D-054, D-067, D-081 e D-091 (B3, B4, B5, B6). O Francisco decidiu: as duas coisas do M5 (o clique na régua põe uma tabulação, e o Tab no começo do parágrafo recua, com uma preferência ligada por padrão); o Backspace desfaz **só** o recuo feito à mão (no recuo do estilo, junta os parágrafos, como antes).

- **As sondas** (`lok_script`, D-029, os roteiros `m5-*.txt` e o `roteiros/dados/m5-recuos.fodt`, lidos pelo `m5-paragrafos.py`):
  - **`m5-medida`:** o `RulerInfo.tabs` mede **da margem esquerda** (5001 para a API em 3000 num parágrafo recuado de 2 cm), e a API e o FODT, **do recuo**. O Tab cai onde o FODT diz. O defeito 3 era a janela do parágrafo (`tabsFromRuler`), não o desenho da régua.
  - **Um achado:** o `ParaTabStops` devolve também a tabulação padrão do documento (alinhamento 4, a 1,25 cm). Regravá-la fazia o Tab cair nela e não na posta pela pessoa; a macro `Refazer` a deixa de fora.
  - **`m5-por` e `m5-tirar`:** mantêm os pontinhos, valem em cada parágrafo da seleção sem misturar, e o `MoverTabulacao` é um Ctrl+Z só (com o `Repair`). Cada macro tem um grupo de desfazer.
  - **`m5-tab`:** a primeira linha vai ao passo (1,251 cm, a distância das tabulações padrão); o segundo Tab soma o passo ao recuo esquerdo; o Shift+Tab desfaz na ordem contrária; um Ctrl+Z por passo. No meio do texto, o caractere entra e o cursor anda depois dele.
  - **`m5-backspace`:** no recuo à mão, cai um passo por vez até o estilo (com a folga de 0,5 mm: os valores passam por twips); no do estilo e no meio do texto, o resultado e o desfazer são os da tecla.
  - **`m5-fila`:** **a macro sozinha só espera UMA tecla** da fila (com duas, a última chegava depois dela; a `c4-fila` tinha só uma). Conserto: a macro começa com `processEventsToIdle` do `Toolkit` (o `Wait 1` também servia), e aí a ordem sai certa em todas as variações.
  - **`m5-custo`:** a tecla Backspace, 1,5 ms na mediana; a macro no meio do texto (com a cerca), 2,9 ms (+1,4); o `.uno:SwBackspace` direto, 1,5 ms; a macro no começo de um parágrafo com recuo, uns 6 ms (raro).
  - **Armadilhas do Basic:** uma função `As Object` que devolve `Null` (ou uma variável `Object` que o recebe) para a macro em silêncio: `Variant`. O `getPropertyState` diz "padrão" para um recuo posto direto: "à mão" é diferir do estilo em mais de 0,5 mm (um DOCX com o recuo direto igual ao do estilo conta como do estilo). As tabulações postas pelo objeto do parágrafo (a enumeração) não refazem a linha no motor aberto; pelo cursor, sim.
- **A régua:** o clique numa parte sem marca entre as margens põe uma tabulação (do tipo do botão do canto: esquerda, centro, direita, decimal, nessa ordem), arredondada ao milímetro e na medida do recuo (`tabPositionAt`, `tabX`). Pelo ponteiro cru, para o clique simples agir sem esperar o duplo (que ainda abre o painel). As tabulações são marcas: arrastam (para fora da régua, mais de 16 px, tiram), recebem o foco, andam 1 mm pelas setas e saem pelo Delete; as padrão não. O desenho segue o do Office (`tabGlyphLines`). O motor dá o recuo em polegadas, então uma tabulação a 5 cm da margem pode sair a 4,993 cm.
- **O Tab, o Shift+Tab e o Backspace** (`indent_keys.dart`, `indentRouteFor`): só com o cursor no x da primeira linha (e sem seleção, tabela nem lista) vão à macro `RecuoNoTab` ou `RecuoNoBackspace`, pelo `userKit`. No meio do texto vão direto ao motor, sem macro (dez Backspaces: zero `uno`). A preferência `Settings.tabIndents` (`tabRecua`, ligada) fica nas Preferências.
- **Os testes:** unidade (`indent_keys_test`, `tab_stops_controller_test`, `paragraph_format_test`, `tabs_menu_test`, `palette_recents_test`, `command_registry_test`, `settings_test`, `tabs_test`), widget (`ruler_test`, `doc_tabs_test`, `command_palette_test`, `preferences_view_test`, `document_view_test`) e a integração `tabs_and_ruler_test` (7 cenários, 40 s).
- **A memória:** 16 textos dos recentes, 10 caminhos fechados e o tipo da régua. Pelo `tool/bench.sh` (mediana de 3), o `rss_30p` foi de 451,9 para 457,9 MB; o `tool/ab.py e73d555` (5 rodadas, no mesmo dia) mostra +1,7 MB com o capítulo, −3,5 depois de rolar e +2,4 depois de digitar: a diferença das três rodadas isoladas era a variação da máquina (D-038).
- **Emenda (01/12/2026, depois da Etapa 7, achada no tema Clássico 97):**
  - **"Recentes e preferências…" não abria.** O `onRan` das barras (`_backToDocument`) fechava o painel Arquivo logo depois de o comando o abrir. Agora o `onRan` é o `_afterCommand`: o painel que o comando acabou de abrir fica (a marca `_fileJustOpened` some no quadro seguinte, para não valer para o próximo clique).
  - **O Ctrl+, abre o painel** (o comando `arquivo.painel`, nos dois jogos). O F1 ficou livre, para a ajuda.
  - **A régua vertical cobria o menu.** O `CustomPaint` das réguas pintava as páginas acima da tela fora da caixa; as duas réguas agora cortam o desenho (`ClipRect`).
- **Emenda (01/12/2026, depois da Etapa 7, ao D-071 e ao D-083): a contagem de palavras é a do LibreOffice.** O fichário contava cada pedaço entre espaços, então os travessões de diálogo soltos (55 no Capítulo 14 do Dustland) e o `* * *` entravam: 1934 contra os 1886 da barra de status. Sondado no motor (`save ... fodt`, o `meta:word-count`) e conferido parágrafo por parágrafo no capítulo: **o travessão e a meia-risca (— e –) separam palavras** (os "separadores adicionais" de fábrica; um sozinho não conta, "um—dois" são duas), **a outra pontuação solta conta** (`*`, `-`, `...`, e a vírgula que sobra de "—,"), e o hífen, o apóstrofo, as reticências, a barra e os dois-pontos dentro da palavra não separam (iguais em pt e en). O LibreOffice ainda soma o cabeçalho e o rodapé do estilo de página, uma vez (+7 no Capítulo 14: 1879 do corpo + 1886 dele); o Quill os deixa de fora, então o fichário fica uns poucos abaixo da barra de status, por uma constante do documento. **Livros antigos:** `wordCountRule` (2) vai em cada capítulo do `livro.json` (`regraContagem`); a contagem de outra regra zera a data e é refeita ao abrir o livro, **e a base do dia (`metas.json`) anda junto** (`base + novo − velho`), para as palavras de hoje não mudarem. Testes: `book_test` (as regras e o livro antigo).

## D-103 · A letra não passa à frente do Backspace

Achado ao consertar o CI (03/12/2026): o `revision_and_paste_test` falhava às vezes porque mandava 7 Backspaces e 8 letras de uma vez, e o motor trocava a ordem ("apagadaI", "apagrida").

- **A causa:** na 24.2, o Backspace, o Delete, as setas, o Home, o End e os Ctrl+tecla são **atalhos** do Writer (`.uno:SwBackspace`, `.uno:Delete`, `.uno:GoLeft`... no `Accelerators` do `main.xcd`). O atalho roda numa volta a mais da fila do motor (o `AcceleratorExecute` despacha assíncrono): a tecla sai da fila, e o comando dela entra no fim. As letras e o Enter sozinho agem na hora. Quando as teclas já estão todas na fila, as letras passam à frente.
- **Uma pessoa sofre isso** (o `lok_script` ganhou o `pause`, que espera sem esvaziar a fila do kit, e o `time`, que mede um comando; o roteiro `d103-ordem.txt`):
  - com a fila livre, só com as teclas a menos de 1 ms uma da outra (o Enter nunca troca);
  - com o kit ocupado numa cópia (o salvamento automático, D-073, num capítulo de 30 páginas), **teclas a cada 30 ms já trocam**: o Delete e as setas em 3 de 3; a 80 ms, não. É a repetição de uma tecla segurada, ou quem corrige rápido um erro enquanto a cópia sai.
- **O conserto:** o `LokQuillKit` (`KeyOrder`, `key_order.dart`) manda a macro `Esperar` (a do D-102, que roda o `processEventsToIdle`) **só na passagem** de uma tecla de atalho para uma que age na hora (a letra, o Enter, o texto do IME, o clique). Entre letras, e entre teclas de atalho, a fila já mantém a ordem, e nada se espera. A interface não espera: a macro é só mais uma tarefa na fila do kit. Na dúvida (o Tab, o Ctrl+letra), conta como atalho: o custo é uma espera a mais.
  - **O que caiu:** a macro vazia não espera nada (0 de 3); o `reschedule()` do `Toolkit` também mantinha a ordem, com o mesmo custo, mas o `processEventsToIdle` já está na biblioteca. Tirar os atalhos do perfil não serve: sem eles, o Writer não move o cursor nem apaga.
  - **O custo** (`lok_script`, capítulo de 30 páginas, 25 trocas): a macro, ~2,5 ms de mediana e 3,5 ms de p95 na fila do kit, uma vez por troca (logo depois de abrir, a primeira leva ~14 ms). A digitação corrida não muda.
  - **A memória e a latência** (`tool/ab.py b6162a3`, a build de release, 3 rodadas alternadas, a mediana, 05/12): memória anônima +1,4 MB com o capítulo, −0,8 depois de rolar e +1,1 depois de digitar (ruído: nada novo fica na memória além de um `bool`); a latência da tecla até o ladrilho (p95) foi de 12,0 para 12,2 ms, e o fps de rolar ficou em 59,5. O bench só digita letras, então não passa pela espera.
- **Os testes:** a unidade `key_order_test` e o cenário da rajada no `revision_and_paste_test` (cinco vezes, com uma cópia ocupando o kit: Backspaces, letras, setas, Delete, End e Enter de uma vez, e o texto tem de sair na ordem). Sem o conserto, ele falha.

## D-104 · A largura dos painéis arrasta, e o texto tem papéis

A Etapa 8 dos ajustes de uso (B1 e B2) e as abas da nota. O plano e o inventário estão no `AJUSTES-ETAPA8.md`.

- **A largura é de uma moldura, não do painel** (`ResizableSide`, o padrão Decorator). O painel memoizado (D-037) tem de ser o mesmo widget durante o arrastar: a largura não entra na chave do memo, e só o layout é refeito. O `SidePanel` perdeu o `width`.
- **Grava uma vez, no fim** (o padrão State). Durante o arrastar, a largura vive na moldura; o `Settings` (que grava o disco e avisa a tela a cada mudança) só a recebe ao soltar. Pelo teclado, grava a cada tecla. Um passo ou um arrasto que não muda nada na tela (uma janela sem espaço) não grava: a largura que a pessoa tinha continua lá. As teclas com Ctrl, Alt ou Super são dos atalhos.
- **Os limites** são funções puras (`panel_widths.dart`): de 240 a 480, deixando 360 para a página; numa janela apertada, o mínimo do painel ganha do da página. O da esquerda é ajustado primeiro, guardando 240 para o Formatar, que fica com o que sobrar. A largura pedida continua guardada: a janela cresce, e ela volta.
- **Cada painel guarda a sua** em `larguraPaineis` (o `PanelId`), só a de quem mudou. Quem nunca arrastou continua em 280, 300 (Formatar) ou 320 (Notas e Localizar). Não depende do "Guardar recentes".
- **A alça** fica na borda do lado da página, com o cursor de redimensionar. Pelo teclado: ← e → de 16 em 16 (64 com o Shift) na direção da borda, Home e End nos extremos, Enter ou o duplo clique no padrão. Para o leitor de tela, é um controle deslizante com o nome ("Largura do painel Fichário"), o valor, aumentar e diminuir. Na ordem do Tab, que é a de leitura, a alça de um painel da esquerda vem depois do conteúdo, e a do Formatar, na borda esquerda dele, antes.
- **Os campos usam a largura:** nas Notas estreitas, o tipo e os apelidos vão um embaixo do outro (os apelidos tinham 63 px em 240); no Formatar estreito, os recuos quebram em duas linhas (o "-1,25" não cabia); a 200 %, os campos de 320 das Preferências viram o máximo, e os botões das propriedades nas Informações quebram de linha.
- **O texto dos painéis tem papéis** (B2, Design Tokens). O inventário mostrou que a causa não era "texto demais em 13": o `small` servia a dois papéis diferentes, e os rótulos de grupo não se distinguiam do apoio. O `WLabelRole` substitui o `small`: `text` (14, o body), `meta` (13, apagado: contagens, datas, autores, notas) e `group` (13, peso 600). Dos 96 usos, 65 viraram `meta` e 31, `group`. As cenas do fichário (que usavam o token direto) passaram ao `body`.
  - **O Clássico 97 continua com os tamanhos dele:** os papéis valem os valores do tema.
  - **Os cartões de estilo:** a janela dos estilos e a galeria do ▾ mostram o nome em 14. O cartão da faixa continua com o nome em 10 (o token `badge`): "Corpo de texto" em 14 pede 92 px, e o cartão tem 74, e a faixa é medida (D-049). O atalho no cartão passou de 9 para 10.
  - Os nomes dos grupos da faixa ficaram em 600, e a conta da largura deles (`ribbonTitleWidth`) mede com o mesmo papel: com o texto normal, a faixa estourava 1 px com a fonte de verdade.
- **Nenhum tamanho de letra literal fora dos temas:** o `tokens_test` confere (havia 8).
- **As abas da nota** (D-082): um `enum _NoteTab`. A aba Ligações ocupa a altura toda e, vazia, ensina o `[[Nome]]`. Em terços iguais, "Linha do tempo" saía cortada na largura padrão; o `WSegmented` ganhou o `byLabel` (cada aba na proporção do nome), e, quando nem assim cabem (perto de 240), a aba Linha do tempo vira um ícone, com a dica e o nome para o leitor de tela. Os comentários e as alterações já eram painéis separados (D-089).
- **Um limite que já existia:** com o foco no documento, o Tab é do texto, e nenhum painel (nem a alça) é alcançado por ele. A alça entra na ordem do Tab de quem já está fora do documento, e o leitor de tela a ajusta direto.
- **A memória** (`tool/ab.py ac82df3`, a build de release, o `capitulo-30p.docx` avulso, 05/12): sem crescimento acima do ruído. Memória anônima com o capítulo: +0,8 MB (3 rodadas) e +0,4 (5 rodadas); depois de rolar: +4,9 e −4,4 (as rodadas das duas builds se cruzam, de 450 a 462 MB de RSS); depois de digitar: +2,0 e −1,0. A latência da tecla (p95) ficou igual (9,0 ms nas duas; 8,6 e 8,5), e o fps de rolar, em 59,5. O bench não abre um livro: o que a etapa acrescenta na tela dele é a moldura do Formatar (um estado e um nó de foco).
- **Os testes:** `panel_widths_test`, `settings_test` (as larguras), `tokens_test` (o `group` por tema e os literais), `atoms_test` (os papéis), `panels_resize_test`, `panels_text_test` (com as fontes de verdade), `fase3_notes_test` (as abas) e a integração `panels_test` (o arrastar com a tela conferida pelo motor, a largura que volta, o Formatar em 480 a 150 % e o nome da cena). O inventário (`panels_inventory_test`, a tag `inventario`) mede e fica fora do `./test.sh`.

- **Emenda (Etapa 9, D-106):** o título de diálogo e o texto do Material passaram a vir do `textTheme` dos tokens (o título de 24 e o botão de 14 do Clássico saíram). As larguras dos painéis seguem as mesmas; o `ResizableSide` não mudou.

## D-105 · As famílias de tema, o modo e o Clássico 97 escuro

A Etapa 9 dos ajustes (C9.4 e C9.5). O plano, a sonda e os inventários estão no `AJUSTES-ETAPA9.md`.

- **Uma família tem duas variantes** (`ThemeFamily`, `families.dart`, o padrão Composite pequeno): Moderno, Sépia, Alto contraste e Clássico 97, cada uma com o claro e o escuro (oito `QuillTokens`; as duas variantes têm o mesmo `component`, `radius`, `font` e `density`). As preferências guardam a **família** e o **modo** (`temaFamilia`, `temaModo`), não um id de tema.
- **O modo** tem três escolhas: claro, escuro e sistema. `resolveTheme(família, modo, brilhoDoSistema)` é uma função pura (Strategy por função) e é testada sem tela.
- **O sistema pelo motor do Flutter** (a sonda da Fase 1, lida sem mexer em nada): o `platformBrightness` vem certo ao abrir e muda ao vivo quando o sistema muda (o portal passou de 1 a 2 e o Flutter seguiu). O plugin não lê o portal. O `QuillApp` é um `WidgetsBindingObserver` (Observer): não guarda nem consulta nada além do brilho na hora.
- **O papel no motor só é pedido quando o `enginePaper` muda:** o modo claro com o sistema mudando dá zero `.uno:ChangeTheme`; o modo sistema, um por mudança.
- **A migração:** `tema` vira (família, modo): `claro` e `escuro` são o Moderno nos dois modos; `sepia`, `classico97` e `altoContrasteClaro` vão para o claro; `altoContrasteEscuro`, para o escuro; id desconhecido ou arquivo sem tema, Moderno em sistema. O `zenPapel` vira `zenFamilia`. O arquivo antigo é regravado sem as chaves velhas na primeira mudança. Uma instalação nova segue o sistema.
- **O zen** escolhe só a família (Sépia → Moderno → Alto contraste); o claro ou o escuro vem do modo do app. **Perde-se a combinação** "app claro com o zen escuro" (e a inversa): quem a usava passa a ter o zen no modo do app. Foi aceito com o Francisco.
- **O botão escuro** da faixa muda o modo, não o tema: o Sépia claro vira o Sépia escuro (antes caía no Escuro moderno e perdia a família: `Expected: 'sepiaEscuro' Actual: 'escuro'`).
- **O Clássico 97 escuro** (#2D2D2D, `classico97_escuro.dart`): sobre o #333333 de partida nenhum azul dava 3:1 contra a face e 4,5:1 com o branco; a face foi para #2D2D2D e o `primary` para #466CEB (3,02:1 e 4,56:1). Texto na face 11,03:1, apoio 6,64:1, tinta no papel 12,63:1. Um teste novo vale para todos os temas: o botão cheio aparece na superfície (3:1, WCAG 1.4.11).
- **O Sépia escuro** é quente (matiz entre 20° e 50°, nenhuma cor da paleta é azul salvo a Revisão e as etiquetas). Texto 11,57:1, `onPrimary` 7,20:1.
- **O bench fixa o Claro** (`--bench` não lê tema), para a medida não depender de quem mede.
- **Os testes:** `theme_families_test`, `theme_modes_test`, `settings_test` (a migração), `tokens_test` (os oito temas), `integration_test/themes_test.dart` e a sonda `system_theme_probe_test.dart` (tag `sonda`, fora do `test.sh`).
- **A memória:** `tool/ab.py 8d4c7a3` (a Etapa 8), mediana de 3: 454,7 MB com o capítulo contra 460,6 (−5,9); a anônima, 197,8 contra 204,3. Sem crescimento além do ruído (D-038).

## D-106 · Os componentes e a regra da casa

A Etapa 9 dos ajustes (C9.1, C9.2, C9.3 e C9.6).

- **A `WListRow`** (Decorator): o clique, o clique direito, o Enter, o foco, o hover, o escolhido e o leitor de tela num lugar só; o conteúdo é de cada painel. Serve a Estrutura, Localizar, Notas, Alterações e Comentários. **Ficam de fora** o fichário (o `FocusNode` de fora, o renomear dentro da linha, a posição do clique direito), a paleta (o foco fica no campo) e a cortiça (um clique foca, o duplo abre, e o cartão arrasta); os três só ganharam o cursor.
- **O `WDialog`** (Template Method): título, botões, Enter, foco inicial e Esc iguais nos 21 diálogos. A ação que apaga ou descarta é `danger`: tem o destaque da principal, mas nem o Enter nem o foco inicial a alcançam. O Enter roda a principal, salvo se um botão focado ou um campo de várias linhas (ou com `onSubmitted`) for o dono dele. O foco inicial é pedido por último, numa microtarefa, senão um botão tomava o foco do campo.
- **A regra da casa:** nenhum `AlertDialog`, `TextButton` ou `FilledButton` fora dos átomos e moléculas (`ui_rules_test`, sem exceções; o único `AlertDialog` é o de dentro do `WDialog`).
- **A mão** (C9.3): o `clickCursor` entrou no `toThemeData` (botões e itens de menu do Material, caixas, rádios, `listTile`) e nos `GestureDetector` que ficaram (a grade da tabela). A varredura mede 73 de 73 telas. Duas suspeitas caíram: a aba do documento e a seta das cenas já mostravam a mão.
- **O texto** (C9.2): o `textTheme` pela tabela do desenho e o `tooltipTheme` (as cores da dica: o amarelo do 97 no bisel; texto e fundo trocados nos modernos). O título de 24 e os botões de 14 do Clássico saíram; 277 testes de tamanho conferem os oito temas.
- **A paridade** (C9.1): o que a faixa faz, o Clássico também faz, por um comando nos menus ou por uma molécula comum (`font_fields`, `paragraph_style_field`, `color_buttons`, `image_size_fields`). Ids novos: `layout.tamanhoPagina`, `margens`, `corPagina`, `tamanhoImagem`. A altura das moléculas vem dos tokens e a largura, de quem chama (sem parâmetro `compact`). O `MenuSpec` aceita submenus (Página e Zoom), e a barra de menus do Clássico rola na horizontal a 200 %. O teste de paridade (`classic_parity_test`) é a guarda: um comando só na faixa o faz falhar.
- **Um achado de passagem:** o `SwatchRow` derrubava o Clássico 97 (`fit.clamp(28, 26)`); o piso passou a ser o menor entre 28 e o controle do tema.

## D-107 · O editor partido em painéis, fluxos e vagas

A Etapa 10 dos ajustes. O plano e os resultados estão no `AJUSTES-ETAPA10.md`. É um `refactor:`: nada do que se vê mudou.

- **Antes e depois:** o `editor_page.dart` tinha 2418 linhas, 152 métodos e um `build` de 608 linhas. Agora tem 695 linhas, e o `build` cabe em cerca de 45. O resto mora em `lib/src/ui/pages/editor/`, em classes pequenas e sem herança (nem `part`): composição.
- **Quem ficou com o quê:**
  - `PanelsController` (Observer): qual painel está aberto, o Localizar por cima, o painel Arquivo e as sementes. A página o ouve e faz o `setState`.
  - `DocumentFlows`, `BookFlows`, `LayoutFlows` e `ViewFlows` (Extract Class): os fluxos com diálogo. Cada um recebe um `FlowScope` (`context`, `mounted`, `focusDocument`) e confere `mounted` depois de cada `await`.
  - `PageKeys` (Strategy por função): as regras das teclas do zen, da Leitura e do campo de texto, puras e testadas sem tela.
  - `EditorSlots` (Template Method, com as vagas do `EditorTemplate`): o topo, o trilho, a esquerda (`LeftSlot`), a direita, o aviso, o corpo e o rodapé (`StatusSlot`, que também tem os menus do rodapé). `EditorScreens` tem o zen, a Leitura, as abas e as réguas.
  - `SlotsEnv` é o pacote de leituras e funções que as vagas recebem; o `PageActions` junta as cinco interfaces de comando que a página continua implementando.
  - `registerThemeCommands`, `buildCommandRegistry` e `ViewSync` (zoom, acessibilidade, som): o que a página montava ao ligar.
- **A chave do memo (D-037) não mudou**, e o `setState` fica na página.
- **A regra do tamanho** (`page_size_test`): nenhum arquivo de `lib/src/ui/pages/` passa de 700 linhas, e nenhum método, de 120. Uma página que crescer além disso se parte de novo, não ganha exceção.
- **Um defeito achado e corrigido:** o `_backToDocument` chamava `setState` depois do `dispose` (um fluxo que terminava com a página já fechada). O `PanelsController` agora ignora a notificação depois de descartado (`editor_page_disposal_test`).
- **Os testes existentes** não mudaram; o `harness.dart` só ganhou o `imageGate`, para o teste de descarte.
- **A memória:** `tool/ab.py a8eb36e`, mediana de 3: depois de digitar, 468,0 MB contra 467,5 (+0,5); a anônima, 255,5 contra 255,0. Sem crescimento além do ruído.

## D-108 · A janelinha de inicialização, nativa

A Etapa 11 dos ajustes. O plano e os resultados estão no `AJUSTES-ETAPA11.md`.

- **A medição decidiu a forma** (release, mediana de 5 arranques): do `exec` ao `main()` do Dart uns 430 ms; ao primeiro quadro uns 630 ms; ao `KitReady` uns 720 ms. O motor liga em só uns 70 a 200 ms depois do primeiro quadro, então um splash dentro do Flutter cobriria quase nada. A espera está antes do Flutter.
- **A forma A:** uma `GtkWindow` sem borda, no `activate` (`linux/runner/splash.cc`), com o ícone do Quill e o nome, desenhada com cairo. Aparece uns 210 ms depois do `exec` e fecha no `first_frame_cb`, quando a janela principal aparece.
- **A arte é neutra e escura**, sem família de tema: o tema é do Dart e as preferências ainda não carregaram. As cores ficam em C, fora de `tokens/`, de propósito (é a casca nativa). O ícone é o `assets/icon/org.psito.quill-128.png`, lido do bundle por `/proc/self/exe`; sem ele, não há janelinha (`splash_asset_test`).
- **Sem texto de interface:** só o nome do produto, então nada vai para os `.arb`.
- **Sem animação:** não há o que reduzir. Não toma o foco (`accept_focus` e `focus_on_map` falsos, `SPLASHSCREEN`, fora da barra de tarefas).
- **Não aparece** no `--bench` nem com o `PSITO_QUILL_TESTE_SEM_FOCO=1` (os testes de integração).
- **Fica de fora:** o trecho de 70 a 200 ms entre o primeiro quadro e o `KitReady` segue com a tela inicial, como antes. Não valia uma ponte entre o Dart e o GTK.
- **A memória:** o RSS a 6 s do arranque, mediana de 3: 394,8 MB contra 394,6 (+0,2 MB). A janelinha e a imagem são destruídas no primeiro quadro.

## D-109 · A auditoria de acessibilidade (primeira passada)

A Etapa 12 dos ajustes. O plano está no `AJUSTES-ETAPA12.md`; a tabela, no `ACESSIBILIDADE.md`; o roteiro do Orca, no `ACESSIBILIDADE-ORCA.md`.

- **O critério:** WCAG 2.2 AA para desktop (WCAG2ICT), com o eMAG 3.1 e a NBR 17060. Uma linha por critério, com a prova; "passa" só com teste ou linha citados. O que depende do Orca é "à mão".
- **Duas regras novas, em teste:** `a11y_contrast_test` (cada par de cor dos tokens, em cada uma das 8 variantes, com 4,5:1 para texto e 3:1 para o que não é texto; as lacunas ficam numa lista com o motivo, e o teste cobra que ela encolha) e `a11y_targets_test` (todo clicável da tela do editor tem nome e 24 × 24, em 4 variantes). Uma tela ou uma cor nova que falhe quebra o teste.
- **O achado:** os tokens já passam quase tudo. Duas lacunas: o azul do destaque do Clássico 97 escuro (3,0:1 como texto) e o contorno do Clássico (o limite ali é o bisel). **O azul foi clareado** a pedido do Francisco: `primary` `#466CEB` → `#6F8FF7` (4,56:1 como texto e como botão cheio sobre `#2D2D2D`) e `onPrimary` branco → `#101010` (6,9:1). Isso emenda a conta do D-105 (que mirava 3:1 e o branco). Uma correção: a grade do "Inserir tabela" tinha alvos de 22 px e passou a 24.
- **O desligado é isento** de contraste (1.4.3 não vale para o que está inativo) e fica mais claro de propósito (D-105 e o ajuste dos menus).
- **Fica para a segunda passada:** o foco de cada diálogo e painel, os alvos e nomes dos painéis abertos, o bisel, e o Orca à mão.
- **A memória:** sem mudança (só testes, um `Padding` e documentos).

## D-110 · O Clássico 97 alinhado ao Windows 95 Design System

Conferido contra os SVGs do Design System (bordas, botão, menu). Duas diferenças corrigidas:

- **O bisel tem duas camadas de 1 px** (`BevelDecoration`, `atoms/bevel_decoration.dart`): por fora, `bevelLight` em cima e `bevelShadow` (preto) embaixo; por dentro, `bevelHighlight` (`#DFDFDF`) e `bevelDark`. Afundado, o contrário. Os dois tokens novos são opcionais (só o Clássico os tem). Vale no botão, na caixa de seleção e nos campos da barra de estado.
- **A seleção é `#000080` com letra branca** (`primaryContainer` e `secondaryContainer` do Clássico claro), como nos menus do 97. O escuro já era assim.
- **Não mudou:** o campo de texto, o interruptor, a barra do Clássico, o controle deslizante e o contorno dos diálogos ainda usam o bisel de uma camada. As cores `#D4D0C8` e `#FFFFE1`, fora da paleta, ficam. Alturas, barra de título, régua e fonte não foram conferidas.
- **Segunda passada (a pedido do Francisco, depois de usar):**
  - **A letra sobre a seleção** vem do `OnAccent` (`w_label.dart`): o fichário, a paleta, o aviso e a faixa lateral usam `onSecondaryContainer` sobre o azul. O `a11y_contrast_test` só mede pares de tokens, não o uso real; uma tela que cruze os dois pares erradamente não é pega por ele.
  - **Mouse por cima** clareia o botão do bisel (`surfaceHighest`); o campo de texto e os itens de menu do 97 ficaram mais altos.
  - **A aba é uma peça só:** o bisel envolve o nome e o X; os dois botões de dentro são planos (`flat`, só o mouse por cima e o foco). A aba da frente é a afundada, mais clara.
  - **A régua, em todos os temas** (`ruler.dart`, pedido do Francisco): uma só, no desenho do Word. Faixa fina com uma borda, tracinhos e números na cor do apoio, 28 px de altura; os recuos são três marcas vazadas de contorno fino: a primeira linha (triângulo para baixo), o triângulo do recuo deslocado e, abaixo da faixa, a caixinha arredondada do recuo esquerdo. A régua vertical tem a mesma largura. O bisel do Design System, que ficou pesado, saiu. Os botões só de ícone das barras do 97 ficam planos em repouso (bisel com o mouse por cima e afundado se ligados).
  - **O Clássico 97 escuro sem o azul-marinho** (pedido do Francisco, os olhos cansavam): o destaque (`primaryContainer`, `secondaryContainer`) é o verde-azulado `#2B5F5B`, o `primary` é `#6FC2B8` e a seleção `#4A9A92`; a tinta do papel baixou de `#E0E0E0` para `#C4C4C4` (cerca de 9:1 sobre o papel, ainda acima do AA). Isso emenda o D-105 e o D-109 no azul.
  - **O Clássico modernizado** (pedido do Francisco: "um clássico no sentido do 2", sóbrio para escrever): o `BevelDecoration` deixou as duas camadas do Windows 95 por uma borda de 1 px (cinza; o apertado, escura com uma sombra por dentro; o campo de texto, cinza). O azul do claro foi clareado: `primary` `#1C4A9E` (4,58:1 sobre a face como texto) e o destaque `#2A5DB0` (6,4:1 com o texto branco). A densidade ganhou respiro (`control` 28, `toolbar` 38, `statusBar` 26) e os botões das barras têm 2 px entre eles e mais folga em volta. Os pares de cor seguem no `a11y_contrast_test`.
  - **O Exibir do Clássico tem os trilhos do moderno:** o submenu `Painéis` (Fichário, Notas, Estrutura, Localizar, Estilos, Comentários, Alterações, os da esquerda) e o `Painel Formatar` (Texto, Parágrafo, Página, Imagem, Tabela, as seções do trilho da direita; Imagem e Tabela só com a seleção nelas). São comandos novos (`exibir.formatar*`, `EditorViewActions.showInspectorPart`) e a marca mostra o aberto. Em submenus, porque soltos o Exibir passava da altura da tela (o `click_cursor_test` pegou).
  - **O seletor de emojis** (`emoji_dialog.dart`, `emoji_data.dart`, `assets/emoji/emoji.tsv`, `tool/gen_emoji.py`, pedido do Francisco: "como o Emoji Mart"): Inserir › Emoji…, na faixa (Tipografia), no menu Inserir do Clássico e na paleta. Todos os 1.898 emojis do Unicode, em 9 grupos, com a busca (pelo nome em português e em inglês, sem acento), a barra de categorias (que leva à seção numa lista só), o tom de pele (seis tons, `Settings.emojiTone`), os usados por último (24, em `Settings.emojiRecents`, só com o "Guardar recentes" ligado) e o nome do emoji sob o mouse no rodapé. O arquivo (78 KB) é gerado do `emoji-test.txt` e dos nomes do CLDR que o GTK traz, e é lido só enquanto o seletor está aberto: o app não guarda a lista (memória). A grade é preguiçosa. A cor do emoji no documento depende da fonte (o motor usa a Noto Color Emoji do sistema).
  - **O campo de lista** (`WDropdown`) é o Select do Design System: texto num campo branco afundado e a seta num botão levantado; a lista é uma caixa de papel com borda preta, sem margem, e os estilos não têm mais o cartão (o mouse por cima aparece).
  - **Os menus (terceira passada):** o ícone e o texto dos itens não levam mais cor própria (`command_menu.dart`, `engine_context_menu.dart`): vêm do tema, e por isso trocam para o branco sobre o azul. O fundo do item desligado usava a cor do texto desligado (um cinza escuro): o `_menuHighlight(ground: true)` o deixa no cinza do menu. A lista do `WDropdown` no 97 é um menu comum (cinza, linhas planas); a amostra de estilo recebe se está em destaque e troca a cor do documento pela do bloco. A lista de fontes usa `WListRow(menu: true)`.
  - **A abertura dos menus** (`QuillTokens.popupAnimation`): o desdobrar linear de 140 ms do Windows 98, só nos menus do `showMenu` (aba e fichário). Os menus do `MenuAnchor` (faixa, contexto, listas) não têm gancho de animação no Flutter e abrem na hora.
  - **A barra de rolagem** (`bevel_scrollbar.dart`, `WScrollbar` e `QuillScrollBehavior`): 16 px, botão com o bisel levantado e a faixa na cor média do pontilhado. Limites do Flutter: sem as setas das pontas e sem o pontilhado da faixa.
  - **A seta da lista do 97** (`WFieldArrow`, `w_button.dart`): uma caixa levantada colada na borda de dentro do campo afundado, sem folga entre o texto e ela (o campo não tem o espaço da direita). A lista de fontes usa a mesma seta.
  - **A régua, em todos os temas** (`ruler.dart`, pedido do Francisco): uma só, no desenho do Word. Faixa fina com uma borda, tracinhos e números na cor do apoio, 28 px de altura; os recuos são três marcas vazadas de contorno fino: a primeira linha (triângulo para baixo), o triângulo do recuo deslocado e, abaixo da faixa, a caixinha arredondada do recuo esquerdo. A régua vertical tem a mesma largura. O bisel do Design System, que ficou pesado, saiu. Os botões só de ícone das barras do 97 ficam planos em repouso (bisel com o mouse por cima e afundado se ligados).
  - **Ainda não conferido:** o espaço entre os componentes, as alturas, a barra de título, o controle deslizante e o rádio.

## D-111 · O livro planejado: as seções e o formato

A Etapa 13 (`docs/AJUSTES-ETAPA13.md`, 07/12/2026). O Francisco planeja cada livro fora do Quill (a Bíblia, os personagens, as batidas, os rascunhos, as versões antigas); a etapa traz as cinco peças para dentro do `.psitobook`, sem rede e sem dependência nova. Decidido com ele, o desenho híbrido: **o texto longo é um ODT numa aba** (a referência, o corpo das notas, os rascunhos), e **o que é estrutura fica no `livro.json`** (as batidas, a ficha das notas).

- **O formato sobe para a versão 2** (`Book.formatVersion`). O plano falava em "versão 2 → 3", mas o `livro.json` de antes era a versão 1. Entram:
  - `batidas` em cada capítulo (`texto`, `feita`), só quando há;
  - `rascunhos` e `referencia`: listas de capítulos fora da árvore (o mesmo `BookNode`, sem tipo novo; a referência tem `fixa`);
  - `notas`: as fichas (`id`, `nome`, `tipo`, `apelidos`, `arquivo`).
  - Ler um `livro.json` antigo dá as listas vazias; gravar sempre escreve a versão 2.
- **O manuscrito continua sendo o `Book.chapters`.** O compilar, a busca no livro, as metas e a contagem não mudaram, e os testes provam que não veem rascunho, referência nem nota (`planned_book_format_test`). O que precisava ver todos os documentos ganhou o `findAny` e o `BookController.docAt(path)` (o tipo, o id e o título): o título da aba e da janela ("Rascunho · O fim na torre"), a recuperação ("Livro — Nota"), apagar, renomear, os instantâneos (`snapshotNodeAt`), o ícone da aba e a paleta.
- **A memória** (`tool/bench.sh`, mediana de 3, contra a worktree do `5dcc36b` no mesmo dia): 453,1 contra 453,5 MB com o capítulo, 467,1 contra 466,8 depois de digitar; a tecla (p95) 8,4 contra 8,5 ms. O livro com a Bíblia fixa (~7 mil palavras) e as batidas, em pares alternados: +1,7 MB com o capítulo e +2,5 depois do `trimMemory` (a Bíblia é uma aba a mais no motor). Dentro dos ~5 MB.
- **A build anterior abrindo um livro novo:** ela não confere a versão. Lê a árvore, e as batidas, os rascunhos, a referência e as fichas das notas **somem do `livro.json` na primeira gravação dela** (os arquivos ficam nas pastas). Aceito: o Quill é um programa de uma pessoa só, que atualiza tudo junto; não há volta para a build velha prevista.
- **As seções do fichário:** Manuscrito, Rascunhos, Referência, Notas e Versões antigas (`binder_sections.dart`, embaixo da árvore). No Moderno, cabeçalhos de grupo; no Clássico 97, pastas da árvore. "Versões antigas" abre a janela dos instantâneos, agora com a escolha entre todos os documentos.
- **A paleta não tinha "Abrir…"** (o plano supunha que tinha): a busca única ganhou a seção "Documentos do livro" (`book_docs.dart`), pelo título e pelos apelidos.
- **Fica como está** (a mesma classe, de propósito): o nome do arquivo da nota não segue o nome dela (D-082); as notas `.md` de quem não migrar não ficam vivas em dois formatos (a migração é ao abrir, e o `.md` vai para a lixeira).
- **Os comandos novos** moram no `commands_plan.dart`, com o receptor `PlanFlows` (`pages/editor/plan_flows.dart`): a `EditorPage` estava em 700 linhas. Para caber, os repasses de uma linha aos fluxos de documento e de layout foram para o mixin `FlowDelegates`, e a chave do memo dos painéis virou o `PanelsController.viewKey`.

## D-112 · As batidas e o Roteiro

- **As regras puras** em `beats.dart`: adicionar, marcar, editar, remover (devolve a batida, para o desfazer), subir e descer, mover entre capítulos numa posição (no mesmo capítulo é reordenar), a contagem ("3/5"; nada numa parte ou sem batidas), o `parseBeats` (os títulos viram capítulos pelo menor nível que tem uma lista embaixo; `- [x]` é feita; o número sai de "Cap 7 – O Poço") e as colunas do Roteiro (`roteiroColumns`).
- **O `BookController`** muda e grava o `livro.json` uma vez por mudança, e sobe a `revision` (o memo do fichário, do painel e da barra). Remover devolve o "Desfazer", que a barra de aviso (o `SnackBar`) oferece: o Ctrl+Z é do motor. O campo "Nova batida" só passa pelo controlador no Enter.
- **O painel Batidas** fica à direita, no lugar do Formatar (`PanelId.batidas`): a lista com caixas de marcar (o nome de cada caixa é a batida), o progresso, a alça de arrastar e Alt+↑/↓ (WCAG 2.5.7; a chave é a batida, e o foco vai junto), F2 edita, Delete remove, e os `[[Nome]]` viram botões que abrem a nota. **"Neste capítulo"** é calculado ao abrir o painel, pela cópia da busca do capítulo da tela, num isolate (`notesMentionedInFile`: o nome ou um apelido, sem acento, pela palavra inteira); não fica guardado.
- **"3/5"** no fichário, no cartão da cortiça e na barra de estado ("Batidas 3/5", o clique abre o painel).
- **O Roteiro** (`roteiro_view.dart`) toma o lugar da página como a cortiça: uma coluna por capítulo com o nome da parte, o filtro (sem acento) e "Todas" ou "Por fazer" (as colunas vazias somem com o filtro), arrastar uma batida para outra coluna (soltar num cartão é no lugar dele; na coluna, no fim), e pelo teclado "Mover para o capítulo…" (o botão, a tecla Menu ou Shift+F10) e Alt+↑/↓. Esc volta à página.
- **O Clássico** tem "Batidas do capítulo" e "Roteiro do livro" no menu Livro; a faixa, no grupo Modos do Exibir (não há aba Livro na faixa; o desenho mostrava uma).
- **Pergunta aberta 1 (provisória):** as batidas são uma lista de itens curtos, como no desenho.

## D-113 · Os rascunhos e a referência

- **As pastas** `rascunhos/` e `referencia/`; os arquivos não têm número (o slug do título, `-2` se repete, `newLooseFile`), e o acerto do D-100 os ignora: renomear um rascunho muda só o título.
- **Abrir é uma aba:** o rascunho em itálico, com a faixa "fica fora do manuscrito" e o botão de promover; a barra de estado diz "Rascunho · N palavras" e "Fora da meta". O ícone da aba é o do tipo.
- **Promover a capítulo** (`Workspace.promoteDraft`, Facade; `BookController.promoteDraft`, Unidade de Trabalho): a janela escolhe depois de qual capítulo, no fim, ou no lugar de um capítulo. As abas do rascunho (e do capítulo trocado) fecham no motor pelo `reloadTab` (uma dentro da outra), os arquivos mudam, o nó entra na árvore com as batidas, o `livro.json` grava uma vez, e as abas reabrem no lugar. Com alterações, pergunta (salvar, descartar, cancelar). Se o `livro.json` não grava, os arquivos e as listas voltam (testado com a pasta do livro sem escrita). **"No lugar de"** é a troca: o capítulo vai para `rascunhos/` e o rascunho fica com o número dele. A meta não pula: o capítulo novo entra na base do dia com o que tem (D-083).
- **O contrário, "Mover para rascunhos"**, no menu do capítulo e no Livro; a mesma unidade de trabalho.
- **A referência fixa** abre com o livro, numa aba de fundo (ela abre antes, e o primeiro capítulo por último, para ficar na tela: achado na medida, com teste), e o limite de abas não a descarrega (`DocumentController.keepLoaded`). **Pergunta aberta 2 (provisória):** ela conta no limite de oito.
- **A busca no livro** ganhou "Também rascunhos e referência" no painel Localizar, desligado, e não guardado. **Pergunta aberta 4 (provisória):** por padrão, só o manuscrito.
- **Emenda ao D-054:** além das abas modificadas, o limite não descarrega a referência fixa. **Emenda ao D-081:** o instantâneo vale para o capítulo, o rascunho, a referência e a nota (pelo id), e a janela troca de documento a partir das "Versões antigas". **Emenda ao D-100:** o acerto pelo número ignora os rascunhos e a referência (não têm número).

## D-114 · As notas como documentos (revê o D-082)

- **O corpo é um ODT** em `notas/`, aberto numa aba, com o motor; a ficha (nome, tipo, apelidos) fica no `livro.json`. **Pergunta aberta 3 (provisória):** a ficha tem só o nome, o tipo e os apelidos.
- **A migração** (ao abrir um livro com `notas/*.md`, `BookController.migrateNotes`, Unidade de Trabalho): o Dart escreve um FODT por nota (`fodt_writer.dart`, o Builder: títulos, parágrafos, listas, negrito, itálico, e os `[[Nome]]` como links `quill:`; os estilos com nome declarados, pela sonda e13-md), o motor converte (`pqk_convert`), as fichas vão ao `livro.json` de uma vez, e os `.md` vão para a `lixeira/`. Uma nota que não converte fica em `.md`, e o aviso diz o nome; abrir de novo tenta de novo. Se o `livro.json` não grava, nenhum `.md` sai, e os ODT novos vão para a lixeira. As notas não tinham instantâneos: a volta é o `.md` na lixeira.
- **As ligações pelo caminho (a)** (a sonda e13-link: o motor guarda o `quill:nota/<id>`, o diz no callback 1 e o mantém ao salvar; o Ctrl+clique só manda o callback 7, e o motor não abre nada sozinho): o `document_flows` aceita só `quill:nota/<id>` e `quill:capitulo/<id>`, abre a aba sem perguntar, e um link para o que não existe mais avisa "A nota não existe mais.". Os outros esquemas seguem a regra do D-076. **"Inserir › Ligação a uma nota…"** lista as notas e os capítulos e põe o link na seleção (ou no nome).
- **A Ficha** (`note_sheet_panel.dart`, `PanelId.ficha`) aparece à direita com uma nota na tela: o nome e os apelidos gravam ao sair do campo ou no Enter (mudar o nome muda a aba e a lista, não o arquivo), o tipo, a linha do tempo (os itens de lista do texto da aba, "quando: o quê", `timelineEventsInOdt`), "Aparece em" (os capítulos que citam o nome ou um apelido) e "Citada por" (as notas e as referências com o link `quill:nota/<id>`), as duas num isolate, pedidas ao abrir a ficha (`note_links_section.dart`, o dono desse estado) e soltas ao fechar.
- **O painel Notas** virou a lista: agrupada pelo tipo, os filtros, a nota nova (o nome da busca e o tipo do filtro, aberta numa aba) e a busca pelo nome e pelos apelidos na hora e pelo texto dos ODT num isolate, com a última pergunta valendo (`NoteSearchRunner`). O `notes_panel.dart` (690 linhas) se partiu na lista, na ficha e nas ligações.
- **As abas Texto, Ligações e Linha do tempo do D-104 saíram** com o editor em Markdown; os testes delas viraram testes da Ficha.
- **A nota não conta no livro nem na meta**; a barra de estado diz "Nota · N palavras" e "Fora da meta".
- **A memória** (a sonda e13-nota, o `--bench` num livro de cópia com uma nota de 300 palavras, mediana de 3): a nota aberta numa aba custa menos que o ruído do `trimMemory` (441,3 MB com ela, 450,3 só com o capítulo, 445,3 depois de fechar).

## D-115 · O importador de projetos

- **"Livro › Importar um projeto…"** escolhe uma pasta e lista os `.md`, `.docx`, `.odt` e `.txt` dela (sem subpastas). A janela tem três passos: o que é cada arquivo (a sugestão, que se troca; a versão antiga pede o capítulo), o tipo de cada título dos arquivos que viram notas, e conferir.
- **As sugestões são uma Strategy** (`importRules` em `project_import.dart`, a primeira que casa): versão antiga ("-v1", "antigo", "old"), rascunho, referência ("biblia", "mundo", "regras", "tom"), notas ("personagens", "elenco", com títulos `##`), batidas ("batidas", "beats", "roteiro", com títulos e listas), capítulo ("cap-NN", "capitulo"), e o resto fica de fora.
- **A execução é uma Unidade de Trabalho** (`ProjectImporter`, `lib/src/document/project_importer.dart`, chamado pelo `Workspace.importProject`): guarda o `livro.json` de antes e cada arquivo criado; uma falha no meio devolve o livro (`BookController.restore`) e manda os arquivos novos e os instantâneos novos para a lixeira. Os originais só são lidos: o Markdown e o texto viram FODT pelo escritor, e o DOCX e o ODT o motor abre para converter.
- **As batidas** se ligam aos capítulos pelo título, depois pelo número; as que não acham capítulo viram capítulos novos e vazios, e o aviso os lista. Um capítulo que ganha batidas ganha antes um instantâneo "antes de importar". **A versão antiga** vira um instantâneo do capítulo escolhido, com o nome do arquivo.
- **Os testes** usam a pasta `test/fixtures/projeto/` (texto original curto), copiada para uma pasta temporária, e conferem que os originais não mudam (o tamanho e a data).

## D-116 · O fichário em sanfona

- **O problema:** as seções do D-113 tinham cada uma a sua coluna de ícones (o cabeçalho na margem, o capítulo depois da seta, as notas num recuo de 18), o "Manuscrito" era um rótulo solto, o "+" dos Rascunhos não encostava na direita (o apoio `Flexible` dividia o espaço com o título), e a árvore e as seções dividiam a altura em 3:2, com a árvore cortada no meio de uma linha.
- **A sanfona** (o padrão do painel do VS Code, `binder_section.dart`): o Manuscrito, os Rascunhos, a Referência, as Notas e as Versões antigas são seções iguais. O cabeçalho é uma `WListRow` que abre e fecha (a seta; no Clássico 97, a caixinha +/− e a pasta, como no Explorer), com o leitor de tela dizendo cabeçalho e aberta ou fechada (`WListRow.expanded`, `header`), e as ações da seção ficam fora do clique, encostadas na direita. Os botões de capítulo, parte e cortiça foram para o cabeçalho do Manuscrito; a contagem de palavras do livro fica em cima.
- **Uma grade só:** a coluna da seta (`binderGutter`), o ícone e o texto. No Moderno, o ícone do item fica embaixo do nome da seção; no Clássico, os itens descem um degrau (`binderLevel`). As linhas das seções têm a altura das da árvore (`binderRowExtent`), para a sanfona saber quanto cada uma pede sem medir.
- **A altura:** o Manuscrito fica com o resto. As seções de baixo pedem a altura delas e levam o que a árvore não usa, ou ao menos 40 %; se não cabem, as abertas dividem pelo enchimento por níveis (`binderSectionHeights`, pura) e rolam. Com o Manuscrito fechado, as seções sobem e rolam juntas.
- **O aberto e fechado** de cada seção é do painel (um `setState`, sem passar pelo memo da página) e vai para o `Settings.binderClosed` (`ficharioFechadas`). Tudo começa aberto.
- **A memória:** nenhuma lista nem cache novos; os widgets são os de antes, reorganizados.

## D-117 · Os rascunhos herdam os estilos do livro

- **O problema:** um livro sem `estilos.ott` (o caso de um livro importado, como o Dustland) fazia o rascunho, a referência e o capítulo novo nascerem em branco, com os estilos de fábrica ("Padrão", "Corpo de texto"), diferentes dos do livro ("normal1", "Cena").
- **O molde** (`BookController._convertNew`): o `estilos.ott`, se o livro tem; senão, os estilos do primeiro capítulo com arquivo. O motor converte o capítulo em FODT sem tocar nas abas (`pqk_convert`), o Dart tira o texto (`stylesOnly`), e o motor converte o resultado em ODT no lugar novo. Os arquivos temporários saem no fim. Sem capítulo nenhum, ou se algo falha, um documento em branco, como antes. Vale para o rascunho, a referência, o capítulo novo e o `convertFileTo` do importador.
- **Não grava `estilos.ott` sozinho:** o livro não ganha um arquivo que a pessoa não pediu, e o molde acompanha o primeiro capítulo. Quem quer fixar os estilos usa "Os estilos do livro" (D-093), que passa a valer no lugar.
- **O que não muda:** os rascunhos que já existem ficam como estão.

## D-116b · A sanfona ao jeito do VS Code (revê o cabeçalho do D-116)

- **O cabeçalho ficou enxuto, nos dois temas:** a seta, o nome em negrito e uma linha fina em cima (`outlineVariant`). A caixinha +/− e a pasta do Clássico 97 saíram (pesavam e destoavam), e o degrau extra dos itens também: a grade é a mesma nos dois.
- **As ações só aparecem com o mouse em cima ou o foco dentro** (`Opacity`, como o VS Code): continuam na árvore, então o teclado as alcança, e o leitor de tela as lê. O apoio "fora do livro" virou a dica do nome e parte do nome para o leitor de tela.
- **O teste do buraco:** com o Manuscrito fechado, as outras seções sobem logo abaixo dele (um teste no Clássico).
- **A causa do buraco:** o `WScrollbar` põe a rolagem numa `Row` (no Linux), que centra o filho mais baixo que o espaço. Com o Manuscrito fechado, as seções de baixo (112 px) ficavam centradas nos 378 px do painel. Achado no app rodando, pelo `debugDumpRenderTree` (o filho da `Row` estava em y = 133). Agora toda rolagem da sanfona ocupa ao menos a altura dela (`_scrolling`, `minHeight`). O teste só reproduz com a plataforma Linux (`debugDefaultTargetPlatformOverride`); no padrão do teste, a barra não põe a `Row`.

## D-118 · O registro de diagnóstico (revê o "sem arquivo de log")

- **Pedido do Francisco** (22/12/2026): logs para achar defeitos, sem dado sensível, sem como ligar um log a uma pessoa, desligados por padrão. Continua sem rede e sem telemetria: o registro só existe no computador, e só sai dele se a pessoa o copiar.
- **A segurança vem do formato, não de um filtro** (`lib/src/diagnostics/diagnostic_log.dart`): nenhuma função aceita texto livre. O que entra é um `DiagEvent` (um vocabulário fechado), o id de um comando, um número de erro do sistema, o tipo de uma exceção e o lugar no código do Quill. **A mensagem de uma exceção nunca entra:** ela traz caminhos e, num `FormatException`, o texto do livro.
- **Sem data nem hora** (o tempo conta do começo da sessão), sem nome de máquina, conta, arquivo ou livro, e sem um número que ligue uma sessão a outra.
- **Guarda só o que serve para um defeito:** `~/.config/psito-quill/diagnostico/`, com o `atual.log` (até 64 KB) e as cinco últimas sessões com problema. Uma sessão sem problema se apaga ao fechar. O `atual.log` que sobra é de uma queda.
- **Em Preferências › Privacidade** (`Settings.diagnosticLog`). Desligado, o `diagnostics` é null, e nada é montado nem gravado.

## D-119 · O dia de quem escreve um livro longo (Etapa 14)

- **O lugar de cada livro** (`book_places.dart`, `lugares.json` nas configurações): o capítulo e o ponto do cursor de até dez livros. Segue a preferência dos recentes (D-041): desligada, nada se grava. Fica fora do `livro.json`, porque é da pessoa neste computador, não do livro. Grava ao salvar, ao fechar o livro e ao sair.
- **O que muda no D-100:** a aba que reabre no motor continua com o cursor quieto; o livro que se abre no ponto guardado, não: a vista rola até o cursor uma vez, quando tem medidas (`takeOpenedAtPlace`).
- **O que muda no D-116:** as seções de baixo começam fechadas, com a contagem no cabeçalho, e uma seção aberta tem ao menos duas linhas. Quem já abriu ou fechou uma seção fica com a escolha dela.
- **A tela do livro** (a cortiça e o Roteiro) não mostra o Formatar nem a Ficha: não há texto para formatar.
- **O Esc é do `WDialog`,** e não de cada janela. Uma janela que não pode fechar no meio (importar) diz isso com o `PopScope`.
- **Alt+Page Up e Alt+Page Down** andam pelo manuscrito nos dois jogos de atalhos.

## D-120 · Substituir no livro inteiro

- **O motor troca, não o Dart:** o `pqk_convert_with` abre o capítulo num documento oculto, roda o `.uno:ExecuteSearch` (Command 3) e grava ao lado. Sondado na 24.2: mantém o negrito, alcança títulos e notas de rodapé, e respeita a palavra inteira e as maiúsculas. Sem a resposta do comando em 120 s, nada é gravado.
- **Uma Unidade de Trabalho por capítulo** (`BookReplacer`): o instantâneo "Antes de substituir", a troca num arquivo ao lado, a conferência (o arquivo novo se lê, e sobram menos ocorrências), e só então o `rename` por cima. Se algo falha, o capítulo fica como estava, e o aviso diz qual. Um capítulo travado por outro programa fica de fora.
- **As abas:** as que têm alterações são salvas antes; as abertas fecham no motor e reabrem no lugar (`reloadTab`). Se uma não salva, nada começa.
- **O Ctrl+Z não alcança** os outros capítulos: a volta é o instantâneo. A janela de confirmação diz isso, com quantas ocorrências e quantos capítulos.

## D-121 · Um processo por plugin (Fase 5, Etapa 2)

- **Por quê:** a thread `pqk-lua` não dava para matar. Um padrão de texto (`string.find` com oito `.-`) e um `__gc` infinito a prendiam para sempre, porque o hook do Lua não conta uma função em C e fica desligado na coleta.
- **O `psito-quill-plugin`** é um executável do pacote (`linux/plugin/main.cc`), com o `LuaSandbox` e o Lua, sem GTK, sem Flutter e sem o motor. O `PluginHost` abre um por plugin, no primeiro uso, e o fecha depois de 60 s parado. Uma chamada tem 5 s: passou disso, o Quill o mata, e a chamada seguinte abre outro.
- **As mensagens** têm 4 bytes de tamanho e um objeto JSON, até 1 MB (`plugin_wire.cc` e `plugin_wire.dart`). Uma grande, quebrada, desconhecida ou fora de hora mata o processo.
- **As travas** (`plugin_confine.cc`) ligam antes de ler qualquer código, e sem uma delas o processo sai sem rodar nada: morre com o Quill (`PR_SET_PDEATHSIG`), fecha o que herdou de aberto (o LibreOffice pode ter o livro aberto), 128 MB de endereços, sem criar processos e um filtro de chamadas do sistema por lista do que pode. Abrir arquivo, rede, processo e memória executável dão "Operation not permitted". O ambiente vai vazio.
- **No Lua:** o `setmetatable` recusa o `__gc`, e o `print` vai para o log (a saída do processo é das mensagens). O padrão de texto infinito fica com o limite de 5 s.
- **Saiu** o `pqk_lua_run`, os eventos dele, a thread e o `runLua` do `QuillKit`: o motor não sabe mais que plugins existem. Também saiu o "Plugin: …" da barra de status, que ninguém usava; o `psito.log` vai aparecer na tela Plugins (Etapa 3).
- **Descartado:** manter a thread e pôr contadores nas funções de texto do Lua. Resolveria os casos achados, não o próximo, e um defeito no Lua ainda derrubaria o editor.

## D-122 · O manifesto, as permissões e a API dos plugins (Fase 5, Etapa 3)

- **O `plugin.json`** (`plugin_manifest.dart`) diz o id, o nome, a versão, o autor, `api: 1`, as permissões e os comandos. Sai conferido ou é recusado, e a tela diz o motivo: o id só tem letras minúsculas, números, pontos e hifens, porque é também o nome de uma pasta. Os textos ficam numa linha, curtos e sem as marcas que mudam a direção da escrita.
- **As permissões:** ler o documento, propor mudanças, ler o livro, guardar no livro e exportar um arquivo. Não há rede, arquivos nem programas.
- **O `PluginBroker`** (Proxy de proteção) responde a cada pedido: uma lista fechada de funções, com a permissão, o tamanho e o estado do documento conferidos no Dart. Não há caminho até um `.uno:`, uma macro, um HTML ou um caminho de arquivo escolhido pelo plugin. O `psito.doc.uno` do plano original não existe.
- **A conversa:** o plugin pede e espera (`pedir`), e o Quill responde `valor` ou `erro`. Os 5 s contam só o trabalho do plugin, somado nos pedaços. Um comando faz até 5000 pedidos e abre até 20 janelas. Os parágrafos chegam em blocos, com o estilo e o índice.
- **As funções desta etapa:** `comando`, `doc.selecao`, `doc.paragrafos`, `livro.capitulos`, `livro.paragrafos`, `ui.mensagem`, `ui.perguntar`, `guardar`, `ler`, `exportar` e `log`. As notas, as palavras, a distância e as sugestões são da Etapa 4. O `ui.painel` também espera quem o use.
- **Exportar** só cria `.txt`, `.md` ou `.csv`, onde a pessoa escolher; o plugin não sabe o caminho.
- **Instalar** lê a pasta (até 50 arquivos e 1 MB, sem links), mostra as permissões e copia o que foi lido. O plugin entra desligado. Atualizar é remover e instalar de novo.
- **A marca dos arquivos** (FNV-1a, sem dependência nova) é guardada ao ligar e conferida ao abrir o Quill e a cada comando. Se mudou, o plugin não roda e fica desligado até a pessoa confirmar. Ela pega uma mudança, não um ataque: quem escreve naquela pasta também escreve no `plugins.json`.
- **Os comandos** entram no `CommandRegistry` como `plugin:<plugin>/<comando>`, e saem ao desligar (`unregister`). O atalho escolhido fica nas preferências. O registro de diagnóstico (D-118) diz só `plugin`.
- **As janelas de um plugin** têm "Plugin: nome" no título, e nenhum botão é o principal: o Enter de quem estava escrevendo não responde por elas.

## D-124 · Os sinônimos (Fase 5, Etapa 1)

- **São do Quill, não de um plugin:** pedem abrir um arquivo do sistema, e um plugin não abre arquivos (`docs/FASE5-PLANO.md`).
- **O dicionário é o do LibreOffice** (o pacote mythes, em `/usr/share/mythes`), lido direto (`thesaurus.dart`), sem o motor e sem rede. O `.idx` diz o byte de cada palavra no `.dat`: num isolate, percorre-se o índice e lê-se só a entrada. Nada fica na memória. O `.deb` e o `.rpm` recomendam o pacote; sem ele, a janela diz o nome.
- **As formas flexionadas** seguem regras simples de plural e de gênero ("casas" acha "casa"). A janela avisa, porque a troca entra como está na lista. Um verbo conjugado não é adivinhado.
- **A palavra do cursor** é o `.uno:SelectWord`. Desistir manda o Esc ao motor: a palavra selecionada pelo Quill seria apagada pela próxima letra.
- **A troca é a macro `Trocar`,** e não um comando do motor. Na 24.2, o `.uno:ThesaurusFromContext` às vezes não faz nada (7 de 12 na sonda), e o texto do IME por cima da seleção pede dois Ctrl+Z. O texto novo entra no fim da palavra, para herdar o negrito, e só então a velha sai.
- **Onde:** Shift+F7 (o atalho do Word), o clique direito, a aba Revisão, o menu Ferramentas do Clássico e a paleta.

Os números D-121 a D-126 são da Fase 5 (`docs/FASE5-PLANO.md`). Os commits `8d81b26` e `bc38a66` chamam de D-121 e D-122 o que aqui é o D-127 e o D-128.

## D-127 · O pacote do livro em Dart puro, e o id das batidas (B1 do Quill de bolso)

- **O `packages/psito_quill_book`** tem o que o telefone também vai usar: o modelo do livro, as metas, as batidas, a pasta no disco, o leitor de zip e a leitura do texto do ODF (`odf_text.dart`: os parágrafos, as palavras, as cenas, os marcadores, os comentários abertos). Sem Flutter e sem o motor: um teste confere os imports (`book_package_test`), porque uma dependência a mais só apareceria no telefone.
- **Ficou no app** o que fala com o motor ou só o desktop usa: os estilos, a página e a busca (`fodt.dart`), os argumentos dos comandos, o compilar, os importadores, as notas em Markdown e o escritor de FODT. O que o telefone pedir depois muda de lugar quando ele pedir.
- **Os caminhos antigos** (`lib/src/book/book.dart` e os outros quatro) só reexportam o pacote. Trocar o import em cem arquivos não mudaria nada para quem usa e daria conflito com o trabalho em andamento.
- **O `flutter analyze` da raiz passa a olhar o pacote** (antes, todo o `packages/` ficava de fora; agora, só o do motor).
- **Cada batida tem um id**, e o `livro.json` vai para a versão 3. Sem ele, mudar o texto de uma batida num aparelho e marcá-la no outro pareceria apagar uma e criar outra.
  - Uma batida nova ganha 64 bits sorteados. Uma que veio sem id ganha um tirado do capítulo e do texto: dois aparelhos que leem o mesmo arquivo antigo chegam ao mesmo id, sem gravar nada ao abrir.
  - Um id repetido (o arquivo mexido à mão) fica com a primeira batida.
  - **Um Quill mais velho abre o livro**, mas grava sem os ids. Na volta, eles saem do texto de novo: uma batida já sincronizada pode parecer outra, e nenhum texto se perde.
- **Medido** (`tool/ab.py`, mediana de 3, 22/12/2026): a memória ficou no ruído (de −2,7 a +3,6 MB, conforme a etapa). O tempo de abrir varia com a carga da máquina nas duas versões; em seis rodadas alternadas, a mediana foi 1,5 s com o pacote e 2,0 s sem.

## D-128 · O app do telefone: ler o livro (B2 do Quill de bolso)

- **No mesmo repositório** (`apps/bolso`, decisão do Francisco em 22/12/2026), para o livro ter um código só. É um pacote à parte: versão própria, análise e testes próprios (o `test.sh` e o CI rodam os dois).
- **As versões não se misturam:** um commit com o escopo `bolso` (`feat(bolso): …`) não lança versão do desktop (o `releaseRules` do `.releaserc.json`) nem aparece nas notas dela (o `headerPattern` do gerador não reconhece o escopo; a 0.32.0 saiu antes disso). Uma mudança no `psito_quill_book` que o desktop também usa vai sem o escopo.
- **O livro chega à mão:** a pessoa copia a pasta `.psitobook` para o telefone e a escolhe no seletor do sistema (`ACTION_OPEN_DOCUMENT_TREE`), que dá acesso só a ela e dispensa permissão. O app copia o `livro.json` e os ODTs para a pasta particular; as versões e a lixeira ficam no computador. A pasta escolhida não muda.
- **Trocar a cópia** é renomear a velha, pôr a nova e apagar a velha; uma queda no meio se conserta ao abrir.
- **Sem rede:** o app de verdade não tem a permissão `INTERNET` (as builds de desenvolvimento têm, por causa das ferramentas do Flutter). A cópia de segurança do Android fica desligada, para o livro não ir para a conta Google.
- **O leitor** (`chapter_text.dart`, no pacote do livro) é um varredor de marcas com uma pilha, e não as expressões regulares do `odf_text.dart`: a nota, o comentário e a caixa de texto trazem parágrafos dentro de um parágrafo. Lê o negrito, o itálico, o sublinhado, os títulos, as cenas, as listas, as notas e os links, com o que vem dos estilos do livro. O texto apagado na Revisão e os comentários ficam de fora. As imagens viram só um aviso, e as tabelas, parágrafos.
- **Abrir no ponto certo** sem medir o capítulo: o parágrafo guardado é o `center` do `CustomScrollView`, e os de antes crescem para cima. Nenhum pacote para isso.
- **Nenhuma dependência** além do Flutter e do pacote do livro.
- **Medido** no emulador (Android 16, `tool/medir.dart` em profile, 42 capítulos de 30 páginas gravados pelo LibreOffice, 13.776 parágrafos): ler um capítulo, 9 ms (mediana; 31 no pior); montar um quadro na rolagem, 2 ms (mediana; 27 no pior); a memória, uns 120 MB (PSS). O tempo de desenhar não vale ali (o emulador desenha pelo processador): falta um telefone de verdade.

## D-129 · Parear e receber: a rede local, só com o telefone (B3 do Quill de bolso)

- **Revê o "sem rede"** (o D-041 e a regra do `CLAUDE.md`), com o sim do Francisco à B3 em 22/12/2026: o Quill pode atender na **rede local**, só a **telefones pareados**, e **desligado por padrão**. Desligado, nenhuma porta é aberta, nada é anunciado e nenhum arquivo é criado. Nada passa pela internet: os dois lados recusam um endereço fora das redes privadas. O `privacy_test` confere que só o `psito_quill_sync` abre a rede, e que só o `phone_service.dart` o liga.
- **O `packages/psito_quill_sync`** (Dart puro) tem o link do QR, as mensagens, o serviço e o cliente. Os dois lados usam o mesmo código, e o teste os põe para conversar com o TLS de verdade. As mensagens são uma linha de JSON e, depois dela, os bytes do arquivo.
- **O canal é o TLS 1.3 do Dart**, com o certificado fixado pela impressão digital do QR. O telefone a confere duas vezes: o `onBadCertificate` pode ser chamado com outro certificado da cadeia, e um computador falso pode mandar junto o do verdadeiro, que é público.
- **O serviço atende pelo soquete cru** (`RawSecureSocket`). Com o `Socket` comum, quem conectava e nunca começava o TLS ficava com a conexão aberta para sempre (o teste pegou). Antes de provar quem é, cada conexão tem 5 s, 512 bytes e uma das 8 vagas.
- **Parear pede três coisas:** o segredo do QR (2 minutos, uma tentativa, certa ou errada), o sim no telefone (uma página da web também abre um link) e o sim no computador, com um número de seis dígitos nos dois. Outro app que pegue o link mostraria outro número.
- **A chave do telefone** é sorteada nele; o computador guarda só o resumo. "Esquecer" corta até a conversa aberta.
- **O certificado** nasce no GnuTLS do sistema, e **o anúncio** (mDNS), no Avahi pelo GIO: os dois por FFI, em Dart, sem mudar o C++ e sem dependência nova no pacote. Sem o GnuTLS, o serviço não liga e diz; sem o Avahi, vale o último endereço. O nome anunciado não diz de quem é o computador, mas o Avahi responde com o nome da máquina na rede, como já faz sem o Quill.
- **O livro vai por diferença:** a lista traz o tamanho e o resumo de cada arquivo, e o telefone pede só os que mudaram, confere cada um e só então troca a cópia inteira. Vão o `livro.json` e os ODTs que ele cita; o telefone não escolhe um caminho do disco. Vai o que está salvo, e a lista espera uma gravação terminar.
- **Quais livros:** a pessoa escolhe nas Preferências. Um livro tirado do telefone só volta a pedido, e um livro diferente com o mesmo nome não é trocado.
- **Quando:** com o app aberto, ao voltar para a frente e a cada 2 minutos. Nunca durante uma leitura: o texto não muda debaixo de quem lê (o D-137 mudou isto). No fundo, só na B6.
- **O app do telefone ganha a permissão `INTERNET`**, sem a qual o Android não deixa abrir nem a rede local.
- **Duas dependências pequenas, em Dart puro:** o `qr` (o desenho do código) e o `crypto` (o SHA-256, do time do Dart).
- **Medido** (22/12/2026): ligado e parado, uns 5,6 MB a mais num processo de teste, que inclui carregar o GnuTLS (o app já o traz pelo GTK). No emulador, um livro de 42 capítulos chegou, atualizou-se sozinho e foi recusado depois do "Esquecer".
- **Desligado, no `tool/ab.py`** (mediana de 3): de −2,1 a +1,4 MB de memória anônima, menos depois de rolar (+5,8), que volta a +0,2 depois de digitar. O bench não cria o serviço, então a subida não é dele. Abrir e a latência da tecla ficaram iguais.
- **O que não está provado:** um telefone e uma câmera de verdade, a busca do Android pelo mDNS, um firewall ligado e o Fedora.

## D-130 · Levar para o telefone: o caminho curto da sincronização

- **O motivo:** o Francisco usou o Quill de bolso num telefone de verdade (26/12/2026). Funcionou, mas o caminho era longo: a seção escondida nas Preferências, a escolha do livro à parte, um fim sem o livro à vista, e nada dizia se ele estava em dia.
- **"Levar para o telefone…"** (`livro.telefone`, no Compartilhar do D-131 e no painel Arquivo) faz tudo numa janela: liga o serviço, escolhe o livro aberto e mostra o QR. Com um telefone já pareado, diz para onde o livro vai, sem outro QR.
- **Continua desligado por padrão** (D-129): só o comando liga, e a janela diz que ligou e onde desligar. Fechada sem nenhum telefone pareado, ela desfaz o que mudou: o serviço desliga e o livro sai da lista.
- **"Parear um telefone…"**, nas Preferências, escolhe o livro aberto se nenhum foi escolhido.
- **No telefone, o fim é o livro:** pareado, o app volta a "Seus livros" e diz qual chegou.
- **A faixa "Atualizado às 10:52"** em cima dos livros mostra também a sincronização em curso e o que falhou, com o botão ao lado; puxar a lista faz o mesmo. Não achar o computador não é um erro em vermelho: longe de casa é o normal.
- **Sincronizar não traz de volta o livro que a pessoa tirou.** Antes, o "Trazer agora" trazia; com o gesto de puxar, isso seria uma surpresa. Há um botão só para isso na tela Computador, quando há um livro tirado.
- **Os nomes:** "Sincronizar", e não "acerto" nem "Trazer agora"; "Trazer um livro" virou "Abrir uma pasta do telefone", num menu quando há um computador pareado.
- **O número igual nos dois lados fica:** é o que diz que o telefone é o da pessoa. **Fora, por ora:** um leitor de QR no app, que tiraria uma pergunta e pediria a permissão da câmera e uma dependência.

## D-131 · O menu Compartilhar

- **O pedido** (Francisco, 26/12/2026): um lugar só para levar o texto para fora do Quill, no Clássico e no moderno.
- **O que tem:** "Levar para o telefone…", "Exportar como PDF…", "Compilar o livro…" e "Imprimir…". Uma lista só (`shareMenuItems`, em `menus.dart`) serve os dois modos.
- **Onde fica:** no moderno, um botão na ponta direita das abas, antes da pesquisa, que não some com a faixa recolhida; numa janela estreita, ou com a aba Tabela ou Imagem numa tela menor, só o ícone. No Clássico, um menu entre Livro e Revisar.
- **Os itens antigos ficam onde estavam** (Arquivo e Livro): quem já sabe o caminho não o perde. O "Levar para o telefone…" não entra no menu Livro.
- **O nome não promete internet:** nada ali manda um arquivo para fora do computador, a não ser para o telefone pareado (D-129).

## D-132 · O que o telefone muda volta para o computador (B4)

- **O que volta:** a sinopse, o status e as batidas de um capítulo, os rascunhos novos e (D-133) o texto. O desenho está na seção 9 do `BOLSO-PLANO.md`.
- **Estados, e não operações.** O telefone manda, por documento, a **base** de onde partiu e o valor **novo**; a junção é de três vias. Uma lista de operações pediria uma ordem e um registro sem fim.
- **Só o computador junta**, por uma função pura (`merge.dart`, no `psito_quill_book`). Mudou só de um lado, vale esse lado. Mudou nos dois, fica o do computador, e o do telefone volta num aviso, com o texto para copiar, nos dois aparelhos. **Nenhum texto escrito some em silêncio.**
- **O diário do telefone** (`apps/bolso/lib/src/pending.dart`) guarda dois pacotes por livro: o enviado, congelado, e o de agora, que parte dele. A cópia do livro nunca muda; a tela mostra o diário por cima dela. O enviado só se esquece depois de a cópia nova chegar.
- **Repetir um pacote é seguro duas vezes:** ele tem um id sorteado, e o computador guarda a resposta do último de cada telefone e livro (`telefone/pacotes.json`). Sem esse registro, a junção ainda reconhece o que já entrou. Os testes cortam a conexão depois da junção, depois da resposta e com o computador fora.
- **O canal** ganha o pedido `mudancas`, com o corpo de até 32 MB e tudo conferido antes de tocar no livro (`packet.dart`): um id que vira nome de pasta só tem letras, números, `-` e `_`. O protocolo sobe para a versão 2: o computador e o telefone se atualizam juntos.
- **O livro não precisa estar aberto no Quill** (`phone_apply.dart`): aberto, a mudança passa pelo `BookController`; fechado, pelo `livro.json`. A escolha e a gravação acontecem sem nada no meio.
- **Se agora não dá** (o Quill ocupado, o capítulo aberto em outro programa, o motor falhou), o computador diz "ocupado", nada muda, e o telefone guarda tudo para a próxima.
- **Um capítulo apagado aqui e mexido lá** vira um rascunho "(do telefone)".
- **Só se escreve num livro que veio do computador pareado.** Uma cópia aberta à mão continua só para ler: o que se escrevesse nela não teria para onde ir.

## D-133 · Escrever nos capítulos pelo telefone (B5)

- **O que se edita:** parágrafos de texto puro, com negrito, itálico, quebra de linha e um estilo com nome. Um parágrafo com nota, link, campo, imagem, marcador ou comentário, uma tabela, uma lista e uma seção ficam **travados**: aparecem com um cadeado, servem de âncora na comparação e nunca mudam.
- **Um texto com alterações por aceitar na Revisão é só para ler no telefone.** O texto apagado também conta na ordem do motor, e a troca cairia no parágrafo errado.
- **Quem escreve no ODT é o motor** (a regra do D-120). A macro `AplicarParagrafos` recebe as trocas no próprio argumento (os índices de antes, os textos em hexadecimal; o Basic do Quill não abre arquivo) e muda só os parágrafos pedidos, num documento oculto. Achados na 24.2:
  - contar os parágrafos antes: um `ReDim Preserve` dentro da enumeração faz o motor nunca acabar;
  - o `dispose()` de um parágrafo leva junto a nota de rodapé do vizinho; apagar é juntar com o de cima pelo cursor;
  - depois de uma tabela ou de uma seção, o texto novo entra antes do parágrafo de baixo, senão cai dentro dela;
  - um erro sem dono no Basic pararia o motor: a macro tem o `On Error`, e o `pqk_convert_with` agora olha o `success` da resposta de uma macro.
- **A conferência é a garantia.** O arquivo que sai é lido de novo: cada parágrafo tem de ser o esperado, e os não tocados têm de ter a mesma formatação de antes. Se não for assim, o capítulo não troca. Um arquivo que o motor muda só de regravar é comparado com ele mesmo regravado.
- **Antes de trocar, um instantâneo** ("Antes do que veio do telefone"). Num conflito, ou se a conferência recusa, a versão inteira do telefone vira o instantâneo "Do telefone", e os dois aparelhos avisam. O que não conflita entra do mesmo jeito.
- **A tela** (`writer_page.dart`): uma lista de parágrafos, e o que se toca vira um campo no lugar. Enter divide, apagar no começo junta (com um caractere invisível no começo, porque o teclado de tela não avisa esse apagar). Só o campo aberto existe; os outros são texto.
- **A leitura mostra o que se escreveu** por cima da cópia, com os links e as notas do resto (`overlay.dart`).
- **Medido:** 251 de 252 casos sorteados saíram exatos no motor real. No que sobrou (apagar os últimos parágrafos depois de uma seção), fica um parágrafo vazio a mais no fim, que a conferência aceita; o `integration_test/phone_apply_test.dart` guarda 60 deles. Um capítulo leva uns 0,7 s; um de 400 parágrafos, todo novo, 4,2 s.
- **O desktop não pesa mais** (`tool/ab.py`, 6 rodadas): a memória com um capítulo aberto fica a menos de 1,5 MB da de antes, e abrir, nos mesmos ~0,5 s.
- **Fora, por ora:** notas de rodapé, listas e links novos no telefone.

## D-134 · A sincronização com o app fechado (B6)

- **O `JobScheduler` do Android**, em Kotlin, sem biblioteca (`SyncJob.kt`): a cada 15 minutos, o mínimo do sistema, só em rede sem tarifa e com a bateria boa. Quem escolhe a hora é o Android.
- **Com o app na memória, quem sincroniza é ele;** senão, um motor do Flutter sem tela roda o `backgroundSync` do `main.dart` e sai. **Nunca os dois:** abrir o app encerra o do fundo, e toda gravação é atômica.
- **Uma leitura esquecida aberta não segura a sincronização do fundo; um campo aberto, sim:** o que se escreve parte de uma base, e o pacote não se congela no meio.
- **Ligada ao parear, com uma chave na tela Computador.** Sem computador pareado, nada fica agendado.
- **Duas permissões a mais**, das que o Android não pergunta: ver o estado da rede (para esperar o Wi-Fi) e voltar depois de religar o telefone.
- **Medido no emulador** (Android 16, um livro pequeno): uns 0,65 s do pedido do sistema ao fim da sincronização, com o processo encerrado antes, e uns 54 MB de pico, soltos em seguida. **A bateria não foi medida:** só um telefone de verdade diz.

## D-135 · Desfazer na escrita e o leitor de QR no telefone

- **O pedido** (Francisco, 26/12/2026): os dois itens que ficaram fora do D-130 e do D-133.
- **Desfazer e refazer**, no alto da escrita. Um passo é uma frase, o que se digitou até uma pausa de 1 s, um Enter, uma junção, um estilo ou um negrito; apagar não se mistura com escrever. O cursor volta para onde estava, e a lista vai até lá se estiver longe.
- **Cada passo guarda só os parágrafos mudados** (o padrão Memento, por trecho), até 200 passos, enquanto a tela está aberta. Desfeito tudo, não sobra nada para mandar ao computador. O Ctrl+Z de um teclado de verdade faz o mesmo: o do campo não conhece os parágrafos nem o negrito.
- **O leitor de QR** é uma tela nativa (`ScanActivity.kt`): a câmera do próprio Android (Camera2) e o **ZXing** (`core` 3.5.3, Apache 2.0) só para decodificar. **Descartados:** o leitor do Google (ML Kit), fechado e com coleta de uso, e os pacotes do Flutter, que o usam ou trazem o CameraX.
- **A permissão da câmera** só se pede ao tocar em "Ler o código QR"; nenhuma imagem se grava. Sem ela, ficam a câmera do telefone e o "Colar o código".
- **Lido dentro do app, pareia sem perguntar de novo:** a pergunta protege de um link aberto por uma página. Trocar de computador ainda pergunta, e o número igual nos dois lados continua. Um QR que não é do Quill se explica na própria câmera.
- **Provado no emulador** com o QR na parede da cena virtual: um código alheio, o do Quill, o pareamento e a permissão negada.

## D-136 · As fontes e os estilos do livro no telefone

- **O pedido** (Francisco, 26/12/2026): ler e escrever no telefone com as fontes e os estilos que ele escolheu, como nos apps do Google Docs e do Office.
- **O computador manda a fonte; o telefone nunca baixa nada.** O aplicativo do Google baixa as fontes do Google, e o D-041 não deixa. O computador já tem as que o livro usa (o fontconfig diz onde, por FFI), e elas vão pelo canal do D-129, uma vez, conferidas pelo resumo.
- **A própria fonte diz se pode ir.** O `fsType` (a tabela OS/2 do arquivo) é lido na hora: a de instalação livre e a "editável" vão; a "só ver" vai, e só serve à leitura; a restrita, a que só deixa os bitmaps e a que não diz nada, não. É a mesma regra de quem põe a fonte dentro de um DOCX ou PDF.
- **Sem a do livro, uma parecida, com o aviso** do motivo, em "Letra e escrita": não está no computador, ou não permite cópia. Quatro livres (OFL) vão dentro do app, do tamanho das comuns: Gelasio (Georgia), Tinos (Times), Arimo (Arial) e Cascadia Mono. A Verdana não tem uma livre igual e não pode ir no APK; ela vai do computador da pessoa.
- **A página em proporção** (`typeset.dart`): o corpo do livro fica do tamanho que a pessoa escolheu para ler, e os títulos, os recuos, os espaços e o entrelinhas seguem dele. As cores do livro se ajustam até o contraste de 4,5 no claro e no escuro (a regra do D-109).
- **Na escrita, a mesma cara**, e o menu de estilo oferece os do documento, cada um desenhado como é. Um rascunho novo se parece com o primeiro capítulo.
- **"Fonte de leitura"**, na mesma folha, volta à letra de antes.
- **O canal continua na versão 2:** cada lado diz o que sabe (`pode`: `fontes`, `espera`), e um app mais velho continua a sincronizar.
- **Medido no livro do Francisco** (215 documentos, só lidos): a primeira resposta das fontes leva 1,7 s, e as seguintes, 7 ms; Georgia e Verdana somam uns 500 KB cada. A Cascadia Mono não está no computador dele: vai a do app.
- **Provado no LibreOffice de verdade:** os 15 estilos do livro dele, aplicados pelo telefone em parágrafos antigos e novos, voltaram exatos.

## D-137 · Sincronizar em segundos, com a situação à vista

- **Revê o "nunca durante uma leitura" do D-129.** Com o app aberto, a mudança chega e aparece; em troca, **a leitura não sai do lugar**: o parágrafo do alto da tela fica onde está (o `anchor_test`).
- **Do computador para o telefone:** o telefone deixa um pedido esperando (*long polling*, 45 s, um por telefone), e o computador responde quando um arquivo do livro muda. O disco só é vigiado (inotify) enquanto há quem espere. **Descartado:** perguntar a cada poucos segundos, que gasta bateria nos dois lados.
- **Do telefone para o computador:** o que se escreve vai numa pausa de 4 s, sem fechar o texto, e não mais que a cada 10 s. Enviado, o texto aberto passa a contar a partir do que foi (o `rebase`), e o desfazer continua.
- **Um conflito para o envio** até o texto fechar: insistir guardaria uma versão nova no computador a cada pausa.
- **Um instantâneo por sessão de escrita** (30 min), e não um por envio, e um aviso no computador a cada 10 min. Se alguém mexeu no capítulo no computador no meio, sai outro instantâneo.
- **A situação** embaixo do título: guardado no telefone, indo para o computador ou no computador. Na lista de capítulos, só o que ainda não foi.
- **Só com o app à vista.** Fechado, valem os 15 minutos do D-134.
- **O desktop não pesa mais** (`tool/ab.py`, 6 rodadas, com o serviço desligado): de −2,4 a +3,1 MB de memória anônima, e abrir e a tecla iguais.
- **Provado no emulador:** a mudança salva no computador chegou em 1,4 s, com a página parada; o que se digitou chegou ao computador sem fechar o texto.

## D-138 · A pontuação do livro na escrita do telefone

- **Enquanto se digita** (`runs_controller.dart`): as aspas retas ficam curvas, `--` vira travessão, também o hífen com espaço no começo do parágrafo, e `...` vira reticências. É o que o motor já faz no computador (D-076); o telefone não tem o motor.
- **Só o que se digita, nunca o que se cola,** e o desfazer volta ao que foi digitado. Há uma chave para desligar.
- **O botão do travessão** na barra, porque muitos teclados de tela o escondem.

## D-139 · Uma página só no telefone

- **O pedido** (Francisco, 26/12/2026): a etapa U1 do estudo de uso (`BOLSO-UX.md`).
- **Ler e escrever são a mesma tela** (`reader_page.dart`): o parágrafo que se toca vira o campo, no lugar, com o cursor no ponto do toque. **Revê o D-133**, das duas telas e do lápis. A escrita mora no `PageEditor` (`page_editor.dart`), sem widgets.
- **O texto não anda ao abrir o campo.** O campo do Flutter guarda 3 pontos para o cursor e usa a própria altura de linha; os dois são compensados. O `still_test` confere cada letra, antes e depois, em nove parágrafos, com a fonte do livro, com o texto justificado e com a de leitura. A exceção é a fonte "só ver" (D-136): o campo usa a parecida.
- **As barras ficam por cima do texto** e somem ao rolar para a frente. Com elas escondidas, um toque só as traz; à vista, escreve. Elas só obedecem depois de 24 pontos no mesmo sentido, porque o Android devolve uma fração para trás no fim do arrasto (visto no emulador). Com o leitor de tela, nunca somem.
- **Fechar o teclado para de escrever,** pelo botão ou pelo voltar do Android.
- **O silêncio** (revê "a situação à vista" do D-137): a tela só fala do que não se resolve sozinho. Puxar a estante diz o resultado.
- **O texto justificado aparece à esquerda** no telefone, com a chave "Alinhar como no livro". O livro não muda.
- **Se o capítulo muda no computador enquanto se escreve,** a página só o relê ao parar.
- **Fica por resolver:** ao trocar o claro pelo escuro com o app aberto, a barra de botões do Android fica na cor de antes até o app reabrir.

## D-140 · O livro é a entrada, e anotar em dois toques

- **O pedido** (Francisco, 26/12/2026): seguir com as etapas U2 a U5 do `BOLSO-UX.md`.
- **O app abre no último livro**, com "Continuar em" e o trecho onde a leitura parou. A estante fica um voltar atrás. O livro tem três abas (Livro, Buscar, Notas), e os rascunhos e a referência ficam na mesma lista dos capítulos.
- **O estado do capítulo se vê pela forma** (vazio, pela metade, feito) e pelo nome, não só pela cor.
- **A ideia** (`capture_sheet.dart`) pede só o texto: o título sai das primeiras palavras. Vira rascunho, nota ou batida do último capítulo. Fechar sem guardar não a perde. O widget e o atalho do ícone abrem a mesma folha pelo link `psitoquill://anotar`.
- **A nota nova** é uma mudança nova do pacote (`NewNote`, a habilidade `notas`). Um computador antigo a recebe como rascunho.
- **A busca** (`finder.dart`) lê os documentos num isolate, sem índice guardado: não gasta memória parada, e um livro de 42 capítulos fica dentro de 1 s no teste.

## D-141 · Quanto se escreveu, no telefone

- **Uma conta só:** a do computador (`textWordCount`). O telefone soma à cópia o que se escreveu aqui.
- **As palavras de hoje** partem da base do dia do computador (o pedido `metas`), porque só ele sabe com quantas palavras o dia começou. Encolher conta zero, como no D-083.
- **O computador reconta** antes e depois de aplicar o que veio do telefone (`word_count.dart`), com o livro aberto ou fechado: senão, a base do dia sairia já com o texto novo.
- **O foco no parágrafo** apaga os outros ao escrever. É opção, desligada.

## D-142 · Os comentários e as versões no telefone

- **Ler:** o telefone lê os comentários do `content.xml` (`comments.dart`, em Dart puro). O trecho fica marcado, com um balão na margem; os resolvidos ficam no menu.
- **Um comentário se acha pelo autor, pela data e pelo texto,** nunca pelo nome no arquivo, que o motor pode trocar ao gravar.
- **Gravar é do motor:** a macro `Comentarios` num arquivo ao lado. O `.uno:ReplyComment` pede a vista e o `Id` da sessão, e a API não. A conferência relê as conversas e compara o texto sem elas; se algo não bate, o capítulo não troca.
- **O telefone não assina:** a resposta fica com o autor das Preferências do computador.
- **Nada se repete nem se perde:** a resposta leva a hora em que foi escrita, e a mesma hora com o mesmo texto não entra duas vezes. A de um comentário apagado volta como aviso, com o texto. Um computador antigo não recebe comentários, e eles esperam no telefone.
- **Um parágrafo comentado continua travado para a escrita** no telefone (D-133).
- **As versões** ficam no computador: o telefone pede a lista e uma de cada vez, compara (`version_diff.dart`) e pede a volta. Antes, o que se escreveu vai; se não puder ir, a volta se recusa. O computador guarda o texto de agora antes de trocar.
- **A memória do computador não cresceu:** pelo `ab.py`, a diferença fica entre −3,9 e +2,4 MB, dentro do ruído.

## D-143 · Gravar espera o que se acabou de digitar

- **O achado** (26/12/2026): no CI da 0.33.0, uma cópia gravada logo depois de um texto saiu sem ele. Na segunda tentativa passou.
- **A causa:** no LOK 24.2, o texto e as teclas entram na fila do motor, e o `saveAs` roda na hora, na thread do kit. O gravar podia passar à frente. O texto não se perdia: entrava no documento logo depois, e o arquivo ficava atrás até o próximo salvamento.
- **A medida** (`lok_script`, com o gravar colado na entrada): 12 de 12 arquivos atrás com o texto, e 12 de 12 com o Backspace. No app inteiro, 3 de 30, todos com o Backspace. No ritmo de uma pessoa (letras a cada 60 ms e o salvar 80 ms depois, com uma cópia saindo ao lado), 0 de 24: é raro, mas é o arquivo da pessoa.
- **O conserto:** o `LokQuillKit` manda a macro `Esperar` (D-103) antes de todo salvamento e de toda cópia (`_waitInput`): o salvar, a recuperação, os instantâneos, o Localizar. A interface não espera. Com ela, 0 de 24 na sonda e 0 de 30 no app.
- **O teste:** o passo da gravação no `engine_test`, com 15 textos e 15 Backspaces. Sem o conserto, ele falha.
- **A memória** (`tool/ab.py`, 3 rodadas, a mediana): a anônima fica entre −2,4 e +4,8 MB (+4,8 logo depois de abrir o capítulo, +1,8 depois de digitar), dentro da variação entre execuções. A tecla até o ladrilho segue em 6,2 ms (p95).

## D-144 · Selecionar vários parágrafos no telefone

- **O pedido** (Francisco, 26/12/2026, usando o app): "não posso selecionar múltiplos parágrafos". Na leitura não havia seleção; na escrita, cada parágrafo é um campo, e a seleção parava nele.
- **Como é:** segurar o dedo no texto e arrastar, com as alças do Android. O menu corta, copia e apaga, e as barras saem de cima das alças. No campo aberto, o menu ganha "Selecionar mais", junto do Copiar, que fecha o teclado e passa o parágrafo para a seleção da página. Com algo selecionado, um toque só solta.
- **A peça** (`page_selection.dart`): o `SelectionArea` do Flutter por cima da página, e um `SelectionListener` por parágrafo. Só o primeiro e o último dizem onde a seleção para; os do meio vão inteiros pelo modelo, mesmo fora da tela. O texto copiado sai do modelo, um parágrafo por linha (o do Flutter os cola).
- **A rolagem na borda é nossa:** a do Flutter só começa com o dedo fora da página, e no telefone ela é a tela toda.
- **Apagar é um passo só do desfazer**, com "Desfazer" no aviso. Um parágrafo travado no trecho (nota, link, imagem, comentário) deixa copiar e recusa apagar.
- **"Selecionar tudo" não existe:** pegaria só o que está montado perto da tela.
- **Limite:** o que se copia é texto simples. Recortar e colar em outro lugar perde o negrito, o itálico e o estilo.


## D-145 · O texto do telefone entra sem a tela piscar

- **O pedido** (Francisco, 26/12/2026): "toda a tela do quill desktop pisca quando eu digito e ele sincroniza no quill de bolso".
- **A causa:** o capítulo aberto troca de arquivo fechando e abrindo no motor (`reloadTab`), e a tela mostrava "abrindo" no meio: a página e os painéis saíam, os ladrilhos sumiam e o véu cobria tudo. O telefone manda a cada pausa, então piscava a cada pausa.
- **O conserto:** `reloadTab(hold: true)`. O capítulo continua "aberto" para a tela, com a página, a contagem, a Estrutura e os comentários de antes, até o motor dizer os de agora. Só a troca do telefone usa: abrir, renomear e restaurar pela pessoa seguem mostrando "abrindo".
- **Os ladrilhos voltam para a mesma vaga:** o `TileCache::clear` guarda o que cada vaga mostrava, e o mesmo ladrilho a pega de volta. A pintura nova cai no lugar da velha, sem memória a mais.
- **O que se digita no meio espera** (`whenReady`) e entra depois, na ordem. Antes se perdia, e o piscar era o único aviso. Os atalhos e os cliques continuam parados nesse instante.
- **O véu do D-066 espera 400 ms** antes de surgir: um salvar rápido também não pisca. No trabalho que a pessoa não pediu (`quietly`), nem surge.
- **O teste:** o `phone_apply_test` da integração olha cada quadro da troca e digita com a aba reabrindo. Sem o conserto, falha.
- **Limite:** se o texto do telefone é de um capítulo aberto em outra aba e com alterações sem salvar, o Quill ainda passa por ela um instante para salvar.
- **A memória** (`tool/ab.py`, 3 rodadas, a mediana): a anônima fica entre −4,3 e +1,9 MB, dentro da variação entre execuções. A tecla até o ladrilho segue em 6,2 ms (p95).

## D-146 · Colar vários parágrafos no telefone

- **O pedido** (Francisco, 27/12/2026): "bugs de layout esquisitos no quill de bolso quando eu colo vários parágrafos, por exemplo, do claude".
- **O que havia:** os parágrafos do meio apareciam em branco até o capítulo ser lido de novo (o texto estava guardado); as linhas em branco do que se colou viravam parágrafos vazios no livro; um colar longo jogava o campo para fora da tela e fechava o teclado; e os novos perdiam a formatação do vizinho, no telefone e no livro.
- **O que se cola se limpa** (`tidyPaste`): os fins de linha de outros sistemas, as linhas em branco entre os parágrafos e os espaços das pontas saem. Um Enter sozinho não é um colar, e fica. Uma cena se faz pelo estilo, não por linhas em branco.
- **O parágrafo novo tem a cara do de cima**, se é do mesmo estilo: o alinhamento, o recuo, os espaços e a entrelinha que estão no parágrafo, e não no estilo. É o Enter de qualquer editor. Muda o D-133, em que o novo só tinha o estilo: num livro importado, quase todos os parágrafos têm formatação própria, e os novos destoavam. O negrito e o itálico não se herdam. No computador é a macro `PorParagrafo`, que não dá o estilo de novo; no telefone, o `heirOf`.
- **Depois de um título, de uma cena, de uma tabela, de uma seção ou no começo do documento**, o novo continua só com o estilo. No fim de um título, a quebra do motor já dá o estilo seguinte: a macro olha o estilo do novo, não o do de cima.
- **Limite:** os asteriscos do Markdown (`**negrito**`) entram como texto.

## D-147 · Formatar, cenas e capítulos no telefone

- **O pedido** (Francisco, 27/12/2026): "eu não consigo mudar o estilo dos parágrafos", "as opções de edição são poucas se comparadas com o google docs", "não tem opções para adicionar nova cena, novo capítulo, dividir o capítulo".
- **O erro do estilo:** o menu de estilos tirava o foco do campo, o teclado descia, e a página entendia isso como "parou de escrever" e fechava o campo antes do toque. Os testes não subiam o teclado, e por isso não viam. Agora o painel fica **no lugar do teclado**, com o campo aberto e o foco nele (`WritePanel`, no `PageEditor`).
- **O painel Formatar** (`format_panel.dart`): negrito, itálico, sublinhado, riscado, os quatro alinhamentos e os estilos do livro. O mesmo painel serve ao parágrafo do campo (`FieldFormat`) e a um trecho selecionado, numa folha (`RangeFormat`). O "Voltar" tira o painel antes de encerrar a escrita.
- **O modelo cresceu:** o `ParaRun` tem quatro marcas, e o `Para`, o alinhamento posto no parágrafo (`ParaAlign.style` é o do estilo; null é "não se sabe", de um telefone antigo, e não conta na comparação). Trocar de estilo tira o alinhamento posto, como no computador.
- **Nova cena:** o parágrafo "Cena" depois do atual, e um vazio para escrever, num passo só do desfazer. Se o capítulo não tem o estilo, a macro o cria (`GarantirCena`).
- **Os capítulos** ficam no `Pending` até o acerto e aparecem no livro por cima da cópia (`Pending.over`). O computador os cria **antes** de tirar o texto do outro: uma queda no meio repete texto, nunca o perde.
- **Dividir parte do arquivo de origem:** o resto é uma cópia dele, menos o começo. As notas de rodapé, as tabelas, as imagens e a formatação vão junto. É o único caso em que o telefone tira um parágrafo travado, e o pacote diz (`corte`). Se o computador mexeu no mesmo trecho, os dois textos ficam.
- **O título mudado nos dois lados** fica como está no computador, e o do telefone volta no aviso. O nome do arquivo segue o título quando o livro reabre (D-100): renomear na hora fecharia a aba de quem escreve.
- **Um computador de antes** não anuncia a `edicao`: o pacote com novidades espera no telefone, com o aviso para atualizar o Quill. O resto da cópia continua vindo.
- **Limites:** dividir não se desfaz com o desfazer. Listas, cor do texto, tamanho da letra, apagar capítulo e mudar a ordem deles continuam só no computador.

## D-148 · A página cai em pixels inteiros

- **O que se viu** (Francisco, 27/12/2026): "às vezes a renderização das fontes é engraçada no desktop". Numa faixa da página, a linha do til e a barra do "e" saíam repetidas ou engolidas.
- **A causa:** o ladrilho já vem na resolução da tela e é desenhado sem filtro. A rolagem para em qualquer fração de pixel (o touchpad, o centralizar o cursor, a margem de uma janela de largura ímpar), e em meio pixel a placa repete uma linha e pula outra. Além disso, com uma escala quebrada, o arredondamento do zoom crescia a cada página.
- **O conserto:** o `PixelSnap` anda com a página no máximo meio pixel, só no desenho; a rolagem continua livre. O documento começa num pixel inteiro, cada ladrilho da escala atual tem os seus 256 pixels exatos (`tileLocal`), e a geometria usa o zoom que o motor pinta.
- **Não um filtro:** suavizar esconderia o defeito e deixaria a letra borrada em toda rolagem.
- **O teste:** o `pixel_snap_test` confere cada ladrilho em três rolagens quebradas, três zooms, a tela em 125 % e a interface em 115 %.

## D-149 · O telefone com a cara do estudo

- **O pedido** (Francisco, 27/12/2026): "eu acho que o layout do quill de bolso está diferente do que você mostrou no estudo de UI/UX". Estava. As etapas U1 a U5 trouxeram as funções da proposta (`BOLSO-UX.md`), mas com os componentes prontos do Material.
- **O que passou a ser igual à proposta:** o título do livro grande e serifado, dentro da rolagem; o cartão "Continuar em" branco; o estado do capítulo pela forma, à esquerda, e uma frase só por linha; a pílula do livro com o botão redondo de anotar; a pílula do capítulo de ponta a ponta, com os comentários; as palavras no lugar do título ao escrever; as letras (—, “ ”, B, I) na barra de escrever; a folha da ideia e a do plano sem molduras; a busca com o campo junto do teclado; o comentário num cartão que flutua, com o trecho à vista; as versões numa tela só.
- **As peças** moram no `parts.dart` (`Floating`, `PillChoice`), no `book_nav.dart` e no `book_tiles.dart`. Uma tela nova usa estas, e não o `Card`, o `SegmentedButton` ou a `NavigationBar`.
- **O que difere da proposta, de propósito:** Estilo e Inserir na barra de cima, no lugar dos três pontos enquanto se escreve (Francisco, no telefone: "não dão muito certo junto do teclado"), e os três pontos na página, porque as cenas, os capítulos e as versões (D-142, D-147) vieram depois dela; o rótulo de cor e a contagem de comentários na linha do capítulo; a pergunta antes de voltar a uma versão.
- **O painel que sumia:** no Android o teclado desce aos poucos, e a página lia cada passo da descida como um teclado que subiu: fechava o painel e a escrita. Só conta o que sobe do nada. Os testes tiravam o teclado de uma vez; agora ele desce em passos.
- **Um título que o livro ainda não usou** não está no arquivo, e o telefone o mostrava como texto comum. Agora tem a cara de fábrica do motor, a que o computador vai dar (`_withHeadings`).
- **O que saiu da lista:** as palavras e o nome do estado de cada capítulo. Continuam ao segurar a linha, e o leitor de tela diz o estado. A linha de progresso da página também saiu.
- **A estante e o menu do computador** foram para o canto do livro ("Estante, computador e letra"); o voltar do Android também leva à estante. A estante ganhou o mesmo desenho, que a proposta não mostrava.
- **O teste:** o `screens_test` (tag `telas`) desenha dez telas com o livro da proposta, no claro e no escuro, em `apps/bolso/build/telas/`, para pôr ao lado dela. O `fit_test` confere uma tela de 320 com a letra a 200 %.

## D-150 · Um cursor e uma seleção para o capítulo inteiro no telefone

- **O pedido** (Francisco, 27/12/2026): "Eu ainda acho a mecanica de selecao meio esquisita sabe". Eram dois mundos: lendo, uma seleção de vários parágrafos que não se editava; escrevendo, um campo por parágrafo, que não saía dele. O protótipo à parte foi testado no telefone dele e aprovado ("Tudo funcionou direitinho"), e isto o leva ao editor.
- **A decisão:** o `PageEditor` guarda um cursor e uma seleção (`base` e `extent`, um `Pos` cada: o parágrafo e a letra) para o texto todo. Não há mais campo do Flutter na página: o parágrafo se desenha igual, lendo ou escrevendo, e por isso nada anda ao começar (o D-139 agora vale por construção). Substitui o `runs_controller.dart` e o `page_selection.dart` (D-144).
- **Toda mudança de texto** passa pelo `PageEditor.replace`, que recusa um trecho com um parágrafo que só o computador muda (`onRefused`). A cara do vizinho (D-146), a base de onde o texto partiu (D-133) e o diário (`Pending`) continuam como eram.
- **O teclado** (`page_input.dart`) vê uma janela: os parágrafos da seleção e um de cada lado, unidos por `\n`. Apagar no começo é apagar o `\n`. A janela só anda sem composição, porque trocar o texto do teclado encerra a palavra dele. O "selecionar tudo" do teclado vira o capítulo todo.
- **Os dedos** (`page_touch.dart`): um toque põe o cursor, dois pegam a palavra, três o parágrafo; segurar e arrastar anda por palavra; as alças, por letra, com a lupa; na borda, a página rola.
- **O desenho** (`page_marks.dart`): duas camadas do tamanho da página leem o lugar das letras na hora de pintar. O cursor que pisca não refaz o texto, e uma letra digitada só refaz o parágrafo dela (`PageItem.turn`). Cada parágrafo diz onde está (`ItemBox`), porque a chave ainda aponta, no meio de um quadro, para o que a lista já soltou.
- **O leitor de tela:** o parágrafo em que se escreve é um campo (`FieldSemantics`), com o texto, o cursor, andar por letra e palavra, copiar, recortar e colar. Os outros são texto, e um toque os abre.
- **O que se perde:** sem o campo do Flutter, o que o Android oferece só a ele não vem de graça: o menu não traz "Traduzir" nem "Compartilhar", e o teclado não recebe o lugar do cursor na tela.
- **Os testes:** o `editor_test` faz mil mudanças sorteadas pelo teclado e confere, a cada uma, que ele e o texto dizem o mesmo; o `select_test`, os gestos e o leitor de tela; o `still_test`, que nenhuma letra anda.
- **O riscado que não saía** (Francisco, 27/12/2026: "o tachado não destacha"): num parágrafo todo marcado, o arquivo guarda a marca no parágrafo, e o telefone a tomava como parte da cara dele e a somava de volta ao texto. A cara (`_faceOf`, `TextLook.markedAs`) agora traz só o negrito, o itálico, o sublinhado e o riscado do estilo com nome; os postos à mão são do texto (`ParaRun`).

## D-151 · O colar que mescla: o negrito da origem, no estilo daqui

- **O pedido** (Francisco, 28/12/2026): "uma especie de Colar Especial em que ele preserva negrito, itálico e etc mas aplica o estilo corrente". O colar era tudo (a fonte, o tamanho e o estilo de fora) ou nada (só o texto, D-099).
- **A decisão:** uma terceira forma, `PasteForm.merge`, ao lado de manter a formatação e de só o texto. Ficam os parágrafos, o negrito, o itálico, o sublinhado e o riscado; o estilo, a fonte, o tamanho e a cor são os de onde o cursor está. É o "Mesclar formatação" do Word, e o atalho é o do Colar Especial dele: Ctrl+Alt+V, nos dois jogos.
- **Por que não o HTML limpo pelo `paste` do motor:** o filtro HTML põe os parágrafos em "Corpo de texto" (a sonda c3-html), e não no estilo do cursor. O `mergeParagraphs` (`paste_merge.dart`, puro) lê o HTML, e a macro `ColarMesclado` escreve os trechos pelo `PorTrechos`, o mesmo do telefone (D-132). Do HTML, só o texto (em hexadecimal) e as marcas chegam ao motor: nada para buscar na rede. Um Ctrl+Z desfaz tudo.
- **O leitor de HTML é nosso** (umas 200 linhas), e não uma dependência: só entende parágrafos, marcas (as tags e o `style`) e entidades. O Google Docs embrulha tudo num `<b>` de peso normal, e por isso o `style` vence a tag.
- **A cópia do Quill** também mescla: o `pqk_clipboard_read` ganhou o `html`, que devolve o HTML que o plugin já guardava, no lugar do texto. Nada a mais fica na memória.
- **O que não vem:** as imagens, as tabelas (o texto das células vira parágrafos), os marcadores das listas, os links, o sobrescrito e as notas de rodapé. Uma imagem sozinha entra como no Ctrl+V. Um RTF sem HTML entra como texto, e a escolha não oferece a mescla.
- **O negrito que vem só do estilo** da origem (um título) não é marca, e não vem. É o que se quer: o estilo é o daqui.

## D-152 · O arquivo que mudou fora do Quill

- **O pedido** (28/12/2026): o Francisco pede ao Claude que mude capítulos direto na pasta do livro, com o Quill aberto. Provado no motor: o salvar grava por cima do que veio de fora em 26 ms, sem aviso.
- **A decisão:** cada aba guarda a cara do arquivo (o tamanho e a hora, `DiskStamp`) quando o motor o lê ou grava. O `OutsideChanges` (`outside_change.dart`) compara em três horas: ao salvar, quando a janela volta ao foco e quando a aba vem para a tela. Nada vigia o disco no meio.
- **Sem nada por salvar,** a aba lê o arquivo de novo sozinha, sem piscar (o `reloadTab` com `hold`, D-145), e avisa na barra.
- **Com algo por salvar,** pergunta: ficar com o meu, usar o do arquivo ou decidir depois. Depois de "decidir depois", o foco não pergunta de novo pela mesma mudança; o salvar pergunta sempre.
- **Nenhum dos dois textos some.** O que não fica vira um instantâneo do capítulo ("Mudado por fora", "Antes da mudança de fora") ou, fora de um livro, um arquivo ao lado. Se ele não se guarda, nada é salvo nem trocado.
- **"Usar o do arquivo" devolve false no `save`:** quem ia salvar para dividir, renomear ou sair para, porque o texto da tela é outro.
- **Um arquivo pela metade** não se lê: ele tem de ficar 400 ms parado, e o ODT tem de abrir.
- **O telefone** não faz a pergunta: se o arquivo mudou por fora e a aba tem texto por salvar, ele tenta depois.
- **O que não cobre:** um programa que grava sem mudar o tamanho nem a hora. E o capítulo da tela só se atualiza na volta do foco: se a janela nunca o perdeu, a mudança aparece ao salvar.

## D-153 · O colar sem os espaços de largura zero

- **O achado:** 30 capítulos do *Dustland* tinham 434 deles, vindos de texto colado. Ninguém os vê, e a busca não acha a palavra.
- **A decisão:** o `stripInvisible` tira o U+200B e o U+FEFF do que vem de fora, no texto, no HTML (também como entidade) e na mescla. O U+200C e o U+200D ficam: os emojis de várias partes e outras escritas precisam deles. O RTF não é limpo.

## D-154 · O texto digitado logo depois de salvar

- **O defeito,** achado pelo teste do D-152: na 24.2, uma edição até uns 100 ms depois de salvar não avisa que o documento voltou a ter o que salvar. O Quill seguia com "salvo", e fechar perdia o texto sem perguntar, até o próximo salvamento. Medido: 100, 30 e 0 ms falham; 250 e 600 ms, não.
- **O conserto:** uma edição até 1 s depois do `DocumentSaved` marca a aba como modificada na hora (`_markRecovery`). As teclas que só andam (`VclKey.moves`) não contam. No pior caso, uma edição que não mudou nada pergunta à toa.

## D-155 · A integração com IA, só a leitura

- **O pedido:** o Francisco leva o texto ao Claude e traz de volta, copiando e colando. A ideia é a IA ler o livro aberto no Quill. O plano inteiro está no `docs/IA-PLANO.md`; esta decisão cobre as etapas 0 a 2 (ligar, avisar e ler). A escrita vem depois, com a própria decisão.
- **A regra de privacidade muda:** a integração começa desligada. Ligada, um programa deste computador lê só os livros liberados, e o que ele lê pode ir para a nuvem: o Quill avisa antes e não esconde. O Quill, ele mesmo, não abre conexão com a internet.
- **O caminho:** a IA abre o `psito-quill-mcp` (C++, no bundle), que fala MCP pela entrada e pela saída padrão e repassa cada pedido por um socket do sistema de arquivos (`$XDG_RUNTIME_DIR/psito-quill/ia.sock`). O `AiChannel` só atende numa pasta da sessão fechada às outras contas, e só com a integração ligada. Com o Quill fechado, as ferramentas continuam na lista e dizem o que fazer.
- **Quem responde** é o `AiBroker` (Proxy de proteção), com quatro ferramentas: `livro`, `ler_capitulo`, `procurar` e `selecao`. Só o manuscrito: as notas, as batidas, os rascunhos, a referência e os comentários não têm caminho. Um livro não liberado não diz nem o título.
- **A licença é por livro e deste computador** (`ia.json`, na pasta de configuração), nunca no `livro.json`: copiar o livro, ou levá-lo ao telefone, não a leva junto.
- **O aviso** fica sempre no alto da seção, e a primeira ligação pede para marcar "Entendi". Enquanto há uma IA conectada, a barra de status diz; a primeira conexão da sessão também dá um aviso, para quem esconde a barra. O que foi lido fica numa lista só na memória, sem o texto.
- **As duas formas do MCP:** a de 2026-07-28 (sem o `initialize`) e as de antes. O Claude Code 2.1.358 usou a nova.
- **O que não cobre:** um programa com acesso às pastas da pessoa abre o arquivo do livro por conta própria. O aviso diz isso.

## D-156 · As partes se recolhem no fichário

- **O pedido:** com o *Dustland* em cinco partes e 211 capítulos, a lista não cabia na mão. Só as seções e as cenas se recolhiam.
- **A parte tem a seta das cenas,** e a pasta clica junto com ela (a seta sozinha é pequena). O clique no nome só escolhe a parte, porque o rótulo e a sinopse dependem disso. Pelo teclado, a árvore de sempre: → abre, ← fecha ou sobe do capítulo para a parte, Enter troca. O menu da parte recolhe e expande todas.
- **Recolhida,** ela mostra a soma das palavras; a dica (e o leitor de tela) diz também quantos capítulos. Se o capítulo da tela está dentro, a linha da parte fica marcada.
- **Nada some da mão:** ir a um capítulo de uma parte recolhida a abre, e o Alt+setas também. Um capítulo solto em cima dela entra no fim.
- **O que está recolhido** fica no `Settings.binderClosed`, com as seções: é desta máquina, não do livro. Os ids das partes são únicos entre livros, e o de uma parte apagada sai da lista.
- **Um defeito achado junto:** o painel fechado e reaberto lia as seções fechadas de antes, porque a página memoiza o widget. O `BinderPanel.closed` virou uma pergunta.

## D-157 · A IA sugere, e a pessoa aceita

- **O pedido** (29/12/2026): a escrita da integração com IA entra pela Revisão, e não direto no texto. É a etapa 3 do `docs/IA-PLANO.md`.
- **A ferramenta** é uma só, `sugerir`: troca um trecho, apaga um parágrafo ou põe um novo. Cada troca diz o trecho que está lá (`antes`), e ele tem de aparecer uma vez só no parágrafo: se a pessoa mudou o texto, a sugestão é recusada. Vão todas ou nenhuma, até 100 mudanças e 60 mil caracteres por chamada. Criar, mover, renomear e apagar capítulos ficam de fora.
- **A licença** é outra, por livro, depois da de ler, com uma confirmação. Vale até fechar o Quill ou desligar a integração: fica só na memória. O plano propunha isso, e é o lado seguro; o Francisco ainda pode mudar.
- **Só as palavras que mudaram** ficam marcadas (`suggestions.dart`: a diferença por palavras), para aceitar uma a uma. A alteração é assinada "IA (o programa)", e o que a pessoa digita continua com o nome dela (o `pqk_convert_with` ganhou o autor, que vale só para o documento oculto).
- **O caminho é o do telefone:** o `ChapterSwap` saiu do `phone_apply.dart` (a pausa de 3 s, a aba salva antes, o instantâneo do começo da sessão, "Antes da IA", e a troca sem piscar). A macro `Sugerir` marca num arquivo ao lado.
- **A conferência é o motor:** duas cópias, uma com tudo aceito e outra com tudo rejeitado. A aceita tem de ser o texto pedido, com o resto igual; a rejeitada, o de antes. Senão, o capítulo não troca.
- **O que a sonda mostrou da 24.2,** com sorteios de mudanças contra o motor:
  - aceitar tudo dá o texto certo; o rejeitar é que perde coisas, porque o ODT não guarda bem as marcas em alguns cantos;
  - apagar um parágrafo entre dois de outro estilo troca o estilo na volta: a macro usa a quebra do lado de mesma cara, e sem um vizinho igual a sugestão é recusada;
  - rejeitar o texto posto num parágrafo vazio leva o parágrafo junto: recusado também, e o texto novo vai num parágrafo novo;
  - um parágrafo que fica todo em itálico passa o itálico ao texto riscado: a macro firma antes o que vai sair;
  - o itálico de um espaço ou de uma vírgula na beira de um trecho pode mudar ao rejeitar. Isso passa; numa letra, não;
  - num capítulo comum, 75 de 77 rodadas de várias mudanças passaram; as outras duas foram recusadas pela conferência.
- **O que fica travado:** os parágrafos com nota, link, imagem, tabela ou lista, e os que já têm uma alteração por aceitar (da IA ou da pessoa). O resto do capítulo continua livre. O índice do motor conta os parágrafos apagados por aceitar, e o `PendingDoc` faz a conta.
- **O que isso custa:** o Ctrl+Z do capítulo recomeça do zero, como no telefone, e o telefone só lê um capítulo com alterações por aceitar. A confirmação diz os dois.
- **O aviso** ("A IA sugeriu mudanças em 3 parágrafos de…") tem um "Ver", que abre o capítulo com o painel Alterações. A barra diz "IA conectada: lê e sugere".
- **A memória,** contra a 0.38.0 no mesmo dia (`tool/ab.py`, mediana de 3, com a integração desligada): −1,1 MB depois de rolar e +2,0 MB depois de digitar, dentro do ruído. Com uma IA conectada, não foi medida.

## D-158 · A Revisão em cartões, e a IA com mais ferramentas

- **O pedido** (29/12/2026): o painel Alterações era uma lista sem hierarquia, e quem revisa com a IA pediu mais do que trocar trechos.
- **Uma decisão por cartão** (`review.dart`, funções puras): o motor dá uma alteração por marca. O Quill junta a exclusão e a inclusão coladas numa troca, e as duas pontas de um parágrafo movido, mesmo quando são vários. O par do movido vem do motor (`loext:move-id`, na cópia) ou, num parágrafo curto, do mesmo texto que sai de um lugar e entra em outro. Aceitar ou rejeitar manda o índice de cada parte.
- **O cartão** diz o tipo (com ícone e nome, não só a cor), o que sai e o que entra, o motivo, quem e quando. As cores são tokens de cada tema (`changeSwap`, `changeMove`, `changeFormat`, além das duas de antes).
- **Escolher liga os dois lados:** o clique no cartão destaca o texto na página, e o clique no texto marcado escolhe o cartão. Parar o mouse no texto marcado mostra um resumo com Aceitar e Rejeitar (`ReviewHover`).
- **Mover** é uma mudança do `sugerir` (`mover_para_depois_de`), e vai como apagar e pôr. Só entre lugares de mesma formatação: o novo nasce com a do vizinho.
- **O motivo** de cada sugestão mora no comentário da própria alteração. A macro não o grava pela API (a propriedade não faz nada na 24.2): seleciona o trecho e manda o `.uno:CommentChangeTracking`.
- **`comentar`** põe notas de margem, com a licença de sugerir. A conferência compara o capítulo de antes e o de depois sem os comentários: tem de ser igual. Os comentários da pessoa continuam sem caminho até a IA.
- **`decisoes`** diz o que a pessoa aceitou ou recusou, comparando o pedido com o texto de agora. Até 300 sugestões, só na memória, e somem com a licença.
- **Qualquer estilo do livro** serve para um parágrafo novo, e não só os que o capítulo usa: sem isso, um capítulo novo não ganhava título. O que falta no arquivo vem de outro capítulo pelo `loadStylesFromURL`, sem trocar os que já existem (o `LoadTextStyles` é também o dos parágrafos). O endereço é o Quill que dá.
- **Ler sem o que vai sair:** a cópia do motor (o capítulo da tela) deixa o texto apagado no meio do parágrafo, e a IA lia o velho misturado com o novo. O `hideDeleted` o tira antes de tudo.
- **Os marcadores e os comentários não travam mais o parágrafo para a IA:** os títulos importados têm os alvos do sumário. Ela troca pedaços, e eles ficam; para o telefone, que regrava o parágrafo, seguem travados. Um comentário ocupa um caractere no motor, e o `PendingDoc.inEngine` faz a conta. A conferência confere também que nenhum sumiu.
- **O `procurar`** diz o parágrafo de cada ocorrência e os capítulos que não se leram, e aceita uma parte ou uma lista de capítulos. **O `livro`** aceita uma parte e, com `aberturas`, dá as linhas curtas do começo: o narrador e a data não têm campo no `livro.json`. **O `selecao`** diz o capítulo da tela, mesmo sem seleção.
- **Um defeito da macro achado junto:** um parágrafo novo depois do primeiro e outro no começo, na mesma chamada, saíam trocados. A conferência recusava, e nada se estragava. Dividir um parágrafo deixa o objeto dele na metade de baixo.
- **A memória,** contra a 0.39.0 no mesmo dia (`tool/ab.py`, mediana de 3, com o painel fechado e a integração desligada): −1,3 MB depois de rolar e +2,0 MB depois de digitar, dentro do ruído. Com o painel aberto ou uma IA conectada, não foi medida.

## D-159 · A IA lê os comentários, corrige o que pôs, e diz o que falhou

- **O pedido** (30/12/2026): quatro erros e oito melhorias, do uso real com o *Dustland*. O que não muda: a IA só sugere, a licença é por livro, e o motivo vai ao lado de cada mudança.
- **"O motor não conseguiu marcar" em casos simples** tinha três causas, todas nossas:
  - o motivo de uma alteração é um `<text:p>` dentro do `<office:change-info>`, e contava como um parágrafo apagado: tudo depois dele andava uma linha;
  - a conferência comparava nomes que o motor renumera a cada gravação (`text:change-id`, `loext:marker-style-name`);
  - um capítulo aberto numa aba abre só para leitura em outra vista, e os comandos da Revisão não fazem nada, calados. O `AiWriter` trabalha agora sempre numa cópia ao lado (`_Bench`), nunca no arquivo.
- **A formatação não era a causa.** O pedido descrevia o erro como "`depois` traz um itálico que `antes` não tem". Na 0.40.0, 15 casos de itálico e negrito passam num capítulo limpo; com uma sugestão à espera **acima** do parágrafo, falha tudo, até uma troca só de texto (`integration_test/ai_format_test.dart`, rodado nos dois códigos). Uma mudança só de formatação é um cartão "Formatação", e o motivo diz qual ("→ itálico"). O `decisoes` compara com as marcas, senão a aceita e a recusada eram iguais.
- **Só o que encosta espera:** outra sugestão no mesmo parágrafo vale, se os trechos não se tocam; o vizinho de um parágrafo novo não vem mais "por aceitar". O `PendingDoc` conta o texto apagado e os comentários no meio.
- **Só o comentário aberto segura um parágrafo,** e só para apagar, mover ou mudar o estilo. O resolvido sai junto, e volta se a pessoa rejeitar. Trocar palavras em volta de um comentário nunca o tira.
- **Apagar entre dois de outro estilo:** saem as duas quebras e entra uma. O ODT só guarda a cara do parágrafo que fica no meio do trecho apagado. Com uma quebra só, vale apenas se o estilo cru dos dois é o mesmo. Continuam recusados, com o motivo, o primeiro e o último do capítulo sem um vizinho igual, e o que levaria um marcador.
- **`comentarios`** lê os da margem, da pessoa e da IA, com as respostas. Isso muda a D-155, que os deixava de fora: o Francisco pediu, e o aviso das Preferências passou a dizer que eles vão. Basta a licença de ler.
- **`retirar`** tira sugestões e comentários de IA que ainda esperam; corrigir é retirar e fazer outra. Nunca o que é da pessoa, nem um comentário que ela já respondeu. A conferência exige que o resto fique igual. O que a IA retira não conta como recusa.
- **O id** de uma sugestão é um hash curto do texto dela: não muda quando as outras mudam, e vale depois de reabrir o Quill.
- **Quando um lote falha,** a resposta lista cada pedido que não vale, com o número, o parágrafo e o motivo. Se quem recusa é a conferência, o Quill testa metades até achar a culpada. Continuam indo todas ou nenhuma.
- **`decisoes`** lê do capítulo o que espera, conta como os cartões do painel, mostra só o trecho trocado e filtra por capítulo e por estado.
- **`procurar`** aceita até 20 termos, e só as falas ou só a narração. Fala é o parágrafo que começa com travessão, e cada travessão seguinte alterna com o inciso do narrador; as aspas não contam. A resposta avisa que pode errar num parágrafo mal pontuado.
- **Mudar só o estilo** é apagar e pôr o mesmo texto, porque o motor não registra essa mudança de um jeito que se rejeite. No painel é um cartão só, "Formatação", e o motivo diz o estilo ("→ Carta").
- **O lote** é um nome curto no começo do motivo, `[artigos]`, só lido quando quem assina é uma IA: viaja no arquivo, sem outro lugar para guardar. O painel põe os lotes em cima dos cartões, com aceitar e rejeitar o grupo.
- **Um defeito da D-158 achado junto:** aceitar a primeira marca de uma troca pode resolver a segunda, e o motor, com um número que não existe mais, decide **outra** alteração, a do cursor. O `DocumentController` manda agora uma por vez, e a seguinte só vai se a lista nova ainda a tem.
- **A memória,** contra a 0.40.0 no mesmo dia (`tool/ab.py`, mediana de 7, com o painel fechado e a integração desligada): −1,1 MB depois de rolar e +0,5 MB depois de digitar, dentro do ruído. Com o painel aberto ou uma IA conectada, não foi medida.

## D-160 · As docas do Clássico 97

- **O pedido** (30/12/2026): no Clássico, trocar de painel era abrir o menu Exibir, um submenu e um item. O Francisco pediu uma doca de cada lado, menor que os trilhos do moderno, e escolheu a de ícones entre as duas desenhadas (a outra tinha abas em pé com o nome).
- **A forma:** uma tira de 35 px, contra os 84 px do trilho do moderno, com botões de 28 px só de ícone. São os das barras de ferramentas (`WToggle`): planos em repouso, em relevo com o mouse e afundados com o painel aberto. O nome fica na dica e no leitor de tela, e um risco separa os grupos. Numa janela baixa, a doca rola.
- **À esquerda:** Fichário, Notas, Estrutura, Localizar, Estilos, Comentários e Alterações. **À direita:** Texto, Parágrafo, Página, Imagem e Tabela (com a seleção), e as Batidas num capítulo ou a Ficha numa nota. O trilho do moderno continua sem as duas últimas.
- **O mesmo componente** (Strategy, como nos átomos): o `NavRail` se desenha pelo `ComponentStyle` do tema, e quem abre e fecha é o mesmo código do moderno.
- **O seletor "Texto | Parágrafo | Página" saiu do painel Formatar.** Ele só existia porque o Clássico não tinha trilhos (D-062). Os menus continuam.
- **A página perde 70 px de largura** com as duas docas na tela.
- **A memória,** com o Clássico ligado nas duas builds, contra a 0.41.0 no mesmo dia, em duas séries: depois de rolar, −4,7 MB (mediana de 3) e +3,8 MB (mediana de 4); depois de digitar, +4,9 e +1,2 MB. As rodadas de uma mesma build variam até uns 10 MB, e o sinal troca de uma série para a outra: dentro do ruído.

## D-161 · A Revisão no Quill de bolso

- **O pedido** (30/12/2026): ver, aceitar, rejeitar e editar as sugestões no telefone, e fazer com os comentários o que se faz no computador. O Francisco aprovou o desenho (a página "Revisão" do estudo do bolso) antes do código.
- **Uma fila só,** na ordem do texto, com as sugestões e os comentários abertos: um cartão embaixo, o trecho à vista em cima. Decidir passa à próxima, com "Desfazer" até o computador receber. A lista filtra e decide um lote de uma vez, e no fim o cartão leva ao próximo capítulo com algo por rever.
- **O telefone não muda a cópia do livro.** A decisão fica no diário (`Pending`) e o texto se mostra como se ela já valesse (`reviewedBlocks`). Quem decide no arquivo é o motor, no computador.
- **Quem é uma sugestão** (`ReviewKey`): os números e os ids mudam a cada gravação, então vale o tipo, o autor, a hora, o que sai, o que entra, e a vez dela entre as iguais. Se uma das iguais já foi decidida no computador, não se sabe qual sobrou: a decisão volta como aviso, e nada muda.
- **A conferência decide** (`phone_review.dart`): o que ficou são as mesmas alterações menos as decididas, e aceitar tudo ou rejeitar tudo nas duas cópias dá o mesmo texto. Uma editada só pode diferir no trecho dela. Se um lote não passa, o Quill testa metades, e só a culpada fica de fora.
- **Editar é aceitar com outro texto,** num pedaço só, sem abrir parágrafo. Uma exclusão, um movimento e uma formatação só se aceitam ou se rejeitam.
- **Um comentário novo** leva o parágrafo, o trecho e o lugar dele. O computador procura o parágrafo igual mais perto, o que ainda tem o trecho, ou o mais parecido; sem nenhum, ele volta como aviso, com o texto. Um trecho que passa de um parágrafo fica no primeiro. Apagar leva as respostas junto, como no computador.
- **Os marcadores no mesmo ponto não têm ordem** (consertado em 30/12/2026): os títulos importados têm dois, e o motor os inverte a cada gravação. A conferência recusava toda decisão nesses capítulos. A assinatura do parágrafo (`paragraphs.dart`) põe os vizinhos em ordem; um que suma ou saia do lugar ainda é recusado.
- **O que ainda não foi** se muda e se apaga no próprio diário, sem virar outro pedido.
- **O protocolo não mudou de versão:** a habilidade `revisao` diz se o computador sabe disso. Um antigo não recebe nada que não entenda: as decisões esperam no telefone, e ele diz por quê.
- **Um capítulo com alterações continua só de leitura no telefone** até o computador aplicar as decisões (D-142): o telefone não assina alterações.
- **As contas saíram do desktop** para o pacote comum (`review.dart`), e a cópia de trabalho do `AiWriter` virou o `EngineBench`, que a IA e o telefone usam.

## D-162 · O APK do Quill de bolso sai do GitHub

- **O pedido** (30/12/2026): o APK saía deste computador e ia ao telefone por um link na rede local.
- **Quando:** a versão do app é a do `apps/bolso/pubspec.yaml` (D-128). Quando ela muda na main e os testes passam, o `android.yml` gera o APK e publica a release `bolso-vX.Y.Z`. Sem versão nova, não faz nada, e a "latest" do repositório continua a ser a do desktop.
- **A chave é a que já assina o app instalado,** a de testes deste computador, guardada no segredo `BOLSO_KEYSTORE` (`tool/send-android-key.sh`, uma vez só). Uma chave nova obrigaria a desinstalar, e isso apaga o pareamento e o que ainda não foi ao computador. Ela não serve para a Play Store; se um dia for o caso, o Android deixa trocar de chave.
- **O `tool/build-apk.sh`** serve aqui e no CI, e recusa um APK assinado por outra chave.
- **O `packages.yml`** guarda as três últimas versões do desktop, sem contar as do telefone.
- **O app não procura versão nova:** ele não fala com a internet (D-129). Quem atualiza baixa o APK.

## D-163 · A página do Quill

- **O pedido** (30/12/2026): o endereço do GitHub Pages só servia o APT e o DNF, e a raiz dava 404. O Francisco aprovou o desenho antes do código.
- **Uma página estática** (`site/`): HTML, um CSS e um JS pequeno, sem gerador nem dependência. Sem o JS, ela mostra tudo.
- **Nada se carrega de fora:** as fontes (Gelasio e Roboto, só o alfabeto latino, com as licenças ao lado) vão junto, porque a página promete não ter rastreadores. O `site_page_test` confere.
- **Uma publicação só** (`pages.yml`): o Pages troca tudo a cada vez, então a página e os repositórios saem juntos, com os pacotes vindos das releases. Roda quando sai uma versão do Quill ou do bolso, ou quando a página muda, sem compilar nada. O `packages.yml` ficou com os pacotes. Um pacote que não baixa para a publicação, em vez de sumir do repositório.
- **As versões** entram pelo `tool/build-site.sh`, das últimas releases que têm os arquivos.
- **O QR code** aponta para `/android/`, que leva ao APK mais novo: o desenho dele não muda nunca.
- **As telas** são do próprio Quill, com o LibreOffice de verdade, desenhadas de dentro do Flutter (nunca uma captura da tela). O livro é inventado, "Maré de Inverno": nenhum texto de um livro real vai para a página.

## D-164 · As rodadas de revisão com a IA

- **O pedido** (30/12/2026): sete ajustes e quatro erros, depois de mais de 100 sugestões em 20 capítulos num dia. O que não muda: a IA só sugere e comenta, cada chamada vale inteira ou não vale, e tudo respeita o "só ler".
- **Por que a IA não via o que já existia** (`comentarios`, `retirar`, `lote`): o `psito-quill-mcp` que ela abre fica rodando depois de uma atualização, com a lista velha, e não avisava. Agora ele percebe que o arquivo dele foi trocado (inotify na pasta, só um arquivo inteiro), passa a ser o novo com um `execv` entre duas mensagens, sem soltar a entrada e a saída, e manda o `notifications/tools/list_changed`. Na forma nova do protocolo, a lista vence em 5 minutos, e não em uma hora. Os programas abertos antes desta versão ainda precisam ser reabertos uma vez.
- **`substituir: true`** no `sugerir` (`ai_replace.dart`, contas puras): numa cópia, o motor retira a sugestão antiga, o Quill traduz os pedidos para o texto que ficou, e marca os novos. O `antes` é o texto que a IA lê agora. As outras do mesmo parágrafo ficam, com o motivo delas. A da pessoa nunca sai. Sobre um texto movido, é recusado: retirar e sugerir.
- **`responder_comentario` e `resolver_comentario`** usam a macro do telefone (`Comentarios`). Resolver é só para o que uma IA abriu (qualquer uma, como no `retirar`). A conferência: só aquela conversa muda. Com o id só, o Quill procura o capítulo.
- **`comentarios`** sem o capítulo lê o livro inteiro, e diz a data. **`decisoes`** sem filtro dá só as contas por capítulo. **`procurar`** aceita `formato`, com um texto ou sem: conta a marca do trecho, e não a que vem do estilo.
- **Apagar um parágrafo vazio** já dava com `antes: ""`, mas nada dizia isso, e o `decisoes` o dava como aceito na hora. Agora está no esquema, e o estado sai do que há depois do parágrafo de cima.
- **A sugestão vazia** (`«»`, "sem itálico") era um espaço em itálico no arquivo: a leitura cola a marca na palavra, e a volta parecia uma mudança. A marca de um espaço não conta mais sozinha.
- **O motivo é de cada mudança,** e não do parágrafo (`hunksOf`). Só quando dois pedidos mudam o mesmo pedaço ele leva os dois, com o lote uma vez.
- **O comentário resolvido que ainda segurava:** o motor só diz "modificado" uns 0,4 s depois, e a uma aba que saiu da tela não diz. O Quill não salvava antes, e a IA lia o arquivo com o comentário aberto. Os comandos que mudam o documento sem passar pelo texto marcam na hora (`DocumentController._edits`).
- **A licença de sugerir fica guardada** no `ia.json`. Isso revê a D-157, que a deixava só na memória. Tirar a leitura do livro, ou desligar a integração, leva a licença junto.
- **Um defeito achado junto:** dois parágrafos novos vizinhos, com o mesmo motivo, eram duas marcas no arquivo e uma no motor, que as junta ao abrir. Retirar um levava os dois. O arquivo passa a ser gravado já na forma do motor (`EngineBench.settle`), e a conferência conta as marcas.

## D-165 · A IA ajuda a editar o livro inteiro, e não só o texto de um capítulo

- **O pedido** (31/12/2026): o que faltava ao MCP na fase editorial (mover, reordenar, partir, fundir, batidas, capítulo novo). O Francisco aprovou as cinco partes da sugestão.
- **Propor, e não fazer.** A Revisão do motor não sabe dizer "este capítulo mudou de lugar". Então a IA deixa uma **proposta** (`ai_proposals.dart`), e a pessoa vê o antes e o depois da árvore, com o motivo, em Ferramentas › Propostas da IA ou no aviso da barra. Ela aceita tudo ou nada. A IA vê a resposta em `propostas`, e retira a dela com `retirar_proposta`.
- **A caixa fica no livro** (`propostas.json`), como os lugares: fechar o Quill não perde uma proposta. Das que já têm resposta fica só o estado e o motivo, até 50; à espera, até 20.
- **Os passos** (`structure_plan.dart`, puro): mover, criar uma parte ou um capítulo, renomear, mandar para os rascunhos, partir, fundir e desfazer uma parte. Cada um vale sobre o livro que o anterior deixou, e o que nasce num passo tem um `ref`. O mesmo cálculo serve para conferir, para mostrar e para aplicar. **Apagar um capítulo não existe.**
- **Aplicar é uma Unidade de Trabalho** (`structure_apply.dart`): os textos saem do motor em arquivos ao lado, cada um conferido; depois as abas fecham, os arquivos trocam e o `livro.json` grava uma vez. Se algo falha, volta tudo. Cada capítulo cujo texto muda ganha um instantâneo, e o que sai do livro vai para a lixeira.
  - **Partir** é a macro do telefone (`AplicarParagrafos`), duas vezes, sobre o mesmo arquivo: a cabeça e o resto. A conferência é a mesma (`cameOut`), e a soma dos comentários tem de bater.
  - **Fundir** é a macro `JuntarArquivo` (`insertDocumentFromURL`): cada parágrafo tem de sair igual, com toda a formatação. Sondado na 24.2: o itálico e a lista do fim de um entravam no começo do outro (a macro limpa antes), e **o último parágrafo do que entra perde a formatação direta, e às vezes o estilo**, e **um comentário do primeiro parágrafo se estica até o fim** (e some com o que se apaga lá). Então ele vai com um vazio no começo e dois no fim (`PorVazios`), que saem depois. A quebra de página do começo dele não fica: agora é o meio de um capítulo.
  - A conferência compara o texto sem os comentários, e as conversas à parte (`readApart`): o motor renumera o nome interno de cada comentário ao juntar. Achado com cópias de capítulos importados, que o livro de teste não mostrava.
  - Um capítulo com alterações por aceitar, ou com a Revisão ligada, não se parte nem se junta.
- **Desfazer** fica na memória, e vale enquanto ninguém mexeu na árvore nem nos arquivos que a proposta mudou. O que a pessoa fez depois nos outros capítulos (o status, as batidas) fica.
- **Duas licenças novas por livro**, desligadas: "as batidas e as fichas" e "os rascunhos e a referência". O aviso das Preferências dizia que nada disso ia para a IA: ligar a leitura do manuscrito continua não levando. Sem a primeira, a `estrutura` vem sem batidas nem sinopses, e propor batidas é recusado também de carona num capítulo novo. Tirar a leitura leva todas.
- **`diagnostico`** (`ai_diagnosis.dart`): as contas são do Quill, num isolate: tamanho, frases de 40 palavras ou mais, proporção de falas, e as palavras que voltam três vezes em 60. São pistas; as comuns do português e do inglês não contam.
- **`comparar_versoes`** compara o texto de agora com um instantâneo, por parágrafo.
- **De fora:** a IA compilar, mudar os estilos do livro inteiro, e aceitar uma proposta pelo telefone (veio na D-166).
- **"Mostrar tudo"** nos cartões de comentário, de alteração e no motivo (`ExpandableText`): um texto longo se lê inteiro sem sair do painel.

## D-166 · Responder às propostas da IA pelo telefone

- **O pedido** (31/12/2026): aceitar as propostas do D-165 no Quill de bolso, que só mostrava as sugestões da Revisão.
- **Só o computador aplica.** O telefone mostra o motivo e o que muda, guarda a resposta e a manda; a conferência, o instantâneo e o tudo ou nada são os do D-165. O telefone calcula o antes e o depois com o mesmo `planBook`, sobre a cópia dele: por isso o `structure_plan.dart` e a forma de uma proposta (`proposals.dart`) moram agora no `psito_quill_book`.
- **Fora do pacote do texto.** Uma resposta pode esperar o livro abrir no computador, e o texto não espera por ela. São dois pedidos novos do canal (`propostas` e `decidir`), atrás da `ability` `propostas`: um aparelho mais velho não os vê. O `propostas.json` não entra na lista de arquivos do livro, porque um telefone antigo recusaria o livro inteiro.
- **O livro tem de estar aberto no Quill.** Reorganizar passa pelas abas e pelo motor. Fechado, a resposta espera no telefone, que diz isso; quando o livro abre, a marca da espera muda (`stateMark`, `nudge`), e o telefone com o app aberto se acerta na hora.
- **O texto entra antes.** Enquanto há algo escrito no telefone que o computador não juntou, nenhum "aceitar" vai: partir ou juntar o capítulo tiraria o texto do lugar.
- **No computador, nada pergunta e nada pisca** (`calm`): espera-se a pausa da digitação, a aba com texto por salvar se salva antes, e a troca é a do D-145. Quem escreve não perde uma letra. O aviso é o de sempre, "Veio do telefone".
- **Repetir é seguro:** uma proposta que já tem resposta fica como está, mesmo que a pessoa a tenha desfeito no computador.
- **O que não valeu volta a perguntar,** com o motivo no cartão: o livro mudou, há alterações por aceitar, ou o texto não sairia inteiro. Ocupado, o telefone tenta de novo sozinho.
- **Voltar atrás** vale até a resposta ir. Depois, o desfazer é no computador.
- **O telefone vê as propostas de um livro que já vai para ele.** Isso não abre nada para a IA: as licenças dela são outras.

## D-167 · Os detalhes do fichário se recolhem

- **O pedido** (31/12/2026): com uma sinopse comprida e os rascunhos abertos, o painel ficava apertado, com umas cinco linhas de capítulos.
- **A causa:** o status, o rótulo e a sinopse eram fixos no pé do painel, cada um com um título, e a sinopse crescia até 7 linhas. O espaço saía sempre da árvore.
- **Agora são a seção Detalhes,** com o mesmo cabeçalho das outras. Fechada, a altura é dos capítulos, e a escolha fica no `Settings.binderClosed`. Ela começa aberta: quem usa a sinopse não a perde de vista.
- **Sem um título para cada um:** os botões e as cores já dizem o que são, e o nome segue na dica e no leitor de tela.
- **A sinopse** mostra até 3 linhas (o resto rola) e cresce até 7 enquanto se escreve nela.
- **O item escolhido** continua à vista quando os detalhes ou uma seção abrem e a árvore encolhe.

## D-168 · Os avisos no canto, e o painel Notificações

- **O pedido** (1/1/2027): o aviso era um `SnackBar` largo no rodapé, por cima de onde se escreve. O Francisco quis o canto superior direito e um painel que os guarda até o app fechar.
- **Um centro só** (`NoticeCenter`, Mediator, `lib/src/notices/`): os fluxos publicam por ele (o `FlowScope.notices`), e a tela lê. Nenhum `SnackBar` no app.
- **O aviso** (`NoticeToast`) fica embaixo da faixa, à direita, com 320 px. Não toma o foco. Some em 5 s (8 s com um botão) e espera com o mouse por cima. Só o último comum aparece: não fazem fila.
- **Uma falha fica até a pessoa fechar** (no máximo duas na tela). A de salvar sai sozinha quando o mesmo arquivo salva. Antes, uma falha ao salvar só mudava o texto da barra de status, e trocar de aba a apagava.
- **Nada volta ao reabrir o app:** o que não foi salvo já tem a pergunta ao sair e a cópia de recuperação (D-073), e o que espera resposta mora na Revisão e nas Propostas. O aviso só aponta.
- **O painel** abre pelo sino (na faixa, e na ponta da barra de menus do Clássico) ou por Exibir › Painéis. É uma gaveta por cima do que houver à direita: a página não muda de largura, e nenhum ladrilho é pedido de novo. O Esc fecha.
- **Os repetidos viram um,** com a conta e a hora do último. Guarda 50, só na memória; ao passar disso, as falhas são as últimas a sair.
- **A barra de status continua** com o "Salvo" (que não vira aviso) e com os resultados do que a pessoa pediu ("Exportado…"). Esses vão ao painel sem aparecer no canto; com a barra escondida, aparecem.
- **Um botão que envelhece não fica:** o "Desfazer" de uma batida só vale no canto, e os botões saem quando o livro fecha.
- **No zen,** só as falhas aparecem; o resto espera no painel.
- **Medido** (`tool/ab.py`, mediana de 3): a memória não cresceu (−3 MB com o capítulo, dentro do ruído). Abrir: 486 ms antes e 497 ms depois (10 rodadas de cada; as duas versões têm aberturas de ~1 s de vez em quando).

## D-169 · O sinal do acerto, no telefone

- **O pedido** (1/1/2027): um ícone de sincronização animado na barra de cima de quem escreve no bolso.
- **Ao lado das palavras, só ao escrever** (`sync_mark.dart`). Lendo, continua o silêncio do D-139, que esta decisão revê só aqui.
- **Os estados:** um visto (tudo no computador), as setas paradas (guardado no telefone ou a caminho), as setas girando (o computador atendeu), as setas riscadas (a última tentativa não o achou: outra rede, ou o Quill fechado; sem a cor de erro, porque fora de casa é normal) e o sinal de problema, na cor de erro (o que não passa sozinho: disco, pareamento, versão).
- **Procurar o computador não gira.** Longe de casa o telefone tenta a cada pausa, e o sinal diria que algo vai quando nada vai. Se foi a pessoa que tocou, gira.
- **Um acerto dura um instante:** a volta começada vai até o fim, senão seria um piscar. Parado, não pede quadros. Com "reduzir movimento", só muda a cor.
- **O toque** sincroniza na hora, sem fechar o teclado, e só fala se não deu certo. No sinal de problema, abre a tela do computador.
