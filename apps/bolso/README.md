# O Quill de bolso

O app Android do Psito Quill: leva uma cópia do livro para reler longe do computador. O plano é o `docs/BOLSO-PLANO.md`.

Hoje ele só lê. O livro chega de dois jeitos:

- **Pareado com o computador** (D-129): no Psito Quill, com o livro aberto, escolha Compartilhar, "Levar para o telefone…" (D-130), e aponte a câmera para o código QR. Com o app aberto e os dois na mesma rede, o que mudou vem sozinho.
- **À mão:** copie a pasta `.psitobook` para o telefone e escolha-a em "Abrir uma pasta do telefone". O app guarda uma cópia e não mexe na pasta escolhida.

A única permissão é a de rede, usada só para falar com o computador pareado, na rede local.

    flutter test
    flutter run
