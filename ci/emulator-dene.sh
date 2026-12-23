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

# Emülatör donarsa adb sonsuza dek "waiting for device" diye bekler; her komuta süre sınırı koy.
adb() { timeout "${ADB_SURE:-60}" adb "$@"; }

# Günlük sürekli dosyaya akar: hem emülatör çökse de elde kalır hem de her adımda baştan okunmaz.
LOG=""
LOG_PID=""
gunluk_baslat() {
  if [ -n "$LOG_PID" ]; then kill "$LOG_PID" 2> /dev/null || true; fi
  LOG="$OUT/logcat-$1.txt"
  adb logcat -c || true
  ADB_SURE=1800 adb logcat > "$LOG" 2> /dev/null &
  LOG_PID=$!
}

# Oyunun günlüğündeki hataları tekrarsız ve sayılarıyla yazar.
hatalari_yaz() {
  echo "----- Oyun günlüğündeki hatalar ($LOG) -----"
  grep " godot " "$LOG" | grep -E " E godot| W godot|SCRIPT|SHADER" | sed -E 's/^.* godot *: //' \
    | sort | uniq -c | sort -rn | head -60 | cut -c1-300 || true
}

# Emülatörün kendisi mi gitti, oyun mu? Ayırt etmeye yarayan bilgileri yaz ve işi bitir.
emulator_gitti() {
  echo "::error::Emülatör yanıt vermiyor ($1); oyundan bağımsız bir emülatör çökmesi olabilir"
  adb devices || true
  pgrep -a qemu | cut -c1-120 || echo "qemu süreci yok: emülatör kapanmış"
  free -m || true
  sudo dmesg 2> /dev/null | grep -iE "oom|killed process|segfault" | tail -5 || true
  echo "----- Günlüğün son satırları -----"
  tail -40 "$LOG" | cut -c1-240 || true
  hatalari_yaz
  exit 1
}

shot() { adb exec-out screencap -p > "$OUT/$1.png"; echo "Ekran görüntüsü: $1"; }
# Kısa bir basılı tutma: anlık dokunuştan daha güvenilir algılanır.
# Yazılım çiziminde bir kare saniyeler sürebilir; oyun dokunuşu işleyene kadar (en çok 20 sn) bekle.
dokunus_sayisi() { grep -c "SON_IFADE_DOKUNMA.*birak" "$LOG" || true; }
tap() {
  local once i
  once=$(dokunus_sayisi)
  adb shell input touchscreen swipe "$1" "$2" "$1" "$2" 120
  for i in $(seq 1 40); do
    if [ "$(dokunus_sayisi)" -gt "$once" ]; then break; fi
    sleep 0.5
  done
  sleep 1.5
}

launch() {
  gunluk_baslat "$1"
  # Oyunu aç; sistem yoğunluktan açılışı kaçırırsa en çok 3 kez dene.
  for attempt in 1 2 3; do
    adb shell am start -W -n "$ACT" || true
    for i in $(seq 1 60); do
      if grep -q "SON_IFADE_HAZIR" "$LOG"; then return 0; fi
      sleep 2
    done
    echo "Açılış denemesi $attempt sonuçsuz, yeniden deneniyor"
    adb shell am force-stop "$PKG"
  done
  return 1
}

check_alive() {
  [ "$(adb get-state 2> /dev/null)" = "device" ] || emulator_gitti "$1"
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
adb root > /dev/null 2>&1 || true   # yanıt vermiyor kayıtları (/data/anr) okunabilsin
adb wait-for-device
ls -la build || true
ADB_SURE=300 adb install -r build/SonIfade-emulator.apk || { echo "::error::APK kurulamadı"; exit 1; }
# Emülatör açılıştan sonra bir süre çok yoğun çalışır; sistemin oturmasını bekle.
sleep 30
adb shell input keyevent KEYCODE_HOME
# Tam ekran modunun ilk açılıştaki "kaydırarak çıkın" bilgi balonu ilk dokunuşları yutar; kapat.
adb shell settings put secure immersive_mode_confirmations confirmed || true
# Ekran 2400x1080 yerine 1600x720: oran aynı kalır, yazılım çiziminde piksel yükü yarıdan aza iner.
adb shell wm size 720x1600 || true
adb shell wm density 280 || true
sleep 5
ACT=$(adb shell cmd package resolve-activity --brief -c android.intent.category.LAUNCHER "$PKG" | tail -1 | tr -d '\r')
echo "Başlatılacak etkinlik: $ACT"

# ---------- 1. Dokunarak ----------
if ! launch dokunma; then
  echo "::error::Oyun açılmadı (SON_IFADE_HAZIR işareti günlükte yok)"; exit 1
fi
sleep 10
shot 01-acilis
HAZIR=$(grep "SON_IFADE_HAZIR" "$LOG" | tail -1)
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
for i in $(seq 1 20); do tap "$X" "$((H - 60))"; done   # brifingi geç
sleep 4
shot 04-sehir
check_alive dokunma
if grep -q "SON_IFADE_VAKA_BASLADI" "$OUT/logcat-dokunma.txt"; then
  echo "Vaka emülatörde dokunmatik girişle başlatıldı."
else
  echo "::warning::Dokunarak vaka başlatılamadı (dokunma noktası tutmamış olabilir); ekran görüntülerine bakın."
  grep "SON_IFADE" "$LOG" | tail -10
  hatalari_yaz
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
if ! launch tur; then
  echo "::error::Oyun deneme turu için yeniden açılamadı"; exit 1
fi
# "Son İfade yanıt vermiyor" uyarısı çıktıysa nedenini günlüğe yazar ve "Bekle"ye basar (uyarı ekranı kapatmasın).
ANR_SAYI=0
anr_bak() {
  local n
  n=$(grep -c "ANR in $PKG" "$LOG" || true)
  [ "${n:-0}" -gt "$ANR_SAYI" ] || return 0
  ANR_SAYI=$n
  echo "::warning::Oyun yanıt vermiyor uyarısı ($n), son adım: ${name_son:-yok}"
  if [ "$n" -le 3 ]; then
    grep -A12 "ANR in $PKG" "$LOG" | tail -13 | cut -c1-200
    adb shell "cat /proc/meminfo | head -5; dumpsys meminfo $PKG | grep -E 'TOTAL|Native Heap|GL|Graphics' | head -8"
    adb shell 'f=$(ls -t /data/anr/* | head -1); echo "$f"; grep -A22 "^\"main\"" "$f" | head -26; grep -A14 "GLThread" "$f" | head -18' | cut -c1-170
  fi
  adb shell input tap "$((W * 37 / 100))" "$((H * 62 / 100))" || true
  sleep 1
}

declare -A SEEN
# Yazılım çizimli emülatörde her adım ~60 sn sürebilir: toplam süre yerine
# "3 dakika yeni adım gelmezse takıldı say" kuralı, üstüne 30 dakikalık tavan.
DEADLINE=$((SECONDS + 1800))
LAST_STEP=$SECONDS
while [ "$SECONDS" -lt "$DEADLINE" ] && [ $((SECONDS - LAST_STEP)) -lt 180 ]; do
  while read -r name; do
    [ -z "$name" ] && continue
    if [ -z "${SEEN[$name]:-}" ]; then
      SEEN[$name]=1
      LAST_STEP=$SECONDS
      name_son=$name
      anr_bak
      shot "tur-$name"
    fi
  done < <(grep -oE "SON_IFADE_TUR [0-9A-Za-z_-]+" "$LOG" | awk '{print $2}' | tr -d '\r')
  if grep -q "SON_IFADE_TUR_BITTI" "$LOG"; then break; fi
  [ "$(adb get-state 2> /dev/null)" = "device" ] || emulator_gitti "tur, son adım: ${name_son:-yok}"
  if ! adb shell pidof "$PKG" > /dev/null; then break; fi
  sleep 0.5
done
check_alive tur
hatalari_yaz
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
