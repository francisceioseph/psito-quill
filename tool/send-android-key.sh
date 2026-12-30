#!/bin/bash
# Guarda nos segredos do GitHub, como BOLSO_KEYSTORE, a chave que já assina o Quill
# de bolso neste computador, para o APK do CI atualizar o app já instalado. Rode uma
# vez só. A chave é a de testes do Android, com a senha pública dela: quem a protege
# é o segredo do GitHub e as permissões do arquivo.
# Uso: tool/send-android-key.sh
set -e

KEYSTORE="$HOME/.android/debug.keystore"
BACKUP="$HOME/psito-quill-bolso.keystore"

[ -e "$KEYSTORE" ] || {
    echo "Não achei $KEYSTORE." >&2
    exit 1
}
[ -e "$BACKUP" ] || (umask 077 && cp --no-preserve=mode "$KEYSTORE" "$BACKUP")
cmp -s "$KEYSTORE" "$BACKUP" || {
    echo "$BACKUP é outra chave: confira antes de enviar." >&2
    exit 1
}

base64 -w0 "$KEYSTORE" | gh secret set BOLSO_KEYSTORE --repo francisceioseph/psito-quill

echo "Chave enviada ao GitHub."
echo "Guarde uma cópia de $BACKUP fora deste computador: sem ela, o app não se atualiza mais."
