#!/usr/bin/env bash
# Compila o APK do Crowley Tool SEM Gradle: aapt2 + javac + d8 + zipalign + apksigner.
# Requer: JDK 17+, ANDROID_HOME com platforms/android-34 e build-tools/34.0.0.
# Uso:  KS_PASS='senha-do-keystore' bash build_apk.sh
#   O keystore fica em keystore/crowley.keystore (ou no caminho de $KS), fora do
#   Git. Na primeira vez ele e criado com a senha de KS_PASS. Guarde o keystore
#   e a senha em local privado: sao necessarios para atualizar o app instalado.
set -euo pipefail

HERE="$(cd "$(dirname "$0")" && pwd)"
ANDROID_HOME="${ANDROID_HOME:-$HOME/android-sdk}"
BT="$ANDROID_HOME/build-tools/34.0.0"
PLATFORM="$ANDROID_HOME/platforms/android-34/android.jar"
PKG_DIR="com/michaelmedellin/crowleytool"

if [ -z "${JAVA_HOME:-}" ]; then
  JDK="$(find "$HOME/tools/jdk" -maxdepth 1 -type d -name 'jdk-*' 2>/dev/null | head -1 || true)"
  [ -n "$JDK" ] && export JAVA_HOME="$JDK"
fi
export PATH="${JAVA_HOME:+$JAVA_HOME/bin:}$BT:$PATH"

for t in aapt2 javac d8 zipalign apksigner keytool java; do
  command -v "$t" >/dev/null 2>&1 || { echo "ERRO: '$t' nao encontrado (JAVA_HOME=$JAVA_HOME, ANDROID_HOME=$ANDROID_HOME)"; exit 1; }
done
[ -f "$PLATFORM" ] || { echo "ERRO: android.jar nao encontrado em $PLATFORM"; exit 1; }

cd "$HERE"
rm -rf build
mkdir -p build/gen build/classes build/dex build/apk

echo "[1/6] aapt2 compile (recursos)..."
aapt2 compile --dir res -o build/res.zip

echo "[2/6] aapt2 link (manifest + assets + R.java)..."
aapt2 link -o build/apk/base.apk \
  -I "$PLATFORM" \
  --manifest AndroidManifest.xml \
  -R build/res.zip \
  --java build/gen \
  -A assets \
  --auto-add-overlay

echo "[3/6] javac..."
javac -encoding UTF-8 -source 8 -target 8 -Xlint:-options \
  -bootclasspath "$PLATFORM" \
  -d build/classes \
  "build/gen/$PKG_DIR/R.java" \
  "src/$PKG_DIR/MainActivity.java"

echo "[4/6] d8 (dex)..."
CLASSES=$(find build/classes -name '*.class')
d8 --release --lib "$PLATFORM" --min-api 24 --output build/dex $CLASSES

echo "[5/6] montando APK + zipalign..."
cp build/apk/base.apk build/apk/unaligned.apk
( cd build/dex && jar uf ../apk/unaligned.apk classes.dex )
zipalign -f 4 build/apk/unaligned.apk build/apk/aligned.apk

echo "[6/6] assinando..."
KS="${KS:-keystore/crowley.keystore}"
KS_ALIAS="${KS_ALIAS:-crowley}"
: "${KS_PASS:?Defina KS_PASS com a senha do keystore (ex.: KS_PASS='sua-senha' bash build_apk.sh)}"
mkdir -p "$(dirname "$KS")"
if [ ! -f "$KS" ]; then
  keytool -genkeypair -keystore "$KS" -alias "$KS_ALIAS" -storepass "$KS_PASS" -keypass "$KS_PASS" \
    -dname "CN=Michael Medellin, O=Crowley Tool, C=BR" -keyalg RSA -keysize 2048 -validity 10000 \
    -storetype PKCS12 >/dev/null 2>&1
fi
apksigner sign --ks "$KS" --ks-pass "pass:$KS_PASS" --key-pass "pass:$KS_PASS" \
  --ks-key-alias "$KS_ALIAS" --out CrowleyTool.apk build/apk/aligned.apk
apksigner verify --verbose CrowleyTool.apk | head -8
ls -la CrowleyTool.apk
echo "APK_OK: $HERE/CrowleyTool.apk"
