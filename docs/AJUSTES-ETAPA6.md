# Ajustes do uso · Etapa 6 (M7, M6 e M3: a Revisão, a capitular e as opções de colar)

Plano de execução para um agente (Sonnet) implementar, testar e revisar o M7, o M6 e o M3 do `docs/AJUSTES-USO.md`. Escrito em 30/11/2026, sobre o commit `2d90e8f`; as linhas citadas podem ter andado. Segue o molde dos `docs/AJUSTES-ETAPA1.md` a `ETAPA5.md`.

## Contexto

- **M7 · A deleção com a mesma cor da adição.** Com a Revisão ligada, o texto inserido e o apagado saem na mesma cor, a do autor.
- **M6 · A capitular de 2 ou 3 linhas desenha errado.** O estado é "a reproduzir". A Etapa 5 tirou uma causa: o `patchStyles` não move o cursor (o roteiro `c4-estilo`), então o estilo cai no parágrafo certo.
- **M3 · As opções de colar.** Depois de colar não há como escolher "só o texto". Também falta o botão dividido do colar na faixa, que ficou pendente do M2.

**Decidido com o Francisco** (AJUSTES-USO, as respostas): o padrão ao colar é **manter a formatação**. Uma preferência troca para "só o texto".

## As causas achadas na investigação

### M7: o perfil não diz as cores, e o LibreOffice usa a do autor

O `main.xcd` da 24.2 (`/usr/lib/libreoffice/share/registry`) tem o grupo `/org.openoffice.Office.Writer/Revision/TextDisplay`:

| Grupo | `Attribute` (padrão) | `Color` (padrão) |
|---|---|---|
| `Insert` | 3 | -1 |
| `Delete` | 3 | -1 |
| `ChangedAttribute` | 1 | -1 |

- O `-1` é a **cor do autor**, e as duas ações recebem a mesma cor. Esse é o defeito.
- O `Attribute` 3 é lido conforme o grupo: sublinhado na inserção e riscado na deleção, pela leitura do `modcfg.cxx`. **Isso precisa da sonda:** se o 3 da deleção não for o riscado, o atributo também entra no perfil.
- O `LoProfile.ensureSettings` (`lib/src/kit/lok/lo_profile.dart:94`) não escreve nada nesse grupo.

**A mesma classe (o motor desenha uma marca da Revisão pela cor do autor, ou fora dos tokens):**

1. **`ChangedAttribute`** (um negrito aplicado com a Revisão ligada) também sai na cor do autor. Ele entra junto, com uma terceira cor ou a da inserção; a sonda mostra como fica.
2. **A barra na margem** das linhas alteradas (`Revision/LinesChanged`, se existir na 24.2: confira no `main.xcd`) também usa uma cor do LibreOffice.
3. **O papel escuro (D-074):** o motor desenha no esquema claro irmão, e o `invertPixels` inverte a luminosidade mantendo o tom.
   - A cor gravada no perfil é a do papel **claro**. Depois da inversão, o azul e o vermelho continuam azul e vermelho, mas mudam de luminosidade.
   - É preciso conferir que os dois continuam legíveis no papel escuro, com o `PaperInvert.apply`, que faz a mesma conta.
4. **A troca de tema com o motor ligado.** O perfil é lido ao ligar, como o ondulado da ortografia (o `PaperScheme.spell`, D-067: "trocar de esquema depois não muda").
   - Se cada tema tiver o seu par, trocar de tema não troca as cores até o motor religar.
   - A sonda `m7-vivo` diz se uma macro consegue mudar a configuração com o motor ligado. Se não conseguir, vale o precedente da ortografia, e isso fica registrado.
5. **O painel de alterações** (`changes_panel.dart:34` e `:41`) tem os ícones `add` e `remove`, mas sem cor. A pessoa não liga o cartão à marca da página.

### M6: suspeita de ladrilhos velhos depois do `LoadStyles`

O caminho é o `setDropCap` (`lib/src/document/page_format.dart:140`):
1. o `patchStyles` grava a cópia FODT;
2. o `addDropCapStyle` (`style_patch.dart:288`) cria um estilo filho com `<style:drop-cap style:lines="N" style:length="1" style:distance="0.1cm"/>`;
3. o motor converte a cópia para ODT, e o `.uno:LoadStyles` a carrega;
4. o `StyleApply` aplica o estilo novo no parágrafo.

**As suspeitas, na ordem:**

1. **A invalidação.** Como o `.uno:ChangeTheme` na 24.2 (CLAUDE.md: "não invalida os ladrilhos. Depois dele vem o `repaintAll`"), o `LoadStyles` ou o `StyleApply` de um estilo com capitular podem não invalidar as linhas 2 e 3, que a letra grande ocupa. A primeira linha se redesenha, e as de baixo ficam velhas.
   - **O sinal:** o desenho se acerta sozinho depois de rolar a página ou de digitar ali.
2. **O motor desenha errado** com aqueles atributos (a `distance` em cm, o `length` 1 numa palavra que começa com aspas ou travessão).
   - **O sinal:** o PPM do motor sozinho, depois de um `repaintAll`, também sai errado.
3. **A camada do Quill:** o cursor e a seleção são do Flutter (D-033), mas o retângulo do cursor vem do motor. Um cursor que fica na altura errada ao lado da letra grande vem do motor ou do `DocumentView`.
   - **Isso é visto, não suposto.** O cenário de teste confere o retângulo do cursor depois da capitular.

**A mesma classe (algo que vem do `patchStyles` e não redesenha):**
- os outros usuários do `patchStyles` passam pelo mesmo `LoadStyles`: tirar o cabeçalho ou o rodapé, a primeira página diferente, as páginas pares diferentes e a hifenização do documento (`page_format.dart:102` a `:127`);
- a cena da Etapa 5 cria o estilo "Cena" pelo mesmo caminho.

Se a suspeita 1 se confirmar, o conserto vai **no fim do `patchStyles`**, num lugar só, e não em cada um dos que o chamam. Mesmo assim, cada caminho ganha o seu cenário, para provar.

### M3: o colar não lembra o que fez, e a faixa não tem a escolha

- O `_paste` (`document_controller.dart:1976`) decide pelo `pasteActionFor` (`paste_plan.dart:38`) e esquece. Não há como voltar e colar de outro jeito.
- **O que dá para usar:**
  - o `pastePlain` (Ctrl+Shift+V, D-099) já cola o texto, no estilo do parágrafo do cursor;
  - o `userKit` (D-100) já marca **toda** ação da pessoa. Ele é o lugar natural para a escolha sumir ao digitar, sem um ponto novo em cada entrada.
- **"Só o texto" depois de colar** é o Ctrl+Z do motor e o colar do texto. Isso só serve se o colar for **uma** ação no desfazer: o `insertTransferable` da macro `Colar` e o `paste` do LOK. **A sonda confere.**
  - Se não for, o Ctrl+Z desfaz meio colar, e o texto entra por cima do resto. Isso é pior que não ter a opção.

**A mesma classe:**
1. **Desfazer a coisa errada.** Entre o colar e a escolha, qualquer ação (uma tecla, um comando da faixa, o salvamento automático?) muda o topo do desfazer.
   - A escolha precisa sumir com a primeira ação da pessoa.
   - Antes do `.uno:Undo`, ela precisa conferir que o topo ainda é o colar. A sonda `m3-desfazer` diz se o `getCommandValues(".uno:Undo")` dá a lista com o nome das ações na 24.2.
2. **A área mudou** entre o colar e a escolha (a pessoa copiou em outro programa). Ler a área de novo traria outra coisa.
   - Sair da janela tira o foco, e a escolha some. Isso fecha o caso sem guardar o conteúdo.
3. **O colar que não colou nada** (`PasteNothing`, uma área vazia) não mostra a escolha.
4. **O colar de texto simples** (`ForeignText`, ou o Ctrl+Shift+V) não tem formatação para escolher, então não mostra a escolha. Com a preferência "só o texto", é o contrário: a escolha aparece num colar rico que entrou como texto e oferece "Manter a formatação".
5. **O botão dividido da faixa** (o resto do M2): o colar da faixa (`ribbon.dart:1388`, `:1408` e `:1425`) só tem o "Colar".

## O desenho

### M7: as cores da Revisão saem dos tokens

**1. Um par de tokens por tema.**
- O `QuillColors` (`lib/src/ui/tokens/tokens.dart`) ganha o `changeInsert` e o `changeDelete`. Cada tema em `lib/src/ui/tokens/themes/` os define: o azul e o vermelho, e no alto contraste os mais fortes.
- Nenhuma cor literal fora dos temas, e o `tokens_test` confere.

**2. O perfil escreve o par** do esquema do motor.
- O `PaperScheme` (`lo_profile.dart:13`) ganha `insert` e `delete`, no molde do `spell`. Para um tema escuro, entram os do esquema claro irmão, porque o motor desenha no claro e o Quill inverte.
- O `paperSchemes(...)` (`themes.dart`) os preenche, e o `ensureSettings` escreve:
  - `/org.openoffice.Office.Writer/Revision/TextDisplay/Insert` e `Delete`, o `Color` (e o `Attribute`, se a sonda pedir);
  - o `ChangedAttribute` e a barra da margem, conforme a sonda.

  Pelo `propItem`, os itens entram na lista que o `_removeOurItems` tira antes de regravar, como a ortografia, para não acumular.
- **Qual par vai ao perfil:** o do tema atual ao ligar, como o `current`.
  - Se a sonda `m7-vivo` mostrar que uma macro muda a cor com o motor ligado (a `ConfigurationUpdateAccess`, e depois o `repaintAll`), a troca de tema também a manda. Isso é uma macro `CoresRevisao(insert, delete)` no `quill_macros.dart`, chamada onde o `ChangeTheme` é chamado.
  - Se não mudar, vale ao religar, como a ortografia. Registre.

**3. Os cartões do painel** (`changes_panel.dart`): o ícone de cada tipo usa o token (`changeInsert`, `changeDelete`). O texto continua na cor de sempre, para o contraste.

**4. Um teste de tokens** (no `tokens_test`, ou num `revision_colors_test.dart`), para cada tema:
- a inserção e a deleção diferem no tom (a distância de matiz, ou a diferença no espaço de cor, com um limiar escrito no teste e explicado);
- as duas têm contraste de pelo menos 3:1 contra o papel. Num tema escuro, contra o papel depois do `PaperInvert.apply`, que é como a pessoa vê.

### M6: reproduzir pelos pixels, consertar num lugar só

- **Reproduzir sem captura de tela** (CLAUDE.md), por dois caminhos:
  - **o `lok_probe`/`lok_script` com os PPMs:** aplicar a capitular de 3 linhas num parágrafo longo e gravar os ladrilhos antes e depois de um `repaintAll`. Se os dois PPMs diferem, a suspeita 1 se confirma. Se os dois estão errados (a letra em cima das linhas), é a suspeita 2;
  - **na integração:** o `pqk_debug_tiles` e o invariante da tela (`integration_test/support/screen_invariant.dart`, D-097), comparados com os mesmos ladrilhos depois de um `repaintAll` forçado pelo teste.
- **Se a suspeita 1 se confirmar:** o `patchStyles` termina com o `kit.repaintAll()` depois do `LoadStyles` e da cópia de cerca.
  - O `setDropCap` também pede um depois do `StyleApply`, porque o `StyleApply` vem depois do `patchStyles`.
  - Faça isso por um gancho (`repaintAfter: true`) ou por uma chamada no fim do `setDropCap`, o que ficar mais claro. O comentário diz o porquê, como o do `ChangeTheme`.
- **Se a suspeita 2 se confirmar:** teste no `lok_script` outros atributos (a `distance` em pt, o `length` pela palavra, o `style:drop-cap` com o `style:style-name` do caractere). Se nenhum servir, **pare e pergunte**.
- **O cursor (a suspeita 3):** se o retângulo do cursor do motor estiver certo e o Quill o desenhar errado, o conserto vai no `DocumentView`. Se o do motor estiver errado, registre e pergunte.

### M3: a escolha depois de colar (D-101)

**1. O que o controlador lembra:** só a forma do último colar, nunca o conteúdo.

```dart
/// O último colar que ainda pode ser trocado (M3): como entrou, e onde o
/// cursor estava depois. Some na primeira ação da pessoa (o [userKit]), ao
/// perder o foco, e ao trocar de aba.
class PasteUndoable {
  const PasteUndoable({required this.asPlain, required this.at});
  final bool asPlain;   // entrou como texto simples
  final Rect at;        // o cursor depois do colar, em twips
}
PasteUndoable? get lastPaste;
```

- O `_paste` grava o `lastPaste` só quando o colar teve **as duas formas possíveis**:
  - um `PasteQuillCopy` ou um `PasteRich`, com a preferência de manter a formatação;
  - ou um conteúdo rico que entrou como texto, com a preferência "só o texto".
- O `userKit` o apaga. O próprio colar e a troca passam por um caminho que **não** o apaga na hora: o colar grava o `lastPaste` **depois** de mandar ao motor.
- O retângulo do cursor é o do primeiro `CursorMoved` depois do colar. Até ele chegar, a escolha não aparece.

**2. A troca** (Command):

```dart
/// Desfaz o último colar e cola de novo do outro jeito. false: o topo do
/// desfazer não é mais o colar (não mexe em nada).
Future<bool> repasteAs({required bool plain});
```

- Ela confere o topo do desfazer pelo caminho da sonda `m3-desfazer`. Se não der para conferir, a escolha some com qualquer evento de edição que chegue depois do colar.
- Manda o `.uno:Undo` e depois o `_paste(plainOnly: plain)`. A área é lida de novo, então nada do conteúdo fica guardado.
- O desfazer é o `undo()` que já existe (`document_controller.dart:1212`), com o `Repair` (C4, Etapa 5). Um `.uno:Undo` sem ele não desfaz o grupo de uma macro, como o da `Colar`.
  - O `undo()` passa pelo `userKit` e apaga o `lastPaste`. Isso está certo: a troca pega o `lastPaste` antes, e o colar novo grava o seu depois.

**3. A escolha na tela:** um botão pequeno ao lado do cursor, num `Positioned` dentro do `Stack` do `DocumentView`, pela mesma conta de twips para pixels que desenha o cursor.
- É um átomo ou molécula novo, por exemplo um `WPasteOptions` em `lib/src/ui/molecules/`. Ele lê só os tokens e tem `Semantics` e `Tooltip`.
- Ao abrir, ele mostra "Manter a formatação" e "Só o texto", com a atual marcada.
- **Some:** ao digitar ou com qualquer ação (pelo `lastPaste == null`), ao clicar fora, com o Esc, ao trocar de aba e ao perder o foco da janela.
- **Pelo teclado:** a tecla Ctrl **sozinha** (apertada e solta sem outra tecla, como no Word) abre a escolha. As setas e o Enter escolhem.
  - A regra "Ctrl sozinho" é uma função pura, testável: `CtrlTap`, que olha a sequência de eventos de tecla.
  - O comando `editar.opcoesDeColar` vai no `CommandRegistry`, sem atalho fixo, e aparece na busca única.
- **O leitor de tela:** ao aparecer, o anúncio "Opções de colar: Ctrl" (`SemanticsService.announce`), com o texto nos `.arb`.
- **A memória:** nada novo além de um objeto pequeno e de um widget que só existe enquanto a escolha está na tela. Sem `notifyListeners` por cursor: a escolha lê o `lastPaste` no `build` que o cursor já provoca.

**4. A preferência:** o `Settings.pasteKeepsFormat`, gravado como `colarComFormatacao` e verdadeiro por padrão.
- Ela aparece nas Preferências (`preferences_view.dart`), na seção de edição.
- Com ela falsa, o Ctrl+V cola só o texto, e a escolha oferece "Manter a formatação".
- O Ctrl+Shift+V continua sendo sempre só o texto, sem escolha.

**5. A faixa:** o "Colar" vira um botão dividido. A parte grande é o Ctrl+V, e a seta abre "Colar" e "Colar só o texto" (o `CommandIds.pastePlain`). Os três tamanhos da faixa (`ribbon.dart:1388`, `:1408` e `:1425`) mudam juntos.
- Se existir um botão dividido nos átomos, use-o. Se não, crie um pelo molde dos outros: ele lê os tokens, com nome para o leitor de tela e caminho pelo teclado.

## Como trabalhar (vale para todas as fases)

- **BDD e TDD:** cada cenário (Dado / Quando / Então) vira um teste com o nome do cenário, em português. O teste falha primeiro, pelo motivo certo, e você anota a mensagem. Só então vem o código.
- **O M6 é "a reproduzir".** O teste dos pixels vem antes de qualquer mudança.
  - Uma suspeita cujo teste não falhar cai: anote e não conserte.
  - Um `repaintAll` "por via das dúvidas" é proibido: ele custa o redesenho da tela inteira.
- **Ao fim de cada fase:** `flutter analyze` sem avisos, `./test.sh` verde e o entregável conferido. Diga em uma ou duas linhas o que fechou.
- **Regras do CLAUDE.md, sem exceção:**
  - nunca `xdotool`;
  - nunca captura de tela: os pixels vêm do `pqk_debug_tiles` e dos PPMs do `lok_probe`;
  - o motor só pela thread do kit;
  - textos visíveis só nos `.arb`;
  - cores só nos temas;
  - os testes trabalham em cópias, nunca no Dustland nem no Silicon Gods de verdade;
  - commit só quando o Francisco pedir.
- **Antes de usar algo novo do motor, pergunte a ele** (D-029): na 24.2, `success: false` não quer dizer que falhou. Confira pelo estado (a cópia, os pixels, a configuração).
- **As decisões:** o **D-101** (as opções de colar, M3); uma emenda ao D-089 (as cores da Revisão, M7), ao D-067 (a cor que vale ao religar, se for o caso) e ao D-075 (o redesenho depois do `patchStyles`, M6, se a suspeita 1 se confirmar).

## Fase 0 · A linha de base

**Entregável:** a tabela "Antes" de "Resultados" preenchida.

1. `git status` limpo.
2. `flutter analyze` e `./test.sh`: anote quantos testes passam.
3. `tool/bench.sh` três vezes: anote a mediana do RSS.
4. Leia no `docs/DECISOES.md`: o D-029, o D-033, o D-067, o D-074, o D-075, o D-089, o D-090, o D-097, o D-098 e o D-099.

## Fase 1 · As sondas (D-029)

Os roteiros ficam em `packages/psito_quill_kit/linux/tools/roteiros/m7-*.txt`, `m6-*.txt` e `m3-*.txt`, rodados numa cópia de um capítulo. Use um perfil copiado para os que mexem na configuração. Se faltar um passo ao `lok_script`, acrescente-o, com o teste do nativo se houver.

| Roteiro | Pergunta | O que anotar |
|---|---|---|
| `m7-cores` | Com `Insert/Color` azul e `Delete/Color` vermelho no `registrymodifications.xcu`, a Revisão ligada, uma palavra inserida e outra apagada: os pixels (o `color` do `lok_script`) saem azul e vermelho? A apagada vem riscada com o `Attribute` 3? | as cores medidas, o riscado |
| `m7-atributo` | O `ChangedAttribute` e a barra da margem existem na 24.2? Com que cor saem? | os nomes no `main.xcd`, as cores |
| `m7-escuro` | O mesmo do `m7-cores`, com o `invert` ligado (o papel escuro): as duas cores continuam distintas e legíveis? | as cores depois da inversão |
| `m7-vivo` | Com o motor ligado, uma macro que muda o `Insert/Color` pela `ConfigurationUpdateAccess` (e o `commitChanges`), mais um `repaintAll`: a cor muda? Só num documento aberto depois? | sim, não, ou só no próximo |
| `m6-capitular` | Num parágrafo longo, a sequência do `setDropCap` (a cópia, o `LoadStyles` do estilo com `drop-cap` de 3 linhas, o `StyleApply`): o PPM logo depois e o PPM depois de um `repaintAll` são iguais? Algum dos dois está errado? | a diferença por ladrilho, a descrição |
| `m6-outros` | O mesmo do `m6-capitular`, para tirar o cabeçalho, a primeira página diferente e a hifenização do documento | a diferença por ladrilho |
| `m6-cursor` | Depois da capitular, o retângulo do cursor (o callback 1) no começo da linha 2 está ao lado da letra grande? | os twips |
| `m3-desfazer` | O colar pela macro `Colar` e o `paste` do LOK (HTML e texto) entram como **uma** ação no desfazer? O `getCommandValues(".uno:Undo")` dá a lista com o nome de cada ação? | um ou vários; o JSON |
| `m3-troca` | Colar o HTML, depois `.uno:Undo` e o `paste` do texto: o documento fica igual a colar só o texto direto? | a cópia FODT dos dois |

**O portão de decisão:**
- **M7:**
  - o `m7-cores` não muda as cores: **pare e pergunte**;
  - o `m7-vivo` muda: a macro entra; se não muda, vale ao religar.
- **M6:**
  - os PPMs diferem: a suspeita 1, o `repaintAll`;
  - iguais e errados: a suspeita 2;
  - iguais e certos: o defeito está no Quill, e a integração da Fase 2 o procura.
- **M3:**
  - o colar é mais de uma ação no desfazer, ou a troca não dá o mesmo documento: **pare e pergunte**. Sem isso, a escolha desfaria pela metade;
  - o `getCommandValues(".uno:Undo")` dá a lista: a troca confere o topo; se não dá, ela some com qualquer edição depois do colar.

**Entregável:** a tabela "Sondas" preenchida e os caminhos decididos.

## Fase 2 · Os testes (vermelhos)

**Unidade e widget:**

| Cenário (Dado / Quando / Então) | Item |
|---|---|
| Dado o tema claro, quando o perfil é escrito, então o `registrymodifications.xcu` tem o `Insert/Color` e o `Delete/Color` dos tokens, e escrever duas vezes não duplica os itens | M7 |
| Dado o tema escuro, quando o perfil é escrito, então as cores são as do esquema claro irmão | M7 |
| Para cada tema, a inserção e a deleção diferem no tom, e cada uma tem contraste de pelo menos 3:1 contra o papel como a pessoa o vê | M7 |
| Dado o painel de alterações com uma inserção e uma deleção, então os ícones usam o `changeInsert` e o `changeDelete` | M7 |
| Dado um HTML na área (o kit falso), quando aperto Ctrl+V, então a escolha aparece ao lado do cursor, com "Manter a formatação" marcada | M3 |
| Dada a escolha na tela, quando digito uma letra, então ela some, e o motor não recebe Undo | M3 |
| Dada a escolha na tela, quando escolho "Só o texto", então o kit recebe o `.uno:Undo` e depois o `pasteText` com o texto da área, e a escolha some | M3 |
| Dada a escolha na tela, quando aperto e solto o Ctrl sozinho, então ela abre, e as setas e o Enter escolhem | M3 |
| Dado Ctrl+C (o Ctrl com outra tecla), então a escolha não abre | M3 (`CtrlTap`) |
| Dado um texto simples de fora na área, quando aperto Ctrl+V, então a escolha não aparece | M3, defeito 4 |
| Dada a área vazia, quando aperto Ctrl+V, então a escolha não aparece | M3, defeito 3 |
| Dada a preferência "só o texto", quando aperto Ctrl+V com um HTML, então entra o texto, e a escolha oferece "Manter a formatação" | M3 |
| Dada a escolha na tela, quando troco de aba ou a janela perde o foco, então ela some | M3, defeito 2 |
| Dado que o topo do desfazer não é mais o colar (pelo caminho da sonda), quando escolho "Só o texto", então nada vai ao motor | M3, defeito 1 |
| Dada a faixa, quando abro a seta do Colar, então aparece "Colar só o texto", e escolher chama o `pastePlain` | M3, defeito 5 |
| Dada a escolha na tela, então o leitor de tela recebe o anúncio, e cada opção tem nome | M3 |

**Integração**, num arquivo novo, `integration_test/revision_and_paste_test.dart` (o `test.sh` roda um processo por arquivo):

| Cenário | Item |
|---|---|
| Dada a Revisão ligada, quando insiro uma palavra e apago outra, então os ladrilhos têm pixels da cor do `changeInsert` e da `changeDelete` (pelo `pqk_debug_tiles`, contando a tinta de cada cor com uma tolerância) | M7 |
| O mesmo no papel escuro, contra as cores depois do `PaperInvert.apply` | M7 |
| Dado um parágrafo longo, quando aplico a capitular de 3 linhas, então os ladrilhos são iguais aos de depois de um `repaintAll` forçado pelo teste (o invariante da tela) | M6, a suspeita 1 |
| Dado o mesmo, então o retângulo do cursor no começo da linha 2 fica à direita da letra grande | M6, a suspeita 3 |
| Dado o cabeçalho ligado, quando o tiro, então os ladrilhos são iguais aos de depois de um `repaintAll` | M6, a mesma classe |
| Dado um HTML com negrito colado, quando escolho "Só o texto", então a cópia FODT não tem o negrito e tem o texto uma vez só | M3 |

**Entregável:** os cenários escritos. Anote quais falharam, com a mensagem; os que passarem derrubam a suspeita, e você também anota. Os de integração só rodam na Fase 5.

## Fase 3 · O M7 e o M6 no código

- **Os tokens:** `tokens.dart` e os cinco temas.
- **O perfil:**
  - `lo_profile.dart`: o `PaperScheme.insert` e o `delete`, e os itens da Revisão no `ensureSettings` e no `_removeOurItems`;
  - `themes.dart`: o `paperSchemes`;
  - `main.dart`, se o par for passado por lá.
- **A macro `CoresRevisao`**, só se o `m7-vivo` funcionou.
- **`changes_panel.dart`:** a cor dos ícones.
- **O M6:** só o que a Fase 1 e a Fase 2 mostraram (o `repaintAll` no lugar certo, ou os atributos do `drop-cap`). O comentário diz o porquê.

**Entregável:** os cenários de unidade do M7 verdes, e os outros testes continuam verdes.

## Fase 4 · O M3 no código

- **`document_controller.dart`:**
  - o `PasteUndoable`, o `lastPaste` e o `repasteAs`;
  - o `userKit` limpa o `lastPaste`;
  - a troca de aba e a perda de foco também o limpam.
- **`lib/src/commands/ctrl_tap.dart` (novo):** a regra do Ctrl sozinho.
- **`commands_document.dart`:** o `editar.opcoesDeColar`.
- **A molécula `WPasteOptions`**, posta no `DocumentView`.
- **`settings.dart` e `preferences_view.dart`:** o `pasteKeepsFormat`.
- **`ribbon.dart`:** o botão dividido.
- **Os dois `.arb`:**
  - "Opções de colar", "Manter a formatação", "Só o texto", "Colar só o texto";
  - o anúncio do leitor de tela;
  - o texto da preferência.

**Entregável:** os cenários de unidade e de widget do M3 verdes, e os outros testes continuam verdes.

## Fase 5 · A integração

**Peça o aval do Francisco antes:** a integração abre uma janela. Rode o `integration_test/revision_and_paste_test.dart` da Fase 2. Meça o tempo: se passar de ~60 s, fale com o Francisco.

**Entregável:** os cenários verdes.

## Fase 6 · Fechar: memória, documentos e revisão cética

1. **A memória:** `tool/bench.sh` três vezes, com a mediana na tabela "Depois". Nada novo fica na memória além do `lastPaste`. Crescer mais de ~5 MB pede o `tool/mapas.py` e uma explicação.
2. **Os documentos:**
   - **`docs/DECISOES.md`:**
     - o **D-101** ("As opções de colar"): o que se lembra (a forma, nunca o conteúdo), quando some, a troca pelo Ctrl+Z conferido, o Ctrl sozinho, a preferência e o botão dividido;
     - a emenda ao D-089: as cores da Revisão pelos tokens, e o que a sonda mostrou do `Attribute`, do `ChangedAttribute`, da barra e da troca de tema;
     - a emenda ao D-075, se o `patchStyles` passou a redesenhar.
   - **`CLAUDE.md`:**
     - no item da Revisão: "as cores da inserção e da deleção são os tokens `changeInsert` e `changeDelete`, escritos no perfil (`Revision/TextDisplay`)";
     - no item do colar: "depois de colar, a escolha (`lastPaste`, D-101) troca pelo Ctrl+Z e some na primeira ação da pessoa";
     - se for o caso, no item do D-075: "depois do `LoadStyles`, o `repaintAll`".
   - **`docs/AJUSTES-USO.md`:** o M7, o M6, o M3 e o M2 (a faixa) marcados como resolvidos, com as causas de verdade, e a tabela do resumo atualizada.
3. **A revisão cética** (abaixo).
4. **Pare antes do commit.** Mensagem proposta: `feat: as opções de colar, e as cores da Revisão e a capitular corrigidas`. O corpo, em português, diz o M7, o M6, o M3 e os defeitos da mesma classe consertados, e termina com o `Co-Authored-By`.

## A revisão cética (lista para o revisor)

Desconfie de cada linha. Para cada item, diga "conferido" com a prova (o teste, a linha ou o comando) ou abra uma pendência.

**O M7:**
- [ ] O teste de integração mede a cor nos pixels, não só no arquivo do perfil?
- [ ] O tema escuro foi conferido depois da inversão?
- [ ] Os itens da Revisão saem no `_removeOurItems`? Rode o `ensureSettings` três vezes e conte os itens.
- [ ] Trocar de tema com o motor ligado faz o que o D-089 emendado diz, nem mais nem menos?
- [ ] O alto contraste tem as cores dele, e não as do claro?

**O M6:**
- [ ] O `repaintAll` entrou só onde um teste ficou vermelho antes? Prove: tire-o por um instante, veja o teste do invariante ficar vermelho e desfaça.
- [ ] Ele roda uma vez por `patchStyles`, e não por ladrilho nem por tecla?
- [ ] A capitular de 2 linhas também foi conferida, e não só a de 3?

**O M3:**
- [ ] Toda ação da pessoa apaga o `lastPaste`? Ele está no `userKit`, e nenhum caminho de edição escapa (o `grep` de `kit.uno`, `kit.post*` e `kit.paste*` no controlador, fora do `userKit`)?
- [ ] O `.uno:Undo` da troca nunca roda com o topo do desfazer em outra coisa? Prove com o cenário do defeito 1.
- [ ] Nada do conteúdo colado fica guardado depois do colar (o `lastPaste` não tem texto nem HTML)?
- [ ] O Ctrl sozinho não abre a escolha quando o Ctrl fez parte de um atalho (Ctrl+C, Ctrl+Z, Ctrl+clique)?
- [ ] A escolha tem nome para o leitor de tela, o anúncio, e caminho pelo teclado?
- [ ] A preferência muda o Ctrl+V e não muda o Ctrl+Shift+V?
- [ ] O botão dividido está nos três tamanhos da faixa?

**Gerais:**
- [ ] Os textos novos estão nos dois `.arb`, e as cores novas só nos temas (o `tokens_test`)?
- [ ] Cada defeito da mesma classe tem um teste, ou a anotação de que o teste não falhou?
- [ ] O `flutter analyze` está limpo, o `./test.sh` verde, a integração verde, e o RSS dentro de ~5 MB da base?

## Arquivos que mudam

| Arquivo | O que muda |
|---|---|
| `lib/src/ui/tokens/tokens.dart`, `themes/*.dart` | o `changeInsert` e o `changeDelete` |
| `lib/src/kit/lok/lo_profile.dart`, `themes.dart` (`paperSchemes`), talvez `lib/main.dart` | as cores da Revisão no perfil |
| `lib/src/kit/lok/quill_macros.dart` | a `CoresRevisao` (só se o `m7-vivo` funcionar) |
| `lib/src/ui/organisms/changes_panel.dart` | a cor dos ícones |
| `lib/src/document/page_format.dart` | o redesenho depois do `patchStyles` e da capitular (só se a suspeita 1 se confirmar) |
| `lib/src/document/document_controller.dart` | o `lastPaste` e o `repasteAs` |
| `lib/src/commands/ctrl_tap.dart` (novo), `commands_document.dart` | o Ctrl sozinho e o comando |
| `lib/src/ui/molecules/w_paste_options.dart` (novo), `organisms/document_view.dart` | a escolha ao lado do cursor |
| `lib/src/ui/organisms/ribbon.dart` (e um átomo do botão dividido, se faltar) | o colar dividido |
| `lib/src/settings/settings.dart`, `lib/src/ui/organisms/preferences_view.dart` | o `pasteKeepsFormat` |
| `lib/l10n/app_pt.arb`, `app_en.arb` | os textos |
| `packages/psito_quill_kit/linux/tools/lok_script.cc`, `roteiros/m7-*`, `m6-*`, `m3-*` (novos) | as sondas |
| Os testes: `lo_profile_test.dart`, `tokens_test.dart`, os de widget do colar e da faixa, `ctrl_tap_test.dart` (novo), `integration_test/revision_and_paste_test.dart` (novo) | os cenários |
| `docs/DECISOES.md`, `docs/AJUSTES-USO.md`, `CLAUDE.md` | os registros |

## Pontos de parada

Pare e pergunte ao Francisco:
- se as cores do perfil não mudarem os pixels (`m7-cores`);
- se o colar não for uma ação só no desfazer, ou a troca não der o mesmo documento (`m3-desfazer`, `m3-troca`);
- se o M6 for o motor desenhando errado e nenhum atributo do `drop-cap` servir;
- antes da Fase 5, para rodar a integração;
- se a memória (mediana de 3 do `tool/bench.sh`) crescer mais de ~5 MB;
- se a causa ou o comportamento achado não bater com o plano: descreva o que viu e proponha o caminho antes de escrever;
- antes de qualquer commit ou push.

## Resultados (o executor preenche)

| | Antes | Depois |
|---|---|---|
| Testes (unidade + widget + nativo) | 863 + 59 | 918 + 59 |
| Integração | (não rodada na base) | `revision_and_paste_test`: 9 cenários verdes, 45 s (62 s com a build). Os outros arquivos de integração não rodaram (o aval foi para este) |
| RSS do bench, mediana de 3 | pico 475,6 MB; `rss_30p` 454,5 MB | pico 482,1 MB (+6,5); `rss_30p` 452,7 MB (−1,8). O `tool/ab.py 2d90e8f` (5 rodadas, o mesmo dia): RSS com o motor ligado +1,0, vazio 0,0, com o capítulo −5,5, depois de rolar +5,1, depois de digitar +1,4. Para os dois lados, e o bench não roda o código novo: a variação entre rodadas |

**As sondas:**

| Roteiro | Resultado | Decisão |
|---|---|---|
| `m7-cores` | Sem o perfil, a inserção e a deleção saem no mesmo azul do autor (584 px no tom de 210°). Com `Insert/Color` 1f5fbf e `Delete/Color` c0262d: a inserção azul e sublinhada (a linha de cor a 0,87 da altura da tinta), a deleção vermelha e riscada (a 0,47). | O par vai ao perfil. O `Attribute` 3 já dá o sublinhado e o riscado: não entra. |
| `m7-atributo` | O `ChangedAttribute` e o `LinesChanged` (`Mark` 3, `Color` 0, preto) existem na 24.2. Sem o perfil, o negrito marcado sai no azul do autor; com o verde, 119 px verdes. A barra da margem: 18 px na cor do perfil. | O `ChangedAttribute` recebe a cor da inserção (é uma forma nova que entrou), para não ficar na cor do autor. A barra fica como está: o preto é a tinta nos papéis claros e vira a tinta clara na inversão do escuro, nunca a cor do autor. |
| `m7-escuro` | Com a inversão do Escuro (papel 1e2025 conferido nos ladrilhos): a inserção ~#5381c6 (210°) e a deleção ~#d45760 (330°), distintas, com o sublinhado e o riscado no lugar. | O teste de tokens confere o contraste depois do `PaperInvert.apply`. |
| `m7-vivo` | A macro com a `ConfigurationUpdateAccess` roda e grava (lida de volta: 2056127), mas o Writer não relê: nem o documento aberto (com o `repaint`) nem um aberto depois mudam. | Vale ao religar, como a ortografia (D-067). Sem a macro `CoresRevisao`. |
| `m6-capitular` | Capitular de 3 e de 2 linhas: os ladrilhos logo depois do `StyleApply` e os de depois de um `repaint` são iguais (0 pixels diferem em 30 ladrilhos). O desenho está certo (a letra ocupa as 3 ou 2 linhas). | A suspeita 1 e a 2 caem no motor sozinho. O defeito, se existe, é do Quill: a integração procura. Sem `repaintAll`. |
| `m6-outros` | Tirar o cabeçalho, a primeira página diferente e a hifenização: 0 pixels diferem entre o depois e o `repaint`. | Sem `repaintAll`. |
| `m6-cursor` | Na linha 2, o cursor fica à direita da letra (x 2302 twips; a letra acaba perto de 2200). Duas esquisitices do motor: no começo do parágrafo (antes da letra), o cursor tem a altura das 3 linhas (776 twips), e a seta para baixo não sai dali (a direita anda). | O retângulo do motor está certo. As esquisitices ficam anotadas (são do LibreOffice). |
| `m3-desfazer` | A macro `Colar`, o HTML e o texto entram como **uma** ação ("Colar área de transferência"); um Undo com o `Repair` volta à lista de antes. O `getCommandValues(".uno:Undo")` dá a lista (`actions`, com `comment` traduzido e uma `dateTime` única); pedida logo atrás do colar na fila, o topo já é o colar. Uma letra depois vira o topo. | A troca confere o topo pela `dateTime` (não pelo `comment`, que é traduzido e pode ter texto da pessoa). |
| `m3-troca` | HTML → Undo → texto é igual ao texto direto; texto → Undo → HTML é igual ao HTML direto; a cópia do Quill (a `Colar`) → Undo → o texto dela é igual ao texto direto (`m3-compara.py`: iguais). | A troca é o `undo()` e o colar de novo. |

**As causas e os defeitos:**

| Item | Vermelho antes? (mensagem) | Verde depois de |
|---|---|---|
| M7 · a deleção na cor do autor | Sim: o perfil sem o `Revision/TextDisplay`; o par dos tokens com o mesmo tom (0°); na integração sem as cores, 0 pixels vermelhos | os tokens, o `PaperScheme.insert`/`delete` e o `ensureSettings` |
| M7 · o `ChangedAttribute` e a barra | Sim, o `ChangedAttribute` (o teste do perfil); a barra não é defeito (preta, vira a tinta na inversão) | o `ChangedAttribute` com a cor da inserção |
| M7 · o papel escuro | Sim (o tom igual) | o par do claro irmão no perfil; o contraste depois do `PaperInvert.apply` no teste; a integração no escuro |
| M7 · a troca de tema com o motor ligado | A sonda `m7-vivo`: o motor não relê | sem conserto possível pela configuração: vale ao religar (emenda ao D-089) |
| M7 · os ícones do painel | Sim: o ícone no `onSurfaceVariant` | o `changeKindColor` |
| M6 · 1 · os ladrilhos velhos | Não: 0 pixels diferem na sonda; a integração verde antes de qualquer mudança | a suspeita caiu; sem `repaintAll` |
| M6 · 2 · o motor desenha errado | Não: os PPMs mostram a capitular certa | a suspeita caiu |
| M6 · 3 · o cursor ao lado da letra | Não: a linha 2 a x 2302 (sonda) e à direita (integração) | a suspeita caiu; as esquisitices do LibreOffice ficam anotadas |
| M6 · os outros `patchStyles` | Não: o cabeçalho, a primeira página e a hifenização iguais depois do `repaintAll` | sem mudança |
| M3 · a escolha depois de colar | Sim: o `lastPaste` null e nenhum `WPasteOptions` | o `lastPaste`, o `repasteAs`, o `WPasteOptions`, o `CtrlTap`, a preferência |
| M3 · defeito 1 · desfazer a coisa errada | O cenário guardava (passava com o esqueleto, que nunca desfazia) | a conferência do topo pela `dateTime` e o tempo-limite; o `userKit` apaga |
| M3 · defeito 2 · a área mudou | Guardas (passavam com o esqueleto) | o `onInactive` e o `_clearTransient`; na revisão, também a Leitura (vermelho: `lastPaste` não era null) |
| M3 · defeitos 3 e 4 · sem escolha quando não há o que escolher | Guardas (passavam com o esqueleto) | o `offersPasteChoice` |
| M3 · defeito 5 · o botão dividido da faixa | Sim: sem a seta "Mais formas de colar"; depois, o nível médio transbordava 54 px | o `CommandSplitButton`, com a seta presa na largura |

**Pendências da revisão cética:**

A revisão, item por item (o revisor desconfiou de cada linha):

- **M7:**
  - pixels, não só o arquivo: conferido. Sem as cores no perfil, a integração fica vermelha (a deleção com 0 pixels vermelhos, no claro e no escuro); com elas, verde;
  - o escuro depois da inversão: conferido (o teste de tokens e o cenário escuro da integração);
  - `_removeOurItems`: conferido. O `ensureSettings` três vezes numa cópia do perfil de verdade (com o claro, o escuro e o sépia) deixa um item de cada (`Insert`, `Delete`, `ChangedAttribute`), com o último tema; e o teste das três gravações sem os comentários;
  - a troca de tema com o motor ligado: conferido. O `app.dart` não regrava o perfil, e o `main.dart` escreve o par do tema ao abrir, como diz a emenda;
  - o alto contraste com as cores dele: conferido (o teste).
- **M6:**
  - o `repaintAll`: não entrou (nenhum teste ficou vermelho), então não há o que tirar. Não há `repaintAll` por ladrilho nem por tecla;
  - a de 2 linhas: conferida (a sonda e a integração).
- **M3:**
  - toda ação apaga o `lastPaste`: conferido pelo `grep` das chamadas ao `kit` que editam, fora do `userKit`. Sobram o clique que repõe o cursor da aba reaberta, as colunas pelo zoom e o papel, que não editam. **Achado:** a Leitura não passava pelo `userKit`, e o Esc que sai dela ficaria preso na escolha escondida. Teste vermelho, conserto no `reading`, verde;
  - o Undo nunca com outro topo: conferido pelo cenário do defeito 1 (uma edição por fora: nada vai ao motor), pelo motor que não responde, e pela letra digitada (o motor não recebe Undo);
  - nada do conteúdo: conferido. O `PasteUndoable` tem só o `asPlain`, o `at` e o `undoMark` (a `dateTime`);
  - o Ctrl sozinho não abre com um atalho, uma tecla já descida ou um Ctrl+clique: conferido (`ctrl_tap_test`, o cenário Ctrl+C, e o `interrupt` no `_pointer`);
  - o nome, o anúncio e o teclado: conferidos (o cenário do anúncio, as setas e o Enter);
  - a preferência muda o Ctrl+V e não o Ctrl+Shift+V: conferido (os dois cenários);
  - os três tamanhos: conferido, em inglês (em português o grupo nunca usa o médio).
- **Gerais:** os textos nos dois `.arb`; o `tokens_test` sem cor literal; o analyze limpo; o `./test.sh` e a integração verdes; o RSS na tabela acima.

**Pendências da revisão cética:**

1. **A inserção na integração do M7 não discrimina:** a cor do primeiro autor na 24.2 é um azul perto do `changeInsert` do claro, e a contagem passa mesmo sem o conserto. A deleção discrimina. Um teste mais forte contaria a cor do autor e exigiria zero, ou mediria o tom.
2. **Dois Ctrl+V seguidos e rápidos** podem dar ao `lastPaste` a marca do primeiro colar; a troca então recusa (o topo é o segundo). O erro cai do lado seguro (nunca desfaz a coisa errada), mas a escolha não troca.
3. **O M6 não se reproduziu.** Se o Francisco ainda vir o desenho errado, falta o passo que o provoca (a fonte, o zoom, o parágrafo, o que veio antes). As esquisitices do cursor antes da letra são do LibreOffice.
4. **A integração inteira** (`./test.sh --integracao`, 01/12, com o aval do Francisco): tudo verde, menos um cenário do `blank_document_test` ("Dadas duas abas, quando fecho a de fundo e digito na da tela"), que esperava 5 palavras e achou 4. **Resolvido, a causa era de fora do app:**
   - O documento B não estava vazio: a contagem "antes" era 1 e a tinta 55, a mesma tinta de um B com "A " digitado (53); vazio, ele tem 0 palavras e tinta 13 (medido numa rodada com um print temporário). A letra grudou na primeira palavra digitada ("XTexto", como o comentário do cenário do "A " já avisa), e 1 + 4 virou 4.
   - Nada no cenário digita antes do `typeAndCheck`, e a sonda no motor (abrir A, abrir um novo, fechar A de fundo) não manda contagem nenhuma além do "0 palavra" do novo.
   - O cenário roda cerca de um minuto depois do começo do arquivo: pouco antes das 09:16, com o Francisco no notebook (desbloqueado às 09:14, tampa fechada às 09:16:01, pelo `journalctl`). A janela do teste nasce com o foco, e uma tecla de quem usava o computador caiu nela. A suspensão só esticou a rodada.
   - A correção: com `PSITO_QUILL_TESTE_SEM_FOCO=1` (o `test.sh` exporta na integração), a janela não aceita o foco (`gtk_window_set_accept_focus`, `linux/runner/my_application.cc`). Os testes mandam as teclas por dentro do Flutter e não precisam dele. Conferido pelo `xprop`: a janela do teste diz "accepts input: False", e a janela ativa continua a do usuário.
5. **O pico do RSS no bench** subiu 6,5 MB na mediana de 3. O A/B do mesmo dia mostra a variação para os dois lados (de −5,5 a +5,1 por etapa), sem código novo no caminho do bench, mas fica registrado.
6. **Não conferido à mão:** o Orca lendo o anúncio, e as cores da Revisão no app de verdade depois de reabrir com cada tema.
