#!/usr/bin/env bash
# Godot düzenleyici ayarlarına Android SDK ve Java yollarını ve hata ayıklama anahtarını yazar.
set -euo pipefail
ANDROID_SDK="${ANDROID_HOME:-${ANDROID_SDK_ROOT:-}}"
test -n "$ANDROID_SDK" || { echo "ANDROID_HOME tanımlı değil"; exit 1; }
test -n "${JAVA_HOME:-}" || { echo "JAVA_HOME tanımlı değil"; exit 1; }

# Hata ayıklama (deneme) anahtarı: yalnızca deneme APK'sını imzalamak içindir, gizli değildir.
KEYDIR="$HOME/.local/share/godot/keystores"
mkdir -p "$KEYDIR"
if [ ! -f "$KEYDIR/debug.keystore" ]; then
  keytool -genkeypair -v -keystore "$KEYDIR/debug.keystore" -storepass android -keypass android \
    -alias androiddebugkey -keyalg RSA -keysize 2048 -validity 10000 \
    -dname "CN=Android Debug,O=Android,C=US" > /dev/null 2>&1
fi

# Ayar dosyasını oluşturmak için düzenleyiciyi bir kez açıp kapat.
godot --headless --editor --quit > /dev/null 2>&1 || true
SETTINGS=$(ls "$HOME"/.config/godot/editor_settings-*.tres | head -1)
test -f "$SETTINGS" || { echo "Godot düzenleyici ayar dosyası bulunamadı"; exit 1; }

# Var olan satırları sil, doğrularını ekle.
sed -i -E '/^export\/android\/(android_sdk_path|java_sdk_path|debug_keystore|debug_keystore_user|debug_keystore_pass) =/d' "$SETTINGS"
cat >> "$SETTINGS" <<CFG
export/android/android_sdk_path = "$ANDROID_SDK"
export/android/java_sdk_path = "$JAVA_HOME"
export/android/debug_keystore = "$KEYDIR/debug.keystore"
export/android/debug_keystore_user = "androiddebugkey"
export/android/debug_keystore_pass = "android"
CFG
grep "export/android" "$SETTINGS"
