#!/bin/bash
# Compila y firma HuchaLoca.apk. Uso: android/compilar.sh ruta/hucha.keystore
set -e; KS="$(realpath "$1")"; cd "$(dirname "$0")"; J=/usr/lib/android-sdk/platforms/android-23/android.jar; B=../build; rm -rf $B; mkdir -p $B/cl $B/assets
cp ../juego/index.html ../juego/version.json $B/assets/
javac -nowarn -source 8 -target 8 -encoding UTF-8 -bootclasspath $J -d $B/cl src/com/marc/huchaloca/*.java
dalvik-exchange --dex --min-sdk-version=24 --output=$B/classes.dex $B/cl
aapt package -f -M AndroidManifest.xml -S res -A $B/assets -I $J -F $B/a.apk
(cd $B && aapt add a.apk classes.dex >/dev/null); zipalign -f 4 $B/a.apk $B/b.apk
apksigner sign --ks "$KS" --ks-pass pass:huchaloca --out ../HuchaLoca.apk $B/b.apk
apksigner verify --verbose ../HuchaLoca.apk | head -4
