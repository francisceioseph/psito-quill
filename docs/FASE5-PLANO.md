# Fase 5 · Os plugins

Plano de execução para um agente implementar, testar e revisar a Fase 5. Escrito em 22/12/2026, sobre o commit `d4f020a` (`main`). As linhas citadas podem ter andado. Segue o molde da Etapa 13 (`docs/AJUSTES-ETAPA13.md`).

**Situação:** em andamento. A Etapa 0 (as sondas), a Etapa 1 (os sinônimos) e a Etapa 2 (o processo dos plugins) estão feitas e medidas, sem perda de velocidade. A Etapa 3 (a API, as permissões e a tela Plugins, D-122) está escrita, testada com o LibreOffice de verdade e medida em 28/12/2026, e está no `main` desde 28/12/2026. As escolhas marcadas com "provisório" valem até o Francisco dizer outra coisa.

## O que muda para quem escreve

| Entrega | O que a pessoa ganha | Etapa |
|---|---|---|
| Sinônimos | clique direito numa palavra, ou Ctrl+K, e a lista em português, sem rede | 1 |
| Verificador de nomes | "Kaelan" aparece 3 vezes, e a ficha diz "Kaelen": ir ao trecho, trocar ou ignorar | 4 |
| Tela Plugins | ligar, desligar, instalar de uma pasta e ver o que cada plugin pode fazer | 3 |
| Palavras por cena, Diálogos, Wattpad | três plugins de exemplo | 5 |
| Temas de fora | uma família de cores num arquivo JSON | 6 |
| IA local | um assistente desligado por padrão, que só sugere | 7, com portão |

**A ordem é por retorno.** Os sinônimos não precisam de plugin e saem primeiro. A caixa de areia, a API e a tela só têm valor com um plugin que ajude no *Dustland* e no *Silicon Gods*, e por isso as etapas 2 a 4 levam ao verificador de nomes. A IA fica por último: é a parte mais pesada e a mais incerta.

## O que já existe

- **A caixa de areia** (`linux/core/lua_sandbox.cc`): um `lua_State` com teto de memória, limite de instruções e só as bibliotecas seguras. Roda na thread `pqk-lua`, cria um estado por execução e só oferece o `psito.log`.
- **O `PluginHost`** (`lib/src/plugins/plugin_host.dart`): roda um `plugin.lua` dos assets. Hoje só os testes o usam (D-070).
- **O `CommandRegistry`:** a faixa, os menus, a paleta e os atalhos já leem dele.
- **As leituras do livro fora do motor:** a busca (D-080), as notas com nomes e apelidos (D-114), e "Aparece em" num isolate.
- **As escritas seguras:** localizar pelo contexto e substituir no documento (D-031, D-050), e o "Substituir no livro" com instantâneo (D-120).

## O que a investigação achou

**1. A caixa de areia de hoje trava com um plugin malicioso ou mal escrito.** Testado em 22/12/2026, num programa à parte, com o `lua_sandbox.cc` do `d4f020a`, 16 MB e 10 milhões de instruções. O limite foi de 8 s por caso:

| Código do plugin | Resultado |
|---|---|
| `while true do x = x + 1 end` | interrompido em 59 ms |
| um laço infinito dentro de uma corrotina, com `pcall` | interrompido em 39 ms |
| `("a"):rep(3000):find((".-"):rep(8) .. "b")` | **não para** |
| `setmetatable({}, {__gc = function() while true do end end})` | **não para** |

- **O padrão de texto:** o hook conta instruções do Lua, e uma função em C (`string.find`) não passa por ele.
- **O `__gc`:** o `run` desliga o hook e só depois chama o `lua_gc`, que roda os finalizadores sem limite. O `lua_close` tem o mesmo problema.
- **Hoje não há risco para quem usa,** porque o app não roda nenhum plugin. Passa a haver no dia em que se instalar o primeiro.
- **Numa thread não há conserto completo:** não dá para matar uma thread com segurança. Um processo, sim.

**2. A porta `psito.doc.uno(...)` do plano original não pode existir.** O mesmo caminho despacha `macro:///…` (D-090), salva em qualquer pasta e insere imagens de um endereço da internet. Um plugin com ela sairia da caixa de areia e furaria o "sem rede". No lugar dela, entram funções com nome, uma por ação.

**3. O registro de diagnóstico supõe que o id de um comando é uma constante do Quill** (D-118, `CommandRegistry.run`). O id de um plugin de fora é texto livre, escrito por outra pessoa. Esses comandos entram no registro só como `plugin`.

**4. O `CommandRegistry` só acrescenta.** Desligar um plugin pede um `unregister`, e os atalhos que a pessoa escolheu para ele (D-093) precisam continuar guardados.

**5. O dicionário de sinônimos já está no computador** (`/usr/share/mythes/th_pt_BR.dat`, 15 MB, com um índice de 473 KB). O índice diz a posição de cada palavra: dá para ler só a entrada pedida. Ele só tem as formas de dicionário: tem "casa" e "correr", mas não "casas" nem "correu".

## As decisões propostas

| Número | Decisão |
|---|---|
| D-121 | Cada plugin roda num processo próprio, que nasce no primeiro uso e morre ocioso (revê a thread do PLANO 1.4) |
| D-122 | O manifesto declara os comandos e as permissões; a API é uma lista fechada, sem `.uno:` livre |
| D-123 | Um plugin não muda o texto sozinho: ele propõe, e a pessoa aceita |
| D-124 | Os sinônimos são do Quill, não de um plugin |
| D-125 | Um tema de fora é só cores, sobre uma família do Quill, com o contraste conferido |
| D-126 | A IA local: portão, processo sem rede, só sugestões |

### D-121 · Um processo por plugin

```
Quill (Dart)                               psito-quill-plugin (C++ e Lua)
 PluginHost ── stdin: pedidos em JSON ───▶  LuaSandbox + psito.*
            ◀─ stdout: respostas e pedidos ─  espera a resposta
 PluginBroker (confere a permissão, o tamanho e o estado do documento)
```

- **O executável é pequeno e nosso:** o `LuaSandbox` de hoje, o Lua que já vai no bundle, e um laço de mensagens. Não liga ao GTK, ao Flutter nem ao LibreOffice.
- **O protocolo:** uma mensagem por vez, com o tamanho na frente e o corpo em JSON, até 1 MB. Uma mensagem maior ou malformada encerra o plugin.
- **Preguiçoso:** o menu sai do `plugin.json`, sem rodar Lua. O processo nasce quando a pessoa usa o plugin e sai depois de 60 s sem uso (provisório). Com os plugins ligados e parados, não há processo nenhum.
- **O tempo:** 5 s de trabalho por chamada, sem contar a espera pela pessoa ou pelo Quill. Passou disso, o Quill mata o processo e avisa.
- **As travas do processo:** o ambiente vazio, sem privilégios novos, com limites de memória, de arquivos e de processos, e um filtro de chamadas do sistema (seccomp) que recusa abrir arquivo, rede e processo. A sonda S1 confirma o filtro nas distribuições que o Quill atende.
- **Sair:** se o Quill fecha ou cai, o plugin morre junto.
- **O que sai do código:** o `pqk_lua_run`, os eventos `PQK_EVENT_LUA_*`, a thread `pqk-lua` e o `runLua` da porta `QuillKit`. O motor deixa de saber que plugins existem.

**O que foi descartado:** manter a thread e trocar as funções de texto do Lua por versões com contador. Resolveria os dois casos achados, mas não o próximo, e um defeito no Lua ainda derrubaria o editor com o livro aberto.

### D-122 · O manifesto, as permissões e a API

```json
{
  "id": "psito.nomes",
  "nome": "Verificador de nomes",
  "versao": "1.0.0",
  "autor": "Psito",
  "api": 1,
  "permissoes": ["livro:ler", "documento:propor"],
  "comandos": [
    { "id": "verificar", "nome": "Verificar nomes de personagens", "icone": "personagem" }
  ]
}
```

- **O comando** vira `plugin:<id do plugin>/<id do comando>` no registro. Aparece no menu Plugins, na paleta e na escolha de atalhos. O plugin não pode pedir um atalho: quem escolhe é a pessoa.
- **O ícone** é um nome de uma lista nossa. Um nome desconhecido vira o ícone padrão.
- **Os textos do plugin** são tratados como texto comum: uma linha, tamanho limitado, sem formatação.

**As permissões, como a tela as diz:**

| Permissão | O que a pessoa lê |
|---|---|
| `documento:ler` | Ler o documento aberto e a seleção |
| `documento:propor` | Propor mudanças no documento, que você aceita ou recusa |
| `livro:ler` | Ler todos os capítulos, as notas e as metas do livro |
| `guardar` | Guardar as próprias escolhas neste livro |
| `exportar` | Criar um arquivo, no lugar que você escolher |

Não existe permissão de rede, de abrir arquivos nem de rodar programas. Uma chamada sem a permissão falha com um erro claro para quem escreve o plugin.

**A API v1:**

| Função | Permissão | O que faz |
|---|---|---|
| `psito.comando(id, funcao)` | — | liga a função ao comando do manifesto |
| `psito.doc.selecao()` | `documento:ler` | o texto selecionado |
| `psito.doc.paragrafos{estilo=}` | `documento:ler` | os parágrafos, um a um, com o estilo e o índice |
| `psito.livro.capitulos()` | `livro:ler` | id, título, parte, palavras e status |
| `psito.livro.paragrafos(id)` | `livro:ler` | os parágrafos de um capítulo |
| `psito.livro.notas{tipo=}` | `livro:ler` | nome, tipo e apelidos |
| `psito.livro.palavras{maiusculas=}` | `livro:ler` | cada palavra, quantas vezes e em que capítulos |
| `psito.texto.distancia(a, b)` | — | quantas letras separam duas palavras |
| `psito.texto.dobrar(s)` | — | sem acentos e em minúsculas, como o `foldName` |
| `psito.ui.mensagem`, `perguntar` | — | um aviso, ou uma pergunta com botões |
| `psito.ui.painel{...}` | — | um painel com texto, lista, botão e campo |
| `psito.ui.sugestoes{...}` | `documento:propor` | a lista de propostas (D-123) |
| `psito.guardar`, `psito.ler` | `guardar` | até 64 KB em `plugins/<id>.json`, dentro do livro |
| `psito.exportar{nome=, texto=}` | `exportar` | a janela de salvar; o plugin não fica sabendo o caminho |
| `psito.log(...)` | — | aparece na tela Plugins, só na memória |

- **O texto nunca vai inteiro.** Os parágrafos chegam em blocos, lidos num isolate, como na busca do livro. O capítulo da tela sai da cópia temporária, e uma aba de fundo com alterações, da cópia de recuperação.
- **A contagem de palavras e a distância são do Quill,** porque um livro de 200 mil palavras gastaria o limite de instruções em Lua.
- **Os eventos ficam fora da v1.** Um plugin que ouve cada tecla manteria um processo vivo. Nenhum dos quatro exemplos precisa disso.
- **Os nomes em português** são provisórios (pergunta 1).

### D-123 · O plugin propõe, a pessoa aceita

Uma proposta traz o capítulo, o texto em volta, o que está escrito, a troca e o motivo. O painel **Sugestões** mostra a lista, com "Ir ao trecho", "Trocar", "Ignorar" e "Ignorar sempre".

- **Trocar no documento da tela** usa a busca com contexto (D-050) e entra no Ctrl+Z.
- **Trocar em todo o livro** é o "Substituir no livro" (D-120), com a janela e os instantâneos dele. O plugin não chega perto do arquivo.
- **Uma proposta velha não troca nada:** se o trecho não está mais lá, ou aparece mais de uma vez com o mesmo contexto, a linha diz "o texto mudou".
- **O painel respeita** o ocupado (`busy`), o só para leitura, a Leitura e o controle de alterações.
- **O mesmo painel** serve à IA. É por isso que ele vem antes dela.

### D-124 · Os sinônimos

- **Onde:** "Sinônimos…" no clique direito, na paleta, na aba Revisão e no menu do Clássico.
- **Como:** o `thesaurus.dart` procura a palavra no índice, vai à posição e lê só aquela entrada, num isolate. Nada fica na memória com a janela fechada.
- **A janela:** os sentidos em grupos, um campo para procurar outra palavra, e "Trocar". A maiúscula inicial é mantida.
- **A troca** é a macro `Trocar`: mantém o negrito e o itálico, e um Ctrl+Z desfaz.
- **Uma forma flexionada** ("casas", "correu") tenta regras simples de plural e de gênero. Se não acha, o campo fica pronto para a forma de dicionário. A troca não flexiona sozinha, e a janela diz isso.
- **Sem o dicionário instalado,** a janela diz o nome do pacote. O `.deb` e o `.rpm` passam a recomendá-lo (`mythes-pt-br` no Debian e no Ubuntu, `mythes-pt` no Fedora).

### D-125 · Os temas de fora

- **Um arquivo `tema.json`** com o claro e o escuro (D-105), que parte de uma família do Quill e muda só as cores. Medidas, letras e formas não mudam.
- **O papel** é um dos que o perfil do LibreOffice já registra (`paperScheme`), porque ele só lê os esquemas ao ligar.
- **O contraste** passa pela mesma conta do `a11y_contrast_test`. Um par que falha recusa o tema e diz qual é.
- **Um tema não roda código** e não pede permissão.

### D-126 · A IA local

- **Desligada por padrão.** O Quill não traz nem baixa um modelo: a pessoa aponta o programa (llama.cpp) e o arquivo do modelo que já tem.
- **Num processo à parte, sem rede,** que só vive enquanto é usado. A rede é bloqueada pelo Quill, não pela promessa do programa.
- **Só sobre a seleção,** com três ações para começar: "Aponte repetições", "Sugira outra forma" e "Resuma este trecho". As respostas caem no painel Sugestões ou num painel de leitura.
- **Não é um plugin em Lua:** um plugin não pode abrir programas. Ela aparece na tela Plugins, com o próprio liga e desliga.
- **O portão** está na Etapa 7.

## O que fica de fora

- **O LanguageTool:** é um servidor em Java, com um processo pesado e uma porta aberta no computador, e nem o Java está instalado aqui. O verificador de nomes e a ortografia ficam. Volta se o Francisco sentir falta de gramática (pergunta 4).
- **Uma loja de plugins** e as atualizações automáticas: pedem rede.
- **Desenhar sobre a página** e mudar a formatação do texto por um plugin.
- **O `psito.doc.uno`** e os eventos de digitação.

## Como trabalhar

Valem as regras do `CLAUDE.md` e do "Como trabalhar" da Etapa 13. Nesta fase, atenção a:

- **BDD e TDD:** cada cenário vira um teste com o nome dele. O teste falha primeiro, pelo motivo certo.
- **Um plugin é hostil até prova em contrário.** Toda mensagem dele é conferida do lado do Dart, mesmo que o Lua já a tenha conferido.
- **Nenhum livro de verdade nos testes:** só cópias e pastas temporárias.
- **Os testes de Lua** rodam no GoogleTest e pelo `PluginHost`, com o executável de verdade. O `busted` não entra: seria mais uma dependência para o mesmo resultado.
- **O fim de cada etapa:** `flutter analyze` limpo, os testes verdes, a medida de memória, e uma versão que se pode usar.

## Etapa 0 · A linha de base e as sondas

1. Anote os testes que passam e a memória (`tool/bench.sh`, mediana de 3).
2. Rode as sondas:

| Sonda | Pergunta | Se a resposta for não |
|---|---|---|
| S1 | O filtro seccomp funciona num processo aberto pelo app, no Ubuntu, no Debian e no Fedora? | ficam os limites do processo e a caixa de areia; escreva a diferença no D-121 e pergunte |
| S2 | Quanto custa abrir o processo: tempo até a primeira resposta e memória? A meta é 50 ms e 4 MB | rever o tempo ocioso ou juntar os plugins num processo só |
| S3 | Trocar pelo contexto (D-050) funciona com aspas curvas, travessão, notas de rodapé e texto com negrito no meio? | a proposta só leva ao trecho, sem o botão "Trocar" |
| S4 | O menu de contexto diz a palavra sob o cursor quando ela não tem erro de ortografia? | os sinônimos usam a seleção, ou selecionam a palavra antes |

**Entregável:** a tabela "Sondas" preenchida e os caminhos escolhidos.

## Etapa 1 · Os sinônimos

**Cenários:**
- Dado "escuro" selecionado, Quando peço sinônimos, Então vejo os sentidos em grupos, e "Trocar" põe a palavra escolhida.
- Dado "Escuro" no começo da frase, Quando troco, Então a palavra nova começa com maiúscula.
- Dado "casas", Quando peço, Então a janela mostra "casa" e avisa que a troca não vai para o plural.
- Dado um computador sem o dicionário, Quando peço, Então a janela diz qual pacote instalar.
- Dado um índice estragado, Quando peço, Então a janela diz que não conseguiu ler, e o app segue.
- Dado que troquei, Quando faço Ctrl+Z, Então a palavra antiga volta.

**Entregável:** os sinônimos nos dois temas. Pode virar uma versão sozinho.

## Etapa 2 · O processo e a caixa de areia

1. Crie o executável `psito-quill-plugin`, com o `LuaSandbox`, e o protocolo.
2. **Conserte os dois furos também dentro do Lua:** o `setmetatable` recusa o `__gc`, e o hook continua ligado na coleta e no fechamento. O padrão de texto fica com o limite de tempo do processo.
3. Refaça o `PluginHost`: abrir, conversar, matar e recolher o processo.
4. Tire o caminho antigo (`pqk_lua_run` e a thread), regenere os bindings e acerte o `bench_runner`, que o usa.
5. Ponha o executável no bundle e nos três pacotes.

**Cenários:**
- Dado um plugin com o padrão de texto que não termina, Quando ele roda, Então o Quill o mata em 5 s, avisa, e a digitação não para.
- Dado um plugin com um `__gc` infinito, Quando ele roda, Então ele falha com um erro.
- Dado um plugin que tenta abrir um arquivo, a rede ou um programa, Quando roda, Então nada abre.
- Dado um plugin que manda uma mensagem de 2 MB ou um JSON quebrado, Quando chega, Então o processo é encerrado.
- Dado um plugin aberto, Quando o Quill cai, Então nenhum processo sobra.
- Dado um plugin parado há 60 s, Quando olho os processos, Então ele não está mais lá.

**Entregável:** o "olá" rodando no processo novo, sem mudança visível no app.

## Etapa 3 · A API, as permissões e a tela Plugins

1. O leitor do `plugin.json` e o `PluginBroker`, que confere cada chamada.
2. O `CommandRegistry.unregister`, o menu Plugins nos dois temas e a paleta. A revisão do registro entra na chave do memo (D-037), se a faixa a ler.
3. **A tela Plugins,** nas Preferências: a lista, o liga e desliga, as permissões, "Instalar de uma pasta…", "Remover" e as últimas mensagens.
4. **Instalar** copia a pasta para `~/.config/psito-quill/plugins/<id>/`, com limites de tamanho e de número de arquivos, sem seguir links simbólicos. A janela mostra as permissões antes.
5. O registro de diagnóstico com os plugins só como `plugin` (o achado 3).

**Cenários:**
- Dado um plugin sem `livro:ler`, Quando ele pede os capítulos, Então recebe um erro, e nenhum texto sai do Quill.
- Dado um plugin instalado, Quando os arquivos dele mudam no disco, Então ele fica desligado até a pessoa confirmar de novo.
- Dado um manifesto com um id repetido, um caminho no id ou `api: 2`, Quando instalo, Então a janela recusa e diz o motivo.
- Dado um atalho escolhido para um comando de plugin, Quando desligo e ligo o plugin, Então o atalho continua.
- Dado o registro de diagnóstico ligado, Quando um plugin de fora roda, Então nem o id nem o nome dele aparecem no registro.

**Entregável:** instalar, ligar, usar e remover um plugin de teste.

## Etapa 4 · As sugestões e o verificador de nomes

1. O painel Sugestões (um `PanelId` novo, D-104), pelo teclado e com o leitor de tela.
2. As funções `livro.notas`, `livro.palavras`, `texto.distancia` e `texto.dobrar`.
3. O plugin `plugins/nomes/`.

**A regra do verificador:** ele compara as palavras com maiúscula do manuscrito com os nomes e os apelidos das notas do tipo personagem.
- Uma letra de diferença conta a partir de 4 letras; duas, a partir de 8.
- Só o acento diferente ("Kaelén") sempre conta.
- Um nome que já é de outra nota não conta.
- Quanto menos vezes a grafia aparece perto da certa, mais alto ela fica na lista.

Os números são um ponto de partida: acerte-os com um livro de teste que tenha erros plantados.

**Cenários:**
- Dado "Kaelen" nas notas e "Kaelan" três vezes no livro, Quando verifico, Então vejo uma linha com as três ocorrências e os capítulos.
- Dado "Ana" e "Ano", Quando verifico, Então nada aparece.
- Dado as personagens "Mara" e "Maro", as duas nas notas, Quando verifico, Então uma não é erro da outra.
- Dado que ignorei "Kaelan" para sempre, Quando verifico amanhã, Então ele não volta.
- Dado que o parágrafo mudou depois da verificação, Quando clico em Trocar, Então nada é trocado, e a linha diz por quê.
- Dado um livro sem notas de personagem, Quando verifico, Então a mensagem diz como criar a primeira.

**Entregável:** o verificador num livro de 42 capítulos (o do `writer_book.dart`), em menos de 3 s, sem travar a digitação.

**Ponto de parada:** o Francisco usa o verificador numa cópia dos livros dele antes da Etapa 5. Se a API incomodar, ela muda aqui, antes de haver outros plugins.

## Etapa 5 · Os outros três exemplos

- **Palavras por cena:** o painel com as cenas do capítulo e as palavras de cada uma (o estilo "Cena", D-079). Um clique vai à cena.
- **Diálogos:** quanto de cada capítulo é diálogo e onde ficam os trechos longos sem fala. Conhece o travessão e as aspas. **O plano original pedia o realce na página;** isso exigiria desenhar por cima do texto, e a versão em painel responde à mesma pergunta por menos (provisório).
- **Exportar para o Wattpad:** um arquivo de texto por capítulo. Antes de escrever, confira o que o site aceita ao colar (itálico, separador de cena).

**Entregável:** os quatro plugins no pacote, **desligados** até a pessoa ligar (provisório, pergunta 2), e o `docs/PLUGINS.md`, que ensina a escrever um.

## Etapa 6 · Os temas de fora

**Cenários:**
- Dado um tema válido, Quando instalo, Então a família aparece nas Preferências e no zen, com o claro e o escuro.
- Dado um tema com um texto de contraste baixo, Quando instalo, Então a janela recusa e mostra o par de cores.
- Dado o tema em uso, Quando o removo, Então o app volta ao Moderno sem reiniciar.

**Entregável:** um tema de exemplo e a seção de temas no `docs/PLUGINS.md`.

## Etapa 7 · A IA local, com portão

**Primeiro, uma sonda sem tocar no app,** neste computador (16 núcleos, 15 GB de memória, gráfico integrado), com um modelo que o Francisco escolher e trechos que ele autorizar:

| Pergunta | Para seguir |
|---|---|
| Quanta memória ocupa? | sobra o bastante para o Quill e o resto do sistema; até 4 GB (provisório) |
| Quanto demora para comentar 300 palavras? | até 30 s (provisório) |
| As sugestões em português prestam? | o Francisco lê vinte e aceitaria ao menos metade |
| O bloqueio da rede funciona com o programa rodando? | sim, sem exceção |

**Se um dos quatro falhar, a etapa para,** e o resultado vai para o `DECISOES.md`. A Fase 5 fecha sem a IA, e está completa.

**Se passar:** a tela de configuração, o processo com início e fim, as três ações e o botão "Parar".

**Cenários:**
- Dado o app recém-instalado, Quando abro as Preferências, Então a IA está desligada, e nenhum processo dela existe.
- Dado a IA pensando, Quando aperto Parar ou Esc, Então o processo para e o texto continua igual.
- Dado uma sugestão, Quando não a aceito, Então nada muda no documento.

## Etapa 8 · Fechar

1. **A memória:** com nenhum plugin em uso, no máximo o ruído contra a linha de base. Com o verificador aberto, o custo do processo na tabela.
2. **A integração:** instalar, verificar nomes, trocar, desfazer e remover, com o LibreOffice de verdade.
3. **Os pacotes:** o executável abre nas VMs do Debian e do Fedora (`tool/vm-test.sh`).
4. **Os documentos:** o `DECISOES.md` (D-121 a D-126, com a emenda ao D-070), o `ARCHITECTURE.md`, o `CLAUDE.md` e as seções 1.4 e 7 do `PLANO.md`.
5. **A revisão cética.**

## A revisão cética (lista para o revisor)

Para cada item, "conferido" com a prova, ou uma pendência.

**Segurança e privacidade**
- [ ] Os quatro códigos da tabela do começo param, cada um com um teste?
- [ ] Há algum caminho de um texto do plugin até um `.uno:`, uma macro, um HTML ou um caminho de arquivo?
- [ ] Cada função da API tem um teste sem a permissão?
- [ ] Nenhum texto do livro ou do plugin entra no registro de diagnóstico?
- [ ] Desligar um plugin mata o processo e tira os comandos na hora?

**O texto**
- [ ] Nenhuma mudança acontece sem um clique da pessoa?
- [ ] Uma proposta velha nunca troca o lugar errado?
- [ ] Trocar no livro passa pelo D-120, com o instantâneo?

**O app**
- [ ] A digitação mantém o p95 com um plugin trabalhando?
- [ ] O Moderno e o Clássico têm os mesmos comandos?
- [ ] O contraste, os alvos, os nomes e o teclado passam nos testes de acessibilidade?
- [ ] Os textos do Quill estão nos `.arb`?

## Pontos de parada

Pare e pergunte ao Francisco:
- se o filtro do processo (S1) não funcionar em uma das distribuições;
- depois da Etapa 4, para ele usar o verificador;
- antes da sonda da IA, e de novo com o resultado;
- se a memória com os plugins parados crescer mais de ~5 MB;
- antes de rodar a integração, que abre janelas;
- antes de qualquer commit ou push.

## Perguntas abertas para o Francisco

1. **Os nomes da API** em português (`psito.livro.capitulos`) ou em inglês (`psito.book.chapters`)? O plano usa o português. O inglês só vale a pena se outras pessoas forem escrever plugins.
2. **Os plugins que vêm com o Quill** começam desligados? O plano diz que sim.
3. **As personagens** dos dois livros já estão nas notas do Quill, com os apelidos? O verificador depende disso.
4. **A IA e a gramática:** você quer mesmo a IA local, sabendo que o modelo ocupa gigabytes de memória enquanto trabalha? E o LanguageTool pode ficar de fora?

## Resultados (o executor preenche)

| | Antes | Depois |
|---|---|---|
| Testes (unidade, widget e nativo) | 1647 + 59 nativos, no `d4f020a` (`flutter test` no gancho do push) | Etapa 1: 1714 + 59 nativos (a suíte em grupos; a contagem inclui as telas novas). Etapa 2: 1725 + 74 nativos. Etapa 3: 1793 + 80 nativos (a base já trazia 1746, com o Quill de bolso) |
| Memória anônima do bench, mediana de 3 (`tool/ab.py d4f020a`) | vazio 186,1 MB; com o capítulo 241,7; depois de rolar 248,1; depois de digitar 256,7 | Etapa 1: 182,5 (−3,6); 243,2 (+1,5); 249,7 (+1,6); 256,5 (−0,2) |
| Velocidade, `d4f020a` contra `c2760bb` (as Etapas 1 e 2), com a máquina livre: 5 rodadas alternadas de cada, medianas | abrir 810 ms (794 a 885); tecla até o ladrilho 5,2 ms, p95 8,7; rolar 59,5 quadros/s | abrir 797 ms (437 a 956); tecla 5,3 ms, p95 8,5 (uma rodada com 24,9); rolar 59,5. **Sem piora.** Uma rodada de cada versão terminou sem nenhuma tecla medida, e ficou fora da conta das teclas (ver "As teclas que sumiram no bench") |
| Memória anônima, nas mesmas rodadas | motor ligado 117,8 MB; vazio 187,7; com o capítulo 244,1; depois de rolar 245,6; depois de digitar 252,5 | 120,1 (+2,2); 183,9 (−3,8); 250,0 (+5,9); 244,8 (−0,8); 252,9 (+0,4). O +5,9 fica dentro da variação entre rodadas (240,7 a 249,7 contra 242,4 a 254,3) e some depois de rolar |
| Integração (LibreOffice de verdade) | 12 arquivos verdes no `d4f020a` | Etapa 1: 13 arquivos verdes, com o `synonyms_test` novo (a troca e um Ctrl+Z, 5 de 5; o negrito; desistir). Etapa 2: 13 verdes; no `engine_test`, o texto digitado entra com um plugin preso, que morre no limite de 5 s |
| Processo de um plugin: tempo e memória | — | sonda S2: 0,9 ms até a primeira resposta; 2,4 MB de RSS, 0,4 MB só dele. Etapa 2, com o plugin "olá": 2,0 ms do pedido à resposta, com o processo aberto na hora; 3,4 MB de RSS, 0,2 MB só dele. Um padrão infinito morreu em 5,0 s, e o Dart seguiu a contar |

**Etapa 3 (22/12/2026), o que ficou diferente do plano:**

- **O `psito.ui.painel` não foi feito.** Nenhum plugin ainda o usa; ele nasce com o painel Sugestões (Etapa 4) ou com o "Palavras por cena" (Etapa 5).
- **O menu Plugins do Moderno** fica na aba Revisão, perto do começo. No fim da aba ele caía fora de uma janela de 1500 px.
- **Um plugin instalado entra desligado,** e a pessoa o liga na lista. Atualizar é remover e instalar de novo.
- **Provado sem o motor:** o processo de verdade leu um capítulo de 6000 parágrafos em 0,26 s, com o tempo de abrir. Duas permissões que faltavam foram recusadas.
- **A integração (28/12/2026):** os 14 arquivos passaram, com o passo 13a2 do `engine_test` (instalar, ligar, usar com o texto do documento e remover). O `clipboard_test` falhou na primeira vez (o colar em 2,4 s, contra o teto de 2 s) com a máquina muito carregada, e passou na repetição (0,9 s).
- **A memória (28/12/2026), contra o `main` (`0c2db3c`):** o `ab.py` com 5 rodadas de cada (uma da versão nova parou no meio e ficou fora) deu, de anônima, vazio +2,3 MB, com o capítulo +2,3, depois de rolar +1,0 e depois de digitar +2,7. O `--bench` não liga o `PluginManager`; por isso o app foi medido também aberto normalmente, 4 vezes de cada: 244,3 MB sem plugin e 246,4 com o "olá" ligado e parado (+2,1, menos que a variação entre rodadas, de 238 a 253). Fica abaixo dos 5 MB.
- **A velocidade ficou sem conclusão:** outra compilação ocupava a máquina. Só a primeira rodada foi calma: 59,5 quadros/s nas duas, e a tecla em 3,9 ms contra 4,3 ms.
- **Achado à parte, também no `main`:** com a máquina sufocada, sair logo depois de abrir pode deixar a trava `.~lock`. O `DocumentController.closeTab` espera o motor por 3 s e segue. Com a CPU limitada a 30 e 60%, ficou em 4 de 8 no `main` e em 6 de 8 na branch; sem o limite, 0 de 8 nas duas. O Quill apaga a trava velha dele ao reabrir.

**As teclas que sumiram no bench (22/12/2026, causa em aberto):** em 2 de 12 rodadas seguidas (12:38 e 12:39), uma de cada versão, as 200 letras não entraram no documento. Não é erro da medida.

- **A prova:** o arquivo salvo tem 15.814 bytes. O motor sozinho só dá esse tamanho sem tecla nenhuma, nem o Ctrl+Shift+seta. Comandos `.uno:` e salvar funcionaram. Na versão antiga, o negrito não ligou, como quando nem o clique chega (o cursor fica no título).
- **Não se repetiu:** 78 rodadas certas no app (18 com três janelas juntas; 14 uma por vez, com foco e uma cópia do perfil de verdade; 1 com o bench novo; 45 com o bench novo, a cópia do perfil e o medidor de memória ligado, como nas ruins).
- **Descartado no motor sozinho:** fechar o documento em branco em vários momentos (45 de 45), a composição de acento aberta, o menu do clique direito, o botão do mouse preso, converter e salvar no meio, e diálogos.
- **Não foi:** a janela em uso (o Francisco não a usou) nem outra sessão (nenhuma abriu o Quill naquela hora).
- **Pista sem explicação:** as duas rodadas logo antes rolaram a 8 e 10 quadros/s, como uma janela escondida, e as ruins vieram quando voltou a 60.
- **Suspeita que resta:** uma corrida rara na entrada do motor. O `postKey` e o `postMouse` do `LokEngine` não chamam o `focusView`, e os comandos chamam; não há prova de que seja isso.
- **O que mudou:** o bench reprova a rodada sem teclas e grava a `entrada` (o cursor andou no clique e ao digitar, o documento ocupado, mouse e teclado de verdade, só contagens). O `ab.py` tira a rodada da mediana e a guarda em `falhas`.
- **Achado à parte:** a tecla Insert abre no motor um diálogo que ninguém vê ("Confirmar modo de sobrescrever"), um a mais a cada toque. As letras continuavam entrando. Corrigido: o `routeKey` engole o Insert sozinho.

**As sondas:**

| Sonda | Resultado | Decisão |
|---|---|---|
| S1 | **Sim.** Com o filtro, abrir arquivo, abrir rede e criar processo dão "Operation not permitted", e o Lua segue rodando. Testado em contêineres do Ubuntu 24.04, do Debian 13 e do Fedora 43, no núcleo deste computador. O binário feito aqui pede a glibc 2.38 e não abre no Debian 12 | o filtro entra no D-121; os núcleos do Debian e do Fedora se conferem nas VMs, na Etapa 8 |
| S2 | 0,9 ms até a primeira resposta (o pior, 1,2 ms); 2,4 MB de RSS, 0,4 MB só do processo, sem um plugin carregado | muito abaixo da meta: um processo por plugin, e o tempo ocioso pode ser curto |
| S3 | **Sim** (`f5-contexto`), com o `ExecuteSearch` 2: aspas curvas, travessão, negrito no meio da palavra e nota de rodapé. O negrito fica, e um Ctrl+Z desfaz | o botão "Trocar" das sugestões vai pela busca com contexto |
| S4 | O `.uno:SelectWord` seleciona a palavra do cursor, com ou sem erro (no fim da frase, seleciona o ponto) (`f5-sinonimos`). **Trocar é que deu trabalho:** o texto do IME pede dois Ctrl+Z, e o `ThesaurusFromContext` não fez nada em 7 de 12 vezes | a troca é a macro `Trocar` (12 de 12 na sonda). Na sonda, sem a tela do app, o próprio Ctrl+Z oscilou: no app, a integração (`synonyms_test`) passou 5 de 5 |
