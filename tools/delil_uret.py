"""Fırındaki delillerin dokularını (assets/doku/delil/*.png) çizer: un lekesi, taban izi, tebeşir çizgisi,
devir sözleşmesi, telefon ekranı, anahtarlık künyesi ve taş fırının ağzı.
Çalıştırma: python3 tools/delil_uret.py (numpy ve pillow gerekir)"""
import math, os
import numpy as np
from PIL import Image, ImageDraw, ImageFilter, ImageFont

KOK = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "assets")
OUT = os.path.join(KOK, "doku", "delil")
YAZI = os.path.join(KOK, "yazi")
rng = np.random.default_rng(12)


def font(boy, kalin=False):
    return ImageFont.truetype(os.path.join(YAZI, "Inter-SemiBold.otf" if kalin else "Inter-Regular.otf"), boy)


def gurultu(w, h, olcek, kat=4):
    """0..1 arası yumuşak gürültü"""
    t = np.zeros((h, w), np.float32); g = 1.0; top = 0.0
    for _ in range(kat):
        k = rng.random((max(2, h // olcek + 2), max(2, w // olcek + 2)), np.float32)
        t += g * np.asarray(Image.fromarray(k).resize((w, h), Image.BICUBIC)); top += g; g *= 0.5; olcek = max(2, olcek // 2)
    t /= top
    return np.clip((t - t.min()) / (t.max() - t.min()), 0, 1)


def kaydet(renk, alfa, ad):
    r = np.zeros(alfa.shape + (4,), np.uint8)
    r[..., :3] = np.clip(renk, 0, 255); r[..., 3] = np.clip(alfa * 255, 0, 255)
    Image.fromarray(r).save(os.path.join(OUT, ad + ".png"))


def yum(x, a, b):
    t = np.clip((x - a) / (b - a), 0, 1); return t * t * (3 - 2 * t)


def un():
    w, h = 512, 420
    y, x = np.mgrid[0:h, 0:w]
    r = np.hypot((x - w / 2) / (w / 2), (y - h / 2) / (h / 2))
    n, ince = gurultu(w, h, 90), gurultu(w, h, 12, 3)
    a = yum(1.05 - r + (n - 0.5) * 0.9, 0.12, 0.62) * (0.72 + 0.28 * ince)
    serpinti = (gurultu(w, h, 5, 2) > 0.74) * yum(1.25 - r, 0.0, 0.7) * 0.7
    a = np.maximum(a, serpinti) * yum(1.0 - r, 0.0, 0.08)
    ton = 232 + 18 * ince
    kaydet(np.dstack([ton, ton * 0.975, ton * 0.93]), a, "un")


def taban_izi():
    w, h = 192, 448
    m = Image.new("L", (w, h), 0); d = ImageDraw.Draw(m)
    d.ellipse((34, 14, 160, 200), fill=255); d.polygon([(38, 120), (156, 120), (138, 270), (56, 270)], fill=255)
    d.rounded_rectangle((48, 316, 146, 434), 44, fill=255)
    dis = Image.new("L", (w, h), 0); e = ImageDraw.Draw(dis)
    for i in range(12):  # kalın iş ayakkabısının dişleri
        yy = 34 + i * 20
        if yy < 262:
            e.line([(20, yy + 14), (96, yy), (172, yy + 14)], fill=255, width=9)
    for i in range(5):
        e.line([(30, 336 + i * 21), (164, 336 + i * 21)], fill=255, width=9)
    a = np.asarray(m.filter(ImageFilter.GaussianBlur(1.6)), np.float32) / 255
    t = np.asarray(dis.filter(ImageFilter.GaussianBlur(1.2)), np.float32) / 255
    kenar = a - np.asarray(m.filter(ImageFilter.MinFilter(9)).filter(ImageFilter.GaussianBlur(1.5)), np.float32) / 255
    alfa = np.clip(a * (0.30 + 0.62 * t) + np.clip(kenar, 0, 1) * 0.5, 0, 1) * (0.72 + 0.28 * gurultu(w, h, 24))
    kaydet(np.dstack([np.full((h, w), c, np.float32) for c in (74, 54, 38)]), alfa, "ayak_izi")


def tebesir():
    """Yerde yatan kişinin tebeşir çizgisi: kollar açık, bir diz bükük."""
    w, h = 768, 440
    m = Image.new("L", (w, h), 0); d = ImageDraw.Draw(m)
    def uzuv(p, k):
        d.line(p, fill=255, width=k, joint="curve")
        for q in p: d.ellipse((q[0] - k / 2, q[1] - k / 2, q[0] + k / 2, q[1] + k / 2), fill=255)
    d.ellipse((70, 168, 166, 264), fill=255)
    uzuv([(150, 216), (215, 216)], 44)
    d.rounded_rectangle((205, 150, 440, 290), 46, fill=255)
    uzuv([(240, 170), (300, 84), (232, 44)], 42)
    uzuv([(240, 270), (330, 352), (412, 384)], 42)
    uzuv([(420, 185), (560, 150), (708, 178)], 54); uzuv([(420, 258), (548, 318), (662, 250)], 54)
    m = m.filter(ImageFilter.GaussianBlur(7)).point(lambda v: 255 if v > 120 else 0)
    ic = m.filter(ImageFilter.MinFilter(11))
    c = (np.asarray(m, np.float32) - np.asarray(ic, np.float32)) / 255
    c = np.asarray(Image.fromarray((c * 255).astype(np.uint8)).filter(ImageFilter.GaussianBlur(1.1)), np.float32) / 255
    c *= 0.45 + 0.75 * gurultu(w, h, 7, 2)
    toz = np.asarray(Image.fromarray((c * 255).clip(0, 255).astype(np.uint8)).filter(ImageFilter.GaussianBlur(7)), np.float32) / 255
    kaydet(np.full((h, w, 3), 245.0), np.clip(c + toz * 0.4, 0, 1), "tebesir")


def sozlesme():
    w, h = 420, 560
    im = Image.new("RGB", (w, h), "#F1ECDF"); d = ImageDraw.Draw(im)
    d.text((w / 2, 46), "ORTAKLIK DEVİR", font=font(28, True), fill="#22201C", anchor="mm")
    d.text((w / 2, 80), "SÖZLEŞMESİ", font=font(28, True), fill="#22201C", anchor="mm")
    d.line((60, 104, w - 60, 104), fill="#8A8374", width=2)
    yy = 130
    for i, satir in enumerate((1, 1, .8, 0, 1, .95, 1, .6, 0, 1, 1, .7)):
        if satir: d.rounded_rectangle((44, yy, 44 + (w - 88) * satir, yy + 7), 3, fill="#A9A294")
        yy += 22
    d.text((52, 452), "Selim Yener", font=font(18), fill="#3A3832"); d.line((50, 500, 170, 500), fill="#6A6558", width=2)
    d.text((250, 452), "Nuri Kalkan", font=font(18), fill="#3A3832"); d.line((248, 500, 368, 500), fill="#6A6558", width=2)
    d.line([(60, 494), (74, 476), (84, 496), (98, 474), (112, 494), (150, 482)], fill="#2A3F8C", width=3, joint="curve")
    k = Image.new("RGBA", (w, h), (0, 0, 0, 0)); e = ImageDraw.Draw(k)  # kırmızı kalemle ASLA
    R = (200, 30, 26, 235)
    for p in ([(60, 330), (95, 210), (128, 332)], [(74, 288), (118, 284)], [(208, 226), (176, 214), (152, 236), (170, 262), (202, 284), (194, 322), (150, 322)],
              [(230, 214), (232, 326), (278, 320)], [(292, 330), (328, 208), (366, 334)], [(306, 290), (354, 284)], [(56, 356), (372, 346)]):
        e.line(p, fill=R, width=13, joint="curve")
    k = k.rotate(9, center=(210, 270), resample=Image.BICUBIC).filter(ImageFilter.GaussianBlur(0.8))
    im.paste(k, (0, 0), k)
    g = gurultu(w, h, 60)[..., None]
    Image.fromarray((np.asarray(im, np.float32) * (0.93 + 0.07 * g)).astype(np.uint8)).save(os.path.join(OUT, "sozlesme.png"))


def telefon():
    w, h = 256, 512
    im = Image.new("RGB", (w, h), "#0E1620"); d = ImageDraw.Draw(im)
    d.text((w / 2, 74), "Nuri", font=font(46, True), fill="#F2F4F6", anchor="mm")
    d.rounded_rectangle((18, 150, w - 18, 300), 20, fill="#1D2A38")
    d.text((36, 170), "Son arama", font=font(20), fill="#93A4B5")
    d.text((36, 198), "Selim", font=font(34, True), fill="#FFFFFF")
    d.text((36, 246), "01.50  •  4 dakika", font=font(20), fill="#E9A94B")
    d.ellipse((60, 400, 116, 456), fill="#C7463A"); d.ellipse((140, 400, 196, 456), fill="#3E9B5D")
    im.save(os.path.join(OUT, "telefon.png"))


def kunye():
    im = Image.new("RGB", (256, 128), "#1D4E89"); d = ImageDraw.Draw(im)
    d.rounded_rectangle((6, 6, 249, 121), 14, outline="#E9D9A8", width=4)
    d.text((128, 46), "B.K.", font=font(50, True), fill="#F4EBCF", anchor="mm")
    d.text((128, 94), "Kıyıkent Spor", font=font(24), fill="#F4EBCF", anchor="mm")
    im.save(os.path.join(OUT, "kunye.png"))


def firin_agzi():
    """Taş fırının ön yüzü: tuğla kemer, içeride köz ışığı. İkinci dosya yalnız ışık (parlama)."""
    w, h = 512, 512
    tug = Image.open(os.path.join(KOK, "doku", "tugla.png")).convert("L").resize((w, h))
    n = np.asarray(tug, np.float32) / 255
    taban = np.dstack([150 * (0.55 + 0.6 * n), 92 * (0.55 + 0.6 * n), 66 * (0.55 + 0.6 * n)])
    y, x = np.mgrid[0:h, 0:w].astype(np.float32)
    cx, ust, R, alt = 256, 270, 150, 400
    def kemer(r):
        return ((np.hypot(x - cx, y - ust) < r) & (y <= ust)) | ((abs(x - cx) < r) & (y > ust) & (y < alt))
    dis, ic = kemer(R + 46), kemer(R)
    aci = np.arctan2(ust - y, x - cx); dilim = np.where(y <= ust, aci * 15 / math.pi, (y - ust) / 27)
    derz = np.abs(dilim - np.round(dilim)) < 0.055
    tas = np.where(derz[..., None], np.array([78, 60, 48.]), np.array([172, 112, 78.]) * (0.82 + 0.3 * gurultu(w, h, 40))[..., None])
    im = np.where(dis[..., None], tas, taban)
    der = np.clip((y - (ust - R)) / (alt - ust + R), 0, 1)
    koz = gurultu(w, h, 34, 4)
    isik = np.dstack([255 * np.clip(der ** 1.6 * 1.05 + 0.08, 0, 1), 130 * der ** 2.2 + 8, 34 * der ** 3 + 3]) * (0.55 + 0.7 * koz)[..., None]
    isik = np.where((der > 0.80)[..., None], isik * (0.5 + 1.1 * (koz > 0.52))[..., None], isik)
    im = np.where(ic[..., None], isik, im)
    seki = (y >= alt) & (y < alt + 26) & (abs(x - cx) < R + 70)
    im = np.where(seki[..., None], np.array([120, 112, 104.]) * (0.85 + 0.25 * gurultu(w, h, 50))[..., None], im)
    Image.fromarray(im.clip(0, 255).astype(np.uint8)).save(os.path.join(OUT, "firin_agzi.png"))
    par = np.where(ic[..., None], isik, 0)
    Image.fromarray(par.clip(0, 255).astype(np.uint8)).filter(ImageFilter.GaussianBlur(1)).save(os.path.join(OUT, "firin_agzi_isik.png"))


os.makedirs(OUT, exist_ok=True)
for f in (un, taban_izi, tebesir, sozlesme, telefon, kunye, firin_agzi):
    f()
print(sorted(os.listdir(OUT)))
