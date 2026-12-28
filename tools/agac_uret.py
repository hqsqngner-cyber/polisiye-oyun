#!/usr/bin/env python3
"""Ağaçları üretir: assets/agac/*.glb ve yaprak.png. Dışarıdan model ya da görüntü kullanılmaz.

Taç, yaprak kümesi resimli çok sayıda küçük karttan oluşur; kartların normalleri tacın küresine göre verilir,
böylece ağaç köşeli değil yumuşak ışık alır. Köşe rengi: R iç gölge, G kart başına ton, B salınım payı.

Kullanım:  python3 tools/agac_uret.py        (gereken: numpy, pillow)
"""
import sys
from pathlib import Path

import numpy as np
from PIL import Image, ImageDraw

sys.path.insert(0, str(Path(__file__).resolve().parent))
import glb  # noqa: E402

CIKTI = Path(__file__).resolve().parent.parent / "assets" / "agac"
# yaprak.png: 4x2 hücre
HUCRE = {"genis": (0, 0), "ince": (1, 0), "servi": (2, 0), "palmiye": (3, 0), "turunc": (0, 1), "igne": (1, 1), "begonvil": (2, 1), "seyrek": (3, 1)}
SUT, SAT = 4, 2


# ---------- Yaprak dokusu ----------

def yaprak(d, x, y, boy, en, aci, ton, tur, b=0):
    """Sivri uçlu tek yaprak ve orta damarı. Renk: R ton, G yaprağın rastgele sayısı (sararma), B tür (0 yaprak, 128 begonvil çiçeği, 255 turunç)."""
    t = np.linspace(0, 1, 7)
    k = np.sin(np.pi * t**0.8) * en / 2
    ux, uy = np.cos(aci), np.sin(aci)
    # yaprağın bir yarısı daha açık: ışık kıvrımı
    for yon, dt in ((1, 0), (-1, 20)):
        p = [(x + ux * boy * a - uy * c * yon, y + uy * boy * a + ux * c * yon) for a, c in zip(t, k)]
        d.polygon(p, fill=(min(255, ton + dt), tur, b, 255))


def yaprak_dokusu():
    B, K = 512, 3
    rng = np.random.default_rng(12)
    tum = Image.new("RGBA", (B * SUT, B * SAT), (135, 100, 0, 0))
    for ad, (cx, cy) in HUCRE.items():
        S = B * K
        im = Image.new("RGBA", (S, S), (135, 100, 0, 0))
        d = ImageDraw.Draw(im)
        dal = lambda p, w: d.line([(q[0] * S, q[1] * S) for q in p], fill=(70, 40, 0, 255), width=max(1, int(w * S)))
        if ad in ("genis", "ince", "turunc", "begonvil", "seyrek"):
            # ortadan dağılan ince dallar; yapraklar dalların iki yanına, uçlara doğru seyrelerek dizilir
            dn, yn, bo, eo = {"genis": (23, 38, 0.076, 0.62), "ince": (26, 46, 0.070, 0.32), "turunc": (22, 40, 0.082, 0.48), "begonvil": (22, 46, 0.054, 0.75),
                              "seyrek": (9, 20, 0.070, 0.55)}[ad]
            isler = []
            for i in range(dn):
                a = 2 * np.pi * i / dn + rng.normal(0, 0.25)
                L = rng.uniform(0.30, 0.46)
                egri = rng.normal(0, 0.9)
                P = [np.array([0.5, 0.5])]
                for j in range(1, 11):
                    aa = a + egri * j / 10
                    P.append(P[-1] + np.array([np.cos(aa), np.sin(aa)]) * L / 10)
                dal(P, 0.004)
                for j in range(yn):
                    u = rng.random()**0.72
                    q = P[int(u * 10)] + (P[min(10, int(u * 10) + 1)] - P[int(u * 10)]) * (u * 10 % 1)
                    yon = a + egri * u + (1 if j % 2 else -1) * rng.uniform(0.4, 1.3)
                    isler.append((rng.random() * 0.75 + 0.25 * u, q + rng.normal(0, 0.012, 2), bo * rng.uniform(0.65, 1.15), yon))
            isler.sort(key=lambda q: q[0])
            for i, (_, q, b, yon) in enumerate(isler):
                u = i / len(isler)
                q = np.clip(q, 0.09, 0.91)
                cicek = ad == "begonvil" and rng.random() < 0.72
                yaprak(d, q[0] * S, q[1] * S, b * S, b * S * eo, yon, int(np.clip(80 + 125 * u + rng.normal(0, 18), 50, 225)), int(rng.integers(0, 256)), 128 if cicek else 0)
            if ad == "turunc":
                for i in range(9):
                    a, r = rng.random() * 2 * np.pi, 0.36 * rng.random()**0.6
                    x, y, q = (0.5 + r * np.cos(a)) * S, (0.5 + r * np.sin(a)) * S, 0.030 * S
                    for k in range(6):
                        d.ellipse([x - q * (1 - k / 7) - q * 0.05 * k, y - q * (1 - k / 7) - q * 0.06 * k, x + q * (1 - k / 7) - q * 0.05 * k, y + q * (1 - k / 7) - q * 0.06 * k], fill=(110 + 18 * k, 60, 255, 255))
        elif ad == "servi":
            for i in range(2000):
                x = np.clip(0.5 + rng.normal(0, 0.15), 0.10, 0.90)
                y = rng.uniform(0.09, 0.93)
                yon = -np.pi / 2 + (x - 0.5) * 1.6 + rng.normal(0, 0.28)
                yaprak(d, x * S, y * S, 0.060 * S, 0.014 * S, yon, int(np.clip(75 + 120 * i / 2000 + rng.normal(0, 18), 50, 230)), int(rng.integers(0, 256)))
        elif ad == "igne":
            # fıstık çamı: uçta toplanan iğne demetleri
            for i in range(95):
                r, a = 0.36 * rng.random()**0.55, rng.random() * 2 * np.pi
                x, y = 0.5 + r * np.cos(a), 0.5 + r * np.sin(a)
                for k in range(26):
                    yaprak(d, x * S, y * S, 0.095 * S * rng.uniform(0.7, 1.1), 0.0062 * S, a + rng.normal(0, 1.0), int(np.clip(70 + 120 * i / 95 + rng.normal(0, 20), 50, 230)), int(rng.integers(0, 256)))
        else:
            # palmiye dalı: soldan (sap) sağa (uç) uzanır
            for i in range(74):
                u = 0.05 + 0.91 * i / 74
                b = 0.40 * np.sin(np.pi * min(1, 0.18 + u * 0.86))**0.8
                for yon in (-1, 1):
                    yaprak(d, u * S, 0.5 * S, b * S * rng.uniform(0.86, 1.04), 0.017 * S, yon * (1.15 - 0.55 * u) + rng.normal(0, 0.06), int(105 + 60 * u + rng.normal(0, 22)), int(rng.integers(0, 230)))
            d.line([(0.01 * S, 0.5 * S), (0.97 * S, 0.5 * S)], fill=(190, 60, 0, 255), width=int(0.012 * S))
        # saydam yerlerin rengi komşu yapraklardan yayılır; uzaktan bakınca kenarda açık leke oluşmaz
        q = np.asarray(im, np.float32).reshape(B, K, B, K, 4)
        w = q[..., 3:] / 255
        pay = w.sum((1, 3))
        renk = np.where(pay > 0, (q[..., :3] * w).sum((1, 3)) / np.maximum(pay, 1e-6), [135, 100, 0])
        tum.paste(Image.fromarray(np.concatenate([renk, pay / K**2 * 255], -1).astype(np.uint8), "RGBA"), (cx * B, cy * B))
    tum.save(CIKTI / "yaprak.png")


# ---------- Ağ parçaları ----------

class Parca:
    def __init__(s):
        s.v, s.n, s.uv, s.i, s.c, s.say = [], [], [], [], [], 0

    def ekle(s, v, n, uv, i, c):
        s.v.append(np.asarray(v, float))
        s.n.append(np.asarray(n, float))
        s.uv.append(np.asarray(uv, float))
        s.c.append(np.asarray(c, float))
        s.i.append(np.asarray(i, int) + s.say)
        s.say += len(v)

    def ver(s, ad):
        n = np.concatenate(s.n)
        n = n / np.maximum(np.linalg.norm(n, axis=1, keepdims=True), 1e-9)
        return (ad, np.concatenate(s.v), n, np.concatenate(s.uv), np.concatenate(s.i), np.concatenate(s.c))


def birim(v):
    v = np.asarray(v, float)
    return v / max(np.linalg.norm(v), 1e-9)


def boru(p, yol, yari, n=8, salinim=0.0):
    """Eğri boyunca incelen gövde ya da dal."""
    yol = np.array(yol, float)
    a = np.linspace(0, 2 * np.pi, n + 1)
    boy = np.concatenate([[0], np.cumsum(np.linalg.norm(np.diff(yol, axis=0), axis=1))])
    V, N, U, C = [], [], [], []
    for k, (q, r) in enumerate(zip(yol, yari)):
        y = birim(yol[min(k + 1, len(yol) - 1)] - yol[max(k - 1, 0)])
        s1 = birim(np.cross(y, [0.13, 0.05, 1.0]))
        s2 = np.cross(y, s1)
        for t in a:
            e = s1 * np.cos(t) + s2 * np.sin(t)
            V.append(q + e * r)
            N.append(e)
            U.append((t / (2 * np.pi) * 2, boy[k] * 0.8))
            C.append((1, 0.5, salinim * k / len(yol), 1))
    m = n + 1
    I = [t for k in range(len(yol) - 1) for j in range(n) for t in ([k * m + j, (k + 1) * m + j + 1, (k + 1) * m + j], [k * m + j, k * m + j + 1, (k + 1) * m + j + 1])]
    p.ekle(V, N, U, I, C)


def hucre_uv(ad, u, v):
    cx, cy = HUCRE[ad]
    return ((cx + 0.02 + 0.96 * u) / SUT, (cy + 0.02 + 0.96 * v) / SAT)


def kart(p, merkez, bak, yukari, en, boy, hucre, normal, golge, ton, sal):
    """Verilen yöne bakan yaprak kümesi kartı; normali tacın yuvarlağından gelir."""
    bak = birim(bak)
    sag = birim(np.cross(yukari, bak))
    ust = np.cross(bak, sag)
    v, n, uv = [], [], []
    for a, b in ((-1, -1), (1, -1), (1, 1), (-1, 1)):
        v.append(merkez + sag * a * en / 2 + ust * b * boy / 2 - bak * 0.10 * en * (a * a + b * b) / 2)
        n.append(np.asarray(normal) + 0.35 * (sag * a + ust * b))
        uv.append(hucre_uv(hucre, (a + 1) / 2, 1 - (b + 1) / 2))
    p.ekle(v, n, uv, [[0, 1, 2], [0, 2, 3]], [(golge, ton, sal, 1)] * 4)


def cekirdek(p, merkez, yari, sal, n=8, m=6):
    """Tacın içini dolduran koyu kütle; yaprakların arasından gökyüzü delik delik görünmez."""
    a, b = np.meshgrid(np.linspace(0, 2 * np.pi, n + 1), np.linspace(-np.pi / 2, np.pi / 2, m), indexing="ij")
    e = np.stack([np.cos(b) * np.cos(a), np.sin(b), np.cos(b) * np.sin(a)], -1).reshape(-1, 3)
    I = [t for i in range(n) for j in range(m - 1) for t in ([i * m + j, i * m + j + 1, (i + 1) * m + j + 1], [i * m + j, (i + 1) * m + j + 1, (i + 1) * m + j])]
    p.ekle(merkez + e * yari, e, np.tile(hucre_uv("genis", 0.5, 0.5), (len(e), 1)), I, np.tile((0.30, 0.5, sal, 1), (len(e), 1)))


def altin(n, k):
    """Küre üzerinde eşit dağılmış yön."""
    y = 1 - 2 * (k + 0.5) / n
    a = k * 2.399963
    r = np.sqrt(1 - y * y)
    return np.array([np.cos(a) * r, y, np.sin(a) * r])


def genis_agac(tohum, boy, tac, topak, kart_boy, hucre="genis", govde=0.17, dal=5, sik=22, yassi=1.0, dip=0.62):
    """Geniş yapraklı ağaç (çınar, ıhlamur, zeytin). boy: tacın ortasının yüksekliği."""
    rng = np.random.default_rng(tohum)
    g, y = Parca(), Parca()
    egim = rng.normal(0, 0.12, 2)
    ust = np.array([egim[0], boy * dip, egim[1]])
    boru(g, [(0, -0.1, 0), (egim[0] * 0.2, boy * 0.22, egim[1] * 0.1), tuple(ust)], [govde * 1.45, govde, govde * 0.72])
    merkez = np.array([egim[0], boy, egim[1]])
    toplar = []
    for k in range(topak):
        a = k / topak * 2 * np.pi + rng.normal(0, 0.25)
        r = tac * rng.uniform(0.42, 0.62)
        toplar.append((merkez + [np.cos(a) * r, rng.uniform(-0.28, 0.22) * tac, np.sin(a) * r], tac * rng.uniform(0.50, 0.64)))
    toplar.append((merkez + [0, tac * 0.42 * yassi, 0], tac * 0.62))
    toplar.append((merkez, tac * 0.66))
    for q, r in toplar[:dal]:
        boru(g, [tuple(ust - [0, 0.25, 0]), tuple((ust + q) / 2 + [0, 0.05, 0]), tuple(q)], [govde * 0.62, govde * 0.42, govde * 0.16], 6, 0.4)
    cekirdek(y, merkez, np.array([0.66, 0.46 * yassi, 0.66]) * tac, 0.5)
    for q, r in toplar:
        n = int(sik + r * 9)
        for k in range(n):
            e = altin(n, k)
            if e[1] < -0.72:
                continue
            yer = q + e * [1, yassi, 1] * r * rng.uniform(0.80, 1.06)
            dis = birim((yer - merkez) * [1, 1.25, 1])
            uz = np.linalg.norm((yer - merkez) / [1.12 * tac, 0.95 * tac, 1.12 * tac])
            golge = np.clip(0.30 + 0.62 * uz + 0.22 * e[1], 0.28, 1.0)
            bak = birim(e + rng.normal(0, 0.45, 3) + [0, 0.25, 0])
            kart(y, yer, bak, birim(rng.normal(0, 1, 3)), kart_boy * rng.uniform(0.85, 1.2), kart_boy * rng.uniform(0.85, 1.2), hucre,
                 dis * 0.75 + e * 0.35 + [0, 0.18, 0], golge, rng.random(), 0.5 + 0.5 * np.clip((yer[1] - boy * 0.5) / boy, 0, 1))
    return g, y


def servi(tohum, boy):
    """İnce uzun servi."""
    rng = np.random.default_rng(tohum)
    g, y = Parca(), Parca()
    boru(g, [(0, -0.1, 0), (0, boy * 0.16, 0)], [0.13, 0.10])
    yari = lambda t: 0.92 * np.sin(np.pi * np.clip(t * 0.93 + 0.06, 0, 1))**0.75 * (1 - 0.35 * t)
    cekirdek(y, np.array([0, boy * 0.52, 0]), np.array([0.40, boy * 0.43, 0.40]), 0.4, 8, 8)
    for k in range(170):
        t = (k + 0.5) / 170
        a = k * 2.399963
        r = yari(t)
        e = np.array([np.cos(a), 0, np.sin(a)])
        yer = e * r * 0.72 + [0, 0.35 + t * (boy - 0.5), 0]
        kart(y, yer, e + [0, 0.12, 0], np.array([0, 1, 0.0]) + e * -0.12 + rng.normal(0, 0.05, 3), 0.95 * rng.uniform(0.8, 1.1), 1.35 * rng.uniform(0.85, 1.1), "servi",
             e + [0, 0.25, 0], np.clip(0.62 + 0.35 * rng.random(), 0, 1), rng.random(), 0.3 + 0.7 * t)
    return g, y


def palmiye(tohum, boy):
    """Sahil palmiyesi: hafif eğik gövde, kemer gibi dökülen dallar."""
    rng = np.random.default_rng(tohum)
    g, y = Parca(), Parca()
    t = np.linspace(0, 1, 9)
    eg = 0.55
    yol = [(eg * a**2, boy * a - 0.1, 0.12 * np.sin(a * 2)) for a in t]
    boru(g, yol, [0.24, 0.185, 0.17, 0.165, 0.16, 0.155, 0.15, 0.16, 0.21], 9, 0.5)
    tepe = np.array(yol[-1])
    cekirdek(y, tepe + [0, 0.05, 0], np.array([0.30, 0.34, 0.30]), 0.8, 7, 5)
    n = 26
    for k in range(n):
        a = k * 2.399963
        kat = k / n
        yuk = 1.05 - 1.35 * kat + rng.normal(0, 0.08)
        L = 2.75 * rng.uniform(0.9, 1.08)
        e = np.array([np.cos(a), 0, np.sin(a)])
        yan = np.array([-e[2], 0, e[0]])
        N = 6
        q, yon = tepe.copy(), yuk
        V, Nn, U, C = [], [], [], []
        for j in range(N + 1):
            u = j / N
            d = e * np.cos(yon) + np.array([0, 1, 0]) * np.sin(yon)
            dik = birim(np.cross(yan, d))
            dik = dik if dik[1] > 0 else -dik
            for s, w in ((-1, 0.0), (0, 0.5), (1, 1.0)):
                en = 0.62
                V.append(q + yan * s * en - dik * abs(s) * 0.20)
                Nn.append(dik + yan * s * 0.35 + [0, 0.35, 0])
                U.append(hucre_uv("palmiye", u, 0.5 + s * 0.40))
                C.append((np.clip(0.55 + 0.45 * u + 0.1 * (yuk > 0.3), 0, 1), rng.random() * 0.2 + 0.4 * (k % 3) / 2, 0.6 + 0.4 * u, 1))
            q = q + d * L / N
            yon -= 0.33 * (0.5 + u)
        I = [x for j in range(N) for s in (0, 1) for x in ([j * 3 + s, (j + 1) * 3 + s, (j + 1) * 3 + s + 1], [j * 3 + s, (j + 1) * 3 + s + 1, j * 3 + s + 1])]
        y.ekle(V, Nn, U, I, C)
    return g, y


def cali(tohum, yari, hucre="ince"):
    rng = np.random.default_rng(tohum)
    g, y = Parca(), Parca()
    boru(g, [(0, -0.05, 0), (0, yari * 0.4, 0)], [0.04, 0.02], 5)
    cekirdek(y, np.array([0, yari * 0.42, 0]), np.array([0.85, 0.52, 0.85]) * yari, 0.3)
    for k in range(44):
        e = altin(62, k)
        yer = np.array([e[0] * yari * 0.85, max(0.12, yari * 0.45 + e[1] * yari * 0.55), e[2] * yari * 0.85])
        kart(y, yer, e + rng.normal(0, 0.35, 3) + [0, 0.3, 0], birim(rng.normal(0, 1, 3)), yari * 0.95, yari * 0.95, hucre, e + [0, 0.35, 0],
             np.clip(0.55 + 0.45 * e[1] + 0.1, 0.35, 1), rng.random(), 0.4)
    return g, y


if __name__ == "__main__":
    CIKTI.mkdir(parents=True, exist_ok=True)
    yaprak_dokusu()
    for ad, (g, y) in {
        "cinar_a": genis_agac(3, 4.9, 2.35, 8, 1.30, govde=0.20),
        "cinar_b": genis_agac(8, 5.9, 2.70, 9, 1.45, govde=0.25),
        "zeytin": genis_agac(21, 2.75, 1.50, 7, 0.95, "ince", 0.19, 5),
        "turunc": genis_agac(33, 2.55, 0.98, 5, 0.80, "turunc", 0.075, 3, 16),
        "fistik_cami": genis_agac(41, 7.2, 2.9, 9, 1.35, "igne", 0.21, 7, 18, 0.42, 0.84),
        "servi": servi(5, 8.4),
        "palmiye": palmiye(9, 6.6),
        "cali": cali(4, 0.75),
        "begonvil": cali(14, 1.25, "begonvil"),
    }.items():
        n = glb.yaz(CIKTI / f"{ad}.glb", {"agac": [g.ver("govde"), y.ver("yaprak")]}, [("agac", "agac", (0, 0, 0), False)])
        print(ad, n, "üçgen")
