# Ajustes do uso · Etapa 8 (B1 e B2: a largura dos painéis e o tamanho do texto)

Plano de execução para um agente (Sonnet) implementar, testar e revisar o B1 e o B2 do `docs/AJUSTES-USO.md`. Escrito em 05/12/2026, sobre o commit `ac82df3`; as linhas citadas podem ter andado. Segue o molde dos `docs/AJUSTES-ETAPA4.md` a `ETAPA7.md`.

Esta etapa não tem motor: é só Flutter. Não há sondas do `lok_script`. No lugar delas, a Fase 1 faz um inventário medido dos painéis.

## Contexto

- **B1 · Os campos estreitos.** Cada painel tem uma largura fixa, escrita no próprio painel:

  | Painel | Arquivo | Largura |
  |---|---|---|
  | Fichário | `binder_panel.dart:442` | 280 |
  | Notas | `notes_panel.dart:309` | 320 |
  | Estrutura | `outline_panel.dart:101` | 280 |
  | Localizar | `find_panel.dart:264` | 320 |
  | Estilos | `styles_panel.dart:45` | 280 |
  | Comentários | `comments_panel.dart:92` | 280 (o padrão do `SidePanel`) |
  | Alterações | `changes_panel.dart:75` | 280 (o padrão do `SidePanel`) |
  | Formatar | `inspector.dart:327` | 300 |

  O `SidePanel` tira 16 px de cada lado (`side_panel.dart:41`), então um campo de um painel de 280 tem 248 px.

- **B2 · O texto pequeno.** O AJUSTES-USO diz que os painéis usam o `bodySmall` (13) e o `caption` (12). **A investigação mostrou outra coisa:**
  - nos temas modernos, o texto principal dos painéis já é o `body` (14): o `WLabel` sem `small`, o `WTextField` e o `WDropdown`;
  - o que é 13 é o texto de apoio, todo pelo `WLabel(small: true)`: as contagens, os rótulos dos grupos ("Cor da fonte", "Recuos", "Ligações"), as datas, os autores e **as cenas do fichário** (`binder_panel.dart:910`), que são texto principal;
  - o Clássico 97 tem os seus tamanhos (`classico97.dart:14`): o `body` com 12 e o `bodySmall` com 11;
  - há oito tamanhos escritos à mão, fora dos tokens (a lista está em "As causas").

**Decidido com o Francisco** (05/12/2026):
- **B1:** a largura de cada painel arrasta, por uma alça na borda e pelo teclado, entre 240 e 480. Cada painel guarda a sua nas preferências.
- **B2: os papéis nos tokens.**
  - O texto do painel é o `body` (14).
  - O de apoio (as contagens, as datas, os autores) é o `bodySmall` (13).
  - Os rótulos dos grupos ficam com 13 e ficam mais fortes (um token novo, `group`).
  - As cenas do fichário e os nomes dos cartões de estilo sobem para o `body` (14).
  - Os tamanhos escritos à mão vão para os tokens.
  - O Clássico 97 continua com os tamanhos dele: os papéis se aplicam aos valores do tema.
- **As abas nos painéis: só na nota.** A nota aberta ganha as abas Texto, Ligações e, nas notas de linha do tempo, Linha do tempo. O fichário continua empilhado, porque os detalhes seguem o capítulo escolhido.
  - **Os comentários e as alterações já são painéis separados** no trilho (D-089). A sugestão do AJUSTES-USO de juntá-los em abas não vale mais.

## As causas e os defeitos da mesma classe

### B1: a largura é do conteúdo, e não de quem o põe na tela

- **A causa.** O painel decide a largura dele (`SidePanel(width: 280)`), e ninguém fora dele pode mudá-la. Uma alça precisa que a largura seja de quem monta a tela (a `EditorPage`), e não do painel.
- **O memo do D-037.** O painel da esquerda é memoizado (`_memoized('left', …)`, `editor_page.dart:1599`). Se a largura entrar no painel, cada passo do arrastar o refaz. Se ela ficar numa moldura em volta, o painel memoizado é o mesmo widget, e só o layout muda.
- **Gravar a cada passo.** O `Settings._set` grava o `settings.json` a cada mudança (`settings.dart:234`). Gravar a cada quadro do arrastar escreveria no disco dezenas de vezes por segundo.
- **Os defeitos da mesma classe (larguras fixas dentro dos painéis):**
  1. **A nota:** o tipo é um `WDropdown` de 140 px na mesma linha do campo dos apelidos (`notes_panel.dart:443`). Num painel de 320, sobram uns 140 px para os apelidos. **Suspeita:** num painel de 240, os apelidos ficam com menos de 80 px.
  2. **O Formatar:** os três recuos lado a lado (`inspector.dart:176`), com o rótulo curto em cima. **Suspeita:** num painel de 240, cada campo fica estreito demais para "-1,25 cm".
  3. **As Preferências:** campos e listas com 320 fixos (`preferences_view.dart:133`, `344`, `420`). Não é um painel, mas é a mesma classe. **Suspeita:** com a interface em 200 % numa tela de 1366, a página estoura.
  4. **A largura mínima da página.** Com os dois painéis largos (480 de cada lado) e o trilho, numa janela de 1366 com a interface em 150 %, a página pode ficar sem largura. Hoje isso não acontece porque as larguras são pequenas.

### B2: o tamanho é de quem escreve, e não do papel do texto

- **A causa.** O `WLabel` só sabe "normal" ou `small`. O `small` serve a três papéis diferentes:
  - o apoio (as contagens, as datas, os autores);
  - o nome de um grupo de controles;
  - o texto principal que alguém quis menor (as cenas do fichário).

  São 96 usos em 29 arquivos. Ninguém pode subir um papel sem subir os outros.
- **Os tamanhos fora dos tokens:**

  | Lugar | Hoje | O que é |
  |---|---|---|
  | `ruler.dart:195` | 9 | os números da régua |
  | `ruler.dart:934` | 10 | a etiqueta da marca arrastada |
  | `inspector.dart:627` | 10 | a etiqueta "direto" / "do estilo" |
  | `style_card.dart:111` | `13 * s.scale` | a prévia do estilo (o tamanho relativo do documento) |
  | `style_card.dart:127` | 10 | o nome do estilo no cartão |
  | `style_card.dart:138` | 9 | o atalho do estilo no cartão |
  | `font_picker.dart:312` | 15 | o nome da fonte desenhado nela mesma |
  | `page_dialogs.dart:219` | 20 | o caractere especial na grade |

  O `compile_models.dart:33` (12) é o tamanho do corpo do livro compilado, e não da interface: fica de fora.
- **O `tokens_test` confere as cores literais** (`tokens_test.dart:131`), mas não os tamanhos. É por isso que eles escaparam.

### As abas da nota

- **A causa.** A nota empilha o texto (que ocupa a altura que sobra), as ligações e as menções numa caixa de 160 px (`notes_panel.dart:494`) e, nas de linha do tempo, um `WSegmented` Texto / Linha do tempo (`notes_panel.dart:466`). Com muitas ligações, a caixa rola por dentro, e o texto fica mais baixo.

## O desenho

### B1: a moldura que arrasta (`ResizableSide`)

**As regras puras** ficam em `lib/src/ui/panel_widths.dart` (novo), com testes de unidade:

```dart
/// Os painéis que guardam a largura. O nome é a chave no settings.json.
enum PanelId {
  fichario(280), notas(320), estrutura(280), localizar(320),
  estilos(280), comentarios(280), alteracoes(280), formatar(300);

  const PanelId(this.standard);

  /// A largura de antes desta etapa: a de quem nunca arrastou.
  final double standard;
}

const double panelMin = 240, panelMax = 480;

/// A página não fica mais estreita que isto por causa de um painel.
const double pageMin = 360;

/// A largura que [wanted] pode ter, numa janela de [window] px lógicos
/// (dentro do UiZoom), com [others] px já tomados (o trilho e o outro painel).
/// O mínimo do painel ganha do mínimo da página: numa janela estreita, a página
/// encolhe, como hoje.
double fitPanelWidth(double wanted, {required double window, required double others});

/// O passo do teclado: 16 px; com o Shift, 64.
double stepPanelWidth(double current, int direction, {bool big = false});
```

**As preferências** (`settings.dart`):
- `panelWidth(PanelId)` e `setPanelWidth(PanelId, double)`, com a chave `larguraPaineis`: um mapa do nome para a largura.
- Ao ler, um valor fora de 240 a 480 é cortado, e uma chave desconhecida é descartada.
- Só a largura que difere do padrão vai ao disco.

**A moldura** (`lib/src/ui/molecules/resizable_side.dart`, nova):
- Ela é um `StatefulWidget` com o `PanelId`, o lado (`AxisDirection`), a largura inicial, o `onCommit(double)` e o `child`.
- Durante o arrastar, a largura fica no estado da moldura. O `onCommit` só é chamado no fim, e é ele que grava nas preferências. **Nenhum `notifyListeners` por quadro.**
- **A alça** tem 6 px de área de toque, em cima da divisória que o `SidePanel` já desenha.
  - O cursor do mouse é o `SystemMouseCursors.resizeColumn`.
  - Ela aparece no `hover` e no foco, com a cor `focusRing`.
- **O teclado:**
  - ela entra na ordem do Tab;
  - ← e → mudam a largura em 16 px (com o Shift, 64), na direção da borda: num painel da direita, ← alarga;
  - Home vai ao mínimo, End ao máximo;
  - Enter, ou o duplo clique, volta ao padrão do painel.
- **O leitor de tela:** um `Semantics` com o papel de controle deslizante. O nome é "Largura do painel Fichário", e o valor é "320 pixels". O `onIncrease` e o `onDecrease` fazem o passo de 16. Os textos ficam nos `.arb`.
- O `SidePanel` perde o `width`, e o painel ocupa a largura que a moldura dá. Os oito painéis deixam de dizer a largura deles.
- **Quem monta é a `EditorPage`.** Ela embrulha o `leftPanel` e o `sidePanel` na moldura, com o `PanelId` do painel aberto. O painel memoizado continua o mesmo widget durante o arrastar (o teste confere pelo `identical`).
- **O Localizar** (que abre por cima do painel da esquerda, D-062) tem a sua própria largura (`localizar`). Ao fechar, o painel de baixo volta com a dele.
- **O Clássico 97** usa a mesma moldura. A alça desenha a divisória em bisel do tema.

**Os campos dentro do painel:**
- Nenhum campo de um painel tem largura fixa. Os campos usam a largura do painel (o `Column` com `stretch`, ou o `Expanded`).
- **A nota:** com menos de 300 px, o tipo e os apelidos vão para duas linhas (um `LayoutBuilder`). Com mais, ficam lado a lado, e o tipo usa o `Flexible`, até 160 px.
- **Os recuos do Formatar:** com menos de 280 px, os três recuos quebram em duas linhas (um `Wrap`), cada um com, no mínimo, 96 px.
- **As Preferências:** só se o teste da suspeita 3 falhar. Nesse caso, os 320 viram um máximo (`ConstrainedBox`), e não uma largura fixa.

### B2: os papéis do texto

**Os tokens** (`tokens.dart`, a `QuillFont`):
- **`group`:** o nome de um grupo de controles. Ele tem 13 px e peso 600 nos temas modernos, e 11 px e peso 600 no Clássico 97.
- **`ruler`:** os números da régua (9).
- **`badge`:** as etiquetas pequenas: a da marca arrastada, o "direto" / "do estilo" e o atalho do cartão (10).
- **`sample`:** o nome da fonte desenhado nela mesma (15).
- **`glyph`:** o caractere na grade dos especiais (20).
- **`stylePreview`:** a base da prévia do estilo (13), que o `s.scale` multiplica.
- Os valores dos temas modernos ficam nos padrões da `QuillFont`, e o Clássico 97 define os dele.

**O `WLabel` ganha o papel** (`WLabelRole`), no lugar do `small`:

```dart
enum WLabelRole {
  /// O texto do painel: um nome, um título, uma ocorrência (`body`).
  text,

  /// O apoio: uma contagem, uma data, o autor (`bodySmall`, na cor apagada).
  meta,

  /// O nome de um grupo de controles: "Cor da fonte", "Recuos" (`group`).
  group,
}
```

- O `meta` e o `group` já vêm na cor `onSurfaceVariant`, então o `tone: WLabelTone.muted` some desses usos.
- **Os 96 usos do `small`** são classificados um a um, no inventário da Fase 1:
  - o nome de um grupo vira `group` (nos painéis, no `InspectorSection`, no `MeasureField` e no `RibbonGroup`);
  - o apoio vira `meta`, com o mesmo tamanho de hoje;
  - o texto principal vira `text`.
- No fim, o `small` sai do `WLabel`, e o `grep` mostra zero usos.
- **As cenas do fichário** (`binder_panel.dart:910`) passam para o `body`. As contagens de palavras e de comentários na linha do capítulo (`binder_panel.dart:768` e `779`) continuam no `bodySmall`, porque são apoio.
- **Os cartões de estilo** (`style_card.dart`): o nome sobe para o `body`, e o atalho fica no `badge`. O cartão tem `density.control * 2 - 6` de altura (66 px no padrão). **Se o nome com 14 não couber** com a prévia e o atalho, na faixa (D-055) ou na janela dos estilos, pare e mostre a medida. Não aumente o cartão sem o aval, porque a galeria da faixa tem o layout medido (D-049).
- **O `tokens_test`** ganha "nenhum tamanho de letra literal fora dos arquivos de tema", no molde do teste das cores: procura `fontSize:` seguido de um número em `lib/src/ui/`, fora de `tokens/`.

### As abas da nota

- O `WSegmented` de hoje (Texto / Linha do tempo) vira as abas da nota aberta: **Texto**, **Ligações (n)** e, só nas notas de linha do tempo, **Linha do tempo**. O `n` é o número de ligações e menções.
- **A aba Ligações** mostra as ligações e as menções na altura toda, sem a caixa de 160 px. Sem nenhuma, ela mostra uma frase (no `.arb`) que diz como ligar: `[[Nome]]`.
- O cabeçalho da nota (o nome, o tipo e os apelidos) fica em cima das abas.
- A nota sempre abre na aba Texto. A aba escolhida não é guardada, nem na memória nem no disco.
- O número da aba Ligações segue o texto enquanto se escreve, pelo `setState` que já existe (`notes_panel.dart:490`).
- Um `enum _NoteTab { text, links, timeline }` substitui o `bool _timelineView`.

## Como trabalhar (vale para todas as fases)

- **BDD e TDD:** cada cenário (Dado / Quando / Então) vira um teste com o nome do cenário, em português. O teste falha primeiro, pelo motivo certo, e você anota a mensagem. Só então vem o código.
- **Cada suspeita tem um teste antes.** Se ele **não** falhar, a suspeita cai: anote e não conserte. Um conserto "por via das dúvidas" é proibido.
- **Um teste que já existe e muda de propósito** (o `fase2b_panels_test` confere 280 px): anote qual, o que ele conferia e o que passa a conferir. A regra antiga (a largura de quem nunca arrastou) continua num teste.
- **Ao fim de cada fase:** `flutter analyze` sem avisos, `./test.sh` verde e o entregável conferido. Diga em uma ou duas linhas o que fechou.
- **Regras do CLAUDE.md, sem exceção:**
  - nunca `xdotool`, nunca captura de tela. O arrastar nos testes é o `tester.drag` do Flutter;
  - os widgets leem só o `QuillTokens.of(context)`: nenhuma cor e nenhum tamanho de letra literal fora dos temas;
  - textos visíveis só nos `.arb` (o pt e o en);
  - todo clique novo tem nome para o leitor de tela e caminho pelo teclado (a alça e as abas da nota);
  - os testes usam pastas temporárias e cópias de livros, nunca o Dustland nem o Silicon Gods de verdade;
  - commit só quando o Francisco pedir.
- **O padrão de cada peça** (diga no código e no D-104):
  - a moldura é um **Decorator** do painel: acrescenta a alça sem que o painel saiba;
  - os papéis do texto são **Design Tokens**, como as cores (D-042);
  - as abas da nota são um **State** pequeno (o `_NoteTab`), no lugar de dois `bool`.
- **As decisões:**
  - **D-104** · A largura dos painéis arrasta, e o texto tem papéis;
  - emendas ao **D-057** e ao **D-058** (as larguras fixas viram o padrão), ao **D-062** (o Localizar com a largura dele), ao **D-082** (as abas da nota), ao **D-042** (os tokens novos) e ao **D-067** (as larguras são lógicas, dentro do `UiZoom`).

## Fase 0 · A linha de base

**Entregável:** a tabela "Antes" de "Resultados" preenchida.

1. `git status` limpo.
2. `flutter analyze` e `./test.sh`: anote quantos testes passam.
3. `tool/bench.sh` três vezes: anote a mediana do RSS.
4. Leia no `docs/DECISOES.md`:
   - o D-037 (o memo), o D-042 (os tokens), o D-049 (o layout medido da faixa), o D-055 (a galeria);
   - o D-057, o D-057b e o D-058 (os painéis), o D-062 (o Localizar), o D-067 e o D-070 (o tamanho da interface);
   - o D-082 (as notas) e o D-089 (os comentários e as alterações).

## Fase 1 · O inventário (no lugar das sondas)

Escreva um teste de widget que mede, e não confere: `test/widget/panels_inventory_test.dart`, marcado com `@Tags(['inventario'])`. Ele abre cada um dos oito painéis no tema claro e no Clássico 97, em 1366×768, com o `FakeQuillKit` e um livro numa pasta temporária, e imprime:

| O que medir | Para quê |
|---|---|
| Cada `Text` visível, com o tamanho da letra, o peso e o arquivo de onde vem (pelo `WLabel` e pelo estilo) | classificar os 96 `small` em `text`, `meta` e `group` |
| A largura de cada `WTextField`, `WDropdown` e `MeasureField` em 240, 280, 320 e 480 | as suspeitas 1 e 2 do B1 |
| As Preferências com a interface em 200 %, em 1366×768 | a suspeita 3 |
| A largura da página com os dois painéis em 480, em 1366 com a interface em 150 % | a suspeita 4 |
| Quantas vezes o `FakeQuillKit` recebe a área visível num arrastar de 20 passos | o custo do arrastar no motor |
| O cartão de estilo com o nome em 14: cabe na altura (sem estouro) na faixa e na janela dos estilos? | o ponto de parada do cartão |

**O teste fica no repositório,** mas fora do `./test.sh`. Hoje o `test.sh` não exclui tags: acrescente um `dart_test.yaml` com a tag `inventario` marcada como `skip` por padrão, e rode o inventário com `flutter test --run-skipped --tags inventario`. Ele serve para refazer a medida depois.

**Entregável:**
- a tabela "Inventário" preenchida, com cada `small` classificado (o arquivo, a linha e o papel);
- as suspeitas com a medida.

**O portão:** se a área visível for ao motor mais de uma vez por quadro do arrastar, pare e mostre. O redimensionar da janela já passa por esse caminho, mas o arrastar é mais longo.

## Fase 2 · Os testes (vermelhos)

Os testes ficam em `test/unit/panel_widths_test.dart` (novo), `test/unit/settings_test.dart`, `test/unit/tokens_test.dart`, `test/widget/panels_resize_test.dart` (novo), `test/widget/fase3_notes_test.dart` e `test/widget/atoms_test.dart`.

**B1 · as regras e as preferências:**

| Cenário |
|---|
| `fitPanelWidth`: 300 numa janela larga dá 300; 600 dá 480; 100 dá 240; 400 numa janela de 1000 com 84 tomados dá 1000 − 84 − 360 = 556 → 400; numa janela de 683 (1366 em 200 %), com 84 tomados, dá 240 (o mínimo do painel ganha) |
| `stepPanelWidth`: 280 + 1 dá 296; com o Shift, 344; nunca sai de 240 a 480 |
| Dado um `settings.json` com `larguraPaineis: {fichario: 600, xyz: 300}`, quando leio, então o fichário tem 480 e o `xyz` some |
| Dado um painel na largura padrão, quando gravo, então o `settings.json` não tem a chave dele |
| Dada a preferência "Guardar recentes" desligada, então as larguras continuam a ser gravadas (não são recentes, nem dizem nada do texto) |

**B1 · a moldura:**

| Cenário |
|---|
| Dado o fichário aberto, quando arrasto a alça 80 px para a direita, então o painel tem 360 px, e a página encolhe 80 |
| Dado o arrastar em 20 passos, então o `settings.json` é gravado uma vez, no fim |
| Dado o arrastar, então o `BinderPanel` memoizado é o mesmo widget (`identical`) antes e depois de cada passo |
| Dado o Formatar (à direita), quando aperto ← na alça, então ele alarga 16 px |
| Dada a alça com o foco, quando aperto Home, End e Enter, então a largura vai a 240, a 480 e ao padrão |
| Dada a alça, então o leitor de tela lê "Largura do painel Fichário" e o valor, e o aumentar e o diminuir funcionam |
| Dado o fichário em 360 e o Localizar em 400, quando abro o Localizar e o fecho, então cada um tem a sua |
| Dado o fichário arrastado para 400, quando fecho e abro o painel (e o app, pelo `Settings` relido), então ele volta em 400 |
| Dados os dois painéis em 480, em 800×600 (o cenário do D-058), então nada estoura (sem `RenderFlex overflowed`) |
| Dado o Clássico 97, então a alça existe e funciona pelo teclado |

**B1 · os campos (as suspeitas):**

| Cenário | Suspeita |
|---|---|
| Dada uma nota aberta num painel de 240, então o campo dos apelidos tem pelo menos 160 px | 1 |
| Dado o Formatar em 240, então cada recuo tem pelo menos 96 px, e "-1,25 cm" cabe sem cortar | 2 |
| Dadas as Preferências com a interface em 200 %, em 1366×768, então nada estoura | 3 |
| Dados os dois painéis em 480, em 1366 com a interface em 150 %, então a página tem pelo menos 360 px lógicos, ou um painel cede | 4 |

**B2:**

| Cenário |
|---|
| `tokens_test`: nenhum tamanho de letra literal fora dos arquivos de tema |
| `tokens_test`: em cada tema, o `group` tem o tamanho do `bodySmall` e peso 600; o `body` dos temas modernos é 14 |
| `WLabel(role: meta)` usa o `bodySmall` na cor apagada; `group` usa o `group`; `text` usa o `body` |
| Dado o fichário com as cenas abertas, então o nome da cena tem o tamanho do `body` |
| Dado o Formatar, então "Cor da fonte" tem o peso 600 e o tamanho do `bodySmall` |
| Dado o cartão de estilo na galeria da faixa e na janela dos estilos, então o nome tem o tamanho do `body` e nada estoura (o resultado do inventário decide se este cenário entra como está) |

**As abas da nota:**

| Cenário |
|---|
| Dada uma nota com duas ligações e uma menção, quando a abro, então a aba Texto está escolhida, e a aba Ligações diz "Ligações (3)" |
| Dada a aba Ligações, então as ligações e as menções ocupam a altura do painel, sem a caixa de 160 px |
| Dada uma nota sem ligações, quando vou à aba Ligações, então ela diz como ligar com `[[Nome]]` |
| Dada uma nota de personagem, então não há a aba Linha do tempo; dada uma de linha do tempo, há |
| Dada a aba Texto, quando escrevo `[[Ana]]`, então o número da aba Ligações sobe |
| Dada a aba Ligações, quando abro outra nota, então ela abre na aba Texto |
| As abas se escolhem pelo teclado (as setas do `WSegmented`), e o leitor de tela lê o nome e o número |

**Entregável:** os cenários escritos. Anote os que falharam, com a mensagem, e os que passaram (as suspeitas que caem).

## Fase 3 · O B2 no código (os tokens e os papéis)

Comece pelo B2: é ele que muda o `WLabel`, que os painéis da Fase 4 vão usar.

1. Os tokens novos na `QuillFont` e no Clássico 97.
2. O `WLabelRole`. Migre os 96 usos pela tabela do inventário, arquivo por arquivo. O `small` sai no fim.
3. Os oito tamanhos literais vão para os tokens.
4. As cenas do fichário e os cartões de estilo (este, conforme o portão da Fase 1).

**Entregável:** os cenários do B2 verdes, o `grep -rn "small: true" lib/` vazio, e os outros testes verdes.

## Fase 4 · O B1 no código (a moldura e os campos)

1. O `panel_widths.dart` e as preferências.
2. A `ResizableSide`, e o `SidePanel` sem a largura.
3. A `EditorPage` monta a moldura nos dois lados, com o `PanelId` do painel aberto.
4. Os campos: a nota e os recuos; as Preferências só se o teste da suspeita 3 falhou.
5. O `fase2b_panels_test`: a largura de quem nunca arrastou continua 280 (anote a mudança).

**Entregável:** os cenários do B1 verdes, e o `grep -n "width: [0-9]" lib/src/ui/organisms/*_panel.dart lib/src/ui/organisms/inspector.dart` não acha nenhuma largura de painel ou de campo (os ícones, as bolinhas de cor e as divisórias ficam).

## Fase 5 · As abas da nota no código

1. O `_NoteTab` no lugar do `_timelineView`.
2. A aba Ligações, com a frase de quando não há nenhuma.
3. Os textos nos `.arb`.

**Entregável:** os cenários das abas da nota verdes.

## Fase 6 · A integração

**Peça o aval do Francisco antes:** a integração abre uma janela. Use cópias dos livros.

Os cenários ficam num arquivo novo, `integration_test/panels_test.dart` (o `test.sh` roda um processo por arquivo).

| Cenário | Item |
|---|---|
| Dado um livro (uma cópia) com um capítulo aberto e o fichário, quando arrasto a alça 120 px, então o fichário tem a largura nova, e a tela mostra o motor (`expectScreenShowsEngine`) | B1 |
| Dado o mesmo, quando fecho o app e o abro de novo (o `Settings` numa pasta temporária), então o fichário volta na largura arrastada | B1 |
| Dado o Formatar arrastado para 480 e a interface em 150 %, então a tela mostra o motor, e a régua acompanha a página | B1 |
| Dado o fichário com as cenas, então o nome da cena tem 14 px | B2 |

Meça o tempo: se o arquivo passar de ~60 s, fale com o Francisco.

**Entregável:** os cenários verdes.

## Fase 7 · Fechar: memória, documentos e revisão cética

1. **A memória:** `tool/bench.sh` três vezes, mediana na tabela "Depois". O que entra na memória é um mapa de até oito números nas preferências e um `double` em cada moldura. Crescer mais de ~5 MB pede o `tool/mapas.py` e uma explicação.
2. **Os documentos:**
   - **`docs/DECISOES.md`:**
     - o **D-104** ("A largura dos painéis arrasta, e o texto tem papéis"): a moldura (e por que fora do painel: o memo do D-037), o gravar só no fim, os limites (240, 480 e a página com 360), o teclado e o leitor de tela, os papéis do `WLabel`, os tokens novos, o teste dos tamanhos literais, as abas da nota, e o que o inventário mostrou (o B2 tinha outra causa);
     - as emendas ao D-042, ao D-057, ao D-058, ao D-062, ao D-067 e ao D-082.
   - **`CLAUDE.md`:**
     - na regra do atomic design: "nenhum tamanho de letra literal fora dos temas; o texto tem papel (`WLabelRole`: `text`, `meta`, `group`)";
     - perto do `UiZoom`: "a largura dos painéis é da moldura (`ResizableSide`), não do painel, e é lógica (dentro do `UiZoom`)".
   - **`docs/AJUSTES-USO.md`:** o B1 e o B2 marcados como resolvidos, com as causas de verdade, e a tabela do resumo atualizada. O item 4 do conserto (as abas) diz que os comentários e as alterações já eram painéis separados.
3. **A revisão cética** (abaixo).
4. **Pare antes do commit.** Mensagem proposta: `feat: a largura dos painéis arrasta, e o texto dos painéis tem papéis`. O corpo, em português, diz o B1, o B2, as abas da nota e os defeitos da mesma classe consertados, e termina com o `Co-Authored-By`.

## A revisão cética (lista para o revisor)

Desconfie de cada linha. Para cada item, diga "conferido" com a prova (o teste, a linha ou o comando) ou abra uma pendência.

**O B1:**
- [ ] O `settings.json` é gravado só no fim do arrastar? Prove com o teste dos 20 passos, e procure cada chamada do `setPanelWidth`.
- [ ] O painel memoizado não se refaz durante o arrastar? Prove com o `identical`, e confira a chave do `_memoized('left', …)`: a largura não entrou nela.
- [ ] Algum painel ainda diz a sua largura? `grep -rn "SidePanel(" lib/` e procure um `width:` em cada um.
- [ ] O Localizar e o painel de baixo guardam larguras separadas?
- [ ] A alça tem nome, valor e as ações para o leitor de tela, e funciona só pelo teclado?
- [ ] As larguras são lógicas (dentro do `UiZoom`)? Com a interface em 200 %, um painel de 240 tem 480 pixels físicos, e não 240.
- [ ] Nada estoura em 800×600 com os dois painéis no máximo?

**O B2:**
- [ ] O `small` sumiu (`grep -rn "small:" lib/src/ui`)? Cada uso virou o papel do inventário, e não um papel no chute?
- [ ] O teste dos tamanhos literais existe e pegaria um `fontSize: 11` novo? Ponha um de propósito, rode, e tire.
- [ ] O Clássico 97 continua com os tamanhos dele (12 e 11)?
- [ ] O nome do cartão de estilo cabe, ou o ponto de parada foi respeitado?

**As abas da nota:**
- [ ] A aba escolhida não é guardada em lugar nenhum?
- [ ] Os textos novos estão nos dois `.arb`?

**Gerais:**
- [ ] Cada suspeita (B1: 1 a 4) tem um teste, ou a anotação de que o teste não falhou?
- [ ] Algum conserto entrou sem um teste vermelho antes? Se entrou, ele sai.
- [ ] O `flutter analyze` está limpo, o `./test.sh` verde, a integração verde, e o RSS dentro de ~5 MB da base?

## Arquivos que mudam

| Arquivo | O que muda |
|---|---|
| `lib/src/ui/panel_widths.dart` (novo) | o `PanelId`, o `fitPanelWidth` e o `stepPanelWidth` |
| `lib/src/ui/molecules/resizable_side.dart` (novo), `side_panel.dart` | a moldura; o `SidePanel` sem a largura |
| `lib/src/settings/settings.dart` | o `larguraPaineis` |
| `lib/src/ui/pages/editor_page.dart` | a moldura nos dois lados |
| `lib/src/ui/tokens/tokens.dart`, `themes/classico97.dart` | o `group`, o `ruler`, o `badge`, o `sample`, o `glyph` e o `stylePreview` |
| `lib/src/ui/atoms/w_label.dart` e os 29 arquivos com `small: true` | o `WLabelRole` |
| `binder_panel.dart`, `notes_panel.dart`, `inspector.dart`, `style_card.dart`, `ruler.dart`, `font_picker.dart`, `page_dialogs.dart` e os outros painéis | os tamanhos, os campos e as larguras |
| Se o teste da suspeita 3 falhar: `preferences_view.dart` | os 320 como máximo |
| `lib/l10n/app_pt.arb`, `app_en.arb` | a alça e as abas da nota |
| Os testes: `panel_widths_test.dart`, `panels_resize_test.dart` e `panels_inventory_test.dart` (novos), `settings_test.dart`, `tokens_test.dart`, `atoms_test.dart`, `fase3_notes_test.dart`, `fase2b_panels_test.dart`, e `integration_test/panels_test.dart` (novo) | os cenários |
| `docs/DECISOES.md`, `docs/AJUSTES-USO.md`, `CLAUDE.md` | os registros |

## Pontos de parada

Pare e pergunte ao Francisco:
- se a área visível for ao motor mais de uma vez por quadro do arrastar (Fase 1);
- se o nome do cartão de estilo com 14 não couber na faixa ou na janela dos estilos;
- se algum dos 96 `small` não se encaixar em `text`, `meta` ou `group`;
- se o comportamento achado não bater com este plano: descreva o que viu e proponha o caminho antes de escrever;
- antes da Fase 6, para rodar a integração;
- se a memória (mediana de 3 do `tool/bench.sh`) crescer mais de ~5 MB;
- antes de qualquer commit ou push.

## Resultados (o executor preenche)

| | Antes | Depois |
|---|---|---|
| Testes (unidade + widget + nativo) | 1010 Dart + 59 nativos | 1064 Dart (e o inventário, pulado) + 59 nativos |
| Integração | | 9 arquivos e o fechar da janela, verdes (676 s). O `panels_test` (novo): 4 cenários em ~33 s |
| RSS do bench, mediana de 3 | 450,6 MB com o capítulo (pico 480,3) | Lado a lado no mesmo dia (`tool/ab.py ac82df3`): 455,9 → 456,5 MB (3 rodadas) e 455,5 → 456,0 (5). Anônima depois de rolar: +4,9 e −4,4 (ruído) |
| Usos do `small` | 96 | 0 |
| Tamanhos de letra literais em `lib/src/ui` (fora dos temas) | 8 | 0 |

**O inventário:**

| Medida | Resultado | Decisão |
|---|---|---|
| A área visível por quadro do arrastar | 1 por quadro (20 em 20 passos), nada depois de parar | Passa no portão |
| O cartão de estilo com o nome em 14 | Cabe na altura em todos os temas (sem estouro). Na largura, não: "Corpo de texto" pede 92 px (96 na Ubuntu) e o cartão de 92 da faixa dá 74; "Título do livro" pede 86. Hoje (10) pedem 66 e 61 | Ponto de parada: perguntar |
| Os apelidos da nota em 240 (px) | 63 (103 em 280, 143 em 320), com o tipo fixo em 140 | Suspeita 1 de pé |
| Os recuos do Formatar em 240 (px) | 63,7 cada; sobram 27 px de texto, e "-1,25" na Roboto 14 pede 30,2 | Suspeita 2 de pé |
| As Preferências em 200 %, 1366×768 | Estouram o Acesso rápido (113 px, `preferences_view.dart:339`) e os Atalhos (136 px, `:415`). Geral, Aparência, Acessibilidade e Privacidade cabem | Suspeita 3 de pé |
| A página com os dois painéis em 480, 1366 a 150 % (px lógicos) | 0, com estouro de 217 px (`editor_template.dart:61`). Em 240: 262,7 (abaixo de 360: o mínimo do painel ganha) | Suspeita 4 de pé |

**A classificação dos `small`** (anexe a lista: o arquivo, a linha e o papel; aqui, só os totais):

| Papel | Quantos |
|---|---|
| `text` | 0 |
| `meta` | 65 |
| `group` | 31 |

**As causas e os defeitos:**

| Item | Vermelho antes? (mensagem) | Verde depois de |
|---|---|---|
| B1 · a largura é do painel | `bySemanticsLabel('Largura do painel Fichário')`: nenhum widget (não havia alça) | `ResizableSide`; o `SidePanel` sem `width` |
| B1 · o gravar a cada passo | o mesmo (sem alça). O teste dos 20 passos conta as gravações | 0 durante o arrasto, 1 ao soltar |
| B1 · 1 · os apelidos da nota | Expected ≥160, Actual 63.0 | um embaixo do outro abaixo de ~300 px |
| B1 · 2 · os recuos do Formatar | Expected ≥96, Actual 63.67 | quebram em duas linhas abaixo de ~280 px |
| B1 · 3 · as Preferências em 200 % | RenderFlex overflowed by 113 pixels (e 55 nas Informações) | 320 vira o máximo; os botões das propriedades quebram |
| B1 · 4 · a página com os dois painéis largos | Expected 240, Actual 280 (o esqueleto); o defeito está no inventário: 217 px de estouro | `fitPanelWidth`: os painéis cedem |
| B2 · o `small` com três papéis | não compilava (`WLabelRole`, `group`). Refeito na Fase 7, desfazendo o conserto: Actual w400 | `WLabelRole`; `grep small:` dá zero |
| B2 · os tamanhos literais | 8 arquivos e linhas listados pelo teste | zero fora de `tokens/` |
| B2 · as cenas do fichário | não compilava. Refeito na Fase 7, desfazendo o conserto: Actual 13.0 | o `body` |
| B2 · os cartões de estilo | não compilava. Refeito na Fase 7, desfazendo o conserto: Actual 10.0 | 14 na janela e na galeria; 10 na faixa |
| As abas da nota | nenhum widget com os rótulos das abas; depois, "Ligações (1) cortado" em terços iguais | `_NoteTab` e o `WSegmented.byLabel` |

**Pendências da revisão cética:**
- Com o foco no documento, o Tab é do texto: nenhum painel, nem a alça, é alcançado por ele a partir do documento. Já era assim antes desta etapa.
- A alça não foi vista nem ouvida à mão (nem o Orca): só pelos testes.
- Pelo teclado, uma tecla segurada grava o `Settings` a cada repetição (o "uma vez, no fim" vale para o arrastar).
- Os tamanhos padrão da letra continuam escritos no `tokens.dart` (a definição dos tokens, fora de `themes/`): o teste exclui a pasta `tokens/`.
- Escolhas minhas na classificação, para conferir na tela: o comentário da alteração, os cabeçalhos das colunas dos recentes (`meta`), o título do gráfico das metas e o nome da propriedade no Revelar (`group`). O atalho no cartão de estilo passou de 9 para 10, e os nomes dos grupos da faixa ficaram em negrito.

**A revisão cética (a prova de cada item):**

| Item | Prova |
|---|---|
| Grava só no fim do arrastar | o cenário dos 20 passos. O `setPanelWidth` só é chamado no `onCommit` da moldura, e o `onHorizontalDragUpdate` só faz `setState` |
| O painel memoizado não se refaz | o cenário do `identical`; a chave do `_memoized` não tem largura |
| Nenhum painel diz a largura | o `SidePanel` não tem mais o parâmetro (o analyze recusaria) |
| Localizar e painel de baixo separados | o cenário do fichário em 360 e do Localizar em 400 |
| A alça no leitor de tela e no teclado | os cenários do Semantics, do ←, do Home, End e Enter |
| Larguras lógicas | o cenário de 240 a 200 % (480 na tela) |
| 800×600 com os dois no máximo | o cenário de mesmo nome |
| `small` sumiu | `grep -rn "small:" lib/src/ui`: nada |
| O teste dos literais pega um novo | um `fontSize: 11` posto no `binder_panel.dart`: falhou com o arquivo e a linha; tirado |
| Clássico 97 com os tamanhos dele | o `body` 12 e o `bodySmall` 11 não mudaram; o `group` é 11 |
| O cartão de estilo | o ponto de parada foi respeitado (14 na janela e na galeria) |
| A aba escolhida não é guardada | o `_tab` volta a `text` no `_show`; não vai ao `Settings` |
| Textos nos dois `.arb` | as 5 chaves novas no pt e no en |
| Analyze, testes, integração e memória | `flutter analyze` limpo, `./test.sh` verde, integração verde (o `panels_test` repetido depois dos consertos da revisão), memória dentro do ruído |
| Conserto sem vermelho antes | o `FocusTraversalGroup` da moldura entrou sem prova: os testes passam sem ele, e ele saiu |

**Achados da revisão (com o teste vermelho antes):**
- Numa janela sem espaço, → na alça trocava a largura guardada de 480 por 256, sem mudar a tela. Agora só grava o que muda.
- O Ctrl+Home na alça levava a largura a 240. As teclas com Ctrl, Alt ou Super passam direto.
- Na Fase 3: a faixa estourava 0,978 px, porque a largura dos nomes dos grupos era medida com o texto normal.

**Testes que já existiam e mudaram de propósito:**
- `fase2b_panels_test`: conferia 280 px e as cores em duas linhas redimensionando só a superfície; agora redimensiona a janela (os painéis se ajustam à largura dela). O que confere não mudou; o nome diz "de quem nunca arrastou".
- `fase3_notes_test`: as ligações e as menções são procuradas na aba Ligações; "Com eventos, abre na vista da linha do tempo" passa a conferir que a nota abre em Texto e que os eventos estão na aba.
- Nos testes novos, escritos na Fase 2: o Tab até a alça parte de dentro do painel, e o arrasto espera o duplo clique.

**O que o inventário achou além do plano:**
- As cenas do fichário não usam o `WLabel(small: true)`: o `_SceneRowView` usa o `t.font.bodySmall` direto. Por isso nenhum dos 96 é `text`. O conserto é o mesmo (passam para o `body`).
- Os `meta` marcados "cor normal" ou "o tom do campo" não são apagados hoje: o `WLabel` aceita o `tone` explícito por cima do papel, e a cor deles não muda.
- Fora das suspeitas: com a interface em 200 %, as Informações dos bastidores estouram 55 px (`file_panel.dart:452`, os dois botões das propriedades).

## Anexo · A classificação dos 96 `small` (as linhas do commit ac82df3)

| Onde (`lib/src/ui/`) | Papel | O que é |
|---|---|---|
| `atoms/w_checkbox.dart:137` | `meta` | o texto à direita da caixa |
| `molecules/measure_field.dart:120` | `meta` | a unidade |
| `molecules/measure_field.dart:134` | `group` | o rótulo curto em cima do campo |
| `molecules/measure_field.dart:154` | `group` | o nome do campo na faixa |
| `molecules/ribbon_group.dart:88` | `group` | o nome do grupo da faixa |
| `molecules/inspector_section.dart:80` | `group` | o rótulo do LabeledRow |
| `organisms/compile_dialog.dart:589` | `meta` | a contagem de capítulos |
| `organisms/compile_dialog.dart:619` | `meta` | a nota |
| `organisms/command_palette.dart:473` | `group` | o cabeçalho de seção dos resultados |
| `organisms/command_palette.dart:480` | `meta` | a contagem da seção |
| `organisms/command_palette.dart:591` | `meta` | o menu do comando |
| `organisms/command_palette.dart:595` | `meta` | o atalho |
| `organisms/command_palette.dart:654` | `meta` | a página |
| `organisms/command_palette.dart:711` | `meta` | o atalho |
| `organisms/watermark_dialog.dart:60` | `group` | o nome de um grupo da janela |
| `organisms/watermark_dialog.dart:105` | `meta` | a nota |
| `organisms/binder_panel.dart:452` | `meta` | as palavras do livro |
| `organisms/binder_panel.dart:573` | `group` | Status |
| `organisms/binder_panel.dart:587` | `group` | Rótulo |
| `organisms/binder_panel.dart:609` | `group` | Sinopse |
| `organisms/book_dialogs.dart:81` | `group` | o rótulo do título |
| `organisms/book_dialogs.dart:133` | `group` | o rótulo do lugar |
| `organisms/book_dialogs.dart:154` | `meta` | a nota do lugar |
| `organisms/book_dialogs.dart:313` | `group` | o rótulo do título |
| `organisms/book_dialogs.dart:326` | `group` | o rótulo do nível |
| `organisms/book_dialogs.dart:348` | `meta` | a nota das partes |
| `organisms/book_dialogs.dart:357` | `meta` | a contagem achada |
| `organisms/book_dialogs.dart:363` | `meta` | a contagem de cenas |
| `organisms/book_dialogs.dart:417` | `meta` | o progresso (cor normal) |
| `organisms/find_panel.dart:418` | `meta` | o estado da busca (ou o erro) |
| `organisms/find_panel.dart:437` | `meta` | a nota (procurando, nada achado) |
| `organisms/find_panel.dart:463` | `meta` | mais ocorrências |
| `organisms/find_panel.dart:524` | `meta` | capítulos não lidos |
| `organisms/find_panel.dart:544` | `meta` | o total do capítulo |
| `organisms/find_panel.dart:559` | `meta` | mais no capítulo |
| `organisms/find_panel.dart:664` | `meta` | a página |
| `organisms/start_screen.dart:229` | `meta` | a pasta e a data |
| `organisms/reference_dialogs.dart:78` | `group` | o rótulo do nome |
| `organisms/reference_dialogs.dart:95` | `meta` | o erro do nome |
| `organisms/reference_dialogs.dart:101` | `group` | o nome da lista |
| `organisms/reference_dialogs.dart:104` | `meta` | sem marcadores |
| `organisms/reference_dialogs.dart:292` | `meta` | a lista vazia |
| `organisms/reference_dialogs.dart:309` | `group` | Inserir como |
| `organisms/recent_list.dart:50` | `meta` | o cabeçalho de coluna |
| `organisms/recent_list.dart:58` | `meta` | o cabeçalho de coluna |
| `organisms/recent_list.dart:66` | `meta` | o cabeçalho de coluna |
| `organisms/recent_list.dart:141` | `meta` | a pasta |
| `organisms/recent_list.dart:147` | `meta` | a data |
| `organisms/templates_dialog.dart:46` | `meta` | sem modelos |
| `organisms/templates_dialog.dart:147` | `meta` | a nota |
| `organisms/templates_dialog.dart:163` | `meta` | o aviso |
| `organisms/reading_view.dart:60` | `meta` | a página |
| `organisms/reading_view.dart:65` | `meta` | a dica |
| `organisms/comments_panel.dart:242` | `meta` | o autor e a data |
| `organisms/status_bar.dart:252` | `meta` | o progresso (cor normal) |
| `organisms/status_bar.dart:267` | `meta` | a porcentagem (cor normal) |
| `organisms/status_bar.dart:399` | `meta` | um campo da barra (o tom do campo) |
| `organisms/status_bar.dart:405` | `meta` | um campo da barra (o tom do campo) |
| `organisms/status_bar.dart:452` | `meta` | o zoom (cor normal) |
| `organisms/status_bar.dart:500` | `meta` | a memória |
| `organisms/changes_panel.dart:142` | `meta` | a contagem |
| `organisms/changes_panel.dart:260` | `meta` | o autor e a data |
| `organisms/changes_panel.dart:267` | `meta` | a observação da alteração (cor normal) |
| `organisms/goals_dialog.dart:182` | `meta` | a dica |
| `organisms/goals_dialog.dart:215` | `group` | o nome do gráfico |
| `organisms/paragraph_dialog.dart:147` | `group` | o nome de um grupo da janela |
| `organisms/paragraph_dialog.dart:173` | `meta` | a nota |
| `organisms/paragraph_dialog.dart:188` | `meta` | a nota |
| `organisms/paragraph_dialog.dart:243` | `meta` | sem tabulações |
| `organisms/page_dialogs.dart:62` | `group` | o rótulo do texto do link |
| `organisms/page_dialogs.dart:70` | `group` | o rótulo do endereço |
| `organisms/font_picker.dart:283` | `group` | o cabeçalho de seção das fontes |
| `organisms/inspector.dart:175` | `group` | Recuos |
| `organisms/inspector.dart:220` | `group` | Fundo do parágrafo |
| `organisms/inspector.dart:253` | `group` | Tamanho da página |
| `organisms/inspector.dart:265` | `group` | Margens |
| `organisms/inspector.dart:288` | `meta` | o tamanho da imagem (cor normal) |
| `organisms/inspector.dart:367` | `group` | Estilo |
| `organisms/inspector.dart:402` | `group` | Cor da fonte |
| `organisms/inspector.dart:420` | `group` | Realce |
| `organisms/inspector.dart:574` | `group` | o nome da propriedade no Revelar |
| `organisms/styles_dialog.dart:87` | `meta` | o erro do nome |
| `organisms/shortcut_dialog.dart:141` | `meta` | o atalho atual |
| `organisms/shortcut_dialog.dart:155` | `meta` | o erro |
| `organisms/shortcut_dialog.dart:164` | `meta` | o conflito |
| `organisms/notes_panel.dart:420` | `meta` | o tipo da nota |
| `organisms/notes_panel.dart:502` | `group` | Ligações |
| `organisms/notes_panel.dart:514` | `group` | Mencionada em |
| `organisms/notes_panel.dart:601` | `meta` | o "quando" do evento |
| `organisms/notes_panel.dart:679` | `meta` | os apelidos na lista |
| `organisms/zen_view.dart:154` | `meta` | a dica de sair |
| `organisms/zen_view.dart:175` | `meta` | as palavras e os minutos |
| `organisms/preferences_view.dart:291` | `meta` | a nota |
| `organisms/preferences_view.dart:410` | `meta` | a nota |
| `organisms/preferences_view.dart:534` | `meta` | a nota |
| `organisms/snapshots_dialog.dart:258` | `meta` | o subtítulo (data e palavras) |
