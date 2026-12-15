# Son İfade

3D, Türkçe, mobil (Android) polisiye oyun. Oyuncu Kıyıkent cinayet bürosunun **başkomiseri**dir; dört komiserden oluşan ekibiyle her bölümde ayrı bir cinayeti çözer.

Bu depo şimdilik **1. bölümün oynanabilir dikey dilimini** içerir: "Kapanış Saati". Görseller tamamen yer tutucudur (Unity'nin kendi kutu, kapsül ve küre şekilleri).

## Durum

| Konu | Durum |
|---|---|
| Motor | Unity 6 (Unity 6.7 LTS ile açılması önerilir) |
| Hedef | Yalnızca Android. iOS sonraya bırakıldı |
| Oyun çekirdeği (sorgu, çelişki, ekip, görev, yüzleşme) | Yazıldı ve Unity dışında testlerle doğrulandı |
| Unity sahnesi, kamera, dokunmatik arayüz | Yazıldı, **henüz Unity editöründe açılıp denenmedi** (aşağıya bakın) |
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
- **Olay yeri:** 3D diorama sahne; parmakla döndürme, iki parmak veya +/- ile yakınlaştırma, nesneye dokunarak inceleme.
- **Sorgu:** Konu kartları, Anlayışlı / Sert tavır seçimi, Güven ve Gerginlik göstergeleri. Gerginlik sınırı aşılınca kişi bir süre konuşmaz.
- **Sorgulananların kişiliği:** korkak, cesur, kurnaz, kibirli, sinirli, soğukkanlı. Ör. korkak biri sertlikte hemen kapanır, kibirliye ve kurnaza yumuşaklık işlemez, cesur sertlikte kapanır.
- **Kanıtla yalan yakalama:** Karakterin bir ifadesi seçilir, dosyadan çelişen kart gösterilir. Doğru eşleşme yalanı çürütür ve yeni ifade/çıkarım açar; yanlış eşleşme güven, gerginlik ve zaman cezası getirir.
- **Fiziksel baskı:** Sorguda kullanılabilir ama her seferinde **rozet puanı düşer**. Korkak biri konuşabilir, ancak bu ifade "zorla alınmış" sayılır ve yüzleşmede delil olarak geçmez. Korkak olmayanlar hemen savcılığa ifade verip şikâyet eder; korkaklar ise vaka kapandıktan sonra. Her şikâyet rozeti ayrıca düşürür. Şiddet ekranda gösterilmez, tek cümleyle anlatılır.
- **Tanık bulma:** Gizli tanık kendiliğinden gelmez. Bir ifadeden çıkan ipucu (belediye temizlik ekibi) bir göreve, görev de tanığa götürür.
- **İpucundan kamera kaydı ve delil:** Olay yerinde karşıdaki eczanenin kamerası fark edilir, kaydı istenir, netleştirilen görüntüden plaka sorgusuyla araç sahibine ulaşılır.
- **Otopsi:** Ölüm saati, darbenin şekli ve (uzman komiserle) ek bulgu.
- **Yüzleşme:** Kim, Nasıl, Ne zaman/fırsat, Neden. Üç hatada şüpheli serbest kalır, soruşturmaya dönülür.
- **Değerlendirme:** 1–3 yıldız, rozet puanı, geçen süre, bulunan gizli ayrıntılar.

## Kendi bilgisayarınızda açma

Bu proje bulut ortamında hazırlandı ve orada Unity editörü yoktu. Bu yüzden Unity'de **açılıp çalıştırıldığı doğrulanmadı**. İlk açılışta küçük derleme hataları çıkarsa bana konsoldaki hata metnini gönderin, hemen düzeltirim.

1. **Unity Hub**'ı kurun: https://unity.com/download
2. Hub'dan **Unity 6.7 LTS** (veya kurulu olan en güncel Unity 6 LTS) sürümünü kurun. Kurulumda şu modülü işaretleyin: **Android Build Support** (altındaki *OpenJDK* ve *Android SDK & NDK Tools* dahil).
3. Depoyu bilgisayarınıza indirin:
   `git clone https://github.com/hqsqngner-cyber/polisiye-oyun.git`
   (ya da GitHub'da *Code > Download ZIP*).
4. Unity Hub'da **Add > Add project from disk** ile indirdiğiniz `polisiye-oyun` klasörünü seçin. Sürüm sorarsa kurduğunuz Unity 6 sürümünü seçin.
5. Proje ilk açılışta kendini hazırlar: `Assets/SonIfade/Scenes/Bolum1.unity` sahnesini oluşturur, derleme listesine ekler ve Android ayarlarını uygular (yatay ekran, ARM64, IL2CPP, hedef API 36). Olmazsa üst menüden **Son İfade > Projeyi Hazırla**'yı çalıştırın.
6. **Play** düğmesine basın. Fareyle sürükleyerek kamerayı döndürün, tekerlekle yakınlaştırın, nesnelere tıklayın.
   - İpucu: Game penceresinin çözünürlüğünü yatay bir telefon oranına (ör. 1920x1080) ayarlayın.

### Telefonda denemek (Android)

1. Telefonda **Geliştirici seçenekleri** ve **USB hata ayıklama**yı açın, telefonu USB ile bağlayın.
2. Unity'de **File > Build Profiles**, listeden **Android**'i seçip **Switch Platform** deyin.
3. Doğrudan telefona kurmak için **Build App Bundle (Google Play)** kutusunun işaretini kaldırın (APK üretir). Play Store'a gönderirken bu kutu açık olmalı (.aab).
4. **Build And Run**'a basın.

Not: Google Play, 31 Ağustos 2026'dan beri yeni uygulama ve güncellemelerin Android 16'yı (API 36) hedeflemesini istiyor; proje buna göre ayarlandı. Unity'nin kurduğu Android SDK'da API 36 yoksa Unity indirmeyi önerir.

## Bulutta derleme (GitHub Actions)

Her değişiklikte GitHub'ın sunucularında iki iş çalışır (`.github/workflows/unity-derleme.yml`):

1. **Çekirdek testleri:** Oyun kuralları Unity olmadan test edilir.
2. **Android APK:** Unity 6000.7.0f1, [GameCI](https://game.ci) ile bulutta çalışır ve telefona kurulabilen bir APK üretir. Bunun için depo ayarlarında **Settings > Secrets and variables > Actions** altında `UNITY_LICENSE`, `UNITY_EMAIL`, `UNITY_PASSWORD` gizli değerleri olmalıdır. Eksikse bu iş atlanır.

APK'yı indirmek için: **Actions** sekmesi > son başarılı çalışma > sayfanın altındaki **Artifacts** bölümünde `SonIfade-Android-APK`. İndirilen ZIP'in içindeki `.apk` dosyası telefona kurulur.

## Klasör yapısı

```
Assets/SonIfade/
  Resources/Vakalar/bolum1_kapanis_saati.json   Bölüm 1'in tüm içeriği (kişiler, ifadeler, kanıtlar, görevler, yüzleşme)
  Scripts/Core/     Oyun kuralları. Unity'ye bağımlı değildir, Unity dışında test edilir
  Scripts/Game/     Unity tarafı: sahne kurulumu, kamera, dokunmatik arayüz (yer tutucu)
  Scripts/Editor/   İlk açılışta sahneyi ve Android ayarlarını hazırlayan editör aracı
Tests~/CoreTests/   Çekirdek testleri (Unity bu klasörü görmez)
docs/LISANSLAR.md   Varlık lisans kayıt tablosu
```

Yeni bölüm eklemek için kod yazmak gerekmez: `Resources/Vakalar` altına yeni bir JSON dosyası eklenir. Oyun açılırken dosyadaki kimlik hataları konsola yazılır.

## Testler

Oyun kuralları Unity olmadan test edilebilir. [.NET 8 SDK](https://dotnet.microsoft.com/download) kurulu bir bilgisayarda proje kökünde:

```
dotnet run --project "Tests~/CoreTests"
```

Testler bölüm 1'in baştan sona çözülebildiğini, ekip görevlerini, meşgul komiser kuralını, başkomiser özelliklerini, fiziksel baskı ve şikâyet sonuçlarını denetler.

## Bilinen sınırlar

Tasarım belgesindeki şu parçalar henüz bu dilimde yok: başkomiserin adı/görünümü ve geçmiş seçimi, özelliklere puan dağıtma, komiserin yetenek puanları ve bağlılığı, komiseri sorguya yanında götürme, görevi yarıda kesme, sorgu odası (kayıt cihazı, avukat, gözaltı süresi), korkakların sahte itirafı, morg ziyareti, şehir haritası, pano ve zaman çizelgesi.

- Arayüz Unity'nin basit IMGUI sistemiyle yazıldı; amaç mekanikleri telefonda denemek. Son arayüz ayrıca tasarlanacak.
- Kayıt (save) sistemi yok; oyun kapanınca vaka baştan başlar.
- Karakterler renkli kapsüller; yüz ifadesi ve animasyon yok.
- Proje Unity'nin yerleşik (Built-in) render hattıyla açılır. Gerçek sanat gelmeden URP'ye geçilmesi önerilir.
