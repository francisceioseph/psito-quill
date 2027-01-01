# Acessibilidade: a auditoria (Etapa 12, D-109)

WCAG 2.2 nível AA, aplicada a um app de desktop (como na nota WCAG2ICT), com o eMAG 3.1 e a ABNT NBR 17060 como referência brasileira. Cada linha diz o que prova o critério. **"Passa" só com teste ou linha de código citados.** O que depende de ouvir o Orca fica como "à mão", e não como "passa".

Escrita em 06/12/2026, sobre o commit do splash (`8b79566`). Esta é a **primeira passada**: mediu o contraste, os alvos e os nomes da tela do editor; o foco dos diálogos e o que os painéis abertos têm ainda estão abertos (ver "O que falta").

## A tabela

| Critério | Vale? | Prova | Situação |
|---|---|---|---|
| 1.1.1 Conteúdo não textual | sim | `a11y_targets_test`: todo clicável da tela do editor tem nome (claro, escuro, Clássico claro e escuro) | passa na tela do editor; painéis e diálogos abertos: **aberto** |
| 1.3.1 Informação e relações | em parte | `Semantics` nos átomos (`w_button`, `w_checkbox`, `w_switch`...); `fase2b_a11y_test` | passa nos átomos. O texto do documento é imagem (ladrilhos): ver o limite abaixo |
| 1.3.4 Orientação | não se aplica | app de desktop, sem orientação | n/a |
| 1.4.1 Uso de cor | em parte | a Revisão tem o sinal do motor (sublinhado e riscado); os rótulos do fichário têm o nome | **aberto**: conferir a marca dos comentários e o ortográfico (cor só) |
| 1.4.3 Contraste do texto (4,5:1) | sim | `a11y_contrast_test`: 16 pares de texto, nas 8 variantes | passa (o azul do Clássico 97 escuro foi clareado, ver abaixo) |
| 1.4.4 Redimensionar o texto | sim | `UiZoom` e `fase2b_a11y_test` (200 %) | passa |
| 1.4.10 Refluxo | em parte | `fase2b_a11y_test` (1366, 1920, 2560 com escala) | passa nas telas medidas |
| 1.4.11 Contraste do que não é texto (3:1) | sim | `a11y_contrast_test`: foco, cursor, destaque e contorno nas 8 variantes | passa; o contorno do Clássico (claro e escuro) é 2,2:1 e 2,7:1: o limite da peça é o **bisel**, que o teste não mede ainda (**aberto**) |
| 1.4.12 Espaçamento do texto | não se aplica | a interface é desenhada, o espaçamento não é do usuário | n/a |
| 1.4.13 Conteúdo ao passar o mouse | sim | os `Tooltip` do Flutter são dispensáveis e persistem | passa (por construção do `Tooltip`) |
| 2.1.1 Teclado | sim | os átomos têm `FocusableActionDetector`; a grade da tabela tem setas e Enter | passa nos átomos; **aberto** um inventário de tudo o que só o mouse faz |
| 2.1.2 Sem armadilha de foco | sim | — | **aberto** (o inventário do Tab por diálogo) |
| 2.1.4 Atalhos de uma tecla | sim | os atalhos são trocáveis (`shortcut_dialog`) | passa |
| 2.2.1 Tempo ajustável | sim | o aviso do canto espera com o mouse por cima, a falha não some, e todos ficam no painel Notificações (`notices_test`) | passa |
| 2.2.2 Pausar, parar, ocultar | sim | o cursor pisca sem tempo; sem animação longa; "reduzir movimento" existe | passa |
| 2.3.3 Animação por interação | sim | `Settings.reduceMotion` | passa |
| 2.4.3 Ordem do foco | sim | — | **aberto** |
| 2.4.7 Foco visível | sim | `focusRing` passa o 3:1 em todas as variantes (`a11y_contrast_test`) | o contraste passa; **aberto** conferir o anel em cada diálogo |
| 2.4.11 Foco não obscurecido | sim | — | **aberto** |
| 2.5.2 Cancelamento do ponteiro | sim | os botões agem no soltar (`GestureDetector.onTap`) | passa |
| 2.5.3 Rótulo no nome | sim | `a11y_targets_test` (o rótulo é o nome) | passa na tela do editor |
| 2.5.7 Movimentos de arrastar | sim | arrastar na cortiça e no fichário tem o menu "Mover" e as teclas | **aberto**: provar com teste |
| 2.5.8 Tamanho do alvo (24 px) | sim | `a11y_targets_test`: nenhum clicável da tela do editor passa abaixo de 24 × 24 nas 4 variantes; a grade do "Inserir tabela" subiu de 22 para 24 (D-109) | passa na tela do editor; painéis e diálogos: **aberto** |
| 3.1.1 Idioma da página | sim | `app_pt.arb` e `app_en.arb`, o `Locale` do app | passa |
| 3.1.2 Idioma das partes | em parte | o documento tem o idioma do motor | **aberto** |
| 3.2.1 / 3.2.2 Foco e entrada previsíveis | sim | nenhum diálogo age só por receber o foco | passa (revisão do código, sem teste) |
| 3.3.1 / 3.3.2 / 3.3.3 Erros e instruções | sim | os diálogos de erro têm o texto e a saída | **aberto**: inventário |
| 4.1.2 Nome, papel e valor | sim | `a11y_targets_test` e `fase2b_a11y_test` | passa na tela do editor |
| 4.1.3 Mensagens de estado | sim | a grade da tabela e o contador de palavras são `liveRegion`; o aviso do canto também (D-168) | **aberto**: conferir com o Orca (à mão) |

## O que a auditoria mudou

- **A grade do "Inserir tabela"** tinha células de 22 px (WCAG 2.5.8). A área que clica agora tem 24 × 24, e o desenho segue com 22 px e o espaço de 1 px (`table_size_dialog.dart`).
- **Os testes de regra novos:** `test/unit/a11y_contrast_test.dart` (todo par de cor, toda variante; as lacunas conhecidas estão numa lista com o motivo, e o teste cobra que ela encolha) e `test/widget/a11y_targets_test.dart` (nome e 24 × 24 em toda a tela do editor, nas 4 variantes).

## As lacunas conhecidas

1. **O azul do destaque do Clássico 97 escuro** deu 3,0:1 como texto sobre o cinza. **Consertado** (decisão do Francisco, 06/12/2026): o `primary` foi de `#466CEB` para `#6F8FF7` (4,56:1 sobre `#2D2D2D`) e o `onPrimary` de branco para `#101010` (6,9:1 sobre o novo azul). O destaque dos menus (`primaryContainer`, o azul-marinho) não mudou.
1. **O contorno do Clássico 97** (claro e escuro) está abaixo de 3:1. O limite do botão ali é o bisel, e o teste ainda não mede o par `bevelLight` e `bevelDark` contra a superfície.
2. **O texto dentro do documento** (os ladrilhos do motor) é imagem para o Flutter. O leitor de tela lê só o parágrafo do cursor (D-067). É uma limitação do motor, dita no README; não se promete mais.

## O que falta (a segunda passada)

- O inventário **do foco** (o Tab em cada diálogo e painel, o anel visível, a volta ao ponto de partida).
- Os **alvos e nomes dos painéis e diálogos abertos** (esta passada mediu só a tela do editor).
- O par do bisel do Clássico (lacuna 2).
- O **roteiro do Orca** (`docs/ACESSIBILIDADE-ORCA.md`), que o Francisco executa à mão.
