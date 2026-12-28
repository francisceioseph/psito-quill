# O Quill de bolso: o plano

Rascunho de 22/12/2026, sobre o `origin/main` na 0.30.0. As seis etapas estão construídas: B1 (D-127), B2 (D-128), B3 (D-129), B4 (D-132), B5 (D-133) e B6 (D-134). A B2 e a B3 já rodaram num telefone de verdade; a B4, a B5 e a B6, só no emulador, e falta medir a bateria. Das sondas da B0, as três primeiras passaram, e a quarta, pela metade. Depois delas vieram o desfazer e o leitor de QR (D-135), as fontes e os estilos do livro (D-136), a sincronização em segundos (D-137) a pontuação (D-138) e a página única (D-139, a primeira etapa do `BOLSO-UX.md`). A ideia original está no fim da seção 10 do `PLANO.md` ("Depois"); este documento a detalha e propõe três mudanças nela (seção 2).

## 1. O que é

Um app de telefone para quem escreve um livro no Quill e está longe do computador. O computador é a casa do livro; o telefone leva uma cópia, e os dois se acertam quando estão na mesma rede. Sem servidor, sem conta, sem nuvem.

**Serve para:** reler, mexer nas batidas e nas sinopses, anotar uma ideia, escrever um rascunho e, por último, corrigir e escrever nos capítulos.

**Fica de fora:** o LibreOfficeKit no telefone, compilar, formatar página, comentários e controle de alterações (só leitura), e várias pessoas no mesmo livro.

## 2. O que muda em relação à ideia de 12/12

| Antes | Proposta | Por quê |
|---|---|---|
| Os dois lados comparam e juntam | **Só o computador junta.** O telefone manda o que mudou e a base de onde partiu, e recebe o resultado | Um lugar só com a regra de juntar: não há como os dois chegarem a resultados diferentes. O computador não guarda bases, porque elas vêm do telefone |
| O primeiro passo é o Quill aceitar que o livro mude por fora | **Sai do caminho.** Continua útil para o Syncthing, mas não é pré-requisito | Quem aplica as mudanças é o próprio Quill, pelo `BookController`. O `livro.json` nunca muda por fora |
| Um capítulo com algo que o telefone não entende abre só para leitura | **Trava só o parágrafo** que tem a nota, o campo, a imagem ou o comentário | Uma nota de rodapé não deve impedir de corrigir o resto do capítulo |

## 3. O que o código de hoje já dá, e o que atrapalha

**Já serve:**
- `book.dart`, `goals.dart`, `odt_zip.dart` e `fodt_writer.dart` não dependem do Flutter nem do motor.
- O `fodt_writer.dart` já transforma texto simples em FODT, e o motor o converte. É o caminho de um rascunho vindo do telefone.
- O `BookReplacer` (D-120) já é a Unidade de Trabalho de que a sincronização precisa: instantâneo, mudança num arquivo ao lado, conferência e `rename`, com as abas fechadas e reabertas pelo `reloadTab`.
- O `pqk_convert_with` roda um comando num documento oculto antes de gravar.
- As pastas `versoes/` e `rascunhos/` já recebem o que sobrar de um conflito.

**Atrapalha:**
1. **O leitor do livro puxa o motor junto** (resolvido na B1)**.** O `book_io.dart` importa `comments.dart`, que importa o `quill_kit.dart` (e até o `beats.dart` importa o `book_io.dart`, só por uma tabela de acentos); o `fodt.dart` chega ao `quill_macros.dart` por `references.dart` e `paragraph_format.dart`. É preciso separar a leitura do ODF dos comandos do motor.
2. **As batidas não têm id** (resolvido na B1) (`Beat` é só `texto` e `feita`). Sem id, renomear uma batida num lado e marcá-la no outro parece apagar uma e criar outra. Pede um id por batida, e o `livro.json` na versão 3. Um Quill mais velho que abra esse livro perde os ids ao gravar.
3. **Há campos que são desta máquina ou se recalculam:** `palavras`, `palavrasEm` (a data do arquivo), `cenas`, `comentarios`. Ficam fora da comparação.
4. **O arquivo do capítulo muda de nome com o título** (D-100). A sincronização usa sempre o id do nó, nunca o caminho.
5. **Os nomes dos estilos automáticos do ODT (`P1`, `T3`) não são identidade.** Dois parágrafos iguais podem ter nomes diferentes. A comparação resolve o estilo: o nome do estilo do livro, negrito e itálico.
6. **O semantic-release versiona o repositório inteiro.** Um `feat:` do telefone lançaria uma versão do desktop.

## 4. O desenho

### 4.1 As partes

```
packages/psito_quill_book/    Dart puro: o livro, a leitura do ODF, a comparação, a junção
packages/psito_quill_sync/    Dart puro: as mensagens, o pareamento, o canal
apps/bolso/                   o app Android (Flutter)
lib/src/sync/                 o lado do computador: o serviço, a identidade, o anúncio; aplicar, na B4
```

O `psito_quill_book` saiu de `lib/src/book/` e de parte de `lib/src/document/`, sem mudar comportamento (D-127). A comparação e a junção entram nele na B4. Os temas (`lib/src/ui/tokens/`) são reaproveitados depois; hoje um deles importa o `lo_profile.dart`.

### 4.2 A cópia no telefone

- A pasta particular do app guarda o `livro.json` e os ODTs como vieram. **Essa é a base, e ela não muda até a próxima sincronização.**
- O que a pessoa faz fica ao lado, num diário de pendências (`pendentes.json`), gravado de forma atômica. A tela mostra a base com as pendências por cima.
- **O telefone nunca escreve ODT.** A regra da casa continua valendo.
- O backup automático do Android fica desligado (`allowBackup=false` e as regras de extração): sem isso, o livro poderia ir para a conta Google. O teclado recebe o pedido de não aprender com o texto, mas obedecer é com ele.

### 4.3 Uma sincronização

1. O telefone manda um pacote numerado: as pendências e, para cada capítulo mexido, os parágrafos da base e os de agora.
2. O computador espera uma pausa da digitação e o fim do `busy`, e compara **base, telefone e computador**.
3. Aplica por uma Unidade de Trabalho, com um instantâneo antes de cada capítulo.
4. Responde com o que foi aplicado, o que virou conflito e os arquivos novos.
5. Só com essa resposta o telefone apaga as pendências e troca a base.

O computador guarda os números dos pacotes já aplicados: se a conexão cair antes da resposta, reenviar não aplica duas vezes. O que se escreve no telefone durante a troca fica para o pacote seguinte.

### 4.4 As regras de junção

| Caso | Resultado |
|---|---|
| Só um lado mudou | Vale esse lado |
| Os dois mudaram parágrafos diferentes | Valem os dois |
| Os dois mudaram o mesmo parágrafo | Fica o do computador; a versão do telefone vira um instantâneo "Do telefone", com um aviso |
| Os dois mudaram a mesma sinopse ou batida | Fica a do computador; o aviso mostra a outra, para copiar |
| O computador apagou um capítulo mexido no telefone | O texto do telefone vira um rascunho |
| O telefone criou um rascunho | Sempre entra: um arquivo novo não conflita |

A regra de fundo: **nenhum texto escrito some em silêncio.**

### 4.5 Aplicar num capítulo

Uma macro nova troca só os parágrafos mudados, num documento oculto, pelo caminho do `pqk_convert_with`. Se o capítulo está aberto e sem alterações, a aba recarrega no lugar. Se tem alterações, ele é salvo antes, como no "Substituir no livro". O Ctrl+Z não alcança a mudança; a volta é o instantâneo. Aplicar no documento vivo, sem recarregar, fica para depois, se fizer falta.

### 4.6 O pareamento e o canal

- **O QR** aparece só quando pedido, vale 2 minutos e serve uma vez. Leva a identidade do computador, o endereço e o segredo.
- **Ler o QR** pela câmera do sistema, que abre o Quill por um link `psitoquill:`. Evita a permissão da câmera e uma biblioteca de leitura. Outro app pode registrar o mesmo link, então o computador mostra o nome do telefone e pede para confirmar.
- **O canal** é o TLS 1.3 que já vem no Dart (a sonda 3): o telefone só aceita o certificado cuja impressão digital veio no QR, e prova quem é com uma chave própria, criada no pareamento. Nenhum protocolo de cifra é escrito por nós.
- **Achar o computador:** o último endereço que funcionou e, se falhar, o mDNS.
- **A regra "sem rede" muda** e pede uma decisão nova: só rede local, só aparelhos pareados, desligado por padrão. Desligado, nenhuma porta é aberta. O registro de diagnóstico (D-118) continua sem nomes, endereços e textos.

## 5. As etapas

Cada uma termina em algo que funciona sozinho.

| Etapa | Entrega | Pronta quando |
|---|---|---|
| **B0. As sondas** | As respostas da seção 6 | Cada sonda tem um resultado escrito e um caminho escolhido |
| **B1. O pacote do livro** (feita, D-127) | `psito_quill_book`, em Dart puro, e o id das batidas | O desktop passa em todos os testes, e a memória não cresce |
| **B2. Ler no telefone** (construída, D-128; falta um telefone de verdade) | O app abre uma cópia do livro trazida à mão: a árvore, a leitura, as notas, a sinopse e as batidas | Dá para reler um livro de 42 capítulos sem engasgar |
| **B3. Parear e receber** (construída, D-129; falta um telefone de verdade) | O QR, o canal e a sincronização só de ida, do computador para o telefone | O livro chega sozinho, e um aparelho não pareado é recusado |
| **B4. Planejar e anotar** | Batidas, sinopses, status e rascunhos novos voltam para o computador | A tabela 4.4 passa em teste, e cortar a conexão em qualquer ponto não perde nem duplica nada |
| **B5. Escrever nos capítulos** | O editor por parágrafos, com itálico, negrito e os estilos do livro | Um capítulo real vai e volta sem mudar os parágrafos não tocados |
| **B6. No fundo** | A sincronização periódica no Android e o acabamento | Bateria e memória medidas |

**A B4 já é o app útil.** Se a B5 se mostrar cara demais, dá para parar ali: escrever fora de casa continua possível, como rascunho que se promove a capítulo.

## 6. As sondas da B0

1. **A macro no documento oculto: passou** (22/12/2026, LibreOffice 24.2.7, `tools/roteiros/b0-paragrafos.py`).
   - Trocar, pôr e apagar parágrafos funciona, com itálico, negrito, acentos e emoji. O `ThisComponent` é o documento oculto, mesmo com outro aberto, e o outro fica igual.
   - As mudanças vão num arquivo ao lado, só com letras ASCII (os textos em hexadecimal), e a macro recebe só o caminho. O tamanho do capítulo não importa.
   - Vinte parágrafos trocados num capítulo de 30 páginas (328 parágrafos): uns 0,15 s de macro.
   - **O `pqk_convert_with` precisa de dois acertos antes de servir a uma macro.** O motor responde com o nome escapado (`macro:\/\/\/`, `\"`), e o `LokEngine::convert` procura o nome cru: hoje, ele espera os 120 s e falha. E ele não olha o `success`: uma macro que não rodou grava o arquivo sem mudança e responde "ok". Num comando `.uno:`, o `success` não é confiável (D-029); numa macro, foi, nestes testes.
2. **A volta sem perdas: passou** no mesmo teste. Nenhum parágrafo não tocado mudou (a nota, o marcador, o link, o comentário, a lista, a tabela e o recuo à mão), e o parágrafo trocado manteve o recuo e o alinhamento dele. O `styles.xml` sai igual ao de abrir e gravar sem editar. A comparação precisa ignorar o `rsid` e o `text:soft-page-break`, que o motor recalcula. Falta repetir com um capítulo real, junto com a sonda 6.
3. **O TLS do Dart: passou** (22/12/2026, só no `127.0.0.1`, `tool/bolso-probe/`). **O canal é o TLS 1.3 do Dart; o Noise sai.**
   - **O certificado** sai do GnuTLS do sistema (`certificado.c`): no Ubuntu 24.04, o GTK já o traz, pelo CUPS. Conferir no Fedora. O nome dentro dele é só "quill": um certificado não diz de quem é o computador.
   - **O telefone fixa a impressão digital** que veio no QR, e tira as raízes do sistema (`withTrustedRoots: false`): sem isso, um certificado de uma autoridade conhecida passaria sem ser conferido. Um computador falso é recusado antes de o telefone mandar qualquer coisa.
   - **O telefone prova quem é** com uma chave sorteada de 256 bits, mandada só dentro do canal. O computador guarda só o resumo dela.
   - **Recusados, como devem:** parear sem QR na tela, o mesmo QR duas vezes, o segredo errado (que também queima o certo), o QR vencido, um telefone desconhecido ou esquecido, o TLS 1.2, uma primeira mensagem grande demais, e quem conecta e fica mudo.
   - **O custo:** uns 0,5 MB por serviço parado e uns 6 MB a mais depois de receber 20 MB, num programa só com o canal. Falta medir dentro do Quill. O QR tem uns 135 caracteres.
   - **Para não esquecer no código de verdade:** o corpo pode chegar grudado na primeira mensagem, e quem fecha só metade da conexão a deixa presa, se o serviço não a soltar. A sonda caiu nos dois.
   - **O que isto não prova:** o Android (o mesmo Dart, mas falta rodar), a rede de verdade, e uma revisão de segurança antes da B3.
4. **O mDNS: em parte.** O Avahi está ativo nesta máquina e aceita anúncios pelo D-Bus, que o GTK já fala: sem biblioteca nova. Nada foi anunciado na rede ainda. Falta anunciar e achar pelo telefone, o caminho sem o Avahi (o endereço vem no QR), e o firewall ligado (aqui, o `ufw` está desligado; o Fedora traz o `firewalld`).
   - **Na B3:** o anúncio sai pelo Avahi em 50 ms, e o `avahi-browse` o acha, testado só na interface local. A busca do Android (`NsdManager`) está escrita e **não foi testada**: o emulador não vê a rede do computador.
5. **O QR pela câmera do sistema** abre o link em aparelhos comuns? No emulador, o link abre o app. Falta uma câmera de verdade; se ela só mostrar o texto, o app tem o "Colar o código".
6. **O que os livros usam:** contar, só com números, quantos parágrafos seriam travados. Roda numa cópia, com a autorização do Francisco.

## 7. Os riscos

| Risco | O que fazer |
|---|---|
| Perder texto numa junção errada | Instantâneo antes de aplicar, testes com edições sorteadas, e o computador vence só com aviso |
| O editor do telefone virar um projeto sem fim | A B5 é a última grande, com um conjunto fechado: parágrafos, estilos do livro, negrito, itálico |
| O Android 17 pede permissão para a rede local ([documentação](https://developer.android.com/privacy-and-security/local-network-permission)) | Pedir só ao parear, explicando; avaliar o seletor do sistema, que a dispensa |
| No Brasil, a verificação de desenvolvedores do Android começou em 30/09/2026 ([documentação](https://developer.android.com/developer-verification/guides)) | Conferir a regra atual antes de distribuir. Para uso próprio, instalar pelo `adb` continua possível; há uma conta gratuita para até 20 aparelhos |
| Uma porta aberta no computador | Desligada por padrão, só pareados, limite de tamanho e de tentativas, e uma revisão de segurança antes da B3 sair |
| Um telefone perdido leva o livro | A pasta particular do app e a cifra do aparelho; "Esquecer este aparelho" corta o acesso, mas não apaga a cópia que está lá |

## 8. Perguntas para o Francisco

1. **Android primeiro?** **Respondido (22/12/2026):** sim, só Android.
2. **As três mudanças da seção 2** estão boas? **Respondido (22/12/2026) para a principal:** só o computador junta, e o telefone manda o que mudou. As outras duas (o livro que muda por fora sai do caminho; trava só o parágrafo) seguem como proposta.
3. **No mesmo repositório?** **Respondido (22/12/2026):** sim, em `apps/bolso`, para o livro ter um código só. O telefone tem versões próprias: os commits com o escopo `bolso` não lançam versão do desktop (D-128).
4. **A ordem com as Fases 5 e 6:** a B0 e a B1 cabem antes, porque a B1 também arruma o desktop. O resto disputa o tempo com os plugins.
5. **Distribuir como?** Só para uso próprio no começo, ou já pensando em outras pessoas?


## 9. O plano da B4, da B5 e da B6 (26/12/2026)

O pedido do Francisco: planejar as três e executá-las em seguida. As regras das seções 2 e 4 valem; aqui está o que faltava decidir.

### 9.1 O que vale para as três

- **Estados, e não operações.** O telefone guarda, por documento, a **base** (o valor de quando a pessoa começou a mexer) e o valor **novo**. O computador compara os dois com o dele. Uma lista de operações pediria uma ordem; dois estados e uma base, não.
- **Reenviar é seguro duas vezes.** O pacote tem um id sorteado, e o computador guarda a resposta do último de cada telefone e livro: o mesmo id recebe a mesma resposta. Se até esse registro se perder, a junção não faz nada quando o valor do telefone já é o do computador.
- **O telefone só esquece depois de ter a cópia nova.** O pacote enviado fica congelado; o que se escreve durante a troca vai para o seguinte, com o valor enviado como base.
- **Quem junta é uma função pura** (`merge.dart`, no `psito_quill_book`), sem disco e sem motor, testada com edições sorteadas.
- **O livro pode não estar aberto no Quill.** Aberto, a mudança passa pelo `BookController`; fechado, pelo `livro.json` do disco. A escolha se faz na hora de gravar.
- **A versão do protocolo sobe para 2.** Um telefone velho com um computador novo recebe "versão", como já está previsto.

### 9.2 B4: planejar e anotar

| Parte | O que faz |
|---|---|
| `merge.dart` | Junta a sinopse, o status e as batidas (por id: texto, feita, ordem, novas e apagadas) |
| `pending.dart` (app) | O diário por livro, gravado de forma atômica: o enviado e o de agora. A tela mostra a base com ele por cima |
| O canal | O pedido `mudancas`, com o pacote no corpo, teto de tamanho, só em livro escolhido |
| `phone_apply.dart` (desktop) | Aplica, cria os rascunhos pelo motor (FODT → ODT) e responde com os avisos |
| As telas do telefone | O plano do capítulo editável, "Novo rascunho" e os avisos do que não entrou, com o texto para copiar |
| O desktop | "Veio do telefone": um aviso quando algo chega, e os conflitos nas Preferências |

Pronta quando a tabela 4.4 passa em teste e uma conexão cortada em cada ponto da troca não perde nem duplica nada.

### 9.3 B5: escrever nos capítulos

- **O parágrafo editável** é o de texto puro com negrito, itálico e quebra de linha, num estilo com nome. Qualquer outra coisa (nota, link, campo, imagem, marcador, comentário, tabela, lista, alteração da Revisão) **trava o parágrafo**, que aparece com um cadeado e continua legível.
- **A comparação é por parágrafos**, com um diff de três vias. Os travados entram nela, para servir de âncora, e nunca mudam.
- **Os dois mexeram no mesmo parágrafo:** fica o do computador, e o capítulo do telefone inteiro vira um instantâneo "Do telefone".
- **Aplicar** é uma macro do Quill num documento oculto (a sonda 1), que recebe as trocas no próprio argumento. Antes, o instantâneo. Depois, a **conferência**: o texto que saiu tem de ser igual ao esperado, parágrafo a parágrafo, e os não tocados iguais aos de antes. Se não for, o arquivo não troca.
- **O `pqk_convert_with`** ganha os dois acertos da sonda 1: achar a resposta de uma macro e olhar o `success` dela.
- **A tela** é uma lista de parágrafos; tocar num deles abre um campo no lugar. Enter divide, apagar no começo junta, e há botões para negrito, itálico e o estilo.

Pronta quando um capítulo real vai e volta sem mudar os parágrafos não tocados.

### 9.4 B6: no fundo

- **O `JobScheduler` do Android**, sem biblioteca: a cada 15 minutos, no mínimo do sistema, só em rede sem tarifa e com a bateria boa. Com o app vivo, o trabalho é dele; senão, um motor do Flutter sem tela faz a mesma sincronização e sai.
- **Nunca dois ao mesmo tempo:** abrir o app encerra o trabalho do fundo. Toda gravação é atômica, e o reparo ao abrir já existe.
- **Uma chave para desligar** na tela Computador. Sem computador pareado, nada é agendado.
- **Medir** o tempo e a memória de um trabalho no emulador. A bateria só se mede num telefone de verdade, e isso fica para o Francisco.
