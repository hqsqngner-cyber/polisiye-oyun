"""Şehir dokuları: cephe ve zemin dizileri, dükkân tabelaları, yol çizgileri, delikli parçalar.

python3 tools/sehir_doku.py YAZI_KLASORU   ->  assets/sehir/*.webp
Dizi dokular (sampler2DArray): dilim numaraları aşağıdaki CEPHE ve ZEMIN listelerinin sırasıdır; Blender aracı
(tools/blender/yapilib.py) ve gölgelendirici aynı numaraları kullanır. Kaynak yüzeyler assets/pbr (CC0), gerisi burada hesaplanır.
"""
import os, sys
import numpy as np
from PIL import Image, ImageDraw, ImageFilter, ImageFont

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from pbr_uret import gurultu, normal_yap, notr, karolar

PBR, HEDEF = "assets/pbr", "assets/sehir"

# ad -> bir döşemenin metre karşılığı
CEPHE = {"siva": 2.4, "kaba_siva": 2.0, "eski_siva": 5.0, "tugla": 1.4, "beyaz_tugla": 1.4, "kesme_tas": 2.4, "beton": 2.5, "btb": 1.0,
         "granit": 1.8, "ahsap": 1.6, "boya": 1.0, "celik": 1.0, "kiremit": 1.8, "bitum": 2.0, "kepenk": 1.0, "oluklu": 1.6,
         "yali": 1.6, "kompozit": 2.4, "tente": 1.2, "mermer": 1.6, "moloz": 2.4, "plastik": 1.0, "izgara": 0.62, "traverten": 2.4,
         "sirli": 0.8, "pas": 1.5, "yaprak": 1.2, "kalas": 1.6, "duz": 1.0, "panel_gunes": 1.0, "cimento": 3.0, "camur": 2.0}
ZEMIN = {"asfalt": 3.0, "yamali": 6.0, "kilitli": 1.6, "karo": 1.6, "kup": 1.6, "cimen": 3.0, "toprak": 3.0, "kum": 3.0}


def oku(ad, boy):
    r = np.asarray(Image.open(f"{PBR}/{ad}_renk.webp").convert("RGB").resize((boy, boy), Image.LANCZOS), np.float32) / 255
    n = np.asarray(Image.open(f"{PBR}/{ad}_normal.webp").convert("RGB").resize((boy, boy), Image.LANCZOS), np.float32) / 255
    return r, n[..., :2], n[..., 2]


def rgb(h):
    return np.array([int(h[i:i + 2], 16) / 255 for i in (1, 3, 5)], np.float32)


def duz(boy, renk, puruz, h=None, guc=1.0):
    c = np.ones((boy, boy, 3), np.float32) * (rgb(renk) if isinstance(renk, str) else renk)
    n = normal_yap(h if h is not None else np.zeros((boy, boy), np.float32), guc)[..., :2]
    p = np.ones((boy, boy), np.float32) * puruz
    return c, n, p


def esikle(a, alt, ust):
    t = np.clip((a - alt) / (ust - alt), 0, 1)
    return t * t * (3 - 2 * t)


def cephe(ad, b):
    y, x = np.mgrid[0:b, 0:b].astype(np.float32) / b
    g5, g20, g90 = gurultu(b, 5, 41), gurultu(b, 20, 42), gurultu(b, 90, 43, 2)
    if ad in ("siva", "kaba_siva", "tugla", "beyaz_tugla", "kesme_tas", "beton", "boya", "celik", "plastik", "kalas"):
        c, n, p = oku(ad, b)
        if ad == "siva":  # silikonlu dış cephe boyası: ince pütür, hafif akıntı
            c = c * (0.96 + 0.08 * g90[..., None])
            n = np.clip(n + (normal_yap(gurultu(b, 128, 44, 2), 3.0)[..., :2] - 0.5) * 0.7, 0, 1)
        if ad == "tugla":
            c = c * np.array([0.92, 0.94, 0.95])
        return c, n, p
    if ad == "eski_siva":  # yer yer dökülmüş boya, altından gri sıva; kılcal çatlaklar
        c, n, p = oku("kaba_siva", b)
        m = esikle(gurultu(b, 4, 51) * 0.6 + gurultu(b, 16, 52) * 0.4, 0.60, 0.64)
        k = np.abs(gurultu(b, 6, 53, 5) - 0.5)
        cat = 1 - esikle(k, 0.0, 0.006)
        ic = np.array([0.56, 0.53, 0.48]) * (0.8 + 0.4 * g20[..., None])
        c = c * (1 - m[..., None]) + ic * m[..., None]
        c = c * (1 - 0.35 * cat[..., None]) * (0.90 + 0.2 * g5[..., None])
        n = np.clip(n + normal_yap(-m * 0.5 + g20 * m * 0.4, 6.0)[..., :2] - 0.5, 0, 1)
        return c, n, np.clip(p + 0.05, 0, 1)
    if ad == "btb":  # 2,5 cm cam mozaik
        h, no, m = karolar(b, 40, 40, 0.0011, 0.002)
        r = np.random.default_rng(3)
        k = (0.80 + r.normal(0, 0.075, 1600))[no]
        c = np.repeat((k * (1 - m) + 0.62 * m)[..., None], 3, 2)
        return c, normal_yap(h * 0.35, 6.0)[..., :2], 0.22 + 0.6 * m
    if ad == "granit":
        n1, n2, n3 = gurultu(b, 128, 61, 2), gurultu(b, 170, 62, 1), gurultu(b, 60, 63, 2)
        c = np.array([0.145, 0.145, 0.15]) * (0.6 + 0.9 * n1[..., None])
        c = c + np.array([0.42, 0.40, 0.38]) * esikle(n2, 0.72, 0.9)[..., None] + np.array([0.16, 0.12, 0.10]) * esikle(n3, 0.6, 0.8)[..., None]
        h, no, m = karolar(b, 2, 3, 0.0012, 0.0015)
        return c * (1 - 0.8 * m[..., None]), normal_yap(h * 0.3, 4.0)[..., :2], 0.16 + 0.5 * m
    if ad == "ahsap":
        c, n, p = oku("ceviz", b)
        return c * 1.15, n, np.clip(p * 1.05, 0, 1)
    if ad == "kiremit":  # Marsilya kiremidi: 6 sıra x 8 sütun, her sıra yarım kaymasız, alt kenarı kalın
        ns, nk = 6, 8
        sy, sx = np.floor(y * ns), np.floor(x * nk)
        fy, fx = y * ns - sy, x * nk - sx
        oluk = 0.5 + 0.5 * np.cos((fx - 0.32) * 2 * np.pi)
        oluk = np.where(fx > 0.84, 0.95 - (fx - 0.84) * 1.2, oluk ** 0.8 * 0.85)
        h = oluk * 0.55 + (fy) * 0.75
        r = np.random.default_rng(9)
        no = (sy * nk + sx).astype(int)
        ton = r.normal(1, 0.10, ns * nk)[no]
        kay = r.random(ns * nk)[no]
        c = (rgb("#A4573A") * (1 - kay[..., None] * 0.35) + rgb("#8A4630") * kay[..., None] * 0.35) * ton[..., None]
        yosun = esikle(gurultu(b, 9, 71) * 0.7 + g90 * 0.3, 0.54, 0.72)[..., None]
        c = c * (1 - 0.45 * yosun) + np.array([0.26, 0.25, 0.20]) * 0.45 * yosun
        golge = 1 - 0.65 * esikle(1 - fy, 0.0, 0.10) * (1 - esikle(1 - fy, 0.10, 0.16)) * 0 - 0.55 * (1 - esikle(fy, 0.0, 0.10))
        c = c * (golge * (0.72 + 0.35 * oluk))[..., None]
        return c, normal_yap(h, 9.0)[..., :2], 0.78 + 0.1 * g20
    if ad == "bitum":  # çatı örtüsü: arduazlı membran, ek yerleri
        c = np.array([0.36, 0.36, 0.35]) * (0.75 + 0.5 * gurultu(b, 170, 81, 1)[..., None]) * (0.8 + 0.35 * g5[..., None])
        ek = 1 - esikle(np.abs((x * 2) % 1 - 0.5), 0.0, 0.012)
        c = c * (1 - 0.35 * ek[..., None])
        return c, normal_yap(gurultu(b, 170, 81, 1) * 0.3 + ek * 0.4, 3.0)[..., :2], 0.92 - 0.0 * g5
    if ad == "kepenk":  # sarmal kepenk: 9 cm lamel
        f = (y * 11) % 1
        h = np.sqrt(np.clip(1 - (f * 2 - 1) ** 2, 0, 1))
        c = np.repeat((0.80 * (0.70 + 0.32 * esikle(f, 0.02, 0.2)) * (0.92 + 0.12 * g5))[..., None], 3, 2)
        return c, normal_yap(h * 0.9, 7.0)[..., :2], 0.42 + 0.15 * g20
    if ad == "oluklu":  # trapez sac, dikey
        f = (x * 8) % 1
        h = esikle(f, 0.08, 0.22) * (1 - esikle(f, 0.58, 0.72))
        leke = esikle(gurultu(b, 7, 91), 0.55, 0.8)
        c = np.repeat((0.78 * (0.92 + 0.12 * g20))[..., None], 3, 2)
        c = c * (1 - 0.30 * leke[..., None]) + np.array([0.40, 0.24, 0.14]) * 0.22 * leke[..., None]
        return c, normal_yap(h * 1.6, 7.0)[..., :2], 0.45 + 0.3 * leke
    if ad == "yali":  # yalı baskısı ahşap kaplama: 16 cm yatay tahtalar, eskimiş boya
        ns = 10
        sy = np.floor(y * ns); fy = y * ns - sy
        r = np.random.default_rng(12)
        ton = r.normal(1, 0.05, ns)[sy.astype(int)]
        kayma = r.random(ns)[sy.astype(int)]
        damar = np.asarray(Image.fromarray(gurultu(b, 64, 95, 3)).resize((b * 6, b), Image.BICUBIC))[:, :b]
        ek = 1 - esikle(np.abs(((x + kayma) % 1) - 0.5), 0.0, 0.0025)
        dok = esikle(damar * 0.6 + g20 * 0.4, 0.60, 0.68)
        c = np.repeat((0.82 * ton * (0.90 + 0.2 * damar))[..., None], 3, 2)
        c = c * (1 - dok[..., None] * 0.7) + np.array([0.40, 0.33, 0.26]) * dok[..., None] * 0.7
        c = c * (1 - 0.55 * (1 - esikle(fy, 0.0, 0.09)))[..., None] * (1 - 0.4 * ek[..., None])
        return c, normal_yap(fy * 0.9 + damar * 0.12 - ek * 0.3, 7.0)[..., :2], 0.70 + 0.15 * damar
    if ad == "kompozit":  # alüminyum kompozit panel 120x80
        h, no, m = karolar(b, 2, 3, 0.0028, 0.002)
        r = np.random.default_rng(14)
        c = np.repeat((0.80 * r.normal(1, 0.015, 6)[no] * (0.97 + 0.05 * g5) * (1 - 0.85 * m))[..., None], 3, 2)
        n = normal_yap(h * 0.5 + g5 * 0.05, 5.0)[..., :2] + r.normal(0, 0.006, (6, 2))[no]
        return c, n, 0.32 + 0.4 * m
    if ad == "tente":  # çizgili tente bezi: koyu bant (renkle çarpılır), açık bant
        s = ((x * 4) % 1) < 0.5
        dok = 0.94 + 0.06 * np.sin(x * b * 1.6) * np.sin(y * b * 1.6)
        c = np.repeat((np.where(s, 0.92, 0.42) * dok * (0.90 + 0.14 * g5))[..., None], 3, 2)
        return c, normal_yap(g90 * 0.15, 2.0)[..., :2], np.full((b, b), 0.9, np.float32)
    if ad == "mermer":
        t = np.abs(gurultu(b, 4, 101, 5) - 0.5)
        dam = 1 - esikle(t, 0.0, 0.05)
        c = np.array([0.80, 0.79, 0.76]) * (0.90 + 0.12 * g20[..., None]) * (1 - 0.22 * dam[..., None])
        return c, normal_yap(g90 * 0.05, 1.0)[..., :2], 0.30 + 0.15 * g5
    if ad == "moloz":
        c, n, p = oku("sur_tasi", b)
        g = c.mean(-1, keepdims=True)
        return (g + (c - g) * 0.42) * np.array([0.98, 0.95, 0.90]), n, p  # güneşte solmuş moloz taş
    if ad == "izgara":  # klima dış ünitesi önü: yuvarlak fan ızgarası
        r = np.hypot(x - 0.5, y - 0.5)
        a = np.arctan2(y - 0.5, x - 0.5)
        ic = 1 - esikle(r, 0.43, 0.44)
        tel = np.maximum(1 - esikle(np.abs(((r * 26) % 1) - 0.5), 0.12, 0.22), 1 - esikle(np.abs(((a / (2 * np.pi) * 10) % 1) - 0.5), 0.02, 0.035))
        gob = 1 - esikle(r, 0.07, 0.08)
        kanat = 0.10 + 0.07 * (np.sin(a * 5 + r * 9) > 0)
        c = np.where(ic > 0.5, np.maximum(kanat, tel * 0.66), 0.82)
        c = np.where(gob > 0.5, 0.70, c)
        c = np.repeat((c * (0.92 + 0.1 * g5))[..., None], 3, 2)
        return c, normal_yap(np.where(ic > 0.5, tel * 0.6, 0.9), 4.0)[..., :2], np.full((b, b), 0.5, np.float32)
    if ad == "traverten":
        h, no, m = karolar(b, 3, 6, 0.0012, 0.002, True)
        r = np.random.default_rng(15)
        dam = np.asarray(Image.fromarray(gurultu(b, 32, 105, 4)).resize((b * 5, b), Image.BICUBIC))[:, 700:700 + b]
        del_ = esikle(gurultu(b, 100, 106, 2) * 0.7 + dam * 0.4, 0.70, 0.76)
        c = np.array([0.80, 0.72, 0.60]) * (r.normal(1, 0.05, 18)[no] * (0.84 + 0.3 * dam))[..., None] * (1 - 0.35 * del_[..., None]) * (1 - 0.45 * m[..., None])
        return c, normal_yap(h * 0.4 - del_ * 0.3, 4.0)[..., :2], 0.55 + 0.2 * del_
    if ad == "sirli":  # 10x20 dış cephe seramiği
        h, no, m = karolar(b, 4, 8, 0.004, 0.006, True)
        r = np.random.default_rng(16)
        c = np.repeat((0.80 * r.normal(1, 0.06, 32)[no] * (1 - m) + 0.55 * m)[..., None], 3, 2) * (0.92 + 0.1 * g5[..., None])
        n = normal_yap(h * 0.8, 5.0)[..., :2] + r.normal(0, 0.012, (32, 2))[no] * (1 - m[..., None])
        return c, n, 0.20 + 0.6 * m
    if ad == "pas":
        t = esikle(gurultu(b, 8, 111, 5), 0.3, 0.75)[..., None]
        c = np.array([0.36, 0.20, 0.12]) * (1 - t) + np.array([0.20, 0.15, 0.13]) * t
        return c, normal_yap(g90 * 0.4, 4.0)[..., :2], 0.75 + 0.1 * g20
    if ad == "yaprak":  # sık yaprak örtüsü (saksı, sarmaşık, çit)
        im = Image.new("RGB", (b, b), "#141D0E")
        yk = Image.new("L", (b, b), 0)
        d, e = ImageDraw.Draw(im), ImageDraw.Draw(yk)
        r = np.random.default_rng(17)
        for i in range(2600):
            cx, cy, a, s = r.random() * b, r.random() * b, r.random() * 6.283, b * (0.016 + 0.014 * r.random())
            t = i / 2600
            k = 0.35 + 0.65 * t
            renk = tuple(int(255 * k * v * (0.85 + 0.3 * r.random())) for v in (0.30, 0.43, 0.17))
            for ox in (-b, 0, b):
                for oy in (-b, 0, b):
                    if -s * 2 < cx + ox < b + s * 2 and -s * 2 < cy + oy < b + s * 2:
                        p = [(cx + ox + np.cos(a) * u * s - np.sin(a) * v * s, cy + oy + np.sin(a) * u * s + np.cos(a) * v * s)
                             for u, v in ((-1.3, 0), (-0.5, 0.55), (0.4, 0.5), (1.4, 0), (0.4, -0.5), (-0.5, -0.55))]
                        d.polygon(p, fill=renk); e.polygon(p, fill=int(60 + 190 * t))
        h = np.asarray(yk.filter(ImageFilter.GaussianBlur(1.2)), np.float32) / 255
        return np.asarray(im, np.float32) / 255, normal_yap(h, 2.5)[..., :2], np.full((b, b), 0.62, np.float32)
    if ad == "duz":
        return duz(b, "#D8D8D8", 0.55, gurultu(b, 60, 121, 2) * 0.1, 1.0)
    if ad == "panel_gunes":
        f = np.minimum(np.abs((x * 6) % 1 - 0.5), np.abs((y * 10) % 1 - 0.5))
        c = np.array([0.03, 0.05, 0.10]) * (0.9 + 0.3 * g5[..., None]) + 0.22 * (np.maximum(np.abs((x * 6) % 1 - 0.5), np.abs((y * 10) % 1 - 0.5)) > 0.47)[..., None]
        return c.astype(np.float32), normal_yap(g5 * 0, 1.0)[..., :2], np.full((b, b), 0.10, np.float32)
    if ad == "cimento":  # yağmur izli çıplak beton/şap
        c, n, p = oku("beton", b)
        iz = np.asarray(Image.fromarray(gurultu(b, 48, 131, 3)).resize((b, b * 8), Image.BICUBIC))[:b]
        return c * (0.72 + 0.45 * iz[..., None]) * (0.85 + 0.25 * g5[..., None]), n, p
    if ad == "camur":
        c, n, p = oku("toprak", b)
        return c, n, p
    raise KeyError(ad)


def taslar(b, adet, tohum, sikis=1.0):
    """Asfalt çakılı: birleşen Voronoi hücreleri. (kenara uzaklık, hücre no)"""
    r = np.random.default_rng(tohum)
    k = adet
    px, py = r.random((k, k)), r.random((k, k))
    y, x = np.mgrid[0:b, 0:b].astype(np.float32) * (k / b)
    ix, iy = np.floor(x).astype(int), np.floor(y).astype(int)
    d1 = np.full((b, b), 9.0, np.float32); d2 = d1.copy(); no = np.zeros((b, b), int)
    for oy in (-1, 0, 1):
        for ox in (-1, 0, 1):
            jx, jy = (ix + ox) % k, (iy + oy) % k
            d = np.hypot(ix + ox + 0.5 + (px[jy, jx] - 0.5) * 0.9 - x, iy + oy + 0.5 + (py[jy, jx] - 0.5) * 0.9 - y).astype(np.float32)
            yeni = d < d1
            d2 = np.where(yeni, d1, np.minimum(d2, d)); no = np.where(yeni, jy * k + jx, no); d1 = np.where(yeni, d, d1)
    return d2 - d1, no


def zemin(ad, b):
    y, x = np.mgrid[0:b, 0:b].astype(np.float32) / b
    g5, g20, g90 = gurultu(b, 5, 141), gurultu(b, 20, 142), gurultu(b, 90, 143, 2)
    r = np.random.default_rng(18)
    if ad in ("asfalt", "yamali"):
        k = 230 if ad == "asfalt" else 256
        d, no = taslar(b, k, 19)
        ton = r.normal(0, 1, k * k)[no]
        acik = (r.random(k * k) > 0.90)[no]
        c = np.array([0.225, 0.225, 0.23]) * (1 + 0.16 * ton[..., None]) + 0.13 * (acik * esikle(d, 0.1, 0.4))[..., None]
        zift = 1 - esikle(d, 0.02, 0.22)
        c = c * (1 - 0.45 * zift[..., None]) * (0.86 + 0.28 * g5[..., None])
        h = esikle(d, 0.0, 0.45) * 0.55 + g20 * 0.3
        p = 0.86 + 0.08 * g20
        # çatlak ağı ve ziftle kapatılmış çatlaklar
        k1 = np.abs(gurultu(b, 3, 146, 6) - 0.5)
        cat = 1 - esikle(k1, 0.0, 0.0035)
        maske = esikle(gurultu(b, 4, 147, 2), 0.50, 0.62)
        cat = cat * maske
        c = c * (1 - 0.7 * cat[..., None]); h = h - cat * 0.6
        if ad == "yamali":  # kazılıp kapatılmış yerler, zift kenarlı
            for (x0, y0, w, hh, t) in ((0.08, 0.12, 0.20, 0.50, 0.84), (0.55, 0.60, 0.32, 0.17, 1.14), (0.62, 0.08, 0.13, 0.28, 0.88)):
                kx = np.minimum(x - x0, x0 + w - x) + (g20 - 0.5) * 0.012; ky = np.minimum(y - y0, y0 + hh - y) + (g20 - 0.5) * 0.012
                u = np.minimum(kx, ky)
                ic = esikle(u, 0.0, 0.003)
                ken = 1 - esikle(np.abs(u), 0.001, 0.006)
                c = c * (1 - ic[..., None] * (1 - t)) if t < 1 else c * (1 + ic[..., None] * (t - 1))
                c = c * (1 - 0.38 * ken[..., None]); h = h + ic * 0.12; p = p - 0.25 * ken
        return c, normal_yap(h, 5.0)[..., :2], p
    if ad == "kilitli":  # kilitli parke taşı 20x10, balıksırtı düzeni
        n = 16  # 10 cm hücre
        gx, gy = np.floor(x * n).astype(int), np.floor(y * n).astype(int)
        t = (gx + gy) % 4  # 0,1: yatay çift; 2,3: dikey çift (klasik 45° basamak düzeni)
        yat = (gx - gy) % 4
        # balıksırtı: hücre (gx-gy)%4 -> 0: yatay sol, 1: yatay sağ, 2: dikey alt, 3: dikey üst
        fx, fy = x * n - gx, y * n - gy
        sx = np.where(yat == 0, 0, np.where(yat == 1, 1, 0)); 
        ux = np.where(yat < 2, (fx + (yat == 1)) / 2, fx)
        uy = np.where(yat >= 2, (fy + (yat == 2)) / 2, fy)
        kx = np.minimum(ux, 1 - ux) * np.where(yat < 2, 0.2, 0.1); ky = np.minimum(uy, 1 - uy) * np.where(yat >= 2, 0.2, 0.1)
        d = np.minimum(kx, ky)
        ox = (gx - (yat == 1)) % n; oy = (gy - (yat == 2)) % n
        no = (oy * n + ox) * 2 + (yat >= 2)
        h = esikle(d, 0.0015, 0.008)
        ton = r.normal(1, 0.07, n * n * 2)[no]
        c = np.array([0.47, 0.455, 0.43]) * (ton * (0.86 + 0.24 * g90) * (0.86 + 0.26 * g5))[..., None]
        kum = 1 - esikle(d, 0.0008, 0.004)
        c = c * (1 - kum[..., None]) + np.array([0.30, 0.27, 0.22]) * (0.7 + 0.6 * g90[..., None]) * kum[..., None]
        return c, normal_yap(h * 0.9 + g90 * 0.15 + r.normal(0, 0.04, n * n * 2)[no], 6.0)[..., :2], 0.86 + 0.06 * g20
    if ad == "karo":  # 40x40 kaldırım karosu, dört dilimli kabartma, birkaçı kırık
        h, no, m = karolar(b, 4, 4, 0.0022, 0.003)
        h2, _, m2 = karolar(b, 12, 12, 0.0010, 0.0022)
        ton = r.normal(1, 0.055, 16)[no]
        c = np.array([0.56, 0.545, 0.51]) * (ton * (0.86 + 0.26 * g90) * (0.80 + 0.36 * g5))[..., None]
        k = np.abs(gurultu(b, 4, 151, 4) - 0.5)
        cat = (1 - esikle(k, 0.0, 0.003)) * np.isin(no, (5, 10))
        c = c * (1 - 0.35 * m2[..., None]) * (1 - 0.6 * np.maximum(m, cat)[..., None])
        sakiz = esikle(gurultu(b, 50, 152, 1), 0.93, 0.96)
        c = c * (1 - 0.45 * sakiz[..., None])
        return c, normal_yap(h * 0.8 + h2 * 0.5 + g90 * 0.12 - cat * 0.4, 6.0)[..., :2], 0.85 + 0.07 * g20
    if ad == "kup":  # granit küp taş (eski çarşı)
        d, no = taslar(b, 14, 23)
        d = d + (g20 - 0.5) * 0.08
        h = esikle(d, 0.03, 0.40)
        ton = r.normal(1, 0.13, 14 * 14)[no]
        c = np.array([0.42, 0.40, 0.38]) * (ton * (0.80 + 0.36 * g90) * (0.65 + 0.45 * h))[..., None]
        m = 1 - esikle(d, 0.02, 0.07)
        c = c * (1 - m[..., None]) + np.array([0.24, 0.22, 0.18]) * m[..., None]
        return c, normal_yap(h * 2.2 + g90 * 0.2, 6.0)[..., :2], 0.72 + 0.2 * m
    if ad == "cimen":
        im = Image.new("RGB", (b, b), "#2C3517"); yk = Image.new("L", (b, b), 40)
        d, e = ImageDraw.Draw(im), ImageDraw.Draw(yk)
        renkler = [(74, 92, 38), (88, 104, 44), (62, 80, 32), (104, 112, 52), (122, 116, 66), (70, 90, 40)]
        N = 26000
        for i in range(N):
            cx, cy, a, s = r.random() * b, r.random() * b, r.random() * 6.283, b * (0.008 + 0.012 * r.random())
            t = i / N
            renk = tuple(int(v * (0.55 + 0.5 * t)) for v in renkler[r.integers(0, 6)])
            for ox in (-b, 0, b):
                for oy in (-b, 0, b):
                    if -s < cx + ox < b + s and -s < cy + oy < b + s:
                        p = (cx + ox, cy + oy, cx + ox + np.cos(a) * s, cy + oy + np.sin(a) * s)
                        d.line(p, fill=renk, width=2); e.line(p, fill=int(70 + 180 * t), width=2)
        c = np.asarray(im, np.float32) / 255 * (0.80 + 0.4 * g5[..., None])
        kuru = esikle(gurultu(b, 6, 161), 0.55, 0.8)[..., None] * 0.45
        c = c * (1 - kuru) + np.array([0.40, 0.36, 0.20]) * kuru * (0.6 + 0.8 * g90[..., None])
        return c, normal_yap(np.asarray(yk, np.float32) / 255, 1.6)[..., :2], np.full((b, b), 0.88, np.float32)
    if ad == "toprak":
        c, n, p = oku("toprak", b)
        return c, n, p
    if ad == "kum":
        c = np.array([0.66, 0.56, 0.42]) * (0.80 + 0.36 * gurultu(b, 256, 171, 1)[..., None]) * (0.9 + 0.2 * g5[..., None])
        dal = np.sin((y * 14 + g5 * 1.6) * 2 * np.pi) * 0.5 + 0.5
        return c, normal_yap(dal * 0.8 + g90 * 0.4, 3.0)[..., :2], np.full((b, b), 0.95, np.float32)
    raise KeyError(ad)


def dizi(adlar, uret, b, sutun, cikti, dosya):
    satir = (len(adlar) + sutun - 1) // sutun
    R = np.zeros((satir * b, sutun * b, 3), np.uint8); N = R.copy()
    for i, ad in enumerate(adlar):
        c, n, p = uret(ad, b)
        yy, xx = (i // sutun) * b, (i % sutun) * b
        R[yy:yy + b, xx:xx + b] = (np.clip(c, 0, 1) * 255).astype(np.uint8)
        N[yy:yy + b, xx:xx + b] = (np.clip(np.dstack([n[..., 0], n[..., 1], p]), 0, 1) * 255).astype(np.uint8)
    Image.fromarray(R).save(f"{HEDEF}/{dosya}_renk.webp", quality=88, method=4)
    Image.fromarray(N).save(f"{HEDEF}/{dosya}_normal.webp", quality=88, method=4)
    return R, N


if __name__ == "__main__":
    os.makedirs(HEDEF, exist_ok=True)
    dizi(list(CEPHE), cephe, 512, 8, "cephe", "cephe")
    dizi(list(ZEMIN), zemin, 1024, 4, "zemin", "zemin")
