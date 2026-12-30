# Quill de bolso: estudo de UI e UX

De 26/12/2026, sobre a versão 0.8.0. É um estudo com uma proposta. As cinco etapas (seção 6) estão construídas desde o mesmo dia, na 0.10.0, e a seção 2 descreve o app de antes delas. As telas e o protótipo estão no Claude Design, no quadro "Quill de bolso: estudo de UI e UX" (<https://claude.ai/artifact/9UZ19XBx9RSDDJcyf2bN3o>, privado).

**Como foi feito.** O app foi percorrido no emulador, com um livro de mentira, contando os toques. Os outros apps foram vistos pela documentação e por resenhas, não em uso. Falta o teste com uma pessoa e um telefone de verdade.

## 1. O que o telefone é

O computador é onde o livro se faz. O telefone serve para **continuar**, **anotar** e **revisar**. Uma função entra se serve a uma dessas três; o que pede tela grande ou o LibreOffice fica no computador.

## 2. O app hoje

| # | Achado | Peso |
|---|---|---|
| 1 | Ler e escrever são duas telas. Do app aberto até voltar a escrever são 4 toques: livro, capítulo, lápis, parágrafo | Alto |
| 2 | Ao passar de uma para a outra, o texto muda de margem e de altura | Alto |
| 3 | Guardar uma ideia: 4 toques e um título obrigatório, numa aba chamada "Outros" | Alto |
| 4 | Não há busca | Alto |
| 5 | O app abre na estante mesmo com um livro só. "Continuar lendo" só aparece depois de entrar no livro | Médio |
| 6 | "No computador" e "Atualizado às" ficam sempre à vista, mesmo com tudo certo | Médio |
| 7 | Texto justificado, sem hifenização, numa coluna estreita: abre buracos entre as palavras | Médio |
| 8 | O rótulo do capítulo é só uma bolinha de cor, sem nome | Médio (acessibilidade) |
| 9 | O lápis flutuante cobre o texto | Médio |
| 10 | Na escrita, nada diz quanto já se escreveu | Médio |
| 11 | Capítulo vazio aparece com "1 palavra": em português, o `=1` do plural também pega o zero | Defeito pequeno |

O que já é bom e fica: o parear, as fontes e os estilos do livro, o desfazer, a folha do plano, e nenhum texto perdido.

## 3. Os outros apps

| App | O que levar | O que não levar |
|---|---|---|
| Google Docs | Anunciou em 2023 que abre já em edição | A conta e a nuvem |
| Scrivener (iOS) | A barra de escrita com o que o escritor usa | A cortiça (lá também só existe no iPad) |
| Ulysses | A contagem ao lado do texto | |
| iA Writer (saiu do Android) | O foco no parágrafo, como opção | |
| Novelist (Android) | O histórico de versões | As muitas telas |
| Obsidian | A captura rápida, com widget | |

O espaço do Quill entre eles: um app Android de livro longo que mostra o livro com os estilos do computador e sincroniza sozinho, sem conta e sem nuvem.

## 4. Os princípios

Jony Ive descreve a simplicidade como pôr ordem na complexidade, e o iOS 7 tinha três princípios: deferência, clareza e profundidade. Aqui viram regras que dá para conferir:

1. **O app cede a vez ao texto.** Ao rolar, os botões somem; voltam ao rolar para trás. Com o leitor de tela ligado, eles não somem.
2. **Uma página, não duas.** Tocar no texto escreve ali. Nenhuma linha acima do cursor sai do lugar.
3. **Silêncio quando está tudo bem.** A sincronização só fala se algo precisa da pessoa. Quem quer conferir acha em Computador.
4. **Cada letra diz de quem é.** O que é do livro usa a fonte do livro; o que é do app usa a do Android.
5. **O que se usa fica no polegar.** Navegar, buscar e anotar embaixo.
6. **Cuidado no que quase ninguém vê.** Estado com forma e nome, alvo de 44 pontos ou mais, contraste AA.

## 5. As funções do computador

| Função | Decisão | Por quê |
|---|---|---|
| Buscar no livro | Primeiro | O texto já está no telefone |
| Nota ou ideia rápida | Primeiro | É o caso mais próprio do telefone |
| Metas e contagem | Primeiro | A conta mora no pacote comum (`goals.dart`); o `metas.json` ainda não vai para o telefone |
| Foco no parágrafo (do zen) | Junto das metas, como opção | Barato |
| Comentários | Depois | Pede um tipo novo de mudança e o motor para gravar |
| Versões do capítulo | Depois | Só listar, comparar e pedir a volta; quem troca é o computador |
| Sinônimos | Talvez | Medir o peso do dicionário antes |
| Cortiça, compilar, página, criar estilos, tabelas, referências | Não | Tela grande ou motor |

## 6. As etapas

Cada uma sai sozinha num APK.

| Etapa | O que entra | Hoje | Pronta quando |
|---|---|---|---|
| **U1. Uma página só** (feita, D-139) | `reader_page` e `writer_page` viram uma tela; barras que somem; texto à esquerda, com a opção de seguir o livro; silêncio na sincronização; o plural | 4 toques até voltar a escrever | 3 toques (2 com a U2), e um teste prova que o texto não anda ao abrir o campo |
| **U2. O livro é a entrada** (feita, D-140) | Abre no último livro, com "Continuar em"; rascunhos na mesma lista; estados com forma e nome; fim de "Outros" | 2 toques até o último capítulo | 1 toque |
| **U3. Anotar e buscar** (feita, D-140) | O botão de anotar, sem título obrigatório; a busca no manuscrito, nas notas e nas batidas; o widget do Android | 4 toques e um título; sem busca | 2 toques; busca em menos de 1 s num livro de 42 capítulos |
| **U4. Quanto escrevi** (feita, D-141) | As palavras de agora e as de hoje; o foco no parágrafo | Não mostra | A conta bate com a do computador |
| **U5. Revisar** (feita, D-142) | Comentários (ler, responder, resolver) e versões | Não mostra | Nenhum comentário se perde com a conexão cortada em cada ponto |
| **Revisão** (feita, D-161) | Aceitar, rejeitar e editar sugestões; criar, editar e apagar comentários | Não mostra | A conferência do computador: nada muda além do que se decidiu |

A U1 a U3 mudam quase só o telefone; criar uma nota pede uma mudança nova no protocolo. A U4 e a U5 mudam também o computador.

**Riscos.**
- Na U1, um toque sem querer abre o teclado: tocar com as barras escondidas só as mostra, e tocar com elas à vista escreve. Isso soma um toque para quem estava rolando, e precisa ser sentido num telefone de verdade. (No protótipo, tocar no texto sempre escreve.)
- O parágrafo travado (nota, link, imagem) continua com o cadeado e o motivo.
- O texto à esquerda contraria o estilo do livro: por isso é uma opção, e nada muda no arquivo.

## 7. A avaliação da proposta

O protótipo foi conferido por teste: continuar, escrever (com a pontuação automática), anotar, buscar, marcar uma batida e as barras que somem. A conferência corrigiu a contagem negativa e o aviso que cobria a ideia recém-guardada.

**O que o protótipo não responde:** se o teclado real deixa o texto parado, se a barra de seis botões é demais e se as pessoas acham o toque para escrever. São perguntas para um telefone de verdade, na U1.

## Fontes

- Google Docs: [9to5Google](https://9to5google.com/2023/07/07/google-docs-edit-mode-android/)
- Scrivener: [cortiça e compilar](https://www.literatureandlatte.com/blog/compile-scrivener-projects-on-ipad-and-iphone), [o espaço do fichário](https://forum.literatureandlatte.com/t/ios-and-ipad-os-app/143803)
- Ulysses: [Macworld](https://www.macworld.com/article/227534/ulysses-for-iphone-review-anything-but-a-plain-text-editor.html)
- iA Writer: [ajustes](https://ia.net/writer/support/basics/settings/settings-ipados), [Wikipedia](https://en.wikipedia.org/wiki/IA_Writer)
- Novelist: [Google Play](https://play.google.com/store/apps/details?id=it.returntrue.novelist&hl=en_AU)
- Obsidian: [versão 1.16](https://obsidian.md/changelog/2026-12-22-mobile-v1.16.2/)
- Jony Ive: [TechCrunch, 2013](https://techcrunch.com/2013/06/11/jony-ives-debutes-ios-7-bringing-order-to-complexity/amp/); [os três princípios do iOS 7](https://www.creativebloq.com/apple/designers-need-know-ios7-6133221)
- Polegar: [Smashing Magazine](https://www.smashingmagazine.com/2016/09/the-thumb-zone-designing-for-mobile-users)
- Texto justificado: [Stanford](https://uit.stanford.edu/accessibility/learn-about/typography/justify)
