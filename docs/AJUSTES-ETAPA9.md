# Ajustes do uso · Etapa 9 (as famílias de tema, o Clássico 97 inteiro, a mão e os componentes)

Plano de execução para um agente (Sonnet) implementar, testar e revisar a Etapa 9. Escrito em 05/12/2026, sobre a árvore da Etapa 8 (ainda sem commit; o executor parte do commit dela). As linhas citadas podem ter andado. Segue o molde dos `docs/AJUSTES-ETAPA4.md` a `ETAPA8.md`.

Esta etapa não tem motor novo: é Flutter, os tokens e o perfil do LibreOffice (dois esquemas de papel a mais). Não há sondas do `lok_script`. No lugar delas, a Fase 1 faz uma sonda da preferência do sistema e quatro inventários medidos.

## Contexto

O Francisco usou o Quill no Clássico 97 e achou três coisas (05/12/2026):

- **C9.1 · Falta coisa no Clássico 97.** Funções dos temas modernos não existem nele.
- **C9.2 · O texto dos menus é pequeno.**
- **C9.3 · Sem a mãozinha.** Passar o mouse por cima dos menus e de muitos botões mostra a seta, não a mão.

E pediu três outras:

- **C9.4 · O Clássico 97 escuro,** no estilo das capturas que ele mandou: o MPC-HC escuro, o RetroBar "Windows 95-98 Dark" e o XP clássico escuro. Isso dá cinza-carvão, biséis e o destaque azul-marinho.
- **C9.5 · As famílias de tema.** Cada tema tem uma variante clara e uma escura, e um botão troca entre Claro, Escuro e Seguir o sistema. Assim um escuro novo não é um tema novo. O Sépia ganha o escuro dele, quente.
- **C9.6 · A componentização.** A interface copia o mesmo código em muitos lugares.

**Decidido com o Francisco** (05/12/2026):
- **As famílias:**
  - Moderno: o Claro e o Escuro de hoje;
  - Sépia: o de hoje e um Sépia escuro novo, quente;
  - Alto contraste: o claro e o escuro de hoje;
  - Clássico 97: o de hoje e o Clássico 97 escuro novo.
- **O modo tem três escolhas:** Claro, Escuro e Seguir o sistema.
  - Numa instalação nova, o modo é Seguir o sistema, com a família Moderno.
  - Quem já usa não vê mudança: o tema guardado vira a família e o modo dele.
- **O zen segue o modo.** O botão do papel do zen troca só a família (Sépia, Moderno, Alto contraste); o claro ou o escuro vem do modo do app.
- **O Clássico 97 continua com 12 e 11.** O texto dos menus fica em 12 px nele. O conserto do C9.2 é o `textTheme` e a mão, e não o tamanho.
- **A acessibilidade vem depois** desta etapa, numa auditoria própria (WCAG 2.2 AA, com o eMAG e a NBR 17060 como referência). Esta etapa não a antecipa, mas não piora nada que ela vá medir.

## As causas e os defeitos da mesma classe

### C9.3: a mão é do Material só na web

O Flutter dá a mão (`SystemMouseCursors.click`) aos botões do Material pelo `WidgetStateMouseCursor.adaptiveClickable`, que **só dá a mão na web**. No Linux, dá a seta. O `toThemeData` (`tokens.dart`, perto da linha 391) não diz um `mouseCursor` em nenhum tema de botão, então:

- os `MenuItemButton` (a barra de menus do Clássico, os menus de contexto e os do Exibir) mostram a seta;
- os 74 `TextButton` (em 28 arquivos) e os 19 `FilledButton` (em 14) dos diálogos e dos painéis mostram a seta.

**A mesma classe:** os `GestureDetector` que clicam e não dizem o cursor. A contagem desta investigação foi:

- **23 `GestureDetector` em 19 arquivos;**
- **com o cursor:** os átomos (`w_button`, `w_switch`, `w_checkbox`, `w_segmented`), o `style_card` e as linhas dos painéis;
- **sem o cursor:**
  - a aba do documento (`doc_tabs.dart:269`);
  - a seta do fichário (`binder_panel.dart:717`);
  - a grade do tamanho da tabela (`table_size_dialog.dart:85`).

  A Fase 1 confirma a lista com o inventário da mão.

### C9.2: o `textTheme` não é dos tokens

O `toThemeData` diz o texto do `popupMenuTheme` e do `menuButtonTheme` (o `font.body`), mas não monta o `textTheme`. Tudo o que o Material escreve sozinho usa os tamanhos do M3:

- **o título do `AlertDialog`:** o `headlineSmall`, de 24;
- **o conteúdo:** o `bodyMedium`, de 14;
- **o botão:** o `labelLarge`, de 14;
- **a dica:** o `bodySmall`, de 12.

No Clássico 97, o título de um diálogo sai com 24 numa janela de texto 12.

**Mais uma suspeita:** algum texto do Material que não use o `fontFamily` do tema. A Liberation Sans do Clássico é a do D-034. O inventário dos tamanhos mede isso também.

### C9.1: o que só a faixa tem

A regra do PLANO 5.2 diz que nenhum comando existe num lugar só. Os menus do Clássico (`editorMenus`, `lib/src/commands/menus.dart`) são feitos só de ids do `CommandRegistry`. **A faixa fura a regra de dois jeitos:**

1. **Os ids que a faixa monta e os menus não têm:**
   - a largura e a página inteira: `ViewCommandIds.fitWidth` e `fitPage`;
   - os leiautes: `layoutSingle`, `layoutMulti` e `layoutBook`;
   - a barra de estado: `statusBar`.

   A lista sai do inventário da Fase 1, comparando os ids da faixa com os dos menus e das barras do Clássico, e não desta investigação.
2. **Os controles que chamam o `doc` direto, sem comando:**
   - o tamanho da imagem em cm (`doc.setGraphicSizeCm`, `ribbon.dart:1648`);
   - a cor da página (`doc.setPageColor`, `:880`);
   - o tamanho da página (`setPageSize`, `:829`) e o controle da linha `:840`;
   - a cor da fonte (`setFontColor`, `:1237`), o fundo do parágrafo (`setParagraphBackground`, `:1251`) e o realce (`setHighlight`, `:1263`).

   No Clássico, nenhum deles tem caminho.
3. **Os seletores pobres do Clássico.** O estilo, a fonte e o tamanho do Clássico são `WDropdown` simples (`classic_bars.dart:173`, `:186` e `:197`). A faixa tem o `FontPicker` (com a prévia e as recentes) e a galeria de `StyleCard`. O Word 97 também mostrava a fonte e o estilo com a prévia na lista.

### C9.5: o tema é um id solto, e o escuro é um atalho

- **Os temas soltos.** Os temas são seis ids soltos: `builtInThemes` (`themes.dart:20`), `themeChoices` (`theme_labels.dart`), `Settings.theme` e os comandos `'$themeCommandPrefix$id'` (`editor_page.dart:1229`). Nada diz que o Sépia não tem escuro.
- **O botão escuro da faixa** (`editor_page.dart:1569`) **é um defeito da mesma classe.** Ele alterna entre `'claro'` e `'escuro'`, então quem está no Sépia, no Alto contraste claro ou no Clássico vai para o Moderno escuro e perde o tema.
- **O `enginePaper` (D-074)** escolhe o irmão claro de um tema escuro à mão (`isHighContrast(t) ? altoContrasteClaro : claro`). Um Sépia escuro inverteria o papel do Claro, branco, e perderia o tom creme; um Clássico escuro também.
- **O papel do zen** (`Settings.zenPaper`, um id de tema) cicla `sepia → claro → escuro` (`editor_page.dart:2212`), fora de qualquer família.
- **Seguir o sistema:** o motor do Flutter no Linux lê a preferência. Nesta máquina, em 05/12/2026:
  - **o que a biblioteca mostra.** A `libflutter_linux_gtk.so` (Flutter 3.47.4) tem o `fl_settings_portal`, que lê o `org.freedesktop.appearance color-scheme` do portal, e o `fl_gnome_settings`, que lê o `gtk-theme`, procura o `-dark` e ouve o `changed::gtk-theme`. Os dois mandam o `platformBrightness` pelo canal de configurações;
  - **os valores lidos:**
    - o portal respondeu `1` (prefere escuro);
    - o `gsettings color-scheme` é `'default'`;
    - o `gtk-theme` é `'WhiteSur-Dark'`.
  - **O que falta saber:** se o Flutter dá `dark` aqui e se ele muda ao vivo. É a sonda da Fase 1.

### C9.4: o bisel que assume o claro

O desenho do bisel (`ComponentStyle.bevel`) aparece em 10 arquivos. As cores vêm dos tokens (`bevelLight`, `bevelDark`), mas ninguém nunca desenhou um bisel escuro.

**Suspeitas:**
- um branco ou um preto tirado de outro token por ser o "claro" do 97, por exemplo o `surfaceLowest` como fundo de campo, que no 97 é branco;
- a dica amarela (`tertiaryContainer` #FFFFE1) que vira um bloco claro no escuro.

O inventário do bisel, na Fase 1, mede.

**A janela de contraste do Clássico escuro.** O `tokens_test` pede três coisas:
- o `primary` sobre a `surface` com 3:1;
- o `onPrimary` sobre o `primary` com 4,5:1;
- o `onSurface` sobre a `surface` com 4,5:1.

O azul-marinho do 97 (#000080) com texto branco passa no segundo e falha no primeiro sobre um cinza-carvão. Com a superfície em torno de #333333 (luminância ≈ 0,033), o azul precisa de uma luminância entre ≈ 0,15 (os 3:1) e ≈ 0,18 (o branco ainda com 4,5:1 por cima). É um azul do 97 mais claro, perto de #3A5FCD. O marinho escuro fica para onde não é texto nem contorno: a faixa do título do diálogo e o fundo do item escolhido (o `primaryContainer`, com o `onPrimaryContainer` claro).

### C9.6: o mesmo código em muitos lugares

- **As linhas dos painéis.** Comentários, Estrutura, Alterações, Localizar e Notas repetem o mesmo trecho:
  - `FocusableActionDetector`, `_hover`, `_focused`, o anel do foco, `mouseCursor` e `GestureDetector`;
  - nos arquivos `comments_panel.dart:298`, `outline_panel.dart:255`, `changes_panel.dart:224`, `find_panel.dart:616` e `notes_panel.dart:679`.

  O fichário (`binder_panel.dart:799` e `:923`), a paleta (`command_palette.dart:544`) e a cortiça (`corkboard.dart:513`) fazem o mesmo com o `MouseRegion`.
- **Os diálogos:**
  - 21 `AlertDialog` em 14 arquivos e 27 `showDialog`;
  - cada um monta o próprio título, os botões (`TextButton` e `FilledButton` do Material) e o Esc;
  - no Clássico, os botões dos diálogos saem com o raio e o realce do M3, e não com o bisel.
- **Os controles da faixa** (`ribbon.dart`, 1718 linhas) que o Clássico precisa (a fonte, o tamanho, o estilo e as três cores) estão escritos dentro da faixa, e não como moléculas. Por isso o Clássico os reescreveu, mais pobres.

## O desenho

### C9.5: as famílias (Composite pequeno e uma função pura)

Um arquivo novo, `lib/src/ui/tokens/themes/families.dart`:

```dart
/// O modo do tema: as três escolhas do botão (D-105).
enum QuillThemeMode { claro, escuro, sistema }

/// Uma família: as duas variantes de um tema. A variante é um QuillTokens
/// inteiro (os ids de hoje ficam: 'claro', 'escuro', 'sepia'...).
class ThemeFamily {
  const ThemeFamily({required this.id, required this.light, required this.dark, this.zen = true});
  final String id;            // 'moderno', 'sepia', 'altoContraste', 'classico97'
  final QuillTokens light, dark;
  final bool zen;             // entra no ciclo do papel do zen (o Clássico, não)
  QuillTokens variant(Brightness b) => b == Brightness.dark ? dark : light;
}

const themeFamilies = [moderno, sepiaFamily, altoContraste, classico97Family];

ThemeFamily familyById(String id);              // a primeira, se não existe
ThemeFamily familyOf(QuillTokens variant);      // a família de uma variante

/// O tema da tela: a família, o modo e o brilho do sistema. Pura.
QuillTokens resolveTheme(String family, QuillThemeMode mode, Brightness system);

/// O tema antigo (o 'tema' do settings.json até a Etapa 8) em família e modo.
({String family, QuillThemeMode mode}) migrateThemeId(String old);
```

- **O `builtInThemes`** passa a ser derivado das famílias: as oito variantes, e as duas novas são o `sepiaEscuro` e o `classico97Escuro`. O `paperSchemes` (o perfil) ganha os dois esquemas novos, o `PsitoQuillSepiaEscuro` e o `PsitoQuillClassicoEscuro`, que são só registrados.
- **O `isHighContrast`** passa a perguntar à família (`familyOf(t).id == 'altoContraste'`), e não ao prefixo do id.
- **O `enginePaper` (D-074)** usa a família:
  - o tema escuro pede o `familyOf(t).light.paperScheme` e inverte para o papel dele;
  - o `if` do alto contraste some.

  Um teste exige que, para toda família, o esquema do escuro seja o do claro.
- **As preferências** ganham duas chaves novas no `settings.json`:
  - `temaFamilia` e `temaModo`;
  - a `zenFamilia` substitui a `zenPapel`.

  O `tema` e o `zenPapel` velhos só são lidos quando as chaves novas não existem, e passam pelo `migrateThemeId`. Eles não são mais gravados.

  Não dá para usar o mesmo nome: `'sepia'` e `'classico97'` são ao mesmo tempo um id de variante e um id de família, e só a chave nova separa os dois.
  - Sem nenhuma das duas, numa instalação nova, a família é `moderno` e o modo é `sistema`.
  - A migração do zen: o `'sepia'` vira o `sepia`, e o `'claro'` e o `'escuro'` viram o `moderno`.
    - Quem tinha o zen escuro com o app claro perde essa combinação. Isso é aceito e vai no D-105.
- **O `QuillApp`** (`app.dart`) vira um `WidgetsBindingObserver`:
  - o `didChangePlatformBrightness` chama `setState` e `_applyPaper` quando o modo é `sistema`;
  - o getter `theme` chama `resolveTheme(família, modo, platformDispatcher.platformBrightness)`, e no zen usa a `zenFamilia` com o mesmo modo.

  Nada novo é guardado: o brilho é lido na hora.
- **O botão escuro da faixa** troca o modo: se o tema da tela é escuro, o modo vira `claro`; se não, `escuro`. A família não muda. O rótulo vira "Modo escuro" (uma chave nova nos `.arb`).
- **O menu Exibir › Tema e a paleta.** As famílias vêm com o rádio, um separador e as três escolhas do modo, também com o rádio. Os comandos são:
  - `tema.familia.<id>`;
  - `tema.modo.claro`, `tema.modo.escuro` e `tema.modo.sistema`.

  O `themeChoices` vira o `themeFamilyChoices` e o `themeModeChoices`.
- **As Preferências › Aparência:** as famílias como hoje (os chips) e um `WSegmented` com Claro, Escuro e Seguir o sistema.
- **O zen:** o botão do papel cicla as famílias com `zen: true` (Sépia → Moderno → Alto contraste) e não mexe no modo.

**O padrão:** a `ThemeFamily` é um Composite pequeno (a família agrupa as variantes, e quem desenha só vê um `QuillTokens`). O `resolveTheme` é uma função pura, uma Strategy escolhida pelo modo. O app fica com o Observer do brilho do sistema.

### C9.4: as duas variantes novas

Os pontos de partida estão abaixo. Quem decide é o `tokens_test`, e o executor ajusta até passar, mantendo o tom.

- **Clássico 97 escuro** (`classico97_escuro.dart`): o mesmo `component: bevel`, o mesmo raio 0, a mesma fonte e a mesma densidade do `classico97`.
  - **A superfície e os biséis:**
    - a face, nas `surface*`: #333333;
    - o bisel claro: #5A5A5A;
    - o bisel escuro: #151515;
    - o contorno: #6E6E6E.
  - **O texto:** o `onSurface` #E6E6E6 e o `onSurfaceVariant` #B4B4B4.
  - **O azul:**
    - o `primary` é um azul do 97 clareado (perto de #3A5FCD), pela janela de contraste acima, com o `onPrimary` branco;
    - o `primaryContainer` e o `secondaryContainer` são o marinho #000080, com o texto #FFFFFF.
  - **O campo** (`surfaceLowest`): #1E1E1E.
  - **O papel e a tinta** (D-074, pela inversão): o papel #1E1E1E e a tinta #E0E0E0.
  - **A dica** (`tertiaryContainer`): um amarelo escuro, perto de #3D3A26, com o texto #F2F0D0.
  - **A seleção:** um azul que apareça no papel escuro (o alfa decide), como #885A7BD8.
  - **As etiquetas e a Revisão:** os mesmos tons da paleta de 16 cores, clareados até passar no contraste.
- **Sépia escuro** (`sepia_escuro.dart`): um escuro quente, de papel velho à luz de vela, sem azul nenhum.
  - **A superfície:** #2A2219.
  - **O texto:** #EADCC2.
  - **O papel e a tinta:** o papel #2D251B e a tinta #E8D9BE.
  - **O primary:** um dourado, perto de #D2A35A, com o `onPrimary` #2A1C06.
  - **O resto** segue o `escuro.dart`, com o tom puxado para o marrom.

**A mesma classe:** cada lugar que desenha o bisel e cada `surfaceLowest`/`tertiaryContainer` usado como "o branco do 97" é medido no inventário do bisel. O teste da família exige o mesmo `component`, `radius`, `font` e `density` nas duas variantes. As cores ficam livres.

### C9.3 e C9.2: a mão e o `textTheme` no `toThemeData`

- **A mão.** Um cursor único, no `tokens.dart`:

  ```dart
  /// A mão em tudo o que clica; a seta no que está desligado (C9.3).
  final clickCursor = WidgetStateMouseCursor.resolveWith(
    (s) => s.contains(WidgetState.disabled) ? SystemMouseCursors.basic : SystemMouseCursors.click,
  );
  ```

  - **No `toThemeData`:** ele entra no `mouseCursor` do `menuButtonTheme`, do `textButtonTheme`, do `filledButtonTheme`, do `iconButtonTheme`, do `popupMenuTheme`, do `checkboxTheme`, do `radioTheme`, do `switchTheme` e do `listTileTheme`.
  - **Nos átomos:** os que hoje escrevem o `enabled ? click : basic` à mão passam a usar o mesmo `clickCursor`. A regra fica num lugar só.
  - **Nos `GestureDetector` sem cursor:** a aba, a seta do fichário e a grade da tabela ganham o cursor, ou, onde a forma servir, passam para a `WListRow`.
- **O `textTheme`.** Ele é montado dos tokens, para todo tema:

  | Papel do M3 | Token |
  |---|---|
  | `display*`, `headline*`, `titleLarge` | `title` |
  | `titleMedium` | `subtitle` |
  | `titleSmall` | `body` em w600 |
  | `bodyLarge`, `bodyMedium` | `body` |
  | `bodySmall` | `bodySmall` |
  | `labelLarge` | `body` em w500 |
  | `labelMedium` | `bodySmall` em w500 |
  | `labelSmall` | `caption` |

  Todos levam o `fontFamily` do tema. O `tooltipTheme` também passa a usar o `bodySmall` e as cores dos tokens.

### C9.6: os componentes

**1. A `WListRow`** (`lib/src/ui/molecules/w_list_row.dart`, um Decorator: ela põe a interação em volta do conteúdo que o painel dá).

```dart
class WListRow extends StatefulWidget {
  const WListRow({
    super.key,
    required this.child,          // o conteúdo da linha, que é do painel
    required this.semanticLabel,
    this.onPressed,
    this.onSecondary,             // o menu de contexto (o clique direito e a tecla Menu)
    this.selected = false,
    this.padding,
    this.shortcuts,               // os atalhos próprios da linha (o Delete do comentário...)
  });
}
```

- **O que ela faz:** o `FocusableActionDetector`, o hover, o anel do foco, o `clickCursor`, o Enter e o Espaço para ativar, o `Semantics(button, selected)` e o desenho pelo `ComponentStyle`.
  - No moderno, o fundo suave.
  - No bisel, o fundo marinho do item escolhido, como a lista do 97.
- **Quem migra:** as cinco linhas dos painéis migram.
  - O fichário, a paleta e a cortiça migram se a forma servir.
  - Se não servir, fica escrito no plano o motivo: por exemplo, o arrastar do fichário e da cortiça.
- **O resultado medido:** o número de `FocusableActionDetector` fora dos átomos e das moléculas, de 7 para o que sobrar com motivo.

**2. O `WDialog` e o `WDialogAction`** (um Template Method: o `WDialog` fixa o esqueleto, e cada diálogo dá o conteúdo).

```dart
/// Um botão de diálogo, desenhado pela WControlSurface (o bisel no 97).
class WDialogAction {
  const WDialogAction(this.label, this.onPressed, {this.kind = WDialogActionKind.normal});
}
enum WDialogActionKind { normal, primary, danger }

class WDialog extends StatelessWidget {
  const WDialog({required this.title, required this.content, required this.actions,
                 this.width, this.semanticLabel});
}

/// O showDialog com o WDialog e o foco no primeiro campo ou na ação principal.
Future<T?> showWDialog<T>(BuildContext context, {required WidgetBuilder builder});
```

- **O que ele dá a todos:**
  - o título no `title` do tema (o fim dos 24 do M3);
  - o Esc fecha e o Enter roda a ação `primary`, se ela está ligada e o foco não está num campo de várias linhas;
  - a ordem dos botões e o foco visível;
  - o desenho no `ComponentStyle`: no 97, o bisel de janela e os botões com bisel.
- **Uma molécula para os botões soltos fora dos diálogos:** os `TextButton` que são links ou ações nos painéis viram o `WTextButton`, que já existe e é ampliado se preciso.
- **A regra da casa** é um teste novo, `test/unit/ui_rules_test.dart`, no molde do `tokens_test`: nenhum `AlertDialog(`, `TextButton(`, `FilledButton(`, `OutlinedButton(` ou `ElevatedButton(` em `lib/src/ui/` fora de `atoms/` e `molecules/`. As exceções são listadas no próprio teste, uma a uma, com o motivo.
- **O resultado medido:** os 21 `AlertDialog`, os 74 `TextButton` e os 19 `FilledButton` fora dos átomos, de 114 para 0, ou para as exceções com motivo.

**3. Os controles comuns da faixa e do Clássico.** Eles saem de `ribbon.dart` para `lib/src/ui/molecules/`, e cada um tem um parâmetro `compact` para a barra do 97 (26 px):

| Molécula | O que é | A faixa | O Clássico |
|---|---|---|---|
| `FontNameField` | o `FontPicker` com a prévia e as recentes | hoje, em `:1274` | no lugar do `WDropdown` de `:186` |
| `FontSizeField` | o tamanho | `:1301` | `:197` |
| `ParagraphStyleField` | o estilo, com a prévia na lista (como no Word 97) | a galeria fica | no lugar do `WDropdown` de `:173` |
| `FontColorButton`, `HighlightButton`, `ParagraphBackgroundButton` | as três cores (`ColorMenuButton`) | `:1237`, `:1251`, `:1263` | novos na barra de formatação |

**4. As capacidades sem comando viram comandos.** Isso segue o PLANO 5.2: o que não cabe na barra do 97 vai aos menus pelo `CommandRegistry`, que já é o que a paleta usa.
- **O tamanho da imagem** (`layout.tamanhoImagem`) abre um `WDialog` com as duas `MeasureField` e o cadeado, as mesmas da faixa. Ele fica desligado sem imagem escolhida e vai ao menu Formatar.
- **A cor da página** (`layout.corPagina`) abre um `WDialog` com o `SwatchRow` e o "Sem cor". Ela vai ao Formatar › Página.
- **O tamanho da página e o controle de `ribbon.dart:840`:** se não houver comando, viram comandos do mesmo jeito. O inventário diz.
- **A faixa continua com os controles dela, mais ricos.** O comando é o segundo caminho, e não a troca.

**O padrão:** a faixa e o Clássico são duas vistas do mesmo `CommandRegistry` e das mesmas moléculas (o Command e o Atomic design do PLANO 5.2). O inventário vira um teste de paridade, para a regra não furar de novo.

## Como trabalhar (vale para todas as fases)

- **BDD e TDD.** Cada cenário (Dado / Quando / Então) vira um teste com o nome do cenário, em português. O teste falha primeiro, pelo motivo certo, e você anota a mensagem. Só então vem o código.
- **As suspeitas** (a família da fonte no Material e o branco do 97 no bisel) seguem a regra das suspeitas: o teste vem antes. Se ele não falhar, a suspeita cai e você anota. Um conserto "por via das dúvidas" é proibido.
- **O código para gente ler:**
  - nomes que dizem o papel (`resolveTheme`, `clickCursor`, `WListRow`), funções curtas e um comentário em português que diz o porquê, não o quê;
  - cada padrão novo vai na tabela do `docs/ARCHITECTURE.md`, com o nome e o motivo: o Composite da família, a Strategy do modo, o Observer do brilho, o Decorator da linha e o Template Method do diálogo.
- **A migração dos diálogos e das linhas é mecânica,** mas cada arquivo migrado roda os testes dele antes do próximo. Um diálogo que muda de comportamento (o Enter, o foco, a ordem dos botões) é um defeito, a menos que esteja num cenário.
- **Ao fim de cada fase:** o `flutter analyze` sem avisos, o `./test.sh` verde e o entregável conferido. Diga em uma ou duas linhas o que fechou.
- **As regras do CLAUDE.md, sem exceção:**
  - nunca `xdotool` e nunca captura de tela;
  - **não mude a preferência de tema do sistema** (`gsettings`, o portal) para testar: ela é a da sessão do Francisco. A sonda só lê;
  - os textos visíveis só nos `.arb`;
  - nenhuma cor e nenhum tamanho literal fora dos temas;
  - commit só quando o Francisco pedir.
- **Os números de decisão:**
  - o **D-105** é para as famílias de tema e o Clássico 97 escuro;
  - o **D-106** é para os componentes (a `WListRow`, o `WDialog` e os controles comuns) e a regra da casa;
  - as emendas vão no D-034 (o Clássico), no D-067 (o alto contraste), no D-074 (o papel pela família) e no D-104 (os papéis do texto, agora também no `textTheme`).

## Fase 0 · A linha de base

**Entregável:** a tabela "Antes" de "Resultados" preenchida.

1. Parta do commit da Etapa 8, com o `git status` limpo.
2. Rode o `flutter analyze` e o `./test.sh`, e anote quantos testes passam.
3. Rode o `tool/bench.sh` três vezes e anote a mediana do RSS. Rode também com o tema Clássico 97: o bench aceita o tema? Se não, anote e siga com o padrão.
4. Leia no `docs/DECISOES.md`:
   - o D-034 (o Clássico 97), o D-049 (a densidade) e o D-067 (o alto contraste e o `UiZoom`);
   - o D-074 (o papel escuro), o D-104 (a largura e os papéis do texto) e o D-037 (o memo da faixa).
5. Leia o PLANO 5.2 (os comandos e os menus).

## Fase 1 · A sonda e os inventários

Os testes de inventário levam a tag `inventario`. O `dart_test.yaml` da Etapa 8 já a pula no `./test.sh`, e eles rodam com `flutter test --run-skipped --tags inventario`. Eles ficam no repositório para medir de novo no fim.

**1. A sonda do sistema** (`integration_test/system_theme_probe_test.dart`, com a tag `sonda`, fora do `test.sh`):
- **O que ela faz:** abre o app e imprime o `PlatformDispatcher.instance.platformBrightness`. Depois ouve o `onPlatformBrightnessChanged` por 60 s e imprime cada mudança, com a hora.
- **A comparação:** o valor lido contra o `busctl --user call org.freedesktop.portal.Desktop /org/freedesktop/portal/desktop org.freedesktop.portal.Settings ReadOne ss org.freedesktop.appearance color-scheme` (0 = sem preferência, 1 = escuro, 2 = claro) e contra o `gsettings get org.gnome.desktop.interface color-scheme` e o `gtk-theme`.
- **A mudança ao vivo:** **peça ao Francisco** que troque o tema do sistema durante os 60 s. Você não troca.
  - Se ele não puder, a mudança ao vivo fica sem prova, e o teste de widget (o `platformBrightnessTestValue`) é a única. Anote isso.

**2. O inventário da paridade** (`test/widget/classic_parity_inventory_test.dart`):
- **Os ids:** monte a faixa (todas as abas, e a de imagem com uma imagem escolhida no kit falso) e colete os ids de todo `CommandButton`, `CommandCheck`, `CommandMenu` e `CommandSplitButton`. Compare com os ids de `editorMenus` e de `ClassicToolbars`, e liste os que só a faixa tem.
- **Os controles diretos:** liste cada controle da faixa que chama o `doc` sem passar por um comando. Faça pelo `grep` de `doc\.[a-z]+\(` e de `onSelected: .*doc\.` no `ribbon.dart`, conferido à mão.

**3. O inventário da mão** (`test/widget/click_cursor_inventory_test.dart`):
- **As telas:** monte cada tela com o kit falso:
  - a tela inicial, o editor com cada painel aberto e o painel Arquivo;
  - um diálogo de cada arquivo de diálogo, a paleta e as Preferências;
  - a barra de menus do Clássico com um menu aberto e um menu de contexto.

  Faça isso em dois temas, o Claro e o Clássico 97.
- **A medida:** para cada nó do `Semantics` com a ação `tap` e ligado, ponha um mouse (`TestGesture` do tipo mouse) no centro e leia o `RendererBinding.instance.mouseTracker.debugDeviceActiveCursor(device)`.
- **As exceções:** a área do documento (texto), a alça do painel (`resizeColumn`) e os campos de texto.
- **O entregável:** quantos clicáveis estão sem a mão, por tela, com o widget e a linha.

**4. O inventário dos tamanhos** (`test/widget/text_size_inventory_test.dart`):
- **As telas:** as mesmas do inventário da mão, nos seis temas de hoje.
- **A medida:** colete o `fontSize` e o `fontFamily` efetivos de cada `RenderParagraph`. Liste os que **não** estão no conjunto de tamanhos dos tokens do tema (os do `QuillFont`) ou que usam outra família.
- **O entregável:** a lista, com o tamanho, a família, o widget e o tema. A suspeita da família da fonte é medida aqui.

**5. O inventário do bisel:**
- **A lista:** cada uso de `ComponentStyle.bevel` (10 arquivos), com os tokens de cor que ele usa.
- **A marca de suspeito:** um `surfaceLowest`, um `tertiaryContainer` ou um `Colors.*` usado como "o branco do 97".
- **O teste de widget:** com uma variante escura falsa (o `classico97` com as cores invertidas, só no teste), monte os átomos de bisel e confira que nenhum pinta #FFFFFF ou #C0C0C0. Use o `paints` do `flutter_test` ou a cor dos `BoxDecoration`/`CustomPainter` lidos da árvore.

**6. O inventário dos componentes:** a lista dos arquivos com `FocusableActionDetector`, `AlertDialog`, `TextButton`, `FilledButton` e `GestureDetector` sem cursor fora dos átomos. Para cada linha de painel, diga se a `WListRow` serve e, se não, por quê.

**Os entregáveis:** as tabelas "Sonda" e "Inventários" preenchidas, e a lista dos ids e controles da paridade anexa ao fim deste arquivo.

**O portão:** se a sonda mostrar que o Flutter **não** dá o brilho do sistema nesta máquina (por exemplo, `light` com o portal em 1), pare e mostre. Pode ser preciso ler o portal pelo plugin, e isso é decisão do Francisco.

## Fase 2 · Os testes (vermelhos)

**Onde ficam os testes:**
- `test/unit/theme_families_test.dart` (novo);
- `test/unit/settings_test.dart`;
- `test/unit/tokens_test.dart`;
- `test/unit/ui_rules_test.dart` (novo);
- `test/widget/classic_parity_test.dart` (novo);
- `test/widget/atoms_test.dart`;
- `test/widget/w_list_row_test.dart` (novo);
- `test/widget/w_dialog_test.dart` (novo);
- os testes dos painéis que já existem.

**C9.5 · as famílias e o modo:**

| Cenário |
|---|
| Toda família tem as duas variantes: o claro com o brilho claro, o escuro com o brilho escuro, o mesmo `component`, `radius`, `font` e `density` |
| Os ids das variantes são únicos, e toda variante está em uma família só |
| `resolveTheme`: o Sépia em escuro dá o `sepiaEscuro`; em sistema com o sistema escuro, também; em sistema com o claro, o `sepia` |
| `migrateThemeId`: `'claro'` → (moderno, claro); `'escuro'` → (moderno, escuro); `'sepia'` → (sepia, claro); `'altoContrasteEscuro'` → (altoContraste, escuro); `'classico97'` → (classico97, claro); um id desconhecido → (moderno, sistema) |
| Dado um `settings.json` antigo com `"tema": "sepia"` e `"zenPapel": "escuro"`, quando abro, então a família é o Sépia, o modo é claro, a família do zen é o Moderno, e ao gravar sai `temaFamilia`, `temaModo` e `zenFamilia`, sem o `tema` e o `zenPapel` |
| Dado um `settings.json` sem tema nenhum, então a família é o Moderno e o modo é sistema |
| `enginePaper`: para toda família, o esquema do escuro é o do claro da mesma família, e a inversão leva ao papel do escuro |
| Dado o modo sistema e o app aberto, quando o sistema passa a escuro (`platformBrightnessTestValue`), então o tema da tela é o escuro da família e o papel é trocado uma vez |
| Dado o modo claro, quando o sistema muda, então nada muda e o papel não é trocado |
| Dado o Sépia claro, quando aperto o botão escuro da faixa, então o tema é o Sépia escuro (o defeito: hoje vai ao Moderno escuro) |
| Dado o zen, quando aperto o botão do papel, então a família do zen cicla Sépia → Moderno → Alto contraste, e o modo não muda |
| O menu Exibir › Tema mostra as quatro famílias e os três modos, com o escolhido marcado; a paleta acha "Modo escuro" e "Seguir o sistema" |

**C9.4 · as variantes novas** (o `tokens_test` já itera o `builtInThemes`, então as duas entram sozinhas, com os contrastes de hoje):

| Cenário |
|---|
| O Clássico 97 escuro e o Sépia escuro passam em todos os contrastes do `tokens_test` |
| O Sépia escuro é quente: o matiz da `surface` e do `paper` fica entre 20° e 50° (o do Sépia claro), e nenhuma cor da paleta é azul, salvo as da Revisão e das etiquetas |
| No Clássico 97 escuro, nenhum átomo de bisel pinta #FFFFFF nem #C0C0C0 (o inventário do bisel, agora com a variante de verdade) |
| No Clássico 97 escuro, o item escolhido de um menu e de uma `WListRow` tem o fundo marinho (`primaryContainer`) |

**C9.3 · a mão:**

| Cenário |
|---|
| Em todas as telas do inventário, em Claro e em Clássico 97, todo clicável ligado mostra a mão, e todo desligado mostra a seta (o inventário vira teste, com a contagem 0) |
| Os itens da barra de menus do Clássico e do menu de contexto mostram a mão |
| A aba do documento, a seta do fichário e a grade da tabela mostram a mão |

**C9.2 · o texto:**

| Cenário |
|---|
| Em todas as telas do inventário, nos oito temas, todo texto tem um tamanho do `QuillFont` do tema e a família do tema (o inventário vira teste, com a contagem 0) |
| O título de um diálogo no Clássico 97 tem 13 (o `title`), e não 24 |

**C9.6 · os componentes:**

| Cenário |
|---|
| `WListRow`: Enter e Espaço ativam; o clique direito e a tecla Menu chamam o `onSecondary`; o foco mostra o anel; o hover mostra o fundo; o leitor de tela lê o rótulo, "botão" e "escolhido" |
| `WListRow` no Clássico 97: o escolhido é marinho com o texto claro; no moderno, o fundo suave |
| `WDialog`: o título no `title`; o Esc fecha devolvendo null; o Enter roda a ação principal; o Enter num campo de várias linhas faz uma linha nova; a ação principal desligada não roda pelo Enter |
| `WDialog` no Clássico 97: os botões têm o bisel (a `WControlSurface` com o `ComponentStyle.bevel`) |
| `ui_rules_test`: nenhum `AlertDialog(`, `TextButton(`, `FilledButton(`, `OutlinedButton(` ou `ElevatedButton(` fora de `atoms/` e `molecules/`; a mensagem diz o arquivo e a linha |
| Cada linha de painel que migra mantém os testes dela verdes, sem mudar o teste |

**C9.1 · a paridade:**

| Cenário |
|---|
| Todo id de comando que a faixa monta está em `editorMenus` ou nas `ClassicToolbars` (o inventário vira teste) |
| Todo controle da faixa que chama o `doc` direto tem um comando com o mesmo efeito, ou um controle comum na barra do Clássico (a lista do teste é a do inventário, uma a uma) |
| No Clássico, o Formatar › Tamanho da imagem, com uma imagem escolhida, abre o diálogo; mudar a largura com o cadeado chama o `setGraphicSizeCm(width:, keepRatio: true)`; sem imagem, o item fica desligado |
| No Clássico, o Formatar › Página › Cor da página abre o diálogo, e escolher uma cor chama o `setPageColor` |
| A barra de formatação do Clássico tem a fonte com a prévia (`FontNameField`), o estilo com a prévia (`ParagraphStyleField`) e as três cores; cabe nos 26 px sem estouro, em 800×600 e a 200 % |
| O Exibir do Clássico tem a largura, a página inteira, os três leiautes e a barra de estado |

**Entregável:** os cenários escritos. Anote quais falharam e com que mensagem. Os que passaram derrubam uma suspeita, e você anota.

## Fase 3 · Os componentes no código (a `WListRow`, o `WDialog` e a regra da casa)

Esta fase vem primeiro de propósito. Depois dela, a mão, o texto e o bisel escuro valem para todos os diálogos e linhas de uma vez, e as fases seguintes mexem em poucos lugares.

1. **O `clickCursor`** no `tokens.dart`, e os átomos que escrevem o cursor à mão passam a usá-lo. Esse passo vem antes, porque a `WListRow` e o `WDialogAction` dependem dele.
2. **A `WListRow`:** os testes dela, e depois as cinco linhas dos painéis, uma por vez, com os testes do painel verdes a cada uma. Depois o fichário, a paleta e a cortiça, se o inventário disse que servem.
3. **O `WDialog`, o `WDialogAction` e o `showWDialog`:** os testes, e depois os 14 arquivos com `AlertDialog`, um por vez. Depois os `TextButton` e `FilledButton` que sobraram fora de diálogos, para o `WTextButton`.
4. **O `ui_rules_test` verde.**

**O ponto de parada:** ao fim desta fase, pare e mostre ao Francisco o antes e o depois das contagens. Ele decide se faz um commit `refactor:` aqui, que é a proposta: `refactor: as linhas dos painéis e os diálogos viram componentes`. Se ele não quiser, siga.

**Entregável:** os cenários da `WListRow`, do `WDialog` e do `ui_rules_test` verdes, e nenhum teste antigo mudado sem um motivo anotado.

## Fase 4 · A mão e o texto no código

1. **No `toThemeData`:** o `clickCursor` em todos os temas de botão, menu, caixa, rádio, chave e lista.
2. **No `toThemeData`:** o `textTheme` e o `tooltipTheme` pela tabela do desenho.
3. **Os `GestureDetector` que sobraram sem cursor:** a aba, a seta do fichário e a grade da tabela.
4. **Os inventários da mão e dos tamanhos, rodados de novo:** a contagem dá 0, e eles viram os testes da Fase 2 (sem a tag `inventario`, para ficarem no `./test.sh`). Se ficarem lentos (mais de ~20 s cada), fale com o Francisco antes.

**Entregável:** os cenários do C9.3 e do C9.2 verdes.

## Fase 5 · As famílias e o modo no código

1. **O `families.dart`:**
   - a `ThemeFamily`, o `resolveTheme` e o `migrateThemeId`;
   - o `builtInThemes` derivado das famílias;
   - o `isHighContrast` e o `enginePaper` pela família.
2. **O `Settings`:**
   - as chaves `temaFamilia`, `temaModo` e `zenFamilia`;
   - a leitura do `tema` e do `zenPapel` velhos só como migração;
   - o padrão (moderno, sistema).
3. **O `QuillApp`:**
   - o Observer do brilho e o `theme` pelo `resolveTheme`;
   - o `_applyPaper` só quando o papel muda, como hoje.
4. **As telas:**
   - o botão escuro da faixa;
   - o Exibir › Tema e os comandos `tema.familia.*` e `tema.modo.*`;
   - as Preferências › Aparência;
   - o ciclo do zen;
   - os textos novos nos dois `.arb`: "Moderno", "Modo", "Claro", "Escuro", "Seguir o sistema", "Modo escuro", "Sépia escuro" e "Clássico 97 escuro".
5. **O `main.dart` e o `--bench`:** o `main.dart` (o `current:` do `LoProfile`, `main.dart:36`) usa o `resolveTheme`. O bench aceita o tema? Se aceita, aceita a família e o modo.

**Os pontos para não esquecer:**
- **A chave do memo da faixa e do Formatar (D-037)** tem a `stateRevision`, e o tema troca o `MaterialApp` inteiro. Confira que o botão escuro, agora pelo modo, ainda se refaz quando o modo muda pelo sistema. Se não se refizer, o tema efetivo entra na chave.
- **O papel no motor (o `.uno:ChangeTheme` e o `repaintAll`):** confira que ele só é pedido quando o `enginePaper` muda, e não a cada `didChangePlatformBrightness` com o modo claro.

**Entregável:** os cenários do C9.5 verdes, com as variantes novas ainda como cópias provisórias (a Fase 6 dá as cores).

## Fase 6 · O Clássico 97 escuro e o Sépia escuro

1. **O `classico97_escuro.dart` e o `sepia_escuro.dart`,** pelos pontos de partida do desenho, ajustados até o `tokens_test` passar.
   - Anote cada cor que mudou do ponto de partida, e por quê: que contraste pediu.
2. **Os consertos do inventário do bisel,** só nos lugares que o teste com a variante de verdade apontou.
3. **O perfil:** os dois esquemas novos no `paperSchemes`. Confira que o `LoProfile` regrava o `registrymodifications` com eles numa instalação que já existe.
   - Esse é o caminho da Etapa 9 da Fase 2B, que acrescentou os dois de alto contraste: leia o D-067.

**Entregável:** os cenários do C9.4 verdes.

## Fase 7 · A paridade do Clássico

1. **As moléculas comuns** (`FontNameField`, `FontSizeField`, `ParagraphStyleField` e os três botões de cor) saem da faixa. A faixa passa a usá-las, sem mudar o que mostra: os testes da faixa ficam verdes sem mudança.
2. **As `ClassicToolbars`** usam as moléculas no modo `compact`.
3. **Os comandos novos** (`layout.tamanhoImagem`, `layout.corPagina` e os que o inventário pediu), com os diálogos pelo `WDialog`, e os ids nos menus.
4. **Os menus:** os ids que só a faixa tinha entram no `editorMenus`, onde o Word 97 os poria:
   - a largura, a página inteira e os leiautes no Exibir › Zoom (ou no próprio Exibir);
   - a barra de estado no Exibir.
5. **O memo:** a barra do Clássico é memoizada como a faixa (D-037)? Se as moléculas novas leem algo que não vem do motor (por exemplo, as fontes recentes do `Settings`), isso entra na chave.

**Entregável:** os cenários do C9.1 verdes, e o teste de paridade sem nenhuma exceção sem motivo.

## Fase 8 · A integração

**Peça o aval do Francisco antes:** a integração abre uma janela.

Os cenários ficam num arquivo novo, `integration_test/themes_test.dart`. O `test.sh` roda um processo por arquivo.

| Cenário | Item |
|---|---|
| Dado o Sépia claro com um capítulo aberto, quando aperto o botão escuro, então o tema é o Sépia escuro, e a tela mostra o motor com o papel do Sépia escuro (o `expectScreenShowsEngine`, e a luma média do papel pelo `pqk_debug_tiles_luma` abaixo da do claro) | C9.5, D-074 |
| Dado o Clássico 97 escuro, então o papel é invertido a partir do esquema do Clássico, e um texto digitado aparece (o invariante da tela, D-097) | C9.4 |
| Dado o modo sistema, quando o `platformBrightnessTestValue` muda no meio, então o papel troca uma vez, e a tela mostra o motor | C9.5 |
| Dado o Clássico 97, quando abro o Formatar › Tamanho da imagem com uma imagem escolhida e mudo a largura, então o motor muda a imagem (pelo estado, não pelo `success`) | C9.1 |
| Dado o Clássico 97, quando escolho a cor da página, então a cópia diz a cor nova (`PageSetup.pageColor`) | C9.1 |

Meça o tempo. Se o arquivo passar de ~60 s, fale com o Francisco.

**Entregável:** os cenários verdes, e os nove arquivos da integração de antes também.

## Fase 9 · Fechar: memória, documentos e revisão cética

1. **A memória:** o `tool/bench.sh` três vezes, com a mediana na tabela "Depois". Para comparar, use o `tool/ab.py <commit da Etapa 8>`.
   - O que entra é pouco: duas constantes de tema, um Observer e moléculas que trocam código que já existia.
   - Crescer mais de ~5 MB pede o `tool/mapas.py` e uma explicação.
2. **Os documentos:**
   - **`docs/DECISOES.md`:**
     - **o D-105** ("As famílias de tema, o modo e o Clássico 97 escuro"): a família e o modo, a migração (e a combinação do zen que se perde), o padrão de instalação nova, o sistema pelo motor do Flutter (o resultado da sonda), o `enginePaper` pela família, as duas variantes e a janela de contraste do Clássico escuro;
     - **o D-106** ("Os componentes e a regra da casa"): a `WListRow`, o `WDialog`, as moléculas comuns, os comandos novos, a mão (o `clickCursor`) e o `textTheme`. Também o `ui_rules_test` e o teste de paridade como as guardas;
     - **as emendas:** no D-034, no D-067, no D-074 e no D-104.
   - **`docs/ARCHITECTURE.md`:** os padrões novos na tabela.
   - **`CLAUDE.md`:**
     - **as famílias de tema.** Um item novo, perto do papel escuro: "o tema é uma família (`families.dart`) com o claro e o escuro, e o modo escolhe (claro, escuro, sistema). Um tema novo é uma família com as duas variantes, e o `enginePaper` usa o claro dela."
     - **nas Regras, o atomic design.** "Um diálogo é um `WDialog`, uma linha de lista é uma `WListRow`, e nenhum botão do Material fora dos átomos (o `ui_rules_test` confere). O que a faixa faz, o Clássico também faz: um comando nos menus ou uma molécula comum (o teste de paridade confere)."
   - **`docs/AJUSTES-USO.md`:** o C9.1 a C9.6 como resolvidos, com as causas de verdade, e a tabela do resumo.
3. **A revisão cética** (abaixo).
4. **Pare antes do commit.**
   - **A mensagem proposta** (se o `refactor:` da Fase 3 já foi commitado): `feat: os temas têm o claro e o escuro, o Clássico 97 faz tudo, e o clique mostra a mão`.
   - **O corpo,** em português, diz:
     - as famílias e o modo;
     - as duas variantes novas;
     - a paridade;
     - a mão e o texto;
     - os defeitos da mesma classe consertados: o botão escuro que perdia o tema, o título de 24 e os `GestureDetector` sem cursor.

     Ele termina com o `Co-Authored-By`.

## A revisão cética (lista para o revisor)

Desconfie de cada linha. Para cada item, diga "conferido" com a prova (o teste, a linha ou o comando) ou abra uma pendência.

**As famílias:**
- [ ] Um `settings.json` da Etapa 8, de verdade (copie o seu de `~/.config/psito-quill/`, numa pasta temporária), abre com o mesmo tema de antes? O teste usa um JSON escrito à mão, e o de verdade pode ter outra chave.
- [ ] O `'sepia'` velho vira (sepia, claro), e não (sepia, sistema)? Quem usava o Sépia de dia não pode acordar com o escuro.
- [ ] Com o modo sistema e o sistema mudando, o papel do motor troca **uma** vez, e não a cada evento? Conte os `setPaperScheme` no kit falso.
- [ ] O `enginePaper` não tem mais nenhum id escrito à mão? Use o `grep "claro\|altoContrasteClaro" themes.dart`.
- [ ] O zen: a família do zen com o modo do app dá o tema certo nas oito combinações?

**As variantes novas:**
- [ ] Algum token foi ajustado para passar no contraste e ficou feio de propósito, por exemplo um cinza que perdeu o "carvão"? Diga cada ajuste.
- [ ] O Sépia escuro inverte a partir do papel do Sépia claro, e não do branco? Confira pela `PaperInvert.source`.
- [ ] Os cartões de estilo no papel escuro (`PaperInvert.apply`, `style_card.dart:113`) estão certos nas duas variantes novas?

**A mão e o texto:**
- [ ] O inventário cobre os diálogos todos, ou só um por arquivo? Diga quantos ficaram de fora e por quê.
- [ ] Algum clicável ganhou a mão estando desligado?
- [ ] O `textTheme` mudou o tamanho de algum texto dos temas modernos que antes estava certo? Compare o inventário dos tamanhos de antes e de depois no tema Claro.

**Os componentes:**
- [ ] Algum diálogo mudou de comportamento (o Enter, o Esc, o foco inicial, a ordem dos botões) sem um cenário? Leia o diff de cada um.
- [ ] As exceções do `ui_rules_test` têm, cada uma, um motivo que se sustenta?
- [ ] A `WListRow` não faz um `setState` do painel inteiro no hover? O hover é dela.
- [ ] A faixa mostra exatamente o que mostrava antes de as moléculas saírem? Os testes da faixa não podem ter mudado.

**A paridade:**
- [ ] O teste de paridade pega um id novo? Ponha um `CommandButton` com um id só na faixa, veja falhar e tire.
- [ ] As moléculas no modo `compact` cabem em 26 px no Clássico com a interface em 200 %?

**Gerais:**
- [ ] Algum conserto entrou sem o teste vermelho antes? Se entrou, ele sai.
- [ ] O `flutter analyze` está limpo, o `./test.sh` e a integração estão verdes, e o RSS fica dentro de ~5 MB da base?
- [ ] Os textos novos estão nos dois `.arb`, e nenhuma cor nem tamanho literal ficou fora dos temas?

## Arquivos que mudam

| Arquivo | O que muda |
|---|---|
| `lib/src/ui/tokens/themes/families.dart` (novo), `themes.dart`, `classico97_escuro.dart` (novo), `sepia_escuro.dart` (novo) | as famílias, o `resolveTheme`, a migração, o `enginePaper` e as variantes novas |
| `lib/src/ui/tokens/tokens.dart` | o `clickCursor`, o `textTheme`, o `tooltipTheme` e os `mouseCursor` dos temas do Material |
| `lib/src/settings/settings.dart` | as chaves novas e a migração |
| `lib/src/app.dart`, `lib/main.dart` | o Observer do brilho e o `resolveTheme` |
| `lib/src/ui/theme_labels.dart`, `preferences_view.dart`, `zen_view.dart`, `lib/src/ui/pages/editor_page.dart` | as escolhas, os comandos do tema, o botão escuro e o zen |
| `lib/src/ui/molecules/w_list_row.dart`, `w_dialog.dart` (novos), `lib/src/ui/atoms/w_button.dart` (o `WDialogAction`, se for um átomo) | os componentes |
| As linhas e os diálogos: `comments_panel`, `outline_panel`, `changes_panel`, `find_panel`, `notes_panel`, `binder_panel`, `command_palette`, `corkboard` e os 14 arquivos com `AlertDialog` | a migração |
| `lib/src/ui/molecules/font_name_field.dart`, `font_size_field.dart`, `paragraph_style_field.dart`, `color_buttons.dart` (novos), `ribbon.dart`, `classic_bars.dart` | os controles comuns |
| `lib/src/commands/commands_layout.dart`, `menus.dart`, e os diálogos novos (`image_size_dialog.dart`, `page_color_dialog.dart`) | os comandos e os menus da paridade |
| `doc_tabs.dart`, `binder_panel.dart`, `table_size_dialog.dart` | a mão nos `GestureDetector` |
| `lib/l10n/app_pt.arb`, `app_en.arb` | os textos novos |
| Os testes: `theme_families_test`, `ui_rules_test`, `classic_parity_test`, `w_list_row_test`, `w_dialog_test`, os inventários, `integration_test/themes_test.dart` e `system_theme_probe_test.dart` (novos); `tokens_test`, `settings_test`, `atoms_test` | os cenários |
| `docs/DECISOES.md`, `docs/ARCHITECTURE.md`, `docs/AJUSTES-USO.md`, `CLAUDE.md` | os registros |

## Pontos de parada

Pare e pergunte ao Francisco:
- se a sonda mostrar que o Flutter não dá o brilho do sistema nesta máquina;
- durante a sonda, para ele trocar o tema do sistema (você não troca);
- ao fim da Fase 3, para o commit `refactor:` dos componentes;
- se um diálogo precisar mudar de comportamento para caber no `WDialog`;
- se os testes de varredura (a mão e os tamanhos) passarem de ~20 s cada;
- se uma cor do Clássico 97 escuro ou do Sépia escuro precisar se afastar muito do ponto de partida para passar no contraste (mostre o par e a conta);
- antes da Fase 8, para rodar a integração;
- se a memória (a mediana de 3 do `tool/bench.sh`) crescer mais de ~5 MB;
- antes de qualquer commit ou push.

## Resultados (o executor preenche)

**Fase 0 (a linha de base, 05/12/2026):** partida do commit `3599a2a` (a Etapa 8 é o `8d4c7a3`; o `3599a2a` só mexe no PLANO), com o `git status` limpo salvo este arquivo. As três rodadas do `tool/bench.sh`: RSS com o capítulo 449,7 / 455,4 / 461,9 MB; pico 474,3 / 475,0 / 479,9 MB. **O bench não aceita tema:** no `--bench` o `main.dart` usa `Settings(null)` (o padrão, Claro), então a medida é no tema padrão. As preferências ficam em `~/.config/psito-quill/preferencias.json` (o plano escreve `settings.json`); o de verdade tem `"tema": "classico97"` e `"zenPapel": "escuro"`.

| | Antes | Depois |
|---|---|---|
| Testes (unidade + widget + nativo) | 1064 de Dart (+1 pulado, o inventário) e 59 nativos, todos verdes; `flutter analyze` limpo | 1509 de Dart (2 pulados, a tag `inventario`) e o nativo, todos verdes; `flutter analyze` limpo |
| Integração | não rodada na Fase 0 (abre janela; só na Fase 8, com o aval) | 10 arquivos verdes (9 de antes e o `themes_test`) |
| RSS do bench, mediana de 3 | app com o capítulo 455,4 MB; pico 475,0 MB; motor sozinho 289,6 MB | `tool/ab.py 8d4c7a3`, mediana de 3, no mesmo dia: com o capítulo 454,7 MB contra 460,6 (−5,9); motor ligado 273,7 contra 274,6; depois de digitar 467,3 contra 469,6. Anônima com o capítulo 197,8 contra 204,3 MB. Nenhum crescimento além do ruído |
| Clicáveis sem a mão (Claro / Clássico 97) | 112 / 331 (somando as telas) | 0 / 0 (a varredura de 73 telas fica verde) |
| Textos fora dos tamanhos do tema (soma dos seis temas) | 436 linhas: 78 títulos de 24, 32 botões de 14 no Clássico, 7 setas de submenu (ícone de 24) e 319 prévias de estilo (de propósito) | 0 fora das prévias (277 de 277 testes de tamanho verdes) |
| `AlertDialog` / `TextButton` / `FilledButton` fora dos átomos | 21 / 32 / 19 (um primeiro `grep` contou 74 `TextButton` porque pegava também o `WTextButton`) | 0 / 0 / 0 |
| `FocusableActionDetector` fora dos átomos e moléculas | 8, em organismos (comments, changes, outline, find, notes, status_bar, nav_rail, ruler) | 3 (barra de estado, trilho e régua, que não são linhas) |
| Ids só da faixa / controles diretos sem caminho no Clássico | 10 / 2 (cor da página e tamanho da imagem) | 0 / 0 |

**A sonda:**

| Pergunta | Resultado | Decisão |
|---|---|---|
| O `platformBrightness` ao abrir (com o portal em 1) | `dark` (17:26:22; área de trabalho X-Cinnamon, `color-scheme` `'default'`, `gtk-theme` `'WhiteSur-Dark'`) | O portão passou: o modo sistema usa o `platformBrightness` do Flutter, sem ler o portal pelo plugin |
| Muda ao vivo quando o sistema muda? | Sim. O Francisco trocou o tema: `mudou: light` às 17:26:43, junto com o portal passando de 1 a 2 (lido de 3 em 3 s). O `gtk-theme` lido não mudou: o Flutter seguiu o portal | O `WidgetsBindingObserver` basta. A sonda fica fora do `test.sh` (tag `sonda`, e o laço da integração pula `*_probe_test.dart`) |

**Os inventários:**

| Inventário | Resultado | Decisão |
|---|---|---|
| A paridade (ids e controles) | A faixa monta 141 ids; os menus e barras do Clássico, 177; 10 só na faixa (anexo). Dos controles que chamam o `doc` direto, só a cor da página e o tamanho da imagem não têm caminho no Clássico: os outros estão nas barras ou no painel Formatar. A frase "No Clássico, nenhum deles tem caminho" estava errada em parte. Tamanho e margens da página têm caminho pelo Formatar, mas não têm comando | A Fase 7 segue o anexo |
| A mão | Claro: 112 errados, todos em diálogos e no menu de contexto (os botões do Material, os itens de menu, a grade da tabela: 80 de 82). Clássico 97: 331, com os mesmos e mais os 12 nomes da barra de menus (em quase toda tela) e os itens dos menus. Só um `GestureDetector` sem cursor fora a alça (que é a exceção): a grade, `table_size_dialog.dart:85`. **As suspeitas da aba do documento e da seta das cenas caíram:** as duas mostram a mão. A medida foi consertada três vezes (o menu de contexto não abria, as Preferências ficavam fora da lista e a tela "painel fichário" fechava o fichário). Os diálogos privados escritos dentro das telas (apagar no fichário e nas notas, descartar a recuperação, confirmar o juntar e o abrir link, o nome no compilar, os instantâneos) não entram na varredura | As Fases 3 e 4. O arquivo inteiro leva ~27 s (68 testes, ~0,4 s por tela): longe dos ~20 s por teste |
| Os tamanhos (e a família da fonte) | Fora dos tokens: os 13 títulos de diálogo (24) em todo tema; no Clássico, os 32 botões do Material (14); a seta de submenu (`MaterialIcons`, 24). As prévias dos cartões de estilo (`serif`, tamanho multiplicado) são o documento, de propósito. **A suspeita da família caiu:** no Clássico, todo texto sai em Liberation Sans, fora as prévias e os ícones. A dica (`Tooltip`) não aparece na varredura: a Fase 2 mede com o mouse em cima. 200 testes em ~63 s | Fase 4: o `textTheme` e o `tooltipTheme`. O teste que sair daqui deixa de fora os ícones e as prévias |
| O bisel | 17 casos de átomos e moléculas numa variante escura falsa (o Clássico invertido, sem passar de 0xBF): zero pixels #FFFFFF ou #C0C0C0. (Com o teto em 0xEE, a borda das letras dava #C0C0C0 por mistura.) As suspeitas do `surfaceLowest` e do `tertiaryContainer` caíram. Uma observação: o `WTextField` de bisel usa o `paper` como fundo do campo (no 97 é o mesmo branco do `surfaceLowest`) | Sem conserto agora. Na Fase 6, a variante de verdade passa pelo mesmo teste |
| Os componentes | `AlertDialog` em 21 lugares de 15 arquivos; `TextButton` 32 e `FilledButton` 19; nenhum `OutlinedButton` ou `ElevatedButton`. Linhas: a `WListRow` serve para Estrutura, Localizar, Notas, Alterações (a parte clicável do cartão), Comentários (com a borda de cartão e a opacidade do resolvido) e Fichário (com o `FocusNode` e as teclas de fora, e sem excluir o campo de renomear). **Não serve:** a paleta (o foco fica no campo de busca) e a cortiça (um clique só foca, o duplo abre, e o cartão arrasta). O cartão de estilo, os botões da barra de estado, o trilho e as marcas da régua não são linhas | Fase 3 |

**As causas e os defeitos:**

| Item | Vermelho antes? (mensagem) | Verde depois de |
|---|---|---|
| C9.5 · as famílias e a migração | Sim: `Expected: [moderno, sepia, altoContraste, classico97] Actual: [moderno]`; variantes 6 em vez de 8; `migrateThemeId` devolve família vazia; settings antigo e sem tema devolvem família `''` | Fase 5 |
| C9.5 · o botão escuro que perdia o tema | Sim: `Expected: 'sepiaEscuro' Actual: 'escuro'` | Fase 5 |
| C9.5 · o `enginePaper` pela família | Sim: 1 família em vez de 4 | Fase 5 |
| C9.5 · seguir o sistema | Sim: `Expected: 'escuro' Actual: 'claro'`; menu sem `MenuItemButton` "Moderno"; paleta sem `tema.familia.*`. Guarda que passou: modo claro ignora o sistema | Fase 5 |
| C9.5 · o zen pela família | Sim: `Actual: [sepia, sepia, sepia]` | Fase 5 |
| C9.4 · o Clássico 97 escuro | Sim: `Expected: 'classico97Escuro' Actual: 'claro'` (bisel, item marinho) |Fase 6 |
| C9.4 · o Sépia escuro | Sim: `Expected: 'sepiaEscuro' Actual: 'claro'` |Fase 6 |
| C9.4 · o branco do 97 no bisel (suspeita) | Não: o inventário do bisel deu zero | caiu (conferido na Fase 6 com a variante de verdade) |
| C9.3 · a mão nos menus e botões do Material | Sim: +23 -50 na varredura (`"Cancelar" organisms/page_dialogs.dart:86: basic`); itens de menu `basic` nas 4 variantes | Fase 4 |
| C9.3 · os `GestureDetector` sem cursor | Sim: só a grade da tabela (`basic`). Aba e seta das cenas deram `click`: suspeitas caídas | Fase 4 |
| C9.2 · o título de 24 e o `textTheme` | Sim: 85 falhas; `24.0 Roboto organisms/goals_dialog.dart:146`; título `Expected 13 Actual 24.0`; dica `(14.0, true)` | Fase 4 |
| C9.2 · a família da fonte no Material (suspeita) | Não: o inventário dos tamanhos só achou a família do tema | caiu |
| C9.6 · a `WListRow` | Sim: 7 de 8 (ex.: `Expected: <1> Actual: <0>` no clique). Guarda que passou: desligada mostra a seta | Fase 3 |
| C9.6 · o `WDialog` e a regra da casa | Sim: 7 de 8 (`Bad state: No element` no título; Enter devolve `null`); `ui_rules_test` com lista não vazia. Guarda que passou: Esc devolve null | Fase 3 |
| C9.1 · os ids só da faixa | Sim: 9 ids (`exibir.*` 6, `imagem.*` 3); Exibir sem `exibir.ajustarLargura` e mais 5 |  Fase 7 |
| C9.1 · os controles diretos (a imagem, a página, as cores) | Sim: faltam `layout.tamanhoPagina`, `margens`, `corPagina`, `tamanhoImagem`; menu sem "Tamanho da imagem" e "Cor da página" |  Fase 7 |
| C9.1 · os seletores com a prévia | Sim: 0 das 6 moléculas na barra do Clássico |  Fase 7 |
| **Achado na Fase 1:** o `SwatchRow` derruba o Clássico 97 (`swatch_row.dart:35`: `fit.clamp(28, 26)`, "Invalid argument(s): 28.0") no painel Formatar e nas janelas Parágrafo e Marca d'água, que ainda estouram a largura em ~99 500 px. Entrou no commit `dfb7498` | | Fase 3: o piso do `clamp` é o menor entre 28 e o controle do tema; as janelas também pararam de estourar |

**Fase 2 (fechada):** `flutter analyze` limpo e `./test.sh` verde, com os cenários novos sob a tag `vermelho` (sai conforme as fases implementam; zero até o fim da Fase 7). **A conferir:** no teste da barra de formatação apareceu também um estouro da barra de menus do Clássico (`classic_bars.dart:47`: 528 px em 800×600 e 578 px a 200 %). Pode ser defeito de verdade ou só a fonte larga do teste; não foi verificado.

**Fase 3 (fechada):** `flutter analyze` limpo e `./test.sh` verde (1084 de Dart, 12 pulados sob a tag `vermelho` ou `inventario`, e o nativo).

| Contagem | Antes | Depois |
|---|---|---|
| `AlertDialog` / `TextButton` / `FilledButton` fora dos átomos e moléculas | 21 / 32 / 19 | 0 / 0 / 0 (o único `AlertDialog` é o de dentro do `WDialog`); o `ui_rules_test` não tem exceções |
| `FocusableActionDetector` fora dos átomos e moléculas | 8 | 3 (barra de estado, trilho e régua, que não são linhas) |
| Telas vermelhas na varredura da mão (de 73) | 50 | 24 (o que resta é o Material sem o `clickCursor`: Fase 4) |
| Testes de tamanho de letra vermelhos (de 207) | 85 | 6, todos da dica (`Tooltip`): Fase 4 |

Decisões e achados da fase:

- **Três linhas ficaram fora da `WListRow`.** O fichário (o anexo e a tabela da Fase 1 diziam que servia): cada linha tem o `FocusNode` de fora, movido pelas setas; o campo de renomear mora dentro dela, e o Enter da linha o roubaria; há dois estados (aberto e escolhido pelo teclado); o clique direito precisa da posição; e há o expandir. A paleta e a cortiça pelo motivo da Fase 1. As três ganharam só o cursor (`cursorFor`).
- **A ação que apaga é um tipo à parte** (`WDialogActionKind.danger`): destaque de principal, sem o Enter e sem o foco inicial. Vale para apagar no fichário, nas notas e nos instantâneos, descartar a recuperação e juntar capítulos, onde o Enter já não fazia nada. A migração tinha deixado o apagar instantâneo como principal; o teste "o Enter na confirmação não apaga" ficou vermelho (`Expected: an object with length of <1> Actual: []`) e depois verde.
- **O Enter agora roda a ação principal** nos outros diálogos, como o plano pede. Abrir um link e restaurar um instantâneo (que guarda um "antes") entram aqui. Um campo com o próprio `onSubmitted` continua dono do Enter.
- **O foco inicial é pedido por último** (depois do quadro, numa microtarefa): um botão com `autofocus` tomava o foco do campo com `autofocus`.
- **O botão principal desligado** não é mais pintado com a cor da marca no moderno.

Testes antigos mudados, só no que procuram: `find.widgetWithText(FilledButton ou TextButton, …)` virou `WTextButton` em dez arquivos, porque o botão mudou de classe; no `fase4_references_test`, o "Inserir" passou a ser procurado dentro do diálogo (a aba "Inserir" da faixa também é um `WTextButton`). Nos testes novos: o `w_dialog_test` só compara a família do título quando o tema declara uma.

**Fase 4 (fechada):** `flutter analyze` limpo e `./test.sh` verde (1364 de Dart, 10 pulados sob a tag `vermelho` ou `inventario`, e o nativo). A mão: 73 de 73 na varredura e nos cenários (antes, 24 vermelhos). Os tamanhos: 207 de 207 (antes, 6).

- **No `toThemeData`:** o `clickCursor` nos temas do `menuButton`, `textButton`, `filledButton`, `iconButton`, `popupMenu`, `checkbox`, `radio`, `switch` e `listTile`; o `textTheme` pela tabela do desenho; o `tooltipTheme` com o `bodySmall`. Dos `GestureDetector`, só a grade da tabela precisou do cursor.
- **As cores da dica** (o desenho dizia só "dos tokens"): no bisel, o `tertiaryContainer` com contorno, o amarelo do 97; no moderno, o texto e o fundo trocados (`onSurface` e `surface`), que têm o mesmo contraste do texto. O `tertiaryContainer` dos temas modernos é a cor das abas de contexto, e não de dica.
- **As varreduras no `./test.sh`:** sem a tag `vermelho`. Cada teste leva menos de 1 s; cada arquivo, sozinho, cerca de 1 min (63 s a mão, 74 s os tamanhos). Na suíte de Dart com 6 processos, somam uns 41 s (171 s com elas, 130 s sem; uma medição de cada).

**Fase 5 (fechada):** `flutter analyze` limpo e `./test.sh` verde (1486 de Dart, 7 pulados sob a tag `vermelho` ou `inventario`, e o nativo). Os cenários do C9.5 saíram da tag; dos testes de famílias, só o do Sépia escuro quente espera a Fase 6. A varredura dos tamanhos cresceu de 207 para 277 testes, porque percorre o `builtInThemes`, agora com oito temas.

- **As variantes novas são provisórias:** o `sepiaEscuro` e o `classico97Escuro` têm a forma do irmão claro e as cores do `escuro`. A Fase 6 dá as cores.
- **O ciclo do zen** é uma lista própria (`nextZenFamily`: Sépia → Moderno → Alto contraste), porque não é a ordem das famílias no menu. O campo `zen` do desenho não entrou.
- **Achado:** do "claro" ao "sistema", com o sistema claro, o tema aplicado não muda, e a marca do menu Tema do Clássico ficava velha pelo memo (D-037). O teste ficou vermelho em `expect(checked(), isTrue)`; a família e o modo entraram na chave.
- **Os textos:** na paleta, os modos são "Modo claro", "Modo escuro" e "Seguir o sistema"; no submenu e nas Preferências, "Claro", "Escuro" e "Seguir o sistema". "Sépia escuro" e "Clássico 97 escuro" não viraram chaves nos `.arb`: nenhuma tela mostra o nome de uma variante. Saíram o `commandDarkPaper` e os dois nomes do alto contraste.
- **O `--bench`** não aceita tema pela linha de comando. Ele fixa o Claro, para a medição não depender do sistema de quem mede.
- **Os testes de integração** também partem do Claro fixo. Eles passaram só pelo `flutter analyze`; rodam na Fase 8.
- **Quem não tem preferências gravadas** passa a seguir o sistema; num sistema escuro, o app abre escuro.
- **O papel no motor** só é pedido quando o `enginePaper` muda: o modo claro com o sistema mudando dá zero `.uno:ChangeTheme`, e o modo sistema dá um.

**Fase 6 (fechada):** `flutter analyze` limpo e `./test.sh` verde (1499 de Dart, 3 pulados sob a tag `vermelho` ou `inventario`, e o nativo). Os cenários do C9.4 saíram da tag; o que resta sob `vermelho` é a paridade do Clássico (Fase 7).

- **Os vermelhos antes das cores:** o Sépia quente (`Expected: be in range from 20 (inclusive) to 50 (inclusive) Actual: <222.85714285714286> surface`); o item de menu marinho, no `classico97` e no `classico97Escuro`; e o botão cheio na superfície, descrito abaixo.
- **O teste do bisel estava quebrado:** ele travava (10 min) porque o `loadRealFonts()` dentro de um `testWidgets` nunca termina. Passou para um `setUpAll` num grupo. Com a variante de verdade, ele acusou #C0C0C0 em cinco peças: era a borda das letras claras (#E6E6E6) misturada com o carvão. A sentinela agora limita a cor do texto a #BFBFBF, e o bisel não precisou de conserto.
- **O destaque dos menus no bisel:** o item sob o mouse ou com o foco usa o `primaryContainer` (o marinho no escuro). **No Clássico 97 claro isso também muda:** o destaque passa do cinza #D4D0C8 ao azul claro #A6CAF0. Os dois menus do `showMenu` (fichário e abas) continuam com o destaque do Material.
- **O perfil:** um teste novo parte de um registro sem os dois esquemas, regravado sem os comentários, e confere que os oito entram uma vez cada. Passou sem conserto (é uma conferência, e não um defeito).
- **A conferir:** o `menuButtonTheme` dá o `onSurface` ao texto também no item desligado, que pode parecer ligado. Já era assim antes desta fase; não foi verificado nem mudado.

**As cores ajustadas** (o ponto de partida, a cor final e o contraste que pediu):

| Cor | Partida | Final | Por quê |
|---|---|---|---|
| Clássico 97 escuro, a face (`surface`, `surfaceContainerLow`, `surfaceContainer`) | #333333 | #2D2D2D | Sobre #333333 nenhum azul dá ao mesmo tempo 3:1 contra a face e 4,5:1 com o branco: o primeiro pede luminância ≥ 0,199, o segundo ≤ 0,183 |
| Clássico 97 escuro, o `primary` | perto de #3A5FCD | #466CEB | O #3A5FCD sobre #333333 dá 2,23:1 (o branco nele, 5,68). O par final dá 3,02:1 contra a face e 4,56:1 com o branco |

- **Um teste novo para todos os temas:** o botão cheio aparece na superfície (`primary` contra `surface`, 3:1, WCAG 1.4.11). Antes o `tokens_test` só media isso nos modernos. Vermelho com as cores de partida: `Expected: a value greater than or equal to <3> Actual: <2.225111423827133>`.
- **Cores que o desenho não dava,** no Clássico 97 escuro: o `surfaceHigh` #404040, o `surfaceHighest` #3C3C3C, o fundo da janela #121212, o foco #E6E6E6.
- **O Sépia escuro** ficou com os pontos de partida do desenho. Contrastes: texto na superfície 11,57:1, `onPrimary` no `primary` 7,20:1, `primary` na superfície 6,80:1, tinta no papel 10,85:1.
- **No Clássico 97 escuro:** texto na face 11,03:1, texto de apoio 6,64:1, tinta no papel 12,63:1, branco no marinho 16,01:1.

**Fase 7 (fechada):** `flutter analyze` limpo e `./test.sh` verde (1509 de Dart, 2 pulados sob a tag `inventario`, e o nativo). Nenhum cenário sob `vermelho` sobrou: a paridade do Clássico passou a rodar no `./test.sh`.

- **Os vermelhos antes do código:** a barra de menus do Clássico estourava a 200 % (`A RenderFlex overflowed by 30 pixels on the right.`, a 750 px de largura, com as fontes de verdade; o estouro de 528 e 578 px da Fase 2 era só a fonte Ahem do teste, e a conferência pendente fecha assim); a lista de estilos do Clássico sem prévia (`Bad state: No element`, procurando o nome no próprio estilo); e os que a Fase 2 já anotou (ids só da faixa, controles diretos, seletores).
- **Uma suspeita caiu:** "Fechar" no tamanho da imagem sem o Enter perdia a largura. O teste passou sem conserto (a medida vale ao sair do campo), e ficou como guarda.
- **As moléculas** (`font_fields`, `paragraph_style_field`, `color_buttons`, `image_size_fields`) servem à faixa e ao Clássico; a altura vem dos tokens e a largura, de quem chama (sem parâmetro `compact`). O `font_picker` passou de organismo a molécula (nos testes mudou só a linha do `import`).
- **Comandos novos:** `layout.tamanhoPagina`, `margens`, `corPagina` e `tamanhoImagem` (este só com imagem), com diálogos em `WDialog` (`layout_dialogs.dart`). Os menus Formatar e Exibir ganharam os submenus Página e Zoom (o `MenuSpec` aceita submenu, e o `ids` o achata).
- **Achado, sem mudar:** o menu Formatar é mais alto que a tela de 1000 px; reorganizar em mais submenus é decisão de produto.
- **A conferir na Fase 9:** a revisão cética (o `CommandButton` só na faixa) e as moléculas a 26 px com a interface a 200 %.

**Fase 8 (fechada):** `./test.sh --integracao` verde: dart, nativo, os nove arquivos de antes e o `themes_test.dart` novo (5 cenários, 39 s sozinho, abaixo dos ~60 s).

- **Nenhum vermelho antes:** os cenários testam o que as Fases 5 a 7 já fizeram; passaram na primeira rodada.
- **Os cenários de imagem e de cor da página** chamam `doc.setGraphicSizeCm` e `doc.setPageColor` direto (as mesmas funções dos diálogos, que o teste de widget da Fase 7 cobre), e conferem o estado do motor.
- **O brilho do sistema** é o `platformBrightnessTestValue`; o tema do sistema da sessão não foi tocado.

**Fase 9 (fechada):** documentos escritos (D-105, D-106, as emendas no D-034, D-067, D-074 e D-104, o `CLAUDE.md`, o `AJUSTES-USO.md` e a tabela do `ARCHITECTURE.md`); memória sem crescimento além do ruído (tabela acima).

**A revisão cética, item por item, com a prova:**

- **A trava da paridade pega mesmo.** Tirei da lista `_ribbonOnly` o `exibir.recolherFaixa` (um id que só a faixa monta): `classic_parity_test` falhou com `Expected: empty Actual: ['exibir.recolherFaixa (Recolher a faixa)']`, e o arquivo voltou ao que era (`git checkout`). Um primeiro teste com um id que nem existe no registro passou, e de propósito: o registro de uso só conta ids registrados.
- **A migração das preferências** foi provada com o arquivo de verdade (`"tema": "classico97"`, `"zenPapel": "escuro"`) na Fase 5: vira família `classico97`, modo claro, e o zen guarda só a família (a combinação do zen que se perde está no D-105).
- **O `enginePaper` não usa ids**, e sim a família (`theme_families_test`, para as quatro).
- **A `WListRow` guarda o hover no próprio estado**, sem `notifyListeners` no painel.
- **As moléculas a 26 px com a interface a 200 %** passam (800×600 a 100 % e 1500×1000 a 200 %, com as fontes de verdade).
- **Nenhum cenário sob `vermelho` sobrou.**

**Pendências da revisão cética:** nenhuma. A decisão de produto da Fase 7 (o menu Formatar mais alto que a tela de 1000 px) segue em aberto e está anotada lá.

## Anexo · A lista da paridade (o executor preenche na Fase 1)

**Os ids que a faixa monta e o Clássico não alcança** (`classic_parity_inventory_test`):

| Id | Nome | Observação |
|---|---|---|
| `exibir.ajustarLargura` | Ajustar à largura | menu Exibir |
| `exibir.ajustarPagina` | Ajustar à página | menu Exibir |
| `exibir.umaPagina` | Uma página | menu Exibir |
| `exibir.variasPaginas` | Várias páginas | menu Exibir |
| `exibir.livro` | Livro (pares) | menu Exibir |
| `exibir.barraStatus` | Barra de status | menu Exibir |
| `exibir.recolherFaixa` | Recolher a faixa | só faz sentido com a faixa: exceção com o motivo no teste |
| `imagem.esquerda` | Imagem à esquerda | falta no Clássico |
| `imagem.centro` | Imagem no centro | falta no Clássico |
| `imagem.direita` | Imagem à direita | falta no Clássico |

**Os controles da faixa que chamam o `doc` direto** (`ribbon.dart`):

| Controle | Chamada (linha) | Caminho no Clássico hoje | Comando |
|---|---|---|---|
| Tamanho da página | `setPageSize` (:829) | painel Formatar (`inspector.dart:254`) | não há |
| Margens | `setPageMargins` (:841) | painel Formatar (`:266`) | não há |
| Cor da página | `setPageColor` (:880) | **nenhum** | não há |
| Estilo do parágrafo | `applyParagraphStyle` (:1070) | barra (`classic_bars.dart:182`) e painel | |
| Cor da fonte | `setFontColor` (:1237) | painel Formatar (`:402`, `:409`) | |
| Cor de fundo do parágrafo | `setParagraphBackground` (:1251) | painel Formatar (`:221`, `:230`) | |
| Realce | `setHighlight` (:1263) | painel Formatar (`:420`, `:427`) | |
| Fonte | `setFontName` (:1283) | barra (`classic_bars.dart:192`) | |
| Tamanho da fonte | `setFontSize` (:1295, :1309, :1318) | barra (`classic_bars.dart:208`) | |
| Tamanho da imagem | `setGraphicSizeCm` (:1648, :1662) | **nenhum** | não há |
