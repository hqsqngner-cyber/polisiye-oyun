#!/usr/bin/env bash
# Android emülatöründe deneme APK'sını kurar ve iki aşamada dener:
#  1. Dokunarak: oyunu açar, iki başkomiser özelliği seçip vakayı başlatır, brifingi geçer, şehirde ekran görüntüsü alır.
#  2. Deneme turu: uygulama klasörüne "demo_tour" dosyası koyup oyunu yeniden açar; oyun kendiliğinden
#     yüz yüze konuşma, ekip aracıyla gitme, büroda numara isteme, telefonla arama ve harita adımlarını oynar.
#     Her adımda (günlükteki SON_IFADE_TUR işaretinde) ekran görüntüsü alınır.
# Oyun çökerse ya da betik hatası verirse iş başarısız olur.
set -uo pipefail
PKG=com.sonifade.oyun
OUT=emulator
mkdir -p "$OUT"

shot() { adb exec-out screencap -p > "$OUT/$1.png"; echo "Ekran görüntüsü: $1"; }
# Kısa bir basılı tutma: anlık dokunuştan daha güvenilir algılanır.
tap() { adb shell input touchscreen swipe "$1" "$2" "$1" "$2" 120; sleep 2; }

launch() {
  adb logcat -c
  # Oyunu aç; sistem yoğunluktan açılışı kaçırırsa en çok 3 kez dene.
  for attempt in 1 2 3; do
    adb shell am start -W -n "$ACT" || true
    for i in $(seq 1 60); do
      if adb logcat -d | grep -q "SON_IFADE_HAZIR"; then return 0; fi
      sleep 2
    done
    echo "Açılış denemesi $attempt sonuçsuz, yeniden deneniyor"
    adb shell am force-stop "$PKG"
  done
  return 1
}

check_alive() {
  adb logcat -d > "$OUT/logcat-$1.txt"
  grep -E "godot|SON_IFADE" "$OUT/logcat-$1.txt" | tail -80 > "$OUT/godot-gunlugu-$1.txt" || true
  if ! adb shell pidof "$PKG" > /dev/null; then
    echo "::error::Oyun kapandı ya da çöktü ($1)"; cat "$OUT/godot-gunlugu-$1.txt"
    echo "----- Sistem günlüğü (gölgelendirici uyarıları hariç) -----"
    grep -E "ActivityManager|ActivityTaskManager|GodotActivity|Godot|AndroidRuntime|lowmemorykiller|lmkd|libc|DEBUG|CRASH|Phoenix|onTrimMemory|ANR|am_kill|BackNavigation|KeyEvent" "$OUT/logcat-$1.txt" \
      | grep -vE "uniforms exceed|shader_gles3|Method/function|linking failed" | tail -120 || true
    exit 1
  fi
  if grep -E "SCRIPT ERROR|Parse Error|FATAL EXCEPTION" "$OUT/logcat-$1.txt"; then
    echo "::error::Günlükte hata var ($1)"; exit 1
  fi
}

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

# ---------- 1. Dokunarak ----------
if ! launch; then
  adb logcat -d > "$OUT/logcat.txt"
  echo "::error::Oyun açılmadı (SON_IFADE_HAZIR işareti günlükte yok)"; exit 1
fi
sleep 5
shot 01-acilis
HAZIR=$(adb logcat -d | grep "SON_IFADE_HAZIR" | tail -1)
echo "$HAZIR"
USERDIR=$(echo "$HAZIR" | grep -oE "kullanici=[^ ]+" | cut -d= -f2 | tr -d '\r')

# Ekran boyutundan dokunma noktalarını hesapla (oyun 720 piksel yüksekliğe göre ölçeklenir).
read -r W H < <(adb shell wm size | grep -oE "[0-9]+x[0-9]+" | tail -1 | tr 'x' ' ')
if [ "$W" -lt "$H" ]; then t=$W; W=$H; H=$t; fi
read -r X Y1 Y2 YS < <(python3 -c "
s=$H/720; vw=$W/s
# özellik paneli sağdadır: 640 birim geniş, sağ kenardan 28 birim içeride
print(int((vw-348)*s), int(190*s), int(283*s), int(653*s))")
echo "Ekran ${W}x${H}; dokunma x=$X, y=$Y1/$Y2/$YS"

tap "$((W / 6))" "$((H / 2))"   # boş bir yere dokun (kalan bir bilgi balonu varsa kapansın; kenara değil: kenar dokunuşu "geri" hareketi sayılır)
tap "$X" "$Y1"   # Konuşturma
tap "$X" "$Y2"   # Otorite
shot 02-ozellikler-secildi
tap "$X" "$YS"   # Göreve başla
sleep 6
shot 03-brifing
for i in $(seq 1 14); do tap "$X" "$((H - 60))"; done   # brifingi geç
sleep 4
shot 04-sehir
check_alive dokunma
if grep -q "SON_IFADE_VAKA_BASLADI" "$OUT/logcat-dokunma.txt"; then
  echo "Vaka emülatörde dokunmatik girişle başlatıldı."
else
  echo "::warning::Dokunarak vaka başlatılamadı (dokunma noktası tutmamış olabilir); ekran görüntülerine bakın."
fi

# ---------- 2. Deneme turu ----------
adb shell am force-stop "$PKG"
REL="files"
case "$USERDIR" in
  */"$PKG"/*) REL="${USERDIR#*/$PKG/}" ;;
esac
echo "Kullanıcı klasörü: $USERDIR (uygulama içinde: $REL)"
# adb shell bütün argümanları tek satıra birleştirir; tırnaklar cihaza ulaşsın diye komut tek dize olarak verilir.
adb shell "run-as $PKG sh -c 'mkdir -p $REL && echo 1 > $REL/demo_tour'"
if ! adb shell "run-as $PKG ls $REL/demo_tour" | grep -q demo_tour; then
  echo "::error::demo_tour dosyası uygulama klasörüne yazılamadı"; exit 1
fi
if ! launch; then
  echo "::error::Oyun deneme turu için yeniden açılamadı"; exit 1
fi
declare -A SEEN
# Yazılım çizimli emülatörde her adım ~40 sn sürebilir: toplam süre yerine
# "3 dakika yeni adım gelmezse takıldı say" kuralı, üstüne 20 dakikalık tavan.
DEADLINE=$((SECONDS + 1200))
LAST_STEP=$SECONDS
while [ "$SECONDS" -lt "$DEADLINE" ] && [ $((SECONDS - LAST_STEP)) -lt 180 ]; do
  while read -r name; do
    [ -z "$name" ] && continue
    if [ -z "${SEEN[$name]:-}" ]; then
      SEEN[$name]=1
      LAST_STEP=$SECONDS
      shot "tur-$name"
    fi
  done < <(adb logcat -d | grep -oE "SON_IFADE_TUR [0-9A-Za-z_-]+" | awk '{print $2}' | tr -d '\r')
  if adb logcat -d | grep -q "SON_IFADE_TUR_BITTI"; then break; fi
  if ! adb shell pidof "$PKG" > /dev/null; then break; fi
  sleep 0.5
done
check_alive tur
# Gölgelendirici sınırı aşımı (zayıf GPU'larda nesne çizilmez): sayıyı her zaman yaz
UNIF=$(grep -c "uniforms exceed" "$OUT/logcat-tur.txt" || true)
echo "Gölgelendirici uniform sınırı aşımı: ${UNIF:-0}"
if [ "${UNIF:-0}" -gt 0 ]; then echo "::warning::$UNIF gölgelendirici, emülatör GPU'sunun uniform sınırını aştı"; fi
if grep -q "SON_IFADE_TUR_BITTI" "$OUT/logcat-tur.txt"; then
  grep "SON_IFADE_TUR" "$OUT/logcat-tur.txt" | sed 's/.*SON_IFADE_TUR/SON_IFADE_TUR/'
  echo "Deneme turu emülatörde baştan sona oynandı."
else
  echo "::error::Deneme turu bitmedi (SON_IFADE_TUR_BITTI yok)"; grep "SON_IFADE" "$OUT/logcat-tur.txt" | tail -20; exit 1
fi
adb shell "run-as $PKG rm -f $REL/demo_tour" || true
echo "Oyun emülatörde açıldı ve çalışıyor."
