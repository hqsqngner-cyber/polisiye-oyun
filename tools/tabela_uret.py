"""Dükkân tabelaları, yol çizgileri ve delikli parçaların dokuları.

python3 tools/tabela_uret.py YAZI_KLASORU  ->  assets/sehir/tabela.webp, yol_isaret.webp, kes.webp
Yazı klasörü: @fontsource paketlerinden çevrilmiş ttf dosyaları (OFL; bkz. docs/LISANSLAR.md). Bütün dükkân adları uydurmadır.
Tabela atlası 4 sütun x 16 satırdır; her iki satır bir dükkân türüdür (TURLER sırası, vitrin içi görüntüleriyle aynı).
"""
import sys
import numpy as np
from PIL import Image, ImageDraw, ImageFilter, ImageFont

FD = sys.argv[1] if len(sys.argv) > 1 else "/tmp/font"
HEDEF = "assets/sehir"
W, H = 512, 128
rng = np.random.default_rng(4)


class Yazi:
    """latin dosyasında olmayan harfleri (ş, ğ, İ, ı) latin-ext dosyasından alır."""

    def __init__(self, ad, kal, boy):
        self.a = ImageFont.truetype(f"{FD}/{ad}-latin-{kal}.ttf", boy)
        self.b = ImageFont.truetype(f"{FD}/{ad}-latin-ext-{kal}.ttf", boy)

    def parca(self, s):
        out, f0, t = [], None, ""
        for ch in s:
            f = self.b if ch in "şŞğĞİ₺" else self.a
            if f is not f0 and t:
                out.append((f0, t)); t = ""
            f0 = f; t += ch
        out.append((f0, t))
        return out

    def en(self, s):
        return sum(f.getlength(t) for f, t in self.parca(s))

    def yaz(self, d, xy, s, renk, **k):
        x, y = xy
        for f, t in self.parca(s):
            d.text((x, y), t, font=f, fill=renk, anchor="ls", **k)
            x += f.getlength(t)


def sigdir(ad, kal, s, en, boy):
    while boy > 10:
        y = Yazi(ad, kal, boy)
        if y.en(s) <= en:
            return y, boy
        boy -= 2
    return y, boy


F = {"anton": 400, "poppins": 700, "pacifico": 400, "lobster": 400, "righteous": 400, "bungee": 400, "playfair-display": 700}

# tür -> (ad, alt yazı, zemin, yazı, vurgu, yazı tipi, düzen)
TURLER = [
    ("market", [("KARDEŞLER GIDA", "Şarküteri · Kuruyemiş", "#B3201B", "#FFFFFF", "#F6C21C", "anton", 0), ("Yıldız Market", "Paket servis", "#0E5A9C", "#FFFFFF", "#F4D03F", "poppins", 1),
                ("ÖZ KIYI BAKKALİYESİ", "Mustafa Tekin ve oğulları", "#1E6B3A", "#FFF6D8", "#F6C21C", "righteous", 0), ("Umut Büfe", "Tost · Ayran · Gazete", "#F2B705", "#8C1C13", "#8C1C13", "lobster", 1),
                ("HAFTA SONU MARKET", "7 gün açık", "#E4572E", "#FFFFFF", "#2B2D42", "bungee", 0), ("Köşe Şarküteri", "Peynir · Zeytin · Bal", "#FFFFFF", "#1B4332", "#C1121F", "playfair-display", 1),
                ("DENİZ SU VE GAZ", "Sipariş hattı", "#1D7FBF", "#FFFFFF", "#FFFFFF", "poppins", 0), ("BEREKET KURUYEMİŞ", "Günlük kavrulur", "#6B3E1F", "#F8E3B0", "#E0A030", "anton", 0)]),
    ("kuafor", [("Salon Zerrin", "Bayan kuaförü", "#2A1A2E", "#E9C7D6", "#D27CA0", "pacifico", 1), ("USTA BERBER", "Saç · Sakal · Tıraş", "#1C1C1E", "#FFFFFF", "#C0392B", "anton", 0),
                ("Ayna Güzellik", "Cilt bakımı", "#EADFD6", "#6D4C41", "#B08968", "playfair-display", 1), ("MAKAS ERKEK KUAFÖRÜ", "Randevulu çalışılır", "#23395B", "#FFFFFF", "#E0A030", "righteous", 0),
                ("Lale Kuaför", "Gelin başı", "#8E2C56", "#FFFFFF", "#F6BFD3", "lobster", 1), ("BERBER NİYAZİ", "1986'dan beri", "#F1EADB", "#7A1E1E", "#1D3557", "anton", 0),
                ("Işıltı Saç Tasarım", "", "#111111", "#D9B45B", "#D9B45B", "poppins", 1), ("SİMGE GÜZELLİK SALONU", "", "#5C4B8A", "#FFFFFF", "#E7D7FF", "righteous", 0)]),
    ("giyim", [("MODA NURTEN", "Bayan giyim", "#7B1E3B", "#FFFFFF", "#F3C5D0", "playfair-display", 0), ("Bebek Dünyam", "Bebe ve çocuk", "#7EC8D8", "#FFFFFF", "#F58CA8", "pacifico", 1),
               ("GÜVEN TUHAFİYE", "İplik · Düğme · Fermuar", "#F3E9D2", "#3A3A3A", "#B23A48", "anton", 0), ("Kıyı Ayakkabı", "Hakiki deri", "#3B2418", "#F0D9B5", "#C98F4E", "lobster", 1),
               ("ŞIK ÇEYİZ", "Perde · Nevresim", "#F7F3EE", "#8C2F39", "#C9A227", "playfair-display", 0), ("TERZİ HASAN USTA", "Paça · Fermuar · Tadilat", "#26413C", "#FFFFFF", "#E6AF2E", "poppins", 0),
               ("BORDO BUTİK", "", "#4A0E1B", "#F2D8C2", "#F2D8C2", "righteous", 1), ("Saat ve Gözlük Evi", "Pil değişir", "#0B2B40", "#FFFFFF", "#8FC1E3", "poppins", 1)]),
    ("lokanta", [("ANNE ELİ LOKANTASI", "Sulu yemek · Çorba", "#9A1B1B", "#FFF3D6", "#F2B134", "anton", 0), ("Çınar Kafe", "Kahve · Tatlı", "#2F3E2E", "#F3E9D2", "#B7C68B", "pacifico", 1),
                 ("KIYI KEBAP SALONU", "Paket servis var", "#C4161C", "#FFFFFF", "#FFD23F", "bungee", 0), ("Tarihi Börekçi", "Su böreği · Kol böreği", "#EFE3C8", "#7A1E1E", "#7A1E1E", "lobster", 1),
                 ("DALGA BALIK EVİ", "Izgara · Tava", "#0F4C75", "#FFFFFF", "#7FD1E8", "righteous", 0), ("Han Pide", "Taş fırında", "#3A2A1E", "#F6D08B", "#E07A2F", "lobster", 1),
                 ("TATLICI SAFA", "Künefe · Baklava", "#5A2A6B", "#FFFFFF", "#F2C94C", "poppins", 0), ("Demlik Çay Evi", "", "#8A3B12", "#FFF1DC", "#F2C078", "pacifico", 1)]),
    ("buro", [("GÜNEY EMLAK", "Satılık · Kiralık", "#F2B705", "#1B1B1B", "#1B1B1B", "poppins", 0), ("Ufuk Sigorta", "Trafik · Kasko · Dask", "#123C69", "#FFFFFF", "#7FB7E6", "poppins", 1),
              ("AKDAL MUHASEBE", "Mali müşavir", "#E9ECEF", "#22333B", "#22333B", "playfair-display", 0), ("Mavi Yol Turizm", "Otobüs · Feribot bileti", "#0077B6", "#FFFFFF", "#FFD166", "righteous", 1),
              ("KIYI SÜRÜCÜ KURSU", "B · A2 · C", "#1B4F9C", "#FFFFFF", "#E63946", "anton", 0), ("Av. Selma Oran", "Hukuk bürosu", "#2B2B2B", "#E5D4A1", "#E5D4A1", "playfair-display", 1),
              ("DİŞ POLİKLİNİĞİ", "Dt. Onur Sezer", "#FFFFFF", "#0B7A75", "#0B7A75", "poppins", 0), ("YENİ GÜN DERSHANESİ", "Kayıtlar başladı", "#D62828", "#FFFFFF", "#FCBF49", "bungee", 0)]),
    ("kasap", [("KASAP REMZİ", "Dana · Kuzu · Sucuk", "#A4161A", "#FFFFFF", "#FFFFFF", "anton", 0), ("Bahçe Manav", "Köyden taze", "#2D7D32", "#FFFFFF", "#F9C74F", "pacifico", 1),
               ("SAHİL BALIKÇILIK", "Günlük balık", "#14507A", "#FFFFFF", "#F1FAEE", "righteous", 0), ("ÖZ ANADOLU ET", "Helal kesim", "#FFFFFF", "#A4161A", "#A4161A", "anton", 0),
               ("Tavukçu Cemal", "Piliç · Yumurta", "#F6AE2D", "#5F0F40", "#5F0F40", "lobster", 1), ("YEŞİL VADİ MANAV", "Sebze · Meyve", "#386641", "#F2E8CF", "#A7C957", "righteous", 0),
               ("Çiçekçi Feride", "Buket · Çelenk", "#FBE9EF", "#9D2B5A", "#4F772D", "pacifico", 1), ("SÜT ÜRÜNLERİ", "Yoğurt · Peynir", "#E8F1F2", "#13505B", "#13505B", "poppins", 0)]),
    ("tekno", [("DOĞAN ELEKTRİK", "Tesisat · Avize", "#F4C20D", "#1A1A1A", "#D7263D", "anton", 0), ("Cep Dünyası", "Ekran değişimi 30 dk", "#5F0A87", "#FFFFFF", "#F2A900", "righteous", 1),
               ("KIYI NALBURİYE", "Boya · Hırdavat · Su tesisatı", "#1F2937", "#FFFFFF", "#F59E0B", "poppins", 0), ("BEYAZ EŞYA SERVİSİ", "Klima · Kombi · Buzdolabı", "#0353A4", "#FFFFFF", "#B9D6F2", "anton", 0),
               ("Anahtarcı Veli", "Çilingir 7/24", "#C1121F", "#FFFFFF", "#FDF0D5", "lobster", 1), ("NET İNTERNET KAFE", "", "#0D1B2A", "#4CC9F0", "#F72585", "bungee", 0),
               ("USTA OTO LASTİK", "Rot · Balans", "#111111", "#F5D000", "#F5D000", "anton", 0), ("Işık Fotoğrafçılık", "Vesikalık · Düğün", "#EDEDED", "#22223B", "#C9184A", "playfair-display", 1)]),
    ("kitap", [("BİLGE KİTABEVİ", "Yeni · İkinci el", "#1B3A4B", "#F4F1DE", "#E07A5F", "playfair-display", 0), ("Oyuncak Sokağı", "", "#EF476F", "#FFFFFF", "#FFD166", "bungee", 1),
               ("SAHAF KENAN", "Plak · Pul · Dergi", "#3E2C1C", "#E8D3A9", "#E8D3A9", "playfair-display", 0), ("Kopya Merkezi", "Fotokopi · Çıktı · Tez", "#06A77D", "#FFFFFF", "#F1F3F4", "poppins", 1),
               ("EVCİL DOSTLAR", "Mama · Kafes · Akvaryum", "#F18F01", "#FFFFFF", "#2E4057", "righteous", 0), ("Nota Müzik", "Bağlama · Gitar kursu", "#2B2D42", "#EDF2F4", "#EF233C", "lobster", 1),
               ("ÇEYREK KUYUMCULUK", "Altın · Gümüş", "#0B0B0B", "#E3B23C", "#E3B23C", "playfair-display", 0), ("ZÜCCACİYE PAZARI", "Her şey 50 ₺'den", "#D90429", "#FFFFFF", "#FFD60A", "anton", 0)]),
]

# apartman adları (satır 16-17) ve hikâyedeki özel yerler (satır 18-23); sıra numarası oyunda kullanılır (city.gd YER_TABELA)
APTLAR = [("GÜL APT.", "#2B2B2B", "#E9DFC8"), ("DENİZ APT.", "#0F3B57", "#FFFFFF"), ("HUZUR APT.", "#EFEBE0", "#3A2A1E"), ("ÇAMLICA APT.", "#24422E", "#F1E9D2"),
          ("YILMAZ APT.", "#5B1F1A", "#F4E6CF"), ("MANOLYA APT.", "#F2F0EA", "#1F3B2C"), ("ÖZLEM APT.", "#1C1C1C", "#C9A24B"), ("KARDELEN APT.", "#DAD3C3", "#2A2A2A")]
YERLER = [("KALKAN FIRINI", "Taş fırın · 1974'ten beri", "#5B3A1E", "#F3DDB0", "#D9A441", "lobster", 1), ("ERDEM KIRTASİYE", "Okul · Büro · Fotokopi", "#6B3F7A", "#FFFFFF", "#F4C542", "poppins", 0),
          ("NÖBETÇİ ECZANE", "", "#C8102E", "#FFFFFF", "#FFFFFF", "poppins", 1), ("KALKAN APT.", "", "#3A2A1E", "#E8D7B0", "#E8D7B0", "playfair-display", 1),
          ("YENER APT.", "", "#24282D", "#E3E3DD", "#E3E3DD", "playfair-display", 1), ("KIYIKENT SPOR SALONU", "Fitness · Boks · Güreş", "#12395B", "#FFFFFF", "#F28C28", "anton", 0),
          ("KIYIKENT BELEDİYESİ", "", "#F3EFE4", "#1D3557", "#1D3557", "playfair-display", 1), ("LİMAN KAHVESİ", "Çay · Kahve · Tavla", "#114B45", "#F5E9CF", "#E0A84C", "lobster", 1),
          ("KIYIKENT DEVLET HASTANESİ", "", "#FFFFFF", "#B3201B", "#B3201B", "poppins", 1), ("KIYIKENT LİSESİ", "", "#F6F1E1", "#20344A", "#B3201B", "poppins", 1),
          ("POSTANE", "Mektup · Kargo · Havale", "#F2C200", "#1B1B1B", "#1B1B1B", "poppins", 0), ("KIYI MARKET", "Mahallenizin marketi", "#D5421D", "#FFFFFF", "#FFD23F", "anton", 0),
          ("OTEL KIYI", "* * *", "#1C2733", "#E5C98B", "#E5C98B", "playfair-display", 1), ("KIYIKENT EMNİYET MÜDÜRLÜĞÜ", "Cinayet Bürosu Amirliği", "#10294A", "#FFFFFF", "#C9A24B", "poppins", 1),
          ("KIYIKENT İSKELESİ", "Feribot · Motor", "#0E4D78", "#FFFFFF", "#FFFFFF", "poppins", 0), ("SANAYİ SİTESİ", "", "#30363B", "#F2C200", "#F2C200", "anton", 1),
          ("KIYIKENT KALESİ", "Giriş", "#5A4530", "#F1E4C8", "#F1E4C8", "playfair-display", 1), ("OTO TAMİR HALİL USTA", "Motor · Fren · Elektrik", "#1C1C1C", "#F5D000", "#C1121F", "anton", 0),
          ("KAPORTA BOYA NECMİ", "", "#0B3D91", "#FFFFFF", "#F28C28", "anton", 0), ("MOBİLYA ATÖLYESİ", "Mutfak · Dolap · Kapı", "#4A2C17", "#F4E3C3", "#C98F4E", "poppins", 0),
          ("KIYI TERSANESİ", "", "#17415F", "#FFFFFF", "#F28C28", "anton", 0), ("OTOGAR", "", "#1B4F9C", "#FFFFFF", "#F2C200", "poppins", 1),
          ("HALK KÜTÜPHANESİ", "", "#EFE7D6", "#5B1F1A", "#5B1F1A", "playfair-display", 1), ("SİNEMA YILDIZ", "Bu akşam 20.30", "#7A0F1E", "#FFE9A8", "#FFE9A8", "righteous", 1)]


def tabela(t):
    ad, alt, zem, yaz, vur, font, duzen = t
    k = 2
    im = Image.new("RGB", (W * k, H * k), zem)
    d = ImageDraw.Draw(im)
    w, h = W * k, H * k
    if duzen == 0:
        d.rectangle((0, h - 14 * k, w, h), fill=vur)
        ust = h - 14 * k
    else:
        d.rounded_rectangle((8 * k, 8 * k, w - 8 * k, h - 8 * k), 10 * k, outline=vur, width=2 * k)
        ust = h
    y, boy = sigdir(font, F[font], ad, w * 0.88, int((68 if alt else 92) * k))
    orta = ust * (0.60 if alt else 0.68)
    cap = y.a.getbbox("H", anchor="ls")
    taban = (ust * (0.41 if alt else 0.5)) - (cap[1] + cap[3]) / 2
    y.yaz(d, ((w - y.en(ad)) / 2 + 2 * k, taban + 2 * k), ad, tuple(int(int(zem[i:i + 2], 16) * 0.55) for i in (1, 3, 5)))
    y.yaz(d, ((w - y.en(ad)) / 2, taban), ad, yaz)
    if alt:
        a, _ = sigdir("poppins", 400, alt, w * 0.8, 19 * k)
        renk = yaz if duzen == 0 else vur
        a.yaz(d, ((w - a.en(alt)) / 2, ust * 0.93 if duzen == 0 else ust * 0.87), alt, renk)
    im = im.resize((W, H), Image.LANCZOS)
    c = np.asarray(im, np.float32) / 255
    # güneşte solma, kir izi, panel ek yeri
    yy, xx = np.mgrid[0:H, 0:W].astype(np.float32)
    n = np.asarray(Image.fromarray(rng.random((9, 33)).astype(np.float32)).resize((W, H), Image.BICUBIC))
    sol = rng.uniform(0.02, 0.13)
    c = c * (1 - sol) + 0.62 * sol
    c = c * (0.90 + 0.16 * n)[..., None] * (1 - 0.22 * np.clip(1 - yy / 10, 0, 1))[..., None] * (1 - 0.25 * np.clip((yy - H + 8) / 8, 0, 1))[..., None]
    return Image.fromarray((np.clip(c, 0, 1) * 255).astype(np.uint8))


def yol_isaretleri():
    """Yol karosu başına 10x10 m maske: R = boya, G = koyu iz (yağ, lastik), B = rögar. Sıra: düz, geçitli, kavşak, T, köşe, düz boş."""
    n = 1024
    m = n / 10.0
    out = Image.new("RGB", (n * 3, n * 2))
    r = np.random.default_rng(6)

    def gur(k, t, okt=4):
        rr = np.random.default_rng(t); s = np.zeros((n, n), np.float32); g = 1.0; top = 0
        for o in range(okt):
            q = min(n, k * 2 ** o)
            s += np.asarray(Image.fromarray(rr.random((q, q)).astype(np.float32)).resize((n, n), Image.BICUBIC)) * g; top += g; g *= 0.55
        return s / top
    asin1, asin2 = gur(9, 1, 5), gur(256, 2, 2)
    for i, ad in enumerate(["duz", "gecit", "kavsak", "t", "kose", "bos"]):
        R = Image.new("L", (n, n), 0); G = Image.new("L", (n, n), 0); B = Image.new("L", (n, n), 0)
        d, e, f = ImageDraw.Draw(R), ImageDraw.Draw(G), ImageDraw.Draw(B)
        X = lambda v: (v + 5) * m   # yol yerel x (m) -> piksel; yol kuzey-güney doğrultusunda
        def dik(x0, y0, x1, y1, v=255): d.rectangle((X(x0), X(y0), X(x1) - 1, X(y1) - 1), fill=v)
        if ad in ("duz", "gecit"):
            if ad == "duz":
                for k in range(2):  # 3 m çizgi, 2 m boşluk
                    dik(-0.06, -4.0 + k * 5.0, 0.06, -1.0 + k * 5.0)
            else:
                for k in range(9):  # yaya geçidi: 50 cm bant, 50 cm ara
                    dik(-4.25 + k * 0.97, -1.6, -3.75 + k * 0.97, 1.6)
                dik(0.1, -3.0, 4.3, -2.65); dik(-4.3, 2.65, -0.1, 3.0)
                dik(-0.06, -5, 0.06, -3.0); dik(-0.06, 3.0, 0.06, 5)
            for s in (-1, 1):  # park şeridi kenarı, silik
                dik(s * 2.78 - 0.04, -5, s * 2.78 + 0.04, 5, 150)
        if ad == "kose":
            for k in range(6):
                a0 = (k * 15 + 3) * np.pi / 180
                p = [(X(5 - 5 * np.sin(a0 + j * 0.03)), X(5 - 5 * np.cos(a0 + j * 0.03))) for j in range(6)]
                d.line(p, fill=230, width=int(0.12 * m))
        # tekerlek izleri ve yağ lekeleri
        if ad != "kose" and ad != "kavsak":
            for x in (-2.55, -1.05, 1.05, 2.55):
                e.rectangle((X(x - 0.22), 0, X(x + 0.22), n), fill=70)
        for k in range(16):
            x, yv, s = r.uniform(-4, 4), r.uniform(-4.5, 4.5), r.uniform(0.04, 0.22)
            e.ellipse((X(x - s), X(yv - s * 0.8), X(x + s), X(yv + s * 0.8)), fill=int(r.uniform(60, 170)))
        if ad in ("duz", "kavsak", "t"):
            x, yv = {"duz": (1.9, 3.1), "kavsak": (0.9, -0.7), "t": (-1.2, 1.4)}[ad]
            s = 0.36
            f.ellipse((X(x - s), X(yv - s), X(x + s), X(yv + s)), fill=140)
            f.ellipse((X(x - s * 0.86), X(yv - s * 0.86), X(x + s * 0.86), X(yv + s * 0.86)), fill=255)
            for a in range(-3, 4):
                f.line((X(x - 0.26), X(yv + a * 0.075), X(x + 0.26), X(yv + a * 0.075)), fill=170, width=2)
        if ad in ("duz", "gecit", "bos"):  # yağmur ızgarası, bordür dibinde
            f.rectangle((X(4.18), X(-0.4 if ad != "gecit" else 3.6), X(4.52), X(0.4 if ad != "gecit" else 4.4)), fill=230)
            for a in range(8):
                yv = (-0.4 if ad != "gecit" else 3.6) + 0.05 + a * 0.1
                f.rectangle((X(4.22), X(yv), X(4.48), X(yv + 0.05)), fill=90)
        a = np.asarray(R.filter(ImageFilter.GaussianBlur(0.8)), np.float32) / 255
        yip = np.clip((asin1 - 0.40) * 7, 0, 1) * 0.55 + np.clip((asin2 - 0.36) * 5, 0, 1) * 0.45
        a = a * (0.18 + 0.82 * yip)
        g = np.asarray(G.filter(ImageFilter.GaussianBlur(9)), np.float32) / 255 * (0.5 + asin1)
        kar = np.dstack([a, g, np.asarray(B, np.float32) / 255])
        out.paste(Image.fromarray((np.clip(kar, 0, 1) * 255).astype(np.uint8)), ((i % 3) * n, (i // 3) * n))
    out.save(f"{HEDEF}/yol_isaret.webp", quality=88, method=4)


def kesikler():
    """Saydam parçalar, 4 dilim 512x512 (RGBA): düz demir korkuluk (1 m), ferforje korkuluk (1 m), tel örgü, çamaşır ipi."""
    n = 512
    out = Image.new("RGBA", (n * 4, n), (0, 0, 0, 0))
    for i in range(4):
        k = 2
        im = Image.new("RGBA", (n * k, n * k), (120, 120, 120, 0)); d = ImageDraw.Draw(im); N = n * k
        if i == 0:
            for a in range(10):
                x = (a + 0.5) * N / 10; g = N * 0.014
                d.rectangle((x - g / 2, 0, x + g / 2, N), fill=(200, 200, 200, 255)); d.rectangle((x - g / 2, 0, x - g / 6, N), fill=(235, 235, 235, 255))
            for y in (0.02, 0.97):
                d.rectangle((0, N * (y - 0.015), N, N * (y + 0.015)), fill=(220, 220, 220, 255))
        elif i == 1:
            g = int(N * 0.016)
            for a in range(4):
                x = (a + 0.5) * N / 4
                d.line((x, 0, x, N), fill=(210, 210, 210, 255), width=g)
                for s in (-1, 1):
                    for (cy, rr) in ((0.24, 0.085), (0.42, 0.055), (0.74, 0.085), (0.57, 0.055)):
                        c = (x + s * N * rr, N * cy); q = N * rr
                        d.arc((c[0] - q, c[1] - q, c[0] + q, c[1] + q), 0, 360, fill=(200, 200, 200, 255), width=g)
                d.ellipse((x - g * 1.6, N * 0.49 - g * 1.6, x + g * 1.6, N * 0.49 + g * 1.6), fill=(220, 220, 220, 255))
                d.line((x + N / 8, 0, x + N / 8, N), fill=(190, 190, 190, 255), width=g)
            for y in (0.02, 0.12, 0.88, 0.975):
                d.rectangle((0, N * y - g * 0.7, N, N * y + g * 0.7), fill=(215, 215, 215, 255))
        elif i == 2:
            g = int(N * 0.008)
            for a in range(-12, 24):
                x = a * N / 12
                d.line((x, 0, x + N, N), fill=(190, 192, 195, 255), width=g); d.line((x + N, 0, x, N), fill=(170, 172, 175, 255), width=g)
        else:
            d.line((0, N * 0.05, N, N * 0.05), fill=(90, 90, 90, 255), width=int(N * 0.006))
            x = N * 0.03; rr = np.random.default_rng(31)
            for (w, h, renk, tur) in ((0.20, 0.55, "#D9DDE0", 0), (0.13, 0.50, "#4E7296", 0), (0.15, 0.62, "#8C3A3A", 1), (0.11, 0.30, "#E8E2D2", 0), (0.17, 0.58, "#C9B27C", 0), (0.10, 0.26, "#5E7F5A", 0)):
                x0, x1, y0, y1 = x, x + w * N, N * 0.05, N * (0.05 + h)
                c = tuple(int(renk[j:j + 2], 16) for j in (1, 3, 5))
                if tur == 0:
                    d.polygon([(x0, y0), (x1, y0), (x1 - 4, y1), ((x0 + x1) / 2, y1 + 8), (x0 + 4, y1 - 3)], fill=(*c, 255))
                else:
                    m = (x1 - x0)
                    d.polygon([(x0, y0), (x1, y0), (x1 + m * 0.25, y0 + m * 0.7), (x1 - m * 0.05, y0 + m * 0.8), (x1 - m * 0.05, y1), (x0 + m * 0.05, y1), (x0 + m * 0.05, y0 + m * 0.8), (x0 - m * 0.25, y0 + m * 0.7)], fill=(*c, 255))
                for f in range(5):
                    xx = x0 + rr.random() * (x1 - x0)
                    d.line((xx, y0 + 10, xx + rr.uniform(-8, 8), y1 - 14), fill=tuple(int(v * 0.86) for v in c) + (255,), width=6)
                x = x1 + N * 0.022
        out.paste(im.resize((n, n), Image.LANCZOS), (i * n, 0))
    out.save(f"{HEDEF}/kes.webp", quality=92, method=4, exact=True)


if __name__ == "__main__":
    at = Image.new("RGB", (W * 4, H * 24))
    for i, (ad, zem, yaz) in enumerate(APTLAR):
        at.paste(tabela((ad, "", zem, yaz, yaz, "playfair-display" if i % 2 else "poppins", 1)), ((i % 4) * W, (16 + i // 4) * H))
    for i, t in enumerate(YERLER):
        at.paste(tabela(t), ((i % 4) * W, (18 + i // 4) * H))
    for i, (_, liste) in enumerate(TURLER):
        for j, t in enumerate(liste):
            at.paste(tabela(t), ((j % 4) * W, (i * 2 + j // 4) * H))
    at.save(f"{HEDEF}/tabela.webp", quality=90, method=4)
    yol_isaretleri()
    kesikler()
