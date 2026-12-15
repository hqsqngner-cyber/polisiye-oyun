# Son İfade

3D, Türkçe, mobil (Android) polisiye oyun. Oyuncu Kıyıkent cinayet bürosunun **başkomiseri**dir; dört komiserden oluşan ekibiyle her bölümde ayrı bir cinayeti çözer.

Motor: **Godot 4.8** (açık kaynak, MIT lisansı; hesap, lisans dosyası ya da gelir sınırı yok). Bu depo şimdilik **1. bölümün oynanabilir dikey dilimini** içerir: "Kapanış Saati". Görseller yer tutucudur: kodla oluşturulan low-poly kutu, kapsül ve kürelerden kurulu stilize bir diorama.

## Durum

| Konu | Durum |
|---|---|
| Motor | Godot 4.8 (GL Compatibility görüntüleyici: eski telefonlarda da çalışır) |
| Hedef | Yalnızca Android, yatay ekran. iOS sonraya bırakıldı |
| Oyun kuralları (sorgu, çelişki, ekip, görev, yüzleşme) | Yazıldı, Godot içinde başsız testlerle doğrulandı |
| 3D sahne, kamera, dokunmatik arayüz | Yazıldı, bulutta ekran görüntüleriyle ve Android emülatöründe denendi |
| Android APK | GitHub Actions her değişiklikte üretir (aşağıya bakın) |
| Sanat, ses, kayıt sistemi, ayarlar | Henüz yok |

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
- **Olay yeri:** low-poly 3D diorama sahne; parmakla döndürme, iki parmakla kıstırma veya +/- ile yakınlaştırma, nesneye dokunarak inceleme.
- **Sorgu:** Konu kartları, Anlayışlı / Sert tavır seçimi, Güven ve Gerginlik göstergeleri. Gerginlik sınırı aşılınca kişi bir süre konuşmaz.
- **Sorgulananların kişiliği:** korkak, cesur, kurnaz, kibirli, sinirli, soğukkanlı. Ör. korkak biri sertlikte hemen kapanır, kibirliye ve kurnaza yumuşaklık işlemez, cesur sertlikte kapanır.
- **Kanıtla yalan yakalama:** Karakterin bir ifadesi seçilir, dosyadan çelişen kart gösterilir. Doğru eşleşme yalanı çürütür ve yeni ifade/çıkarım açar; yanlış eşleşme güven, gerginlik ve zaman cezası getirir.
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

Aynı sayfadaki `Emulator-ekran-goruntuleri` dosyasında oyunun bulutta bir Android emülatöründe açılırken çekilmiş ekran görüntüleri vardır.

## Bilgisayarda açma (isteğe bağlı)

1. https://godotengine.org/download adresinden **Godot 4.8**'i indirin (standart sürüm, .NET değil). Kurulum gerekmez; açmanız yeterli.
2. Depoyu indirin: `git clone https://github.com/hqsqngner-cyber/polisiye-oyun.git` (ya da GitHub'da *Code > Download ZIP*).
3. Godot'da **Import** ile indirdiğiniz klasördeki `project.godot` dosyasını seçin.
4. Sağ üstteki ▶ (F5) ile oynayın. Fareyle sürükleyerek kamerayı döndürün, tekerlekle yakınlaştırın, nesnelere tıklayın. Boşluk tuşu diyaloğu ilerletir.

## Bulutta derleme (GitHub Actions)

Her değişiklikte `.github/workflows/android.yml` üç iş çalıştırır:

1. **Kural testleri:** Godot ekransız çalıştırılır, oyun kuralları test edilir.
2. **Android APK:** Godot'nun resmî dışa aktarma şablonlarıyla APK üretilir (arm64 telefonlar + x86_64 emülatör). Hiçbir gizli değer gerekmez; deneme APK'sı otomatik bir "debug" anahtarıyla imzalanır.
3. **Emülatörde dene:** APK bir Android 14 emülatörüne kurulur, oyun açılır, iki özellik seçilip vaka başlatılır ve ekran görüntüleri alınır. Oyun çökerse ya da betik hatası olursa iş kırmızı olur.

### Google Play için imza anahtarı (şimdilik gerekmez)

Play Store'a yüklerken uygulama kalıcı bir **imza anahtarıyla** imzalanmalı. Bu anahtar oluşturulup depoya gizli değer olarak eklenirse iş ayrıca `SonIfade-surum.apk` üretir. Adımlar `docs/IMZA-ANAHTARI.md` dosyasında.

## Klasör yapısı

```
project.godot              Godot proje dosyası
export_presets.cfg         Android dışa aktarma ayarları (paket adı com.sonifade.oyun, yatay ekran)
vakalar/                   Bölüm içerikleri (JSON): kişiler, ifadeler, kanıtlar, görevler, yüzleşme
scripts/core/              Oyun kuralları. Sahneye bağlı değildir, testlerle denetlenir
scripts/game/              Sahne kurulumu, kamera, dokunmatik arayüz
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

Testler bölüm 1'in baştan sona çözülebildiğini, ekip görevlerini, meşgul komiser kuralını, başkomiser özelliklerini, fiziksel baskı ve şikâyet sonuçlarını ve ana sahnenin yüklendiğini denetler.

## Bilinen sınırlar

Tasarım belgesindeki şu parçalar henüz bu dilimde yok: başkomiserin adı/görünümü ve geçmiş seçimi, özelliklere puan dağıtma, komiserin yetenek puanları ve bağlılığı, komiseri sorguya yanında götürme, görevi yarıda kesme, sorgu odası (kayıt cihazı, avukat, gözaltı süresi), korkakların sahte itirafı, morg ziyareti, şehir haritası, pano ve zaman çizelgesi.

- Arayüz mekanikleri denemek için sade tutuldu; son arayüz ayrıca tasarlanacak.
- Kayıt (save) sistemi yok; oyun kapanınca vaka baştan başlar.
- Karakterler renkli kapsüller; yüz ifadesi ve animasyon yok.
- Google Play'e yükleme için .aab biçimi gerekir; bu, Godot'nun "Gradle derlemesi" seçeneğiyle eklenecek (yayın aşamasında).
