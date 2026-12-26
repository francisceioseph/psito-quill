# O Quill de bolso

O app Android do Psito Quill: leva uma cópia do livro para reler e escrever longe do computador. O plano é o `docs/BOLSO-PLANO.md`.

O livro chega de dois jeitos:

- **Pareado com o computador** (D-129): no Psito Quill, com o livro aberto, escolha Compartilhar, "Levar para o telefone…" (D-130), e leia o código QR no app, em "Ler o código QR" (D-135), ou com a câmera do telefone. Com os dois na mesma rede, o que mudou vai e vem sozinho, também com o app fechado (D-134; há uma chave para desligar).
- **À mão:** copie a pasta `.psitobook` para o telefone e escolha-a em "Abrir uma pasta do telefone". O app guarda uma cópia, só para ler, e não mexe na pasta escolhida.

Com o app aberto, a mudança chega em segundos dos dois lados (D-137), e o livro aparece com as fontes e os estilos dele (D-136): as fontes vêm do seu computador, só as que permitem cópia, e nada é baixado da internet. As do app (`assets/fontes/`) são livres, com a licença no `OFL.txt`.

Num livro que veio do computador, dá para mudar a sinopse, o status e as batidas, criar rascunhos e escrever nos capítulos e nas notas (D-132, D-133). Um parágrafo com nota de rodapé, link, lista, imagem ou tabela aparece com um cadeado: só se muda no computador. Quem junta as mudanças é o computador; se os dois mexeram no mesmo ponto, fica o de lá, e o que se escreveu aqui não se perde.

As permissões são a de rede, usada só para falar com o computador pareado, na rede local, a de saber se há Wi-Fi e a de continuar depois de religar o telefone. O Android não pergunta nenhuma delas. A da câmera ele pergunta, só ao ler o código QR; nenhuma imagem se guarda.

    flutter test
    flutter run
