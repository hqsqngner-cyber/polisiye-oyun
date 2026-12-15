# Google Play imza anahtarı (yayın aşamasında gerekir)

**Şimdilik bu adımlara gerek yok.** Telefonda denemek için Actions'ın ürettiği `SonIfade-deneme.apk` yeterlidir.

Play Store'a yüklenecek sürüm, kalıcı bir **imza anahtarıyla** (keystore) imzalanmalıdır. Bu anahtar uygulamanın kimliğidir: **kaybederseniz ya da parolasını unutursanız** uygulamayı güncellemek çok zorlaşır. Dosyayı ve parolayı güvenli bir yerde (ör. parola yöneticisi + yedek disk) saklayın, kimseyle ve sohbetle paylaşmayın, depoya koymayın.

## 1. Anahtarı oluşturun (bir kez)

Bilgisayarınızda Java kurulu olmalı (Android Studio ya da https://adoptium.net adresinden "Temurin 17").

Komut satırını açın (Windows'ta *PowerShell*) ve şunu yazın:

```
keytool -genkeypair -v -keystore sonifade-surum.keystore -alias sonifade -keyalg RSA -keysize 2048 -validity 10000
```

- Sizden bir **parola** ister: güçlü bir parola belirleyin ve not edin (iki kez sorar).
- Ad, kurum, şehir gibi soruları doldurun (gerçek ad şart değil), sonda `evet`/`yes` deyin.
- Klasörde `sonifade-surum.keystore` dosyası oluşur.

## 2. Dosyayı metne çevirin

GitHub gizli değerlere dosya değil metin kabul eder. Dosyayı "base64" metnine çevirin:

- **Windows (PowerShell):** `[Convert]::ToBase64String([IO.File]::ReadAllBytes("sonifade-surum.keystore")) | Set-Clipboard`  (metin panoya kopyalanır)
- **Mac:** `base64 -i sonifade-surum.keystore | pbcopy`
- **Linux:** `base64 -w0 sonifade-surum.keystore`

## 3. GitHub'a gizli değer olarak ekleyin

Depoda **Settings > Secrets and variables > Actions > New repository secret** ile şu üçünü ekleyin:

| Ad | Değer |
|---|---|
| `RELEASE_KEYSTORE_BASE64` | 2. adımda kopyaladığınız uzun metin |
| `RELEASE_KEYSTORE_USER` | `sonifade` (komuttaki `-alias` değeri) |
| `RELEASE_KEYSTORE_PASSWORD` | 1. adımda belirlediğiniz parola |

Bundan sonra her derlemede Artifacts içinde ayrıca `SonIfade-surum.apk` çıkar. Gizli değerler loglarda görünmez.

Not: Play Store yeni uygulamalarda .apk yerine .aab ister; yayın aşamasında derleme buna göre genişletilecek. Play Console'da "Play App Signing" açık olacağı için bu anahtar Google'a "yükleme anahtarı" olarak tanıtılır.
