"""Yol karoları ve sokak eşyaları: python3 tools/blender/sokak_uret.py  ->  assets/yapi/sokak.glb (bpy gerekmez)

Karolar 10x10 m, y=0 kaldırım üstü, asfalt -0.15 m. Yol malzemesi ayrı gölgelendirici kullanır (yol.gdshader):
COLOR.r = zemin dizisi dilimi (tools/sehir_doku.py ZEMIN), COLOR.g = çizgi karosu + 1, COLOR.b = bordür (255), COLOR.a = yan yüz.
Eşyalar yapılarla aynı malzemeyi kullanır (yapilib.py).
"""
import math, os, sys
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from yapilib import *

YOL, KEN, BOR = -0.15, 4.55, 0.16
ZEMIN = {"asfalt": 0, "yamali": 1, "kilitli": 2, "karo": 3, "kup": 4, "cimen": 5, "toprak": 6, "kum": 7}
ISARET = {"duz": 1, "gecit": 2, "kavsak": 3, "t": 4, "kose": 5, "bos": 6}


def zem(o, x0, x1, z0, z1, y, kat, isaret=0, bordur=0, yan=0):
    P = [v3(x0, y, z1), v3(x1, y, z1), v3(x1, y, z0), v3(x0, y, z0)]
    # uv: çizgi karosunda yer (0..1); x sağa, z aşağı
    o.dort(P, [((p[0] + 5) / 10, (p[2] + 5) / 10) for p in P], ZEMIN[kat], isaret, bordur, yan, yuzey="cam", ada=(0, [(0, 0)] * 4))


def dik(o, a, b, y0, y1, kat="karo", bordur=255):
    P = [v3(a[0], y0, a[1]), v3(b[0], y0, b[1]), v3(b[0], y1, b[1]), v3(a[0], y1, a[1])]
    L = math.hypot(b[0] - a[0], b[1] - a[1])
    o.dort(P, [(0, 0), (L, 0), (L, y1 - y0), (0, y1 - y0)], ZEMIN[kat], 0, bordur, 255, yuzey="cam", ada=(0, [(0, 0)] * 4))


def serit(o, yon):
    """Bağlı olmayan yanın kaldırım şeridi ve bordürü. yon: 0 K(-z), 1 D(+x), 2 G(+z), 3 B(-x)."""
    if yon in (1, 3):
        s = 1 if yon == 1 else -1
        a, b, c = s * KEN, s * (KEN + BOR), s * 5
        zem(o, min(a, b), max(a, b), -5, 5, 0, "karo", 0, 255); zem(o, min(b, c), max(b, c), -5, 5, 0, "karo")
        dik(o, (a, -5 * -s), (a, 5 * -s), YOL, 0) if s > 0 else dik(o, (a, 5), (a, -5), YOL, 0)
    else:
        s = 1 if yon == 2 else -1
        a, b, c = s * KEN, s * (KEN + BOR), s * 5
        zem(o, -5, 5, min(a, b), max(a, b), 0, "karo", 0, 255); zem(o, -5, 5, min(b, c), max(b, c), 0, "karo")
        dik(o, (5, a), (-5, a), YOL, 0) if s > 0 else dik(o, (-5, a), (5, a), YOL, 0)


def kose(o, sx, sz):
    """İki yanı da yol olan kavşak köşesi: küçük yuvarlak bordür."""
    n, R = 4, 0.45
    c = v3(sx * 5, 0, sz * 5)
    pt = lambda q, r, y: c + v3(-sx * math.cos(q) * r, y, -sz * math.sin(q) * r)
    for j in range(n):
        q0, q1 = math.pi / 2 * j / n, math.pi / 2 * (j + 1) / n
        for (r0, r1, bo) in ((0.0, R - BOR, 0), (R - BOR, R, 255)):
            P = [pt(q0, r0, 0), pt(q0, r1, 0), pt(q1, r1, 0), pt(q1, r0, 0)]
            if np.cross(P[1] - P[0], P[2] - P[0])[1] < 0:
                P = P[::-1]
            if r0 == 0.0:
                P = [p for i, p in enumerate(P) if not any(np.allclose(p, P[k]) for k in range(i))]
            o.dort(P, [((p[0] + 5) / 10, (p[2] + 5) / 10) for p in P], ZEMIN["karo"], 0, bo, 0, yuzey="cam", ada=(0, [(0, 0)] * 4))
        P = [pt(q0, R, YOL), pt(q1, R, YOL), pt(q1, R, 0), pt(q0, R, 0)]
        n_ = np.cross(P[1] - P[0], P[2] - P[0])
        if n_ @ (P[0] - c - v3(0, YOL, 0)) < 0:
            P = P[::-1]
        o.dort(P, [(0, 0), (1, 0), (1, .15), (0, .15)], ZEMIN["karo"], 0, 255, 255, yuzey="cam", ada=(0, [(0, 0)] * 4))


def yol(o, ad, bagli, isaret):
    """bagli: [K, D, G, B]"""
    zem(o, -5, 5, -5, 5, YOL, "asfalt", ISARET[isaret])
    for i in range(4):
        if not bagli[i]:
            serit(o, i)
    for (i, j, sx, sz) in ((0, 1, 1, -1), (1, 2, 1, 1), (2, 3, -1, 1), (3, 0, -1, -1)):
        if bagli[i] and bagli[j]:
            kose(o, sx, sz)


def taban(o):
    """Yapı ve meydan karosu: kaldırım, dört yanı bordürle iner."""
    zem(o, -5, 5, -5, 5, 0, "karo")


def cim_taban(o):
    """Park karosu: bordürlü çim, çevresi kaldırım."""
    for (x0, x1, z0, z1) in ((-5, 5, -5, -3.9), (-5, 5, 3.9, 5), (-5, -3.9, -3.9, 3.9), (3.9, 5, -3.9, 3.9)):
        zem(o, x0, x1, z0, z1, 0, "karo")
    a, b = 3.9, 3.78
    for (x0, x1, z0, z1) in ((-a, a, -a, -b), (-a, a, b, a), (-a, -b, -b, b), (b, a, -b, b)):
        zem(o, x0, x1, z0, z1, 0.10, "karo", 0, 255)
    for (p, q) in (((-a, -a), (a, -a)), ((a, -a), (a, a)), ((a, a), (-a, a)), ((-a, a), (-a, -a))):
        dik(o, q, p, 0, 0.10)
    zem(o, -b, b, -b, b, 0.07, "cimen")


# ---------- Eşyalar ----------

def yuz(o, x=0, y=0, z=0, n=(0, 0, -1), g=1.0):
    return Yuz(o, (x, y, z), n, g)


def lamba(o):
    o.silindir((0, 0, 0), 0.17, 0.35, "boya", "gri", 10); o.silindir((0, 0.35, 0), 0.085, 6.6, "celik", "gri", 10, r2=0.05)
    o.boru([(0, 6.7, 0), (0, 7.25, -0.25), (0, 7.45, -0.9), (0, 7.48, -1.5)], 0.035, "celik", "gri", 7)
    f = yuz(o, 0, 7.40, -1.4); f.kutu(-0.14, 0.14, 0, 0.09, 0, 0.62, "boya", "koyu", yuzler="ousgk")
    f.kutu(-0.12, 0.12, -0.012, 0.0, 0.04, 0.58, "duz", "beyaz", yuzler="ta")


def lamba_eski(o):
    """Dökme demir çift fener (sahil ve eski çarşı)."""
    o.silindir((0, 0, 0), 0.20, 0.16, "boya", "siyah", 10); o.silindir((0, 0.16, 0), 0.15, 0.6, "boya", "siyah", 10, r2=0.07); o.silindir((0, 0.76, 0), 0.055, 2.9, "boya", "siyah", 10, r2=0.04)
    for s in (-1, 1):
        o.boru([(0, 3.35, 0), (s * 0.22, 3.25, 0), (s * 0.45, 3.35, 0), (s * 0.5, 3.55, 0)], 0.022, "boya", "siyah", 6)
        o.silindir((s * 0.5, 3.55, 0), 0.06, 0.05, "boya", "siyah", 8); o.silindir((s * 0.5, 3.60, 0), 0.10, 0.30, "duz", "beyaz", 8, r2=0.14); o.silindir((s * 0.5, 3.90, 0), 0.18, 0.13, "boya", "siyah", 8, r2=0.03)
    o.silindir((0, 3.66, 0), 0.04, 0.3, "boya", "siyah", 8, r2=0.01)


def konteyner(o):
    """Belediye çöp konteyneri: galvaniz gövde, kubbe kapak, tekerlek."""
    f = yuz(o, 0, 0.16, -0.5)
    P = lambda x, y, z: v3(x, y, z)
    a, b, h0, h1 = 0.55, 0.68, 0.16, 1.15
    for (n, p) in (("o", [P(a, h0, -.38), P(-a, h0, -.38), P(-b, h1, -.52), P(b, h1, -.52)]), ("k", [P(-a, h0, .38), P(a, h0, .38), P(b, h1, .52), P(-b, h1, .52)]), ("s", [P(-a, h0, -.38), P(-a, h0, .38), P(-b, h1, .52), P(-b, h1, -.52)]), ("g", [P(a, h0, .38), P(a, h0, -.38), P(b, h1, -.52), P(b, h1, .52)])):
        o.dort(p, [(0, 0), (1.2, 0), (1.3, 1), (-.1, 1)], "oluklu", "ana")
    k = 6
    for j in range(k):
        q0, q1 = math.pi * j / k, math.pi * (j + 1) / k
        z0, y0, z1, y1 = -math.cos(q0) * .54, h1 + math.sin(q0) * .30, -math.cos(q1) * .54, h1 + math.sin(q1) * .30
        o.dort([P(.7, y0, z0), P(-.7, y0, z0), P(-.7, y1, z1), P(.7, y1, z1)], [(0, 0), (1.4, 0), (1.4, .3), (0, .3)], "celik", "gri", n=[v3(0, math.sin(q0), -math.cos(q0))] * 2 + [v3(0, math.sin(q1), -math.cos(q1))] * 2)
        for s in (-1, 1):
            t = [P(s * .7, h1, 0), P(s * .7, y0, z0), P(s * .7, y1, z1)]
            o.dort(t if s > 0 else t[::-1], [(0, 0), (.5, 0), (.5, .3)], "celik", "gri")
    for x in (-.42, .42):
        for z in (-.28, .28):
            o.silindir((x + .03, .09, z), .09, .05, "plastik", "siyah", 8, eksen="x")


def cop_kutusu(o):
    o.boru([(0, 0, 0), (0, 1.05, 0)], 0.03, "boya", "koyu", 6); o.silindir((0, 0.45, -0.2), 0.16, 0.55, "boya", "yesil", 12, ust=False, r2=0.19); o.silindir((0, 0.46, -0.2), 0.15, 0.02, "boya", "siyah", 12); o.silindir((0, 1.04, -0.2), 0.20, 0.02, "boya", "koyu", 12)


def bank(o):
    f = yuz(o)
    for i in range(4):
        f.kutu(-0.85, 0.85, 0.43, 0.465, -0.20 + i * 0.115, -0.10 + i * 0.115, "kalas", "", yuzler="ousgka", don=False)
    for i in range(3):
        y0 = 0.56 + i * 0.13
        f.kutu(-0.85, 0.85, y0, y0 + 0.10, -0.27 - i * 0.03, -0.235 - i * 0.03, "kalas", "", yuzler="ousgka")
    for x in (-0.66, 0.66):
        o.boru([(x, 0, -0.20), (x, 0.42, -0.18), (x, 0.42, 0.20), (x, 0, 0.26)], 0.022, "boya", "siyah", 6); o.boru([(x, 0.40, 0.20), (x, 0.95, 0.33)], 0.022, "boya", "siyah", 6)
        o.boru([(x, 0.42, -0.18), (x, 0.66, -0.16), (x, 0.66, 0.24)], 0.018, "boya", "siyah", 6)


def direk(o):
    """Beton elektrik direği, üç izolatörlü travers. Teller city.gd'de çekilir."""
    o.silindir((0, 0, 0), 0.17, 8.4, "beton", "", 8, r2=0.10)
    f = yuz(o, 0, 7.7, 0); f.kutu(-0.9, 0.9, 0, 0.1, -0.16, -0.08, "boya", "gri", yuzler="ousgka")
    for x in (-0.8, 0.0, 0.8):
        o.silindir((x, 7.8, 0.12), 0.045, 0.16, "duz", "kahve", 8, r2=0.02)
    f.kutu(-0.2, 0.2, -3.2, -2.75, 0.15, 0.32, "boya", "gri", yuzler="ousgka")


def pano(o):
    """Telekom dolabı, üzerinde yırtık ilanlar."""
    f = yuz(o); f.kutu(-0.45, 0.45, 0, 0.12, -0.2, 0.2, "beton", "", yuzler="ousgk"); f.kutu(-0.43, 0.43, 0.12, 1.25, -0.17, 0.17, "boya", "gri", yuzler="ousgk"); f.kutu(-0.46, 0.46, 1.25, 1.30, -0.2, 0.2, "boya", "gri", yuzler="ousgka")
    f.kutu(-0.005, 0.005, 0.16, 1.2, 0.17, 0.174, "boya", "siyah", yuzler="o"); f.kutu(-0.35, -0.1, 0.6, 0.95, 0.17, 0.173, "duz", "kirik", yuzler="o"); f.kutu(0.08, 0.32, 0.7, 1.02, 0.17, 0.173, "duz", "sari", yuzler="o")


def duba(o):
    o.silindir((0, 0, 0), 0.055, 0.75, "boya", "koyu", 8); o.silindir((0, 0.75, 0), 0.07, 0.06, "boya", "koyu", 8, r2=0.03); o.silindir((0, 0.55, 0), 0.058, 0.09, "boya", "beyaz", 8, ust=False)


def saksi(o):
    o.silindir((0, 0, 0), 0.42, 0.55, "beton", "", 10, r2=0.52); o.silindir((0, 0.5, 0), 0.46, 0.02, "camur", "", 10)
    o.kure((0, 0.62, 0), 0.50, "yaprak", "", 10, 0.75, -0.1)


def durak(o):
    """Otobüs durağı: cam arkalık, bank, ışıklı pano."""
    f = yuz(o, 0, 0, 0.6)
    for x in (-1.9, 0, 1.9):
        o.boru([(x, 0, 0.6), (x, 2.35, 0.6)], 0.035, "celik", "gri", 6)
    f.kutu(-2.1, 2.1, 2.35, 2.45, -0.1, 1.5, "boya", "gri", yuzler="ousgka")
    for (a, b) in ((-1.86, -0.04), (0.04, 1.86)):
        f.kutu(a, b, 0.25, 0.30, -0.01, 0.01, "celik", "gri", yuzler="ouk"); f.kutu(a, b, 2.15, 2.20, -0.01, 0.01, "celik", "gri", yuzler="ouk")
    f.kutu(-1.6, 1.6, 0.44, 0.49, 0.1, 0.5, "kalas", "", yuzler="ousgka")
    for x in (-1.3, 1.3):
        f.kutu(x - 0.03, x + 0.03, 0, 0.44, 0.15, 0.45, "boya", "koyu", yuzler="osgk")
    y = Yuz(o, (1.98, 0.35, 0.0), (-1, 0, 0), 1.0); y.kutu(-0.6, 0.6, 0, 1.75, -0.12, 0, "boya", "koyu", yuzler="ousgk"); y.dort(-0.54, 0.54, 0.06, 1.69, 0.004, "duz", "mavi"); y.dort(-0.45, 0.45, 0.5, 1.3, 0.008, "duz", "kirik")


def trafik_isigi(o):
    o.silindir((0, 0, 0), 0.07, 3.3, "boya", "sari", 8, r2=0.06)
    f = yuz(o, 0, 2.35, -0.07); f.kutu(-0.17, 0.17, 0, 0.95, -0.02, 0.18, "boya", "siyah", yuzler="ousgka")
    for i, t in enumerate(("yesil", "sari", "kirmizi")):
        c = f.p(0, 0.17 + i * 0.30, 0.18); o.silindir(c + v3(0, 0, 0.0), 0.10, 0.001, "duz", t, 10, eksen="z"); 
        n = 10
        for j in range(n):
            q0, q1 = 2 * math.pi * j / n, 2 * math.pi * (j + 1) / n
            o.dort([c + v3(0, 0, -.004), c + v3(-math.cos(q0) * .1, math.sin(q0) * .1, -.004), c + v3(-math.cos(q1) * .1, math.sin(q1) * .1, -.004)][::1], [(0, 0), (.1, 0), (.1, .1)], "duz", t)
        f.kutu(-0.12, 0.12, 0.17 + i * 0.30 + 0.09, 0.17 + i * 0.30 + 0.115, 0.18, 0.30, "boya", "siyah", yuzler="ousga")
    f.kutu(-0.12, 0.12, -0.75, -0.25, 0.0, 0.10, "boya", "siyah", yuzler="ousga")


def levha(o, tur):
    o.boru([(0, 0, 0), (0, 2.75, 0)], 0.028, "celik", "gri", 6)
    c = v3(0, 2.45, -0.035); n = 8 if tur == "dur" else 20
    if tur in ("dur", "park"):
        for (R, t, z) in ((0.32, "beyaz" if tur == "dur" else "kirmizi", 0.0), (0.29 if tur == "dur" else 0.25, "kirmizi" if tur == "dur" else "mavi", -0.003)):
            for j in range(n):
                q0, q1 = 2 * math.pi * (j + .5) / n, 2 * math.pi * (j + 1.5) / n
                o.dort([c + v3(0, 0, z), c + v3(-math.cos(q0) * R, math.sin(q0) * R, z), c + v3(-math.cos(q1) * R, math.sin(q1) * R, z)], [(0, 0), (.1, 0), (.1, .1)], "duz", t)
        f = Yuz(o, c + v3(0, 0, -.006), (0, 0, -1), 1)
        if tur == "park":
            a = math.radians(45); d = v3(-math.cos(a), math.sin(a), 0); e = v3(-math.sin(a), -math.cos(a), 0)
            o.dort([f.t - d * .25 - e * .028, f.t + d * .25 - e * .028, f.t + d * .25 + e * .028, f.t - d * .25 + e * .028][::-1], [(0, 0), (.5, 0), (.5, .05), (0, .05)], "duz", "kirmizi")
        else:  # DUR harfleri
            def b(x0, x1, y0, y1): f.dort(x0, x1, y0, y1, 0, "duz", "beyaz")
            for (x, h) in ((-.19, "D"), (-.05, "U"), (.09, "R")):
                b(x, x + .03, -.08, .08)
                if h == "D": b(x, x + .09, .055, .08); b(x, x + .09, -.08, -.055); b(x + .075, x + .105, -.06, .06)
                if h == "U": b(x, x + .1, -.08, -.055); b(x + .075, x + .105, -.08, .08)
                if h == "R": b(x, x + .09, .055, .08); b(x, x + .09, -.01, .012); b(x + .075, x + .105, 0, .07); b(x + .06, x + .09, -.08, 0)
        P = [c + v3(0, .32, .004), c + v3(-.3, 0, .004), c + v3(0, -.32, .004), c + v3(.3, 0, .004)]
        o.dort(P[::-1], [(0, 0), (.3, 0), (.3, .3), (0, .3)], "celik", "gri")
    else:  # mavi kare: yaya geçidi
        f = Yuz(o, c, (0, 0, -1), 1); f.kutu(-.28, .28, -.28, .28, -.01, 0, "duz", "mavi", yuzler="okusga"); P = [f.p(-.2, -.17, .004), f.p(.2, -.17, .004), f.p(0, .2, .004)]
        o.dort(P, [(0, 0), (.4, 0), (.2, .4)], "duz", "beyaz"); f.dort(-.03, .03, -.12, .06, .008, "duz", "siyah"); f.dort(-.09, -.03, -.13, -.08, .008, "duz", "siyah"); f.dort(.03, .09, -.13, -.08, .008, "duz", "siyah")


def manav(o):
    """Manav sergisi: basamaklı kasalar, içinde meyve sebze yığınları."""
    f = yuz(o); renk = ["kirmizi", "turuncu", "sari", "yesil", "kirmizi", "bej", "yesil", "turuncu"]
    for s in range(2):
        for i in range(4):
            x0, y0, z = -1.2 + i * 0.6, 0.35 + s * 0.28, 0.35 - s * 0.45
            f.kutu(x0 + .02, x0 + .58, y0 - .16, y0, z - .42, z, "kalas", "", yuzler="ousgk")
            for a in range(4):
                for b in range(2):
                    o.kure(f.p(x0 + .12 + a * .12, y0 + .01, z - .12 - b * .16), .082, "duz", renk[(i + s * 3) % 8], 5, 1.0, 0.0)
    f.kutu(-1.2, 1.2, 0, .2, -.5, .3, "kalas", "", yuzler="osgu")


def masa(o):
    """Çay ocağı masası: kare masa, dört hasır tabure."""
    f = yuz(o); f.kutu(-.35, .35, .70, .73, -.35, .35, "ahsap", "", yuzler="ousgka")
    for (x, z) in ((-.3, -.3), (.3, -.3), (-.3, .3), (.3, .3)):
        f.kutu(x - .02, x + .02, 0, .70, z - .02, z + .02, "ahsap", "", yuzler="osgk")
    for (x, z) in ((-.75, 0), (.75, 0), (0, -.75), (0, .75)):
        f.kutu(x - .18, x + .18, .40, .44, z - .18, z + .18, "tente", "bej", yuzler="ousgka")
        for (a, b) in ((-.15, -.15), (.15, -.15), (-.15, .15), (.15, .15)):
            f.kutu(x + a - .016, x + a + .016, 0, .40, z + b - .016, z + b + .016, "ahsap", "", yuzler="osgk")
    for (x, z) in ((-.15, .1), (.18, -.1)):
        o.silindir(f.p(x, .73, z), .045, .008, "duz", "beyaz", 8); o.silindir(f.p(x, .738, z), .022, .06, "duz", "kahve", 8, r2=.028)


def semsiye(o):
    o.silindir((0, 0, 0), .25, .08, "beton", "", 10); o.boru([(0, .08, 0), (0, 2.5, 0)], .022, "celik", "", 6); n = 8
    for j in range(n):
        q0, q1 = 2 * math.pi * j / n, 2 * math.pi * (j + 1) / n
        a, b = v3(math.cos(q0) * 1.45, 2.05, -math.sin(q0) * 1.45), v3(math.cos(q1) * 1.45, 2.05, -math.sin(q1) * 1.45); t = v3(0, 2.6, 0)
        t_ = "tente" if j % 2 else "kirik"
        o.dort([a, b, t], [(0, 0), (.14, 0), (.07, 1)], "keten" if False else "duz", t_); o.dort([b, a, t], [(0, 0), (.14, 0), (.07, 1)], "duz", t_)
        o.dort([a + v3(0, -.16, 0), b + v3(0, -.16, 0), b, a], [(0, 0), (.14, 0), (.14, .1), (0, .1)], "duz", t_); o.dort([b + v3(0, -.16, 0), a + v3(0, -.16, 0), a, b], [(0, 0), (.14, 0), (.14, .1), (0, .1)], "duz", t_)


def bahce_duvari(o):
    """10 m'lik bahçe duvarı: taş kaide, demir parmaklık, ayaklar. Ortada 3 m kapı aralığı."""
    f = yuz(o)
    for (a, b) in ((-5, -1.5), (1.5, 5)):
        f.kutu(a, b, 0, .55, -.1, .1, "moloz", "bej", yuzler="ousgk"); f.kutu(a, b, .55, .60, -.13, .13, "mermer", "", yuzler="ousgka")
        o.dort([f.p(a, .6, 0), f.p(b, .6, 0), f.p(b, 1.45, 0), f.p(a, 1.45, 0)], [(0, 1), (b - a, 1), (b - a, 0), (0, 0)], 0, "koyu", yuzey="kes")
        for x in (a + .12, b - .12):
            f.kutu(x - .16, x + .16, 0, 1.6, -.16, .16, "moloz", "bej", yuzler="ousgk"); f.kutu(x - .2, x + .2, 1.6, 1.68, -.2, .2, "mermer", "", yuzler="ousgka")


def cit(o):
    """10 m'lik budanmış çit, ortada boşluk."""
    f = yuz(o)
    for (a, b) in ((-5, -1.5), (1.5, 5)):
        f.kutu(a, b, 0, 1.0, -.3, .3, "yaprak", "", yuzler="ousgk")


def tel_cit(o):
    f = yuz(o)
    o.dort([f.p(-5, .1, 0), f.p(5, .1, 0), f.p(5, 2.0, 0), f.p(-5, 2.0, 0)], [(0, 1), (8, 1), (8, 0), (0, 0)], 2, "gri", yuzey="kes")
    for i in range(5):
        o.boru([(-5 + i * 2.5, 0, 0), (-5 + i * 2.5, 2.1, 0)], .025, "celik", "gri", 6)
    f.kutu(-5, 5, 0, .15, -.08, .08, "beton", "", yuzler="ouk")


def simit(o):
    """Simitçi tezgâhı: camlı vitrin araba."""
    f = yuz(o); f.kutu(-.7, .7, .55, 1.0, -.3, .3, "boya", "kirmizi", yuzler="ousgka"); f.kutu(-.72, .72, 1.75, 1.82, -.33, .33, "boya", "kirmizi", yuzler="ousgka")
    for (x, z) in ((-.68, -.28), (.68, -.28), (-.68, .28), (.68, .28)):
        f.kutu(x - .015, x + .015, 1.0, 1.75, z - .015, z + .015, "celik", "sari", yuzler="osgk")
    for s in range(3):
        f.kutu(-.66, .66, 1.05 + s * .24, 1.06 + s * .24, -.26, .26, "celik", "", yuzler="ouka")
        for i in range(8):
            o.silindir(f.p(-.55 + i * .157, 1.06 + s * .24, .12 - (i % 2) * .2), .07, .035, "duz", "turuncu", 8)
    for x in (-.5, .5):
        o.silindir((x + .02, .3, -.33), .28, .04, "plastik", "siyah", 14, eksen="z"); o.silindir((x + .02, .3, .30), .28, .04, "plastik", "siyah", 14, eksen="z")
    f.kutu(-.66, .66, 1.86, 2.10, -.02, .02, "boya", "kirik", yuzler="ousgka")


def kasa_yigini(o):
    f = yuz(o); r = np.random.default_rng(5)
    for i, (x, y, a) in enumerate(((-.35, 0, "kalas"), (.3, 0, "kalas"), (-.3, .32, "kalas"), (.95, 0, "duz"))):
        f.kutu(x - .28, x + .28, y, y + .30, -.2, .2, a, "bej" if a == "duz" else "", yuzler="ousgk")
    for i in range(3):
        o.silindir((-1.1 + .02 * i, i * .17, .05), .31, .16, "plastik", "siyah", 14)


def tel20(o):
    """İki direk arasında sarkan üç tel (+z yönünde 20 m)."""
    for x in (-0.8, 0.0, 0.8):
        P = [(x, 7.95 - 0.55 * (1 - (2 * i / 8 - 1) ** 2), 0.12 + 20 * i / 8) for i in range(9)]
        o.boru(P, 0.014, "boya", "siyah", 3)


ESYA = {"lamba": lamba, "lamba_eski": lamba_eski, "konteyner": konteyner, "cop_kutusu": cop_kutusu, "bank": bank, "direk": direk, "pano": pano, "duba": duba, "saksi": saksi, "durak": durak, "trafik_isigi": trafik_isigi,
        "levha_dur": lambda o: levha(o, "dur"), "levha_park": lambda o: levha(o, "park"), "levha_yaya": lambda o: levha(o, "yaya"), "manav": manav, "masa": masa, "semsiye": semsiye, "bahce_duvari": bahce_duvari, "cit": cit, "tel_cit": tel_cit, "simit": simit, "kasa_yigini": kasa_yigini, "tel20": tel20}
YOLLAR = {"yol_duz": ([1, 0, 1, 0], "duz"), "yol_gecit": ([1, 0, 1, 0], "gecit"), "yol_kavsak": ([1, 1, 1, 1], "kavsak"), "yol_t": ([1, 1, 1, 0], "t"), "yol_kose": ([0, 1, 1, 0], "kose"), "yol_son": ([0, 0, 1, 0], "bos")}

if __name__ == "__main__":
    P = []
    for ad, (b, i) in YOLLAR.items():
        o = Orgu(); o.yeni_ada(1, 1); yol(o, ad, b, i); P.append((ad, o))
    for ad, f in (("taban", taban), ("taban_cim", cim_taban)):
        o = Orgu(); o.yeni_ada(1, 1); f(o); P.append((ad, o))
    for ad, f in ESYA.items():
        o = Orgu(); o.yeni_ada(1, 1); f(o); P.append((ad, o)); print(ad, ucgen(o), end=" | ")
    glb_yaz(os.path.join(KOK, "assets", "yapi", "sokak.glb"), [(ad, o, [None] * len(o.ada), [(1, 1)] * len(o.ada)) for ad, o in P], 256)
    print()
