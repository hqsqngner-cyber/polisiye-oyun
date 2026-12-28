# Son İfade

3D, Türkçe, mobil (Android) polisiye oyun. Oyuncu Kıyıkent cinayet bürosunun **başkomiseri**dir; dört komiserden oluşan ekibiyle her bölümde ayrı bir cinayeti çözer.

Motor: **Godot 4.8** (açık kaynak, MIT lisansı; hesap, lisans dosyası ya da gelir sınırı yok). Bu depo şimdilik **1. bölümün oynanabilir dikey dilimini** içerir: "Kapanış Saati". Bölüm, yürüyerek ya da polis arabasıyla dolaşılan küçük bir açık dünya şehrinde (Kıyıkent) geçer. Binalar, odalar, arabalar, ağaçlar, sokak eşyaları ve deliller bu projede üretilir; insanların bedeni ve kıyafeti (MakeHuman), hazır mobilyalar ve yüzey dokuları (Poly Haven, ambientCG) ücretsiz, ticari kullanıma açık CC0 kaynaklardan gelir (bkz. `docs/LISANSLAR.md`).

## Durum

| Konu | Durum |
|---|---|
| Motor | Godot 4.8 (GL Compatibility görüntüleyici: eski telefonlarda da çalışır) |
| Hedef | Yalnızca Android, yatay ekran. iOS sonraya bırakıldı |
| Oyun kuralları (sorgu, çelişki, ekip, görev, yüzleşme) | Yazıldı, Godot içinde başsız testlerle doğrulandı |
| 3D sahne, kamera, dokunmatik arayüz | Yazıldı, bulutta ekran görüntüleriyle ve Android emülatöründe denendi |
| Android APK | GitHub Actions her değişiklikte üretir (aşağıya bakın) |
| 3D modeller | Projede üretilen arabalar, ağaçlar ve yapılar; CC0 şehir, mobilya ve animasyonlu insan modelleri |
| Ses, müzik, kayıt sistemi, ayarlar | Henüz yok |

## İlk dikey dilimde neler var

- **Başkomiser özellik seçimi:** Oyunun başında 5 özellikten 2'si seçilir:
  - *Konuşturma:* Güven daha hızlı artar, saklanan bilgi daha kolay açılır.
  - *Otorite:* Sert tavırda karşıdaki daha geç kapanır, korkaklar bile kopmaz.
  - *Gözlem:* Olay yerinde incelenmemiş ayrıntıların adı görünür; başkalarının göremediği gizli bir iz (kapı kolundaki boya) bulunur.
  - *Sezgi:* Yalan ya da eksik olabilecek ifadelerin yanında şüphe işareti çıkar.
  - *Liderlik:* Komiserler görevleri daha hızlı bitirir.
- **Ekip (4 komiser), her biri farklı kişilik ve uzmanlıkta:**
  - Leyla Tunç – *dikkatli*, teknik takip (kamera, telefon, plaka): biraz yavaş ama ayrıntı kaçırmaz
  - Barış Yalın – *ikna edici*, tanık bulma: getirdiği tanık ona daha çok güvenir
  - Murat Erdem – *sert*, saha ve şüpheli takibi: işi yarı sürede bitirir ama korkak tanığı ürkütür
  - Selin Akbaş – *analitik*, adli tıp ve laboratuvar
  - Komiserlerle her an konuşulur, ipucu alınır. Görev uzmanına verilirse ek ayrıntı yakalanır (ör. Leyla kamera görüntüsünü netleştirir, Selin otopside tırnak altındaki boyayı bulur). Uzman olmayana verilirse iki kat sürer ve ayrıntı kaçar.
  - **Görevin süresi vardır:** Görevdeki komiser iş bitene kadar meşguldür, ona başka görev verilemez. Sonuç oyun saati ilerleyince gelir ("Ekibi bekle" düğmesi ya da başka işlerle geçen zaman).
- **Rozet puanı:** Başkomiserin meslekteki itibarı (0–100, 60 ile başlar). Dayak, şikâyet, yanlış suçlama ve başarısız yüzleşme düşürür; vaka sonu yıldızları artırır.
- **Açık dünya şehir (Kıyıkent):** 44×24 karelik (yaklaşık 440×240 m) şehir: yollar, balkonlu apartmanlar, parklar, cami, saat kulesi, pazar yeri, halı saha, çay bahçesi, balıkçı barınağı, dalgalanan deniz ve rıhtım. Trafikte 18 araba (üçü sarı taksi) dolaşır, yol kenarında park etmiş arabalar durur; kaldırımda 44 yaya yürür (yayalara da laf atılabilir). Sol alttaki sanal joystick ile yürünür; sağda parmakla kamera döndürülür, iki parmakla yakınlaştırılır. Mini harita 320 pikseldir ve hedefe giden yolu gösterir.
- **Kapılar ve iç mekânlar:** Fırın ve cinayet bürosunun kapısı vardır. Kapıya yaklaşınca "Gir" düğmesi çıkar; içeri girilince şehir kaybolur, ortam iç mekân ışığına geçer. Büroya girerken **hangi odaya gidileceği sorulur:** Ekip ofisi (Leyla), Sorgu odası, Savcı odası (Savcı Nermin Aksoy), Adli tıp laboratuvarı (Selin). Listede her odada kimin olduğu görünür. "Çık" ile kapının önüne dönülür.
- **Hareket eden insanlar:** Karakterler yerlerinde dikilmez; kendi çevrelerinde dolaşır, oyuncu yaklaşınca ona döner, konuşurken durur. Komiserler de ofiste ve olay yerinde dolaşır; göreve çıkan komiser yerinden kaybolur, görev bitince geri gelir.
- **Herkesle yüz yüze konuşma:** Karakterler şehirde kendi yerlerindedir (fırın, kırtasiye, eczane, büro, spor salonu, ev, liman kahvesi). Yanına gidilince "Konuş" düğmesi çıkar; kamera omuz üstü yüz yüze görünüme geçer.
- **Telefon zinciri:** Biriyle konuşurken başka birinin adı çıkar (ör. Emre, Burak'ın adını verir). Numarayı **büroda telefon ve teknik takipten sorumlu Komiser Leyla**'dan istersiniz (Leyla'yı telsizle ararsanız "büroya gel" der). Leyla numarayı verir, Telefon ekranından kişiyi ararsınız; kişi nerede olduğunu söyler ve yeri **haritada kırmızı iğneyle işaretlenir**. Sonra oraya gidip yüz yüze konuşursunuz.
- **Arabalar:** Polis arabası gri, dört kapılı bir sedandır; mavi tepe lambası, farları ve fren lambaları çalışır. Trafikteki arabalar Türkiye'de çok görülen küçük sınıf hatchback ve sedanların gövde biçimindedir; marka, model adı ve logo yoktur, plakalar uydurmadır.
- **Harita ve araba:** Harita parmakla kaydırılır, iki parmakla ya da düğmelerle yakınlaştırılır; yerler uzaklığa göre listelenir; bir yer "İşaretle"nir ya da doğrudan "Arabayla git" seçilir. Polis arabası şehir yollarında kendi şeridinden hedefe sürer ("Atla ›" ile hemen varılır), ya da arabaya binip kendiniz sürersiniz: sol altta **direksiyon simidi** (parmakla çevrilir, bırakınca ortalanır) ya da istenirse **sol/sağ tuşları** (alttaki düğmeyle geçilir, seçim kaydedilir), sağ altta **fren** ve **gaz pedalı** vardır (fren durunca geri vites olur). Yürümek ve sürmek oyun saatini ilerletir (araba yaklaşık 4 kat hızlıdır); yoldayken ekip görevleri bitebilir. Gökyüzü, güneş, gölgeler ve sokak lambaları oyun saatine göre değişir.
- **Sorguya çağırma:** Numarası alınmış bir kişi Telefon ekranından **"Sorguya çağır"** ile büroya çağrılır. Kişi kişiliğine göre cevap verir (kibirli söylenir, korkak telaşlanır) ve yaklaşık bir oyun saati sonra büronun sorgu odasında bekler. Sorgu bitince "Serbest bırak" ile gönderilir.
- **Konuşma kayıtları dosyada:** Her konuşma, soru, gösterilen kanıt, telefon araması ve çağrı, saatiyle ve kişinin verdiği cevapla dosyanın **"Konuşma kayıtları"** sekmesine yazılır. Kişi seçilip onunla bütün konuşmalar okunur.
- **Savcı:** Büronun savcı odasında Savcı Nermin Aksoy ile dosya, çağırma yetkisi ve şikâyetler üzerine görüşülür.
- **Yeni karakterler:** Burak (fırının yedek anahtarı onda), Sevgi (Nuri'nin kızı, saklanan bir mesaj), Cengiz (tefeci), Kemal (eczacı, kamera kaydı). Vaka artık birden fazla yoldan çözülebilir: kamera/plaka yolu, Selim → Sevgi → Cengiz borç yolu, Selim'in kamyonetindeki un izi.
- **Parmakla kaydırma:** Telefon rehberi, dosya, konuşma kayıtları ve harita listesi parmakla yukarı aşağı sürüklenerek kaydırılır (düğmelerin üstünden de).
- **Kamera:** Dışarıda kamera binaya çarpınca oyuncuya yaklaşır; binalar ya da duvarlar kaybolmaz. Yalnızca odaların içinde kameraya bakan duvar kesilir.
- **Grafik:** Asfalt, tuğla, sıva, kaldırım, parke ve fayans dokuları, yanan pencereler ve sokak lambaları, akşam yağmuru ve ıslak yol, gerçek zamanlı gölgeler, gün ışığına göre değişen güneş ve gökyüzü (bulutlu), sinematik ton eşleme ve renk ayarı, hafif parlama (glow), uzak sis, dalgalı deniz gölgelendiricisi, ağaçlar ve sokak eşyaları, mat malzemeler. İnsanlar ve arabalar artık zemine oturur (eskiden kaldırımın içine gömülüyordu).
- **Yüzler ve fotoğraflar:** Konuşma kutusunda, telefonda ve dosyada kişinin yüzü, delil kartlarında delilin fotoğrafı görünür. Resimler oyundaki 3D modellerden çekilir.
- **Olay yeri:** Fırının içinde taş fırın, tezgâh, un lekesi, tebeşir çizgisi ve gerçek biçimli deliller (kürek, anahtarlık, sözleşme, telefon, yazar kasa, taban izi) vardır; nesneye dokunarak ya da yanına gidip "İncele" ile incelenir.
- **Sorgu:** Konu kartları, Anlayışlı / Sert tavır seçimi, Güven ve Gerginlik göstergeleri. Gerginlik sınırı aşılınca kişi bir süre konuşmaz.
- **Sorgulananların kişiliği:** korkak, cesur, kurnaz, kibirli, sinirli, soğukkanlı. Ör. korkak biri sertlikte hemen kapanır, kibirliye ve kurnaza yumuşaklık işlemez, cesur sertlikte kapanır.
- **Kanıtla yalan yakalama:** Karakterin bir ifadesi seçilir, dosyadan çelişen kart gösterilir. Doğru eşleşme yalanı çürütür ve yeni ifade/çıkarım açar; yanlış eşleşme güven, gerginlik ve zaman cezası getirir. Kanıt kişinin başka bir sözüyle çelişiyorsa ceza yoktur, hangi sözle çeliştiği söylenir.
- **Fiziksel baskı:** Sorguda kullanılabilir ama her seferinde **rozet puanı düşer**. Korkak biri konuşabilir, ancak bu ifade "zorla alınmış" sayılır ve yüzleşmede delil olarak geçmez. Korkak olmayanlar hemen savcılığa ifade verip şikâyet eder; korkaklar ise vaka kapandıktan sonra. Her şikâyet rozeti ayrıca düşürür. Şiddet ekranda gösterilmez, tek cümleyle anlatılır.
- **Tanık bulma:** Gizli tanık kendiliğinden gelmez. Bir ifadeden çıkan ipucu (belediye temizlik ekibi) bir göreve, görev de tanığa götürür.
- **İpucundan kamera kaydı ve delil:** Olay yerinde karşıdaki eczanenin kamerası fark edilir, kaydı istenir, netleştirilen görüntüden plaka sorgusuyla araç sahibine ulaşılır.
- **Otopsi:** Ölüm saati, darbenin şekli ve (uzman komiserle) ek bulgu.
- **Yüzleşme:** Kim, Nasıl, Ne zaman/fırsat, Neden. Üç hatada şüpheli serbest kalır, soruşturmaya dönülür.
- **Değerlendirme:** 1–3 yıldız, rozet puanı, geçen süre, bulunan gizli ayrıntılar.

## APK'yı telefona indirme (en kolay yol)

1. GitHub'da depoyu açın, üstteki **Actions** sekmesine girin.
2. Listeden en üstteki yeşil tikli (✓) **Test ve Android derlemesi** çalışmasına tıklayın.
3. Sayfanın en altındaki **Artifacts** bölümünden `SonIfade-Android-APK` dosyasını indirin.
4. İndirilen ZIP'i açın; içindeki `SonIfade-deneme.apk` dosyasını telefona atın (kablo, Google Drive, e-posta...).
5. Telefonda dosyaya dokunun. "Bilinmeyen kaynaklardan yükleme" izni sorulursa o uygulama (ör. Dosyalar ya da Drive) için izin verin ve kurun.

Doğru sürümü kurduğunuzu oyunun açılış ekranından anlarsınız: sol altta "Sürüm 0.4.0 • derleme abc1234 (tarih saat)" yazar. Bu kod Actions sayfasındaki çalışmanın kod numarasıyla aynı olmalıdır.

Aynı sayfadaki `Emulator-ekran-goruntuleri` dosyasında oyunun bulutta bir Android emülatöründe açılırken çekilmiş ekran görüntüleri vardır.

## Tarayıcıda oynama (web sürümü)

**Herkese açık adres:** https://hqsqngner-cyber.github.io/polisiye-oyun/ (hesap ve kurulum gerekmez; her değişiklikte kendiliğinden yenilenir)

WebGL 2 destekleyen güncel bir tarayıcı gerekir (Chrome ve Edge önerilir). Bilgisayarda tuşlar:

| Tuş | İş |
|---|---|
| W A S D / oklar | yürü, arabayı sür |
| Fare | sürükle: kamera, tekerlek: yakınlaştır, tık: seç |
| Boşluk / Enter | konuşmayı ilerlet |
| E | yakındaki eylem (konuş, incele, kapıdan gir, yolculuğu atla) |
| F | arabaya bin, in |
| M, T, Q | harita, telefon, dosya |
| Esc | açık ekranı kapat |

Web sürümünü üretmek için (Godot 4.8 dışa aktarma şablonları kurulu olmalı):

```
godot --headless --path . --import
mkdir -p build/web && touch build/.gdignore   # Godot kendi çıktısını projeye katmasın
godot --headless --path . --export-release "Web" build/web/index.html
godot --headless --path . --export-pack "Web telefon" build/web/telefon.pck
gzip -9 build/web/*.pck
python3 -m http.server --directory build/web
```

Sonra tarayıcıda http://localhost:8000 açılır. Çıktı tek iş parçacıklıdır, bu yüzden özel sunucu başlığı istemeden her statik sunucuda çalışır. Açılış sayfasının kalıbı `web/kabuk.html` dosyasıdır.

## Bilgisayarda açma (isteğe bağlı)

1. https://godotengine.org/download adresinden **Godot 4.8**'i indirin (standart sürüm, .NET değil). Kurulum gerekmez; açmanız yeterli.
2. Depoyu indirin: `git clone https://github.com/hqsqngner-cyber/polisiye-oyun.git` (ya da GitHub'da *Code > Download ZIP*).
3. Godot'da **Import** ile indirdiğiniz klasördeki `project.godot` dosyasını seçin.
4. Sağ üstteki ▶ (F5) ile oynayın. Tuşlar yukarıdaki tablodakiyle aynıdır.
5. Otomatik tanıtım turu için: `godot --path . -- --tur` (tur, Emre'den Burak'ın adını alıp numarayı Leyla'dan isteyip arabayla spor salonuna gitmeye kadar oynar).

## Bulutta derleme (GitHub Actions)

Her değişiklikte `.github/workflows/android.yml` şu işleri çalıştırır:

1. **Kural testleri:** Godot ekransız çalıştırılır, oyun kuralları test edilir.
2. **Android APK:** Godot'nun resmî dışa aktarma şablonlarıyla APK üretilir (arm64 telefonlar + x86_64 emülatör). Hiçbir gizli değer gerekmez; deneme APK'sı otomatik bir "debug" anahtarıyla imzalanır.
3. **Emülatörde dene:** APK bir Android 14 emülatörüne kurulur, oyun açılır, ekrana dokunularak iki özellik seçilip vaka başlatılır. Sonra oyun tanıtım turu kipinde yeniden açılır ve telefon zincirini, haritayı ve araba yolculuğunu kendi kendine oynar; her adımda ekran görüntüsü alınır. Oyun çökerse, betik hatası olursa ya da tur bitmezse iş kırmızı olur.
4. **Web sürümü:** Tarayıcı sürümü üretilir, ekransız Chrome'da açılıp açılmadığı denenir (`ci/web-dene.sh`) ve GitHub Pages açıksa herkese açık adrese konur. Pages bir kez elle açılır: *Settings > Pages > Source: GitHub Actions*.

### Google Play için imza anahtarı (şimdilik gerekmez)

Play Store'a yüklerken uygulama kalıcı bir **imza anahtarıyla** imzalanmalı. Bu anahtar oluşturulup depoya gizli değer olarak eklenirse iş ayrıca `SonIfade-surum.apk` üretir. Adımlar `docs/IMZA-ANAHTARI.md` dosyasında.

## Klasör yapısı

```
project.godot              Godot proje dosyası
export_presets.cfg         Android (paket adı com.sonifade.oyun, yatay ekran) ve Web dışa aktarma ayarları
web/                       Web sürümünün açılış (yükleme) sayfası
vakalar/                   Bölüm içerikleri (JSON): kişiler, ifadeler, kanıtlar, görevler, yüzleşme, telefonlar
sehir/                     Şehir haritası (JSON): yol ızgarası, yerler, binalar
assets/                    Modeller, dokular, simgeler, yazı tipleri ve lisans dosyaları
tools/                     Araba, ağaç, doku ve simge üreten betikler, grafik karşılaştırma aracı
scripts/core/              Oyun kuralları. Sahneye bağlı değildir, testlerle denetlenir
scripts/game/              Şehir, karakterler, araba, trafik, kamera, harita, dokunmatik arayüz, tanıtım turu
scenes/main.tscn           Ana sahne
tests/run_tests.gd         Kural testleri
ci/                        Bulut derleme betikleri
docs/                      Lisans kaydı ve imza anahtarı rehberi
```

Yeni bölüm eklemek için kod yazmak gerekmez: `vakalar/` altına yeni bir JSON dosyası eklenir. Testler her vaka dosyasındaki kimlik hatalarını denetler.

## Testler

Godot 4.8 kurulu bir bilgisayarda proje kökünde:

```
godot --headless --path . --import
godot --headless --path . --script res://tests/run_tests.gd
```

Testler bölüm 1'in baştan sona (birden fazla yoldan) çözülebildiğini, telefon zincirini, yolda geçen süreyi, her yere yoldan gidilebildiğini, ekip görevlerini, meşgul komiser kuralını, başkomiser özelliklerini, fiziksel baskı ve şikâyet sonuçlarını ve büro odalarının tutarlılığını, sorguya çağırmayı, konuşma kayıtlarını, savcıyı ve ana sahnenin yüklendiğini denetler.

Deneme turu (23 adım, ekran görüntüleriyle): `godot --path . -- --tur-kaydet=KLASÖR`. Grafik karşılaştırma görüntüleri için: `godot --rendering-driver opengl3 --path . --script res://tools/grafik_cek.gd` (görüntüler /tmp/grafik klasörüne yazılır).

## Bilinen sınırlar

Tasarım belgesindeki şu parçalar henüz bu dilimde yok: başkomiserin adı/görünümü ve geçmiş seçimi, özelliklere puan dağıtma, komiserin yetenek puanları ve bağlılığı, komiseri sorguya yanında götürme, görevi yarıda kesme, sorgu odasında kayıt cihazı, avukat ve gözaltı süresi, korkakların sahte itirafı, morg ziyareti, pano ve zaman çizelgesi. Şehirde yalnızca fırın ve büronun içine kapıdan girilebilir; diğer yerlerde konuşma kapı önünde olur.

- Kayıt (save) sistemi yok; oyun kapanınca vaka baştan başlar.
- Karakterlerin yürüme/bekleme animasyonu var, ama yüz ifadesi ve konuşma animasyonu yok.
- Google Play'e yükleme için .aab biçimi gerekir; bu, Godot'nun "Gradle derlemesi" seçeneğiyle eklenecek (yayın aşamasında).
