# Integração com IA: o plano

**Situação em 29/12/2026:** as etapas 0, 1 e 2 (ligar, avisar e ler) estão feitas, na D-155, e a 3, na D-157. **A escrita mudou:** o Francisco escolheu a Revisão, então a IA só sugere, e onde este plano diz "escrever direto" vale a D-157. A ferramenta se chama `sugerir`. Falta a 4 (fechar).

**O que as sondas mostraram:**
- o Claude Code 2.1.358 fala a forma nova do protocolo com o `psito-quill-mcp`, e lista as ferramentas com o Quill fechado;
- a nona aba cabe nas Preferências a 1366 px;
- **falta conferir:** o aplicativo do Claude, e se uma conversa de projeto do claude.ai usa um servidor deste computador. É o uso do Francisco.

**A ideia:** o Claude, ou outra IA que fale MCP, lê o livro aberto no Quill e, se a pessoa liberar, escreve nele. O Quill não traz uma IA, não escolhe uma e não fala com nenhuma empresa: abre uma porta neste computador, e quem bate é o programa que a pessoa instalou.

**O que o Francisco já decidiu:**
- uma seção própria nas Preferências, **Integração com IA** ("AI Integration" em inglês);
- um aviso grande: os dados vão, inevitavelmente, para um modelo de linguagem que pode estar na nuvem;
- a escrita, só se a pessoa liberar, e pela Revisão: ela aceita uma a uma (29/12/2026).

## A regra que muda

O `CLAUDE.md` diz "Privacidade total" e "Uma IA, se vier, roda local e começa desligada". O texto novo proposto:

> **A integração com IA** (a decisão nova) começa desligada. Ligada, um programa deste computador lê só os livros liberados, e o que ele lê pode ir para a nuvem: o Quill avisa antes e não esconde. O Quill, ele mesmo, não abre conexão com a internet.

A IA local da Etapa 7 da Fase 5 (D-126) é outra coisa e continua como está. Se esta integração bastar, com um modelo local do outro lado, a Etapa 7 pode nem ser precisa.

## O que a pessoa vê

### A seção nas Preferências

De cima para baixo:

1. **O aviso**, num quadro que fica sempre na tela, também depois de ligar.
2. **Ligar a integração.** Na primeira vez, um diálogo repete o aviso e pede para marcar "Entendi que o texto pode sair deste computador". Sem marcar, o botão não liga.
3. **Os livros**, cada um com uma escolha: **Nada** (o padrão), **Ler**, ou **Ler e escrever**. Passar para "Ler e escrever" pede uma confirmação à parte.
4. **Conectar uma IA:** o botão "Copiar" para o Claude Code e para os programas que usam um arquivo de configuração.
5. **O que aconteceu nesta sessão:** a hora, o programa, o que leu e o que mudou. Só na memória, sem o texto.

### O texto do aviso (proposta)

> **O seu texto pode sair deste computador**
>
> Uma IA só trabalha com o que recebe. Ao liberar um livro, tudo o que ela ler dele será enviado a um modelo de linguagem (LLM), que pode estar na nuvem, nos servidores de outra empresa.
>
> - O Quill não sabe para onde o texto vai, nem o que é feito dele depois. Isso depende do programa que você conectar e dos termos dele.
> - O que já foi enviado não volta: desligar aqui só impede as próximas leituras.
> - Com um modelo que roda neste computador, o texto pode não sair daqui. Confirme no programa que você usa.
> - Uma IA erra. Se você deixar que ela escreva, confira o que mudou.

### A confirmação da escrita (proposta)

> **Deixar a IA mudar "Dustland"?**
>
> Ela poderá trocar, acrescentar e apagar parágrafos sem perguntar a cada vez. Antes de mexer num capítulo, o Quill guarda uma versão dele, e você pode voltar a ela em Versões.

### Enquanto está em uso

- Um sinal na barra de status, com texto e não só cor: "IA conectada: lendo" ou "lendo e escrevendo". Um clique abre a seção, e nela há um **Desligar agora**.
- Depois de uma escrita, um aviso discreto: "A IA mudou 3 parágrafos em *A poeira*", com **Ver versões**.

## Como funciona

```
Claude  ⇄  psito-quill-mcp  ⇄  Quill aberto  →  permissão do livro  →  livro
       (stdio)          (socket local)
```

- **O `psito-quill-mcp`** é um programa pequeno no pacote do Quill, que a IA abre. Ele só traduz o MCP: não lê o livro e não conhece os caminhos dele. É em C++, como o `psito-quill-plugin`, e aproveita o leitor de JSON (`json_scan`).
- **O canal** é um socket do sistema de arquivos em `$XDG_RUNTIME_DIR/psito-quill/`, uma pasta que só o usuário abre. Não há porta de rede. Ele só existe com a integração ligada.
- **Com o Quill fechado ou desligado,** o programinha ainda diz quais ferramentas tem, e cada chamada responde "abra o Quill e ligue a integração". Assim a IA não precisa ser reiniciada.
- **Quem responde** é um `AiBroker` no Dart. O que ele tem em comum com o `PluginBroker` (a lista de capítulos e a leitura em blocos) sai para uma peça que os dois usam. A IA não entra pela permissão de um plugin: a dela é por livro.
- **A liberação fica nas preferências deste computador,** nunca no `livro.json`: copiar o livro, ou levá-lo ao telefone, não leva a licença junto.

### Por que não um plugin em Lua

Um plugin roda trancado: não abre arquivos nem fala com outros programas (D-121). Para caber nele, a tranca teria de abrir para todos.

## As ferramentas

| Ferramenta | Licença | O que faz |
|---|---|---|
| `livro` | Ler | o título e a lista de capítulos, com o número, o status e as palavras |
| `ler_capitulo` | Ler | os parágrafos, em blocos, cada um com o índice e o estilo |
| `procurar` | Ler | onde uma palavra aparece no livro, com o parágrafo e o trecho em volta; aceita uma parte ou uma lista de capítulos (D-158) |
| `selecao` | Ler | o capítulo da tela e o texto selecionado, se é de um livro liberado |
| `comentar` | Sugerir | põe notas de margem, sem mudar o texto (D-158) |
| `comentarios` | Ler | os comentários da margem de um capítulo, com as respostas (D-159) |
| `retirar` | Sugerir | tira o que a própria IA pôs e a pessoa ainda não respondeu (D-159) |
| `decisoes` | Ler | o que espera, com os ids, e o que a pessoa aceitou ou recusou nesta sessão (D-158, D-159) |
| `mudar_paragrafos` | Ler e escrever | troca, acrescenta e apaga parágrafos de um capítulo |

**Fica de fora por enquanto:** criar, mover, renomear e apagar capítulos, e as notas, as batidas, os rascunhos e os comentários. Cada um pode vir depois, com a própria decisão. **Apagar um capítulo não deve vir.**

## A escrita

Usa o caminho do telefone (D-133), que já existe e foi medido:

1. **A IA diz o que leu.** Cada troca leva o texto que o parágrafo tinha. Se você o mudou nesse meio-tempo, a troca é recusada, e a IA tem de ler de novo. Nada seu é escrito por cima.
2. **O Quill espera uma pausa** de 3 s na sua digitação.
3. **Guarda uma versão:** "Antes da IA", uma por capítulo e por sessão de escrita, como no telefone.
4. **O motor muda só os parágrafos pedidos,** num arquivo ao lado.
5. **O Quill confere o arquivo:** os parágrafos pedidos têm de ser os esperados, e os outros, iguais aos de antes. Senão, o capítulo não troca.
6. **O capítulo troca,** e a tela o recarrega.

**O que isso traz de limite:**
- **O Ctrl+Z não desfaz o que a IA escreveu,** e recarregar esvazia o desfazer daquele capítulo. A volta é pela versão guardada. É assim também com o telefone.
- **Os parágrafos com nota, link, imagem, marcador ou comentário, as tabelas e as listas** ficam travados: a IA lê, mas não muda.
- **Um capítulo com alterações por aceitar na Revisão** é só para ler.

**Os tetos (provisórios):** 200 parágrafos e 200 KB por chamada, e uma escrita de cada vez.

## Os riscos

| Risco | O que o plano faz | O que sobra |
|---|---|---|
| O texto vai para a nuvem | desligado por padrão, aviso, livro por livro, sinal na tela, lista do que foi lido | o que foi enviado não volta |
| Um texto colado no livro traz uma ordem escondida para a IA | ela só alcança os livros liberados, não apaga capítulos, e há a versão de antes | com a escrita liberada, ela pode obedecer e estragar um texto; a volta é pela versão |
| A IA escreve mal, ou demais | a base conferida, os tetos, a versão e o aviso | é preciso ler o que mudou |
| Outro programa seu se passa pela IA | a pasta do socket só abre para o seu usuário | um programa seu já pode ler os arquivos do livro direto |
| A IA tem acesso aos seus arquivos por outro caminho | nada: o Quill não controla | o Claude Code, por exemplo, pode abrir a pasta do livro se você deixar. **A licença do Quill não impede isso** |

## Quais IAs

| Programa | Funciona? | Situação |
|---|---|---|
| Claude Code | sim, com MCP local | testar primeiro |
| Aplicativo do Claude | sim, com MCP local; há versão para Linux | o lugar do arquivo de configuração no Linux não está na documentação que achei: conferir |
| LM Studio (modelo local) | sim, com MCP local desde a 0.3.17 | conferir o arquivo no Linux |
| VS Code e Cursor | devem funcionar, com MCP local | não testados |
| Gemini CLI | deve funcionar | não confirmei na documentação |
| ChatGPT | **não:** só aceita servidores na internet | pediria um túnel, que o Quill não vai abrir |

**O protocolo mudou:** a versão de 2026-07-28 tirou o aperto de mão inicial (`initialize`). Programas antigos ainda o usam, então o `psito-quill-mcp` tem de falar as duas formas. É a primeira sonda.

## As etapas

Cada uma termina com os testes verdes e para para o Francisco ver.

### Etapa 0 · As sondas, sem tocar no app
- O que o Claude Code e o aplicativo do Claude mandam ao abrir, com um servidor de mentira que só anota.
- Se os dois aceitam o programinha quando o Quill está fechado.
- Se uma nona aba cabe nas Preferências numa janela de 1366 px (hoje são oito).

### Etapa 1 · Ligar e avisar
A seção, o aviso, a licença por livro, o socket e o sinal na barra. Ainda sem ferramenta nenhuma.
- Dado o Quill recém-instalado, então a integração está desligada, e não há socket.
- Dado o aviso, quando não marco "Entendi", então ela não liga.
- Dada a integração ligada, quando a desligo, então a conexão cai na hora.
- Os textos em português e em inglês, pelo teclado e no leitor de tela, no Moderno e no Clássico.

### Etapa 2 · Ler
O `psito-quill-mcp` e as quatro ferramentas de leitura.
- Dado um livro em "Nada", quando a IA o pede, então a resposta não diz nem o título.
- Dado um capítulo com alterações não salvas, então ela lê o que está na tela.
- Dadas mensagens estragadas, enormes ou fora de ordem, então o Quill não trava nem cai.

**Já dá para usar daqui.** O Francisco experimenta numa cópia de um livro.

### Etapa 3 · Escrever
A licença "Ler e escrever", o `mudar_paragrafos`, a versão "Antes da IA" e o aviso depois de cada escrita. O que o telefone e a IA têm em comum sai do `phone_apply.dart` para uma peça só, com os testes do telefone passando sem mudar.
- Dado um livro em "Ler", quando a IA tenta escrever, então é recusada.
- Dado um parágrafo que eu mudei depois da leitura, então a troca dele é recusada, e o meu texto fica.
- Dado que estou digitando, então a escrita espera a pausa, e nenhuma letra se perde.
- Dada uma escrita, quando volto à versão "Antes da IA", então o capítulo é o de antes.

### Etapa 4 · Fechar
A integração com o LibreOffice de verdade, a memória e a velocidade (`tool/ab.py`; desligada, não pode custar nada que se note), o guia curto de como conectar, e as emendas no `DECISOES.md`, no `CLAUDE.md`, no `ARCHITECTURE.md` e no `PLANO.md`. O `privacy_test` ganha uma exceção só para o arquivo do socket local, e continua proibindo a rede no resto.

## Perguntas para o Francisco

A leitura foi feita com a proposta do plano na 1 (notas e batidas de fora). A 2 e a 3 são da escrita.

1. **"Ler" inclui as notas e as batidas?** O plano deixa de fora: elas costumam contar o fim da história, e muita gente não quer isso na nuvem. Para verificar coerência, porém, ajudam bastante.
2. **Respondida:** a escrita entra como alteração da Revisão.
3. **A licença de sugerir vale até desligar, ou só até fechar o Quill?** Feita da forma mais segura, até fechar. Pode mudar.
