#!/usr/bin/env python3
"""Oyundaki gerçekçi kişileri üretir: MakeHuman verisinden (CC0) beden, yüz, saç, kıyafet; tek glb + doku.

Kaynak veri depoda tutulmaz; npm'deki `ara3d-data` paketinden (CC0) okunur:
    npm pack ara3d-data@1.4.0 && tar -xzf ara3d-data-1.4.0.tgz -C KLASOR
    python3 tools/kisi_uret.py KLASOR/package/assets [kisi ...]

Her kişi için assets/kisi/<ad>.glb (iki yüzey: "opak" ve "sac"), <ad>_renk.webp, <ad>_normal.webp ve
<ad>_sac.webp yazılır. İskelet bütün kişilerde aynıdır (bkz. KEMIKLER); hareketler tools/hareket_uret.py
ile bir kez üretilir ve hepsinde kullanılır. Kişilerin tarifi tools/kisi_tarifleri.py içindedir.
"""
import gzip
import json
import os
import struct
import sys

import numpy as np
from PIL import Image, ImageFilter

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from kisi_tarifleri import KISILER  # noqa: E402

CIKTI = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "assets", "kisi")
TURLER = {"Uint32Array": "<u4", "Float32Array": "<f4", "Uint8Array": "u1"}
KAYNAK = ""


# ---------- MakeHuman verisi ----------

def paket(yol):
    """gzip içinde: "MHP1", başlık boyu, JSON başlık, ardından diziler."""
    b = gzip.open(os.path.join(KAYNAK, yol)).read()
    n = struct.unpack("<I", b[4:8])[0]
    h = json.loads(b[8:8 + n])
    return h["meta"], {x["name"]: x for x in h["arrays"]}, b, 8 + n


def dizi(p, ad):
    _, a, b, o = p
    x = a[ad]
    tur = TURLER.get(x["type"], {"Uint16Array": "<u2", "Int16Array": "<i2", "Int8Array": "i1"}.get(x["type"]))
    return np.frombuffer(b, tur, x["length"], o + x["offset"])


class Hedefler:
    """Biçim hedefleri: her biri birkaç bin noktanın kaymasıdır."""

    def __init__(self):
        p = paket("targets.pack")
        self.ad = p[0]["targets"]
        self.d = {k: dizi(p, k) for k in ("idx", "xlo", "xhi", "ylo", "yhi", "zlo", "zhi")}

    def ekle(self, P, ad, agirlik):
        if abs(agirlik) < 1e-4:
            return
        bas, n, olcek = self.ad[ad]
        s = slice(bas, bas + n)
        i = np.cumsum(self.d["idx"][s].astype(np.int64))
        for k, e in enumerate("xyz"):  # değerler öncekinin farkı olarak, iki baytı ayrı dizide tutulur
            v = self.d[e + "lo"][s].astype(np.int64) | (self.d[e + "hi"][s].astype(np.int64) << 8)
            v = np.cumsum(v).astype(np.uint16).astype(np.int16)
            P[i, k] += v * olcek * agirlik


# ---------- İskelet ----------

# ad: (ebeveyn, bağlandığı MakeHuman kemikleri, başı hangi MakeHuman kemiğinin başı, ucu hangisinin ucu)
KEMIKLER = {
    "Kalca": (None, ["root", "pelvis.L", "pelvis.R", "spine05"], None, None),
    "Bel": ("Kalca", ["spine04", "spine03"], "spine04", "spine03"),
    "Govde": ("Bel", ["spine02"], "spine02", "spine02"),
    "Gogus": ("Govde", ["spine01"], "spine01", "spine01"),
    "Boyun": ("Gogus", ["neck01", "neck02", "neck03"], "neck01", "neck03"),
    "Kafa": ("Boyun", ["head"], "head", "head"),
    "Cene": ("Kafa", ["jaw"], "jaw", "jaw"),
    "GozL": ("Kafa", ["eye.L"], "eye.L", "eye.L"),
    "GozR": ("Kafa", ["eye.R"], "eye.R", "eye.R"),
    "KapakL": ("Kafa", ["orbicularis03.L"], "eye.L", "eye.L"),
    "KapakR": ("Kafa", ["orbicularis03.R"], "eye.R", "eye.R"),
}
for t, k in (("L", "L"), ("R", "R")):
    KEMIKLER.update({
        "Omuz" + t: ("Gogus", ["clavicle." + k, "shoulder01." + k], "clavicle." + k, "shoulder01." + k),
        "Kol" + t: ("Omuz" + t, ["upperarm01." + k, "upperarm02." + k], "upperarm01." + k, "upperarm02." + k),
        "OnKol" + t: ("Kol" + t, ["lowerarm01." + k, "lowerarm02." + k], "lowerarm01." + k, "lowerarm02." + k),
        "El" + t: ("OnKol" + t, ["wrist." + k], "wrist." + k, "wrist." + k),
        "Uyluk" + t: ("Kalca", ["upperleg01." + k, "upperleg02." + k], "upperleg01." + k, "upperleg02." + k),
        "Baldir" + t: ("Uyluk" + t, ["lowerleg01." + k, "lowerleg02." + k], "lowerleg01." + k, "lowerleg02." + k),
        "Ayak" + t: ("Baldir" + t, ["foot." + k], "foot." + k, "foot." + k),
    })
KEMIK_SIRA = list(KEMIKLER)


class Taban:
    def __init__(self):
        p = paket("base.pack")
        m = p[0]
        self.P = dizi(p, "positions").reshape(-1, 3).astype(np.float64)
        self.yuz = dizi(p, "faceVerts").reshape(-1, 4).astype(np.int64)
        self.yuz_uv = dizi(p, "faceUVs").reshape(-1, 4).astype(np.int64)
        self.uv = dizi(p, "uvs").reshape(-1, 2).astype(np.float64)
        self.eklem = m["joints"]
        self.kemik = {b["name"]: b for b in m["bones"]}
        ust = {b["name"]: b["parent"] for b in m["bones"]}
        bagli = {}
        for ad, (_, ms, _, _) in KEMIKLER.items():
            for x in ms:
                bagli[x] = KEMIK_SIRA.index(ad)
        # eşlenmeyen kemikler (parmak, yüz kasları) en yakın eşlenen üst kemiğe sayılır
        esle, self.mh_ad = [], [b["name"] for b in m["bones"]]
        for b in self.mh_ad:
            u = b
            while u and u not in bagli:
                u = ust[u]
            esle.append(bagli.get(u, 0))
        esle = np.array(esle)
        off = dizi(p, "wOff").astype(np.int64)
        self.nokta = np.repeat(np.arange(len(off) - 1), np.diff(off))
        self.wb = dizi(p, "wBone").astype(np.int64)
        self.wv = dizi(p, "wVal").astype(np.float64)
        W = np.zeros((len(self.P), len(KEMIK_SIRA)))
        np.add.at(W, (self.nokta, esle[self.wb]), self.wv)
        self.W = W / np.maximum(W.sum(1, keepdims=True), 1e-9)

    def bas(self, P, ad):
        return P[self.eklem[self.kemik[ad]["head"]]].mean(0)

    def uc(self, P, ad):
        return P[self.eklem[self.kemik[ad]["tail"]]].mean(0)


def don(eksen, aci):
    e = np.asarray(eksen, float)
    e = e / np.linalg.norm(e)
    K = np.array([[0, -e[2], e[1]], [e[2], 0, -e[0]], [-e[1], e[0], 0]])
    return np.eye(3) + np.sin(aci) * K + (1 - np.cos(aci)) * K @ K


def parmaklari_gevset(T, P, derece=16.0):
    """Dümdüz açık parmaklar oyuncak bebek gibi durur: her boğum biraz kapanır."""
    P = P.copy()
    for s, isaret in (("L", 1), ("R", -1)):
        el = T.bas(P, "wrist." + s)
        orta = T.bas(P, "finger3-1." + s)
        kenar = T.bas(P, "finger2-1." + s) - T.bas(P, "finger5-1." + s)
        avuc = np.cross(orta - el, kenar) * isaret
        avuc /= np.linalg.norm(avuc)
        for f in range(1, 6):
            G = np.eye(4)
            Pn = P.copy()
            for b in (1, 2, 3):
                ad = f"finger{f}-{b}.{s}"
                h, t = T.bas(P, ad), T.uc(P, ad)
                yon = (t - h) / np.linalg.norm(t - h)
                eks = np.cross(yon, avuc)
                a = np.radians(derece * (0.55 if f == 1 else 1.0) * (0.75 if b == 1 else 1.15) * (1 + 0.10 * (f - 2)))
                R = don(eks, a if np.dot(np.cross(eks, yon), avuc) > 0 else -a)
                M = np.eye(4)
                M[:3, :3] = R
                M[:3, 3] = h - R @ h
                G = G @ M
                sec = T.wb == T.mh_ad.index(ad)
                n, w = T.nokta[sec], T.wv[sec]
                yeni = P[n] @ G[:3, :3].T + G[:3, 3]
                Pn[n] += (yeni - P[n]) * w[:, None]
            P = Pn
    return P


# ---------- Beden ve parçalar ----------

def bicim(T, H, k):
    """MakeHuman'ın ana sürgüleri: cinsiyet, yaş, kas, kilo, boy, oran; üstüne yüz ayrıntıları."""
    P = T.P.copy()
    yas = k["yas"]
    a = (yas - 1) / 48.0 if yas <= 25 else (yas - 25) / 130.0 + 0.5
    yasli = max(0.0, a * 2 - 1)
    yaslar = {"young": 1 - yasli, "old": yasli}
    if yas < 25:
        cocuk = min(1.0, max(0.0, (0.5 - a) * 3.2))
        yaslar = {"young": 1 - cocuk, "child": cocuk}
    c = k["cins"]

    def uclu(v, ek):
        return {"max" + ek: max(0, v * 2 - 1), "min" + ek: max(0, 1 - v * 2), "average" + ek: 1 - abs(v * 2 - 1)}
    kas, kilo = uclu(k.get("kas", 0.5), "muscle"), uclu(k.get("kilo", 0.5), "weight")
    boy, oran = 0.5 + (k.get("boy", 0.5) - 0.5) * 0.45, k.get("oran", 0.65)
    irk = k.get("irk", {"caucasian": 0.86, "asian": 0.09, "african": 0.05})
    for ya, yv in yaslar.items():
        for i, iv in irk.items():
            H.ekle(P, f"macrodetails/{i}-{c}-{ya}", iv * yv)
        for m, mv in kas.items():
            for w, wv in kilo.items():
                g = yv * mv * wv
                H.ekle(P, f"macrodetails/universal-{c}-{ya}-{m}-{w}", g)
                H.ekle(P, f"macrodetails/height/{c}-{ya}-{m}-{w}-maxheight", g * max(0, boy * 2 - 1))
                H.ekle(P, f"macrodetails/height/{c}-{ya}-{m}-{w}-minheight", g * max(0, 1 - boy * 2))
                H.ekle(P, f"macrodetails/proportions/{c}-{ya}-{m}-{w}-idealproportions", g * max(0, oran * 2 - 1))
    for ad, v in k.get("yuz", {}).items():
        adlar = [ad.replace("*", s) for s in "lr"] if "*" in ad else [ad]
        for x in adlar:
            if x.startswith("ifade/"):
                x = "expression/units/caucasian/" + x[6:]
                for y in ([x.replace("@", s) for s in ("left", "right")] if "@" in x else [x]):
                    H.ekle(P, y, v)
            else:
                H.ekle(P, x, v)
    return parmaklari_gevset(T, P)


class Parca:
    """Bir yüzey parçası: konum, UV, üçgen/dörtgen, ağırlık ve doku."""

    def __init__(self, ad, P, W, yuz, yuz_uv, uv, doku, normal=None, puruz=0.8, parcali=False, yogunluk=1.0):
        self.ad, self.P, self.W, self.yuz, self.yuz_uv, self.uv = ad, P, W, yuz, yuz_uv, uv
        self.doku, self.normal, self.puruz, self.parcali, self.yogunluk = doku, normal, puruz, parcali, yogunluk
        self.boya = None  # (yamaya göre) renk: işlev(orta nokta, sınır) -> (r,g,b) ya da None


def giydir(T, P, dosya):
    """MakeHuman'ın giydirme kuralı: her nokta bedenin üç noktasına bağlıdır."""
    p = paket("proxies/" + dosya + ".pack")
    m = p[0]
    r = dizi(p, "refs").reshape(-1, 3).astype(np.int64)
    w = dizi(p, "weights").reshape(-1, 3).astype(np.float64)
    o = dizi(p, "offsets").reshape(-1, 3).astype(np.float64)
    s = np.array([abs(P[x[0], i] - P[x[1], i]) / x[2] if x else 1.0 for i, x in enumerate(m.get("scale") or [None] * 3)])
    V = (P[r] * w[:, :, None]).sum(1) + o * s
    ag = (T.W[r] * np.clip(w, 0, None)[:, :, None]).sum(1)
    ag /= np.maximum(ag.sum(1, keepdims=True), 1e-9)
    n = dizi(p, "faceSizes").astype(np.int64)
    bas = np.concatenate([[0], np.cumsum(n)[:-1]])
    fv, fu = dizi(p, "faceVerts").astype(np.int64), dizi(p, "faceUVs").astype(np.int64)
    # üçgenler son köşesi yinelenmiş dörtgen olarak tutulur
    ix = bas[:, None] + np.minimum(np.arange(4)[None, :], n[:, None] - 1)
    return V, ag, fv[ix], fu[ix], dizi(p, "uvs").reshape(-1, 2).astype(np.float64), dizi(p, "deleteVerts").astype(np.int64)


_resim = {}


def resim(ad, kip="RGB"):
    if (ad, kip) not in _resim:
        a = Image.open(os.path.join(KAYNAK, "textures", ad))
        if a.mode == "P":
            a = a.convert("RGBA")
        if kip == "RGB" and a.mode == "RGBA":
            z = Image.new("RGB", a.size, (128, 128, 128))
            z.paste(a, (0, 0), a.split()[3])
            a = z
        _resim[(ad, kip)] = a.convert(kip)
    return _resim[(ad, kip)]


def var_mi(ad):
    return os.path.exists(os.path.join(KAYNAK, "textures", ad))


def dosya_bul(kok):
    for e in (".jpg", ".png"):
        if var_mi(kok + e):
            return kok + e
    return None


def onalti(h):
    h = h.lstrip("#")
    return np.array([int(h[i:i + 2], 16) for i in (0, 2, 4)], float)


# ---------- Ten: ton, sakal, yaş ----------

def ten_dokusu(T, P, k, mask_noktalari):
    ten = k.get("ten_doku")
    yas = "young" if k["yas"] < 36 else ("middleage" if k["yas"] < 58 else "old")
    ad = f"skin_{ten or yas + '_caucasian_' + k['cins']}.jpg"
    im = np.asarray(resim(ad)).astype(np.float32)
    B = im.shape[0]
    # hedef ton: yanak rengi vaka dosyasındaki ten rengine yaklaşır
    goz, agiz = T.bas(P, "eye.L"), T.bas(P, "oris05")
    beden = np.unique(T.yuz)
    yanak = np.array([goz[0] * 1.35, goz[1] * 0.42 + agiz[1] * 0.58, goz[2] + 0.1])
    n = beden[np.argsort(np.linalg.norm(P[beden] - yanak, axis=1))[:24]]
    q = T.uv[np.unique(T.yuz_uv[np.isin(T.yuz, n).all(1)])]
    y0 = np.median(im[np.clip(((1 - q[:, 1]) * B).astype(int), 0, B - 1), np.clip((q[:, 0] * B).astype(int), 0, B - 1)], axis=0)
    hedef = onalti(k.get("ten", "#D0A080"))
    oran = np.clip(0.5 * hedef / np.maximum(y0, 1) + 0.5 * hedef.mean() / y0.mean(), 0.45, 1.4)
    im = im * (1 + (oran - 1) * k.get("ten_guc", 0.95))
    if k.get("corap"):
        bacak = yumusak(P[:, 1], T.bas(P, "upperleg01.L")[1] - 0.6, T.bas(P, "upperleg01.L")[1] - 1.0) * (T.W[:, KEMIK_SIRA.index("ElL")] + T.W[:, KEMIK_SIRA.index("ElR")] < 0.01)
        m = np.asarray(Image.fromarray((nokta_maskesi(T, bacak, B // 4) * 255).astype(np.uint8)).resize((B, B), Image.BICUBIC)).astype(np.float32)[..., None] / 255
        im = im * (1 - m) + (im * 0.10 + onalti(k["corap"]) * 0.9) * m
    sakal = k.get("sakal", 0.0)
    if sakal > 0 or k.get("biyik", 0) > 0:
        m = nokta_maskesi(T, mask_noktalari, B // 2)
        rng = np.random.default_rng(7)
        kil = rng.random((B, B)).astype(np.float32)
        kil = np.asarray(Image.fromarray((kil * 255).astype(np.uint8)).filter(ImageFilter.GaussianBlur(1.3))).astype(np.float32)
        kil = np.clip((kil - 112) / 34, 0, 1)
        m = np.asarray(Image.fromarray((m * 255).astype(np.uint8)).resize((B, B), Image.BICUBIC)).astype(np.float32) / 255
        renk = onalti(k.get("sakal_renk", k.get("sac_renk", "#1E1714")))
        guc = np.clip(m * (0.62 + 0.38 * kil), 0, 1)[..., None]
        im = im * (1 - guc * 0.88) + renk * guc * 0.88
    im = im * 0.93
    return Image.fromarray(np.clip(im, 0, 255).astype(np.uint8))


def nokta_maskesi(T, deger, B):
    """Nokta başına verilen değeri (0..1) ten dokusunun UV'sine çizer."""
    m = np.zeros((B, B), np.float32)
    dolu = deger[T.yuz].max(1) > 0.02
    for f, fu in zip(T.yuz[dolu], T.yuz_uv[dolu]):
        q = T.uv[fu] * [B, -B] + [0, B]
        d = deger[f]
        for a in ((0, 1, 2), (0, 2, 3)):
            ucgen_ciz(m, q[list(a)], d[list(a)])
    return m


def ucgen_ciz(m, q, d):
    x0, y0 = np.floor(q.min(0) - 1).astype(int)
    x1, y1 = np.ceil(q.max(0) + 1).astype(int)
    x0, y0 = max(x0, 0), max(y0, 0)
    x1, y1 = min(x1, m.shape[1] - 1), min(y1, m.shape[0] - 1)
    if x1 <= x0 or y1 <= y0:
        return
    X, Y = np.meshgrid(np.arange(x0, x1 + 1), np.arange(y0, y1 + 1))
    (ax, ay), (bx, by), (cx, cy) = q
    D = (by - cy) * (ax - cx) + (cx - bx) * (ay - cy)
    if abs(D) < 1e-9:
        return
    u = ((by - cy) * (X - cx) + (cx - bx) * (Y - cy)) / D
    v = ((cy - ay) * (X - cx) + (ax - cx) * (Y - cy)) / D
    w = 1 - u - v
    ic = (u >= -0.08) & (v >= -0.08) & (w >= -0.08)
    al = m[y0:y1 + 1, x0:x1 + 1]
    al[ic] = np.maximum(al[ic], np.clip(u * d[0] + v * d[1] + w * d[2], 0, 1)[ic])


def yumusak(x, a, b):
    """a'da 0, b'de 1 olan yumuşak geçiş (b < a da olabilir)."""
    t = np.clip((x - a) / (b - a), 0, 1)
    return t * t * (3 - 2 * t)


def sakal_noktalari(T, P, k):
    """Yüzün sakal ve bıyık çıkan bölgesi: ağız ve çene kemiğine göre."""
    ag = T.bas(P, "oris05")          # alt dudak
    ust = T.bas(P, "oris01")         # üst dudak
    goz = (T.bas(P, "eye.L") + T.bas(P, "eye.R")) / 2
    kulak = P[:, 0].copy()
    yk = goz[1] - ag[1]              # göz ile ağız arası
    y = (P[:, 1] - ag[1]) / yk
    x = np.abs(P[:, 0]) / yk
    z = (P[:, 2] - ag[2]) / yk
    kafa = T.W[:, KEMIK_SIRA.index("Kafa")] + T.W[:, KEMIK_SIRA.index("Cene")] + 0.6 * T.W[:, KEMIK_SIRA.index("Boyun")]
    dudak = np.exp(-((x / 0.42) ** 4 + ((y - 0.10) / 0.16) ** 4))
    sakal = yumusak(y, 0.62, 0.05 ) * yumusak(z, -1.75, -1.35) * yumusak(y, -1.15, -0.75)
    yanak = yumusak(x, 0.18, 0.62)   # yanak üstü boş kalır, favori kulağa çıkar
    ust_sinir = -0.02 + 0.80 * yumusak(x, 0.92, 1.16)
    sakal = yumusak(-y, -ust_sinir - 0.10, -ust_sinir + 0.12) * yumusak(z, -1.80, -1.45) * yumusak(y, -1.05, -0.72)
    biyik = yumusak(y, 0.17, 0.24) * yumusak(-y, -0.50, -0.38) * yumusak(-x, -0.62, -0.48) * (z > -0.6)
    s = sakal * k.get("sakal", 0) + biyik * max(k.get("biyik", 0), k.get("sakal", 0))
    s = np.clip(s * (1 - dudak), 0, 1) * np.clip(kafa, 0, 1)
    del yanak, kulak, ust
    return s


# ---------- Atlas ----------

def adalar(yuz_uv, uv, butun=False, birlestir=True):
    """UV'de birbirine bağlı yüz kümeleri; üst üste binenler birleşir. butun: hepsi tek kutu (saç, diş)."""
    if butun:
        q = uv[np.unique(yuz_uv)]
        return [[list(range(len(yuz_uv))), q.min(0), q.max(0)]]
    n = len(uv)
    ust = np.arange(n)

    def bul(a):
        while ust[a] != a:
            ust[a] = ust[ust[a]]
            a = ust[a]
        return a
    for f in yuz_uv:
        r = bul(f[0])
        for v in f[1:]:
            q = bul(v)
            if q != r:
                ust[q] = r
    kume = np.array([bul(f[0]) for f in yuz_uv])
    gr = []
    for c in np.unique(kume):
        i = np.nonzero(kume == c)[0]
        q = uv[np.unique(yuz_uv[i])]
        gr.append([list(i), q.min(0), q.max(0)])
    degisti = birlestir
    while degisti:
        degisti = False
        gr.sort(key=lambda g: -np.prod(g[2] - g[1] + 1e-6))
        cik = []
        for g in gr:
            for h in cik:
                a, b = np.maximum(g[1], h[1]), np.minimum(g[2], h[2])
                kes = np.prod(np.clip(b - a, 0, None) + 0)
                if (b > a).all() and kes > 0.12 * np.prod(g[2] - g[1] + 1e-9):
                    h[0] += g[0]
                    h[1], h[2] = np.minimum(g[1], h[1]), np.maximum(g[2], h[2])
                    degisti = True
                    break
            else:
                cik.append(g)
        gr = cik
    return gr


def yerlestir(kutular, B, H):
    """Raf düzeni: sığan en büyük ölçeği arar. kutular: (en, boy) piksel."""
    sira = sorted(range(len(kutular)), key=lambda i: -kutular[i][1])

    def dene(s):
        yer = {}
        bos = [(0, 0, B, H)]  # boş dikdörtgenler (en kısa kenar kuralı)
        for i in sira:
            w, h = int(np.ceil(kutular[i][0] * s)) + 6, int(np.ceil(kutular[i][1] * s)) + 6
            iyi = None
            for (x, y, bw, bh) in bos:
                if w <= bw and h <= bh:
                    p = (min(bw - w, bh - h), y, x)
                    if iyi is None or p < iyi[0]:
                        iyi = (p, x, y)
            if iyi is None:
                return None
            _, x, y = iyi
            yer[i] = (x + 3, y + 3, w - 6, h - 6)
            yeni = []
            for (fx, fy, fw, fh) in bos:
                if x >= fx + fw or x + w <= fx or y >= fy + fh or y + h <= fy:
                    yeni.append((fx, fy, fw, fh))
                    continue
                if x > fx: yeni.append((fx, fy, x - fx, fh))
                if x + w < fx + fw: yeni.append((x + w, fy, fx + fw - x - w, fh))
                if y > fy: yeni.append((fx, fy, fw, y - fy))
                if y + h < fy + fh: yeni.append((fx, y + h, fw, fy + fh - y - h))
            bos = [a for a in yeni if not any(b != a and b[0] <= a[0] and b[1] <= a[1] and b[0] + b[2] >= a[0] + a[2]
                                              and b[1] + b[3] >= a[1] + a[3] for b in yeni)]
            bos = list(dict.fromkeys(bos))
        return yer
    a, b = 0.02, 8.0
    iyi = None
    for _ in range(18):
        o = (a * b) ** 0.5
        y = dene(o)
        if y:
            iyi, a = y, o
        else:
            b = o
    return iyi


def normaller(P, yuz):
    N = np.zeros_like(P)
    d1, d2 = P[yuz[:, 2]] - P[yuz[:, 0]], P[yuz[:, 3]] - P[yuz[:, 1]]
    ucgen = yuz[:, 2] == yuz[:, 3]
    d2[ucgen] = P[yuz[ucgen, 2]] - P[yuz[ucgen, 1]]
    n = np.cross(d1, d2)
    for i in range(4):
        np.add.at(N, yuz[:, i], n)
    return N / np.maximum(np.linalg.norm(N, axis=1, keepdims=True), 1e-12)


def atlasla(parcalar, B, H, alfa):
    """Parçaları tek yüzey ve tek dokuda toplar."""
    kay = []
    for p in parcalar:
        for (i, a, b) in adalar(p.yuz_uv, p.uv, p.ad in ("sac", "dis", "kas", "kirpik"), p.ad != "ten"):
            i = np.array(i)
            f = p.yuz[i]
            alan = np.linalg.norm(np.cross(p.P[f[:, 1]] - p.P[f[:, 0]], p.P[f[:, 2]] - p.P[f[:, 0]]), axis=1).sum()
            q = p.uv[p.yuz_uv[i]]
            e1, e2 = q[:, 1] - q[:, 0], q[:, 2] - q[:, 0]
            uva = np.abs(e1[:, 0] * e2[:, 1] - e1[:, 1] * e2[:, 0]).sum()
            olcek = np.sqrt(alan / max(uva, 1e-9)) if uva > 1e-9 else 0.05
            yog = p.yogunluk(p.P[f].reshape(-1, 3)) if callable(p.yogunluk) else p.yogunluk
            olcek = olcek * yog
            b = np.maximum(b, a + 1e-4)
            kay.append((p, i, a, b, (b - a) * olcek * 100))
    yer = yerlestir([k[4] for k in kay], B, H)
    renk = Image.new("RGBA" if alfa else "RGB", (B, H), (128, 128, 128, 0) if alfa else (110, 100, 95))
    nor = Image.new("RGB", (B, H), (128, 128, 0))  # mavi kanal pürüzlülük
    Ps, Ws, Us, Ns, Is, Cs = [], [], [], [], [], []
    taban = 0
    for no, (p, i, a, b, _) in enumerate(kay):
        x, y, w, h = yer[no]
        kes = _kirp(p, a, b, w, h, p.P[p.yuz[i]].reshape(-1, 3))
        renk.paste(kes[0], (x - 2, y - 2))
        if kes[1] is not None:
            nor.paste(kes[1], (x - 2, y - 2))
        f, fu = p.yuz[i], p.yuz_uv[i]
        cift = np.stack([f.reshape(-1), fu.reshape(-1)], 1)
        tek, ters = np.unique(cift, axis=0, return_inverse=True)
        ters = ters.reshape(-1, 4)
        q = p.uv[tek[:, 1]]
        t = (q - a) / (b - a)
        U = np.stack([(x + t[:, 0] * w) / B, (y + (1 - t[:, 1]) * h) / H], 1)
        Ps.append(p.P[tek[:, 0]])
        Ws.append(p.W[tek[:, 0]])
        Ns.append(p.N[tek[:, 0]])
        Us.append(U)
        Cs.append(np.full((len(tek), 1), p.tur))
        tri = [ters[:, [0, 1, 2]], ters[:, [0, 2, 3]][f[:, 2] != f[:, 3]]]
        Is.append(np.concatenate(tri) + taban)
        taban += len(tek)
    return dict(P=np.concatenate(Ps), W=np.concatenate(Ws), N=np.concatenate(Ns), U=np.concatenate(Us),
                C=np.concatenate(Cs), I=np.concatenate(Is)), renk, nor


def _kirp(p, a, b, w, h, noktalar):
    """Dokunun ada kutusunu keser, yeni boya indirir, gerekiyorsa boyar. Kenarda 2 piksel taşma payı."""
    im = p.doku
    pay = np.array([2.0 * (b[0] - a[0]) / w, 2.0 * (b[1] - a[1]) / h])
    a2, b2 = a - pay, b + pay

    def kutu(i):
        return (a2[0] * i.size[0], (1 - b2[1]) * i.size[1], b2[0] * i.size[0], (1 - a2[1]) * i.size[1])
    boy = (w + 4, h + 4)
    renk = p.boya(noktalar) if p.boya else None
    if callable(renk):  # parça parça boyama: işlev, kutudan okuyan yardımcıyı alır
        k = renk(lambda i: np.asarray(_oku(i, kutu(i), boy)).astype(np.float32))
        k = Image.fromarray(np.clip(k, 0, 255).astype(np.uint8))
        renk = None
    else:
        k = _oku(im, kutu(im), boy)
    if renk is not None:
        d = np.asarray(k).astype(np.float32)
        d[..., :3] = np.clip(d[..., :3] / 255.0 * renk, 0, 255)
        k = Image.fromarray(d.astype(np.uint8), k.mode)
    pz = int(np.clip(p.puruz, 0, 1) * 255)
    if p.normal is not None:
        n = np.asarray(_oku(p.normal, kutu(p.normal), boy)).copy()
        n[..., 2] = pz
        n = Image.fromarray(n)
    else:
        n = Image.new("RGB", boy, (128, 128, pz))
    return k, n


def _oku(im, kutu, boy):
    """Kutu resmin dışına taşarsa doku yinelenir."""
    B, H = im.size
    x0, y0, x1, y1 = kutu
    if x0 < 0 or y0 < 0 or x1 > B or y1 > H:
        kx, ky = int(np.floor(x0 / B)), int(np.floor(y0 / H))
        nx, ny = int(np.ceil(x1 / B)) - kx, int(np.ceil(y1 / H)) - ky
        d = Image.new(im.mode, (B * nx, H * ny))
        for i in range(nx):
            for j in range(ny):
                d.paste(im, (i * B, j * H))
        im = d
        kutu = (x0 - kx * B, y0 - ky * H, x1 - kx * B, y1 - ky * H)
    return im.resize(boy, Image.LANCZOS if (kutu[2] - kutu[0]) > boy[0] else Image.BICUBIC, box=kutu)


# ---------- Kişi ----------

def kisi(T, H, ad, k):
    kalabalik = k.get("kalabalik", False)
    P = bicim(T, H, k)
    parca = []
    sil = np.zeros(len(P), bool)
    # kıyafet
    ky = k["kiyafet"]
    for tur, dosya, kok in (("kiyafet", "outfit_" + ky["ad"], "outfit_" + ky["ad"]),
                            ("ayakkabi", "shoes_" + k.get("ayakkabi", "shoes04"), "outfit_" + k.get("ayakkabi", "shoes04"))):
        V, W, f, fu, uv, dl = giydir(T, P, dosya)
        sil[dl] = True
        nor = dosya_bul(kok + "_normal")
        p = Parca(tur, V, W, f, fu, uv, resim(dosya_bul(kok)), resim(nor) if nor else None,
                  0.86 if tur == "kiyafet" else 0.45, yogunluk=1.0 if tur == "kiyafet" else 0.9)
        p.N = normaller(V, f)
        p.tur = 0.0
        if tur == "kiyafet":
            p.kasik, p.bel = T.bas(P, "upperleg01.L")[1], T.bas(P, "spine04")[1]
            p.boya = boyaci(k, kok, P, p)
        elif k.get("ayakkabi_renk"):
            c = onalti(k["ayakkabi_renk"]) * 2.2
            p.boya = lambda n, c=c: c
        parca.append(p)
    # ten
    goz_y = T.bas(P, "eye.L")[1]
    boyun_y = T.bas(P, "neck01")[1]
    if kalabalik:
        V, W, f, fu, uv, _ = giydir(T, P, "body_male1591" if k["cins"] == "male" else "body_female1605")
        # sadeleştirilmiş bedende gizli kısım: bağlı olduğu asıl noktaların silinmişliğinden
        r = dizi(paket("proxies/body_male1591.pack" if k["cins"] == "male" else "proxies/body_female1605.pack"),
                 "refs").reshape(-1, 3).astype(np.int64)
        gizli = sil[r].all(1)
    else:
        V, W, f, fu, uv, gizli = P, T.W, T.yuz, T.yuz_uv, T.uv, sil
    kal = ~gizli[f].all(1)
    f, fu = f[kal], fu[kal]
    ten = Parca("ten", V, W, f, fu, uv, ten_dokusu(T, P, k, sakal_noktalari(T, P, k)), None, 0.52,
                yogunluk=lambda n: 2.6 if n[:, 1].max() > boyun_y + 0.9 else 1.15)
    ten.N = normaller(V, f)
    ten.tur = 1.0
    parca.append(ten)
    # gözler, dişler
    V, W, f, fu, uv, _ = giydir(T, P, "eyes_low-poly")
    g = Parca("goz", V, W, f, fu, uv, resim("eyes_" + k.get("goz", "brown") + ".png"), None, 0.08, yogunluk=3.2)
    g.N = normaller(V, f)
    g.tur = 0.5
    parca.append(g)
    if not kalabalik:
        V, W, f, fu, uv, _ = giydir(T, P, "teeth_teeth_base")
        d = Parca("dis", V, W, f, fu, uv, resim("teeth_teeth_base.png"), None, 0.3, yogunluk=1.0)
        d.N = normaller(V, f)
        d.tur = 0.5
        parca.append(d)
    B = 512 if kalabalik else 1024
    ag, renk, nor = atlasla(parca, B, B, False)
    # saç, kaş, kirpik
    sac = []
    sr = onalti(k.get("sac_renk", "#1E1714"))
    if k.get("sac"):
        V, W, f, fu, uv, _ = giydir(T, P, "hair_" + k["sac"])
        d = dosya_bul("hair_" + k["sac"] + "_dye")
        s = Parca("sac", V, W, f, fu, uv, resim(d, "RGBA"), None, 0.55, yogunluk=1.0)
        s.boya = lambda n: sr * 1.45
        sac.append(s)
    for tur, dosya in (("kas", "eyebrows_" + k.get("kas_bicim", "eyebrow001")), ("kirpik", "eyelashes_" + k.get("kirpik", "eyelashes01"))):
        if kalabalik and tur == "kirpik":
            continue
        V, W, f, fu, uv, _ = giydir(T, P, dosya)
        if tur == "kas":
            V = V + normaller(V, f) * 0.012
        s = Parca(tur, V, W, f, fu, uv, resim(dosya + ".png", "RGBA"), None, 0.7, yogunluk=2.6)
        if tur == "kas":
            c = np.clip(1.5 + sr / 255.0 * 3.0, 0, 3.6) * 255
            s.boya = lambda n, c=c: c
        sac.append(s)
    for s in sac:
        s.N = normaller(s.P, s.yuz)
        s.tur = 0.0
        if s.ad == "sac":  # saçın ışığı tutamlara değil başın yuvarlağına göre
            merkez = T.bas(P, "head") + [0, 0.6, 0.1]
            r = s.P - merkez
            r /= np.linalg.norm(r, axis=1, keepdims=True)
            s.N = s.N * np.sign((s.N * r).sum(1, keepdims=True) + 1e-9) * 0.45 + r * 0.55
            s.N /= np.linalg.norm(s.N, axis=1, keepdims=True)
    sg, srenk, _ = atlasla(sac, B // (2 if kalabalik else 1), B // 2, True)
    srenk = kenar_doldur(srenk)
    # iskelet
    kem = []
    for b in KEMIK_SIRA:
        _, _, bas, _ = KEMIKLER[b]
        if b == "Kalca":
            q = (T.bas(P, "upperleg01.L") + T.bas(P, "upperleg01.R")) / 2
        else:
            q = T.bas(P, bas)
        kem.append(q)
    kem = np.array(kem)
    yer = min(ag["P"][:, 1].min(), P[~sil][:, 1].min() if (~sil).any() else 1e9)
    for m in (ag, sg):
        m["P"] = (m["P"] - [0, yer, 0]) * 0.1
    kem = (kem - [0, yer, 0]) * 0.1
    os.makedirs(CIKTI, exist_ok=True)
    glb_yaz(os.path.join(CIKTI, ad + ".glb"), kem, [("opak", ag), ("sac", sg)])
    renk.save(os.path.join(CIKTI, ad + "_renk.webp"), quality=90, method=6)
    nor.save(os.path.join(CIKTI, ad + "_normal.webp"), quality=88, method=6)
    srenk.save(os.path.join(CIKTI, ad + "_sac.webp"), quality=88, method=6, exact=True)
    print(f"{ad}: {len(ag['P'])}+{len(sg['P'])} nokta, {len(ag['I']) + len(sg['I'])} üçgen, boy {ag['P'][:, 1].max():.2f} m")


def boyaci(k, kok, P, p):
    """Kıyafeti boyar. Kıyafetin ana rengindeki pikseller "ust" (belden aşağısı "alt") rengini alır; başka renkteki
    yerler (gömlek, kravat, askı) asıl dokusunda kalır ya da "ic" rengini alır. "alt": None asıl kot demektir."""
    ky = k["kiyafet"]
    asil = resim(dosya_bul(kok))
    kuma = {t: resim(dosya_bul(kok + "_" + t)) for t in ("dye", "solid") if dosya_bul(kok + "_" + t)}
    orta = p.P[p.yuz].mean(1)[:, 1]
    kasik, bel = p.kasik, p.bel
    alan = np.linalg.norm(np.cross(p.P[p.yuz[:, 1]] - p.P[p.yuz[:, 0]], p.P[p.yuz[:, 2]] - p.P[p.yuz[:, 0]]), axis=1)
    a = np.asarray(asil).astype(np.float32)
    q = p.uv[p.yuz_uv].mean(1) % 1.0
    ren = a[np.clip(((1 - q[:, 1]) * a.shape[0]).astype(int), 0, a.shape[0] - 1), np.clip((q[:, 0] * a.shape[1]).astype(int), 0, a.shape[1] - 1)]

    def ana_renk(sec):
        if not sec.any():
            return None
        r, w = ren[sec], alan[sec]
        # ağırlıklı en kalabalık renk: her örneğin çevresindeki alan
        i = np.random.default_rng(1).choice(len(r), min(400, len(r)), p=w / w.sum())
        u = np.linalg.norm(r[:, None] - r[i][None], axis=2)
        return r[i[np.argmax(((u < 38) * w[:, None]).sum(0))]]
    ana = {"ust": ana_renk(orta > bel), "alt": ana_renk(orta < kasik)}

    def sec(n):
        yer = "alt" if n[:, 1].max() < bel + 0.75 and n[:, 1].min() < kasik - 2.0 else "ust"
        v, ic = ky.get(yer), ky.get("ic")
        if v is None and (yer == "alt" or ic is None):
            return None

        def boya(oku):
            o = oku(asil)
            if isinstance(v, tuple):
                return oku(kuma[v[0]]) / 255.0 * onalti(v[1]) * 1.12
            b = oku(kuma["dye"]) / 255.0 * onalti(v) * 1.12 if v else o
            r = onalti(ky["ana"]) if "ana" in ky else ana[yer]
            m = 1.0
            if yer == "ust" and r is not None:
                m = yumusak(np.linalg.norm(o - r, axis=2), 85.0, 40.0)[..., None]
            if ky.get("dokuma"):  # kaynağı düz boyalı kumaş: ince dokuma ve yumuşak kırışıklar
                g = np.random.default_rng(7).normal(0, 1, b.shape[:2]).astype(np.float32)
                r_ = max(4, b.shape[0] // 28)
                kaba = bulanik(g, r_)
                b = b * (1.0 + ky["dokuma"] * (0.55 * g.clip(-2, 2) * 0.35 + kaba / max(kaba.std(), 1e-6) * 0.9))[..., None]
            d = (0.88 + 0.12 * oku(kuma[ic[0]]) / 255.0) * onalti(ic[1]) if ic else o  # iç gömlek düz
            return b * m + d * (1 - m)
        return boya
    return sec


def bulanik(a, r):
    """Kayan ortalamayla bulanıklaştırma (üç geçiş), ondalık diziler için."""
    for _ in range(3):
        for eks in (0, 1):
            t = np.concatenate([np.repeat(a.take([0], eks), r + 1, eks), a, np.repeat(a.take([-1], eks), r, eks)], eks)
            c = np.cumsum(t.astype(np.float64), eks)
            n = 2 * r + 1
            a = ((c.take(range(n, c.shape[eks]), eks) - c.take(range(0, c.shape[eks] - n), eks)) / n).astype(np.float32)
    return a


def kenar_doldur(im):
    """Saçın saydam kısmındaki renk, kenarda açık çizgi çıkmasın diye saç rengine doldurulur."""
    a = np.asarray(im).astype(np.float32)
    al = a[..., 3:4] / 255
    ort = (a[..., :3] * al).sum((0, 1)) / max(al.sum(), 1)
    c, w = a[..., :3] * al, al.copy()
    for r in (2, 6, 18):
        cb = np.stack([bulanik(c[..., i], r) for i in range(3)], -1)
        wb = bulanik(w[..., 0], r)[..., None]
        bos = (w < 0.85)
        c = np.where(bos, cb, c)
        w = np.where(bos, wb, w)
    dol = np.where(w > 1e-3, c / np.maximum(w, 1e-3), ort)
    a[..., :3] = np.where(al > 0.85, a[..., :3], dol)
    return Image.fromarray(np.clip(a, 0, 255).astype(np.uint8), "RGBA")


# ---------- glb ----------

def glb_yaz(yol, kem, yuzeyler):
    blok, gorunum, erisim = b"", [], []

    def ekle(d, tur, bilesen, hedef=None, sinir=False):
        nonlocal blok
        while len(blok) % 4:
            blok += b"\0"
        v = {"buffer": 0, "byteOffset": len(blok), "byteLength": d.nbytes}
        if hedef:
            v["target"] = hedef
        gorunum.append(v)
        blok += d.tobytes()
        e = {"bufferView": len(gorunum) - 1, "componentType": bilesen, "count": len(d), "type": tur}
        if d.dtype == np.uint8 and tur == "VEC4" and hedef == 34962 and sinir == "norm":
            e["normalized"] = True
        elif sinir:
            e["min"], e["max"] = d.min(0).tolist(), d.max(0).tolist()
        erisim.append(e)
        return len(erisim) - 1
    ilk = []
    for no, (_, m) in enumerate(yuzeyler):
        s4 = np.argsort(-m["W"], axis=1)[:, :4]
        w4 = np.take_along_axis(m["W"], s4, 1)
        w4 /= w4.sum(1, keepdims=True)
        wi = np.round(w4 * 255).astype(int)
        wi[:, 0] += 255 - wi.sum(1)
        s4[wi == 0] = 0
        renk = np.concatenate([np.round(m["C"] * 255), np.zeros((len(m["C"]), 2)), np.full((len(m["C"]), 1), 255)], 1).astype(np.uint8)
        ind = m["I"].reshape(-1)
        oz = {
            "POSITION": ekle(m["P"].astype("<f4"), "VEC3", 5126, 34962, True),
            "NORMAL": ekle(m["N"].astype("<f4"), "VEC3", 5126, 34962),
            "TEXCOORD_0": ekle(m["U"].astype("<f4"), "VEC2", 5126, 34962),
            "COLOR_0": ekle(renk, "VEC4", 5121, 34962, "norm"),
            "JOINTS_0": ekle(s4.astype(np.uint8), "VEC4", 5121, 34962),
            "WEIGHTS_0": ekle(wi.astype(np.uint8), "VEC4", 5121, 34962, "norm"),
        }
        ilk.append({"attributes": oz, "indices": ekle(ind.astype("<u2" if len(m["P"]) < 65535 else "<u4"), "SCALAR",
                                                      5123 if len(m["P"]) < 65535 else 5125, 34963), "material": no})
    ters = np.tile(np.eye(4), (len(kem), 1, 1))
    ters[:, :3, 3] = -kem
    ib = ekle(ters.transpose(0, 2, 1).reshape(-1, 16).astype("<f4"), "MAT4", 5126)
    dug = []
    for i, b in enumerate(KEMIK_SIRA):
        u = KEMIKLER[b][0]
        t = kem[i] - (kem[KEMIK_SIRA.index(u)] if u else 0)
        d = {"name": b, "translation": t.tolist()}
        c = [j for j, x in enumerate(KEMIK_SIRA) if KEMIKLER[x][0] == b]
        if c:
            d["children"] = c
        dug.append(d)
    n = len(dug)
    dug += [{"name": "Beden", "mesh": 0, "skin": 0}, {"name": "Iskelet", "children": [0, n]}]
    j = {
        "asset": {"version": "2.0", "generator": "Son Ifade kisi_uret.py"}, "scene": 0, "scenes": [{"nodes": [n + 1]}],
        "nodes": dug, "meshes": [{"name": "Beden", "primitives": ilk}],
        "materials": [{"name": a} for a, _ in yuzeyler],
        "skins": [{"joints": list(range(n)), "inverseBindMatrices": ib, "skeleton": 0}],
        "accessors": erisim, "bufferViews": gorunum, "buffers": [{"byteLength": len(blok)}],
    }
    js = json.dumps(j, separators=(",", ":")).encode()
    js += b" " * (-len(js) % 4)
    blok += b"\0" * (-len(blok) % 4)
    with open(yol, "wb") as f:
        f.write(struct.pack("<III", 0x46546C67, 2, 28 + len(js) + len(blok)))
        f.write(struct.pack("<II", len(js), 0x4E4F534A) + js + struct.pack("<II", len(blok), 0x004E4942) + blok)


if __name__ == "__main__":
    KAYNAK = sys.argv[1]
    T_, H_ = Taban(), Hedefler()
    for ad_ in (sys.argv[2:] or KISILER):
        kisi(T_, H_, ad_, KISILER[ad_])
