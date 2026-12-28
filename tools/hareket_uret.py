#!/usr/bin/env python3
"""Kişilerin hareketlerini üretir: assets/kisi/hareketler.glb (tools/kisi_uret.py ile aynı iskelet).

Yürüyüş ve koşu, CMU hareket yakalama verisinden (mocap.cs.cmu.edu) gelir; npm'deki `ara3d` paketinin
dist/index.js dosyasından okunur. Duruş, konuşma ve oturma burada, ters kinematikle kurulur.
    python3 tools/hareket_uret.py ARA3D_DATA/package/assets ARA3D/package/dist/index.js

Dönüşler dünya eksenlerindedir (bütün kemiklerin dinlenme dönüşü birim), kalça yüksekliği 1'e
ölçeklenir; oyunda Skeleton3D.motion_scale kişinin kalça yüksekliğidir.
"""
import base64
import json
import os
import re
import struct
import sys

import numpy as np

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import kisi_uret as K  # noqa: E402

KARE = 20  # saniyedeki anahtar
MOCAP = {
    "Kalca": "Hips", "Bel": "Spine", "Govde": "Spine1", "Gogus": "Spine2", "Boyun": "Neck", "Kafa": "Head",
}
for _t, _u in (("L", "Left"), ("R", "Right")):
    MOCAP.update({"Omuz" + _t: _u + "Shoulder", "Kol" + _t: _u + "Arm", "OnKol" + _t: _u + "ForeArm", "El" + _t: _u + "Hand",
                  "Uyluk" + _t: _u + "UpLeg", "Baldir" + _t: _u + "Leg", "Ayak" + _t: _u + "Foot"})


def birim(v):
    v = np.asarray(v, float)
    return v / max(np.linalg.norm(v), 1e-9)


def q2m(q):
    x, y, z, w = birim(q)
    return np.array([[1 - 2 * (y * y + z * z), 2 * (x * y - z * w), 2 * (x * z + y * w)],
                     [2 * (x * y + z * w), 1 - 2 * (x * x + z * z), 2 * (y * z - x * w)],
                     [2 * (x * z - y * w), 2 * (y * z + x * w), 1 - 2 * (x * x + y * y)]])


def m2q(m):
    t = np.trace(m)
    if t > 0:
        s = np.sqrt(t + 1) * 2
        q = [(m[2, 1] - m[1, 2]) / s, (m[0, 2] - m[2, 0]) / s, (m[1, 0] - m[0, 1]) / s, s / 4]
    else:
        i = int(np.argmax(np.diag(m)))
        j, k = (i + 1) % 3, (i + 2) % 3
        s = np.sqrt(max(1 + m[i, i] - m[j, j] - m[k, k], 1e-12)) * 2
        q = [0, 0, 0, (m[k, j] - m[j, k]) / s]
        q[i], q[j], q[k] = s / 4, (m[j, i] + m[i, j]) / s, (m[k, i] + m[i, k]) / s
    return birim(q)


def cevir(a, b):
    """a yönünü b yönüne götüren en kısa dönüş."""
    a, b = birim(a), birim(b)
    e = np.cross(a, b)
    s, c = np.linalg.norm(e), np.dot(a, b)
    return np.eye(3) if s < 1e-8 else K.don(e, np.arctan2(s, c))


def d3(x=0.0, y=0.0, z=0.0):
    return K.don([0, 1, 0], np.radians(y)) @ K.don([1, 0, 0], np.radians(x)) @ K.don([0, 0, 1], np.radians(z))


def cerceve(yon, eksen):
    y = birim(yon)
    e = birim(np.asarray(eksen) - y * np.dot(eksen, y))
    return np.stack([y, e, np.cross(y, e)], 1)


class Iskelet:
    def __init__(self):
        T, H = K.Taban(), K.Hedefler()
        P = K.bicim(T, H, dict(cins="male", yas=35))
        q = {}
        for b in K.KEMIK_SIRA:
            q[b] = (T.bas(P, "upperleg01.L") + T.bas(P, "upperleg01.R")) / 2 if b == "Kalca" else T.bas(P, K.KEMIKLER[b][2])
        yer = P[T.yuz].reshape(-1, 3)[:, 1].min()
        self.olcek = 1.0 / (q["Kalca"][1] - yer)
        self.q = {b: (v - [0, yer, 0]) * self.olcek for b, v in q.items()}  # kalça yüksekliği = 1
        self.parmak = {t: (T.bas(P, "finger3-1." + t) - [0, yer, 0]) * self.olcek for t in "LR"}
        self.burun = {t: (T.uc(P, "toe2-1." + t) - [0, yer, 0]) * self.olcek for t in "LR"}

    def yon(self, a, b):
        return birim(self.q[b] - self.q[a])


def ik(kok, hedef, l1, l2, kutup):
    """İki kemikli kol ya da bacak: dirsek/diz noktası."""
    v = hedef - kok
    d = min(np.linalg.norm(v), (l1 + l2) * 0.9995)
    e = birim(v)
    a = (l1 * l1 - l2 * l2 + d * d) / (2 * d)
    h = np.sqrt(max(l1 * l1 - a * a, 0))
    p = np.asarray(kutup, float) - e * np.dot(kutup, e)
    return kok + e * a + birim(p) * h, kok + e * d


def poz(S, kalca=(0, 0, 0), kd=(0, 0, 0), bel=(0, 0, 0), govde=(0, 0, 0), gogus=(0, 0, 0), boyun=(0, 0, 0), kafa=(0, 0, 0),
        omuz=(0, 0), el=None, dirsek=None, elb=None, ayak=None, ayak_don=(8, 8), diz=None):
    """Bir kareyi kurar: dünya dönüşleri ve kalça yeri. Eller göğse göre değil kökün yerine göre verilir."""
    W, X = {}, {}
    q = S.q
    X["Kalca"] = q["Kalca"] + np.asarray(kalca, float)
    W["Kalca"] = d3(*kd)

    def bagla(b, u, D):
        X[b] = X[u] + W[u] @ (q[b] - q[u])
        W[b] = W[u] @ D
    bagla("Bel", "Kalca", d3(*bel))
    bagla("Govde", "Bel", d3(*govde))
    bagla("Gogus", "Govde", d3(*gogus))
    bagla("Boyun", "Gogus", d3(*boyun))
    bagla("Kafa", "Boyun", d3(*kafa))
    for i, (t, s) in enumerate((("L", 1), ("R", -1))):
        bagla("Omuz" + t, "Gogus", d3(0, 0, s * omuz[i]))
        X["Kol" + t] = X["Omuz" + t] + W["Omuz" + t] @ (q["Kol" + t] - q["Omuz" + t])
        l1 = np.linalg.norm(q["OnKol" + t] - q["Kol" + t])
        l2 = np.linalg.norm(q["El" + t] - q["OnKol" + t])
        h = np.asarray(el[i], float)
        k = np.asarray(dirsek[i] if dirsek else (s * 0.5, -0.2, -1.0), float)
        dx, wx = ik(X["Kol" + t], h, l1, l2, k)
        r1, r2 = birim(q["OnKol" + t] - q["Kol" + t]), birim(q["El" + t] - q["OnKol" + t])
        e0 = np.cross(r1, [0, 0, 1.0])
        u1, u2 = birim(dx - X["Kol" + t]), birim(wx - dx)
        e1 = np.cross(u1, u2)
        if np.linalg.norm(e1) < 0.05:
            e1 = np.cross(u1, W["Gogus"] @ [0, 0, 1.0])
        W["Kol" + t] = cerceve(u1, e1) @ cerceve(r1, e0).T
        W["OnKol" + t] = cerceve(u2, e1) @ cerceve(r2, e0).T
        X["OnKol" + t], X["El" + t] = dx, wx
        b = elb[i] if elb else (0, 0, 0)
        # el: bilekten bükme (x), önkol ekseninde çevirme (y), yana (z)
        W["El" + t] = K.don(u2, np.radians(b[1]) * s) @ K.don(birim(e1), np.radians(b[0])) @ W["OnKol" + t]
        # bacak
        X["Uyluk" + t] = X["Kalca"] + W["Kalca"] @ (q["Uyluk" + t] - q["Kalca"])
        l1 = np.linalg.norm(q["Baldir" + t] - q["Uyluk" + t])
        l2 = np.linalg.norm(q["Ayak" + t] - q["Baldir" + t])
        a = np.asarray(ayak[i] if ayak else (s * 0.115, q["Ayak" + t][1], q["Ayak" + t][2]), float)
        yaw = ayak_don[i] * s
        k = np.asarray(diz[i] if diz else (s * 0.18, 0, 1.0), float)
        dx, wx = ik(X["Uyluk" + t], a, l1, l2, k)
        r1, r2 = birim(q["Baldir" + t] - q["Uyluk" + t]), birim(q["Ayak" + t] - q["Baldir" + t])
        e0 = [1.0, 0, 0]
        ek = np.cross([0, 1.0, 0], k)
        W["Uyluk" + t] = cerceve(dx - X["Uyluk" + t], ek) @ cerceve(r1, e0).T
        W["Baldir" + t] = cerceve(wx - dx, ek) @ cerceve(r2, e0).T
        burun = S.burun[t] - q["Ayak" + t]
        yaw0 = np.degrees(np.arctan2(burun[0], burun[2]))
        W["Ayak" + t] = d3(0, yaw - yaw0, 0)
        X["Baldir" + t], X["Ayak" + t] = dx, wx
    return W, X["Kalca"]


# ---------- Hareketler ----------

def gur(t, sure, tohum, n=3):
    """Döngüye oturan yumuşak rastgele salınım (-1..1)."""
    r = np.random.default_rng(tohum)
    return sum(np.sin(2 * np.pi * (t / sure) * (i + 1) + r.random() * 6.28) * r.uniform(0.4, 1.0) / (i + 1) for i in range(n)) / 1.4


def yum(t, noktalar):
    """Anahtarlar arasında yumuşak geçiş: [(zaman, değer), ...]"""
    z = [n[0] for n in noktalar]
    i = int(np.clip(np.searchsorted(z, t) - 1, 0, len(z) - 2))
    u = np.clip((t - z[i]) / (z[i + 1] - z[i]), 0, 1)
    u = u * u * (3 - 2 * u)
    return np.asarray(noktalar[i][1], float) * (1 - u) + np.asarray(noktalar[i + 1][1], float) * u


def soluk(t, sure, kac):
    return np.sin(2 * np.pi * t / sure * kac)


ELLER = {
    # (sol el, sağ el), dirsek yönü, bilek (bükme, çevirme)
    "yanda": (((0.285, 0.93, 0.03), (-0.285, 0.93, 0.05)), ((0.6, 0.0, -1.0), (-0.6, 0.0, -1.0)), ((6, 0, 0), (6, 0, 0))),
    "onde": (((0.045, 0.965, 0.235), (-0.045, 0.955, 0.265)), ((1.0, -0.1, -0.5), (-1.0, -0.1, -0.5)), ((12, 25, 0), (12, 25, 0))),
    "arkada": (((0.05, 1.03, -0.20), (-0.05, 1.05, -0.22)), ((1.0, 0.1, -0.25), (-1.0, 0.1, -0.25)), ((0, -30, 0), (0, -30, 0))),
    "kavusuk": (((-0.13, 1.30, 0.235), (0.12, 1.265, 0.265)), ((1.0, -0.35, 0.1), (-1.0, -0.35, 0.1)), ((0, 20, 0), (0, 20, 0))),
    "belde": (((0.285, 0.93, 0.03), (-0.235, 1.09, 0.02)), ((0.6, 0.0, -1.0), (-1.0, 0.1, -0.35)), ((6, 0, 0), (30, 0, 0))),
}


def durus(S, eller, tohum, sure=8.0, kay=0.022, bacak=0.115):
    e, d, b = ELLER[eller]

    def f(t):
        s = soluk(t, sure, 2)
        g = kay * (0.6 + 0.4 * gur(t, sure, tohum))
        yat = g * 55
        ayak = [(sg * bacak, S.q["Ayak" + x][1], S.q["Ayak" + x][2] + (0.02 if x == "L" else -0.015)) for x, sg in (("L", 1), ("R", -1))]
        return poz(S, kalca=(g, -0.012 - abs(g) * 0.15, 0.0), kd=(0, gur(t, sure, tohum + 1) * 1.5, -yat * 0.9), bel=(1.5, 0, yat * 0.7), govde=(-1.0 - s * 0.5, 0, yat * 0.5),
                   gogus=(1.0 - s * 0.9, gur(t, sure, tohum + 2) * 1.5, 0), boyun=(6, gur(t, sure, tohum + 3) * 5, 0), kafa=(-6 + gur(t, sure, tohum + 4) * 2, gur(t, sure, tohum + 3) * 8, gur(t, sure, tohum + 5) * 1.5),
                   omuz=(s * 0.9, s * 0.9), el=[np.add(e[0], (g * 0.6, s * 0.004, 0)), np.add(e[1], (g * 0.6, s * 0.004, 0))], dirsek=d, elb=b, ayak=ayak)
    return sure, f


def konusma(S, tohum, sure, sag, sol, bas):
    """Ayakta konuşma: el işaretleri anahtarlarla, baş vurgularla."""
    def f(t):
        s = soluk(t, sure, 2)
        g = 0.018 * (0.6 + 0.4 * gur(t, sure, tohum))
        r, l = yum(t, sag), yum(t, sol)
        kaldir = np.clip((r[1] - 0.95) / 0.35, 0, 1)
        kaldl = np.clip((l[1] - 0.95) / 0.35, 0, 1)
        b = yum(t, bas)
        ayak = [(0.12, S.q["AyakL"][1], S.q["AyakL"][2] + 0.03), (-0.115, S.q["AyakR"][1], S.q["AyakR"][2] - 0.02)]
        return poz(S, kalca=(g, -0.014, 0), kd=(0, 0, -g * 50), bel=(2, 0, g * 35), govde=(-1 - s * 0.4, b[1] * 0.15, g * 25), gogus=(1 - s * 0.7, b[1] * 0.2, 0),
                   boyun=(6 + b[0] * 0.4, b[1] * 0.4, b[2] * 0.3), kafa=(-6 + b[0] * 0.6, b[1] * 0.5, b[2]), omuz=(s * 0.6 + 2 * kaldl, s * 0.6 + 2 * kaldir),
                   el=[l + [g * 0.6, 0, 0], r + [g * 0.6, 0, 0]], dirsek=((0.7 + kaldl * 0.3, -0.3 * kaldl, -1.0 + kaldl * 0.4), (-0.7 - kaldir * 0.3, -0.3 * kaldir, -1.0 + kaldir * 0.4)),
                   elb=((6 - 10 * kaldl, 10 + 40 * kaldl, 0), (6 - 10 * kaldir, 10 + 40 * kaldir, 0)), ayak=ayak)
    return sure, f


OTUR_Y = 0.575  # oturan kalça ekleminin yeri (kalça yüksekliği birimiyle); sandalye 0,45 m


def oturma(S, tohum, sure, el, dirsek, elb, egil=4.0, bas=None, sol=None, sag=None):
    def f(t):
        s = soluk(t, sure, 2)
        b = yum(t, bas) if bas else np.array([gur(t, sure, tohum) * 2, gur(t, sure, tohum + 1) * 8, gur(t, sure, tohum + 2) * 1.5])
        e = [np.array(el[0], float), np.array(el[1], float)]
        if sol: e[0] = yum(t, sol)
        if sag: e[1] = yum(t, sag)
        ayak = [(0.15, S.q["AyakL"][1], 0.44), (-0.15, S.q["AyakR"][1], 0.40)]
        return poz(S, kalca=(0, OTUR_Y - 1.0, 0), kd=(-6, 0, 0), bel=(egil * 0.6, 0, 0), govde=(egil * 0.5 - s * 0.4, 0, 0), gogus=(egil * 0.4 - s * 0.7, b[1] * 0.12, 0),
                   boyun=(6 + b[0] * 0.4, b[1] * 0.4, 0), kafa=(-6 - egil * 0.4 + b[0] * 0.6, b[1] * 0.6, b[2]), omuz=(s * 0.6, s * 0.6),
                   el=[e[0] + [0, s * 0.003, 0], e[1] + [0, s * 0.003, 0]], dirsek=dirsek, elb=elb, ayak=ayak, ayak_don=(10, 12), diz=((0.10, 0.4, 1.0), (-0.10, 0.4, 1.0)))
    return sure, f


def mocap(S, js, ad):
    m = re.search(r"[{,]" + ad + r":\{duration:([\d.]+),loop:!\d(?:,travel:\[([^\]]*)\])?,frames:(\d+),bones:\[([^\]]*)\],rot:`([^`]*)`,hips:`([^`]*)`,dir:(\{.*?\}),bias:(\{.*?\})\}", js)
    sure, n = float(m[1]), int(m[3])
    kem = re.findall(r"`(\w+)`", m[4])
    rot = np.frombuffer(base64.b64decode(m[5]), "<i2").reshape(n, len(kem), 4).astype(float)
    kal = np.frombuffer(base64.b64decode(m[6]), "<i2").reshape(n, 3) / 1e4

    def sozluk(s):
        return {a: np.array([float(x) for x in b.split(",")]) for a, b in re.findall(r"(\w+):\[([^\]]*)\]", s)}
    yon, egim = sozluk(m[7]), sozluk(m[8])
    q = S.q
    ucu = {}
    for t in "LR":
        ucu.update({"Kol" + t: q["OnKol" + t] - q["Kol" + t], "OnKol" + t: q["El" + t] - q["OnKol" + t], "El" + t: S.parmak[t] - q["El" + t],
                    "Uyluk" + t: q["Baldir" + t] - q["Uyluk" + t], "Baldir" + t: q["Ayak" + t] - q["Baldir" + t]})

    def f(t):
        u = t / sure * (n - 1)
        i = min(int(u), n - 2)
        a = u - i
        W = {}
        for b, mb in MOCAP.items():
            k = kem.index(mb)
            q0, q1 = birim(rot[i, k]), birim(rot[i + 1, k])
            if np.dot(q0, q1) < 0:
                q1 = -q1
            R = q2m(q0 * (1 - a) + q1 * a)
            if mb in egim:
                R = R @ q2m(egim[mb])
            if mb in yon:
                R = R @ cevir(ucu[b], yon[mb])
            W[b] = R
        h = kal[i] * (1 - a) + kal[i + 1] * a
        return W, np.array([h[0], h[1], h[2]])
    return sure, f


def yere_oturt(S, kareler):
    """Mocap: en alçak ayak noktası yere değsin."""
    en = 1e9
    for W, h in kareler:
        X = {"Kalca": h}
        for t in "LR":
            x = h + W["Kalca"] @ (S.q["Uyluk" + t] - S.q["Kalca"])
            x = x + W["Uyluk" + t] @ (S.q["Baldir" + t] - S.q["Uyluk" + t])
            x = x + W["Baldir" + t] @ (S.q["Ayak" + t] - S.q["Baldir" + t])
            for p in (S.burun[t] - S.q["Ayak" + t], np.array([0, -S.q["Ayak" + t][1], -0.05])):
                en = min(en, (x + W["Ayak" + t] @ p)[1])
        del X
    return [(W, h - [0, en, 0]) for W, h in kareler]


def topla(js):
    S = Iskelet()
    sag0, sol0 = ELLER["yanda"][0][1], ELLER["yanda"][0][0]
    acik = (-0.27, 1.27, 0.30)
    klipler = {
        "Idle": durus(S, "yanda", 3), "Idle2": durus(S, "onde", 11, kay=0.012), "Idle3": durus(S, "arkada", 19, kay=0.010),
        "Idle4": durus(S, "kavusuk", 27, kay=0.020), "Idle5": durus(S, "belde", 35),
        "Talk": konusma(S, 5, 7.0, [(0, sag0), (0.6, acik), (1.1, (-0.22, 1.33, 0.33)), (1.6, acik), (2.5, (-0.30, 1.22, 0.30)), (3.3, sag0), (7, sag0)],
                        [(0, sol0), (3.4, sol0), (4.0, (0.26, 1.24, 0.30)), (4.6, (0.31, 1.20, 0.30)), (5.2, (0.24, 1.28, 0.31)), (6.2, sol0), (7, sol0)],
                        [(0, (0, 0, 0)), (0.6, (5, 4, 2)), (1.1, (-3, 0, 0)), (1.7, (5, -3, -1)), (2.6, (0, 0, 2)), (4.0, (4, -5, -2)), (4.6, (-2, -2, 0)), (5.4, (5, 3, 1)), (6.4, (0, 0, 0)), (7, (0, 0, 0))]),
        "Talk2": konusma(S, 9, 8.0, [(0, sag0), (0.8, (-0.17, 1.22, 0.34)), (1.5, (-0.30, 1.24, 0.28)), (2.2, (-0.16, 1.23, 0.34)), (3.2, (-0.31, 1.18, 0.27)), (4.4, sag0), (8, sag0)],
                         [(0, sol0), (0.8, (0.17, 1.21, 0.34)), (1.5, (0.30, 1.23, 0.28)), (2.2, (0.16, 1.22, 0.34)), (3.2, (0.31, 1.17, 0.27)), (4.4, sol0), (8, sol0)],
                         [(0, (0, 0, 0)), (0.8, (4, 0, 0)), (1.5, (-4, 5, 3)), (2.2, (5, 0, 0)), (3.2, (-2, -5, -3)), (4.6, (3, 0, 0)), (5.6, (-1, -6, 0)), (6.6, (4, 3, 0)), (8, (0, 0, 0))]),
        "Sitting": oturma(S, 41, 8.0, ((0.13, 0.70, 0.36), (-0.13, 0.70, 0.35)), ((0.8, 0, -0.8), (-0.8, 0, -0.8)), ((-8, 0, 0), (-8, 0, 0))),
        "SitTable": oturma(S, 47, 8.0, ((0.10, 0.875, 0.50), (-0.13, 0.875, 0.47)), ((1.0, -0.2, -0.3), (-1.0, -0.2, -0.3)), ((-6, 5, 0), (-6, 5, 0)), egil=11.0),
        "SitTalk": oturma(S, 53, 7.0, ((0.10, 0.875, 0.50), (-0.13, 0.875, 0.47)), ((1.0, -0.2, -0.3), (-1.0, -0.2, -0.3)), ((-6, 15, 0), (-6, 30, 0)), egil=9.0,
                          bas=[(0, (0, 0, 0)), (0.7, (5, 3, 2)), (1.4, (-3, -3, 0)), (2.3, (5, 0, -2)), (3.6, (0, -7, 0)), (5.0, (4, 4, 1)), (7, (0, 0, 0))],
                          sag=[(0, (-0.13, 0.875, 0.47)), (0.7, (-0.22, 1.02, 0.44)), (1.4, (-0.15, 0.98, 0.48)), (2.3, (-0.25, 1.01, 0.42)), (3.4, (-0.13, 0.875, 0.47)), (7, (-0.13, 0.875, 0.47))]),
        "Phone": durus(S, "yanda", 61),
        "Walk": mocap(S, js, "walk"), "Run": mocap(S, js, "run"), "WalkSlow": mocap(S, js, "walk_slouch"),
    }
    # telefonla konuşan: sağ el kulakta
    _, f0 = klipler["Phone"]
    ELLER["telefon"] = (((0.10, 1.13, 0.20), (-0.115, 1.665, 0.075)), ((1.0, -0.1, -0.5), (-0.8, -1.0, 0.1)), ((0, 25, 0), (0, 0, 0)))
    klipler["Phone"] = durus(S, "telefon", 61, kay=0.016)
    del f0
    cik = {}
    for ad, (sure, f) in klipler.items():
        n = max(2, int(round(sure * KARE)) + 1)
        zam = np.linspace(0, sure, n)
        kareler = [f(min(t, sure)) for t in zam]
        if ad in ("Walk", "Run", "WalkSlow"):
            kareler = yere_oturt(S, kareler)
        kareler[-1] = kareler[0]
        cik[ad] = (zam, kareler)
    return S, cik


def yaz(yol, S, klipler):
    blok, gor, eri = b"", [], []

    def ekle(d, tur, sinir=False):
        nonlocal blok
        gor.append({"buffer": 0, "byteOffset": len(blok), "byteLength": d.nbytes})
        blok += d.tobytes()
        e = {"bufferView": len(gor) - 1, "componentType": 5126, "count": len(d), "type": tur}
        if sinir:
            e["min"], e["max"] = [float(d.min())], [float(d.max())]
        eri.append(e)
        return len(eri) - 1
    ust = {b: K.KEMIKLER[b][0] for b in K.KEMIK_SIRA}
    dug = []
    for b in K.KEMIK_SIRA:
        t = S.q[b] - (S.q[ust[b]] if ust[b] else 0)
        d = {"name": b, "translation": t.tolist()}
        c = [j for j, x in enumerate(K.KEMIK_SIRA) if ust[x] == b]
        if c:
            d["children"] = c
        dug.append(d)
    n = len(dug)
    # iskelet olarak okunsun diye tek üçgenlik gizli yüzey
    p = ekle(np.zeros((3, 3), "<f4"), "VEC3")
    eri[p]["min"], eri[p]["max"] = [0, 0, 0], [0, 0, 0]
    jn = ekle(np.zeros((3, 4), "<f4"), "VEC4")
    gor[-1]["byteLength"] = 12
    eri[jn]["componentType"] = 5121
    w = ekle(np.tile(np.array([[1, 0, 0, 0]], "<f4"), (3, 1)), "VEC4")
    ters = np.tile(np.eye(4), (n, 1, 1))
    ters[:, :3, 3] = -np.array([S.q[b] for b in K.KEMIK_SIRA])
    ib = ekle(ters.transpose(0, 2, 1).reshape(-1, 16).astype("<f4"), "MAT4")
    dug += [{"name": "Beden", "mesh": 0, "skin": 0}, {"name": "Iskelet", "children": [0, n]}]
    anim = []
    for ad, (zam, kareler) in klipler.items():
        z = ekle(zam.astype("<f4"), "SCALAR", True)
        orn, kan = [], []
        for i, b in enumerate(K.KEMIK_SIRA):
            if b not in MOCAP:
                continue
            u = ust[b]
            qs = np.array([m2q((W[u].T if u else np.eye(3)) @ W[b]) for W, _ in kareler])
            for j in range(1, len(qs)):
                if np.dot(qs[j], qs[j - 1]) < 0:
                    qs[j] = -qs[j]
            orn.append({"input": z, "output": ekle(qs.astype("<f4"), "VEC4"), "interpolation": "LINEAR"})
            kan.append({"sampler": len(orn) - 1, "target": {"node": i, "path": "rotation"}})
        orn.append({"input": z, "output": ekle(np.array([h for _, h in kareler]).astype("<f4"), "VEC3"), "interpolation": "LINEAR"})
        kan.append({"sampler": len(orn) - 1, "target": {"node": 0, "path": "translation"}})
        anim.append({"name": ad, "samplers": orn, "channels": kan})
    j = {"asset": {"version": "2.0", "generator": "Son Ifade hareket_uret.py"}, "scene": 0, "scenes": [{"nodes": [n + 1]}], "nodes": dug,
         "meshes": [{"primitives": [{"attributes": {"POSITION": p, "JOINTS_0": jn, "WEIGHTS_0": w}}]}],
         "skins": [{"joints": list(range(n)), "inverseBindMatrices": ib, "skeleton": 0}],
         "animations": anim, "accessors": eri, "bufferViews": gor, "buffers": [{"byteLength": len(blok)}]}
    js = json.dumps(j, separators=(",", ":")).encode()
    js += b" " * (-len(js) % 4)
    with open(yol, "wb") as f:
        f.write(struct.pack("<III", 0x46546C67, 2, 28 + len(js) + len(blok)))
        f.write(struct.pack("<II", len(js), 0x4E4F534A) + js + struct.pack("<II", len(blok), 0x004E4942) + blok)


if __name__ == "__main__":
    K.KAYNAK = sys.argv[1]
    S_, k_ = topla(open(sys.argv[2], encoding="utf-8").read())
    os.makedirs(K.CIKTI, exist_ok=True)
    yaz(os.path.join(K.CIKTI, "hareketler.glb"), S_, k_)
    print({a: round(float(z[-1]), 2) for a, (z, _) in k_.items()})
