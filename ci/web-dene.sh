#!/usr/bin/env bash
# build/web içindeki web sürümünü yerel sunucuda, ekransız Chrome ile açar. Oyun açılış ekranına ulaşınca
# "SON_IFADE_HAZIR" yazar; 90 saniyede yazmazsa ya da betik hatası olursa iş kırmızı olur.
set -euo pipefail
: "${CHROME:=google-chrome}"
KLASOR="${1:-build/web}"
PORT=8123
GUNLUK="$(mktemp)"
PROFIL="$(mktemp -d)"
python3 -m http.server "$PORT" --bind 127.0.0.1 --directory "$KLASOR" > /dev/null 2>&1 &
SUNUCU=$!
sleep 1
"$CHROME" --headless=new --no-sandbox --user-data-dir="$PROFIL" --no-first-run --window-size=640,360 \
  --use-angle=swiftshader --enable-unsafe-swiftshader --enable-logging=stderr \
  "http://127.0.0.1:$PORT/index.html" > "$GUNLUK" 2>&1 &
TARAYICI=$!
trap 'kill "$TARAYICI" "$SUNUCU" 2>/dev/null || true' EXIT
for _ in $(seq 90); do
  grep -q SON_IFADE_HAZIR "$GUNLUK" && break
  sleep 1
done
grep CONSOLE "$GUNLUK" | grep -v "GPU stall" | head -30 || true
if grep -qE "SCRIPT ERROR|Parse Error" "$GUNLUK"; then
  echo "::error::Web sürümünde betik hatası var"; exit 1
fi
grep -q SON_IFADE_HAZIR "$GUNLUK" || { echo "::error::Web sürümü tarayıcıda açılmadı"; tail -20 "$GUNLUK"; exit 1; }
echo "Web sürümü tarayıcıda açıldı."
