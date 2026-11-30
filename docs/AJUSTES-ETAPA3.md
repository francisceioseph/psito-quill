# Ajustes do uso · Etapa 3 (C3, M1, M2: o colar)

Plano de execução para um agente (Sonnet) implementar, testar e revisar o C3, o M1 e o M2 do `docs/AJUSTES-USO.md`. Escrito em 30/11/2026, sobre o commit `d52f108`; as linhas citadas podem ter andado. Segue o molde do `docs/AJUSTES-ETAPA1.md` e do `docs/AJUSTES-ETAPA2.md`.

## Contexto

**O que a Etapa 2 já fez.** O C1 era, na verdade, um colar entre abas. O D-098 trocou a área de transferência do LOK por duas macros do perfil:
- copiar e recortar guardam a seleção (`Copiar`: `getTransferable`);
- colar o que o Quill copiou a insere (`Colar`: `insertTransferable`), em qualquer aba, mesmo com a origem fechada.

Então **colar vários parágrafos de uma aba do Quill em outra já funciona**, com os estilos. O que sobra do C3, do M1 e do M2 é a **área do sistema**:

| Item | O que falta |
|---|---|
| C3 | Os vários parágrafos que vêm **de fora** (navegador, LibreOffice, e-mail) entram como texto simples: sem negrito, sem títulos, sem listas. Falta também um teste que prove que a formatação vai de uma aba à outra. |
| M1 | O Ctrl+V de fora perde a formatação: o `Clipboard` do Flutter só lê e escreve o `text/plain`. Na volta, o que se copia no Quill chega ao LibreOffice ou ao e-mail sem formatação. |
| M2 | Não existe o Ctrl+Shift+V (colar só o texto). |

**O caminho de hoje** (`lib/src/document/document_controller.dart`, perto da linha 1784):
- `copy()` chama a macro `Copiar` e pede a seleção em texto (`requestTextSelection`). Quando o `TextSelectionContent` chega (perto da linha 2277), o texto vai para a área do sistema pela porta `TextClipboard` (`text_clipboard.dart`), e fica guardado em `_lastCopied`.
- `paste()` lê o texto da área do sistema. Se ele é igual ao `_lastCopied`, chama a macro `Colar`; se não, `kit.pasteText(text)`.

### Os defeitos da mesma classe achados na investigação

Todos vêm de o Quill não saber, de verdade, quem é o dono da área do sistema:

1. **O falso "veio do Quill".** O Quill compara o texto, não o dono. Copie "Capítulo 1" no Quill e depois "Capítulo 1" em negrito num navegador: o Ctrl+V cola a seleção velha do Quill.
2. **A corrida entre copiar e colar.** O texto só chega à área do sistema quando o `TextSelectionContent` volta do motor. Um Ctrl+C seguido logo de um Ctrl+V lê a área antiga e cola a cópia anterior.
3. **O `_awaitingCopy` pega qualquer seleção.** Qualquer outro pedido de `requestTextSelection` (o M4 da Etapa 5 vai querer um) seria tratado como uma cópia e sobrescreveria a área do sistema.
4. **Copiar uma imagem sozinha não cola.** Com uma imagem selecionada, o texto vem vazio: a macro guarda a imagem, mas a área do sistema não muda, e o colar não a reconhece.
5. **Fechar o Quill leva a cópia junto.** Nada pede ao gerenciador de área de transferência que guarde o que foi copiado.
6. **Privacidade: o HTML de fora pode trazer `<img src="https://…">`.** Se o filtro HTML do LibreOffice buscar a imagem, colar uma página da web faz um acesso à rede, contra a regra "sem rede". A Fase 1 sonda isso.
7. **O texto de fora com `\r\n`** (Windows, alguns e-mails) pode virar parágrafos vazios entre os parágrafos. A Fase 1 sonda isso.

## O desenho

**A ideia central: o plugin é o dono da área do sistema.** O `GtkClipboard` sabe quem é o dono e avisa quando outro programa toma a área. Isso troca a comparação de texto por um fato.

### Copiar (o motor e o GTK, sem o Dart no meio)

1. O Dart chama a macro `Copiar` (como hoje) e o `pqk_clipboard_copy()` (novo).
2. Na thread do kit, o `LokEngine::copySelection(done)` lê a seleção em `text/html` e em `text/plain;charset=utf-8` (`getTextSelection`). Depois chama `done(html, text)`.
   - O `done` é um callback, porque o `core/` não conhece o GTK.
3. O plugin leva o par para a thread principal (`g_idle_add`, como o `pqk_pick_save`) e faz o `gtk_clipboard_set_with_data`:
   - os alvos são o `text/html` e os de texto (`gtk_target_list_add_text_targets`);
   - um objeto dono próprio (`g_clipboard_owner`);
   - o `gtk_clipboard_set_can_store`, para o gerenciador guardar a cópia quando o Quill fechar (o defeito 5).
4. O `clear_func` solta o HTML e o texto quando outro programa toma a área.

**Por que pedir o HTML na hora de copiar,** e não quando outro programa pede:
- o `get_func` do GTK é síncrono, na thread principal, e esperar a thread do kit (que pode estar ocupada por segundos) congelaria a janela;
- a seleção pode ter mudado entre o copiar e o colar.

**A memória:** o plugin guarda uma cópia do HTML e do texto, só enquanto o Quill é o dono. A cópia é solta quando outro programa copia.

### Colar

1. O Dart chama o `pqk_clipboard_read(rich)`.
2. O pedido entra **na fila do kit** e, de lá, vai à thread principal. A fila do kit e a fila do `g_idle` são as duas FIFO, então um colar logo depois de um copiar lê a cópia nova (o defeito 2).
3. Na thread principal:
   - se o dono é o Quill, a resposta é `quill` e o texto guardado;
   - se não, `gtk_clipboard_request_targets`, e depois o melhor alvo: o rico se `rich` (a ordem sai da Fase 1), senão o texto.
4. A resposta é o `PQK_EVENT_CLIPBOARD_READ = 10014`, com o payload `"<origem>\n<mime>\n<dados>"`:
   - a origem é `quill`, `fora` ou `vazio`;
   - o mime é `text/html`, `text/rtf` ou `text/plain;charset=utf-8`.
5. O HTML de fora passa por uma regra pura em C++, `clipboardToUtf8` (em `core/clipboard_bytes.{h,cc}`):
   - converte o UTF-16 com BOM para UTF-8 (o Firefox já mandou assim);
   - tira o BOM do UTF-8 e os zeros do fim.

### Decidir o que colar (o Dart)

**A porta.** O `TextClipboard` dá lugar a uma porta mais rica, a `SystemClipboard` (Ports & Adapters, como o `FileDialogs`). Ela fica em `lib/src/document/system_clipboard.dart`:

```dart
/// A área de transferência do sistema, de que o plugin é o dono quando o Quill copia.
abstract interface class SystemClipboard {
  /// Põe a seleção do documento ativo na área do sistema, com o HTML e o texto.
  void copySelection();
  /// O que está na área. Com [rich], o formato mais rico que o motor cola.
  Future<ClipboardContent> read({required bool rich});
}

sealed class ClipboardContent {}
class QuillCopy extends ClipboardContent { final String text; }        // o Quill é o dono
class ForeignRich extends ClipboardContent { final String mime, data; }
class ForeignText extends ClipboardContent { final String text; }
class EmptyClipboard extends ClipboardContent {}
```

**Os dois adaptadores:**
- `KitSystemClipboard`, sobre o `QuillKit`, no molde do `KitFileDialogs` (`lib/src/files/file_dialogs.dart`, perto da linha 232). A diferença: uma **fila de `Completer`s**, não um `firstWhere`, para dois colares seguidos não receberem a mesma resposta.
- `MemoryClipboard`, para os testes, com o dono simulado (`copySelection` marca o Quill como dono; `setForeign(...)` simula outro programa).

**A decisão é uma função pura** (Strategy por função, como o `RecentFiles.normalize` da Etapa 1), em `lib/src/document/paste_plan.dart`:

```dart
sealed class PasteAction {}  // PasteQuillCopy, PasteRich(mime, data), PastePlain(text), PasteNothing
PasteAction pasteActionFor(ClipboardContent content, {required bool plainOnly});
```

| Conteúdo | Ctrl+V | Ctrl+Shift+V |
|---|---|---|
| `QuillCopy` | `PasteQuillCopy` (a macro `Colar`) | `PastePlain(text)` |
| `ForeignRich` (HTML) | `PasteRich(mime, sanitizePastedHtml(data))` | não acontece (pede-se `rich: false`) |
| `ForeignText` | `PastePlain(normalizeNewlines(text))` | o mesmo |
| `EmptyClipboard` | `PasteNothing` | o mesmo |

**As duas regras puras de texto,** em `lib/src/document/paste_text.dart`:
- `sanitizePastedHtml`: tira `<script>`, `<style>`, `<link>`, `<iframe>` e `<object>`. Tira também o `src` e o `srcset` das `<img>` com `http`, `https`, `ftp` ou `//`, e os `url(http…)` do CSS. As `<img>` com `data:` ficam, e a formatação fica. Ela só entra se a Fase 1 mostrar que o motor busca a rede, ou se não der para provar que não busca. Na dúvida, entra: é a regra da privacidade.
- `normalizeNewlines`: `\r\n` e `\r` viram `\n`. Ela só entra se a Fase 1 mostrar parágrafos a mais.

**O `DocumentController` fica mais simples:**
- `copy()`: `kit.uno(quillMacro('Copiar'))` e `clipboard.copySelection()`.
- `cut()`: o mesmo, mais o `.uno:Delete`. A ordem na fila do kit garante que a seleção é lida antes do corte.
- `paste()` e `pastePlain()`: leem a área, chamam o `pasteActionFor` e despacham a ação.
- Saem o `_lastCopied`, o `_awaitingCopy` e o `case TextSelectionContent` do `_onEvent`.
- O `requestTextSelection` e o `TextSelectionContent` ficam na porta do kit, para o `lok_script` e para o futuro M4.

### O M2: colar só o texto

- O comando `CommandIds.pastePlain = 'editar.colarSemFormatacao'`, com o rótulo `commandPastePlain` nos dois `.arb` e o ícone `Symbols.content_paste_go_rounded` (ou o que o Material Symbols tiver de mais próximo).
- O atalho é o `_both(_ctrl(LogicalKeyboardKey.keyV, shift: true))`, e o `canRun` é o `editable`.
- Ele entra no menu Editar (`menus.dart`), depois do Colar, e no menu de contexto (`engine_context_menu.dart`). A paleta pega sozinha.
- **Na faixa não entra nesta etapa.** O "menu do botão Colar" pede um botão dividido novo, que é o mesmo do M3 (as opções de colar, na Etapa 6). Registre isso no AJUSTES-USO.
- O texto entra com o estilo do parágrafo do cursor (é o `paste` de `text/plain` do LOK).

## Como trabalhar (vale para todas as fases)

- **BDD e TDD:** cada cenário (Dado / Quando / Então) vira um teste com o nome do cenário, em português. O teste falha primeiro, pelo motivo certo, e você anota a mensagem. Só então vem o código.
- **Ao fim de cada fase:** `flutter analyze` sem avisos, `./test.sh` verde e o entregável conferido. Diga em uma ou duas linhas o que fechou.
- **Regras do CLAUDE.md, sem exceção:**
  - o LOK só pela thread do kit, o GTK só pela thread principal;
  - nunca `xdotool`, nunca captura de tela;
  - depois de mudar o `quill_kit_api.h`, rode `dart run ffigen --config ffigen.yaml` em `packages/psito_quill_kit`;
  - textos visíveis só nos `.arb`;
  - testes em cópias dos documentos;
  - sem rede: o servidor da sonda da Fase 1 escuta só em `127.0.0.1`;
  - commit só quando o Francisco pedir.
- **A integração mexe na área de transferência do Francisco.** Os testes copiam e colam de verdade. Avise antes de cada rodada, junto com o aval para abrir a janela.
- **Os números de decisão:** o AJUSTES-USO previa o D-098 para o colar, mas ele já foi usado na Etapa 2. Esta etapa registra o **D-099**.

## Fase 0 · A linha de base

**Entregável:** a tabela "Antes" de "Resultados" preenchida.

1. `git status` limpo.
2. `flutter analyze` e `./test.sh`: anote quantos testes passam.
3. `tool/bench.sh` três vezes: anote a mediana do RSS.
4. Leia o D-029 (a sonda), o D-090 (as macros), o D-096 (a janela do plugin, o molde do GTK) e o D-097 e o D-098 (o colar) no `docs/DECISOES.md`.

## Fase 1 · As sondas no motor (D-029)

Antes de escrever código de produção, pergunte ao motor. Cada resposta abaixo muda o desenho.

**O `lok_script` ganha um passo,** documentado no cabeçalho:
- `pastefile <mime> <arquivo>`: cola o conteúdo do arquivo no mime pedido (o `paste` do LOK).

Os dados ficam em `packages/psito_quill_kit/linux/tools/roteiros/dados/` (novo). São HTML e RTF pequenos, escritos à mão para imitar cada origem:
- o LibreOffice, com `<p>`, `<b>`, `<h1>` e `<ul>`;
- um navegador, com o `<meta charset>`, um `<span style="font-weight:bold">` e uma `<img src="http://127.0.0.1:8765/x.png">`;
- um texto com `\r\n`.

**Os roteiros** ficam em `linux/tools/roteiros/c3-*.txt`. A conferência é pela seleção (`selectall` e `selas text/html`) ou pela contagem de parágrafos do motor.

| Roteiro | Pergunta | O que anotar |
|---|---|---|
| `c3-html` | O `paste` de `text/html` mantém os 3 parágrafos, o negrito, o título e a lista? | quantos parágrafos; o negrito sim ou não; os estilos de parágrafo |
| `c3-rtf` | E o de `text/rtf`? | o mesmo; qual dos dois é melhor (é a ordem de preferência) |
| `c3-texto` | O `text/plain` com `\n` vira parágrafos? E com `\r\n`? | os parágrafos em cada caso (o defeito 7) |
| `c3-rede` | Colar o HTML com a `<img src="http://127.0.0.1:8765/…">`: o motor busca? Suba antes um `python3 -m http.server 8765 --bind 127.0.0.1` numa pasta vazia do scratchpad, e conte os pedidos no log dele. | o número de pedidos (o defeito 6); se o colar demora ou trava |
| `c3-selecao` | O `getTextSelection` de `text/html` de um capítulo inteiro (uma cópia de um capítulo do Dustland): o tamanho e o tempo | os bytes e os ms (a memória e a latência do copiar) |
| `c3-imagem` | Com uma imagem selecionada, o `getTextSelection` de texto e de HTML devolvem o quê? | os bytes; se o HTML traz a imagem |
| `c3-desfazer` | Depois da macro `Colar` (o roteiro precisa de uma cópia do perfil do Quill com as macros, como os `c1-*`), um Ctrl+Z desfaz o colar inteiro? E depois do `paste` de HTML? | quantos Ctrl+Z |

**Os portões de decisão:**
- se o `c3-rede` mostrar **algum** pedido, o `sanitizePastedHtml` é obrigatório, e o roteiro vira o teste vermelho dele;
- se mostrar zero, ele entra mesmo assim, só para o `http(s)`, com o porquê no D-099: outra versão do LibreOffice pode buscar;
- se o HTML **e** o RTF perderem os parágrafos, **pare e fale com o Francisco**: o desenho do colar rico de fora muda.

**Entregável:** a tabela "Sondas" de "Resultados" preenchida, os roteiros e os dados no repositório, e a ordem dos formatos ricos decidida.

## Fase 2 · As regras puras (C++ e Dart)

| Cenário | Onde |
|---|---|
| `clipboardToUtf8`: UTF-8 puro passa igual; o UTF-8 com BOM perde o BOM; o UTF-16LE com BOM vira UTF-8 (com acento); o UTF-16BE também; zeros no fim saem; o vazio fica vazio | `linux/core/clipboard_bytes.{h,cc}` (novos), `linux/test/clipboard_bytes_test.cc` (novo), registrado no CMake dos testes nativos |
| `pickRichTarget`: entre os alvos oferecidos, o primeiro da ordem da Fase 1; nenhum rico dá vazio | o mesmo |
| `pasteActionFor`: as oito células da tabela do desenho | `test/unit/paste_plan_test.dart` (novo) |
| `sanitizePastedHtml`: o `<img src=http>` perde o `src`; o `data:` fica; o `<script>` some; o negrito, o `<h1>` e a lista ficam; o `srcset` e o `url()` do CSS somem; maiúsculas e aspas simples também | `test/unit/paste_text_test.dart` (novo) |
| `normalizeNewlines`: `\r\n`, `\r` e `\n` misturados | o mesmo |

**Entregável:** os testes verdes, e as funções com um comentário de uma linha sobre o porquê.

## Fase 3 · O nativo: a área do sistema no plugin

1. **`quill_kit_api.h`:**
   - o `PQK_EVENT_CLIPBOARD_READ = 10014`, com o payload documentado;
   - `PQK_EXPORT void pqk_clipboard_copy(void);`
   - `PQK_EXPORT void pqk_clipboard_read(bool rich);`
   - só para os testes, `PQK_EXPORT void pqk_debug_clipboard_offer(const char* mime, const char* data);`. Ele põe na área um conteúdo com **outro** dono, o que simula outro programa. Comente "só os testes", como o `pqk_debug_tiles`.
2. **`LokEngine::copySelection(std::function<void(std::string html, std::string text)> done)`:** na fila do kit, lê os dois formatos e chama o `done`. Sem documento, `done("", "")`.
3. **No plugin:**
   - a área do Quill (o dono, o `set_with_data`, o `clear_func`, o `can_store`);
   - a leitura em duas filas (o kit, depois o `g_idle`), com o `request_targets` e o `request_contents`;
   - o evento.
   - Siga o molde do `pqk_pick_save`: uma estrutura de trabalho, os sinais e o `delete` num lugar só.
4. Os bindings (`ffigen`), o `psito_quill_kit.dart` e o `QuillKit`:
   - `copySelectionToSystem()` e `readSystemClipboard({required bool rich})`;
   - o evento `ClipboardRead(origin, mime, data)`;
   - o parser puro `parseClipboardRead` em `lok_payloads.dart`, com testes em `lok_payloads_test.dart` (o vazio, as três origens, o dado com `\n` dentro);
   - o `FakeQuillKit` ganha a área simulada (a mesma lógica do `MemoryClipboard`).

**Entregável:** o `./test.sh` verde (nativo e unidade). O teste do GTK de verdade fica para a integração.

## Fase 4 · O Dart: a porta, o controlador e o M2

**Os cenários de unidade.** Ficam em `test/unit/document_controller_test.dart` e em `test/unit/tabs_test.dart`, e os testes de hoje do colar são **atualizados** para a porta nova:

| Cenário |
|---|
| Dado um texto selecionado, quando copio, então a macro `Copiar` roda e a área do sistema passa a ser do Quill |
| Dado que copiei no Quill, quando colo, então a macro `Colar` roda (na mesma aba e em outra) |
| Dado que copiei no Quill e depois outro programa copiou **o mesmo texto**, quando colo, então cola o de fora (o defeito 1) |
| Dado que copio e colo sem esperar, quando o motor responde, então cola a cópia nova (o defeito 2, pela ordem do kit falso) |
| Dado um HTML de fora com um `<img src="https://…">`, quando colo, então o kit recebe o `text/html` sem o `src` remoto |
| Dado um HTML de fora, quando colo só o texto, então o kit recebe o `text/plain` |
| Dado que copiei no Quill, quando colo só o texto, então o kit recebe o texto, e a macro não roda |
| Dada só uma imagem selecionada (o texto vazio), quando copio e colo, então a macro `Colar` roda (o defeito 4) |
| Dada a área vazia, quando colo, então nada vai ao motor e o documento não fica modificado |
| Dado o documento só para leitura ou na Leitura, quando colo (as duas formas), então nada acontece |
| Dados dois colares seguidos, quando as respostas chegam, então cada colar recebe a sua (a fila de `Completer`s) |

**Os cenários de widget** (`test/widget/editor_page_test.dart` e os testes dos menus):
- o Ctrl+Shift+V chama o colar só o texto, nos dois jogos de atalhos;
- o menu Editar e o menu de contexto mostram o "Colar sem formatação";
- com o foco num campo de texto (uma nota), o Ctrl+Shift+V fica com o campo (o `_fieldKeeps`).

**A troca da porta:**
- `main.dart` e `test/support/harness.dart` passam a dar o `SystemClipboard`, e o `TextClipboard` sai, se ninguém mais o usar (confira com `grep`).
- O teste de widget de hoje ("copiar e colar respeita seleção e origem do clipboard") é atualizado, não apagado.

**Entregável:** todos os cenários verdes. Para cada defeito da lista (1 a 7), o nome do teste que o cobre, ou "sondado e não existe", com o roteiro.

## Fase 5 · A integração (o motor e o GTK de verdade)

**Peça o aval do Francisco antes** de rodar: a integração abre uma janela e **usa a área de transferência dele**.

Os cenários ficam num arquivo novo, `integration_test/clipboard_test.dart` (o `test.sh` roda um processo por arquivo, D-098). Use as cópias dos documentos, o `FodtSnapshot` para conferir os parágrafos e o negrito, e o invariante da tela (`expectScreenShowsEngine`) depois de colar.

| Cenário (Dado / Quando / Então) | Item |
|---|---|
| Dado um capítulo com três parágrafos, um deles com negrito, quando copio os três e colo em outro capítulo, então a cópia FODT do destino tem os três parágrafos e o negrito | C3 |
| Dado um HTML de fora com três parágrafos, um título e um negrito (pelo `pqk_debug_clipboard_offer`), quando colo, então o destino tem os três parágrafos, o título e o negrito | M1 |
| Dado um texto de fora com `\r\n` entre três parágrafos, quando colo, então são três parágrafos, sem vazios | C3 e o defeito 7 |
| Dado que copiei no Quill, quando leio a área pelo `Clipboard` do Flutter (como um campo de texto faria), então vem o texto, e ao ler o `text/html` vem o HTML | M1, a volta |
| Dado que copiei no Quill e depois o mesmo texto chegou de fora, quando colo, então entra o de fora | defeito 1 |
| Dada a cópia de uma imagem, quando colo em outra aba, então a imagem entra | defeito 4 |
| Dado o HTML de fora com a imagem remota (com o servidor local da Fase 1), quando colo, então o servidor recebe zero pedidos, e o colar termina em menos de 2 s | defeito 6 |
| Dado que copiei com negrito no Quill, quando colo sem formatação, então o texto entra no estilo do parágrafo do cursor, sem o negrito | M2 |

**A memória ao copiar:** no cenário do capítulo, leia o `pqk_resident_bytes` antes de copiar o capítulo inteiro, depois de copiar e depois de outro programa tomar a área (pelo `pqk_debug_clipboard_offer`). Anote os três números em "Resultados".

**A lista manual para o Francisco.** O agente não faz estes passos (nada de `xdotool`), mas deixa a lista no documento:
1. Copiar dois parágrafos com negrito de uma página no Firefox, colar no Quill: entra o negrito.
2. O mesmo no Chromium, se houver.
3. Copiar de um documento no LibreOffice Writer, colar no Quill: os parágrafos e os estilos de caractere entram.
4. Copiar no Quill, colar no LibreOffice Writer: entra com a formatação.
5. Copiar no Quill, colar num campo de texto do próprio Quill (uma nota): entra o texto.
6. Copiar no Quill, fechar o Quill, colar no gedit: o texto ainda está lá (o `can_store`; depende do gerenciador da área de transferência do ambiente).
7. O Ctrl+Shift+V no Quill com algo do Firefox: entra só o texto.

**Entregável:** os cenários verdes, e a lista manual escrita na seção "Para o Francisco conferir".

## Fase 6 · Fechar: memória, documentos e revisão cética

1. **A memória:** `tool/bench.sh` três vezes, mediana na tabela "Depois". O bench não copia, então os números de copiar vêm da Fase 5. Crescer mais de ~5 MB no bench pede o `tool/mapas.py` e uma explicação.
2. **Os documentos:**
   - **`docs/DECISOES.md`:**
     - o **D-099** ("A área do sistema é do plugin: o colar com formatação e o Ctrl+Shift+V"), com o porquê de cada escolha, as sondas, a memória e os testes;
     - uma emenda ao D-098: o `_lastCopied` saiu, e o dono decide.
   - **`docs/ARCHITECTURE.md`:** a porta `SystemClipboard` na tabela dos padrões (Ports & Adapters) e o `pasteActionFor` (Strategy por função).
   - **`CLAUDE.md`:** um item curto, "**O colar** (D-098, D-099)": o plugin é o dono da área do sistema (`pqk_clipboard_copy` e `read`); colar do Quill é a macro `Colar`; de fora é o HTML limpo pelo `sanitizePastedHtml`; o Ctrl+Shift+V é o texto simples; sem rede ao colar.
   - **`docs/AJUSTES-USO.md`:**
     - o C3, o M1 e o M2 marcados como resolvidos, com a causa e a decisão;
     - a tabela do resumo atualizada (ela ainda diz "A reproduzir" no C1);
     - na lista das decisões, o D-098 corrigido para D-099;
     - a nota de que o botão dividido da faixa vai com o M3.
3. **A revisão cética** (abaixo).
4. **Pare antes do commit.** Mensagem proposta: `feat: colar com formatação de fora e Ctrl+Shift+V`. O corpo, em português, diz o C3, o M1, o M2 e os defeitos da mesma classe consertados, e termina com o `Co-Authored-By`. É `feat:` porque o M2 é um comando novo.

## A revisão cética (lista para o revisor)

Desconfie de cada linha. Para cada item, diga "conferido" com a prova (o teste, a linha ou o comando) ou abra uma pendência.

**As threads e a vida dos objetos:**
- [ ] Toda chamada ao GTK está na thread principal, e toda chamada ao LOK na thread do kit? Procure cada `gtk_` e cada `pClass->` novos.
- [ ] O HTML e o texto guardados são soltos no `clear_func` **e** no `pqk_shutdown`? Copiar duas vezes não vaza a primeira cópia?
- [ ] A leitura que chega depois do `pqk_shutdown`, ou sem a `g_view`, responde `vazio` em vez de nunca responder? Um `Completer` sem resposta trava o colar para sempre.
- [ ] O `request_contents` com um programa que não responde (o dono travado): o GTK tem um tempo-limite? O Dart tem? Se nenhum tiver, ponha um no Dart (2 s, `vazio`) e teste.

**A ordem:**
- [ ] A prova do defeito 2 é pela ordem real das duas filas (o kit, depois o `g_idle`), e não só pelo kit falso? Se o teste de integração não conseguir mostrar, escreva o porquê no D-099.
- [ ] O recortar lê a seleção antes do `.uno:Delete`? Prove pela integração (recortar e colar em outra aba traz o texto).

**A privacidade:**
- [ ] O `c3-rede` e o cenário da imagem remota foram rodados de verdade, com o log do servidor anotado?
- [ ] O `sanitizePastedHtml` pega `SRC=`, `src='…'`, `srcset`, `//host/x.png` e o `url()` do CSS? Existe um caso no teste para cada um?
- [ ] Nada de novo grava arquivo nem log?

**O Dart:**
- [ ] O `_lastCopied`, o `_awaitingCopy` e o caso do `TextSelectionContent` no controlador saíram mesmo? Busque com `grep`.
- [ ] Nenhum `notifyListeners` novo ao copiar ou colar?
- [ ] O Ctrl+Shift+V não pegou o lugar de outro atalho nos dois jogos? Rode o teste de conflitos do `CommandRegistry`, se existir; se não existir, confira à mão os dois jogos.
- [ ] O "Colar sem formatação" tem nome para o leitor de tela e está no menu de contexto e no Editar, com os textos só nos `.arb`?

**Gerais:**
- [ ] Cada defeito da lista (1 a 7) tem um teste, ou o roteiro que mostrou que ele não existe?
- [ ] O `flutter analyze` está limpo, o `./test.sh` verde, a integração verde, e o RSS do bench dentro de ~5 MB da base?
- [ ] A memória ao copiar um capítulo inteiro está anotada, e cai depois que outro programa toma a área?

## Arquivos que mudam

| Arquivo | O que muda |
|---|---|
| `packages/psito_quill_kit/linux/core/clipboard_bytes.{h,cc}` (novos), `linux/test/clipboard_bytes_test.cc` (novo), o CMake dos testes nativos | a conversão dos bytes e a escolha do formato |
| `linux/core/lok_engine.{h,cc}` | o `copySelection` |
| `linux/include/psito_quill_kit/quill_kit_api.h`, `linux/psito_quill_kit_plugin.cc`, `lib/psito_quill_kit.dart`, `lib/src/quill_kit_bindings.g.dart` (gerado) | o `pqk_clipboard_*` e o evento |
| `linux/tools/lok_script.cc`, `linux/tools/roteiros/c3-*.txt` e `roteiros/dados/` (novos) | as sondas |
| `lib/src/kit/quill_kit.dart`, `lok/lok_quill_kit.dart`, `lok/lok_payloads.dart`, `fake/fake_quill_kit.dart` | a porta do kit e o parser |
| `lib/src/document/system_clipboard.dart`, `paste_plan.dart` e `paste_text.dart` (novos); `text_clipboard.dart` (sai, se ninguém o usar) | a porta, a decisão e as regras de texto |
| `lib/src/document/document_controller.dart`, `lib/main.dart`, `test/support/harness.dart` | copiar, recortar, colar e colar só o texto |
| `lib/src/commands/commands_document.dart`, `menus.dart`, `lib/src/ui/organisms/engine_context_menu.dart`, `lib/l10n/app_pt.arb`, `app_en.arb` | o M2 |
| Os testes: `test/unit/paste_plan_test.dart`, `paste_text_test.dart` (novos), `document_controller_test.dart`, `tabs_test.dart`, `lok_payloads_test.dart`, `test/widget/editor_page_test.dart`, `integration_test/clipboard_test.dart` (novo) | os cenários |
| `docs/DECISOES.md`, `docs/ARCHITECTURE.md`, `docs/AJUSTES-USO.md`, `CLAUDE.md` | os registros |

## Pontos de parada

Pare e pergunte ao Francisco:
- se as sondas mostrarem que nem o HTML nem o RTF mantêm os parágrafos;
- antes da Fase 5, para rodar a integração (a janela e a área de transferência dele);
- se a memória ao copiar um capítulo inteiro passar de ~20 MB enquanto o Quill é o dono;
- se o bench crescer mais de ~5 MB;
- antes de qualquer commit ou push.

## Resultados (o executor preenche)

| | Antes | Depois |
|---|---|---|
| Testes (unidade + widget + nativo) | 721 Dart + 50 nativos, verdes | 767 Dart + 59 nativos, verdes |
| Integração | não rodada nesta etapa (verde no D-098) | verde: `blank_document_test`, `clipboard_test` (11 cenários), `engine_test` e o ponta a ponta |
| RSS do bench, mediana de 3 | pico 476,7 MB; `rss_30p` 453,4 MB (worktree do `d52f108`) | pico 478,7 MB (+2,0); `rss_30p` 456,1 MB (+2,7) |
| RSS ao copiar um capítulo: antes / dono / depois de perder a área | — | 724 / 713 / 716 MB (e 711 / 703 / 706 na rodada da mutação). A cópia guardada tem ~250 KB (HTML 134 KB + texto 120 KB, sonda `c3-selecao`): some no ruído do processo. |

**As sondas:**

| Roteiro | Resultado | Decisão |
|---|---|---|
| `c3-html` | O HTML do LibreOffice (`dados/libreoffice.html`): o título (Título 1), os 3 parágrafos em "Corpo de texto", o negrito, o itálico e a lista (`text:list`) entram. O de um navegador (`dados/navegador.html`, `<span style="font-weight:bold">`): os 3 parágrafos e o negrito entram; a `<img src="http://…">` vira uma imagem **ligada** ao endereço. | O `text/html` é o primeiro formato rico. |
| `c3-rtf` | Os 3 parágrafos, o título, o negrito e o itálico entram, mas o corpo vira "Padrão" (perde o "Corpo de texto") e não há lista. | O `text/rtf` fica em segundo, só quando não há HTML. A ordem: `text/html`, `text/rtf`. |
| `c3-texto` | Com `\n`: 3 parágrafos. Com `\r\n`: 3 parágrafos, **cada um com um `\r` literal no fim** (não há parágrafos vazios a mais, como o plano supunha). Com `\r` sozinho: **um parágrafo só**, com os `\r` dentro. | O defeito 7 existe, com outra cara: o `normalizeNewlines` entra (o mesmo conserto). |
| `c3-rede` | Com o servidor em `127.0.0.1:8765`, numa pasta vazia: **5 pedidos** ao colar (`OPTIONS`, `HEAD` e 3 `GET` de `/x.png`), na hora do `paste`. O colar não travou (o 404 volta logo). O mesmo HTML limpo à mão (sem o `src`): **0 pedidos**, a imagem some, o negrito e os parágrafos ficam. | O `sanitizePastedHtml` é obrigatório (o defeito 6 existe). |
| `c3-selecao` | Um capítulo do Dustland (cópia, 008): HTML 24 534 bytes em 11 ms; texto 16 102 em 6 ms; RTF 49 723 em 20 ms. O `capitulo-30p.docx`: HTML 134 163 bytes em 25 ms; texto 120 536 em 10 ms; RTF 205 474 em 24 ms. | Ler o HTML e o texto ao copiar custa uns 35 ms e ~250 KB no pior capítulo de teste: cabe no copiar, sem esperar o pedido de outro programa. |
| `c3-imagem` | Com só uma imagem selecionada: o texto vem com **0 bytes**; o HTML (412 bytes) traz a imagem embutida (`<img src="data:image/png;base64,…">`). | O defeito 4 existe no caminho de hoje (texto vazio, nada vai à área). Com o dono, a área é do Quill mesmo com o texto vazio, e o colar usa a macro. |
| `c3-desfazer` | Um Ctrl+Z desfaz o colar inteiro, tanto o da macro `Colar` (os 14 parágrafos do capítulo curto) quanto o do `paste` de HTML. (Na sonda, um perfil com a lista Basic trocada pelo motor não roda a macro: copie também o `script.xlc`, como o D-090 diz.) | Nada a mudar; o M3 ("só o texto" = desfazer e colar) pode contar com um Ctrl+Z só. |

**Os defeitos da mesma classe:**

| Defeito | Teste que cobre (ou "não existe", com o roteiro) |
|---|---|
| 1 · o falso "veio do Quill" | unidade: `clipboard_paste_test` "…outro programa copiou o mesmo texto…"; integração: o cenário do defeito 1. Provado: com a comparação de texto de volta, ele fica vermelho. |
| 2 · a corrida copiar e colar | unidade: "…copio e colo sem esperar…" (o kit falso segura as filas); integração: "…copio e colo sem esperar…", pela ordem real do kit e do `g_idle`. Provado: com o copiar adiado, fica vermelho. |
| 3 · o `_awaitingCopy` | unidade: "Dado que outro pede a seleção (requestTextSelection), então a área do sistema não muda". O `_awaitingCopy` saiu. |
| 4 · a imagem sozinha | unidade: "Dada só uma imagem selecionada…"; integração: "Dada a cópia de uma imagem…" (o destino tem `<draw:image`). Achado a mais: o `hasSelection` era falso, e o copiar nem rodava (`canCopy`). |
| 5 · fechar leva a cópia | não automatizado: o `gtk_clipboard_set_can_store`; depende do gerenciador da área do ambiente (passo 6 da lista manual). |
| 6 · a rede ao colar | sonda `c3-rede` (5 pedidos sem limpar, 0 limpo); unidade: `paste_text_test`; integração: 0 pedidos, colar em 934 ms. Provado: sem o `sanitizePastedHtml`, o servidor recebe 3 pedidos e o teste fica vermelho. |
| 7 · o `\r\n` | sonda `c3-texto` (o `\r` sobrava; o `\r` sozinho juntava tudo); unidade: `normalizeNewlines` e o `paste_plan_test`; integração: "Dado um texto de fora com \r\n…". |

**Para o Francisco conferir** (a lista manual da Fase 5; o agente não fez estes passos, que pedem o mouse e o teclado):

| # | Passo | O esperado | Resultado |
|---|---|---|---|
| 1 | Copiar dois parágrafos com negrito de uma página no Firefox e colar no Quill (Ctrl+V) | os dois parágrafos, com o negrito; as imagens da página não entram (sem rede) | |
| 2 | O mesmo no Chromium, se houver | o mesmo | |
| 3 | Copiar de um documento no LibreOffice Writer e colar no Quill | os parágrafos e os estilos de caractere | |
| 4 | Copiar no Quill e colar no LibreOffice Writer | com a formatação (o Writer escolhe o HTML) | |
| 5 | Copiar no Quill e colar num campo de texto do Quill (uma nota) | o texto | |
| 6 | Copiar no Quill, fechar o Quill e colar no gedit | o texto ainda está lá, se o ambiente tiver um gerenciador da área (no GNOME em X11, o do gnome-settings-daemon) | |
| 7 | Copiar algo do Firefox e dar Ctrl+Shift+V no Quill | só o texto, no estilo do parágrafo do cursor | |
| 8 | Com só uma imagem selecionada no Quill, copiar e colar em outra aba | a imagem | |

**Pendências da revisão cética:**

1. **O `g_kit` lido na thread principal** (o `clipboardReply`) enquanto o `pqk_shutdown` pode resetá-lo em outra thread. É o mesmo padrão que já existia no `printed()` e no `savePicked()`. No app, o `pqk_shutdown` não roda ao sair, só nos testes. Fica para um conserto único dos três (o `g_kit` atômico, ou o desligar pela thread principal).
2. **Um zero no meio dos dados de fora corta o evento** (o `onEvent` faz o `strdup`). Saem só os zeros do fim. Texto e HTML não costumam ter zeros no meio.
3. **O `pqk_shutdown` limpa a área se o Quill ainda é o dono.** O app não o chama ao sair, então a entrega ao gerenciador (`can_store`) vale ao fechar a janela. Isso não foi verificado automaticamente: é o passo 6.
4. **O RTF não é limpo.** Na 24.2, o `INCLUDEPICTURE` remoto não buscou nada. Rodar o `c3-rede` de novo a cada LibreOffice novo.
5. **Na faixa, não há o botão dividido do Colar:** ele vai com o M3, na Etapa 6.
6. **O teste "com o foco num campo de texto, o Ctrl+Shift+V fica com o campo"** confere o resultado, não o `_fieldKeeps`. Com o V tirado da lista, ele continua verde: o próprio `EditableText` fica com a tecla antes da página.
7. **Mudanças do plano:**
   - o `pqk_clipboard_read` devolve `bool`, para nenhuma leitura ficar sem resposta;
   - os cenários de unidade estão em `clipboard_paste_test.dart`, e não dentro do `document_controller_test`;
   - o `engine_test` e o `blank_document_test` usam uma área na memória (`EngineMemoryClipboard`) para não tocar a área de quem roda os testes;
   - a volta do M1 é lida por um processo à parte (`support/ler_area.py`, que precisa do `python3-gi`).

**A revisão cética, item por item:**
- **GTK na thread principal e LOK na do kit:** conferido. Cada `gtk_`/`gdk_` novo está numa função chamada pelo `g_idle` ou por um callback do GTK, e as entradas `pqk_*` só chamam o `g_idle_add`. O único `pClass->` novo está no `queue_.post` do `copySelection`.
- **A memória solta:** conferido. A cópia sai no `releaseQuillClip` (o `clear_func`) e no `dropClipboardOnMain` (o desligar). Copiar duas vezes troca o `unique_ptr`. O vazamento de um pedido que não saía da fila do kit ao desligar foi achado na revisão e consertado: o pedido só vira ponteiro dentro da tarefa.
- **A leitura sem resposta:** conferido. Sem a janela, a resposta é "vazio". Sem o kit, o `read` devolve `false` e o Dart responde "vazio" na hora. O adaptador descartado ou os eventos fechados respondem "vazio". O tempo-limite de 2 s também, e a resposta atrasada não vai ao pedido seguinte. Os testes: "motor desligado", "dono que não responde" e "pedido sem resposta… descartado".
- **A ordem:** a integração prova o defeito 2 pelas filas reais. O recortar foi provado pela integração (recortar e colar em outra aba traz os 3 parágrafos e o negrito).
- **A privacidade:**
  - o `c3-rede` e o cenário da imagem remota rodaram de verdade (5 pedidos sem limpar, 0 limpo, e 3 na mutação);
  - o `paste_text_test` cobre o `SRC=`, o `src='…'`, o sem aspas, o `srcset`, o `//host`, o `url()` (com aspas e `&quot;`), o `background`, o `poster` e o `<base>`;
  - nada novo grava arquivo ou log (os `printf` novos são do `lok_script`, na saída padrão).
- **O Dart:**
  - o `grep` mostra que o `_lastCopied` e o `_awaitingCopy` saíram, e o `TextSelectionContent` ficou só no `case` que ignora (como o `SavePathPicked`), exigido pela troca exaustiva;
  - nenhum `notifyListeners` novo;
  - o teste "nenhum atalho repetido" do `command_registry_test` passa nos dois jogos;
  - o "Colar sem formatação" está nos dois `.arb`, no menu Editar (o `fase2_test` confere o nome no leitor de tela e o atalho) e no menu de contexto.
- **Os gerais:** os defeitos 1 a 7 estão na tabela acima. O analyze está limpo, o `./test.sh --integracao` verde, e o bench a +2,0 / +2,7 MB.
