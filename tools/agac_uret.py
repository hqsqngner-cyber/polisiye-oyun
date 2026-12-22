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
HUCRE = {"genis": (0, 0), "servi": (1, 0), "palmiye": (0, 1), "ince": (1, 1)}


# ---------- Yaprak dokusu ----------

def yaprak(d, x, y, boy, en, aci, ton, tur):
    """Sivri uçlu tek yaprak ve orta damarı. Renk: R ton, G yaprağın rastgele sayısı (sararma)."""
    t = np.linspace(0, 1, 9)
    k = np.sin(np.pi * t**0.8) * en / 2
    ux, uy = np.cos(aci), np.sin(aci)
    p = [(x + ux * boy * a - uy * b, y + uy * boy * a + ux * b) for a, b in zip(t, k)]
    p += [(x + ux * boy * a + uy * b, y + uy * boy * a - ux * b) for a, b in zip(t[::-1], k[::-1])]
    d.polygon(p, fill=(ton, tur, 0, 255))
    d.line([(x, y), (x + ux * boy * 0.9, y + uy * boy * 0.9)], fill=(min(255, ton + 32), tur, 0, 255), width=max(1, int(en / 9)))


def yaprak_dokusu():
    B, K = 512, 2
    rng = np.random.default_rng(12)
    tum = Image.new("RGBA", (B * 2, B * 2), (135, 100, 0, 0))
    for ad, (cx, cy) in HUCRE.items():
        S = B * K
        im = Image.new("RGBA", (S, S), (135, 100, 0, 0))
        d = ImageDraw.Draw(im)
        if ad in ("genis", "ince"):
            n, bo, eo = (118, 0.125, 0.58) if ad == "genis" else (210, 0.090, 0.36)
            # önce arkadaki koyu yapraklar, sonra üstteki açık yapraklar
            for i in range(n):
                r = 0.43 * rng.random()**0.62
                a = rng.random() * 2 * np.pi
                x, y = 0.5 + r * np.cos(a), 0.5 + r * np.sin(a)
                yon = a + rng.normal(0, 0.8)
                b = bo * rng.uniform(0.7, 1.15)
                x, y = x - np.cos(yon) * b * 0.5, y - np.sin(yon) * b * 0.5
                x, y = np.clip(x, 0.14, 0.86), np.clip(y, 0.14, 0.86)
                yaprak(d, x * S, y * S, b * S, b * S * eo, yon, int(np.clip(95 + 120 * i / n + rng.normal(0, 14), 60, 245)), int(rng.integers(0, 256)))
        elif ad == "servi":
            for i in range(420):
                x = 0.5 + rng.normal(0, 0.15)
                y = rng.uniform(0.10, 0.92)
                x = np.clip(x, 0.12, 0.88)
                yon = -np.pi / 2 + (x - 0.5) * 1.6 + rng.normal(0, 0.25)
                yaprak(d, x * S, y * S, 0.085 * S, 0.026 * S, yon, int(np.clip(85 + 120 * i / 420 + rng.normal(0, 16), 60, 240)), int(rng.integers(0, 256)))
        else:
            # palmiye dalı: soldan (sap) sağa (uç) uzanır
            for i in range(46):
                u = 0.06 + 0.90 * i / 46
                b = 0.40 * np.sin(np.pi * min(1, 0.18 + u * 0.86))**0.8
                for yon in (-1, 1):
                    yaprak(d, u * S, 0.5 * S, b * S, 0.026 * S, yon * (1.15 - 0.55 * u) + rng.normal(0, 0.04), int(130 + 70 * u + rng.normal(0, 16)), int(rng.integers(0, 200)))
            d.line([(0.01 * S, 0.5 * S), (0.97 * S, 0.5 * S)], fill=(205, 60, 0, 255), width=int(0.014 * S))
        # saydam yerlerin rengi komşu yapraklardan yayılır; uzaktan bakınca kenarda açık leke oluşmaz
        q = np.asarray(im, float).reshape(B, K, B, K, 4)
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
    return ((cx + 0.02 + 0.96 * u) / 2, (cy + 0.02 + 0.96 * v) / 2)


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


def genis_agac(tohum, boy, tac, topak, kart_boy, hucre="genis", govde=0.17, dal=5):
    """Geniş yapraklı ağaç (çınar, ıhlamur, zeytin). boy: tacın ortasının yüksekliği."""
    rng = np.random.default_rng(tohum)
    g, y = Parca(), Parca()
    egim = rng.normal(0, 0.12, 2)
    ust = np.array([egim[0], boy * 0.62, egim[1]])
    boru(g, [(0, -0.1, 0), (egim[0] * 0.2, boy * 0.22, egim[1] * 0.1), tuple(ust)], [govde * 1.45, govde, govde * 0.72])
    merkez = np.array([egim[0], boy, egim[1]])
    toplar = []
    for k in range(topak):
        a = k / topak * 2 * np.pi + rng.normal(0, 0.25)
        r = tac * rng.uniform(0.42, 0.62)
        toplar.append((merkez + [np.cos(a) * r, rng.uniform(-0.28, 0.22) * tac, np.sin(a) * r], tac * rng.uniform(0.50, 0.64)))
    toplar.append((merkez + [0, tac * 0.42, 0], tac * 0.62))
    toplar.append((merkez, tac * 0.66))
    for q, r in toplar[:dal]:
        boru(g, [tuple(ust - [0, 0.25, 0]), tuple((ust + q) / 2 + [0, 0.05, 0]), tuple(q)], [govde * 0.62, govde * 0.42, govde * 0.16], 6, 0.4)
    cekirdek(y, merkez, np.array([0.70, 0.50, 0.70]) * tac, 0.5)
    for q, r in toplar:
        n = int(19 + r * 6)
        for k in range(n):
            e = altin(n, k)
            if e[1] < -0.72:
                continue
            yer = q + e * r * rng.uniform(0.82, 1.02)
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
    for k in range(120):
        t = (k + 0.5) / 120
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
    n = 20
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


def cali(tohum, yari):
    rng = np.random.default_rng(tohum)
    g, y = Parca(), Parca()
    boru(g, [(0, -0.05, 0), (0, yari * 0.4, 0)], [0.04, 0.02], 5)
    cekirdek(y, np.array([0, yari * 0.42, 0]), np.array([0.85, 0.52, 0.85]) * yari, 0.3)
    for k in range(26):
        e = altin(40, k)
        yer = np.array([e[0] * yari * 0.85, max(0.12, yari * 0.45 + e[1] * yari * 0.55), e[2] * yari * 0.85])
        kart(y, yer, e + rng.normal(0, 0.35, 3) + [0, 0.3, 0], birim(rng.normal(0, 1, 3)), yari * 0.95, yari * 0.95, "ince", e + [0, 0.35, 0],
             np.clip(0.55 + 0.45 * e[1] + 0.1, 0.35, 1), rng.random(), 0.4)
    return g, y


if __name__ == "__main__":
    CIKTI.mkdir(parents=True, exist_ok=True)
    yaprak_dokusu()
    for ad, (g, y) in {
        "cinar_a": genis_agac(3, 3.55, 1.85, 6, 1.18),
        "cinar_b": genis_agac(8, 4.10, 2.15, 7, 1.28, govde=0.20),
        "zeytin": genis_agac(21, 2.35, 1.35, 5, 0.88, "ince", 0.15, 4),
        "servi": servi(5, 7.2),
        "palmiye": palmiye(9, 5.4),
        "cali": cali(4, 0.75),
    }.items():
        n = glb.yaz(CIKTI / f"{ad}.glb", {"agac": [g.ver("govde"), y.ver("yaprak")]}, [("agac", "agac", (0, 0, 0), False)])
        print(ad, n, "üçgen")
