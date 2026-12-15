#!/usr/bin/env bash
# Android emülatöründe deneme APK'sını kurar, oyunu açar, başkomiser özelliklerini seçip vakayı başlatır
# ve her adımda ekran görüntüsü alır. Oyun çökerse ya da betik hatası verirse iş başarısız olur.
set -uo pipefail
PKG=com.sonifade.oyun
OUT=emulator
mkdir -p "$OUT"

shot() { adb exec-out screencap -p > "$OUT/$1.png"; echo "Ekran görüntüsü: $1"; }
# Kısa bir basılı tutma: anlık dokunuştan daha güvenilir algılanır.
tap() { adb shell input touchscreen swipe "$1" "$2" "$1" "$2" 120; sleep 2; }

adb wait-for-device
ls -la build || true
adb install -r build/SonIfade-deneme.apk || { echo "::error::APK kurulamadı"; exit 1; }
# Emülatör açılıştan sonra bir süre çok yoğun çalışır; sistemin oturmasını bekle.
sleep 30
adb shell input keyevent KEYCODE_HOME
# Tam ekran modunun ilk açılıştaki "kaydırarak çıkın" bilgi balonu ilk dokunuşları yutar; kapat.
adb shell settings put secure immersive_mode_confirmations confirmed || true
ACT=$(adb shell cmd package resolve-activity --brief -c android.intent.category.LAUNCHER "$PKG" | tail -1 | tr -d '\r')
echo "Başlatılacak etkinlik: $ACT"
adb logcat -c

# Oyunu aç; sistem yoğunluktan açılışı kaçırırsa en çok 3 kez dene.
for attempt in 1 2 3; do
  adb shell am start -W -n "$ACT" || true
  for i in $(seq 1 45); do
    if adb logcat -d | grep -q "SON_IFADE_HAZIR"; then break 2; fi
    sleep 2
  done
  echo "Açılış denemesi $attempt sonuçsuz, yeniden deneniyor"
  adb shell am force-stop "$PKG"
done
sleep 3
shot 01-acilis

if ! adb logcat -d | grep -q "SON_IFADE_HAZIR"; then
  adb logcat -d > "$OUT/logcat.txt"
  echo "::error::Oyun açılmadı (SON_IFADE_HAZIR işareti günlükte yok)"; exit 1
fi
adb logcat -d | grep "SON_IFADE_HAZIR"

# Ekran boyutundan dokunma noktalarını hesapla (oyun 720 piksel yüksekliğe göre ölçeklenir).
read -r W H < <(adb shell wm size | grep -oE "[0-9]+x[0-9]+" | tail -1 | tr 'x' ' ')
if [ "$W" -lt "$H" ]; then t=$W; W=$H; H=$t; fi
read -r X Y1 Y2 YS < <(python3 -c "
s=$H/720; vw=$W/s
print(int(vw/2*s), int(210*s), int(310*s), int(658*s))")
echo "Ekran ${W}x${H}; dokunma x=$X, y=$Y1/$Y2/$YS"

tap 40 "$((H / 2))"   # boş bir yere dokun (kalan bir bilgi balonu varsa kapansın)
tap "$X" "$Y1"   # Konuşturma
tap "$X" "$Y2"   # Otorite
shot 02-ozellikler-secildi
tap "$X" "$YS"   # Göreve başla
sleep 4
shot 03-brifing
for i in 1 2 3 4 5 6 7 8; do tap "$X" "$((H - 60))"; done   # brifingi geç
sleep 3
shot 04-olay-yeri

adb logcat -d > "$OUT/logcat.txt"
grep -E "godot|SON_IFADE" "$OUT/logcat.txt" | tail -60 > "$OUT/godot-gunlugu.txt" || true
grep -E "SON_IFADE" "$OUT/logcat.txt" || true

if ! adb shell pidof "$PKG" > /dev/null; then
  echo "::error::Oyun kapandı ya da çöktü"; cat "$OUT/godot-gunlugu.txt"; exit 1
fi
if grep -E "SCRIPT ERROR|Parse Error|FATAL EXCEPTION" "$OUT/logcat.txt"; then
  echo "::error::Günlükte hata var"; exit 1
fi
if grep -q "SON_IFADE_VAKA_BASLADI" "$OUT/logcat.txt"; then
  grep "SON_IFADE_VAKA_BASLADI" "$OUT/logcat.txt"
  echo "Vaka emülatörde dokunmatik girişle başlatıldı."
else
  echo "::warning::Dokunarak vaka başlatılamadı (dokunma noktası tutmamış olabilir); ekran görüntülerine bakın."
fi
echo "Oyun emülatörde açıldı ve çalışıyor."
