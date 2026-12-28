"""Odalardaki kâğıt, pano, afiş, ekran ve pencere manzarası resimleri: assets/pbr/resim_<ad>_renk.webp

python3 tools/resim_uret.py CAVEAT_YAZI_KLASORU SOKAK_GORUNTUSU
El yazısı: Caveat (SIL OFL). Bütün metinler, adlar ve resimler bu oyun için uyduruldu.
"""
import json, math, os, random, sys
import numpy as np
from PIL import Image, ImageDraw, ImageFilter, ImageFont

HEDEF = "assets/pbr"
YK = sys.argv[1] if len(sys.argv) > 1 else "/tmp/font"
R = random.Random(12)
nr = np.random.default_rng(12)


def yazi(ad, b):
    return ImageFont.truetype({"baslik": "assets/yazi/Oswald-SemiBold.ttf", "orta": "assets/yazi/Oswald-Medium.ttf", "duz": "assets/yazi/Inter-Regular.otf", "kalin": "assets/yazi/Inter-SemiBold.otf"}[ad], b)


def el(d, xy, metin, b, renk, kalin=False, orta=False):
    """El yazısı: Latin ve Türkçe harfler iki ayrı dosyadadır."""
    w = "700" if kalin else "400"
    a, e = (ImageFont.truetype(f"{YK}/caveat-{k}-{w}.ttf", b) for k in ("latin", "latin-ext"))
    def f(c):
        return e if c in "ğĞşŞİ₺" else a
    x, y = xy
    if orta:
        x -= sum(f(c).getlength(c) for c in metin) / 2
    for c in metin:
        d.text((x, y), c, font=f(c), fill=renk, anchor="ls")
        x += f(c).getlength(c)


def kaydet(im, ad, k=88):
    im.save(f"{HEDEF}/resim_{ad}_renk.webp", quality=k, method=6)


def kagit(w, h, renk=(243, 240, 231), leke=0.03):
    n = nr.normal(0, 2.2, (h, w, 1)) + (np.asarray(Image.fromarray((nr.random((6, 6)) * 255).astype(np.uint8)).resize((w, h), Image.BICUBIC), np.float32)[..., None] - 128) * leke * 2
    return Image.fromarray((np.array(renk) + n).clip(0, 255).astype(np.uint8))


def satirlar(d, x, y, w, n, ara, renk=(70, 74, 84), kal=3):
    for i in range(n):
        xx = x
        son = x + w * (R.uniform(0.45, 0.9) if i % 5 == 4 else R.uniform(0.9, 1.0))
        while xx < son:
            k = R.uniform(10, 46)
            d.rectangle((xx, y + i * ara, min(son, xx + k), y + i * ara + kal), fill=renk)
            xx += k + 7


def fiyat_tahtasi():
    im = Image.fromarray((np.array([38, 42, 40]) + nr.normal(0, 3, (680, 512, 1)) + 14 * np.asarray(Image.fromarray((nr.random((9, 5)) * 255).astype(np.uint8)).resize((512, 680), Image.BICUBIC), np.float32)[..., None] / 255).clip(0, 255).astype(np.uint8))
    d = ImageDraw.Draw(im)
    el(d, (256, 92), "Kalkan Fırını", 76, "#F3EBD8", True, True)
    d.line((60, 118, 452, 122), fill="#D9A441", width=4)
    for i, (a, b) in enumerate((("Somun ekmek", "10"), ("Köy ekmeği", "35"), ("Simit", "12"), ("Pide", "20"), ("Poğaça", "15"), ("Açma", "15"), ("Kurabiye kg", "180"))):
        y = 186 + i * 58
        el(d, (52, y), a, 50, "#EFE9DA")
        el(d, (392, y), b + " ₺", 50, "#F2C66B", True)
    el(d, (256, 632), "Veresiye yarın!", 46, "#E79C86", True, True)
    kaydet(im.filter(ImageFilter.GaussianBlur(0.6)), "fiyat")


def saat():
    b = 384
    im = Image.new("RGB", (b * 2, b * 2), "#F2EFE6"); d = ImageDraw.Draw(im); c = b
    for i in range(60):
        a = i * math.pi / 30; r0 = c * (0.80 if i % 5 == 0 else 0.86)
        d.line((c + r0 * math.sin(a), c - r0 * math.cos(a), c + c * 0.92 * math.sin(a), c - c * 0.92 * math.cos(a)), fill="#1B1C1E", width=12 if i % 5 == 0 else 5)
    f = yazi("kalin", 84)
    for i in range(1, 13):
        a = i * math.pi / 6
        d.text((c + c * 0.64 * math.sin(a), c - c * 0.64 * math.cos(a)), str(i), font=f, fill="#1B1C1E", anchor="mm")
    for a, r, w in ((6.75 * math.pi / 6, 0.42, 22), (45 * math.pi / 30, 0.66, 14)):
        d.line((c, c, c + c * r * math.sin(a), c - c * r * math.cos(a)), fill="#15161A", width=w)
    d.line((c, c, c + c * 0.7 * math.sin(2.1), c - c * 0.7 * math.cos(2.1)), fill="#B3261E", width=5)
    d.ellipse((c - 22, c - 22, c + 22, c + 22), fill="#15161A")
    kaydet(im.resize((b, b), Image.LANCZOS), "saat")


def takvim():
    im = kagit(360, 512, (247, 245, 238)); d = ImageDraw.Draw(im)
    d.rectangle((0, 0, 360, 96), fill="#A6281E"); d.text((180, 48), "ARALIK", font=yazi("baslik", 58), fill="white", anchor="mm")
    for i, g in enumerate("Pt Sa Ça Pe Cu Ct Pz".split()):
        d.text((40 + i * 47, 128), g, font=yazi("kalin", 20), fill="#A6281E" if i > 5 else "#33363C", anchor="mm")
    for g in range(1, 32):
        i = g
        d.text((40 + (i % 7) * 47, 172 + (i // 7) * 56), str(g), font=yazi("duz", 27), fill="#A6281E" if i % 7 == 6 else "#23262B", anchor="mm")
    d.ellipse((40 + (17 % 7) * 47 - 23, 172 + 2 * 56 - 22, 40 + (17 % 7) * 47 + 23, 172 + 2 * 56 + 22), outline="#1F4E9E", width=4)
    d.text((180, 486), "Kıyıkent Un ve Yem Tic.", font=yazi("orta", 22), fill="#555", anchor="mm")
    kaydet(im, "takvim")


def belge(ad, baslik, alt, renk="#7A5A1E"):
    im = kagit(512, 384, (246, 240, 222)); d = ImageDraw.Draw(im)
    for k, w in ((14, 5), (24, 2)):
        d.rectangle((k, k, 511 - k, 383 - k), outline=renk, width=w)
    d.text((256, 78), baslik, font=yazi("baslik", 38), fill="#2B2A28", anchor="mm")
    d.text((256, 122), alt, font=yazi("duz", 18), fill="#555", anchor="mm")
    satirlar(d, 80, 164, 350, 5, 20, (120, 114, 100), 4)
    d.ellipse((376, 270, 446, 340), outline="#2F4E92", width=4); d.ellipse((388, 282, 434, 328), outline="#2F4E92", width=2)
    el(d, (90, 328), "K. Yılmazer", 40, "#27408B")
    kaydet(im, ad)


def tutanak():
    im = kagit(362, 512); d = ImageDraw.Draw(im)
    d.text((181, 34), "KIYIKENT EMNİYET MÜDÜRLÜĞÜ", font=yazi("kalin", 15), fill="#222", anchor="mm")
    d.text((181, 58), "İFADE TUTANAĞI", font=yazi("baslik", 24), fill="#222", anchor="mm")
    satirlar(d, 32, 92, 296, 23, 15, (62, 64, 72), 3)
    el(d, (210, 480), "Imza", 30, "#27408B")
    kaydet(im, "tutanak")
    im = kagit(362, 512, (238, 234, 222)); d = ImageDraw.Draw(im)
    for i in range(20):
        d.line((20, 60 + i * 22, 342, 60 + i * 22), fill="#B9C6D6", width=1)
    el(d, (28, 56), "Fırın, Salı sabahı", 40, "#2A2F45", True)
    for i, t in enumerate(("03.10 kapı kapalı", "Anahtar kimde?", "Kasa boş, kilit sağlam", "Emre 05.40'ta gelmiş", "Kamera: eczane", "Borç defteri??", "Selim'i tekrar çağır", "Otopsi raporu bekleniyor", "Beyaz kamyonet!")):
        el(d, (30, 104 + i * 44), t, 34, "#2A3A78" if i != 8 else "#A62A22", i == 8)
    kaydet(im, "notlar")


def ekran():
    im = Image.new("RGB", (512, 288), "#0E2235"); d = ImageDraw.Draw(im)
    d.rectangle((0, 0, 512, 26), fill="#173B5B"); d.text((12, 13), "KIYIKENT EMNİYET · Olay kayıtları", font=yazi("kalin", 13), fill="#D6E6F2", anchor="lm")
    d.rectangle((0, 26, 118, 288), fill="#12304A")
    for i, t in enumerate(("Dosyalar", "Kişiler", "Araçlar", "Kameralar", "Raporlar")):
        d.text((14, 48 + i * 28), t, font=yazi("duz", 13), fill="#9FC0D8", anchor="lm")
    d.rectangle((130, 38, 500, 58), fill="#24506F")
    for i in range(9):
        y = 66 + i * 23
        d.rectangle((130, y, 500, y + 19), fill="#173A55" if i % 2 else "#1B4362")
        for x, w in ((138, 60), (214, 110), (340, 60), (430, 50)):
            d.rectangle((x, y + 7, x + w * R.uniform(0.6, 1), y + 11), fill="#8FB6D0")
    kaydet(im, "ekran")
    im = Image.new("RGB", (512, 288), "#0A0F12"); d = ImageDraw.Draw(im)
    for c in range(3):
        y = 60 + c * 82; pts = [(x, y + 26 * math.exp(-((x % 88) - 40) ** 2 / 14) * -1 + 9 * math.sin(x / 13 + c)) for x in range(0, 380, 2)]
        d.line(pts, fill=("#4BE08A", "#E8C34A", "#5AB7F0")[c], width=2)
    for i, t in enumerate(("36.2", "0.41", "7.35")):
        d.text((400, 48 + i * 82), t, font=yazi("orta", 40), fill=("#4BE08A", "#E8C34A", "#5AB7F0")[i], anchor="lm")
    kaydet(im, "ekran_lab")


def klavye():
    im = Image.new("RGB", (512, 176), "#1A1C1F"); d = ImageDraw.Draw(im)
    for r in range(5):
        x = 10
        for k in range(15):
            w = 28 if not (r == 4 and k == 4) else 150
            if x + w > 502: break
            d.rounded_rectangle((x, 10 + r * 32, x + w, 10 + r * 32 + 27), 4, fill="#2C2F33", outline="#0D0E10"); d.rectangle((x + 7, 17 + r * 32, x + 13, 24 + r * 32), fill="#A9AEB4")
            x += w + 4.5
    kaydet(im, "klavye")


def pano(sokak):
    """Vaka panosu: mantar, fotoğraflar, notlar, kırmızı ip."""
    w, h = 1024, 560
    n = np.asarray(Image.fromarray((nr.random((h // 3, w // 3)) * 255).astype(np.uint8)).resize((w, h), Image.BICUBIC), np.float32)[..., None] / 255
    im = Image.fromarray((np.array([176, 128, 80]) * (0.72 + 0.5 * n)).clip(0, 255).astype(np.uint8))
    d = ImageDraw.Draw(im)
    igne = []
    def yapistir(p, x, y, a):
        p = p.convert("RGBA").rotate(a, expand=True, resample=Image.BICUBIC)
        g = Image.new("RGBA", p.size, (0, 0, 0, 0)); g.putalpha(p.getchannel("A").point(lambda v: v // 2))
        im.paste(g.filter(ImageFilter.GaussianBlur(4)), (x + 4, y + 7), g.filter(ImageFilter.GaussianBlur(4))); im.paste(p, (x, y), p)
        igne.append((x + p.width // 2, y + 12))
    k = "/home/claude/x"
    foto = [Image.open(f).convert("RGB") for f in sokak]
    for i, (x, y, a) in enumerate(((60, 50, 4), (330, 30, -3), (620, 60, 2), (820, 270, -5), (110, 320, -4))):
        f = foto[i % len(foto)]; c = f.crop((int(f.width * 0.1 * i), int(f.height * 0.15), int(f.width * (0.1 * i + 0.42)), int(f.height * 0.72))).resize((170, 128))
        p = Image.new("RGB", (190, 168), "#F1EEE6"); p.paste(c, (10, 10)); yapistir(p, x, y, a)
    for x, y, a, r, t in ((480, 270, 3, "#F4E48E", ("Saat 03.10", "kim gördü?")), (330, 330, -6, "#F4E48E", ("Anahtar", "kimde?")), (650, 330, 4, "#BFE3C4", ("Kamyonet", "beyaz")), (860, 90, 3, "#F6B9A9", ("Borç", "240.000 ₺"))):
        p = Image.new("RGB", (124, 124), r); dd = ImageDraw.Draw(p)
        for i, s in enumerate(t): el(dd, (62, 56 + i * 34), s, 32, "#2A2C38", True, True)
        yapistir(p, x, y, a)
    p = kagit(150, 205); satirlar(ImageDraw.Draw(p), 16, 24, 118, 12, 14, (70, 70, 78), 3); yapistir(p, 560, 300, -2)
    d = ImageDraw.Draw(im)
    for a, b in ((0, 1), (1, 5), (5, 2), (2, 8), (5, 7), (4, 6), (6, 5), (3, 7)):
        d.line((*igne[a], *igne[b]), fill="#B21F1A", width=4)
    for x, y in igne:
        d.ellipse((x - 7, y - 7, x + 7, y + 7), fill="#D23A2C"); d.ellipse((x - 4, y - 5, x, y - 1), fill="#F4A79B")
    kaydet(im, "pano")


def harita():
    v = json.load(open("sehir/kiyikent.json", encoding="utf-8")); G = v["grid"]; s = 20
    im = Image.new("RGB", (len(G[0]) * s, (len(G) + 2) * s), "#7FA9B8"); d = ImageDraw.Draw(im)
    for z, r in enumerate(G):
        for x, c in enumerate(r):
            k = (x * s, z * s, x * s + s, z * s + s)
            d.rectangle(k, fill={"#": "#F6F0DC", "g": "#B5C890", "s": "#A5BB88", ".": "#E3DAC1"}.get(c, "#E3DAC1"))
            if c in "baP": d.rectangle((k[0] + 3, k[1] + 3, k[2] - 3, k[3] - 3), fill="#C9B391" if c != "P" else "#B9695A")
    d.rectangle((im.width - 300, 14, im.width - 14, 74), fill="#F6F0DC", outline="#444", width=3)
    d.text((im.width - 157, 44), "KIYIKENT", font=yazi("baslik", 38), fill="#2B2D33", anchor="mm")
    n = np.asarray(im, np.float32) + nr.normal(0, 3, (im.height, im.width, 1)); im = Image.fromarray(n.clip(0, 255).astype(np.uint8)); d = ImageDraw.Draw(im)
    for q in (0.33, 0.66):
        d.line((im.width * q, 0, im.width * q, im.height), fill="#CFC6AE", width=2)
    kaydet(im, "harita")


def manzara(yol):
    """Pencerenin dışındaki bulanık sokak: gündüz."""
    f = Image.open(yol).convert("RGB"); f = f.crop((0, int(f.height * 0.02), f.width, int(f.height * 0.7))).resize((512, 256)).filter(ImageFilter.GaussianBlur(7))
    a = np.asarray(f, np.float32) / 255; y = np.linspace(1, 0, 256)[:, None, None]
    gok = np.array([0.80, 0.90, 1.0]); a = a ** 0.7 * (1 - 0.55 * y) + gok * 0.55 * y
    kaydet(Image.fromarray((a * 255).clip(0, 255).astype(np.uint8)), "manzara")


def tablo():
    """Deniz manzarası yağlı boya."""
    w, h = 512, 340; im = Image.new("RGB", (w, h)); d = ImageDraw.Draw(im)
    for y in range(h):
        t = y / h; c = [int(a + (b - a) * min(1, t * 2)) for a, b in zip((120, 158, 190), (240, 205, 160))] if t < 0.5 else [int(a + (b - a) * (t - 0.5) * 2) for a, b in zip((92, 132, 150), (30, 66, 88))]
        d.line((0, y, w, y), fill=tuple(c))
    d.polygon([(0, 170), (90, 120), (190, 150), (260, 128), (330, 170)], fill="#6B7F86")
    for x, y, b in ((330, 205, 1.0), (180, 192, 0.55)):
        d.polygon([(x - 50 * b, y), (x + 56 * b, y - 4), (x + 40 * b, y + 18 * b), (x - 40 * b, y + 18 * b)], fill="#7A2E22"); d.polygon([(x, y - 90 * b), (x + 44 * b, y - 8), (x, y - 6)], fill="#F2E7CF")
    for i in range(2600):
        x, y = R.randrange(w), R.randrange(h); c = im.getpixel((x, y)); k = R.uniform(0.86, 1.14); l = R.randint(5, 22)
        d.line((x, y, min(w - 1, x + l), y + R.randint(-2, 2)), fill=tuple(min(255, int(v * k)) for v in c), width=R.randint(2, 4))
    kaydet(im, "tablo")


def bayrak():
    b = 384; w, h = int(b * 1.5), b; im = Image.new("RGB", (w * 2, h * 2), "#C8102E"); d = ImageDraw.Draw(im); G = h * 2
    def daire(x, r, c): d.ellipse((x - r, G / 2 - r, x + r, G / 2 + r), fill=c)
    daire(G * 0.5, G * 0.25, "white"); daire(G * 0.5625, G * 0.2, "#C8102E")
    cx, r = G * (0.5625 - 0.2 + 1 / 3 + 0.125), G * 0.125
    p = [(cx + (r if i % 2 == 0 else r * 0.382) * math.cos(math.pi + i * math.pi / 5), G / 2 + (r if i % 2 == 0 else r * 0.382) * math.sin(math.pi + i * math.pi / 5)) for i in range(10)]
    d.polygon(p, fill="white"); kaydet(im.resize((w, h), Image.LANCZOS), "bayrak")


def afisler():
    im = Image.new("RGB", (384, 540), "#F3E9D2"); d = ImageDraw.Draw(im)
    d.rectangle((0, 0, 384, 120), fill="#8C3B1E"); d.text((192, 60), "EKMEK İSRAF\nETMEYELİM", font=yazi("baslik", 40), fill="#F7EEDC", anchor="mm", align="center", spacing=2)
    for i in range(3):
        y = 220 + i * 74; d.ellipse((70, y - 34, 314, y + 34), fill=("#B9702F", "#C78038", "#AA6227")[i])
        for k in range(4): d.line((110 + k * 46, y - 18, 136 + k * 46, y + 16), fill="#E9BD7C", width=7)
    d.text((192, 480), "Bayat ekmeği değerlendir", font=yazi("kalin", 22), fill="#5A2A16", anchor="mm"); kaydet(im, "afis_ekmek")
    im = Image.new("RGB", (384, 540), "#E9EEF1"); d = ImageDraw.Draw(im)
    d.rectangle((0, 0, 384, 110), fill="#1E4E79"); d.text((192, 55), "HAKLARINIZ", font=yazi("baslik", 52), fill="white", anchor="mm")
    for i, t in enumerate(("Susma hakkı", "Avukat isteme hakkı", "Yakınına haber verme", "Suçlamayı öğrenme", "Tercüman hakkı")):
        d.ellipse((34, 150 + i * 72, 58, 174 + i * 72), fill="#1E4E79"); d.text((74, 162 + i * 72), t, font=yazi("kalin", 24), fill="#22303C", anchor="lm")
    kaydet(im, "afis_haklar")
    im = Image.new("RGB", (384, 540), "#F6F7F4"); d = ImageDraw.Draw(im)
    d.text((192, 40), "EL YIKAMA", font=yazi("baslik", 40), fill="#1F6E5C", anchor="mm")
    for i in range(6):
        x, y = 24 + (i % 2) * 172, 84 + (i // 2) * 148; d.rounded_rectangle((x, y, x + 160, y + 134), 12, fill="#D8ECE5"); d.ellipse((x + 45, y + 24, x + 115, y + 94), fill="#EFC3A2"); d.text((x + 18, y + 20), str(i + 1), font=yazi("baslik", 26), fill="#1F6E5C", anchor="mm")
    kaydet(im, "afis_el")
    im = Image.new("RGB", (512, 700), "#F4F1E6"); d = ImageDraw.Draw(im)  # anatomi levhası
    d.text((256, 40), "İNSAN İSKELETİ", font=yazi("baslik", 40), fill="#3A3A38", anchor="mm"); k = "#B9A98A"
    d.ellipse((222, 80, 290, 164), fill=k); d.rectangle((250, 164, 262, 400), fill=k)
    for i in range(8): d.arc((190 + i, 190 + i * 20, 322 - i, 240 + i * 20), 200, 340, fill=k, width=8)
    d.polygon([(206, 380), (306, 380), (284, 440), (228, 440)], fill=k)
    for s in (-1, 1):
        d.line((256 + s * 62, 196, 256 + s * 92, 310, 256 + s * 104, 420), fill=k, width=13, joint="curve"); d.line((256 + s * 34, 430, 256 + s * 42, 545, 256 + s * 40, 660), fill=k, width=16, joint="curve")
    for i in range(9): y = 110 + i * 58; d.line((330, y, 420, y), fill="#777", width=2); satirlar(d, 426, y - 4, 66, 1, 10, (90, 90, 90), 5)
    kaydet(im, "afis_iskelet")


def kitap_sirtlari():
    im = Image.new("RGB", (1024, 256), "#201A16"); d = ImageDraw.Draw(im); x = 0
    P = ["#6B2420", "#23364E", "#2F4A3A", "#7A5A28", "#4A2E4A", "#8C7F66", "#1F2A33", "#93402B", "#3D4B57"]
    while x < 1024:
        w = R.randint(22, 48); h = R.randint(196, 250); c = R.choice(P); d.rectangle((x, 256 - h, x + w - 2, 256), fill=c)
        d.rectangle((x, 256 - h + 24, x + w - 2, 256 - h + 30), fill="#C9A75A"); d.rectangle((x, 226, x + w - 2, 231), fill="#C9A75A"); d.rectangle((x + w * 0.3, 256 - h + 60, x + w * 0.62, 190), fill="#D9C48C"); d.line((x + 2, 256 - h, x + 2, 256), fill="#00000055"); x += w
    kaydet(im, "kitaplar")
    im = Image.new("RGB", (1024, 256), "#1C1C1C"); d = ImageDraw.Draw(im); x = 0
    P = ["#2C4F86", "#A9302A", "#33363B", "#2E7050", "#C9A22E", "#E7E3D8"]
    while x < 1024:
        w = R.choice((46, 58, 58)); c = R.choice(P); d.rectangle((x, 6, x + w - 2, 256), fill=c); d.rectangle((x + 8, 44, x + w - 10, 120), fill="#F3F0E6"); satirlar(d, x + 12, 56, w - 26, 4, 14, (60, 60, 60), 4); d.ellipse((x + w / 2 - 10, 196, x + w / 2 + 9, 215), fill="#9A9DA1", outline="#444", width=3); x += w
    kaydet(im, "klasorler")


def izler():
    """Yere dökülmüş un ve tebeşir çizgisi (delil_uret.py çizer) odanın zeminine yatar."""
    for a in ("un", "tebesir"):
        Image.open(f"assets/doku/delil/{a}.png").convert("RGBA").save(f"{HEDEF}/resim_{a}_renk.webp", quality=90, method=6)


if __name__ == "__main__":
    izler()
    S = sys.argv[2:]
    fiyat_tahtasi(); saat(); takvim(); tutanak(); ekran(); klavye(); harita(); tablo(); bayrak(); afisler(); kitap_sirtlari()
    belge("ruhsat", "İŞ YERİ AÇMA RUHSATI", "Kıyıkent Belediyesi · Kalkan Fırını", "#2F4E92"); belge("diploma", "DİPLOMA", "Hukuk Fakültesi")
    pano(S); manzara(S[0])
