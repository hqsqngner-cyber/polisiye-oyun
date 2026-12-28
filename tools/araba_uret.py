#!/usr/bin/env python3
"""Oyundaki arabaları üretir: assets/araba/<ad>.glb ve doku dosyaları.

Arabalar Türkiye yollarında çok görülen modellerin biçimini andırır; marka adı, logo ve model yazısı
bilerek yoktur, plakalar uydurmadır (82 il kodu Türkiye'de kullanılmaz).
Dışarıdan model ya da fotoğraf kullanılmaz, her şey aşağıdaki ölçülerden hesaplanır.

Kullanım:  python3 tools/araba_uret.py [--taslak] [ad ...]        (gereken: numpy, pillow)

Eksenler (metre): x önden arkaya, y yukarı, z yana. Dosyaya yazarken oyunun yönüne çevrilir (ön +z).
Gövde iki yamadan oluşur: "duvar" (ön yüz, yan, arka yüz) ve "üst" (kaput, camlar, tavan, bagaj).
Dokunun her pikseli gövdedeki gerçek yerine göre boyanır; far, cam ve kapı çizgisi bu yüzden dikişsizdir.
"""
import json
import sys
from multiprocessing import Pool
from pathlib import Path

import numpy as np
from PIL import Image

sys.path.insert(0, str(Path(__file__).resolve().parent))
import glb  # noqa: E402
from araba_olculeri import ARABALAR  # noqa: E402

KOK = Path(__file__).resolve().parent.parent
CIKTI = KOK / "assets" / "araba"
GEN, YUK = 2048, 1024
DUVAR_PX, UST_PX = (4, 396), (404, 756)     # dokudaki satır aralıkları
TEKER_PX = (8, 764, 248)                    # sol, üst, kenar
DUZ = {"siyah": 0, "lastik": 1, "boya": 2, "krom": 3, "koyu": 4}
DUVAR_Y = (0.08, 1.30)                      # duvar yamasının kapsadığı yükseklik (m)


# ---------- Matematik ----------

def egri(noktalar):
    """Verilen noktalardan geçen, taşma yapmayan yumuşak eğri (monoton kübik)."""
    p = np.array(noktalar, float)
    x, y = p[:, 0], p[:, 1]
    if len(x) == 1:
        return lambda q: np.full_like(np.asarray(q, float), y[0])
    h = np.diff(x)
    d = np.diff(y) / h
    m = np.zeros_like(y)
    m[0], m[-1] = d[0], d[-1]
    for i in range(1, len(y) - 1):
        if d[i - 1] * d[i] > 0:
            w1, w2 = 2 * h[i] + h[i - 1], h[i] + 2 * h[i - 1]
            m[i] = (w1 + w2) / (w1 / d[i - 1] + w2 / d[i])

    def f(q):
        q = np.clip(np.asarray(q, float), x[0], x[-1])
        i = np.clip(np.searchsorted(x, q) - 1, 0, len(x) - 2)
        t = (q - x[i]) / h[i]
        return ((2 * t**3 - 3 * t**2 + 1) * y[i] + (t**3 - 2 * t**2 + t) * h[i] * m[i]
                + (-2 * t**3 + 3 * t**2) * y[i + 1] + (t**3 - t**2) * h[i] * m[i + 1])
    return f


def yakinda(f):
    """Uzaklık yalnızca şeklin çevresinde hesaplanır; daha uzaktaki pikseller sabit bir değer alır."""
    def g(nokta, a, b, *ek):
        v = np.array(nokta, float)
        a, b = np.broadcast_arrays(a, b)
        pay = 0.12
        k = (a > v[:, 0].min() - pay) & (a < v[:, 0].max() + pay) & (b > v[:, 1].min() - pay) & (b < v[:, 1].max() + pay)
        d = np.full(a.shape, pay)
        if k.any():
            d[k] = f(v, a[k], b[k], *ek)
        return d
    return g


@yakinda
def cokgen(nokta, a, b, r=0.0):
    """(a, b) noktalarının çokgene işaretli uzaklığı (içi eksi); r köşeleri yuvarlar."""
    v = np.array(nokta, float)
    if r:
        c = v.mean(0)
        v = c + (v - c) * np.maximum(0.05, 1 - r * 1.3 / np.maximum(np.abs(v - c), 1e-3).max(1, keepdims=True))
    d = np.full(np.shape(a), 1e9)
    ic = np.zeros(np.shape(a), bool)
    n = len(v)
    for i in range(n):
        p, q = v[i], v[(i + 1) % n]
        e = q - p
        wa, wb = a - p[0], b - p[1]
        t = np.clip((wa * e[0] + wb * e[1]) / max(e @ e, 1e-9), 0, 1)
        d = np.minimum(d, (wa - e[0] * t)**2 + (wb - e[1] * t)**2)
        if p[1] != q[1]:
            ic ^= ((p[1] > b) != (q[1] > b)) & (a < e[0] * (b - p[1]) / (q[1] - p[1]) + p[0])
    return np.where(ic, -np.sqrt(d), np.sqrt(d)) - r


@yakinda
def cizgi(nokta, a, b):
    """Açık çizgiye uzaklık."""
    v = np.array(nokta, float)
    d = np.full(np.shape(a), 1e9)
    for p, q in zip(v[:-1], v[1:]):
        e = q - p
        t = np.clip(((a - p[0]) * e[0] + (b - p[1]) * e[1]) / max(e @ e, 1e-9), 0, 1)
        d = np.minimum(d, np.hypot(a - p[0] - e[0] * t, b - p[1] - e[1] * t))
    return d


def kapla(sd, yumusak=0.004):
    return np.clip(0.5 - sd / yumusak, 0, 1)


def renk(h):
    h = h.lstrip("#")
    return np.array([int(h[i:i + 2], 16) for i in (0, 2, 4)], float) / 255


# ---------- Gövde ----------

class Govde:
    SATIR_DUVAR = np.array([0, .05, .16, .34, .52, .70, .85, .95, 1.0])
    # üst yamadaki satırlar: 0 omuz, 0.5 tavan kenarı, 1 orta çizgi
    SATIR_UST = np.array([0, .04, .13, .26, .38, .46, .50, .54, .62, .74, .87, 1.0])

    def __init__(s, p):
        s.p = p
        s.L, s.W = p["boy"], p["en"] / 2
        s.ust, s.bel, s.alt = egri(p["ust"]), egri(p["bel"]), egri(p["alt"])
        s.tac = egri(p["tac"])
        s.kenar_z = egri(p["kenar_z"])
        s.on_p, s.arka_p = egri(p["on_profil"]), egri(p["arka_profil"])
        s.bas = egri(p["yan_profil"])
        s.genis = egri(p["genislik"])
        s._plan()
        s._sutunlar()

    def _plan(s):
        """Gövdenin üstten görünen çevresi (yarısı): ön orta -> köşe -> yan -> arka orta."""
        t = np.linspace(0, np.pi / 2, 200)
        (df, nf), (dr, nr) = s.p["on_kose"], s.p["arka_kose"]
        zf, xf = np.sin(t)**(2 / nf), df * (1 - np.cos(t)**(2 / nf))
        zr, xr = np.cos(t)**(2 / nr), s.L - dr * (1 - np.sin(t)**(2 / nr))
        xs = np.linspace(df, s.L - dr, 240)[1:-1]
        x = np.concatenate([xf, xs, xr])
        z = np.concatenate([zf, np.ones_like(xs), zr]) * s.W * s.genis(x)
        ds = np.hypot(np.diff(x), np.diff(z))
        s.pl_s = np.concatenate([[0], np.cumsum(ds)])
        s.pl_x, s.pl_z = x, z
        s.S = s.pl_s[-1]
        tx, tz = np.gradient(x, s.pl_s), np.gradient(z, s.pl_s)
        k = np.ones(9) / 9
        s.pl_nx = np.convolve(np.pad(tz, 4, mode="edge"), k, "valid")   # öne bakma payı (+ ön, - arka)
        s.pl_nz = np.convolve(np.pad(tx, 4, mode="edge"), k, "valid")

    def _sutunlar(s):
        """Doku ve ağ sütunları; çamurluk kemerleri tam sütunlara denk gelir."""
        x2s = lambda q: np.interp(q, s.pl_x, s.pl_s)
        R = s.p["kemer"]
        s.yt = s.p["teker"]
        kolon = []  # (s, alt_y ya da None)
        kemer_x = []
        for cx in s.p["dingil"]:
            kemer_x.append((cx - R, cx + R))
            kolon += [(x2s(cx - R), None), (x2s(cx + R), None)]
            for f in np.linspace(np.pi, 0, 13):
                xx = cx + R * np.cos(f)
                kolon.append((x2s(xx) + (1e-5 if f > np.pi / 2 else -1e-5), s.yt + R * np.sin(f) * 0.97))
        ara = []
        for a, b, n in [(0, x2s(s.p["on_kose"][0]), 13), (x2s(s.p["on_kose"][0]), x2s(kemer_x[0][0]), 2),
                        (x2s(kemer_x[0][1]), x2s(kemer_x[1][0]), 11), (x2s(kemer_x[1][1]), x2s(s.L - s.p["arka_kose"][0]), 2),
                        (x2s(s.L - s.p["arka_kose"][0]), s.S, 13)]:
            if b > a:
                ara += list(np.linspace(a, b, n + 1))
        for q in ara:
            xx = np.interp(q, s.pl_s, s.pl_x)
            if not any(k0 - 0.02 < xx < k1 + 0.02 for k0, k1 in kemer_x):
                kolon.append((q, None))
        # kemer içinde kalan köşe sütunları
        kolon.sort(key=lambda k: k[0])
        s.ks = np.array([k[0] for k in kolon])
        kx = np.interp(s.ks, s.pl_s, s.pl_x)
        s.kalt = np.array([s.alt(x) if k[1] is None else max(k[1], float(s.alt(x))) for k, x in zip(kolon, kx)])
        s.kemer_mi = np.array([k[1] is not None for k in kolon])

    def plan(s, q):
        return (np.interp(q, s.pl_s, s.pl_x), np.interp(q, s.pl_s, s.pl_z),
                np.interp(q, s.pl_s, s.pl_nx), np.interp(q, s.pl_s, s.pl_nz))

    def duvar(s, q, y):
        """Duvardaki (çevre uzunluğu, yükseklik) noktasının yeri."""
        x, z, nx, nz = s.plan(q)
        on, arka = np.clip(nx, 0, 1), np.clip(-nx, 0, 1)
        X = x + on * s.on_p(y) - arka * s.arka_p(y)
        Z = z - np.clip(nz, 0, 1) * s.bas(y) * np.clip(z / (s.W * 0.6), 0, 1)
        # omuza doğru yuvarlanma
        ust = s.bel(x)
        k = np.clip((y - (ust - 0.07)) / 0.07, 0, 1)
        Z = Z - 0.028 * k**2 * np.clip(nz, 0, 1)
        X = X + (on - arka) * 0.035 * k**2
        # çamurluk kabartısı
        for cx in s.p["dingil"]:
            d = np.hypot(x - cx, np.maximum(y - s.yt, 0)) - s.p["kemer"]
            Z = Z + s.p["dudak"] * np.exp(-(np.maximum(d, 0) / 0.075)**2) * (np.abs(x - cx) < s.p["kemer"] + 0.3) * np.clip(nz, 0, 1)
        return X, np.broadcast_to(y, np.shape(X)), np.maximum(Z, 0)

    def ustyuz(s, q, t):
        """Üst yamadaki (çevre uzunluğu, satır oranı) noktasının yeri."""
        q, t = np.broadcast_arrays(np.asarray(q, float), np.asarray(t, float))
        px = s.plan(q)[0]
        X0, Y0, Z0 = s.duvar(q, s.bel(px))
        xx = X0
        yt = np.maximum(s.ust(xx), Y0 - 0.0)
        yk = yt - s.tac(xx)
        zk = np.minimum(s.kenar_z(xx), Z0 * 0.86)
        yk = np.maximum(yk, Y0 + (yt - Y0) * 0.35)
        # P0 omuz, P1 tavan kenarı, P2 orta
        a = np.clip(t / 0.5, 0, 1)
        b = np.clip((t - 0.5) / 0.5, 0, 1)
        boy = np.clip(yk - Y0, 0, 1)
        bomb = 0.10 * boy * 4 * a * (1 - a) * 0.5
        Zy = Z0 + (zk - Z0) * (0.10 * np.clip(a / 0.08, 0, 1) + 0.90 * a) + bomb
        Yy = Y0 + (yk - Y0) * a
        Zt = zk * (1 - b)
        Yt = yk + (yt - yk) * (1 - (1 - b)**2)
        ust = t > 0.5
        Z, Y = np.where(ust, Zt, Zy), np.where(ust, Yt, Yy)
        # tavan kenarını yuvarla (P1 çevresinde ikinci derece geçiş)
        r = 0.09
        ic = np.abs(t - 0.5) < r
        u = np.clip((t - (0.5 - r)) / (2 * r), 0, 1)
        aa, bb = (0.5 - r) / 0.5, r / 0.5
        A = (Z0 + (zk - Z0) * (0.10 + 0.90 * aa) + 0.05 * boy * 4 * aa * (1 - aa), Y0 + (yk - Y0) * aa)
        B = (zk * (1 - bb), yk + (yt - yk) * (1 - (1 - bb)**2))
        Zb = (1 - u)**2 * A[0] + 2 * u * (1 - u) * zk + u**2 * B[0]
        Yb = (1 - u)**2 * A[1] + 2 * u * (1 - u) * yk + u**2 * B[1]
        return xx, np.where(ic, Yb, Y), np.maximum(np.where(ic, Zb, Z), 0)


# ---------- Ağ ----------

class Ag:
    def __init__(s):
        s.v, s.n, s.uv, s.i = [], [], [], []
        s.say = 0

    def ekle(s, v, uv, idx, n=None):
        v = np.asarray(v, float).reshape(-1, 3)
        idx = np.asarray(idx, int).reshape(-1, 3)
        if n is None:
            n = np.zeros_like(v)
            a, b, c = v[idx[:, 0]], v[idx[:, 1]], v[idx[:, 2]]
            fn = np.cross(b - a, c - a)
            for k in range(3):
                np.add.at(n, idx[:, k], fn)
        n = np.asarray(n, float).reshape(-1, 3)
        n = n / np.maximum(np.linalg.norm(n, axis=1, keepdims=True), 1e-9)
        s.v.append(v)
        s.n.append(n)
        s.uv.append(np.asarray(uv, float).reshape(-1, 2))
        s.i.append(idx + s.say)
        s.say += len(v)

    def diziler(s):
        return np.concatenate(s.v), np.concatenate(s.n), np.concatenate(s.uv), np.concatenate(s.i)


def izgara_ucgen(nk, ns, ters=False):
    out = []
    for i in range(nk - 1):
        for j in range(ns - 1):
            a, b, c, d = i * ns + j, (i + 1) * ns + j, (i + 1) * ns + j + 1, i * ns + j + 1
            out += [[a, c, b], [a, d, c]] if not ters else [[a, b, c], [a, c, d]]
    return np.array(out)


def duz_uv(ad, n):
    k = DUZ[ad]
    return np.tile([(280 + k * 48 + 20) / GEN, (764 + 20) / YUK], (n, 1))


def ayna(v):
    return np.asarray(v) * [1, 1, -1]


def govde_agi(g):
    ag = Ag()
    nk, nd, nu = len(g.ks), len(g.SATIR_DUVAR), len(g.SATIR_UST)
    kx = g.plan(g.ks)[0]
    ust_y = g.bel(kx)
    Y = g.kalt[:, None] + (ust_y - g.kalt)[:, None] * g.SATIR_DUVAR[None]
    S = np.repeat(g.ks[:, None], nd, 1)
    D = np.stack(g.duvar(S, Y), -1)
    uvd = np.stack([(4 + S / g.S * (GEN - 8)) / GEN,
                    (DUVAR_PX[1] - (Y - DUVAR_Y[0]) / (DUVAR_Y[1] - DUVAR_Y[0]) * (DUVAR_PX[1] - DUVAR_PX[0])) / YUK], -1)
    S2 = np.repeat(g.ks[:, None], nu, 1)
    T = np.repeat(g.SATIR_UST[None], nk, 0)
    U = np.stack(g.ustyuz(S2, T), -1)
    uvu = np.stack([(4 + S2 / g.S * (GEN - 8)) / GEN, (UST_PX[1] - T * (UST_PX[1] - UST_PX[0])) / YUK], -1)
    # normaller iki yamada birlikte hesaplanır: omuzda dikiş görünmez
    P = np.concatenate([D, U[:, 1:]], 1)
    n = nd + nu - 1
    idx = izgara_ucgen(nk, n)
    v = P.reshape(-1, 3)
    N = np.zeros_like(v)
    a, b, c = v[idx[:, 0]], v[idx[:, 1]], v[idx[:, 2]]
    fn = np.cross(b - a, c - a)
    for k in range(3):
        np.add.at(N, idx[:, k], fn)
    N = N.reshape(nk, n, 3)
    # orta çizgide iki yarı birleşir: yana bakan pay sıfırlanır
    N[:, -1, 2] = 0
    N[0, :, 2] = 0
    N[-1, :, 2] = 0
    # ön ve arka orta sütunda üst yama tek noktaya iner; yönünü komşu sütundan alır
    for k, komsu in ((0, 1), (-1, -2)):
        N[k, nd:] = N[komsu, nd:] * [1, 1, 0]
    if N[nk // 2, 3, 2] < 0:
        N, idx = -N, idx[:, ::-1]
    bos = np.linalg.norm(N, axis=2) < 1e-9
    N[bos] = [0, 1, 0]
    ters_d, ters_u = izgara_ucgen(nk, nd), izgara_ucgen(nk, nu)
    if not np.array_equal(idx, izgara_ucgen(nk, n)):
        ters_d, ters_u = ters_d[:, ::-1], ters_u[:, ::-1]
    for ayn in (False, True):
        for Pp, Nn, uv, ii in ((D, N[:, :nd], uvd, ters_d), (U, N[:, nd - 1:], uvu, ters_u)):
            pv, pn = Pp.reshape(-1, 3), Nn.reshape(-1, 3)
            # sıfır alanlı üçgenleri at
            al = np.linalg.norm(np.cross(pv[ii[:, 1]] - pv[ii[:, 0]], pv[ii[:, 2]] - pv[ii[:, 0]]), axis=1) > 1e-7
            jj = ii[al]
            ag.ekle(ayna(pv) if ayn else pv, uv, jj[:, ::-1] if ayn else jj, ayna(pn) if ayn else pn)
    # taban ve çamurluk içi: alt kenardan ortaya koyu yüzey
    alt = D[:, 0]
    ic = alt * [1, 1, 0]
    tv = np.stack([alt, ic], 1)
    for ayn in (False, True):
        v2 = ayna(tv) if ayn else tv
        ag.ekle(v2, duz_uv("koyu", nk * 2), np.concatenate([izgara_ucgen(nk, 2), izgara_ucgen(nk, 2, True)]))
        w = np.stack([np.stack([alt[:, 0], np.full(nk, float(g.p["taban"])), np.full(nk, g.W * 0.52)], 1),
                      np.stack([alt[:, 0], alt[:, 1], np.full(nk, g.W * 0.52)], 1)], 1)
        ag.ekle(ayna(w) if ayn else w, duz_uv("koyu", nk * 2), np.concatenate([izgara_ucgen(nk, 2), izgara_ucgen(nk, 2, True)]))
    return ag


def kure(merkez, yari, n=10, m=7, us=0.8):
    """Köşeleri hafif dolgun elipsoit (ayna gövdesi)."""
    a, b = np.meshgrid(np.linspace(0, 2 * np.pi, n), np.linspace(-np.pi / 2, np.pi / 2, m), indexing="ij")
    f = lambda q: np.sign(q) * np.abs(q)**us
    v = np.stack([f(np.cos(b)) * f(np.cos(a)), f(np.sin(b)), f(np.cos(b)) * f(np.sin(a))], -1)
    nn = np.stack([np.cos(b) * np.cos(a), np.sin(b), np.cos(b) * np.sin(a)], -1) / np.array(yari)
    return v * yari + merkez, nn, izgara_ucgen(n, m, True)


def aynalar(ag, g):
    p = g.p
    x, y = p["ayna"]["yer"]
    z = float(np.interp(x, g.pl_x[200:438], g.pl_z[200:438]))
    for ayn in (False, True):
        for merkez, yari, ad in (((x, y, z + 0.075), (0.075, 0.068, 0.105), p["ayna"]["renk"]),
                                 ((x - 0.01, y - 0.045, z - 0.03), (0.04, 0.03, 0.09), "siyah")):
            v, n, i = kure(np.array(merkez), yari)
            v, n = v.reshape(-1, 3), n.reshape(-1, 3)
            if not ayn:
                ag.ekle(v, duz_uv(ad, len(v)), i[:, ::-1], n)
            else:
                ag.ekle(ayna(v), duz_uv(ad, len(v)), i, ayna(n))


def kutu(ag, merkez, boy, ad):
    c, h = np.array(merkez, float), np.array(boy, float) / 2
    for e in range(3):
        for i in (-1, 1):
            n = np.zeros(3)
            n[e] = i
            u, w = np.roll(np.eye(3)[e], 1), np.roll(np.eye(3)[e], 2)
            v = [c + h * (n + a * u + b * w) for a, b in ((-1, -1), (1, -1), (1, 1), (-1, 1))]
            idx = [[0, 1, 2], [0, 2, 3]] if i > 0 else [[0, 2, 1], [0, 3, 2]]
            ag.ekle(v, duz_uv(ad, 4), idx, np.tile(n, (4, 1)))


def teker_agi(p):
    """Tekerlek: dönme ekseni z, dış yüzü +z."""
    ag = Ag()
    R, w = p["teker"], 0.10
    n = 22
    a = np.linspace(0, 2 * np.pi, n + 1)
    prof = [(R * 0.93, w), (R * 0.985, w * 0.82), (R, w * 0.45), (R, -w * 0.45), (R * 0.985, -w * 0.82), (R * 0.90, -w), (0.01, -w)]
    v = np.array([[[r * np.cos(t), r * np.sin(t), z] for r, z in prof] for t in a])
    ag.ekle(v, duz_uv("lastik", v.size // 3), izgara_ucgen(n + 1, len(prof)))
    # dış yüz: yanak ve jant (dokusu düz izdüşüm)
    yuz = [(R * 0.93, w), (R * 0.72, w * 1.05), (R * 0.69, w * 0.80), (R * 0.30, w * 0.62), (0.0, w * 0.70)]
    v = np.array([[[r * np.cos(t), r * np.sin(t), z] for r, z in yuz] for t in a]).reshape(-1, 3)
    l, u, k = TEKER_PX
    uv = np.stack([(l + k / 2 + v[:, 0] / R * k / 2) / GEN, (u + k / 2 - v[:, 1] / R * k / 2) / YUK], 1)
    ag.ekle(v, uv, izgara_ucgen(n + 1, len(yuz), True))
    return ag


# ---------- Doku ----------

class Tuval:
    """Renk (boya payı ile), pürüz/metal/ışık ve yükseklik katmanları."""

    def __init__(s, sekil):
        s.r = np.ones(sekil + (3,)) * 0.5
        s.boya = np.ones(sekil)
        s.puruz = np.full(sekil, 0.27)
        s.metal = np.zeros(sekil)
        s.isik = np.zeros(sekil)
        s.h = np.zeros(sekil)

    def sur(s, m, c=None, boya=0.0, puruz=None, metal=None, isik=None, h=None):
        if c is not None:
            c = renk(c) if isinstance(c, str) else c
            s.r = s.r * (1 - m[..., None]) + c * m[..., None]
            s.boya = s.boya * (1 - m) + boya * m
        for ad, d in (("puruz", puruz), ("metal", metal), ("isik", isik)):
            if d is not None:
                k = getattr(s, ad)
                setattr(s, ad, k * (1 - m) + d * m)
        if h is not None:
            s.h = s.h + h * m


def cam(t, sd, ustalt, fitil=0.016):
    """Koyu, gökyüzünü yansıtan cam ve çevresindeki lastik fitil."""
    t.sur(kapla(sd - fitil), "#0B0C0E", puruz=0.6, metal=0, h=-0.004)
    ton = np.clip(ustalt, 0, 1)[..., None]
    t.sur(kapla(sd), renk("#0E1317") * (1 - ton) + renk("#2B363E") * ton, puruz=0.06, metal=0.55, h=-0.006)


def boya_govde(g, X, Y, Z, T, ust):
    """Verilen yüzey noktalarını boyar. ust: üst yama mı; T: üst yamadaki satır oranı."""
    p = g.p
    t = Tuval(X.shape)
    orta = X / g.L
    bosluk = lambda d: t.sur(kapla(d - 0.0035, 0.004), "#101113", puruz=0.8, h=-0.006)
    if not ust:
        yan = (Z > g.W * 0.72)
        # etek ve tampon altı siyah plastik
        t.sur(kapla(Y - egri(p["siyah_alt"])(X)), "#17181A", puruz=0.75)
        for k in p.get("yan_serit", []):
            sd = cokgen(k["nokta"], X, Y, 0.006)
            t.sur(kapla(sd) * yan, k["renk"], boya=k.get("boya", 0), puruz=k.get("puruz", 0.5), metal=k.get("metal", 0), h=k.get("h", 0.006))
        for d in p["kapi_cizgi"]:
            bosluk(np.where(yan, cizgi(d, X, Y), 9))
        for x, y in p["kapi_kolu"]:
            sd = cokgen([(x - 0.085, y - 0.012), (x + 0.085, y - 0.008), (x + 0.085, y + 0.018), (x - 0.085, y + 0.014)], X, Y, 0.008)
            t.sur(kapla(sd - 0.022, 0.03) * yan, h=-0.006)
            if p.get("kol_krom"):
                t.sur(kapla(sd) * yan, "#C9CDD0", puruz=0.18, metal=0.9, h=0.012)
            else:
                t.sur(kapla(sd) * yan, h=0.012)
        dx, dy = p["depo"]
        bosluk(np.where(yan, np.abs(cokgen([(dx - .075, dy - .075), (dx + .075, dy - .075), (dx + .075, dy + .075), (dx - .075, dy + .075)], X, Y, 0.03)), 9))
    else:
        yancam = T < 0.5
        kenar = g.ust(X) - g.tac(X)
        b = g.bel(X)
        oran = (Y - b) / np.maximum(kenar - b, 0.02)
        # yan camlar
        sinir = np.maximum(b + p["cam_alt"] - Y, Y - (kenar - p["cam_ust"]))
        sd = np.maximum(cokgen(p["yan_cam"], X, Y, 0.02), sinir)
        sd = np.where(yancam, sd, 9)
        t.sur(kapla(sd - 0.028), p.get("cam_cerceve", "#101113"), puruz=0.4, metal=p.get("cerceve_metal", 0), h=0.002)
        cam(t, sd, oran, 0.014)
        # koltuk başlıkları ve direksiyon hissi veren koyu gölgeler
        for kx in p["koltuk"]:
            s2 = cokgen([(kx - .02, .80), (kx + .16, .80), (kx + .20, 1.12), (kx + .17, 1.26), (kx + .08, 1.27), (kx + .06, 1.12)], X, Y, 0.03)
            t.sur(kapla(np.maximum(s2, sd + 0.02), 0.03) * 0.75, "#07090A", puruz=0.06, metal=0.4)
        for d in p["direk"]:
            m = kapla(np.where(yancam, cizgi(d["nokta"], X, Y) - d["yari"], 9))
            t.sur(m, d.get("renk", "#101113"), boya=d.get("boya", 0), puruz=0.35, metal=0, h=0.006)
        # ön ve arka cam
        for c in p["buyuk_cam"]:
            x0, x1 = c["x"]
            kz = np.minimum(g.kenar_z(X), 9)
            egim = c.get("kavis", 0.10) * (Z / 0.65)**2
            xs = X - egim * c.get("yon", 1)
            sd = np.maximum(np.maximum(x0 - xs, xs - x1), Z - (kz - c.get("yan", 0.05)))
            sd = np.where(T > 0.44, sd, 9)
            ton = np.clip((xs - x0) / (x1 - x0), 0, 1)
            cam(t, sd, ton if c.get("yon", 1) > 0 else 1 - ton, 0.02)
        # kaput ile cam arasındaki koyu ızgara
        c0 = p["buyuk_cam"][0]["x"][0]
        xs = X - 0.10 * (Z / 0.65)**2
        t.sur(kapla(np.where(T > 0.40, np.maximum(np.abs(xs - (c0 - 0.045)) - 0.028, Z - g.kenar_z(X) - 0.02), 9)), "#141517", puruz=0.8)
        for d in p["ust_cizgi"]:
            bosluk(cizgi(d, X, Z))
        for d in p.get("ust_yan_cizgi", []):
            bosluk(np.where(yancam, cizgi(d, X, Y), 9))
    # boya lekesi: sıçramış daireler ve aşağı akan izler
    if "leke" in p:
        sd = np.full(X.shape, 9.0)
        for cx, cy, r in p["leke"]:
            aci = np.arctan2(Y - cy, X - cx)
            sd = np.minimum(sd, np.hypot(X - cx, Y - cy) - r * (1 + 0.10 * np.sin(aci * 5 + cx * 9) + 0.06 * np.sin(aci * 9 + cy * 17)))
        for cx, y0, y1, r in p["leke_akma"]:
            sd = np.minimum(sd, np.where(Y > y1, np.abs(X - cx) - r, np.hypot(X - cx, Y - y1) - r) + 9 * (Y > y0))
        yanda = (Z > g.W * 0.6) if not ust else (T < 0.5)
        t.sur(kapla(np.where(yanda, sd, 9), 0.006), p["leke_renk"], puruz=0.45, metal=0, h=0.003)
    # iki yamada ortak: ön ve arka yüz ayrıntıları
    on, arka = X < g.L * 0.35, X > g.L * 0.62
    for k in p["yuz"]:
        yer = on if k["yer"] == "on" else arka
        sd = np.where(yer, cokgen(k["nokta"], Z, Y, k.get("r", 0.015)), 9)
        if "yan" in k:
            sd = np.maximum(sd, cokgen(k["yan"], X, Y, 0.015))
        if ust and not k.get("tasar"):
            continue
        tur = k["tur"]
        if tur == "izgara":
            if "cerceve" in k:
                t.sur(kapla(sd - 0.016), k["cerceve"], puruz=0.15, metal=0.9, h=0.006)
            t.sur(kapla(sd), "#0C0D0F", puruz=0.7, metal=0, h=-0.012)
            aralik = k.get("aralik", 0.045)
            cz = kapla((np.abs(((Y - k["nokta"][0][1]) / aralik) % 1 - 0.5) * aralik) - k.get("kalin", 0.007))
            t.sur(cz * kapla(sd + 0.008), k.get("cubuk", "#4A4D50"), puruz=0.3, metal=k.get("cubuk_metal", 0.7), h=0.006)
        elif tur == "far":
            bosluk(np.abs(sd - 0.004))
            t.sur(kapla(sd), "#6F777C", puruz=0.12, metal=0.55, h=-0.002)
            derin = np.clip(-sd / 0.05, 0, 1)
            t.sur(kapla(sd) * derin * 0.75, "#C9D2D6", puruz=0.10, metal=0.5)
            for i, (cz, cy, r) in enumerate(k["mercek"]):
                d = np.hypot((Z - cz) * k.get("ezme", 1.0), Y - cy)
                m = kapla(np.maximum(d - r, sd + 0.004))
                t.sur(m, "#3A4146", puruz=0.12, metal=0.8, h=-0.004)
                m = kapla(np.maximum(d - r * 0.84, sd + 0.004))
                t.sur(m, "#F2F5F4", puruz=0.08, metal=0.25, isik=1.0 if i == 0 else 0.55, h=0.003)
                t.sur(kapla(np.maximum(np.abs(d - r * 0.45) - 0.004, sd)) * 0.5, "#9AA5AA")
            if "sinyal" in k:
                t.sur(kapla(np.maximum(cokgen(k["sinyal"], Z, Y, 0.01), sd + 0.006)), "#E08A2C", puruz=0.15, metal=0.2)
            if "gunduz" in k:
                d = cizgi(k["gunduz"], Z, Y) - 0.011
                t.sur(kapla(np.where(yer, d, 9)), "#F4F8FA", puruz=0.1, metal=0.1, isik=0.9)
        elif tur == "stop":
            bosluk(np.abs(sd - 0.004))
            t.sur(kapla(sd), "#6E0E12", puruz=0.12, metal=0.25, isik=0.35, h=0.003)
            t.sur(kapla(sd) * np.clip(-sd / 0.06, 0, 1), "#B0161C", isik=0.55)
            for cz, cy, r, c in k.get("mercek", []):
                m = kapla(np.maximum(np.hypot(Z - cz, Y - cy) - r, sd + 0.006))
                t.sur(m, c, puruz=0.12, metal=0.2, isik=1.0 if c == "#E0242A" else 0.0, h=0.002)
            if "serit" in k:
                t.sur(kapla(np.maximum(cokgen(k["serit"], Z, Y, 0.006), sd + 0.004)), k.get("serit_renk", "#E9E4DE"), puruz=0.15, isik=k.get("serit_isik", 0.0))
        elif tur == "plaka":
            t.sur(kapla(sd - 0.02, 0.02), h=-0.010)
        elif tur == "cizgi":
            bosluk(np.where(yer, cizgi(k["nokta"], Z, Y), 9) if "yan" not in k else np.where(yer, np.maximum(cizgi(k["nokta"], Z, Y), cokgen(k["yan"], X, Y)), 9))
        else:  # düz parça
            t.sur(kapla(sd), k["renk"], boya=k.get("boya", 0), puruz=k.get("puruz", 0.6), metal=k.get("metal", 0), h=k.get("h", 0.0), isik=k.get("isik", 0))
    for k in p.get("tampon_cizgi", []):
        yer = on if k["yer"] == "on" else arka
        if not ust:
            bosluk(np.where(yer, cizgi(k["nokta"], X, Y), 9))
    # dip kiri ve hafif ton oyunu: düz boya oyuncak gibi durmasın
    kir = np.clip((0.42 - Y) / 0.30, 0, 1) * 0.22
    t.r = t.r * (1 - kir[..., None]) + renk("#5B5347") * kir[..., None]
    t.boya = t.boya * (1 - kir)
    t.puruz = np.clip(t.puruz + kir * 0.6, 0.03, 1)
    return t


def jant(p, k):
    """Tekerleğin dış yüzü: lastik yanağı ve kollu jant."""
    a = (np.arange(k) + 0.5) / k * 2 - 1
    xx, yy = np.meshgrid(a, -a)
    r, f = np.hypot(xx, yy), np.arctan2(yy, xx)
    t = Tuval((k, k))
    y = 0.012
    t.sur(np.ones((k, k)), "#17181A", puruz=0.9)
    t.sur(kapla(np.abs(r - 0.86) - 0.012, y) * 0.5, "#2A2B2D", h=0.002)
    ic = kapla(r - 0.705, y)
    t.sur(ic, "#141516", puruz=0.8, h=-0.01)
    t.sur(kapla(r - 0.40, y) * 0.6, "#3B3D40", puruz=0.5, metal=0.6)  # disk
    n, kal = p["jant"]["kol"], p["jant"]["kalin"]
    ac = np.abs((f / (2 * np.pi) * n) % 1 - 0.5) * 2 * np.pi / n
    kol = np.sin(np.minimum(ac, np.pi / 2)) * r - kal * (1.25 - 0.35 * r)
    if p["jant"].get("cift"):
        kol = np.maximum(kol, 0.018 * (r > 0.3) - np.sin(np.minimum(ac, 1.5)) * r)
    m = np.maximum(kapla(kol, y) * (r < 0.68), np.maximum(kapla(np.abs(r - 0.672) - 0.032, y), kapla(r - 0.17, y)))
    t.sur(m, p["jant"].get("renk", "#B9BEC2"), puruz=0.28, metal=0.65, h=0.02)
    t.sur(kapla(r - 0.095, y), "#2B2D30", puruz=0.4, metal=0.3)
    for i in range(n if n < 6 else 5):
        b = 2 * np.pi * (i + 0.5) / (n if n < 6 else 5)
        t.sur(kapla(np.hypot(xx - 0.125 * np.cos(b), yy - 0.125 * np.sin(b)) - 0.016, y), "#4A4D50", metal=0.5)
    return t


def doku(g, kat=2):
    """Bütün katmanları tek dokuda toplar, kat kadar yüksek çözünürlükte hesaplayıp küçültür."""
    A = np.zeros((YUK, GEN, 4))
    A[..., 3] = 1
    O = np.zeros((YUK, GEN, 3))
    N = np.zeros((YUK, GEN, 3))
    N[...] = [0.5, 0.5, 1]

    def koy(t, y0, x0, olcek_x, olcek_y):
        h, w = t.boya.shape
        k = lambda q: q.reshape(h // kat, kat, w // kat, kat, *q.shape[2:]).mean((1, 3))
        sl = np.s_[y0:y0 + h // kat, x0:x0 + w // kat]
        A[sl] = np.concatenate([k(t.r), k(t.boya)[..., None]], -1)
        O[sl] = np.stack([k(t.puruz), k(t.metal), k(t.isik)], -1)
        H = k(t.h)
        gy, gx = np.gradient(H)
        nx, ny = -gx / olcek_x, gy / olcek_y
        n = np.stack([nx, ny, np.ones_like(nx)], -1)
        n[..., :2] = np.clip(n[..., :2], -1.6, 1.6)
        N[sl] = n / np.linalg.norm(n, axis=-1, keepdims=True) * 0.5 + 0.5

    w = GEN
    sq = np.clip(((np.arange(w * kat) + 0.5) / kat - 4) / (GEN - 8), 0, 1) * g.S
    # duvar
    hd = DUVAR_PX[1] - DUVAR_PX[0]
    y = DUVAR_Y[1] - (np.arange(hd * kat) + 0.5) / (hd * kat) * (DUVAR_Y[1] - DUVAR_Y[0])
    Sg, Yg = np.meshgrid(sq, y)
    ust_y = g.bel(g.plan(Sg)[0])
    X, Yy, Z = g.duvar(Sg, np.minimum(Yg, ust_y))
    koy(boya_govde(g, X, Yy, Z, None, False), DUVAR_PX[0], 0, g.S / GEN, (DUVAR_Y[1] - DUVAR_Y[0]) / hd)
    # üst
    hu = UST_PX[1] - UST_PX[0]
    T = 1 - (np.arange(hu * kat) + 0.5) / (hu * kat)
    Sg, Tg = np.meshgrid(sq, T)
    X, Yy, Z = g.ustyuz(Sg, Tg)
    koy(boya_govde(g, X, Yy, Z, Tg, True), UST_PX[0], 0, g.S / GEN, 1.25 / hu)
    # yama aralarındaki boşluk: mip taşması olmasın diye kenar satırları uzatılır
    for M in (A, O, N):
        M[0:4], M[396:400], M[400:404], M[756:760] = M[4], M[395], M[404], M[755]
    l, u, k = TEKER_PX
    koy(jant(g.p, k * kat), u, l, 0.6 / k, 0.6 / k)
    for ad, c, puruz, metal, boya in (("siyah", "#1A1B1D", 0.5, 0, 0), ("lastik", "#161719", 0.92, 0, 0), ("boya", "#808080", 0.27, 0, 1),
                                      ("krom", "#CDD1D4", 0.12, 0.95, 0), ("koyu", "#08090A", 1, 0, 0)):
        x0 = 280 + DUZ[ad] * 48
        A[764:804, x0:x0 + 40] = [*renk(c), boya]
        O[764:804, x0:x0 + 40] = [puruz, metal, 0]
    b = lambda q: Image.fromarray((np.clip(q, 0, 1) * 255 + 0.5).astype(np.uint8))
    return b(A), b(O), b(N)


def glb_yaz(yol, govde, teker, konumlar):
    """Gövde ve dört tekerlek; oyunun yönüne çevrilir (ön +z)."""
    cevir = lambda q: np.stack([q[:, 2], q[:, 1], -q[:, 0]], 1)
    aglar = {}
    for ad, ag in (("govde", govde), ("teker", teker)):
        v, n, uv, i = ag.diziler()
        aglar[ad] = [("araba", cevir(v), cevir(n), uv, i, None)]
    return glb.yaz(yol, aglar, [("govde", "govde", (0, 0, 0), False)] + [(ad, "teker", (z, y, -x), ters) for ad, (x, y, z), ters in konumlar])


def uret(ad, kat=2):
    p = ARABALAR[ad]
    g = Govde(p)
    ag = govde_agi(g)
    aynalar(ag, g)
    for m, b, c in p.get("kutu", []):
        kutu(ag, m, b, c)
    # gövdenin ortası dingillerin ortasında, z=0 oyunda aracın merkezi
    ox = sum(p["dingil"]) / 2
    for i, v in enumerate(ag.v):
        ag.v[i] = v - [ox, 0, 0]
    tk = teker_agi(p)
    parca = []
    iz = g.W - 0.105
    for i, cx in enumerate(p["dingil"]):
        for yon, ek in ((1, "sol"), (-1, "sag")):
            parca.append(("teker_%s_%s" % (("on", "arka")[i], ek), (cx - ox, p["teker"], iz * yon), yon < 0))
    CIKTI.mkdir(parents=True, exist_ok=True)
    n = glb_yaz(CIKTI / f"{ad}.glb", ag, tk, parca)
    for im, ek in zip(doku(g, kat), ("renk", "ozellik", "normal")):
        if p.get("kucuk", True):
            # kanallar ayrı küçültülür; yoksa saydamlık (boya payı) rengi karartır
            im = Image.merge(im.mode, [k.resize((GEN // 2, YUK // 2), Image.BOX) for k in im.split()])
        im.save(CIKTI / f"{ad}_{ek}.png")
    # plakaların ve üst lambanın yeri oyuna bilgi olarak yazılır
    on_z = [k for k in p["yuz"] if k["tur"] == "plaka"]
    bilgi = {"boy": p["boy"], "en": p["en"], "yukseklik": float(max(q[1] for q in p["ust"]))}
    for k in on_z:
        y = float(np.mean([q[1] for q in k["nokta"]]))
        X, _, _ = g.duvar(np.array([0.0 if k["yer"] == "on" else g.S]), np.array([y]))
        bilgi["plaka_" + k["yer"]] = [round(y, 3), round(float(ox - X[0]), 3)]
    tx = p["lamba_x"]
    bilgi["lamba"] = [round(float(g.ust(tx)), 3), round(ox - tx, 3)]
    bilgi["far"] = [round(float(p["far_yer"][1]), 3), round(float(ox - p["far_yer"][0]), 3), p["far_yer"][2]]
    print(f"{ad}: {n} üçgen")
    return bilgi


def _is(a):
    return a[0], uret(*a)


if __name__ == "__main__":
    taslak = "--taslak" in sys.argv  # hızlı deneme: kenar yumuşatmasız doku
    adlar = [a for a in sys.argv[1:] if not a.startswith("--")] or list(ARABALAR)
    yol = CIKTI / "arabalar.json"
    tum = json.loads(yol.read_text()) if yol.exists() else {}
    with Pool(4) as havuz:
        tum.update(havuz.map(_is, [(ad, 1 if taslak else 2) for ad in adlar]))
    yol.write_text(json.dumps(tum, indent=1, ensure_ascii=False, sort_keys=True) + "\n")
