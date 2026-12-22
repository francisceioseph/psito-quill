# Etapa 14 dos ajustes: o dia de quem escreve um livro longo

22/12/2026, sobre a v0.29.1 (`dfb3683`). Pedido do Francisco: uma análise cética, com olho de UI/UX; os logs de diagnóstico; e a lista de melhorias por ROI, já em execução.

## Como foi olhado

Um livro inventado de três partes e 42 capítulos, com títulos longos, status, rótulos, batidas, dois rascunhos, uma Bíblia fixa e sete notas (`test/support/writer_book.dart`), aberto no **capítulo 17**, não no 1. O Flutter desenha as telas em PNG, a 1366 × 768, no Claro, no Escuro, no Clássico 97 e no Clássico escuro (`writer_screens_test`, `build/telas/`), sem capturar a tela de ninguém.

**O limite:** nas telas, o motor é o falso, então a página sai em branco. O que é do texto (a digitação, o cursor, o salvar) se prova na integração, com o LibreOffice de verdade.

## O que já está bom, e não se mexe

A aba que guarda o lugar, a recuperação depois de uma queda, os instantâneos, a busca no livro, a Ficha com "Aparece em", o zen com a meta, e a paridade de comandos entre o Moderno e o Clássico.

## A lista, por ROI

O ganho é para quem abre o livro todo dia; o custo é o de fazer e provar aqui.

| # | Achado | Ganho | Custo | Estado |
|---|---|---|---|---|
| U1 | **O livro abre sempre no capítulo 1.** Quem está no 31 procura o lugar toda vez | muito alto, todo dia | baixo | feito (`BookPlaces`); com o motor real, volta ao ponto, com o cursor à vista |
| U2 | **O fichário não mostra o capítulo da tela.** Com o 17 aberto, a lista para no 6 | muito alto, a cada troca | baixo | feito |
| U3 | **As seções de baixo abertas e vazias.** Em 768 px, os Rascunhos e as Notas mostram zero linhas ou meia linha, e o manuscrito fica com 6 de 45 | alto | baixo | feito (os Rascunhos, a Referência, as Notas e as Versões começam fechados, com a contagem) |
| U4 | **Não há "capítulo seguinte" nem "anterior"** | alto | baixo | feito (Alt+Page Up e Alt+Page Down, e no menu Livro) |
| U5 | **O Esc não fecha o Compilar** (nem outra janela sem fechar por fora) | médio, e é acessibilidade | mínimo | feito (no `WDialog`: vale para todas) |
| U6 | **Letra escura sobre o azul** na linha escolhida da paleta, no Clássico | médio, e é acessibilidade | mínimo | feito |
| U7 | **A barra de status mostra o caminho do arquivo** e corta o resto; num livro, o caminho não diz nada | alto | baixo | feito ("Livro — Capítulo"; o caminho na dica) |
| U8 | **O Formatar ao lado da cortiça e do Roteiro**, onde não há texto para formatar, toma 380 px | alto | baixo | feito |
| U9 | **A cortiça e o Roteiro abrem no capítulo 1**, não no da tela | alto | baixo | feito |
| U10 | **A paleta vazia lista "2 colunas, 3 colunas…"** em vez dos documentos do livro | médio | baixo | feito (os seis vizinhos do capítulo da tela) |
| U11 | **O texto da batida cortado em uma linha** no Roteiro: o plano não se lê | médio | mínimo | feito (até quatro linhas) |
| U12 | **"Comentário/s"** quebra no trilho do Moderno | baixo, sempre à vista | mínimo | feito |
| U13 | **Números sem milhar e sem separação** no fichário ("2/5 3212") | médio | mínimo | feito |
| U14 | **O trilho direito marca "Texto"** com a Ficha ou as Batidas abertas | baixo | mínimo | feito |
| U15 | **Substituir no livro inteiro** (o nome de um personagem). Hoje o "No livro" acha, mas o "Substituir todas" só troca no capítulo da tela | muito alto, raro | alto | feito (D-120); 21 capítulos em 3,5 s, com o motor real |
| U16 | **Os cartões da cortiça** vazios por dentro: 4 de 42 por tela | médio | médio | feito |

Fora da lista: as animações, um tema novo e tudo o que o plano já deixa para a Fase 5.

## Achados no caminho

- **Fechar o livro deixava abertas as abas de rascunho, de referência e de nota** (um defeito antigo): a Bíblia fixa ficava na tela sem o livro. O `closeBook` agora fecha todas.
- **O motor real pegou o que o falso não pega:** ao reabrir, o cursor voltava ao ponto, mas a página ficava no topo, porque o cursor chega antes de a vista ter medidas. Resolvido com o `takeOpenedAtPlace`.
- **O botão "Substituir todas" enganava:** com "No livro" ligado, ele trocava só no capítulo da tela. Agora ele diz onde troca.

## Como se confere

- `test/unit/book_places_test.dart`, `book_replacer_test.dart`, `diagnostic_log_test.dart` e `test/widget/etapa14_test.dart`;
- `integration_test/writer_day_test.dart`: 42 capítulos no LibreOffice de verdade, do reabrir à troca no livro;
- `flutter test --run-skipped --tags telas`: desenha as telas dos quatro temas em `build/telas/`.

## A medida (22/12/2026, contra o `dfb3683`, mediana de 3)

| Etapa | Anônima antes | Anônima agora |
|---|---|---|
| Motor ligado | 120,1 MB | 120,3 MB |
| Com o capítulo de 30 páginas | 244,2 MB | 247,5 MB |
| Depois de rolar | 249,7 MB | 250,2 MB |
| Depois de digitar | 257,3 MB | 258,3 MB |

Abrir: 1135 ms antes, 1059 agora. Da tecla ao ladrilho (p95): 8,1 ms antes, 9,2 agora. Rolar: 59,5 quadros por segundo nos dois. A medida é com um capítulo solto e o registro desligado; um livro longo aberto não foi comparado.
