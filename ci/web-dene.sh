#!/usr/bin/env bash
# Web sürümünü ekransız Chrome ile açar. Oyun açılış ekranına ulaşınca "SON_IFADE_HAZIR" yazar;
# SURE saniyede yazmazsa ya da betik hatası olursa iş kırmızı olur.
#
# Kullanım: ci/web-dene.sh [klasör ya da https://adres/] [paket]
#   klasör: varsayılan build/web, yerel sunucudan açılır. paket: index (bilgisayar) ya da telefon.
set -euo pipefail
: "${CHROME:=google-chrome}" "${SURE:=150}"
KAYNAK="${1:-build/web}"
PAKET="${2:-index}"
PORT=8123
GUNLUK="$(mktemp)"
PROFIL="$(mktemp -d)"
SURECLER=()
trap 'kill "${SURECLER[@]}" 2>/dev/null || true' EXIT
if [[ "$KAYNAK" == http* ]]; then
  ADRES="${KAYNAK%/}/"
else
  python3 -m http.server "$PORT" --bind 127.0.0.1 --directory "$KAYNAK" > /dev/null 2>&1 &
  SURECLER+=($!)
  ADRES="http://127.0.0.1:$PORT/"
  sleep 1
fi
"$CHROME" --headless=new --no-sandbox --user-data-dir="$PROFIL" --no-first-run --window-size=640,360 \
  --use-angle=swiftshader --enable-unsafe-swiftshader --enable-logging=stderr \
  "${ADRES}index.html?paket=$PAKET" > "$GUNLUK" 2>&1 &
SURECLER+=($!)
for _ in $(seq "$SURE"); do
  grep -q SON_IFADE_HAZIR "$GUNLUK" && break
  sleep 1
done
grep -a CONSOLE "$GUNLUK" | grep -av "GPU stall" | head -30 || true
if grep -qE "SCRIPT ERROR|Parse Error" "$GUNLUK"; then
  echo "::error::Web sürümünde betik hatası var ($PAKET)"; exit 1
fi
grep -q SON_IFADE_HAZIR "$GUNLUK" || { echo "::error::Web sürümü tarayıcıda açılmadı ($PAKET)"; tail -20 "$GUNLUK"; exit 1; }
echo "Web sürümü tarayıcıda açıldı ($PAKET): $ADRES"
