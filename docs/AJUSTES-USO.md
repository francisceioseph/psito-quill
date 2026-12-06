# Os ajustes do uso (impressões de 30/11/2026)

Uma lista de impressões de uso do Quill (v0.16.1, commit `cb0460f`) conferida contra o código e, quando dava, contra o motor pelo `lok_script` (D-029). Cada item diz se ainda vale, a causa achada e o conserto proposto, na ordem de prioridade da lista original.

**Os estados:**

- **Confirmado**: a causa está no código (com a linha) ou o motor mostrou.
- **Confirmado (desenho)**: o código faz o que foi decidido, mas a decisão não serve para quem escreve.
- **A reproduzir**: o motor sozinho funciona; o defeito está na camada do app e ainda não foi visto. O primeiro passo é um teste que o mostre.
- **Falta**: o recurso não existe.



## Resumo

| # | Impressão | Estado | Causa, em uma linha |
|---|---|---|---|
| C1 | Documento em branco não mostra o texto | Resolvido (Etapa 2, D-097 e D-098) | Era um colar entre abas: a área de transferência do LOK é de cada documento |
| C2 | Salvar como `.docx` não sai `.docx` | Resolvido (Etapa 1, o commit a fazer) | O `file_selector_linux` não devolve o filtro escolhido, e o nome sugerido já vem com `.odt` |
| C3 | Copiar e colar vários parágrafos | Resolvido (Etapa 3, D-099) | Entre abas, a macro do D-098; de fora, só vinha o texto simples, e o Quill comparava o texto em vez do dono |
| C4 | A cena salta para o parágrafo anterior | Resolvido (Etapa 5, emenda ao D-079) | O `.uno:GoToEndOfPara` no fim do parágrafo (ou numa linha vazia) ia ao fim do seguinte; a cena virou a macro `NovaCena`, por parágrafos, com um Ctrl+Z só |
| C5 | O arquivo do capítulo não acompanha o nome | Resolvido (Etapa 4, D-100) | O `BookController.rename` só mudava o `title`; agora o arquivo segue o título pelo número, e a aba aberta reabre no lugar |
| A1 | Trocar de aba volta ao início | Resolvido (Etapa 4, D-100) | A vista que nasce de novo (zen, Leitura, cortiça, Arquivo, a aba reaberta) começava em zero e gravava por cima; o zoom de outra aba rolava pela âncora; a aba reaberta seguia o cursor do abrir |
| A2 | Shift+clique não estende a seleção | Resolvido (Etapa 1, o commit a fazer) | O clique vai ao motor sem o modificador |
| A3 | Capítulos `.odt` no histórico | Resolvido (Etapa 1, o commit a fazer) | `Workspace._open` põe nos recentes um capítulo que já estava numa aba |
| A4 | A busca não percorre o livro | Resolvido (Etapa 5, emenda ao D-080) | A busca única só via a tela; agora tem "No livro" (o `BookSearchRunner`), e o painel lembra o escopo |
| M1 | Ctrl+V perde a formatação | Resolvido (Etapa 3, D-099) | O `Clipboard` do Flutter só lê e escreve o texto; o plugin passou a ser o dono da área, com o HTML |
| M2 | Ctrl+Shift+V (sem formatação) | Resolvido (Etapa 3, D-099; a faixa na Etapa 6, D-101) | Nenhum comando nem atalho; na faixa, o Colar virou um botão dividido |
| M3 | As opções de colar | Resolvido (Etapa 6, D-101) | O colar não lembrava o que fez; agora lembra a forma (nunca o conteúdo) e troca pelo Ctrl+Z conferido |
| M4 | Ctrl+U não leva a seleção à busca | Resolvido (Etapa 5, emenda ao D-050) | Ninguém pedia a seleção; agora o `selectedText` e o `findSeedFrom` semeiam as duas buscas |
| M5 | A régua não reage ao Tab | Resolvido (Etapa 7, D-102) | A régua só mostrava as tabulações, e a janela do parágrafo as lia da margem como se fossem do recuo e regravava a lista inteira (perdia os pontinhos); agora o clique põe, as marcas arrastam, e o Tab no começo recua |
| M6 | Capitular de 2 ou 3 linhas | Não reproduzido (Etapa 6, nota ao D-075) | Os ladrilhos, o desenho do motor e o cursor estão certos; ficam as esquisitices do LibreOffice com o cursor antes da letra |
| M7 | Deleção com a mesma cor da adição | Resolvido (Etapa 6, emenda ao D-089) | O perfil não definia as cores da Revisão; agora são os tokens `changeInsert` e `changeDelete`, lidos ao ligar |
| B1 | Campos de texto estreitos | Resolvido (Etapa 8, D-104) | A largura era fixa dentro de cada painel, e os campos não a seguiam; agora uma moldura arrasta (240 a 480) e os campos apertados quebram de linha |
| B2 | Texto pequeno nos painéis | Resolvido (Etapa 8, D-104) | O `small` do `WLabel` servia ao apoio e aos rótulos de grupo sem distinção; agora cada texto diz o seu papel nos tokens, e as cenas e os cartões da janela dos estilos têm 14 |
| B3 | Ctrl++ não amplia a interface | Resolvido (Etapa 7, emenda ao D-067) | O `SingleActivator` exigia o Shift solto, e o GTK entrega o "+" como `add`; agora há variantes por tecla e o Ctrl+Alt++ é da interface |
| B4 | Menu de contexto da aba | Resolvido (Etapa 7, emenda ao D-054) | Não havia menu; fechar várias passa por um laço só que pergunta (`_confirmTabs`) |
| B5 | Arrastar abas | Resolvido (Etapa 7, emenda ao D-054) | A ordem só mudava ao abrir; `moveTab` não sobe o `tabRevision`, e o instantâneo volta pela aba de origem |
| B6 | Recentes na busca | Resolvido (Etapa 7, emenda ao D-050) | A busca não guardava nada; agora só o escolhido, e o "Guardar recentes" vale também para as fontes |
| C9.1 | Falta coisa no Clássico 97 | Resolvido (Etapa 9, D-106) | Os menus e as barras do Clássico montavam 177 comandos e a faixa 141, mas 10 ids só existiam na faixa e 2 controles (cor da página, tamanho da imagem) não tinham caminho; agora há comandos, moléculas comuns e o `classic_parity_test` como guarda |
| C9.2 | O texto dos menus é pequeno | Resolvido (Etapa 9, D-106) | O Material usava o `textTheme` dele (título de 24, botão de 14 no Clássico), fora dos tokens; agora o `textTheme` e o `tooltipTheme` vêm dos tokens |
| C9.3 | Sem a mãozinha | Resolvido (Etapa 9, D-106) | Os botões e itens de menu do Material não tinham o `clickCursor` (112 clicáveis sem a mão no Claro e 331 no Clássico); agora o `toThemeData` o dá |
| C9.4 | O Clássico 97 escuro | Feito (Etapa 9, D-105) | Nova variante cinza-carvão com bisel e destaque azul-marinho, dentro da janela de contraste |
| C9.5 | As famílias de tema | Feito (Etapa 9, D-105) | Família e modo (claro, escuro, sistema), com migração das preferências; o Sépia ganha o escuro quente |
| C9.6 | A componentização | Feito (Etapa 9, D-106) | `WListRow`, `WDialog` e moléculas comuns trocam código copiado em 21 diálogos e 6 painéis; o `ui_rules_test` guarda a regra |

## Críticas

### C1 · O documento em branco não mostra o texto digitado. Resolvido (Etapa 2, D-097 e D-098).

**A causa achada** não é a tela, e não é nenhuma das suspeitas abaixo. O texto era **colado** de um capítulo numa aba nova, e não digitado. O colar do Quill usa o `.uno:Paste` quando o texto veio dele mesmo, mas a área de transferência do LibreOfficeKit é de cada documento: na aba nova, nada entra, e o documento fica marcado como modificado. O primeiro conserto passava a área da aba de origem para a da tela (`pasteFrom`, D-097). Mas o `getClipboard` volta vazio depois que algum documento fecha, e no app isso acontece logo (o capítulo fecha o documento novo intocado). O conserto que fica guarda a seleção por uma macro ao copiar e a insere ao colar (`getTransferable`/`insertTransferable`, D-098), sem a área do LOK. As suspeitas e o plano original ficam abaixo, como registro.

**O que foi visto.** Pelo `lok_script` (documento novo, `private:factory/swriter`, com e sem o dicionário pré-carregado, e com uma cópia do perfil do Quill e o `PsitoQuillClaro`), o texto digitado aparece nos ladrilhos: a contagem de pixels muda depois do `type`. O motor desenha. O teste de integração (`engine_test.dart:449`) digita no documento novo, mas só confere a contagem de palavras, nunca os pixels, então o defeito passa por ele.

"Marca como modificado" quer dizer que a tecla chegou ao motor (o `ModifiedStatus` vem dele), então o que falha é o caminho do ladrilho até a tela.

**As suspeitas, da mais provável para a menos:**

1. **A troca de documento nas vagas.** O `makeActive` limpa a `TileCache` e o `announced_`, e o `PQK_EVENT_TILE` só sai quando uma vaga muda de ladrilho. Se o documento novo pega as mesmas vagas com as mesmas coordenadas que o anterior, e o Dart não limpou o `_tiles` no `DocumentOpened` (só no `DocumentClosed`), a vaga pode ficar mostrando a textura certa sem o `markFrameAvailable`, ou a errada.
2. **A aba em branco que dá lugar a outra** (`_replaceWhenOpened`, `document_controller.dart:552`): um "Novo" com outro em branco intocado na tela fecha o velho pelo `closeTab` enquanto o novo abre.
3. **O papel escuro** (D-074). As preferências usadas estão no tema escuro, e o `_syncPaper` (`app.dart:83`) só reaplica o esquema quando o estado passa para `open`. Com a inversão ligada e o `ChangeTheme` antes de o documento ter ladrilhos, o resultado pode ser tinta da cor do papel.

**O conserto:**

1. Escrever primeiro o teste que falha: no `engine_test.dart`, depois do `doc.insertText` no documento novo, conferir pelo `pqk_debug_tiles_luma` que a luminosidade mudou, em três casos: o documento novo da tela inicial, o "Novo" com outra aba aberta e o "Novo" no tema escuro.
2. Pelo caso que falhar, consertar onde o teste apontar: (1) limpar o `_tiles` do Dart e forçar o anúncio das vagas no `DocumentOpened` e no `DocumentActivated`; (2) só fechar a aba substituída depois do primeiro ladrilho do novo; (3) chamar o `setPaperScheme` e o `repaintAll` também no `DocumentActivated` e depois do primeiro ladrilho.
3. Deixar o teste de pixels na integração, para isso não voltar.

**Memória:** nada novo em uso.

### C2 · Salvar como `.docx` não grava `.docx`. Resolvido (Etapa 1, D-096).

**A causa.** O `SystemFileDialogs.pickSave` (`lib/src/files/file_dialogs.dart:165`) sugere `Sem título.odt` e só olha o filtro escolhido quando o nome volta sem extensão. Mas o `file_selector_linux` 0.9.4 **nunca** devolve o `activeFilter` (o próprio pacote diz, com um TODO: flutter/flutter#107093), e o GTK não troca a extensão do nome quando se troca o filtro. Escolher "Word (.docx)" no seletor devolve `….odt`, e o arquivo sai em ODT, com o nome do ODT. O motor grava DOCX sem problema (sondado: `save novo.docx docx` gera um "Microsoft Word 2007+").

**O conserto:**

1. **Uma janela de salvar nossa, nativa** (`pqk_pick_save` no plugin, com o `GtkFileChooserNative`). O plugin já fala GTK (o `pqk_print_pdf`). Ela liga o `notify::filter` para trocar a extensão do nome no campo quando o filtro muda, e devolve o caminho e o filtro. A porta `FileDialogs` não muda; só o adaptador.
2. Se o nome voltar com uma extensão que não bate com o filtro, vale a extensão do nome (é o que a pessoa vê). Uma extensão desconhecida ganha a do filtro.
3. **O aviso de formato:** salvar um documento como DOCX e continuar editando deixa o `path` no `.docx`. O próximo Ctrl+S grava DOCX, e coisas do ODT se perdem (as marcas do Quill, os campos). Avisar uma vez por documento, como o Word avisa.
4. **Testes:** o de widget com o `FileDialogs` falso já cobre o fluxo. O teste novo é o de unidade da escolha da extensão (o nome, o filtro e o resultado), e um passo na integração que salva `.docx` e confere o `word/document.xml`.
5. Uma decisão no `DECISOES.md` (D-096): por que a janela de salvar sai do `file_selector`.

### C3 · Copiar e colar vários parágrafos. Resolvido (Etapa 3, D-099).

**Resolvido.** Entre as abas do Quill, a macro `Colar` do D-098 já levava a formatação. De fora, o plugin agora é o dono da área do sistema, e o colar decide pelo dono: o HTML limpo (`sanitizePastedHtml`, porque o filtro HTML buscava as imagens remotas) ou o texto com as quebras normalizadas. A integração (`clipboard_test`) confere os parágrafos e o negrito pela cópia FODT. O texto abaixo é o diagnóstico original; o `.uno:Paste` e o `_lastRich` previstos foram trocados pelas macros (D-098) e pelo dono (D-099).

**A causa.** O `DocumentController.paste` (`document_controller.dart:1798`) escolhe entre dois caminhos: se o texto da área do sistema é o que o Quill copiou, manda o `.uno:Paste`; se não, manda o texto simples. Sondado no `lok_script`: copiar três parágrafos e colar **no mesmo documento** funciona, mas colar **em outro documento** pelo `.uno:Paste` não cola nada (a seleção depois vem vazia). A área de transferência do LOK é de cada documento ou vista. Copiar num capítulo e colar em outro, que é o uso normal num livro, perde tudo, e o texto que veio de fora chega sem os parágrafos formatados.

**O conserto** (junto com o M1, M2 e M3, porque é o mesmo caminho):

1. **Copiar** guarda, além do texto simples, o conteúdo rico da seleção: `getTextSelection("text/html")` (ou `text/rtf`) na mesma ida ao motor. O rico fica no Dart, num campo só (`_lastRich`), e sai quando se copia outra coisa. É uma cópia só, do tamanho da seleção: sem histórico.
2. **Colar** do Quill para o Quill manda o rico pelo `paste(mime, data)` do LOK, que funciona entre documentos. O `.uno:Paste` sai.
3. **A área do sistema** recebe o HTML e o texto. O Flutter só lê e escreve o `text/plain`, então o plugin ganha `pqk_clipboard_write(html, text)` e `pqk_clipboard_read()` pelo `GtkClipboard`, para colar com a formatação do LibreOffice, do navegador ou do Word, e para colar no LibreOffice com a formatação.
4. **Sondar antes** (D-029) quais formatos o `paste` da 24.2 aceita bem (`text/html`, `text/rtf`, `application/x-openoffice-embed-source-xml`) e o que acontece com os parágrafos no `text/plain` (o `\n` vira parágrafo?). O `lok_script` ganha um passo `paste <mime> <arquivo>`.
5. **Testes:** a integração copia três parágrafos com negrito no capítulo A, cola no B e confere pela cópia FODT que são três parágrafos e que o negrito foi junto.

**Memória:** o HTML de uma seleção grande (um capítulo inteiro) pode ter alguns MB. Fica só enquanto é a última cópia, e o `bench.sh` mede antes e depois.

### C4 · A cena salta para o parágrafo anterior. Resolvido (Etapa 5, emenda ao D-079).

**A causa de verdade** (a integração `scenes_test`, vermelha em 7 dos 8 cenários antes do conserto, e o roteiro `c4-fim-paragrafo`): o `.uno:GoToEndOfPara`, primeiro comando do `insertScene`, leva o cursor ao fim do parágrafo **seguinte** quando ele já está no fim de um parágrafo ou numa linha vazia, e a cena caía um parágrafo abaixo. Nenhuma das três suspeitas abaixo se confirmou: o `patchStyles` não mexe no cursor (`c4-estilo`), e a fila de teclas não atrapalha a macro (`c4-fila`). A cena virou a macro `NovaCena`: a linha vazia vira a cena, um Ctrl+Z só (com o `Repair`, porque o grupo de desfazer da macro não leva a vista), e nada numa tabela, nota ou cabeçalho, com aviso. O texto abaixo é o da investigação.

**O relato** (esclarecido pelo Francisco): com o cursor **numa linha vazia** ou **no fim de um parágrafo**, o botão de cena nova põe o separador no fim do parágrafo **anterior**, e não na linha em que a pessoa está ou na seguinte.

**O que foi visto.** O `insertScene` (`lib/src/document/scene_ops.dart:37`) vai ao fim do parágrafo (`.uno:GoToEndOfPara`), insere dois parágrafos, sobe (`GoUp`), escreve o `* * *` e desce. No `lok_script`, a mesma sequência faz o certo nos dois casos: no fim de um parágrafo, o separador vem na linha seguinte; numa linha vazia, ele vem uma linha abaixo, e a vazia fica em cima. O salto vem do caminho do app. As suspeitas:

1. **O `ensureSceneStyle`**: sem o estilo "Cena", o `patchStyles` grava a cópia (`exportTo`), converte e carrega com o `.uno:LoadStyles` antes de inserir. Se a cópia ou o `LoadStyles` mexem no cursor (para o começo do parágrafo, ou para o fim do anterior), os comandos seguintes partem do lugar errado. Isso explica por que acontece mais na primeira cena de um capítulo.
2. **O foco no botão:** o clique na faixa ou no fichário tira o foco da página. Se uma tecla (o Enter que criou a linha vazia) ainda está na fila de teclas do motor, ela chega **depois** dos comandos (a regra do D-079), e a cena entra antes da linha nova.
3. **O `GoUp` é visual:** com o estilo "Cena" já aplicado no parágrafo de baixo (espaço antes, centralizado), subir uma linha pode cair em outro lugar.

**O comportamento pedido:**

- **Numa linha vazia:** o separador entra **nessa linha** (ela vira a cena), e um parágrafo vazio novo vem embaixo, com o cursor nele.
- **No fim de um parágrafo:** o separador entra na **linha seguinte**, e o cursor vai para um parágrafo vazio embaixo dele.
- **No meio de um parágrafo:** como hoje, depois do parágrafo (o parágrafo não se divide).

**O conserto:**

1. Reproduzir primeiro: um teste de integração com os três casos, com o estilo "Cena" já no documento e sem ele, conferindo pela cópia o texto antes e depois do separador.
2. Guardar o lugar antes do `ensureSceneStyle`, com um marcador (`.uno:InsertBookmark`, como o `markAndCopy` já faz), voltar a ele depois (`.uno:JumpToMark` ou a busca), e tirá-lo. Assim, o que a cópia ou o `LoadStyles` fizerem com o cursor não importa.
3. Saber se o parágrafo do cursor está vazio sem perguntar ao motor de novo: o Quill já recebe o parágrafo do cursor (o callback do acessível), ou faz `.uno:SelectText` no parágrafo e lê o `getTextSelection`. Vazio: escreve o `* * *` nele e insere um parágrafo depois. Senão: o caminho de hoje.
4. Trocar o `GoUp`/`GoDown` pelos movimentos de parágrafo (`.uno:GoToStartOfPara` depois de um `InsertPara`), que não dependem das linhas na tela.
5. Antes dos comandos, esperar a fila de teclas do motor esvaziar (um `uno` sem efeito com resposta, ou o `UNO_COMMAND_RESULT`), para nenhum Enter chegar depois.
6. Registrar no D-079 (uma emenda): a linha vazia vira a cena.

### C5 · O arquivo do capítulo não acompanha o nome. Resolvido (Etapa 4, D-100).

**Resolvido (Etapa 4, D-100).** O arquivo segue o título pelo número (`chapter_files.dart`): `007-capitulo-novo.odt` vira `007-o-poco.odt`. Fechado, muda na hora; aberto e sem alterações, a aba fecha no motor e reabre no lugar (`reloadTab`); modificado, o Quill pergunta "Salvar e renomear o arquivo?", e "Agora não" deixa o arquivo para quando a aba fechar (o arquivo diferente do título é a marca; nada vai no `livro.json`). Ao abrir um livro, os fechados são acertados, e um arquivo que sumiu é achado pelo número. A aba mostra o título do capítulo. Da mesma classe, consertados: apagar um capítulo aberto (o arquivo ia para a lixeira com o LibreOffice nele), restaurar um instantâneo (a aba ia para o fim), a queda no meio do renomear e a cópia de recuperação. O texto abaixo é o da investigação.

**A causa.** O `BookController.rename` (`lib/src/book/book_controller.dart:328`) só troca o `title` e grava o `livro.json`. O arquivo nasce com o nome do título (`newChapterFile`: `capitulos/007-o-poco.odt`) e fica com ele para sempre. Quem abre a pasta encontra nomes que não batem com o livro.

**O conserto:**

1. Renomear o arquivo junto: o mesmo número (`007-`) e o título novo pela mesma regra do `newChapterFile`, sem colidir com outro arquivo.
2. **Capítulo fechado:** um `File.rename` e o `node.file` novo, numa troca atômica: grava o `livro.json` novo, e se o `rename` falhar, volta.
3. **Capítulo aberto numa aba:** o LibreOffice guarda o caminho e a trava `.~lock`. O caminho seguro é salvar, se houver alterações (ou perguntar), fechar no motor, renomear, apagar a trava velha (a nossa, pelo `LockInspector`) e reabrir na mesma aba, com a rolagem e o cursor de volta (o mesmo que o A1 precisa). **Decidido:** com alterações, o Quill **pergunta** se salva. Se sim, salva, renomeia e reabre. Se não, o título muda e o arquivo fica com o nome velho até a aba fechar: o `livro.json` marca o rename pendente, e o `closeTab` o faz.
4. **O que aponta para o arquivo:** a cópia de recuperação (`RecoveryStore`, pelo caminho), os recentes, o `metas.json` e os instantâneos (pelo id, então não mudam; conferir). As ligações `[[Nome]]` das notas vão pelo título, e o título já muda hoje.
5. **Testes:** unidade do nome novo (a colisão, os acentos, o número), e integração do renomear com a aba aberta e modificada.
6. Uma decisão (D-097): o arquivo segue o título, e o que acontece com a aba aberta.

## Altas

### A1 · Trocar de aba volta ao início. Resolvido (Etapa 4, D-100).

**Resolvido (Etapa 4, D-100), com outras causas.** A sonda `a1-ativar` mostrou que a 24.2 não manda cursor depois do `activate`: a causa 1 abaixo não acontece numa aba carregada. As de verdade, cada uma com um teste vermelho antes: (a) a vista que nasce de novo (o zen, a Leitura, a cortiça, o painel Arquivo e a aba que o limite reabriu) começava em zero e gravava zero por cima da rolagem guardada, e no zen e na Leitura ainda rolava até o cursor que já estava lá; (b) com zooms diferentes, a âncora do zoom rolava por cima da rolagem restaurada; (c) a aba reaberta seguia o cursor que o motor manda ao abrir. Agora a vista nasce na rolagem e no cursor do controlador, a troca de aba ganha da âncora, e a aba reaberta fica com o cursor quieto até a primeira ação da pessoa, com o cursor de volta por um clique. O texto abaixo é o da investigação.

**A causa.** A rolagem é guardada (`DocTab.scroll`, `_stash`) e restaurada (`DocumentView._restoreTabScroll`). Duas coisas desfazem isso:

1. Depois do `kit.activate`, o motor manda o cursor da vista de novo. O `_onDoc` vê o cursor mudar e chama o `_revealCaret` (`document_view.dart:356`), que leva a tela até o cursor. Quem rolou para ler, sem clicar, tem o cursor no começo: a tela volta ao início.
2. Com mais de 8 abas (`maxLoadedTabs`, `document_controller.dart:322`), as de fundo sem alterações fecham no motor e reabrem ao voltar (`kit.open`). O documento reaberto põe o cursor no começo, e o mesmo `_revealCaret` leva a tela até lá.

**O conserto:**

1. Depois de uma troca de aba, o primeiro cursor que chega (até o `DocumentActivated` e mais um quadro) atualiza o `_lastCursor` sem rolar a tela.
2. A aba guarda o cursor em twips. Ao reabrir uma aba descarregada, depois do `DocumentOpened`, o cursor volta por um clique sem som no lugar guardado (como o `goToHit` faz) e só então se restaura a rolagem.
3. **Testes:** de widget, com o kit falso mandando um cursor no topo logo depois do `DocumentActivated`, conferindo que a rolagem não mexe. Na integração, nove abas com a primeira rolada, conferindo que a rolagem volta.

### A2 · Shift+clique não estende a seleção. Resolvido (Etapa 1, emenda ao D-076).

**A causa.** O `_onPointer` (`lib/src/ui/organisms/document_view.dart:796`) chama o `postMouse` sem o `modifier`. O LOK aceita os modificadores do VCL no clique (`KEY_SHIFT` = 4096, `KEY_MOD1` = 8192; o `lok_script` já documenta o 8192), e o Writer estende a seleção com o Shift.

**O conserto:**

1. Mandar o modificador no `down`, no `move` e no `up`: Shift (4096), Ctrl (8192) e Alt (16384), lidos do `HardwareKeyboard`. Ficam em constantes no `vcl_keys.dart`.
2. Rever o Ctrl+clique do link (D-076): hoje ele manda um clique simples de propósito, e isso continua.
3. Sondar com o `lok_script` (`click x y 1 1 4096`) que o Shift estende e que o cursor e a seleção chegam pelos callbacks de sempre.
4. **Teste:** de widget, com o kit falso guardando o modificador do `postMouse`.

### A3 · Os capítulos do livro aparecem como `.odt` avulsos no histórico. Resolvido (Etapa 1, emenda ao D-071).

**A causa.** O `_open` já não põe um capítulo nos recentes quando ele abre (`_pendingRecent`, `workspace.dart:647`). Mas quando o capítulo **já está aberto numa aba**, ele só ganha a tela e entra nos recentes sem o filtro (`workspace.dart:641`). Abrir pelo fichário um capítulo que já estava aberto basta. Outros caminhos: o `saveAs` de um capítulo (`workspace.dart:678`) e um capítulo aberto pelo "Abrir" com o livro fechado.

**O conserto:**

1. Uma regra só, no `RecentFiles.add` ou num `Workspace._addRecent`: um caminho dentro de `<livro>.psitobook/capitulos/` não entra. Se o livro não está nos recentes, quem entra é o livro.
2. Ao carregar os recentes, tirar os que já estão lá por essa regra (uma limpeza de uma vez, sem migração).
3. **Teste:** de unidade no `workspace_test`, com os três caminhos.

### A4 · A busca não percorre o livro. Resolvido (Etapa 5, emenda ao D-080).

**Feito:** a busca única tem "Neste capítulo" e "No livro" (5 por capítulo, "Mais N em …"), sem ler o capítulo da tela duas vezes. Uma busca no livro de cada vez é o `BookSearchRunner`, usado pelo painel e pela busca única. O teto é de 500 trechos no livro todo, o painel lembra o "No livro" (começa ligado), o "Com opções" leva o escopo e o erro aparece como erro. A proposta abaixo falava em 50 por capítulo e em "mostrar mais"; ficaram os 30 do D-080 no painel, e a lista inteira está no "Com opções".

**A causa.** A busca no livro existe (D-080), mas só no painel Localizar, pelo "No livro", que começa desligado e volta desligado (`find_panel.dart:79` e `124`). A busca única (Ctrl+L, D-050), que é a que se usa, só procura no documento da tela.

**O conserto:**

1. Com um livro aberto, a busca única procura no livro: primeiro os resultados do capítulo da tela (na hora), depois os dos outros capítulos (pelo isolate do D-080), agrupados por capítulo. Escolher um resultado abre o capítulo e vai a ele (`goToHitWhenOpen`).
2. No painel Localizar, o "No livro" começa ligado quando há livro, e a escolha fica nas preferências.
3. A regra do D-080 continua: uma busca no livro de cada vez, e a seguinte espera (com a digitação, a anterior é cancelada).
4. **Memória:** os resultados ficam limitados (por exemplo, 50 por capítulo e 500 no total), com "mostrar mais".
5. **Testes:** de widget da busca única com o livro falso, e na integração, com um termo que só existe no terceiro capítulo.

## Médias

### M1 · Ctrl+V perde a formatação. Resolvido (Etapa 3, D-099).

**Resolvido** com o C3: o HTML de fora entra com a formatação, e o que o Quill copia vai à área em `text/html` e em texto.

É a mesma causa do C3: o que vem de fora entra só como `text/plain` (o `Clipboard` do Flutter só lê texto), e o que vem de outra aba do Quill cola vazio. **O conserto é o do C3.** Colar com formatação passa a ser o normal, como no Word e no LibreOffice.

### M2 · Ctrl+Shift+V não cola só o texto. Resolvido (Etapa 3, D-099; a faixa na Etapa 6, D-101).

**A faixa (Etapa 6):** o Colar virou um botão dividido nos três tamanhos; a seta abre o Colar e o Colar sem formatação.

**Resolvido:** o comando `editar.colarSemFormatacao`, no Ctrl+Shift+V, no menu Editar e no menu de contexto. **Na faixa ainda não:** o menu do botão Colar pede um botão dividido, que é o mesmo do M3 (Etapa 6).

Não há comando. **O conserto:** um comando `editar.colarSemFormatacao` (Ctrl+Shift+V nos dois jogos de atalhos), que manda o texto simples pelo `paste("text/plain;charset=utf-8")`. O texto entra com o estilo do parágrafo do cursor. Ele entra na faixa, no menu do botão Colar e no menu de contexto, com os textos nos `.arb`.

### M3 · As opções de colar. Resolvido (Etapa 6, D-101).

**Resolvido:** depois de um colar com as duas formas, a escolha aparece ao lado do cursor (o Ctrl sozinho abre, o Esc tira, o leitor de tela anuncia). "Só o texto" desfaz pelo Ctrl+Z do motor, só se o topo do desfazer ainda é o colar (a `dateTime` da sonda `m3-desfazer`), e cola de novo, lendo a área. Some na primeira ação da pessoa, ao trocar de aba e ao perder o foco da janela. A preferência "Colar com a formatação" troca o padrão.

**O conserto**, depois do C3:

1. Depois de colar algo com formatação, um botão pequeno perto do cursor (como o do Word) com "Manter a formatação" e "Só o texto". Ele some ao digitar, ao clicar fora ou com o Esc, e o teclado chega nele (Ctrl, como no Word, ou um atalho próprio). O leitor de tela anuncia.
2. "Só o texto" é desfazer e colar o texto simples, numa sequência: o Ctrl+Z do motor desfaz o colar, e o `paste` do texto entra.
3. **Decidido:** o padrão é manter a formatação. Uma preferência permite trocar para "só o texto" (para quem cola de navegadores o tempo todo).
4. Sem estado guardado além do último colar.

### M4 · Ctrl+U não leva a seleção para a busca. Resolvido (Etapa 5, emenda ao D-050).

**Feito:** como proposto abaixo, também com o painel já aberto (o Ctrl+U com outra seleção troca o campo) e no "Com opções" com o painel aberto, que antes perdia o texto.

**A causa.** No jogo pt-BR, o Ctrl+U é o Substituir (`commands_view.dart:151`), como no Word em português, e o `openFind` (`editor_page.dart:864`) não semeia o campo com a seleção. A busca única (Ctrl+L) também não.

**O conserto:** ao abrir o Localizar, o Substituir ou a busca única com uma seleção de uma linha só (até 200 caracteres, sem quebra de parágrafo), o campo vem com ela, selecionado. A seleção vem do `requestTextSelection` (assíncrono): o painel abre na hora e o texto entra quando chega, se a pessoa ainda não digitou. **Teste:** de widget, com o kit falso respondendo a seleção.

### M5 · A régua não reage ao Tab. Confirmado em parte.

**Resolvido (Etapa 7, D-102).** As causas de verdade: a janela do parágrafo lia as tabulações da régua (da margem) como se fossem do recuo e devolvia a lista inteira, perdendo os pontinhos; vários parágrafos recebiam a lista do primeiro; o Tab no começo do parágrafo inseria o caractere. Agora: o clique na régua, as marcas, o botão do tipo e as macros por diferença; o Tab, o Shift+Tab e o Backspace no começo do parágrafo vão pela macro do recuo.

**O que existe.** A régua desenha as tabulações do parágrafo (`ruler.dart:586`), inclusive as padrão (o tracinho do tipo 4), e arrasta os recuos. **O que falta:**

1. **Clicar na régua para pôr uma tabulação**, e arrastar uma para fora para tirar, como no Word e no LibreOffice. Pela macro `Tabulacoes` do D-091, que já existe.
2. **O Tab no começo do parágrafo vira recuo** (o "Tab e Backspace definem os recuos" do Word): o Tab no começo de um parágrafo com texto aumenta o recuo da primeira linha, e a régua mostra. É uma opção da autocorreção do Word, não do LibreOffice, então seria do Quill, com uma preferência.

**Decidido: as duas.** O Tab que vira recuo tem uma preferência (ligada por padrão), e o Backspace no começo do parágrafo recuado desfaz o recuo, como no Word. O Tab no meio do texto continua inserindo uma tabulação.

### M6 · A capitular de 2 ou 3 linhas desenha errado. Não reproduzido (Etapa 6).

**Não reproduzido.** As sondas (`m6-capitular`, `m6-outros`, `m6-cursor`) e a integração mostram os ladrilhos iguais aos de depois de um `repaintAll`, a capitular desenhada certa pelo motor e o cursor da linha 2 à direita da letra. As três suspeitas caíram, e nenhum `repaintAll` entrou. Ficam duas esquisitices do LibreOffice: com o cursor antes da letra grande, ele tem a altura das linhas da capitular, e a seta para baixo não sai dali. **Se o Francisco ainda vir o defeito, falta o passo que o provoca** (a fonte, o parágrafo, o zoom, o que foi feito antes).

**O que existe.** A capitular vai pela cópia (D-075): um estilo filho com o `style:drop-cap`, carregado pelo `.uno:LoadStyles` e aplicado pelo `StyleApply` (`page_format.dart:140`).

**Da Etapa 5 (C4):** o `patchStyles` não tira o cursor do lugar (o roteiro `c4-estilo`), então a capitular cai no parágrafo certo, e essa causa sai da lista. Ficam as abaixo.

**A suspeita.** Como o `ChangeTheme` na 24.2, o `LoadStyles` pode não invalidar os ladrilhos das linhas que a capitular ocupa. A primeira linha se redesenha (o `StyleApply` mexe nela), e a segunda e a terceira ficam velhas. Outra suspeita: o cursor e a seleção do Flutter, que não sabem da letra grande.

**O conserto:**

1. Reproduzir no `lok_probe` com os PPMs (sem captura de tela): aplicar a capitular de 3 linhas num parágrafo longo e comparar os ladrilhos antes e depois de um `repaintAll`.
2. Se for a invalidação: um `repaintAll` depois do `StyleApply` da capitular (é o que o papel faz).
3. Se for o motor desenhando errado: testar o `style:drop-cap` com o `style:distance` e o `style:length` explícitos.

### M7 · A deleção com a mesma cor da adição. Resolvido (Etapa 6, emenda ao D-089).

**Resolvido:** o perfil escreve o `Revision/TextDisplay` com os tokens do tema (a inserção azul e sublinhada, a deleção vermelha e riscada; o negrito marcado na cor da inserção), e os ícones do painel usam as mesmas cores. O motor só lê ao ligar (a sonda `m7-vivo`): trocar de tema muda as cores na próxima vez.

**A causa.** O `LoProfile` não escreve nada em `org.openoffice.Office.Writer/Revision`, e o LibreOffice usa a cor do autor para as duas coisas: a inserção sublinhada e a deleção riscada.

**O conserto:**

1. No `registrymodifications.xcu` do perfil: `Revision/TextDisplay/Insert` com o sublinhado e o azul, e `Revision/TextDisplay/Delete` com o riscado e o vermelho. As cores saem dos tokens (`changeInsert` e `changeDelete`, um par novo em cada tema), não literais.
2. Sondar se a 24.2 lê a mudança ao ligar ou só num documento aberto depois (como o autor do D-088).
3. **O papel escuro:** a inversão do D-074 mantém o tom, então o vermelho continua vermelho. Conferir pelo `color` do `lok_script` com o `invert` ligado.
4. Os cartões do painel de alterações (`changes_panel.dart`) usam as mesmas cores.

## Baixas

### B1 e B2 · Os campos estreitos e os painéis com texto pequeno. Confirmado (desenho).

**Resolvido (Etapa 8, D-104; o inventário no `AJUSTES-ETAPA8.md`).** As causas de verdade: a largura era um número dentro de cada painel; quatro lugares não aguentavam a largura que tinham (os apelidos da nota, os recuos do Formatar, as Preferências e a página a 150 % e a 200 %), e um quinto apareceu no inventário (as Informações dos bastidores a 200 %). No texto, nenhum dos 96 `small` era o texto principal do painel: 65 eram apoio e 31, rótulos de grupo sem peso próprio. O texto abaixo é o diagnóstico original.

**O que existe.** Larguras fixas: o Localizar com 320, a Estrutura e os Estilos com 280, o Inspetor com 300. O texto dos painéis usa o `bodySmall` (13) e o `caption` (12).

**O conserto:**

1. **A largura dos painéis laterais arrasta** (uma alça na borda, com o teclado também), entre 240 e 480, e a largura fica nas preferências por painel.
2. **O texto principal dos painéis passa para o `body` (14)**; o `caption` fica para o que é de apoio (as datas, as contagens).
3. **Os campos** usam a largura do painel (`Expanded`), não uma fixa.
4. **As abas nos painéis:** onde um painel junta duas coisas (as notas e as ligações; os comentários e as alterações), abas no topo em vez de seções empilhadas. A avaliação é painel a painel; não é uma regra para todos. **Na Etapa 8:** só a nota aberta ganhou abas; os comentários e as alterações já eram painéis separados (D-089), e o fichário continua empilhado.
5. Os tamanhos ficam nos tokens. O `tokens_test` confere.

### B3 · Ctrl++ não amplia a interface. Confirmado.

**Resolvido (Etapa 7, emenda ao D-067).** A causa de verdade: o `SingleActivator` exige o Shift solto e o GTK entrega o "+" do ABNT2 como `add` com o Shift; o `Command.shortcuts` não tinha como dizer "a mesma tecla em outro teclado". Agora `variantsOf` (o `+`, o `-`, o `0` e o teclado numérico), e o Ctrl+Alt++ e o Ctrl+Alt+− mudam a interface de 10 em 10 %.

**A causa.** O zoom é `Ctrl+=` sem Shift (`commands_document.dart:667`). No ABNT2 o `+` é Shift+=, e o `SingleActivator` exige o Shift solto, então o Ctrl++ não faz nada. O `+` do teclado numérico também não. E ele amplia a página, não a interface: a interface só muda pelas Preferências (`Settings.uiScale`, D-067).

**O conserto:**

1. Aceitar o Ctrl+Shift+=, o `numpadAdd` e o `numpadSubtract` nos atalhos de zoom.
2. **A interface:** comandos "Aumentar a interface", "Diminuir a interface" e "Interface no tamanho normal", em passos de 10 % entre 80 % e 200 %, pelo `UiZoom`. **Decidido:** o Ctrl++ e o Ctrl+− continuam na página (como no Word), e o Ctrl+Alt++, o Ctrl+Alt+− e o Ctrl+Alt+0 são da interface. O tamanho escolhido fica no `Settings.uiScale`.
3. **O eMAG como referência:** o contraste de 4,5:1 (o `tokens_test` pode conferir os pares de texto e fundo de cada tema), alvos de 24 px no mínimo (o "Botões maiores" já dá 44) e nada que dependa só da cor. É uma lista de conferência no `ARCHITECTURE.md`, não uma regra que trave o desenho.

### B4 · O menu de contexto da aba. Falta.

**Resolvido (Etapa 7, emenda ao D-054).** O menu, o `_confirmTabs` (um laço só), os fechados (10, só na memória) e o `copyText` na área do sistema.

**O conserto:** o clique direito na aba (e o Shift+F10 ou a tecla Menu com o foco nela) abre: "Fechar", "Fechar as outras", "Fechar as da direita", "Fechar todas", "Reabrir a aba fechada" (Ctrl+Shift+T; uma lista dos últimos 10 caminhos, sem guardar mais nada), "Copiar o caminho" e "Mostrar na pasta" (o `open_folder.dart`). Fechar várias pergunta pelas alterações uma a uma, como o `requestExit`.

### B5 · Arrastar as abas. Falta.

**Resolvido (Etapa 7, emenda ao D-054).** Arrastar e mover pelo teclado, **sem** o `tabRevision++` que esta sugestão dizia: ele diz à vista que a aba da tela mudou.

**O conserto:** arrastar para reordenar (`ReorderableListView` horizontal ou `Draggable` com `DragTarget`), e Ctrl+Shift+PgUp e PgDown para mover pelo teclado. Só muda a ordem em `doc.tabs` (com `tabRevision++`). O motor não sabe da ordem.

### B6 · Os recentes na busca. Falta.

**Resolvido (Etapa 7, emenda ao D-050).** Só o escolhido entra; com o "Guardar recentes" desligado, nada vai ao disco (as fontes também).

**O conserto:** a busca única mostra, com o campo vazio, as últimas 8 buscas e os últimos 8 comandos, com as setas e o Enter. Ficam nas preferências (só no computador, pela regra da privacidade), e a preferência "Guardar recentes" que já existe (`guardarRecentes`) também vale para eles. Um item "Limpar".

## A ordem

Cada etapa é um commit (`fix:` ou `feat:`), com o `./test.sh`, o `flutter analyze` e, quando mexe em memória, o `tool/bench.sh` (mediana de 3).

| Etapa | Itens | Por quê nessa ordem |
|---|---|---|
| 1 | C2, A3, A2 | Causa clara, conserto pequeno, risco de perder trabalho (C2) |
| 2 | C1 | Primeiro o teste de pixels; o conserto depende dele |
| 3 | C3, M1, M2 | O mesmo caminho do colar; sondar os formatos antes |
| 4 | A1, C5 | O C5 reabre a aba com a rolagem e o cursor, que é o A1 |
| 5 | C4, A4, M4 | As cenas e a busca |
| 6 | M7, M6, M3 | A Revisão, a capitular e as opções de colar |
| 7 | B3, B4, B5, B6, M5 | Atalhos, abas e régua |
| 8 | B1, B2 | A revisão dos painéis, de uma vez, com o desenho |

## As decisões a registrar

- **D-096:** a janela de salvar do plugin (C2).
- **D-100:** o arquivo do capítulo segue o título (C5) e a aba volta onde estava (A1). O D-097 foi usado na Etapa 2.
- **D-099:** o colar pela área do sistema com o HTML, e o Ctrl+Shift+V (C3, M1, M2). O D-098 foi usado na Etapa 2 (o colar pela macro); o M3 terá a sua.
- Emendas: D-079 (a cena no cursor), D-080 (a busca única no livro), D-067 (o atalho do zoom da interface).

## As respostas (30/11/2026)

1. **M5:** as duas. Clicar na régua põe uma tabulação, e o Tab no começo do parágrafo vira recuo.
2. **B3:** o Ctrl++ é da página, funcionando no ABNT2 e no teclado numérico; o Ctrl+Alt++ é da interface.
3. **C4:** o parágrafo não se divide. Numa linha vazia, a cena entra nela; no fim de um parágrafo, na linha seguinte. O salto para o parágrafo anterior é um defeito a reproduzir.
4. **C5:** com o capítulo aberto e modificado, o Quill pergunta se salva.
5. **M3:** o padrão ao colar é manter a formatação.
