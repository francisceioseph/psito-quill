#!/bin/bash
# Monta a página do Quill (site/, D-163) com as versões de agora. O CI a publica no
# GitHub Pages, ao lado dos repositórios APT e DNF.
# Uso: tool/build-site.sh <pasta de saída> <versão do Quill> <versão do bolso> <bytes do APK>
set -e
cd "$(dirname "$0")/.."

[ $# -eq 4 ] || {
    echo "Uso: $0 <pasta de saída> <versão do Quill> <versão do bolso> <bytes do APK>" >&2
    exit 1
}
OUT="$1"
for v in "$2" "$3"; do
    [[ $v =~ ^[0-9]+\.[0-9]+\.[0-9]+$ ]] || { echo "Versão inválida: '$v'" >&2; exit 1; }
done
[[ $4 =~ ^[0-9]+$ ]] || { echo "Tamanho inválido: '$4'" >&2; exit 1; }

APK="https://github.com/francisceioseph/psito-quill/releases/download/bolso-v$3/quill-de-bolso-$3.apk"
MB=$((($4 + 500000) / 1000000))

mkdir -p "$OUT"
cp -r site/. "$OUT/"
sed -i -e "s|@VERSAO@|$2|g" -e "s|@BOLSO@|$3|g" -e "s|@APK@|$APK|g" -e "s|@APK_MB@|$MB|g" \
    "$OUT/index.html" "$OUT/android/index.html"
if grep -nE '@[A-Z_]+@' "$OUT/index.html" "$OUT/android/index.html"; then
    echo "Sobrou uma marca sem valor." >&2
    exit 1
fi
