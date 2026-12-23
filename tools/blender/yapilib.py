"""Şehir yapılarını kuran parçalar: cephe düzlemi, pencere, balkon, dükkân, çatı eşyası; gök ışığı (AO) pişirme ve glb yazma.

Koordinatlar oyunla aynıdır: y yukarı, yapının önü -z yönüne bakar, birim metre. Bütün yapılar tek malzemeyi
paylaşır; hangi yüzeyin hangi doku olduğu köşe renginde yazılır:
  COLOR.r = doku dizisi dilimi (tools/sehir_doku.py CEPHE sırası; 200 = dükkân tabelası)
  COLOR.g = ton (0 yok, 1 cephe rengi, 2 ikinci renk, 3 tente, 4 doğrama, 5 kapı, 8.. = SABIT renkler)
  COLOR.b = dükkân ya da pencere numarası,  COLOR.a = özel (cam türü)
UV2 = gök ışığı haritası (assets/yapi/<ad>_ao.webp).
Yüzeyler: duvar (opak), cam (pencere ve vitrin), kes (delikli demir, çamaşır).
"""
import json, math, os, struct, sys
import numpy as np

KOK = os.path.abspath(os.path.join(os.path.dirname(__file__), "..", ".."))
sys.path.insert(0, os.path.join(KOK, "tools"))
CEPHE = {"siva": 2.4, "kaba_siva": 2.0, "eski_siva": 5.0, "tugla": 1.4, "beyaz_tugla": 1.4, "kesme_tas": 2.4, "beton": 2.5, "btb": 1.0,
         "granit": 1.8, "ahsap": 1.6, "boya": 1.0, "celik": 1.0, "kiremit": 1.8, "bitum": 2.0, "kepenk": 1.0, "oluklu": 1.6,
         "yali": 1.6, "kompozit": 2.4, "tente": 1.2, "mermer": 1.6, "moloz": 2.4, "plastik": 1.0, "izgara": 0.62, "traverten": 2.4,
         "sirli": 0.8, "pas": 1.5, "yaprak": 1.2, "kalas": 1.6, "duz": 1.0, "panel_gunes": 1.0, "cimento": 3.0, "camur": 2.0}
KAT = {ad: i for i, ad in enumerate(CEPHE)}
KAT["tabela"] = 200
TON = {"": 0, "ana": 1, "ikinci": 2, "tente": 3, "dograma": 4, "kapi": 5,
       "beyaz": 8, "kirik": 9, "gri": 10, "koyu": 11, "siyah": 12, "yesil": 13, "mavi": 14, "kirmizi": 15, "bej": 16, "kahve": 17, "sari": 18, "turuncu": 19, "kursun": 20, "lacivert": 21}
CAM = {"ev": 0, "vitrin": 1, "kapi": 2, "ofis": 3, "merdiven": 4, "okul": 5, "giris": 6}
AO_YOG = 24.0  # piksel / m


def v3(*a):
    return np.array(a, np.float64)


class Orgu:
    def __init__(self):
        self.y = {k: {"p": [], "n": [], "uv": [], "a": [], "r": [], "i": []} for k in ("duvar", "cam", "kes")}
        self.ada = []       # [en_m, boy_m, yoğunluk]
        self.uzak = False
        self.rng = np.random.default_rng(1)
        self.engel = []     # çarpışma kutuları [x0,y0,z0,x1,y1,z1]

    def yeni_ada(self, w, h, yog=AO_YOG):
        self.ada.append([abs(w), abs(h), yog])
        return len(self.ada) - 1

    def dort(self, p, uv, kat="siva", ton="", no=0, oz=0, yuzey="duvar", ada=None, n=None):
        """p: dıştan bakınca saat yönünün tersine dört köşe. uv: köşelerin metre koordinatı (ölçek burada uygulanır)."""
        S = self.y[yuzey]
        p = [np.asarray(q, np.float64) for q in p]
        b = len(S["p"])
        if n is None:
            m = np.cross(p[1] - p[0], p[2] - p[0])
            L = np.linalg.norm(m)
            if L < 1e-9:
                m = np.cross(p[2] - p[0], p[3] - p[0]); L = np.linalg.norm(m)
            if L < 1e-9:
                return
            n = [m / L] * len(p)
        ol = CEPHE.get(kat, 1.0) if yuzey == "duvar" else 1.0
        if ada is None:
            w, h = np.linalg.norm(p[1] - p[0]), np.linalg.norm(p[2] - p[1])
            i = self.yeni_ada(w, h)
            la = [(0, 0), (w, 0), (w, h), (0, h)][:len(p)]
        else:
            i, la = ada
        K = KAT[kat] if isinstance(kat, str) else kat
        T = TON[ton] if isinstance(ton, str) else ton
        for k in range(len(p)):
            S["p"].append(p[k]); S["n"].append(n[k]); S["uv"].append((uv[k][0] / ol, -uv[k][1] / ol) if yuzey == "duvar" and kat != "tabela" else uv[k])
            S["a"].append((i, la[k][0], la[k][1])); S["r"].append((K, T, no, oz))
        S["i"] += [b, b + 1, b + 2] + ([b, b + 2, b + 3] if len(p) == 4 else [])

    def boru(self, noktalar, r, kat="boya", ton="gri", kesit=6):
        """Kalın çizgi: oluk, direk, kablo. Uçları kapatılmaz."""
        P = [np.asarray(q, np.float64) for q in noktalar]
        halka = []
        for k in range(len(P)):
            t = P[min(k + 1, len(P) - 1)] - P[max(k - 1, 0)]
            t /= np.linalg.norm(t)
            a = np.cross(t, v3(0, 1, 0) if abs(t[1]) < 0.9 else v3(1, 0, 0)); a /= np.linalg.norm(a)
            c = np.cross(t, a)
            halka.append([(P[k] + (a * math.cos(q) + c * math.sin(q)) * r, a * math.cos(q) + c * math.sin(q)) for q in [2 * math.pi * j / kesit for j in range(kesit + 1)]])
        L = 0.0
        for k in range(len(P) - 1):
            d = np.linalg.norm(P[k + 1] - P[k])
            for j in range(kesit):
                a, b, c, e = halka[k][j], halka[k][j + 1], halka[k + 1][j + 1], halka[k + 1][j]
                u0, u1 = j / kesit * 6.28 * r, (j + 1) / kesit * 6.28 * r
                self.dort([a[0], b[0], c[0], e[0]][::-1], [(u0, L), (u1, L), (u1, L + d), (u0, L + d)][::-1], kat, ton, n=[a[1], b[1], c[1], e[1]][::-1])
            L += d

    def silindir(self, c, r, h, kat, ton, kesit=12, ust=True, r2=None, eksen="y"):
        """Dik ya da yatık silindir; c: taban merkezi."""
        c = np.asarray(c, np.float64); r2 = r if r2 is None else r2
        E = {"y": (v3(1, 0, 0), v3(0, 0, -1), v3(0, 1, 0)), "x": (v3(0, 0, -1), v3(0, 1, 0), v3(-1, 0, 0)), "z": (v3(1, 0, 0), v3(0, 1, 0), v3(0, 0, 1))}[eksen]
        pt = lambda q, R, t: c + (E[0] * math.cos(q) + E[1] * math.sin(q)) * R + E[2] * t
        for j in range(kesit):
            q0, q1 = 2 * math.pi * j / kesit, 2 * math.pi * (j + 1) / kesit
            n0, n1 = pt(q0, 1, 0) - c, pt(q1, 1, 0) - c
            self.dort([pt(q0, r, 0), pt(q1, r, 0), pt(q1, r2, h), pt(q0, r2, h)], [(q0 * r, 0), (q1 * r, 0), (q1 * r, h), (q0 * r, h)], kat, ton, n=[n0, n1, n1, n0])
            if ust and r2 > 0.01:
                self.dort([c + E[2] * h, pt(q0, r2, h), pt(q1, r2, h)], [(0, 0), (math.cos(q0) * r2, math.sin(q0) * r2), (math.cos(q1) * r2, math.sin(q1) * r2)], kat, ton)

    def kure(self, c, r, kat, ton, n=8, basik=1.0, alt=-0.3):
        c = np.asarray(c, np.float64)
        def pt(i, j):
            a, b = 2 * math.pi * i / n, alt * math.pi / 2 + (1 - alt) * math.pi / 2 * j / (n // 2)
            d = v3(math.cos(a) * math.cos(b), math.sin(b), -math.sin(a) * math.cos(b))
            return c + d * v3(r, r * basik, r), d
        for j in range(n // 2):
            for i in range(n):
                q = [pt(i, j), pt(i + 1, j), pt(i + 1, j + 1), pt(i, j + 1)]
                self.dort([k[0] for k in q], [(i * r * 0.8, j * r * 0.8), ((i + 1) * r * 0.8, j * r * 0.8), ((i + 1) * r * 0.8, (j + 1) * r * 0.8), (i * r * 0.8, (j + 1) * r * 0.8)], kat, ton, n=[k[1] for k in q])


class Yuz:
    """Cephe düzlemi. u: bakanın sağı, v: yukarı, d: dışarı doğru."""

    def __init__(self, o, taban, n, gen):
        self.o, self.t, self.n, self.gen = o, np.asarray(taban, np.float64), np.asarray(n, np.float64), gen
        self.r = np.cross(v3(0, 1, 0), self.n)
        self.adam = None
        self.kay = (float(o.rng.random() * 3), 0.0)

    def p(self, u, v, d=0.0):
        return self.t + self.r * u + v3(0, 1, 0) * v + self.n * d

    def alan(self, h):
        """Duvarın ışık haritası tek parça olsun diye önce yüksekliği bildirilir."""
        self.adam = (self.o.yeni_ada(self.gen, h), h)

    def _ada(self, u0, u1, v0, v1):
        if self.adam is None:
            return None
        i, h = self.adam
        a = self.gen / 2
        return (i, [(u0 + a, v0), (u1 + a, v0), (u1 + a, v1), (u0 + a, v1)])

    def dort(self, u0, u1, v0, v1, d, kat, ton="", no=0, oz=0, yuzey="duvar", uv=None, duvar=False):
        if u1 - u0 < 1e-4 or v1 - v0 < 1e-4:
            return
        P = [self.p(u0, v0, d), self.p(u1, v0, d), self.p(u1, v1, d), self.p(u0, v1, d)]
        k = self.kay
        U = uv or [(u0 + k[0], v0), (u1 + k[0], v0), (u1 + k[0], v1), (u0 + k[0], v1)]
        self.o.dort(P, U, kat, ton, no, oz, yuzey, self._ada(u0, u1, v0, v1) if duvar else None)

    def duvar(self, u0, u1, v0, v1, kat, ton="", bosluk=(), d=0.0):
        """Boşluklu düz duvar: boşluk (u0, u1, v0, v1)."""
        if self.o.uzak:
            bosluk = ()
        B = [b for b in bosluk if b[1] > u0 and b[0] < u1 and b[3] > v0 and b[2] < v1]
        V = sorted({v0, v1} | {min(max(x, v0), v1) for b in B for x in (b[2], b[3])})
        for a, b in zip(V, V[1:]):
            if b - a < 1e-4:
                continue
            m = (a + b) / 2
            kes = sorted((max(q[0], u0), min(q[1], u1)) for q in B if q[2] < m < q[3])
            x = u0
            for (k0, k1) in kes:
                if k0 > x + 1e-4:
                    self.dort(x, k0, a, b, d, kat, ton, duvar=(d == 0.0))
                x = max(x, k1)
            if x < u1 - 1e-4:
                self.dort(x, u1, a, b, d, kat, ton, duvar=(d == 0.0))

    def kutu(self, u0, u1, v0, v1, d0, d1, kat, ton="", no=0, on=None, yuzler="oustga", don=False):
        """o: ön, u: üst, s: bakanın solu, g: sağı, t/a: alt, k: arka. on: ön yüzün ayrı dokusu."""
        o, P, k = self.o, self.p, self.kay
        f = lambda q, U, kt=kat, y="duvar": o.dort(q, [(b, a) for a, b in U] if don else U, kt, ton, no)
        if "o" in yuzler:
            if on:
                self.dort(u0, u1, v0, v1, d1, on, ton, no, uv=[(0, 0), (CEPHE[on], 0), (CEPHE[on], CEPHE[on]), (0, CEPHE[on])] if on == "izgara" else None)
            else:
                f([P(u0, v0, d1), P(u1, v0, d1), P(u1, v1, d1), P(u0, v1, d1)], [(u0 + k[0], v0), (u1 + k[0], v0), (u1 + k[0], v1), (u0 + k[0], v1)])
        if "u" in yuzler:
            f([P(u0, v1, d1), P(u1, v1, d1), P(u1, v1, d0), P(u0, v1, d0)], [(u0, -d1), (u1, -d1), (u1, -d0), (u0, -d0)])
        if "t" in yuzler or "a" in yuzler:
            f([P(u0, v0, d0), P(u1, v0, d0), P(u1, v0, d1), P(u0, v0, d1)], [(u0, d0), (u1, d0), (u1, d1), (u0, d1)])
        if "s" in yuzler:
            f([P(u0, v0, d0), P(u0, v0, d1), P(u0, v1, d1), P(u0, v1, d0)], [(d0, v0), (d1, v0), (d1, v1), (d0, v1)])
        if "g" in yuzler:
            f([P(u1, v0, d1), P(u1, v0, d0), P(u1, v1, d0), P(u1, v1, d1)], [(-d1, v0), (-d0, v0), (-d0, v1), (-d1, v1)])
        if "k" in yuzler:
            f([P(u1, v0, d0), P(u0, v0, d0), P(u0, v1, d0), P(u1, v1, d0)], [(-u1, v0), (-u0, v0), (-u0, v1), (-u1, v1)])

    def cam(self, u0, u1, v0, v1, d, tur="ev", no=None):
        o = self.o
        if no is None:
            no = int(o.rng.integers(1, 255))
        en = max(1, min(255, int(round((u1 - u0) / (v1 - v0) * 64))))
        o.dort([self.p(u0, v0, d), self.p(u1, v0, d), self.p(u1, v1, d), self.p(u0, v1, d)], [(0, 1), (1, 1), (1, 0), (0, 0)], en, CAM[tur], no, 255 if o.uzak else 0, "cam")

    # ---------- parçalar ----------

    def pencere(self, u0, u1, v0, v1, kanat=2, tur="ev", dp=0.14, denizlik=True, sove=None, ustcam=0.0, kasa=0.055, ton="dograma", sove_kat="siva", ickat="siva", icton="ana", d=0.0, panjur=False, no=None):
        """Duvar boşluğuna pencere: iç yüzler, çerçeve, kayıtlar, cam, denizlik, isteğe göre söve ve panjur. d: duvar yüzü."""
        o = self.o
        if o.uzak:
            self.cam(u0, u1, v0, v1, d + 0.03, tur, no)
            return
        P = self.p
        i = d - dp
        o.dort([P(u0, v0, d), P(u0, v0, i), P(u0, v1, i), P(u0, v1, d)][::-1], [(0, v0), (dp, v0), (dp, v1), (0, v1)][::-1], ickat, icton)
        o.dort([P(u1, v0, d), P(u1, v0, i), P(u1, v1, i), P(u1, v1, d)], [(0, v0), (dp, v0), (dp, v1), (0, v1)], ickat, icton)
        o.dort([P(u0, v1, d), P(u1, v1, d), P(u1, v1, i), P(u0, v1, i)][::-1], [(u0, 0), (u1, 0), (u1, dp), (u0, dp)][::-1], ickat, icton)
        if denizlik:
            self.kutu(u0 - 0.05, u1 + 0.05, v0 - 0.04, v0 + 0.005, i, d + 0.05, "mermer", "", yuzler="ousga")
        else:
            o.dort([P(u0, v0, d), P(u1, v0, d), P(u1, v0, i), P(u0, v0, i)], [(u0, 0), (u1, 0), (u1, dp), (u0, dp)], ickat, icton)
        f = i + 0.05
        # kasa: önden dört şerit, içe bakan dört yüz
        a0, a1, b0, b1 = u0 + kasa, u1 - kasa, v0 + kasa, v1 - kasa
        self.dort(u0, a0, v0, v1, f, "plastik", ton); self.dort(a1, u1, v0, v1, f, "plastik", ton)
        self.dort(a0, a1, v0, b0, f, "plastik", ton); self.dort(a0, a1, b1, v1, f, "plastik", ton)
        g = i + 0.01
        o.dort([P(a0, b0, f), P(a0, b0, g), P(a0, b1, g), P(a0, b1, f)][::-1], [(0, 0), (.04, 0), (.04, 1), (0, 1)][::-1], "plastik", ton)
        o.dort([P(a1, b0, f), P(a1, b0, g), P(a1, b1, g), P(a1, b1, f)], [(0, 0), (.04, 0), (.04, 1), (0, 1)], "plastik", ton)
        o.dort([P(a0, b1, f), P(a1, b1, f), P(a1, b1, g), P(a0, b1, g)][::-1], [(0, 0), (1, 0), (1, .04), (0, .04)][::-1], "plastik", ton)
        for k in range(1, kanat):
            u = u0 + (u1 - u0) * k / kanat
            self.kutu(u - 0.04, u + 0.04, b0, b1, g, f + 0.012, "plastik", ton, yuzler="osg")
        if ustcam:
            self.kutu(a0, a1, v1 - ustcam - 0.03, v1 - ustcam + 0.03, g, f + 0.008, "plastik", ton, yuzler="oua")
        self.cam(u0, u1, v0, v1, g, tur, no)
        if sove:
            s = sove
            self.kutu(u0 - s, u0, v0 - 0.04, v1, d, d + 0.035, sove_kat, "kirik", yuzler="osg")
            self.kutu(u1, u1 + s, v0 - 0.04, v1, d, d + 0.035, sove_kat, "kirik", yuzler="osg")
            self.kutu(u0 - s, u1 + s, v1, v1 + s, d, d + 0.045, sove_kat, "kirik", yuzler="ousga")
        if panjur:
            w = (u1 - u0) / 2
            for (a, b) in ((u0 - w - 0.02, u0 - 0.02), (u1 + 0.02, u1 + w + 0.02)):
                self.kutu(a, b, v0, v1, d + 0.01, d + 0.05, "kepenk", "kapi", yuzler="ousga")

    def klima(self, u, v, d=0.0):
        if self.o.uzak:
            return
        self.kutu(u - 0.40, u + 0.40, v, v + 0.55, d + 0.10, d + 0.40, "plastik", "beyaz", yuzler="usga")
        # ön yüz: fan ızgarası solda, düz sac sağda
        self.dort(u - 0.40, u + 0.15, v, v + 0.55, d + 0.40, "izgara", "beyaz", uv=[(0, 0), (.62, 0), (.62, .62), (0, .62)])
        self.dort(u + 0.15, u + 0.40, v, v + 0.55, d + 0.40, "plastik", "beyaz")
        for x in (-0.28, 0.28):
            self.kutu(u + x - 0.02, u + x + 0.02, v - 0.05, v, d, d + 0.38, "boya", "gri", yuzler="osga")
        self.o.boru([self.p(u + 0.38, v + 0.12, d + 0.2), self.p(u + 0.47, v + 0.10, d + 0.12), self.p(u + 0.47, v - 0.5, d + 0.03), self.p(u + 0.47, v + 0.9, d + 0.03)][:3], 0.022, "plastik", "kirik", 5)

    def canak(self, u, v, d=0.0):
        """Uydu anteni: çukur çanak."""
        if self.o.uzak:
            return
        o, n = self.o, 10
        c = self.p(u, v, d + 0.42)
        eks = self.n * 0.80 + v3(0, 0.45, 0) + self.r * 0.35; eks /= np.linalg.norm(eks)
        a = np.cross(eks, v3(0, 1, 0)); a /= np.linalg.norm(a); b = np.cross(a, eks)
        pt = lambda q, R: c + (a * math.cos(q) + b * math.sin(q)) * R + eks * (R * R * 0.45)
        for j in range(n):
            q0, q1 = 2 * math.pi * j / n, 2 * math.pi * (j + 1) / n
            for (r0, r1) in ((0.0, 0.2), (0.2, 0.40)):
                P = [pt(q0, r0), pt(q0, r1), pt(q1, r1), pt(q1, r0)]
                U = [(0, 0), (.3, 0), (.3, .3), (0, .3)]
                if r0 == 0.0:
                    P, U = P[:3], U[:3]
                nn = np.cross(P[1] - P[0], P[2] - P[0])
                if nn @ eks < 0:
                    P, U = P[::-1], U[::-1]
                o.dort(P, U, "boya", "kirik"); o.dort(P[::-1], U[::-1], "boya", "gri")
        o.boru([c + eks * 0.02 - b * 0.38, c + eks * 0.42], 0.012, "boya", "gri", 4)
        o.boru([c - eks * 0.02, self.p(u, v - 0.15, d)], 0.02, "boya", "gri", 5)

    def balkon(self, u0, u1, v, der, tur="demir", ton="ikinci", kat="siva", d=0.0, yuk=1.0, esya=0):
        """Döşeme ve korkuluk. v: döşeme üstü. tur: demir, ferforje, dolu, yarim (alt dolu üst demir), camli (kapatılmış balkon)."""
        o = self.o
        self.kutu(u0, u1, v - 0.16, v, d, d + der, kat, ton, yuzler="osga" + ("" if o.uzak else "u"))
        if tur == "camli":
            h = 2.55
            self.kutu(u0 + 0.02, u1 - 0.02, v, v + 0.85, d, d + der - 0.02, kat, ton, yuzler="osg")
            self.kutu(u0, u1, v + h, v + h + 0.12, d, d + der, kat, ton, yuzler="ousga")
            n = max(2, int(round((u1 - u0) / 0.85)))
            e = d + der - 0.06
            for (yz, a, b, dd, k) in ((self, u0 + 0.05, u1 - 0.05, e, n),):
                yz.cam(a, b, v + 0.85, v + h, dd, "ev")
                if not o.uzak:
                    for j in range(k + 1):
                        x = a + (b - a) * j / k
                        self.kutu(x - 0.035, x + 0.035, v + 0.85, v + h, dd - 0.02, dd + 0.04, "plastik", "dograma", yuzler="osg")
                    self.kutu(a, b, v + 0.85, v + 0.92, dd, dd + 0.045, "plastik", "dograma", yuzler="ou"); self.kutu(a, b, v + h - 0.07, v + h, dd, dd + 0.045, "plastik", "dograma", yuzler="oa")
            for (s, x) in ((-1, u0 + 0.06), (1, u1 - 0.06)):  # yan camlar
                yan = Yuz(o, self.p(x, v, d + der / 2), self.r * s, der - 0.1)
                yan.cam(-der / 2 + 0.06, der / 2 - 0.06, 0.85, h, 0.0, "ev")
                if not o.uzak:
                    for q in (-der / 2 + 0.06, der / 2 - 0.06):
                        yan.kutu(q - 0.035, q + 0.035, 0.85, h, -0.02, 0.04, "plastik", "dograma", yuzler="osg")
            return
        if o.uzak:
            if tur in ("dolu", "yarim"):
                self.kutu(u0, u1, v, v + (yuk if tur == "dolu" else 0.5), d, d + der, kat, ton, yuzler="osg")
            else:
                self._korkuluk(u0, u1, v, der, d, yuk, tur)
            return
        if tur in ("dolu", "yarim"):
            h = yuk if tur == "dolu" else 0.42
            self.kutu(u0, u1, v, v + h, d + der - 0.1, d + der, kat, ton, yuzler="ousgk")
            for (a, b) in ((u0, u0 + 0.1), (u1 - 0.1, u1)):
                self.kutu(a, b, v, v + h, d, d + der - 0.1, kat, ton, yuzler="usg")
            if tur == "dolu":
                self.kutu(u0 - 0.02, u1 + 0.02, v + h, v + h + 0.04, d + der - 0.13, d + der + 0.02, "mermer", "", yuzler="ousgka")
            else:
                self._korkuluk(u0 + 0.04, u1 - 0.04, v + h, der - 0.04, d, yuk - h, "demir")
        else:
            self._korkuluk(u0 + 0.03, u1 - 0.03, v, der - 0.03, d, yuk, tur)
        if esya == 1:  # çamaşır ipi, korkuluğun dışında
            self.dort(u0 + 0.15, u1 - 0.15, v - 0.35, v + yuk - 0.05, d + der + 0.14, 3, "", yuzey="kes", uv=[(3.02, 1), (3.98, 1), (3.98, 0), (3.02, 0)])
        elif esya == 2:  # saksılar
            n = max(2, int((u1 - u0) / 0.55))
            for j in range(n):
                x = u0 + 0.3 + (u1 - u0 - 0.6) * j / max(1, n - 1)
                self.kutu(x - 0.20, x + 0.20, v + yuk - 0.20, v + yuk, d + der + 0.01, d + der + 0.17, "kaba_siva", "turuncu", yuzler="ousga")
                o.kure(self.p(x, v + yuk + 0.02, d + der + 0.09), 0.20, "yaprak", "", 6, 0.8, -0.2)

    def _korkuluk(self, u0, u1, v, der, d, yuk, tur):
        o = self.o
        s = {"demir": 0, "ferforje": 1, "tel": 2}[tur]
        P = self.p
        def panel(a, b, L):
            U = [(s + 0.0, 1), (L, 1), (L, 0), (s + 0.0, 0)]
            o.dort([a, b, b + v3(0, yuk, 0), a + v3(0, yuk, 0)], [(0, 1), (L, 1), (L, 0), (0, 0)], s, "kapi" if tur == "ferforje" else "koyu", yuzey="kes")
        panel(P(u0, v, d + der), P(u1, v, d + der), u1 - u0)
        panel(P(u0, v, d), P(u0, v, d + der), der)
        panel(P(u1, v, d + der), P(u1, v, d), der)
        if not o.uzak:
            t = "kapi" if tur == "ferforje" else "koyu"
            self.kutu(u0 - 0.025, u1 + 0.025, v + yuk, v + yuk + 0.035, d + der - 0.03, d + der + 0.03, "boya", t, yuzler="ousgka")
            for x in (u0, u1):
                self.kutu(x - 0.025, x + 0.025, v + yuk, v + yuk + 0.035, d, d + der - 0.03, "boya", t, yuzler="usga")

    def oluk(self, u, v0, v1, d=0.0, ton="kirik"):
        if not self.o.uzak:
            self.o.boru([self.p(u, v1, d + 0.07), self.p(u, v0 + 0.25, d + 0.07), self.p(u, v0 + 0.08, d + 0.16)], 0.05, "plastik", ton, 6)

    def tente(self, u0, u1, v, der=1.1, dus=0.45, d=0.0, no=0):
        """Açık tente: eğik bez, önünde sarkık kenar, iki kol."""
        o, P = self.o, self.p
        L = math.hypot(der, dus)
        a, b, c, e = P(u0, v - dus, d + der), P(u1, v - dus, d + der), P(u1, v, d + 0.05), P(u0, v, d + 0.05)
        U = [(u0, 0), (u1, 0), (u1, L), (u0, L)]
        o.dort([a, b, c, e], U, "tente", "tente", no)
        o.dort([a, b, c, e][::-1], U[::-1], "tente", "tente", no)
        if not o.uzak:
            s = v3(0, -0.20, 0)
            o.dort([a + s, b + s, b, a], [(u0, 0), (u1, 0), (u1, .2), (u0, .2)], "tente", "tente", no)
            o.dort([b + s, a + s, a, b], [(u0, 0), (u1, 0), (u1, .2), (u0, .2)], "tente", "tente", no)
            self.kutu(u0, u1, v - 0.06, v + 0.08, d, d + 0.12, "celik", "beyaz", yuzler="ousga")

    def dukkan(self, u0, u1, h, no, kapi="sag", dp=0.22, tente=False, kepenk=False, tab_h=0.62, cerceve="celik", cton="dograma", taban="granit", tabela=True):
        """Giriş katı dükkânı: camekân, kapı, alt parapet, tabela. Duvarda u0..u1, 0..h boşluğu açılmış olmalı. h: camekân üstü."""
        o, P = self.o, self.p
        if tabela:
            v0, v1 = h + 0.08, h + 0.08 + tab_h
            U = [(0.0, 1), (1, 1), (1, 0), (0, 0)]
            if o.uzak:
                self.dort(u0, u1, v0, v1, 0.12, "tabela", "", no, uv=U)
            else:
                self.kutu(u0, u1, v0, v1, 0.0, 0.16, "celik", "gri", yuzler="usga")
                self.dort(u0, u1, v0, v1, 0.16, "tabela", "", no, uv=U)
        if o.uzak:
            self.cam(u0, u1, 0.05, h, 0.03, "vitrin", no)
            if tente:
                self.tente(u0, u1, h + 0.06, no=no)
            return
        i = -dp
        o.dort([P(u0, 0, 0), P(u0, 0, i), P(u0, h, i), P(u0, h, 0)][::-1], [(0, 0), (dp, 0), (dp, h), (0, h)][::-1], taban)
        o.dort([P(u1, 0, 0), P(u1, 0, i), P(u1, h, i), P(u1, h, 0)], [(0, 0), (dp, 0), (dp, h), (0, h)], taban)
        o.dort([P(u0, h, 0), P(u1, h, 0), P(u1, h, i), P(u0, h, i)][::-1], [(u0, 0), (u1, 0), (u1, dp), (u0, dp)][::-1], "siva", "kirik")
        o.dort([P(u0, 0.03, 0.0), P(u1, 0.03, 0.0), P(u1, 0.03, i), P(u0, 0.03, i)], [(u0, 0), (u1, 0), (u1, dp), (u0, dp)], "mermer")
        self.dort(u0, u1, 0, 0.03, 0.0, "mermer")
        if kepenk:
            self.dort(u0, u1, 0.03, h, i + 0.02, "kepenk", "tente" if kepenk == 2 else "gri", no)
            self.kutu(u0, u1, h - 0.28, h, i, i + 0.16, "celik", "gri", yuzler="oa")
            return
        kw = 0.95
        ku0, ku1 = {"sag": (u1 - kw - 0.05, u1 - 0.05), "sol": (u0 + 0.05, u0 + 0.05 + kw), "orta": ((u0 + u1 - kw) / 2, (u0 + u1 + kw) / 2), "yok": (u1, u1)}[kapi]
        alt = 0.42
        g = i + 0.02
        self.cam(u0, u1, 0.03, h, g, "vitrin", no)
        for (a, b) in ((u0, ku0), (ku1, u1)):
            if b - a > 0.2:
                self.kutu(a, b, 0.03, alt, g, g + 0.10, taban, "", yuzler="ousg")
        f0, f1 = g, g + 0.07
        k = 0.03
        self.kutu(u0, u1, h - 2 * k, h, f0, f1, cerceve, cton, yuzler="oa")
        self.kutu(u0, u1, 2.10, 2.10 + 2 * k, f0, f1, cerceve, cton, yuzler="oua")
        dik = {u0 + k, u1 - k, ku0, ku1}
        for (a, b) in ((u0, ku0), (ku1, u1)):
            n = int((b - a) / 1.5)
            dik |= {a + (b - a) * j / (n + 1) for j in range(1, n + 1)}
        for x in sorted(dik):
            self.kutu(x - k, x + k, 0.03, h, f0, f1, cerceve, cton, yuzler="osg")
        if kapi != "yok":
            self.kutu(ku0, ku1, 0.03, 0.16, f0, f1 - 0.02, cerceve, cton, yuzler="ou")
            self.kutu(ku0 + 0.10, ku0 + 0.13, 0.95, 1.25, f1 - 0.02, f1 + 0.05, "celik", "", yuzler="ousga")
        if tente:
            self.tente(u0, u1, h + 0.06, no=no)

    def giris(self, u, gen=1.5, h=2.5, tur="demir", dp=0.30, kat="traverten", ton="", sacak=True, d=0.0):
        """Apartman girişi: söveli kapı boşluğu, demir-cam kapı, zil paneli, saçak. Boşluk: u ± gen/2, 0..h."""
        o, P = self.o, self.p
        u0, u1 = u - gen / 2, u + gen / 2
        if o.uzak:
            self.cam(u0, u1, 0.05, h, d + 0.03, "giris")
            return
        i = d - dp
        o.dort([P(u0, 0, d), P(u0, 0, i), P(u0, h, i), P(u0, h, d)][::-1], [(0, 0), (dp, 0), (dp, h), (0, h)][::-1], kat, ton)
        o.dort([P(u1, 0, d), P(u1, 0, i), P(u1, h, i), P(u1, h, d)], [(0, 0), (dp, 0), (dp, h), (0, h)], kat, ton)
        o.dort([P(u0, h, d), P(u1, h, d), P(u1, h, i), P(u0, h, i)][::-1], [(u0, 0), (u1, 0), (u1, dp), (u0, dp)][::-1], kat, ton)
        for (a, b, c, e) in ((u0 - 0.22, u0, 0, h + 0.22), (u1, u1 + 0.22, 0, h + 0.22), (u0, u1, h, h + 0.22)):
            self.kutu(a, b, c, e, d, d + 0.04, kat, ton, yuzler="ousga")
        self.kutu(u0 - 0.2, u1 + 0.2, 0, 0.12, i, d + 0.25, "mermer", "", yuzler="ousg")
        g = i + 0.02
        self.cam(u0, u1, 0.12, h, g, "giris")
        kk = "ahsap" if tur == "ahsap" else "boya"
        kt = "" if tur == "ahsap" else "kapi"
        k = 0.05
        for (a, b, c, e) in ((u0, u1, h - 0.1, h), (u0, u1, 2.02, 2.10), (u0, u0 + k * 2, 0.12, h), (u1 - k * 2, u1, 0.12, h), (u - k, u + k, 0.12, 2.1), (u0, u1, 0.12, 0.45 if tur == "demir" else 1.0)):
            self.kutu(a, b, c, e, g, g + 0.05, kk, kt, yuzler="ousga")
        if tur == "demir":
            for j in range(9):
                x = u0 + 0.14 + (gen - 0.28) * j / 8
                self.kutu(x - 0.008, x + 0.008, 0.45, 2.02, g + 0.01, g + 0.03, "boya", kt, yuzler="osg")
            for yv in (0.95, 1.5):
                self.kutu(u0 + 0.1, u1 - 0.1, yv - 0.012, yv + 0.012, g + 0.01, g + 0.035, "boya", kt, yuzler="oua")
        self.kutu(u + 0.09, u + 0.12, 0.98, 1.28, g + 0.05, g + 0.11, "celik", "sari", yuzler="ousga")
        self.kutu(u1 + 0.05, u1 + 0.17, 1.25, 1.62, d + 0.04, d + 0.06, "celik", "", yuzler="ousga")  # zil paneli
        if sacak:
            self.kutu(u0 - 0.3, u1 + 0.3, h + 0.26, h + 0.38, d, d + 0.75, "siva", "kirik", yuzler="ousga")


# ---------- Çatı ----------

def gunes_enerjisi(o, x, y, z, a=0.0):
    """Çatıların değişmez eşyası: iki güneş paneli, ayaklar ve yatık su deposu. Güneye (+z) bakar."""
    R = np.array([[math.cos(a), 0, math.sin(a)], [0, 1, 0], [-math.sin(a), 0, math.cos(a)]])
    q = lambda *k: v3(x, y, z) + R @ v3(*k)
    if o.uzak:
        P = [q(-1, 0.3, 0.6), q(1, 0.3, 0.6), q(1, 1.4, -0.6), q(-1, 1.4, -0.6)]
        o.dort(P, [(0, 0), (1, 0), (1, 1), (0, 1)], "panel_gunes")
        return
    for s in (-1.02, 0.04):
        P = [q(s, 0.30, 0.62), q(s + 0.98, 0.30, 0.62), q(s + 0.98, 1.36, -0.52), q(s, 1.36, -0.52)]
        o.dort(P, [(0, 0), (1, 0), (1, 1), (0, 1)], "panel_gunes")
        t = [p - R @ v3(0, 0.055, 0.05) for p in P]
        o.dort(t[::-1], [(0, 0), (1, 0), (1, 1), (0, 1)], "celik", "gri")
        for k in range(4):
            m = (k + 1) % 4
            o.dort([t[k], t[m], P[m], P[k]], [(0, 0), (1, 0), (1, .06), (0, .06)], "celik", "")
    for s in (-0.95, 0.95):
        o.boru([q(s, 0, -0.62), q(s, 1.42, -0.62)], 0.02, "celik", "gri", 4)
        o.boru([q(s, 0, 0.60), q(s, 0.3, 0.60)], 0.02, "celik", "gri", 4)
    c = q(1.0, 1.62, -0.62)
    n = 12
    e0, e1, e2 = R @ v3(0, 0, -1), v3(0, 1, 0), R @ v3(-1, 0, 0)
    for j in range(n):
        q0, q1 = 2 * math.pi * j / n, 2 * math.pi * (j + 1) / n
        d0, d1 = e0 * math.cos(q0) + e1 * math.sin(q0), e0 * math.cos(q1) + e1 * math.sin(q1)
        o.dort([c + d0 * 0.27, c + d1 * 0.27, c + d1 * 0.27 + e2 * 2.0, c + d0 * 0.27 + e2 * 2.0], [(0, 0), (.14, 0), (.14, 2), (0, 2)], "celik", "beyaz", n=[d0, d1, d1, d0])
        o.dort([c + e2 * 2.0, c + d0 * 0.27 + e2 * 2.0, c + d1 * 0.27 + e2 * 2.0], [(0, 0), (.1, 0), (.1, .1)], "celik", "beyaz")
        o.dort([c, c + d1 * 0.27, c + d0 * 0.27], [(0, 0), (.1, 0), (.1, .1)], "celik", "beyaz")


def baca(o, x, y, z, h=1.1, kat="tugla", ton=""):
    f = Yuz(o, (x, y, z - 0.25), (0, 0, -1), 0.5)
    f.kutu(-0.3, 0.3, 0, h, -0.5, 0, kat, ton, yuzler="osgk")
    f.kutu(-0.36, 0.36, h, h + 0.09, -0.56, 0.06, "beton", "", yuzler="ousgka")
    if not o.uzak:
        o.silindir((x, y + h + 0.09, z), 0.09, 0.35, "pas", "", 8)


def su_deposu(o, x, y, z, ton="mavi"):
    o.silindir((x, y, z), 0.55, 1.15, "plastik", ton, 14, r2=0.55)
    o.silindir((x, y + 1.15, z), 0.55, 0.16, "plastik", ton, 14, r2=0.2)


def anten(o, x, y, z):
    if o.uzak:
        return
    o.boru([(x, y, z), (x, y + 2.0, z)], 0.018, "boya", "gri", 4)
    for k in range(5):
        o.boru([(x - 0.35 + 0.04 * k, y + 1.9, z - 0.35 + 0.16 * k), (x + 0.35 - 0.04 * k, y + 1.9, z - 0.35 + 0.16 * k)], 0.008, "celik", "", 3)
    o.boru([(x, y + 1.9, z - 0.38), (x, y + 1.9, z + 0.34)], 0.010, "celik", "", 3)


def teras(o, x0, x1, z0, z1, y, kat="siva", ton="ana", h=0.85, kal=0.16):
    """Düz çatı: örtü ve çevre parapeti."""
    o.dort([v3(x0, y, z1), v3(x1, y, z1), v3(x1, y, z0), v3(x0, y, z0)], [(x0, -z1), (x1, -z1), (x1, -z0), (x0, -z0)], "bitum")
    for (n, t, g) in (((0, 0, -1), (0, y, z0), x1 - x0), ((0, 0, 1), (0, y, z1), x1 - x0), ((-1, 0, 0), (x0, y, (z0 + z1) / 2), z1 - z0), ((1, 0, 0), (x1, y, (z0 + z1) / 2), z1 - z0)):
        t = v3(t[0] if n[0] else (x0 + x1) / 2, t[1], t[2])
        f = Yuz(o, t, n, g)
        f.kutu(-g / 2, g / 2, 0, h, -kal, 0, kat, ton, yuzler="ok" if not o.uzak else "o")
        f.kutu(-g / 2 - 0.03, g / 2 + 0.03, h, h + 0.05, -kal - 0.03, 0.04, "mermer", "gri", yuzler="ouka" if not o.uzak else "u")


def kirma_cati(o, x0, x1, z0, z1, y, egim=0.42, sacak=0.55, kat="kiremit", besik=False, alin="ahsap", alin_ton=""):
    """Kiremit çatı: kırma (dört yana) ya da beşik (yanlar üçgen duvar). Saçak altı ahşap."""
    a0, a1, b0, b1 = x0 - sacak, x1 + sacak, z0 - sacak, z1 + sacak
    W, D = a1 - a0, b1 - b0
    h = min(W, D) / 2 * egim
    m = (b0 + b1) / 2
    if W >= D:
        s = 0 if besik else D / 2
        t0, t1 = v3(a0 + s, y + h, m), v3(a1 - s, y + h, m)
        E = math.hypot(D / 2, h)
        o.dort([v3(a1, y, b0), v3(a0, y, b0), t0, t1], [(-a1, 0), (-a0, 0), (-t0[0], E), (-t1[0], E)], kat)
        o.dort([v3(a0, y, b1), v3(a1, y, b1), t1, t0], [(a0, 0), (a1, 0), (t1[0], E), (t0[0], E)], kat)
        if not besik:
            o.dort([v3(a0, y, b0), v3(a0, y, b1), t0], [(b0, 0), (b1, 0), (m, E)], kat)
            o.dort([v3(a1, y, b1), v3(a1, y, b0), t1], [(-b1, 0), (-b0, 0), (-m, E)], kat)
    else:
        n = (a0 + a1) / 2; s = 0 if besik else W / 2
        t0, t1 = v3(n, y + h, b0 + s), v3(n, y + h, b1 - s)
        E = math.hypot(W / 2, h)
        o.dort([v3(a0, y, b0), v3(a0, y, b1), t1, t0], [(b0, 0), (b1, 0), (t1[2], E), (t0[2], E)], kat)
        o.dort([v3(a1, y, b1), v3(a1, y, b0), t0, t1], [(-b1, 0), (-b0, 0), (-t0[2], E), (-t1[2], E)], kat)
        if not besik:
            o.dort([v3(a1, y, b0), v3(a0, y, b0), t0], [(-a1, 0), (-a0, 0), (-n, E)], kat)
            o.dort([v3(a0, y, b1), v3(a1, y, b1), t1], [(a0, 0), (a1, 0), (n, E)], kat)
    # saçak altı ve alın tahtası
    o.dort([v3(a0, y - 0.02, b0), v3(a1, y - 0.02, b0), v3(a1, y - 0.02, b1), v3(a0, y - 0.02, b1)], [(a0, b0), (a1, b0), (a1, b1), (a0, b1)], "yali", "beyaz")
    if not o.uzak:
        for (n, t, g) in (((0, 0, -1), v3((a0 + a1) / 2, y, b0), W), ((0, 0, 1), v3((a0 + a1) / 2, y, b1), W), ((-1, 0, 0), v3(a0, y, m), D), ((1, 0, 0), v3(a1, y, m), D)):
            f = Yuz(o, t, n, g)
            f.kutu(-g / 2, g / 2, -0.12, 0.10, -0.1, 0.03, "boya", "kirik", yuzler="ousga")
            # yağmur oluğu
            f.kutu(-g / 2, g / 2, -0.02, 0.10, 0.03, 0.14, "celik", "gri", yuzler="ousga")
        # mahya
        o.boru([t0 + v3(0, 0.03, 0), t1 + v3(0, 0.03, 0)], 0.11, kat, "", 6)
        if not besik:
            for (c, t) in ((v3(a0, y, b0), t0), (v3(a1, y, b0), t1 if W >= D else t0), (v3(a0, y, b1), t0 if W >= D else t1), (v3(a1, y, b1), t1)):
                o.boru([c + v3(0, 0.03, 0), t + v3(0, 0.03, 0)], 0.09, kat, "", 5)
    return h


# ---------- Işık haritası ve çıktı ----------

def adalari_diz(o, boy, sabit=None):
    """Raf yöntemi: adaları boy x boy haritaya dizer; [x, y] piksel ve ölçek döndürür. Sığmazsa yoğunluğu düşürür."""
    k = 1.0
    while True:
        px = [(max(1.0, a[0] * a[2] * k), max(1.0, a[1] * a[2] * k)) for a in o.ada]
        ki = [(int(math.ceil(w)) + 3, int(math.ceil(h)) + 3) for w, h in px]
        sira = sorted(range(len(ki)), key=lambda i: (-ki[i][1], -ki[i][0]))
        yer = [None] * len(ki); x = y = raf = 0; tamam = True
        # büyük adalar raf raf; kalan boşluk küçüklerle dolsun diye her rafın sağ ucu ayrı tutulur
        raflar = []  # [y, yükseklik, x]
        for i in sira:
            w, h = ki[i]
            for r in raflar:
                if h <= r[1] and r[2] + w <= boy and h > r[1] * 0.35:
                    yer[i] = (r[2], r[0]); r[2] += w; break
            else:
                yy = raflar[-1][0] + raflar[-1][1] if raflar else 0
                if yy + h > boy or w > boy:
                    tamam = False; break
                raflar.append([yy, h, w]); yer[i] = (0, yy)
        if tamam:
            return yer, px
        k *= 0.94


def pisir(o, ad, boy, ornek, baglam=True, bak=None, kon=None):
    """Gök ışığını Cycles ile pişirir: açık gökte duran engelsiz yüzeye göre oran (0..1)."""
    import bpy
    yer, px = adalari_diz(o, boy)
    bpy.ops.wm.read_factory_settings(use_empty=True)
    sc = bpy.context.scene
    from sehir_doku_ort import ORT
    P, T, uvs, R = [], [], [], []
    for yz in ("duvar", "cam"):
        S = o.y[yz]; b = len(P)
        P += [(p[0], -p[2], p[1]) for p in S["p"]]
        for (i, u, v) in S["a"]:
            w, h = o.ada[i][0] or 1, o.ada[i][1] or 1
            uvs.append(((yer[i][0] + 1.5 + u / w * (px[i][0])) / boy, (yer[i][1] + 1.5 + v / h * (px[i][1])) / boy))
        R += [r if yz == "duvar" else (255, 0, 0, 0) for r in S["r"]]
        T += [tuple(b + j for j in S["i"][k:k + 3]) for k in range(0, len(S["i"]), 3)]
    me = bpy.data.meshes.new("y"); me.from_pydata(P, [], T); me.update()
    uv = me.uv_layers.new(name="isik")
    li = np.zeros(len(me.loops), np.int32); me.loops.foreach_get("vertex_index", li)
    U = np.array(uvs, np.float32)
    uv.data.foreach_set("uv", U[li].ravel())
    ca = me.color_attributes.new("renk", "FLOAT_COLOR", "CORNER")
    ORNEK = {0: (1, 1, 1), 1: (.80, .74, .62), 2: (.62, .55, .46), 3: (.5, .3, .25), 4: (.8, .8, .8), 5: (.3, .25, .2), 8: (.9, .9, .9), 9: (.82, .8, .74), 10: (.55, .56, .57), 11: (.12, .12, .13), 12: (.05, .05, .05)}
    k = np.array([[*(np.array(ORT.get(r[0], (.45, .45, .45))) * np.array(ORNEK.get(r[1], (.5, .45, .4)))), 1.0] if r[0] != 255 else [.06, .07, .08, 1] for r in R], np.float32)
    ca.data.foreach_set("color", k[li].ravel())
    m = bpy.data.materials.new("m"); m.use_nodes = True; nt = m.node_tree
    B = nt.nodes["Principled BSDF"]; B.inputs["Roughness"].default_value = 1.0; B.inputs["Specular IOR Level"].default_value = 0.0
    a = nt.nodes.new("ShaderNodeAttribute"); a.attribute_name = "renk"; nt.links.new(a.outputs[0], B.inputs["Base Color"])
    im = bpy.data.images.new("pisir", boy, boy, float_buffer=True, alpha=True); im.colorspace_settings.name = "Non-Color"
    t = nt.nodes.new("ShaderNodeTexImage"); t.image = im; u = nt.nodes.new("ShaderNodeUVMap"); u.uv_map = "isik"; nt.links.new(u.outputs[0], t.inputs[0])
    for n in nt.nodes:
        n.select = n == t
    nt.nodes.active = t
    me.materials.append(m)
    ob = bpy.data.objects.new("y", me); sc.collection.objects.link(ob)
    def kutu(x0, x1, y0, y1, z0, z1, renk):
        bpy.ops.mesh.primitive_cube_add(size=1, location=((x0 + x1) / 2, (y0 + y1) / 2, (z0 + z1) / 2)); q = bpy.context.active_object
        q.scale = (x1 - x0, y1 - y0, z1 - z0)
        mm = bpy.data.materials.new("z"); mm.use_nodes = True; mm.node_tree.nodes["Principled BSDF"].inputs["Base Color"].default_value = (*renk, 1); mm.node_tree.nodes["Principled BSDF"].inputs["Specular IOR Level"].default_value = 0
        q.data.materials.append(mm)
    kutu(-200, 200, -200, 200, -1.0, -0.002, (.24, .23, .22))
    if baglam:  # karşı sıra ve arka sıra
        zz = [p[2] for p in o.y["duvar"]["p"]]
        kutu(-40, 40, -min(zz) + 11.0, -min(zz) + 19.0, 0, 11.5, (.5, .46, .4))
        kutu(-40, 40, -max(zz) - 9.0, -max(zz) - 2.5, 0, 9.0, (.5, .46, .4))
    w = bpy.data.worlds.new("w"); sc.world = w; w.use_nodes = True
    w.node_tree.nodes["Background"].inputs[0].default_value = (1, 1, 1, 1)
    sc.render.engine = "CYCLES"; sc.cycles.samples = ornek; sc.cycles.max_bounces = 4; sc.cycles.diffuse_bounces = 3
    bk = sc.render.bake; bk.use_pass_direct = bk.use_pass_indirect = True; bk.use_pass_color = False; bk.margin = 2; bk.use_clear = True
    bpy.ops.object.select_all(action="DESELECT"); ob.select_set(True); bpy.context.view_layer.objects.active = ob
    bpy.ops.object.bake(type="DIFFUSE", uv_layer="isik")
    a = np.zeros(boy * boy * 4, np.float32); im.pixels.foreach_get(a); a = a.reshape(boy, boy, 4)
    # normale göre engelsiz değer
    bek = np.ones((boy, boy), np.float32); 
    for yz in ("duvar",):
        S = o.y[yz]
        gor = set()
        for (i, _, _), n in zip(S["a"], S["n"]):
            if i in gor:
                continue
            gor.add(i)
            x0, y0 = yer[i]; x1, y1 = x0 + int(math.ceil(px[i][0])) + 3, y0 + int(math.ceil(px[i][1])) + 3
            bek[y0:y1, x0:x1] = (1 + n[1]) / 2 + (1 - n[1]) / 2 * 0.24
    ao = a[..., :3].mean(2) / bek
    dolu = a[..., 3] > 0.5
    return ao, dolu, yer, px


def doldur(ao, dolu):
    """Boş pikselleri en yakın dolu değerle büyütür, kalanı ortalamayla doldurur."""
    a, d = ao.copy(), dolu.copy()
    for _ in range(24):
        if d.all():
            break
        s = np.zeros_like(a); c = np.zeros_like(a)
        for dy, dx in ((0, 1), (0, -1), (1, 0), (-1, 0), (1, 1), (-1, -1), (1, -1), (-1, 1)):
            q = np.roll(np.roll(d, dy, 0), dx, 1); s += np.where(q, np.roll(np.roll(a, dy, 0), dx, 1), 0); c += q
        y = (~d) & (c > 0)
        a[y] = s[y] / c[y]; d |= y
    a[~d] = a[dolu].mean()
    return a


def yumusat(ao, dolu, ada, yer, px, n=1):
    """Ada içinde 3x3 yumuşatma (gürültü): adalar arası karışmaz çünkü kenar payı aynı değerle dolu."""
    a = doldur(ao, dolu)
    for _ in range(n):
        s = a * 4
        for dy, dx, w in ((0, 1, 2), (0, -1, 2), (1, 0, 2), (-1, 0, 2), (1, 1, 1), (-1, -1, 1), (1, -1, 1), (-1, 1, 1)):
            s = s + np.roll(np.roll(a, dy, 0), dx, 1) * w
        a = s / 16
    return a


def glb_yaz(dosya, seviyeler, boy):
    """seviyeler: [(düğüm adı, Orgu, yer, px)]"""
    bin_, bv, ac, ms, nd = bytearray(), [], [], [], []

    def ek(a, tur, ct, hedef=34962, norm=False, mm=False):
        while len(bin_) % 4:
            bin_.append(0)
        b = a.tobytes(); bv.append({"buffer": 0, "byteOffset": len(bin_), "byteLength": len(b), "target": hedef}); bin_.extend(b)
        d = {"bufferView": len(bv) - 1, "componentType": ct, "count": len(a), "type": tur}
        if norm:
            d["normalized"] = True
        if mm:
            d["min"], d["max"] = [float(x) for x in a.min(0)], [float(x) for x in a.max(0)]
        ac.append(d); return len(ac) - 1
    mat = ["duvar", "cam", "kes"]
    for ad, o, yer, px in seviyeler:
        pr = []
        for k, yz in enumerate(mat):
            S = o.y[yz]
            if not S["i"]:
                continue
            uv2 = np.array([((yer[i][0] + 1.5 + u / (o.ada[i][0] or 1) * px[i][0]) / boy, 1 - (yer[i][1] + 1.5 + v / (o.ada[i][1] or 1) * px[i][1]) / boy) if yer is not None and yer[i] is not None else (0.5 / boy, 1 - 0.5 / boy) for (i, u, v) in S["a"]], np.float32)
            P, N, U, C, I = np.array(S["p"], np.float32), np.array(S["n"], np.float32), np.array(S["uv"], np.float32), np.array(S["r"], np.uint8), np.array(S["i"], np.uint32)
            N /= np.linalg.norm(N, axis=1, keepdims=True)
            pr.append({"attributes": {"POSITION": ek(P, "VEC3", 5126, mm=True), "NORMAL": ek(N, "VEC3", 5126), "TEXCOORD_0": ek(U, "VEC2", 5126), "TEXCOORD_1": ek(uv2, "VEC2", 5126), "COLOR_0": ek(C, "VEC4", 5121, norm=True)},
                       "indices": ek(I.reshape(-1, 1) if False else I, "SCALAR", 5125, 34963), "material": k})
        ms.append({"name": ad, "primitives": pr}); nd.append({"name": ad, "mesh": len(ms) - 1})
    g = {"asset": {"version": "2.0", "generator": "yapilib"}, "scene": 0, "scenes": [{"nodes": list(range(len(nd)))}], "nodes": nd, "meshes": ms,
         "materials": [{"name": m, "doubleSided": m == "kes"} for m in mat], "accessors": ac, "bufferViews": bv, "buffers": [{"byteLength": len(bin_)}]}
    j = json.dumps(g, separators=(",", ":")).encode(); j += b" " * (-len(j) % 4)
    while len(bin_) % 4:
        bin_.append(0)
    os.makedirs(os.path.dirname(dosya), exist_ok=True)
    with open(dosya, "wb") as f:
        f.write(struct.pack("<III", 0x46546C67, 2, 28 + len(j) + len(bin_)) + struct.pack("<II", len(j), 0x4E4F534A) + j + struct.pack("<II", len(bin_), 0x004E4942) + bytes(bin_))


def ucgen(o):
    return sum(len(S["i"]) // 3 for S in o.y.values())
