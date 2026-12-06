# Ajustes do uso · Etapa 11 (a janelinha de inicialização)

Plano de execução para um agente implementar, testar e revisar a Etapa 11. Escrito em 06/12/2026, sobre o commit `2fb97c5` (`main`). As linhas citadas podem ter andado. Segue o molde dos `docs/AJUSTES-ETAPA9.md` e `ETAPA10.md`.

Esta etapa não tem motor novo nem comando `.uno:`: é a casca GTK (`linux/runner/`), um pouco de Flutter e arte. Não há sondas do `lok_script`; no lugar delas, a Fase 1 mede o arranque.

## Contexto

Ideia do Francisco (05/12/2026): "a janelinha de inicialização, tipo o que o Office tinha" (o estilo do Office 2007). Ele acha divertido. Hoje, ao abrir o Quill, a pessoa não vê nada até o primeiro quadro do Flutter, e depois vê a tela inicial com o motor ainda ligando.

**Decidido com o Francisco:**
- **Arte original.** A pena do Quill e o nome. Nada que imite a do Office.
- **Segue a família do tema** (D-105). No Clássico 97, ela tem o jeito dos anos 90 (bisel, cinza, barra de progresso em blocos). Nas outras, o jeito moderno.
- **Não atrasa a abertura de propósito.** Aparece enquanto o motor liga e some no `KitReady`. Se o motor ligar rápido, ela some rápido; não há tempo mínimo.
- **Respeita o "reduzir movimento"** (`Settings.reduceMotion`): sem animação, só o quadro parado.
- **Não rouba o foco** da janela, nem do teclado de quem usa.
- **Quase não usa RAM** e some da memória depois de sumir (nada de imagem guardada).
- **A auditoria de acessibilidade** (Etapa 12) cobre a janelinha.

## As causas e as dúvidas

### Onde está a espera?

A janela principal só aparece no primeiro quadro (`first_frame_cb`, `my_application.cc:18`). Antes dele passam: o processo, a VM do Dart, o `main()` (as preferências, o perfil do LibreOffice) e o primeiro `runApp`. Depois dele ainda passa o `KitReady`, que é o motor ligando (`main.dart:99`).

Não se sabe, em números, quanto cada trecho leva. **A Fase 1 mede** (a mediana de 5 arranques a frio e 5 a quente):
- do `exec` ao primeiro quadro;
- do primeiro quadro ao `KitReady`;
- do `KitReady` à tela inicial pintada.

### As duas formas, e a escolha

| Forma | Vantagem | Custo |
|---|---|---|
| **A. Janela GTK própria**, mostrada no `activate`, antes do Flutter | Aparece na hora, cobre o arranque da VM | Desenhada em C (cairo e GdkPixbuf); não conhece a família do tema (as preferências são do Dart) |
| **B. Um quadro do Flutter** dentro da janela, até o `KitReady` | Usa os tokens e a família do tema, acessibilidade do Flutter | Só cobre o trecho depois do primeiro quadro |

**Regra de escolha (a Fase 1 aplica):**
- se do `exec` ao primeiro quadro leva **menos de 400 ms**, a forma **B** basta (a janela já é rápida);
- se leva mais, a forma **A** entra para cobrir esse trecho, lendo a família do `settings.json` direto em C (um `g_key_file` não serve: é JSON; uma leitura mínima da chave `temaFamilia`, ou então uma arte neutra), e a **B** cobre o resto.

A recomendação, antes de medir, é **B**, por ser a que obedece aos tokens e à regra "nenhuma cor literal fora dos tokens". Se a medição mandar a A, a arte dela é neutra (escura, sem família) para não duplicar tema em C.

## O desenho (forma B; a A só se a medição pedir)

- **`SplashScreen`** (organismo, `lib/src/ui/organisms/splash_screen.dart`): a pena, o nome, a versão e uma faixa de progresso. Lê só o `QuillTokens.of(context)`. A arte da pena é um `CustomPainter` (vetor, sem imagem), para não guardar bitmap.
- **O estado vem do `DocumentController.kitStatus`** (`starting`, `ready`, `failed`). A tela fica enquanto for `starting`. No `failed`, ela dá lugar à tela de erro que já existe.
- **A faixa de progresso:** o motor não diz quanto falta, então é uma faixa indeterminada. No Clássico 97, blocos que correm; nas outras, um fio. Com o `reduceMotion`, ela fica parada com o texto "Abrindo o motor…".
- **O texto** vai para os `.arb` (`app_pt.arb`, `app_en.arb`). O nome e a versão leem do pacote (a versão que o app já mostra no "Sobre").
- **A saída:** some no `KitReady` com um esmaecer curto (`QuillMotion`, que o `reduceMotion` zera).
- **A janela:** a forma B não muda a janela. Se a A entrar, a janelinha é uma `GtkWindow` sem borda (`GTK_WINDOW_POPUP` não, para não fugir do gerenciador: `gtk_window_set_decorated(FALSE)`, `set_type_hint(SPLASHSCREEN)`, `set_accept_focus(FALSE)`, `set_focus_on_map(FALSE)`), destruída no primeiro quadro.
- **A tela de abertura e o `--bench`:** o `--bench` não mostra o splash (mede o pior caso do motor e não deve desenhar a mais). Os testes de integração também não (o `PSITO_QUILL_TESTE_SEM_FOCO` já cobre o foco; o splash fica fora por um parâmetro).

## Como trabalhar (vale para todas as fases)

Como nas etapas anteriores:
- testes primeiro (vermelhos), código depois;
- `flutter analyze` depois de editar Dart;
- nenhuma cor nem tamanho de letra literal fora de `lib/src/ui/tokens/`;
- nenhum texto de quem usa no código;
- a memória é medida com o `tool/bench.sh` e o `tool/ab.py` (mediana de 3). **Teto: +2 MB.** O splash some e não deixa nada;
- **nunca** mexer no mouse ou no teclado da sessão do usuário, nem capturar a tela. Para ver o splash, um teste de widget com `RepaintBoundary.toImage` gravando PNG (como na correção dos botões de cor);
- `docs/DECISOES.md` ganha o **D-108**.

## Fase 0 · A linha de base

- `git status` limpo, `flutter analyze` e `./test.sh` verdes.
- Memória a frio e a quente com o `tool/bench.sh` (mediana de 3), guardada em `build/medicoes/`.

## Fase 1 · A medição do arranque

- Um arranque instrumentado (só em desenvolvimento, sem log gravado: a saída vai à tela, não a arquivo): tempos do `exec`, do primeiro quadro, do `KitReady` e da tela inicial.
- Aplicar a regra de escolha (A ou B) e **escrever a decisão** nos Resultados antes de seguir.
- Parada: se a medição disser que o arranque já leva menos de ~300 ms até a tela inicial pintada, o splash não tem o que cobrir. Parar e perguntar ao Francisco, que pode querer o splash mesmo assim, só pela graça.

## Fase 2 · Os testes (vermelhos)

- `splash_screen_test.dart` (widget):
  - aparece com `kitStatus == starting` e some com `ready` (a tela inicial fica);
  - com `failed`, não fica na frente da tela de erro;
  - com `reduceMotion`, nenhum `AnimationController` corre (`tester.hasRunningAnimations` é falso);
  - tem um `Semantics` com o nome do app e "abrindo o motor", e não rouba o foco (`FocusScope` sem `autofocus`);
  - cada família e cada modo desenham sem erro (a Clássico 97 com bisel).
- `theme_families_test` já exige as duas variantes; o splash entra no inventário de "tudo lê os tokens" (`tokens_test`).
- `ui_rules_test`: o splash não usa botão do Material.
- Um teste de que o `--bench` não monta o splash.

## Fase 3 · O organismo e a arte

- `SplashScreen` e o painter da pena. A pena é desenhada em vetor a partir do `icon.svg` (os mesmos traços, simplificados), e a faixa de progresso.
- Conferir a imagem num teste de captura (só na pasta do scratchpad), nos temas Moderno claro, Moderno escuro e Clássico 97, **e olhar as três imagens**.

## Fase 4 · A ligação ao arranque

- Montar o splash no `QuillApp` enquanto `kitStatus == starting` e a janela não tiver documento; tirar no `KitReady`.
- Se a Fase 1 mandou a **A**: a `GtkWindow` em `my_application.cc`, destruída em `first_frame_cb`.
- O `PSITO_QUILL_TESTE_SEM_FOCO` e o `--bench` ficam sem splash.

## Fase 5 · A integração

- `./test.sh --integracao`, com o splash desligado nos testes (parâmetro).
- Memória e arranque medidos de novo e comparados com a Fase 0: **o tempo até a tela inicial não pode crescer** (o splash não pode atrasar o motor); a memória, no máximo +2 MB.

## Fase 6 · Fechar

- `D-108` em `docs/DECISOES.md`, `docs/ARCHITECTURE.md` se a tabela de padrões pedir, `CLAUDE.md` (uma linha sobre o splash), a memória do projeto.
- Revisão cética (abaixo).

## A revisão cética

1. O splash atrasa o `KitReady` ou a tela inicial, mesmo um pouco? (Comparar os tempos da Fase 1 e da Fase 5.)
2. Ele fica preso se o motor falha ou não responde?
3. Ele toma o foco ou a tecla de quem já está digitando em outra janela?
4. Ele ignora o "reduzir movimento" em algum quadro?
5. Há cor, tamanho de letra ou texto literal fora dos tokens e dos `.arb`?
6. A arte copia o Office? Deve ser a pena e o nome do Quill, só.
7. Algum teste existente mudou além do necessário?

## Arquivos que mudam

- Novos: `lib/src/ui/organisms/splash_screen.dart`, `test/widget/splash_screen_test.dart`, `docs/AJUSTES-ETAPA11.md` (este).
- Mudam: `lib/src/app.dart` (a vaga do splash), `lib/l10n/app_pt.arb` e `app_en.arb`, `docs/DECISOES.md`, `CLAUDE.md`.
- Só se a forma A for a escolhida: `linux/runner/my_application.cc`.

## Pontos de parada

- A memória acima de +2 MB.
- O tempo até a tela inicial maior que o da linha de base.
- Um teste existente que muda além do necessário.
- A medição da Fase 1 dizendo que o arranque já é curto (perguntar).

## Resultados

- **Fase 1 (a medição):** release, 5 arranques. `exec` → `main()`: ~430 ms; → primeiro quadro: ~630 ms (616 a 674); → `KitReady`: ~720 ms (687 a 887). O motor leva só 70 a 200 ms depois do primeiro quadro. A regra deu a forma **A** (o primeiro quadro passa de 400 ms). A parada "arranque curto demais" não valeu: o arranque até a tela inicial é de ~720 ms.
- **Desvio do plano:** a forma B (o quadro do Flutter até o `KitReady`) não foi feita. Ela cobriria só 70 a 200 ms. A janelinha nativa fecha no primeiro quadro.
- **Feito:** `linux/runner/splash.cc` e `splash.h`, ligados em `my_application.cc` e no `CMakeLists.txt`; o ícone de 128 px entrou no `pubspec.yaml`; `test/unit/splash_asset_test.dart`.
- **Conferido sem tocar na tela do usuário:** pelo `wmctrl -lG`, a janela de 420×240 aparece ~210 ms depois do `exec`, e a de 1280×720 toma o lugar dela em ~680 ms. Com `PSITO_QUILL_TESTE_SEM_FOCO=1`, nenhuma janela aparece em 250 ms.
- **Memória:** 394,8 MB contra 394,6 (+0,2 MB).
- **Não conferido à mão:** a aparência da janelinha (não se captura a tela), e o Wayland, onde o gerenciador pode ignorar o `SPLASHSCREEN` e o posicionamento central.
