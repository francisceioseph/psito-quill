#!/bin/bash
# Gera o APK do Quill de bolso e confere quem o assinou. A chave é a do
# BOLSO_KEYSTORE_FILE (no CI) ou a deste computador (~/.android/debug.keystore).
# Uso: tool/build-apk.sh [saída.apk]
set -e

cd "$(dirname "$0")/.."

# A impressão da chave de sempre (é pública, vai em todo APK). Com outra, o
# Android recusa a atualização, e desinstalar apaga o que ainda não foi ao
# computador.
KEY=5d054ffe39320f3187973d4bcd8b212a354bcc8303681541d4fb160052ecdaae

OUT="${1:-build/apk/quill-de-bolso.apk}"
SDK="${ANDROID_HOME:-$HOME/Android/Sdk}"
# O apksigner procura o java no PATH.
[ -n "$JAVA_HOME" ] || JAVA_HOME="$HOME/Android/jdk"
export PATH="$PATH:$JAVA_HOME/bin"

(
    cd apps/bolso
    flutter pub get
    flutter build apk --release --target-platform android-arm64,android-arm
)
APK=apps/bolso/build/app/outputs/flutter-apk/app-release.apk

SIGNER="$(ls -d "$SDK"/build-tools/*/apksigner | sort -V | tail -1)"
CERTS="$("$SIGNER" verify --print-certs "$APK")"
grep -q "SHA-256 digest: $KEY" <<< "$CERTS" || {
    echo "O APK não saiu com a chave de sempre: não o distribua." >&2
    exit 1
}

mkdir -p "$(dirname "$OUT")"
cp "$APK" "$OUT"
echo "$OUT"
