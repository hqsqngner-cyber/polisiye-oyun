"""Vitrin ve pencere arkası odaların görüntüleri: MOBILYA=/tmp/mob python tools/blender/ic_uret.py CIKTI_KLASORU [ad...]

Her oda kutu biçimindedir; ön yüzü camdır, kamera camın önünde durur. Oyun (yapi_cam.gdshader) bu görüntüyü ışın-kutu
yöntemiyle derinlikli gösterir. Ölçüler gölgelendiricideki "oda" değerleriyle aynı olmalıdır.
Sonra: python3 tools/vitrin_diz.py CIKTI_KLASORU -> assets/sehir/vitrin.webp
"""
import math, os, random, shutil, sys
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import odalib as L
from odalib import *

PI = math.pi
r = random.Random(3)
RENK = ["#B3261E", "#E0A526", "#2F6DA8", "#3F8A4A", "#E8E4D8", "#D9682B", "#7A3B6E", "#F0F0EC", "#1E2A38", "#C9B08A", "#6FA8B8", "#8C1C2B"]


def ac(gecici):
    L.PBR = gecici
    baslat(); temel_malzemeler()
    for i, c in enumerate(RENK):
        malz("u%d" % i, None, c, puruz=0.4)
    malz("beyaz_duvar", "siva", "#E9E4D8", 2.4); malz("krem_duvar", "siva", "#D9C7A2", 2.4); malz("mavi_duvar", "siva", "#9DB4BD", 2.4); malz("yesil_duvar", "siva", "#A9B795", 2.4); malz("koyu_duvar", "siva", "#4A4640", 2.4); malz("pembe_duvar", "siva", "#D9B3B0", 2.4)
    malz("parke", "mese_parke", "#FFFFFF", 2.0); malz("karo", "terrazzo", "#D8D2C4", 1.5); malz("dama", "dama_karo", "#FFFFFF", 1.0); malz("beton_z", "beton_zemin", "#B8B4AC", 2.5); malz("fayans", "fayans", "#FFFFFF", 1.0); malz("ceviz", "ceviz", "#C9A07A", 1.6); malz("mese", "acik_mese", "#E4C9A0", 1.6)
    malz("tavan", "siva", "#F2F0EA", 2.4); malz("tugla", "tugla", "#FFFFFF", 1.4); malz("isik_b", None, "#FFF4E2", tur="isik", isik=9.0); malz("isik_s", None, "#FFD9A0", tur="isik", isik=11.0); malz("ekran", None, "#6FA6FF", tur="isik", isik=2.0)
    malz("perde_k", "kadife", "#7A2E2A", 1.0); malz("yesil_y", None, "#3E6B32"); malz("et", None, "#8E2A24"); malz("ekmek", "ekmek", "#FFFFFF", 0.5)


def kabuk(w, h, d, duvar, zemin, tavan="tavan", arka=None):
    yuzey([(-w, 0, 0), (w, 0, 0), (w, d, 0), (-w, d, 0)], zemin, uv=[(x / L._mal[zemin]["olcek"], y / L._mal[zemin]["olcek"]) for x, y in ((-w, 0), (w, 0), (w, d), (-w, d))])
    for k, m in (([(-w, d, h), (w, d, h), (w, 0, h), (-w, 0, h)], tavan), ([(-w, d, 0), (w, d, 0), (w, d, h), (-w, d, h)], arka or duvar), ([(-w, 0, 0), (-w, d, 0), (-w, d, h), (-w, 0, h)], duvar), ([(w, d, 0), (w, 0, 0), (w, 0, h), (w, d, h)], duvar)):
        s = L._mal[m]["olcek"]
        yuzey(k, m, uv=[((x + y) / s, z / s) for x, y, z in k])


def raf(x, y, don, gen, yuk, der=0.35, kat=5, tur="kutu", mal="celik", arkalik="boya_beyaz", renk=None):
    M = Matrix.Translation((x, y, 0)) @ Matrix.Rotation(don, 4, "Z")
    def k(boy, p, m):
        kutu(boy, M @ Vector(p), m, don=don, pah=0.0)
    k((gen, 0.02, yuk), (0, der / 2 - 0.01, 0), arkalik)
    for s in (-1, 1):
        k((0.03, der, yuk), (s * gen / 2, 0, 0), mal)
    for i in range(kat):
        z = 0.12 + i * (yuk - 0.15) / kat; ara = (yuk - 0.15) / kat
        k((gen, der, 0.025), (0, 0, z), mal)
        u = -gen / 2 + 0.05
        while u < gen / 2 - 0.08:
            c = renk or r.randrange(len(RENK))
            if tur == "kutu":
                w, hh = r.uniform(0.07, 0.16), r.uniform(0.45, 0.8) * ara; n = r.randint(1, 4)
                for _ in range(n):
                    if u + w > gen / 2 - 0.03: u = gen; break
                    k((w * 0.94, der * 0.7, hh), (u + w / 2, -0.03, z + 0.025), "u%d" % c if isinstance(c, int) else c); u += w
            elif tur == "sise":
                n = r.randint(2, 5)
                for _ in range(n):
                    if u + 0.09 > gen / 2 - 0.03: u = gen; break
                    silindir(0.036, 0.6 * ara, M @ Vector((u + 0.045, -0.06, z + 0.025)), "u%d" % c, kesit=8); silindir(0.014, 0.18 * ara, M @ Vector((u + 0.045, -0.06, z + 0.025 + 0.6 * ara)), "u%d" % c, kesit=6); u += 0.09
            elif tur == "kitap":
                w, hh = r.uniform(0.02, 0.05), r.uniform(0.6, 0.85) * ara
                k((w, der * 0.6, hh), (u + w / 2, 0, z + 0.025), "u%d" % c); u += w + (0.12 if r.random() < 0.04 else 0.002)
            elif tur == "ekmek":
                donel([(0, 0), (0.06, 0.01), (0.075, 0.04), (0.05, 0.075), (0, 0.085)], M @ Vector((u + 0.16, -0.04, z + 0.025)), "ekmek", 10, olcek=(2.0, 1, 1), don=don); u += 0.34
            elif tur == "ayakkabi":
                for s in (0, 0.10):
                    k((0.085, 0.26, 0.07), (u + s + 0.05, -0.02, z + 0.025), "u%d" % c); k((0.08, 0.10, 0.05), (u + s + 0.05, 0.05, z + 0.09), "u%d" % c)
                u += 0.27


def tezgah(x, y, don, gen, der=0.6, yuk=1.0, mal="ceviz", ust="mermer", kasa=True):
    M = Matrix.Translation((x, y, 0)) @ Matrix.Rotation(don, 4, "Z")
    kutu((gen, der, yuk), M @ Vector((0, 0, 0)), mal, don=don); kutu((gen + 0.06, der + 0.06, 0.04), M @ Vector((0, 0, yuk)), ust, don=don)
    if kasa:
        kutu((0.34, 0.3, 0.12), M @ Vector((gen * 0.28, 0, yuk + 0.04)), "plastik_siyah", don=don); kutu((0.3, 0.03, 0.2), M @ Vector((gen * 0.28, 0.02, yuk + 0.17)), "plastik_siyah", don=don)


def lamba(x, y, h, mal="isik_b", gen=1.2, der=0.18):
    kutu((gen + 0.04, der + 0.04, 0.05), (x, y, h - 0.05), "boya_beyaz", pah=0); yuzey([(x - gen / 2, y + der / 2, h - 0.055), (x + gen / 2, y + der / 2, h - 0.055), (x + gen / 2, y - der / 2, h - 0.055), (x - gen / 2, y - der / 2, h - 0.055)], mal)


def aski(x, y, don, gen, adet):
    M = Matrix.Translation((x, y, 0)) @ Matrix.Rotation(don, 4, "Z")
    boru([(-gen / 2, 0, 0), (-gen / 2, 0, 1.6), (gen / 2, 0, 1.6), (gen / 2, 0, 0)], 0.018, "krom", konum=(x, y, 0), don=don)
    for i in range(adet):
        u = -gen / 2 + 0.08 + (gen - 0.16) * i / (adet - 1); hh = r.uniform(0.7, 1.1)
        kutu((0.035, 0.42, hh), M @ Vector((u, 0, 1.55 - hh)), "u%d" % r.randrange(len(RENK)), don=don, pah=0.01)


def manken(x, y, c):
    silindir(0.13, 0.02, (x, y, 0), "krom"); silindir(0.015, 0.9, (x, y, 0), "krom", kesit=8)
    donel([(0.05, 0.0), (0.17, 0.05), (0.18, 0.2), (0.13, 0.38), (0.19, 0.58), (0.17, 0.68), (0.06, 0.74), (0.045, 0.82), (0, 0.83)], (x, y, 0.85), c, 14, olcek=(1.05, 0.7, 1)); donel([(0.16, 0.0), (0.24, -0.02), (0.18, 0.40), (0.15, 0.42)], (x, y, 0.55), c, 14, olcek=(1, 0.75, 1))


def koltuk(x, y, don, mal="u9"):
    M = Matrix.Translation((x, y, 0)) @ Matrix.Rotation(don, 4, "Z")
    silindir(0.24, 0.05, (x, y, 0), "krom"); silindir(0.04, 0.4, (x, y, 0.05), "krom")
    kutu((0.55, 0.55, 0.14), M @ Vector((0, 0, 0.45)), mal, don=don, pah=0.03); kutu((0.52, 0.12, 0.65), M @ Vector((0, -0.28, 0.55)), mal, don=don, pah=0.03)
    for s in (-1, 1):
        kutu((0.07, 0.42, 0.05), M @ Vector((s * 0.31, 0, 0.72)), "plastik_siyah", don=don)


SHOP = (1.85, 2.75, 4.5, 3.0)
EV = (2.0, 2.6, 4.0, 2.6)
OFIS = (2.0, 2.8, 4.0, 2.6)


def market():
    w, h, d, _ = SHOP
    kabuk(w, h, d, "beyaz_duvar", "karo")
    raf(-w + 0.2, 2.4, PI / 2, 4.0, 2.2, tur="kutu"); raf(w - 0.2, 2.8, -PI / 2, 3.2, 2.2, tur="sise"); raf(0, d - 0.2, 0, 3.0, 2.3, tur="kutu")
    raf(-0.35, 2.6, PI / 2, 2.4, 1.35, tur="kutu"); raf(-0.05, 2.6, -PI / 2, 2.4, 1.35, tur="kutu"); tezgah(1.15, 0.75, 0, 1.2)
    lamba(-0.9, 1.5, h); lamba(0.9, 1.5, h); lamba(-0.9, 3.2, h); lamba(0.9, 3.2, h)


def kuafor():
    w, h, d, _ = SHOP
    kabuk(w, h, d, "pembe_duvar", "dama")
    for i in range(3):
        y = 0.9 + i * 1.25
        kutu((0.03, 0.85, 1.2), (-w + 0.03, y, 1.0), "krom", pah=0); kutu((0.35, 0.95, 0.06), (-w + 0.2, y, 0.82), "mese"); koltuk(-w + 0.95, y, PI / 2, "u8" if i % 2 else "u1")
        yuzey([(-w + 0.05, y - 0.4, 2.3), (-w + 0.05, y + 0.4, 2.3), (-w + 0.05, y + 0.4, 2.24), (-w + 0.05, y - 0.4, 2.24)][::-1], "isik_b")
        for k in range(5):
            silindir(0.025, r.uniform(0.1, 0.2), (-w + 0.12, y - 0.3 + k * 0.13, 0.88), "u%d" % r.randrange(12), kesit=8)
    mobilya("sofa.two-seat", (w - 0.55, 2.2, 0), -PI / 2, carpis=False); mobilya("plant.floor-tall", (w - 0.5, 3.9, 0), 0, carpis=False); raf(0.3, d - 0.2, 0, 1.6, 2.0, tur="sise", kat=4, mal="mese")
    lamba(0, 1.4, h, gen=0.6, der=0.6); lamba(0, 3.2, h, gen=0.6, der=0.6)


def giyim():
    w, h, d, _ = SHOP
    kabuk(w, h, d, "beyaz_duvar", "parke", arka="koyu_duvar")
    manken(-1.1, 0.6, "u0"); manken(-0.4, 0.75, "u8"); manken(1.15, 0.6, "u6")
    aski(-w + 0.35, 2.6, PI / 2, 2.6, 22); aski(w - 0.35, 2.6, PI / 2, 2.6, 22); aski(0, 2.4, 0, 1.3, 12); tezgah(0.4, d - 0.7, 0, 1.6, mal="mese")
    raf(-0.2, d - 0.2, 0, 2.6, 2.2, tur="kutu", mal="mese", kat=5, arkalik="mese")
    lamba(-0.8, 1.2, h, "isik_s", 0.3, 0.3); lamba(0.8, 1.2, h, "isik_s", 0.3, 0.3); lamba(-0.8, 3.0, h, "isik_s", 0.3, 0.3); lamba(0.8, 3.0, h, "isik_s", 0.3, 0.3); lamba(0, 2.2, h, "isik_s", 0.3, 0.3)


def lokanta():
    w, h, d, _ = SHOP
    kabuk(w, h, d, "krem_duvar", "dama", arka="tugla")
    kutu((0.03, d, 1.0), (-w + 0.02, d / 2, 0), "ceviz", pah=0); kutu((0.03, d, 1.0), (w - 0.02, d / 2, 0), "ceviz", pah=0)
    for (x, y) in ((-1.0, 1.0), (1.0, 1.1), (-1.0, 2.6), (1.0, 2.7)):
        mobilya("table.cafe-round", (x, y, 0), 0, carpis=False)
        mobilya("chair.dining", (x - 0.55, y, 0), -PI / 2, carpis=False); mobilya("chair.dining", (x + 0.55, y, 0), PI / 2, carpis=False)
        silindir(0.03, 0.12, (x + 0.1, y, 0.76), "u7", kesit=8); silindir(0.03, 0.10, (x - 0.1, y + 0.1, 0.76), "u0", kesit=8)
    tezgah(0.2, d - 0.55, 0, 2.6, mal="ceviz"); raf(0.2, d - 0.15, 0, 2.4, 2.4, der=0.25, tur="sise", mal="ceviz", arkalik="ceviz")
    for x in (-1.0, 1.0):
        for y in (1.0, 2.6):
            silindir(0.006, 0.6, (x, y, h - 0.6), "plastik_siyah", kesit=6); donel([(0.02, 0.16), (0.17, 0.0), (0.16, 0.0), (0.02, 0.14)], (x, y, h - 0.75), "dokme", 14); donel([(0, 0), (0.06, 0.03), (0, 0.1)], (x, y, h - 0.76), "isik_s", 8)
    lamba(0, 3.6, h, "isik_s", 1.6, 0.1)


def buro():
    w, h, d, _ = SHOP
    kabuk(w, h, d, "beyaz_duvar", "parke", arka="mavi_duvar")
    mobilya("table.coffee-rect", (-0.9, 1.2, 0), 0, carpis=False); mobilya("sofa.two-seat", (-w + 0.55, 2.4, 0), PI / 2, carpis=False)
    tezgah(0.7, 2.9, 0, 1.6, 0.75, 0.74, "mese", "mese", False); kutu((0.52, 0.04, 0.32), (0.7, 2.85, 0.95), "plastik_siyah"); mobilya("chair.arm-modern", (0.7, 3.6, 0), PI, carpis=False); mobilya("chair.dining", (0.5, 2.1, 0), 0, carpis=False)
    raf(-0.9, d - 0.2, 0, 1.4, 2.0, tur="kitap", mal="mese", arkalik="mese"); mobilya("plant.floor-tall", (1.4, 4.0, 0), 0, carpis=False); resim("harita"); levha(1.2, 0.9, (0.7, d - 0.02, 1.35), "resim_harita", 0)
    for y in (1.3, 3.1):
        lamba(0, y, h, gen=0.6, der=0.6)


def kasap():
    w, h, d, _ = SHOP
    kabuk(w, h, d, "fayans", "karo")
    kutu((2.7, 0.8, 0.95), (-0.35, 1.6, 0), "boya_beyaz"); kutu((2.7, 0.8, 0.02), (-0.35, 1.6, 1.32), "krom")
    yuzey([(-1.7, 1.19, 0.95), (1.0, 1.19, 0.95), (1.0, 1.35, 1.32), (-1.7, 1.35, 1.32)], "cam"); yuzey([(-1.65, 1.95, 1.31), (0.95, 1.95, 1.31), (0.95, 1.88, 1.31), (-1.65, 1.88, 1.31)], "isik_b")
    for i in range(11):
        c = "et" if r.random() < 0.7 else "u5"
        kutu((0.2, 0.5, r.uniform(0.05, 0.12)), (-1.55 + i * 0.24, 1.6, 0.97), c, pah=0.02)
    boru([(-1.7, 0, 2.2), (1.7, 0, 2.2)], 0.02, "krom", konum=(0, 3.4, 0))
    for i in range(6):
        donel([(0.02, 0), (0.12, 0.1), (0.14, 0.4), (0.09, 0.8), (0.03, 0.95)], (-1.3 + i * 0.5, 3.4, 1.2), "et", 10, olcek=(1, 0.6, 1))
    raf(0, d - 0.2, 0, 3.0, 1.1, tur="sise", kat=2); tezgah(1.35, 1.6, 0, 0.6, 0.8, 0.95, "boya_beyaz")
    lamba(-0.8, 1.6, h); lamba(0.8, 1.6, h); lamba(0, 3.3, h)


def tekno():
    w, h, d, _ = SHOP
    kabuk(w, h, d, "beyaz_duvar", "beton_z", arka="koyu_duvar")
    raf(-w + 0.2, 2.4, PI / 2, 4.0, 2.4, tur="kutu", kat=7, mal="celik"); raf(w - 0.2, 2.4, -PI / 2, 4.0, 2.4, tur="kutu", kat=7, mal="celik"); raf(0, d - 0.2, 0, 2.6, 2.4, tur="kutu", kat=7)
    tezgah(0.0, 2.8, 0, 1.9, mal="boya_beyaz")
    for i in range(9):
        x, y = r.uniform(-1.2, 1.2), r.uniform(0.6, 2.2); donel([(0.02, 0.2), (r.uniform(0.1, 0.2), 0.02), (0.02, 0.0)], (x, y, h - r.uniform(0.35, 0.7)), "u%d" % r.randrange(12), 14); donel([(0, 0), (0.05, 0.03), (0, 0.08)], (x, y, h - 0.6), "isik_s", 8)
    lamba(0, 1.0, h); lamba(0, 3.2, h)


def kitap():
    w, h, d, _ = SHOP
    kabuk(w, h, d, "krem_duvar", "parke")
    raf(-w + 0.2, 2.4, PI / 2, 4.0, 2.4, tur="kitap", kat=7, mal="ceviz", arkalik="ceviz"); raf(w - 0.2, 2.4, -PI / 2, 4.0, 2.4, tur="kitap", kat=7, mal="ceviz", arkalik="ceviz"); raf(0, d - 0.2, 0, 3.0, 2.4, tur="kitap", kat=7, mal="ceviz", arkalik="ceviz")
    kutu((1.5, 0.8, 0.75), (-0.3, 1.5, 0), "mese")
    for i in range(16):
        kutu((0.17, 0.24, r.uniform(0.02, 0.14)), (-0.93 + (i % 8) * 0.18, 1.32 + (i // 8) * 0.32, 0.75), "u%d" % r.randrange(12), don=r.uniform(-0.1, 0.1), pah=0)
    tezgah(0.7, 3.3, 0, 1.3, mal="ceviz"); lamba(-0.7, 1.5, h, "isik_s", 0.9, 0.12); lamba(0.7, 1.5, h, "isik_s", 0.9, 0.12); lamba(0, 3.2, h, "isik_s", 0.9, 0.12)


def firin_():
    w, h, d, _ = SHOP
    kabuk(w, h, d, "krem_duvar", "dama", arka="fayans")
    raf(0, d - 0.25, 0, 3.4, 2.1, der=0.45, tur="ekmek", kat=5, mal="mese", arkalik="mese"); raf(-w + 0.25, 2.2, PI / 2, 2.6, 1.9, der=0.45, tur="ekmek", kat=5, mal="mese", arkalik="mese")
    tezgah(0.4, 2.0, 0, 2.2, 0.6, 1.0, "ceviz"); 
    for i in range(7):
        donel([(0, 0), (0.07, 0.01), (0.085, 0.05), (0.05, 0.085), (0, 0.095)], (-0.5 + i * 0.24, 1.9 + (i % 2) * 0.15, 1.04), "ekmek", 12)
    lamba(-0.8, 1.6, h, "isik_s", 0.4, 0.4); lamba(0.8, 1.6, h, "isik_s", 0.4, 0.4); lamba(0, 3.3, h, "isik_s", 1.2, 0.2)


def eczane():
    w, h, d, _ = SHOP
    kabuk(w, h, d, "beyaz_duvar", "karo")
    for (x, y, a, g_) in ((-w + 0.2, 2.4, PI / 2, 4.0), (w - 0.2, 2.4, -PI / 2, 4.0), (0, d - 0.2, 0, 3.0)):
        raf(x, y, a, g_, 2.4, tur="kutu", kat=8, mal="boya_beyaz")
    tezgah(0, 3.0, 0, 2.0, 0.6, 1.0, "boya_beyaz"); raf(-0.6, 1.4, 0, 0.8, 1.3, tur="sise", kat=4, mal="celik")
    for y in (1.1, 2.4, 3.7):
        lamba(0, y, h, gen=1.6, der=0.3)


def spor():
    w, h, d, _ = SHOP
    kabuk(w, h, d, "koyu_duvar", "beton_z", arka="tugla")
    for x in (-1.2, 0.0, 1.2):  # koşu bandı
        kutu((0.7, 1.7, 0.18), (x, 1.4, 0), "plastik_siyah"); kutu((0.5, 1.4, 0.01), (x, 1.35, 0.18), "plastik_gri"); boru([(x - 0.33, 2.1, 0.18), (x - 0.33, 2.3, 1.25), (x + 0.33, 2.3, 1.25), (x + 0.33, 2.1, 0.18)], 0.03, "celik"); kutu((0.6, 0.06, 0.28), (x, 2.3, 1.22), "plastik_siyah")
    for i in range(3):
        silindir(0.17, 1.0, (-1.2 + i * 1.2, 3.6, 0.9), ["u0", "u8", "u0"][i], kesit=16); silindir(0.01, 0.9, (-1.2 + i * 1.2, 3.6, 1.9), "krom", kesit=6)
    raf(0, d - 0.2, 0, 3.0, 1.0, tur="kutu", kat=2, mal="celik"); lamba(-0.8, 1.5, h, gen=0.12, der=1.8); lamba(0.8, 1.5, h, gen=0.12, der=1.8); lamba(0, 3.4, h, gen=1.8, der=0.12)


def otel():
    w, h, d, _ = SHOP
    kabuk(w, h, d, "krem_duvar", "karo", arka="ceviz")
    mobilya("sofa.three-seat", (-w + 0.6, 1.9, 0), PI / 2, carpis=False); mobilya("table.coffee-round", (-0.4, 1.9, 0), 0, carpis=False); mobilya("chair.lounge-midcentury", (0.9, 1.2, 0), 0.4, carpis=False); tezgah(0.6, 3.6, 0, 2.0, 0.6, 1.05, "ceviz"); mobilya("plant.floor-tall", (1.45, 2.4, 0), 0, carpis=False); mobilya("decor.vase-brass", (0.0, 3.6, 1.09), 0, carpis=False)
    lamba(-0.8, 1.6, h, "isik_s", 0.5, 0.5); lamba(0.8, 1.6, h, "isik_s", 0.5, 0.5); lamba(0.5, 3.4, h, "isik_s", 1.4, 0.2)


def atolye():
    w, h, d, _ = SHOP
    kabuk(w, h, d, "beton_z", "beton_z", "beton_z")
    raf(-w + 0.25, 2.4, PI / 2, 3.6, 2.2, tur="kutu", kat=5, der=0.45, mal="siyah_metal"); tezgah(0.5, d - 0.5, 0, 2.2, 0.7, 0.9, "ceviz", "kalas" if "kalas" in L._mal else "ceviz", False)
    for i in range(4):
        donel([(0.18, 0), (0.33, 0.02), (0.33, 0.2), (0.18, 0.22), (0.18, 0)], (1.3, 1.6 + (i % 2) * 0.05, i * 0.22), "plastik_siyah", 18)
    silindir(0.29, 0.88, (1.2, 2.8, 0), "u2", kesit=18); silindir(0.29, 0.88, (0.55, 2.6, 0), "u0", kesit=18); lamba(0, 1.5, h, gen=0.12, der=1.2); lamba(0, 3.2, h, gen=1.2, der=0.12)


def ev(i):
    w, h, d, _ = EV
    duvar = ["krem_duvar", "beyaz_duvar", "yesil_duvar", "mavi_duvar"][i]
    kabuk(w, h, d, duvar, "parke")
    if i == 0:
        mobilya("sofa.three-seat", (0, d - 0.6, 0), PI, carpis=False); mobilya("table.coffee-rect", (0, d - 1.7, 0), 0, carpis=False); cizim = "tablo"; resim(cizim); levha(1.1, 0.75, (0, d - 0.02, 1.4), "resim_tablo", 0); raf(w - 0.2, 2.0, -PI / 2, 1.8, 2.0, tur="kitap", mal="ceviz", arkalik="ceviz")
        mobilya("plant.floor-tall", (-1.6, 3.4, 0), 0, carpis=False)
    elif i == 1:  # mutfak
        kutu((3.6, 0.6, 0.88), (0, d - 0.3, 0), "mese"); kutu((3.7, 0.64, 0.04), (0, d - 0.31, 0.88), "mermer"); kutu((3.6, 0.34, 0.7), (0, d - 0.17, 1.5), "mese"); kutu((0.68, 0.68, 1.75), (-w + 0.36, 2.6, 0), "boya_beyaz"); mobilya("table.cafe-round", (0.7, 1.8, 0), 0, carpis=False); mobilya("chair.dining", (0.1, 1.8, 0), -PI / 2, carpis=False)
    elif i == 2:  # yatak odası
        kutu((1.7, 2.0, 0.45), (0.2, d - 1.05, 0), "ceviz"); kutu((1.66, 1.95, 0.2), (0.2, d - 1.05, 0.42), "u4", pah=0.05); kutu((1.7, 0.08, 1.1), (0.2, d - 0.05, 0), "ceviz"); kutu((0.6, 0.4, 0.14), (-0.2, d - 0.35, 0.62), "u7", pah=0.05); kutu((0.6, 0.4, 0.14), (0.6, d - 0.35, 0.62), "u7", pah=0.05); kutu((0.6, 1.8, 2.2), (-w + 0.32, 2.2, 0), "mese")
    else:
        mobilya("sofa.two-seat", (-w + 0.55, 2.4, 0), PI / 2, carpis=False); kutu((1.5, 0.4, 0.5), (0.4, d - 0.25, 0), "ceviz"); kutu((1.2, 0.05, 0.7), (0.4, d - 0.25, 0.55), "plastik_siyah"); yuzey([(-0.17, d - 0.285, 0.58), (0.97, d - 0.285, 0.58), (0.97, d - 0.285, 1.22), (-0.17, d - 0.285, 1.22)], "ekran"); mobilya("table.coffee-round", (0, 2.4, 0), 0, carpis=False); mobilya("plant.floor-02", (1.5, 3.4, 0), 0, carpis=False)
    silindir(0.006, 0.4, (0, 2.0, h - 0.4), "plastik_siyah", kesit=6); donel([(0.24, 0.0), (0.24, 0.22), (0.2, 0.22), (0.2, 0.0)], (0, 2.0, h - 0.62), "u4", 18); donel([(0, 0), (0.18, 0.05), (0, 0.16)], (0, 2.0, h - 0.6), "isik_s", 12)


def ofis(i):
    w, h, d, _ = OFIS
    kabuk(w, h, d, "beyaz_duvar", "beton_z")
    tezgah(-0.6, 1.6, PI / 2, 1.5, 0.75, 0.74, "mese", "mese", False); kutu((0.04, 0.52, 0.32), (-0.7, 1.6, 0.92), "plastik_siyah"); mobilya("chair.arm-modern", (0.2, 1.6, 0), PI / 2, carpis=False); raf(w - 0.2, 2.2, -PI / 2, 2.4, 2.0, tur="kitap", mal="celik")
    if i:
        raf(-0.4, d - 0.2, 0, 2.4, 2.0, tur="kitap", mal="celik")
    else:
        resim("pano"); levha(1.6, 1.0, (0, d - 0.02, 1.1), "resim_pano", 0); mobilya("plant.floor-tall", (-1.5, 3.5, 0), 0, carpis=False)
    for y in (1.2, 2.8):
        lamba(0, y, h, gen=1.2, der=0.3)


def okul():
    w, h, d = 3.0, 3.2, 5.0
    kabuk(w, h, d, "yesil_duvar", "beton_z", arka="beyaz_duvar")
    kutu((3.6, 0.04, 1.2), (0, d - 0.03, 1.0), "yesil_y"); kutu((3.7, 0.08, 0.05), (0, d - 0.06, 0.95), "mese")
    for i in range(3):
        for j in range(3):
            x, y = -1.8 + i * 1.8, 0.9 + j * 1.15
            kutu((1.1, 0.45, 0.03), (x, y, 0.72), "mese")
            for s in (-0.5, 0.5):
                kutu((0.04, 0.4, 0.72), (x + s, y, 0), "celik")
            for s in (-0.25, 0.25):
                kutu((0.36, 0.34, 0.03), (x + s, y - 0.45, 0.44), "mese"); kutu((0.36, 0.03, 0.35), (x + s, y - 0.62, 0.5), "mese"); kutu((0.03, 0.3, 0.44), (x + s, y - 0.45, 0), "celik")
    for y in (1.2, 3.2):
        lamba(-1.4, y, h, gen=1.2, der=0.2); lamba(1.4, y, h, gen=1.2, der=0.2)


def hol():
    w, h, d = 1.3, 2.6, 4.5
    kabuk(w, h, d, "krem_duvar", "karo"); kutu((0.04, d, 1.1), (-w + 0.02, d / 2, 0), "mermer", pah=0); kutu((0.04, d, 1.1), (w - 0.02, d / 2, 0), "mermer", pah=0)
    for i in range(9):
        kutu((1.15, 0.28, 0.17 * (i + 1)), (0.65, 2.2 + i * 0.28, 0), "mermer", pah=0)
    boru([(0.05, 2.1, 0), (0.05, 2.1, 0.95), (0.05, 4.5, 2.4)], 0.02, "celik"); kutu((0.03, 0.9, 0.7), (-w + 0.06, 1.2, 1.2), "celik"); kutu((0.9, 0.05, 2.1), (-0.6, d - 0.03, 0), "ceviz"); mobilya("plant.floor-02", (-0.95, 0.6, 0), 0, carpis=False)
    lamba(0, 1.2, h, "isik_s", 0.35, 0.35); lamba(0, 3.0, h, "isik_s", 0.35, 0.35)


# sıra = dizi dilimi (yapi_cam.gdshader)
SIRA = [("market", market, SHOP), ("kuafor", kuafor, SHOP), ("giyim", giyim, SHOP), ("lokanta", lokanta, SHOP), ("buro", buro, SHOP), ("kasap", kasap, SHOP), ("tekno", tekno, SHOP), ("kitap", kitap, SHOP),
        ("ev0", lambda: ev(0), EV), ("ev1", lambda: ev(1), EV), ("ev2", lambda: ev(2), EV), ("ev3", lambda: ev(3), EV), ("ofis0", lambda: ofis(0), OFIS), ("ofis1", lambda: ofis(1), OFIS), ("okul", okul, (3.0, 3.2, 5.0, 3.5)), ("hol", hol, (1.3, 2.6, 4.5, 2.6)),
        ("firin", firin_, SHOP), ("eczane", eczane, SHOP), ("spor", spor, SHOP), ("otel", otel, SHOP), ("atolye", atolye, SHOP)]


def cek(ad, kur, olcu, cikti, gecici):
    w, h, d, c = olcu
    r.seed(sum(map(ord, ad)))
    ac(gecici); kur()
    sc = bpy.context.scene
    for m in L.TANIM:
        if L.TANIM[m]["tur"] == "isik":
            L._mal[m].node_tree.nodes["Principled BSDF"].inputs["Emission Strength"].default_value = L.TANIM[m]["isik"]
        if L.TANIM[m]["tur"] == "cam":
            L._mal[m].node_tree.nodes["Principled BSDF"].inputs["Alpha"].default_value = 0.08
        if L.TANIM[m]["metal"] > 0 or m == "krom":
            b = L._mal[m].node_tree.nodes["Principled BSDF"]; b.inputs["Metallic"].default_value = 1.0; b.inputs["Roughness"].default_value = 0.25
    k = bpy.data.cameras.new("k"); o = bpy.data.objects.new("k", k); sc.collection.objects.link(o); sc.camera = o
    o.location, o.rotation_euler = (0, -c, h / 2), (PI / 2, 0, 0)
    gx = max(1.0, w / (h / 2))
    sc.render.resolution_x, sc.render.resolution_y = int(round(448 * w / (h / 2))), 448
    k.sensor_fit = "VERTICAL"; k.angle_y = 2 * math.atan(h / 2 / c); k.clip_start = c * 0.99
    alan_isigi((0, -0.6, h / 2), (PI / 2, 0, 0), 2 * w, h, 60, "#DCE8F6")  # camdan giren gündüz ışığı
    sc.world = bpy.data.worlds.new("w"); sc.world.color = (0.02, 0.02, 0.02)
    sc.render.engine = "CYCLES"; sc.cycles.samples = 56; sc.cycles.max_bounces = 6; sc.cycles.use_denoising = False
    sc.view_settings.view_transform = "Standard"; sc.render.image_settings.file_format = "OPEN_EXR"; sc.render.filepath = f"{cikti}/{ad}.exr"
    bpy.ops.render.render(write_still=True)
    im = bpy.data.images.load(f"{cikti}/{ad}.exr"); import numpy as np
    a = np.zeros(im.size[0] * im.size[1] * 4, np.float32); im.pixels.foreach_get(a); np.save(f"{cikti}/{ad}.npy", a.reshape(im.size[1], im.size[0], 4)[::-1, :, :3])


if __name__ == "__main__":
    cikti = sys.argv[1]; os.makedirs(cikti, exist_ok=True)
    gecici = os.path.join(cikti, "pbr")
    if not os.path.isdir(gecici):
        shutil.copytree(L.PBR, gecici)
    for ad, kur, olcu in SIRA:
        if len(sys.argv) > 2 and ad not in sys.argv[2:]:
            continue
        cek(ad, kur, olcu, cikti, gecici); print("IC", ad, flush=True)
