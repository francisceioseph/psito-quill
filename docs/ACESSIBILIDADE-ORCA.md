# Roteiro do Orca

Para executar à mão, com o Orca ligado (`orca` ou Super+Alt+S no GNOME). Os testes conferem os nomes e as dicas, não o que o Orca fala: este roteiro cobre essa parte. Marque cada linha com **ok**, **estranho** (e o que falou) ou **mudo**.

Antes: abra o Quill pelo terminal (`psito-quill`), com um capítulo qualquer.

| Tela | O que fazer | O Orca deve falar |
|---|---|---|
| Janelinha de inicialização | abrir o app | nada obrigatório (não toma o foco; some em menos de 1 s) |
| Tela inicial | Tab pelos botões | o nome de cada botão ("Novo documento", "Abrir"...), e o papel (botão) |
| Documento | digitar uma frase e mover o cursor com as setas | o parágrafo do cursor ao mudar de linha (D-067); a posição |
| Faixa | Tab e setas pelos botões | o nome e a dica; os de cor dizem a cor atual |
| Menus do Clássico | Alt+letra, setas | o nome de cada item, "indisponível" nos desligados, e o atalho |
| Localizar (Ctrl+F) | digitar e Enter | o campo, a contagem de resultados (região viva) |
| Fichário | setas na árvore | o título, o estado, "expandido" ou "recolhido" |
| Inserir tabela | setas na grade | "Inserir tabela, 3 por 2", mudando a cada seta (região viva) |
| Preferências | Tab pelos campos | o nome, o valor e o papel de cada um |
| Salvar como | abrir | a janela do sistema fala por si; conferir que o foco volta ao documento |
| Aviso de erro | provocar um (abrir um arquivo ilegível) | o texto do erro, lido ao aparecer |

Quando terminar, passe o resultado: o que for **estranho** ou **mudo** vira uma linha de conserto na `ACESSIBILIDADE.md`.
