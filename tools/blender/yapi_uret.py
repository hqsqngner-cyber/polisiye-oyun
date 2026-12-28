"""Şehrin bütün yapıları: python tools/blender/yapi_uret.py AD... [--hizli]   (bpy gerekir; ad verilmezse hepsi)

Çıktı: assets/yapi/<ad>.glb (yakin ve uzak düğümleri) + <ad>_ao.webp (gök ışığı) + yapilar.json (ölçü ve çarpışma).
Ölçüler Türkiye'deki sıradan bitişik düzen apartmanlardan; adlar ve tabelalar uydurmadır.
"""
import json, math, os, sys
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from yapilib import *

ON, ARKA = -3.8, 4.4


def bosluk(b):
    """Pencere tanımı -> (u0, u1, v0, v1) kat içinde."""
    t, u, w = b[0], b[1], b[2]
    v0, h = {"p": (0.90, 1.45), "P": (0.75, 1.65), "w": (1.55, 0.70), "k": (0.05, 2.30), "s": (0.90, 1.60), "o": (0.85, 1.75)}[t]
    if len(b) > 3 and isinstance(b[3], tuple):
        v0, h = b[3]
    return (u - w / 2, u + w / 2, v0, v0 + h)


def kat_cephesi(f, y, h, W, bays, T, d=0.0, ana=("siva", "ana"), k=0):
    """Bir katın duvarı, pencereleri, balkonları. bays: ('p'|'P'|'w'|'o', u, genişlik) ya da ('b', u, balkon genişliği, tür[, derinlik])."""
    o, B, ps = f.o, [], []
    for b in bays:
        if b[0] == "b":
            u, w = b[1], b[2]
            kw, pw = 0.85, min(1.5, w - 1.35)
            if pw > 0.5:
                B += [(u - (kw + pw) / 2, u - (kw + pw) / 2 + kw, y + 0.03, y + 2.25), (u - (kw + pw) / 2 + kw + 0.0, u + (kw + pw) / 2, y + 0.9, y + 2.25)]
            else:
                B += [(u - kw / 2, u + kw / 2, y + 0.03, y + 2.25)]
        elif b[0] != "c":
            q = bosluk(b); B.append((q[0], q[1], y + q[2], y + q[3]))
    f.duvar(-W / 2, W / 2, y, y + h, *ana, bosluk=B, d=d)
    j = 0
    pen = T.get("pen", {})
    for b in bays:
        if b[0] == "b":
            u, w, tur = b[1], b[2], b[3]; der = b[4] if len(b) > 4 else 1.15
            a = B[j]; j += 1
            if tur != "camli":
                f.pencere(*a, kanat=1, denizlik=False, d=d, **{k2: v2 for k2, v2 in pen.items() if k2 in ("dp", "ton", "ickat", "icton")})
                if min(1.5, w - 1.35) > 0.5:
                    f.pencere(*B[j], kanat=2, d=d, denizlik=False, **{k2: v2 for k2, v2 in pen.items() if k2 in ("dp", "ton", "ickat", "icton")})
            elif not o.uzak:
                pass
            if min(1.5, w - 1.35) > 0.5:
                j += 1
            r = o.rng.random()
            f.balkon(u - w / 2, u + w / 2, y, der, tur, d=d, esya=1 if r < 0.16 and tur != "camli" else (2 if r < 0.36 and tur != "camli" else 0), kat=T.get("bkat", "siva"), ton=T.get("bton", "ikinci"))
            if tur != "camli" and o.rng.random() < 0.35:
                f.klima(u + w / 2 - 0.55, y + 1.75, d=d)
        elif b[0] != "c":
            q = B[j]; j += 1
            w = q[1] - q[0]
            kw = dict(pen)
            if b[0] == "w":
                kw = {"ton": pen.get("ton", "dograma"), "kanat": 1}
            else:
                kw.setdefault("kanat", 1 if w < 0.9 else (2 if w < 1.9 else 3))
                if w >= 1.9 and "kanat" in pen:
                    kw["kanat"] = max(3, pen["kanat"])
            f.pencere(*q, d=d, **kw)
            if b[0] in "pP" and o.rng.random() < T.get("klima", 0.28):
                f.klima(q[0] + 0.35 if o.rng.random() < 0.5 else q[1] - 0.35, y + 0.15, d=d)
            elif b[0] in "pP" and o.rng.random() < T.get("canak", 0.12):
                f.canak(q[1] + 0.12, y + 1.1, d=d)


def apartman(o, T):
    W, D0 = T.get("W", 10.0), ARKA - ON
    kat, kh, zh, ck = T.get("kat", 4), T.get("kh", 2.95), T.get("zh", 3.75), T.get("cikma", 0.0)
    ana, zem = T.get("ana", ("siva", "ana")), T.get("zem", ("granit", ""))
    H = zh + kat * kh
    on0 = Yuz(o, (0, 0, ON), (0, 0, -1), W); on0.alan(zh if ck else H)
    ark = Yuz(o, (0, 0, ARKA), (0, 0, 1), W); ark.alan(H)
    on1 = on0
    if ck:
        on1 = Yuz(o, (0, 0, ON - ck), (0, 0, -1), W); on1.alan(H)
    # --- giriş katı önü
    B, h = [], T.get("camh", 2.75)
    for (u0, u1, *_) in T.get("dukkan", []):
        B.append((u0, u1, 0, h))
    if "giris" in T:
        g = T["giris"]; gw, gh = T.get("girw", 1.4), T.get("girh", 2.5); B.append((g - gw / 2, g + gw / 2, 0, gh))
    zp = [("s", *b[1:]) if b[0] == "s" else b for b in T.get("zpen", [])]
    zb = [bosluk(b) for b in zp]
    zy = T.get("zy", 0.35)
    B2 = B + [(q[0], q[1], zy + q[2], zy + q[3]) for q in zb]
    ayrim = T.get("zem_h", zh)
    on0.duvar(-W / 2, W / 2, 0, ayrim, *zem, bosluk=B2)
    if ayrim < zh:
        on0.duvar(-W / 2, W / 2, ayrim, zh, *ana, bosluk=B2)
    for i, dk in enumerate(T.get("dukkan", [])):
        on0.dukkan(dk[0], dk[1], h, i + 1, **(dk[2] if len(dk) > 2 else {}))
    if "giris" in T:
        on0.giris(T["giris"], gw, gh, tur=T.get("girtur", "demir"), kat=T.get("girkat", "traverten"))
        if T.get("aptad", True):
            on0.dort(T["giris"] - 0.62, T["giris"] + 0.62, gh + 0.42, gh + 0.73, 0.03, "tabela", "", 250, uv=[(0, 1), (1, 1), (1, 0), (0, 0)])
    if "resmi" in T:  # kurum tabelası: girişin üstünde, bina boyunda okunur
        ry, rw, rd = T["resmi"]
        on0.kutu(-rw / 2 - 0.05, rw / 2 + 0.05, ry - 0.05, ry + rw / 4 + 0.05, 0.0 if rd < 0.3 else rd - 0.08, rd, "celik", "koyu", yuzler="ousga")
        on0.dort(-rw / 2, rw / 2, ry, ry + rw / 4, rd + 0.012, "tabela", "", 1, uv=[(0, 1), (1, 1), (1, 0), (0, 0)])
    for q in zb:
        on0.pencere(q[0], q[1], zy + q[2], zy + q[3], kanat=2 if q[1] - q[0] > 0.9 else 1, **{k: v for k, v in T.get("pen", {}).items() if k != "kanat"})
        if T.get("zdemir", True) and not o.uzak:
            on0.dort(q[0] + 0.02, q[1] - 0.02, zy + q[2] + 0.02, zy + q[3] - 0.02, 0.03, 0, "koyu", yuzey="kes", uv=[(0, 1), (q[1] - q[0], 1), (q[1] - q[0], 0), (0, 0)])
    # --- çıkma altı ve yanları
    if ck:
        o.dort([v3(-W / 2, zh, ON), v3(W / 2, zh, ON), v3(W / 2, zh, ON - ck), v3(-W / 2, zh, ON - ck)][::-1], [(0, 0), (W, 0), (W, ck), (0, ck)][::-1], "siva", "kirik")
        for (s, x) in ((-1, -W / 2), (1, W / 2)):
            y = Yuz(o, (x, 0, ON - ck / 2), (s, 0, 0), ck)
            y.duvar(-ck / 2, ck / 2, zh, H, *T.get("yanduvar", ana), d=0.0)
    # --- üst katlar
    for k in range(kat):
        y = zh + k * kh
        bays = T["on"][min(k, len(T["on"]) - 1)] if isinstance(T["on"][0], list) else T["on"]
        kat_cephesi(on1, y, kh, W, bays, T, ana=ana, k=k)
        if T.get("kusak") and not o.uzak and k > 0:
            on1.kutu(-W / 2, W / 2, y - 0.09, y + 0.09, 0, 0.05, "siva", "kirik", yuzler="ousga")
    for (u0, u1) in T.get("bant", []):  # ikinci renkte düşey bant (mantolama deseni), pencere aralarında
        if not o.uzak:
            on1.dort(u0, u1, zh, H, 0.012, "siva", "ikinci")
    # --- arka cephe
    ab = T.get("arka", [("P", -3.0, 1.7), ("w", -0.9, 0.6), ("b", 2.6, 2.4, "demir", 1.0)])
    az = T.get("arkaduvar", ana)
    ark.duvar(-W / 2, W / 2, 0, zh, *T.get("arkazem", ("cimento", "")), bosluk=[(-3.2, -2.2, 0.0, 2.2), (1.2, 2.6, 1.0, 2.2)])
    if not o.uzak:
        ark.kutu(-3.2, -2.2, 0, 2.2, -0.12, -0.06, "boya", "kapi", yuzler="o"); ark.pencere(1.2, 2.6, 1.0, 2.2, icton="gri")
    for k in range(kat):
        kat_cephesi(ark, zh + k * kh, kh, W, ab, {**T, "klima": 0.35, "canak": 0.25, "pen": {k2: v2 for k2, v2 in T.get("pen", {}).items() if k2 != "sove" and k2 != "panjur"}}, ana=az)
    ark.oluk(-0.3, 0, H - 0.2); on1.oluk(W / 2 - 0.12, zh if ck else 0.0, H - 0.1) if T.get("olukon", True) else None
    # --- yan duvarlar
    yb = T.get("yan", [("w", -1.2, 0.6), ("p", 1.6, 1.2)])
    for (s, x) in ((-1, -W / 2), (1, W / 2)):
        f = Yuz(o, (x, 0, (ON + ARKA) / 2), (s, 0, 0), D0); f.alan(H)
        f.duvar(-D0 / 2, D0 / 2, 0, zh, *T.get("yanzem", T.get("yanduvar", ana)))
        for k in range(kat):
            kat_cephesi(f, zh + k * kh, kh, D0, [(b[0], b[1] * s, *b[2:]) for b in yb], {"klima": 0.12, "canak": 0.1, "pen": {k2: v2 for k2, v2 in T.get("pen", {}).items() if k2 not in ("sove", "panjur")}}, ana=T.get("yanduvar", ana))
    # --- çatı
    z0 = ON - ck
    c = T.get("cati", "teras")
    if c == "teras":
        teras(o, -W / 2, W / 2, z0, ARKA, H, *T.get("parapet", ana))
        # merdiven kulesi
        mx = T.get("kule", 2.2)
        k4 = Yuz(o, (mx, H, 0.2), (0, 0, -1), 3.0); k4.duvar(-1.5, 1.5, 0, 2.5, "siva", "kirik", bosluk=[(-0.45, 0.45, 0.0, 2.0)])
        if not o.uzak:
            k4.kutu(-0.45, 0.45, 0.0, 2.0, -0.1, -0.05, "boya", "gri", yuzler="o")
        for (n, t, g) in (((0, 0, 1), (mx, H, 3.6), 3.0), ((-1, 0, 0), (mx - 1.5, H, 1.9), 3.4), ((1, 0, 0), (mx + 1.5, H, 1.9), 3.4)):
            q = Yuz(o, t, n, g); q.duvar(-g / 2, g / 2, 0, 2.5, "siva", "kirik")
        o.dort([v3(mx - 1.7, H + 2.5, 3.8), v3(mx + 1.7, H + 2.5, 3.8), v3(mx + 1.7, H + 2.5, 0.0), v3(mx - 1.7, H + 2.5, 0.0)], [(0, 0), (3.4, 0), (3.4, 3.8), (0, 3.8)], "bitum")
        kn = Yuz(o, (mx, H + 2.38, 0.0), (0, 0, -1), 3.4); kn.kutu(-1.7, 1.7, 0, 0.12, -3.8, 0, "beton", "", yuzler="osgka")
        for i in range(T.get("gunes", 2)):
            gunes_enerjisi(o, -3.2 + i * 2.6 if mx > 0 else 3.2 - i * 2.6, H, 1.0 + 1.2 * (i % 2), 0.0)
        if T.get("depo", True):
            su_deposu(o, mx - 0.5, H + 2.5, 2.4, ["mavi", "beyaz", "siyah"][int(o.rng.integers(3))])
        baca(o, -W / 2 + 0.6, H, -1.6, 1.5); anten(o, W / 2 - 1.0, H, -2.6)
        if not o.uzak:
            for i in range(3):
                q = Yuz(o, (-3.6 + i * 1.5, H, -3.0 - ck * 0.5), (0, 0, -1), 1); q.canak(0, 0.55)
    elif c in ("kirma", "besik"):
        ch = kirma_cati(o, -W / 2, W / 2, z0, ARKA, H, egim=T.get("egim", 0.42), sacak=T.get("sacak", 0.5), besik=c == "besik", kat=T.get("catikat", "kiremit"))
        if c == "besik":
            for (s, x) in ((-1, -W / 2), (1, W / 2)):
                m = (z0 + ARKA) / 2; d = (ARKA - z0) / 2; hh = ch * d / (d + T.get("sacak", 0.5))
                P = [v3(x, H - 0.02, z0), v3(x, H - 0.02, ARKA), v3(x, H + hh, m)]; U = [(z0, 0), (ARKA, 0), (m, hh)]
                if s > 0:
                    P, U = [P[1], P[0], P[2]], [U[1], U[0], U[2]]
                o.dort(P, U, *ana)
        m = (z0 + ARKA) / 2
        baca(o, -W * 0.22, H + ch * 0.5, m + 1.0, 1.5); anten(o, W * 0.16, H + ch * 0.85, m)
        if T.get("gunes", 1):
            gunes_enerjisi(o, W * 0.2, H + ch * 0.42, m + 2.2)
    o.engel.append([-W / 2, 0, ON, W / 2, zh, ARKA])
    en = ck
    for b in (T["on"] if not isinstance(T["on"][0], list) else sum(T["on"], [])):
        if b[0] == "b":
            en = max(en, ck + (b[4] if len(b) > 4 else 1.15))
    o.engel.append([-W / 2, zh - 0.2, ON - en, W / 2, H + 1, ARKA])
    return H


# ---------- Tarifler ----------
PVC = {"ton": "dograma"}
APT = {
    # bitişik düzen, altı dükkân
    "apt_a": dict(kat=5, cikma=0.75, ana=("siva", "ana"), zem=("granit", ""), giris=0.0, girw=1.3, dukkan=[(-4.75, -1.0, dict(kapi="sag")), (1.0, 4.75, dict(kapi="sol", tente=True))],
                  on=[("P", -3.6, 1.7), ("b", 0.0, 3.2, "demir", 0.95), ("P", 3.6, 1.7)], bant=[(-2.35, -1.95), (1.95, 2.35)], kusak=False, gunes=3),
    "apt_b": dict(kat=4, cikma=0.0, ana=("btb", "ana"), zem=("mermer", ""), giris=4.0, dukkan=[(-4.75, 2.9, dict(kapi="orta", tente=True))], yanduvar=("siva", "kirik"), arkaduvar=("siva", "kirik"),
                  on=[("b", -2.55, 4.4, "dolu", 1.1), ("p", 1.3, 1.3), ("p", 3.7, 1.3)], bton="ikinci", kusak=False, gunes=2, kule=-2.2),
    "apt_c": dict(kat=6, cikma=0.9, ana=("siva", "ana"), zem=("kompozit", "koyu"), giris=-4.0, dukkan=[(-2.95, 0.75, dict(kapi="sol")), (1.05, 4.75, dict(kapi="sag"))], bkat="kompozit", bton="ikinci",
                  on=[("b", -2.9, 3.6, "camli", 0.75), ("P", 0.75, 2.2), ("p", 3.7, 1.4)], bant=[(2.05, 2.55)], gunes=2, pen=dict(ton="koyu")),
    "apt_d": dict(kat=2, cikma=0.0, zh=3.6, ana=("eski_siva", "ana"), zem=("eski_siva", "ikinci"), giris=0.0, girtur="ahsap", girkat="kesme_tas", dukkan=[(-4.5, -1.15, dict(kapi="orta", taban="ahsap", cerceve="ahsap", cton="", tente=True)), (1.15, 4.5, dict(kapi="orta", taban="ahsap", cerceve="ahsap", cton="", kepenk=True))],
                  on=[("p", -3.4, 1.05), ("b", 0.0, 2.6, "ferforje", 0.9), ("p", 3.4, 1.05)], pen=dict(sove=0.13, ton="kirik", dp=0.18), cati="kirma", gunes=1, kusak=True, arkaduvar=("cimento", ""), yanduvar=("cimento", ""), klima=0.35),
    "apt_e": dict(kat=5, cikma=0.6, ana=("tugla", ""), zem=("beton", ""), giris=3.9, dukkan=[(-4.75, -1.2, dict(kapi="sag")), (-0.9, 2.8, dict(kapi="sol", kepenk=2))], bkat="siva", bton="kirik", kusak=True,
                  on=[("P", -3.5, 1.8), ("p", -0.95, 1.2), ("b", 2.75, 3.8, "yarim", 1.05)], yanduvar=("cimento", ""), arkaduvar=("siva", "kirik"), gunes=2, kule=-2.4),
    "apt_f": dict(kat=3, cikma=0.8, ana=("sirli", "ana"), zem=("traverten", ""), giris=-3.9, dukkan=[(-2.85, 4.75, dict(kapi="orta"))], on=[("P", -3.5, 1.8), ("P", 0.0, 2.4), ("P", 3.5, 1.8)], bant=[],
                  yanduvar=("siva", "ana"), arkaduvar=("siva", "ana"), cati="kirma", egim=0.36, gunes=1, klima=0.5),
    # yalnız konut
    "apt_g": dict(kat=5, cikma=0.0, zh=3.1, ana=("siva", "ana"), zem=("siva", "ikinci"), giris=0.0, on=[("b", -3.1, 3.2, "demir", 1.15), ("w", 0.0, 0.7), ("b", 3.1, 3.2, "camli", 1.15)], zpen=[("s", -3.2, 1.6), ("s", 3.2, 1.6)],
                  bant=[(-0.75, 0.75)], gunes=3, girh=2.35),
    "apt_h": dict(kat=3, cikma=0.0, zh=3.0, ana=("kaba_siva", "ana"), zem=("kesme_tas", ""), giris=-3.6, on=[("p", -3.6, 1.2), ("b", 1.1, 5.2, "dolu", 1.2)], zpen=[("s", -0.6, 1.3), ("s", 2.8, 1.6)], cati="kirma", gunes=1, girh=2.35, bton="ana"),
    "apt_i": dict(kat=4, cikma=0.7, zh=3.2, ana=("siva", "ana"), zem=("tugla", ""), giris=3.4, on=[("p", -3.9, 1.1), ("b", -0.6, 3.6, "camli", 0.8), ("p", 3.4, 1.5)], zpen=[("s", -3.2, 1.5), ("s", -0.4, 1.5)], bant=[(1.45, 2.0)], gunes=2, kule=-2.0, girh=2.4),
    # eski mahalle
    "ev_a": dict(kat=2, zh=3.1, kh=2.9, cikma=0.7, ana=("yali", "ana"), zem=("moloz", "bej"), giris=0.0, girtur="ahsap", girkat="ahsap", aptad=False, on=[("p", -3.7, 0.95), ("p", -1.9, 0.95), ("p", 0, 0.95), ("p", 1.9, 0.95), ("p", 3.7, 0.95)],
                 zpen=[("s", -3.0, 1.0), ("s", 3.0, 1.0)], pen=dict(sove=0.12, sove_kat="boya", ton="kirik", kanat=2, ickat="boya", icton="kirik"), cati="kirma", sacak=0.7, gunes=0, yanduvar=("yali", "ana"), arkaduvar=("yali", "ana"), girh=2.4, klima=0.1, canak=0.1, olukon=False),
    "ev_b": dict(kat=1, zh=3.3, kh=2.9, ana=("moloz", ""), zem=("moloz", ""), giris=-1.4, girtur="ahsap", girkat="kesme_tas", aptad=False, on=[("p", -3.4, 1.0), ("b", 0.2, 2.4, "ferforje", 0.9), ("p", 3.4, 1.0)],
                 zpen=[("s", -3.7, 1.0), ("s", 1.2, 1.0), ("s", 3.6, 1.0)], pen=dict(sove=0.12, sove_kat="kesme_tas", ton="kapi", kanat=2, panjur=True), cati="kirma", gunes=1, girh=2.4, klima=0.0, canak=0.1, olukon=False, bkat="kesme_tas", bton=""),
    "ev_c": dict(kat=2, zh=3.0, kh=2.8, cikma=0.0, ana=("eski_siva", "ana"), zem=("eski_siva", "ikinci"), giris=3.6, girtur="ahsap", girkat="siva", aptad=False, on=[("p", -3.5, 1.1), ("p", -0.9, 1.1), ("b", 2.7, 2.6, "ferforje", 0.85)],
                 zpen=[("s", -3.4, 1.2), ("s", -0.6, 1.2)], pen=dict(sove=0.10, ton="kirik", panjur=True), cati="besik", gunes=1, girh=2.35, yanduvar=("kaba_siva", "ana"), arkaduvar=("cimento", ""), olukon=False),
    # iş yerleri
    "is_a": dict(kat=3, zh=4.0, kh=3.2, camh=3.0, cikma=0.0, ana=("traverten", ""), zem=("granit", ""), giris=4.1, dukkan=[(-4.75, -1.0, dict(kapi="sag")), (-0.7, 3.0, dict(kapi="sag"))], on=[("o", -3.3, 2.7), ("o", 0.0, 2.7), ("o", 3.3, 2.7)],
                 pen=dict(tur="ofis", ton="koyu", kanat=3, denizlik=False, ickat="traverten", icton=""), kusak=False, gunes=0, klima=0.0, canak=0.0, yanduvar=("siva", "bej"), arkaduvar=("siva", "bej"), aptad=False),
    "is_b": dict(kat=4, zh=3.9, kh=3.1, cikma=0.5, ana=("kompozit", "ikinci"), zem=("kompozit", "koyu"), giris=-4.1, dukkan=[(-3.05, 4.75, dict(kapi="orta"))], on=[("o", 0.0, 9.2, (0.55, 2.2))], pen=dict(tur="ofis", ton="koyu", kanat=8, denizlik=False, ickat="kompozit", icton="koyu", ustcam=0.6),
                 gunes=0, klima=0.0, canak=0.0, yanduvar=("siva", "gri"), arkaduvar=("siva", "gri"), aptad=False, parapet=("kompozit", "ikinci")),
    # yüksek site bloğu
    "blok_a": dict(kat=9, zh=3.2, cikma=0.0, ana=("siva", "ana"), zem=("siva", "ikinci"), giris=0.0, on=[("b", -3.1, 3.4, "yarim", 1.2), ("w", 0.0, 0.9), ("b", 3.1, 3.4, "yarim", 1.2)], zpen=[("s", -3.2, 1.6), ("s", 3.2, 1.6)], bant=[(-0.95, 0.95)], gunes=3, girh=2.4, klima=0.2),
    "blok_b": dict(kat=8, zh=3.2, cikma=0.0, ana=("siva", "ana"), zem=("kesme_tas", ""), giris=2.6, on=[("P", -3.6, 1.7), ("b", 0.0, 3.2, "camli", 1.1), ("P", 3.6, 1.7)], zpen=[("s", -3.4, 1.6), ("s", -0.4, 1.6)], bant=[(-4.85, -4.6), (4.6, 4.85), (-2.6, -1.75), (1.75, 2.6)], gunes=3, girh=2.4, klima=0.3),
}
# özel yerler (20 m olanlar iki karo)
OZEL = {
    "oz_buro": dict(resmi=(3.42, 4.4, 0.14), W=20.0, kat=3, zh=4.0, kh=3.3, cikma=0.0, ana=("traverten", ""), zem=("kesme_tas", ""), giris=0.0, girw=3.2, girh=2.9, girkat="granit", aptad=False, on=[("o", u, 1.9) for u in (-8.2, -5.5, -2.8, 0.0, 2.8, 5.5, 8.2)],
                    zpen=[("s", u, 1.7) for u in (-8.2, -5.5, -3.2, 3.2, 5.5, 8.2)], pen=dict(tur="ofis", ton="koyu", dp=0.28, sove=0.14, sove_kat="kesme_tas", ickat="kesme_tas", icton=""), kusak=True, gunes=0, klima=0.0, canak=0.0, zdemir=False,
                    arka=[("o", u, 1.7) for u in (-8, -5, -2, 2, 5, 8)], yanduvar=("traverten", ""), arkaduvar=("siva", "bej"), parapet=("kesme_tas", "")),
    "oz_hastane": dict(resmi=(3.4, 4.8, 0.14), W=20.0, kat=4, zh=4.0, kh=3.2, ana=("kompozit", "beyaz"), zem=("kompozit", "gri"), giris=0.0, girw=4.4, girh=2.9, girkat="kompozit", aptad=False, on=[("o", u, 2.3, (0.8, 1.7)) for u in (-8.3, -5.5, -2.75, 0, 2.75, 5.5, 8.3)],
                       dukkan=[], zpen=[("s", u, 2.0) for u in (-8.2, -5.4, 5.4, 8.2)], pen=dict(tur="ofis", ton="beyaz", ickat="kompozit", icton="gri"), zdemir=False, gunes=0, klima=0.0, canak=0.0, arka=[("o", u, 2.0) for u in (-8, -5, -2, 2, 5, 8)], yanduvar=("siva", "beyaz"), arkaduvar=("siva", "beyaz"), parapet=("kompozit", "kirmizi")),
    "oz_okul": dict(resmi=(3.28, 4.4, 0.14), W=20.0, kat=2, zh=3.8, kh=3.4, ana=("siva", "ana"), zem=("siva", "ikinci"), giris=0.0, girw=3.0, girh=2.8, girkat="mermer", aptad=False, on=[("o", u, 2.4, (0.95, 1.9)) for u in (-8.3, -5.4, -2.6, 0.2, 2.9, 5.6, 8.4)], zpen=[("s", u, 2.2) for u in (-8.2, -5.4, -3.0, 3.0, 5.4, 8.2)],
                    pen=dict(tur="okul", ton="beyaz", kanat=3), zdemir=False, kusak=True, cati="kirma", gunes=0, klima=0.0, canak=0.0, arka=[("o", u, 2.4) for u in (-8, -5, -2, 2, 5, 8)]),
    "oz_belediye": dict(resmi=(3.36, 2.5, 0.8), kat=2, zh=4.0, kh=3.6, ana=("kesme_tas", ""), zem=("kesme_tas", "bej"), giris=0.0, girw=2.0, girh=2.9, girtur="ahsap", girkat="mermer", aptad=False, on=[("o", -3.5, 1.3, (0.7, 2.2)), ("b", 0.0, 3.2, "ferforje", 1.0), ("o", 3.5, 1.3, (0.7, 2.2))], zpen=[("s", -3.4, 1.4), ("s", 3.4, 1.4)],
                        pen=dict(tur="ofis", ton="kahve", dp=0.3, sove=0.16, sove_kat="mermer", ickat="kesme_tas", icton=""), kusak=True, zdemir=False, cati="kirma", egim=0.38, gunes=0, klima=0.0, canak=0.0, bkat="mermer", bton="", olukon=False),
    "oz_otel": dict(resmi=(3.28, 2.7, 0.8), kat=6, zh=4.0, kh=2.95, cikma=0.0, ana=("siva", "ana"), zem=("granit", ""), giris=0.0, girw=2.4, girh=2.8, girkat="granit", aptad=False, on=[("b", -3.25, 3.0, "demir", 1.1), ("b", 0.0, 3.0, "demir", 1.1), ("b", 3.25, 3.0, "demir", 1.1)], bant=[(-1.68, -1.56), (1.56, 1.68)], dukkan=[(-4.75, -1.6, dict(tabela=False)), (1.6, 4.75, dict(tabela=False, kapi="sol"))], pen=dict(ton="koyu"), gunes=0, klima=0.0, canak=0.0, bton="kirik"),
}


def firin(o):
    """Kalkan Fırını: iki katlı eski taş-sıva dükkân; geniş vitrin, ortada ahşap kapı, yeşil tente, tuğla baca."""
    T = dict(kat=1, zh=3.9, kh=3.0, camh=2.75, ana=("kaba_siva", "ana"), zem=("kesme_tas", ""), dukkan=[], on=[("p", -3.2, 1.1), ("p", 0.0, 1.1), ("p", 3.2, 1.1)], pen=dict(sove=0.13, sove_kat="kesme_tas", ton="yesil", dp=0.2, panjur=False), cati="kirma", gunes=1, klima=0.0, canak=0.0,
             yanduvar=("kaba_siva", "ana"), arkaduvar=("tugla", ""), zpen=[], aptad=False, olukon=False)
    T["dukkan"] = [(-4.4, -0.95, dict(kapi="yok", taban="ahsap", cerceve="ahsap", cton="", tente=True, tabela=False)), (0.95, 4.4, dict(kapi="yok", taban="ahsap", cerceve="ahsap", cton="", tente=True, tabela=False))]
    T["giris"], T["girw"], T["girh"], T["girtur"], T["girkat"] = 0.0, 1.3, 2.55, "ahsap", "kesme_tas"
    H = apartman(o, T)
    f = Yuz(o, (0, 0, ON), (0, 0, -1), 10)
    f.kutu(-2.7, 2.7, 3.12, 3.80, 0.05, 0.17, "ahsap", "", yuzler="ousga")
    f.dort(-2.6, 2.6, 3.17, 3.75, 0.18, "tabela", "", 1, uv=[(0, 1), (1, 1), (1, 0), (0, 0)])
    baca(o, 3.2, H + 0.3, 2.6, 2.6)
    if not o.uzak:
        for x in (-2.3, 2.3):  # pirinç lambalar
            o.boru([f.p(x, 3.86, 0.05), f.p(x, 4.0, 0.35), f.p(x, 3.92, 0.45)], 0.015, "boya", "siyah", 5)
            o.silindir(f.p(x, 3.80, 0.45), 0.12, 0.12, "boya", "siyah", 10, r2=0.03)
    return H


def kahve(o):
    """Liman kahvesi: tek katlı ahşap kaplama, geniş cam, önünde ahşap gölgelik."""
    T = dict(kat=0, zh=3.5, camh=2.6, ana=("yali", "ana"), zem=("yali", "ana"), dukkan=[(-4.5, -0.9, dict(kapi="sag", taban="ahsap", cerceve="ahsap", cton="", tabela=False)), (0.9, 4.5, dict(kapi="sol", taban="ahsap", cerceve="ahsap", cton="", tabela=False))], on=[("p", 0, 1)], cati="besik", gunes=0, pen=dict(ton="kirik"), yanduvar=("yali", "ana"), arkaduvar=("yali", "ana"), olukon=False)
    H = apartman(o, T)
    f = Yuz(o, (0, 0, ON), (0, 0, -1), 10)
    f.kutu(-2.2, 2.2, 2.72, 3.3, 0.02, 0.1, "ahsap", "", yuzler="ousga")
    f.dort(-2.1, 2.1, 2.76, 3.26, 0.11, "tabela", "", 1, uv=[(0, 1), (1, 1), (1, 0), (0, 0)])
    return H


def atolye(o, tur):
    """Sanayi: tek katlı oluklu sac atölye (kepenkli) ya da betonarme depo."""
    W, H = 10.0, 5.2 if tur == 0 else 6.4
    ana = ("oluklu", "ana") if tur == 0 else ("cimento", "")
    for (n, t, g, on) in (((0, 0, -1), (0, 0, ON), W, True), ((0, 0, 1), (0, 0, ARKA), W, False), ((-1, 0, 0), (-W / 2, 0, .3), 8.2, False), ((1, 0, 0), (W / 2, 0, .3), 8.2, False)):
        f = Yuz(o, t, n, g); f.alan(H)
        if on:
            B = [(-4.3, 0.6, 0, 3.6), (1.6, 2.6, 0, 2.2), (3.0, 4.6, 1.2, 2.4)]
            f.duvar(-g / 2, g / 2, 0, 1.0 if tur == 0 else H, *(("beton", "") if tur == 0 else ana), bosluk=B)
            if tur == 0:
                f.duvar(-g / 2, g / 2, 1.0, H, *ana, bosluk=B)
            if o.uzak:
                f.dort(-4.3, 0.6, 0, 3.6, 0.03, "kepenk", "tente", 1)
            else:
                f.kutu(-4.3, 0.6, 0, 3.6, -0.3, -0.12, "kepenk", "tente", 1, yuzler="o")
                o.dort([f.p(-4.3, 3.6, 0), f.p(.6, 3.6, 0), f.p(.6, 3.6, -.12), f.p(-4.3, 3.6, -.12)][::-1], [(0, 0), (5, 0), (5, .1), (0, .1)], "celik", "gri")
                for (a, s) in ((-4.3, 1), (0.6, -1)):
                    f.kutu(a - 0.1, a + 0.1, 0, 3.7, -0.1, 0.06, "celik", "gri", yuzler="osgu")
                f.kutu(1.6, 2.6, 0, 2.2, -0.2, -0.1, "boya", "kapi", yuzler="o")
            f.pencere(3.0, 4.6, 1.2, 2.4, kanat=3, tur="ofis", icton="gri", ton="gri")
            f.kutu(-4.3, 0.6, 3.85, 4.75, 0, 0.12, "celik", "gri", yuzler="usga"); f.dort(-4.3, 0.6, 3.85, 4.75, 0.12, "tabela", "", 1, uv=[(0, 1), (1, 1), (1, 0), (0, 0)])
            if not o.uzak:
                f.oluk(4.85, 0, H - .1)
        else:
            f.duvar(-g / 2, g / 2, 0, H, *(ana if tur == 0 else ("tugla", "")))
    if tur == 0:
        ch = kirma_cati(o, -W / 2, W / 2, ON, ARKA, H, egim=0.22, sacak=0.25, kat="oluklu", besik=True)
        for (s, x) in ((-1, -W / 2), (1, W / 2)):
            P = [v3(x, H - 0.02, ON), v3(x, H - 0.02, ARKA), v3(x, H + ch * 0.94, .3)]; U = [(ON, 0), (ARKA, 0), (.3, ch)]
            if s > 0:
                P, U = [P[1], P[0], P[2]], [U[1], U[0], U[2]]
            o.dort(P, U, *ana)
        if not o.uzak:
            for x in (-2.5, 2.0):
                o.silindir((x, H + ch - 0.1, .3), 0.28, 0.45, "celik", "gri", 10); o.kure((x, H + ch + 0.35, .3), 0.36, "celik", "", 8, 0.7, 0.0)
    else:
        teras(o, -W / 2, W / 2, ON, ARKA, H, "cimento", "")
    o.engel.append([-W / 2, 0, ON, W / 2, H, ARKA])
    return H


def insaat(o):
    """Bitmemiş apartman: betonarme iskelet, alt katları tuğla örülü, üstünde demir filizleri."""
    W, kh, kat = 10.0, 3.0, 4
    x = [-4.75, -1.6, 1.6, 4.75]; z = [ON + .25, .3, ARKA - .25]
    H = kat * kh + 0.6
    f = Yuz(o, (0, 0, ON), (0, 0, -1), W)
    for k in range(kat + 1):
        y = 0.45 + k * kh
        f.kutu(-W / 2, W / 2, y - 0.3, y, -(ARKA - ON), 0.0, "beton", "", yuzler="ousgka")
    for a in x:
        for b in z:
            q = Yuz(o, (a, 0, b - .22), (0, 0, -1), 1); q.kutu(-.22, .22, 0, H - .15, -.44, 0, "beton", "", yuzler="osgk")
            if not o.uzak:
                for (i, j) in ((-.14, .08), (.14, .08), (-.14, .36), (.14, .36)):
                    o.boru([(a + i, H - .15, b - .22 + j), (a + i + .02, H + .75, b - .22 + j)], .012, "pas", "", 3)
    for k in range(2):
        y = 0.45 + k * kh
        for (a, b, w) in ((-4.5, -1.8, 1.3), (1.8, 4.5, 1.3), (-1.4, 1.4, 1.6)):
            m = (a + b) / 2
            f.duvar(a, b, y, y + kh - .3, "tugla", "", bosluk=[(m - w / 2, m + w / 2, y + .9, y + 2.2)], d=-.1)
            r = Yuz(o, (0, 0, ARKA), (0, 0, 1), W); r.duvar(a, b, y, y + kh - .3, "tugla", "", bosluk=[(m - w / 2, m + w / 2, y + .9, y + 2.2)], d=-.1)
        for (s, xx) in ((-1, -W / 2), (1, W / 2)):
            q = Yuz(o, (xx, 0, .3), (s, 0, 0), 8.2); q.duvar(-4.0, 4.0, y, y + kh - .3, "tugla", "", d=-.12)
    if not o.uzak:
        for i in range(9):  # iskele direkleri
            u = -4.9 + i * 1.22
            o.boru([f.p(u, 0, 1.0), f.p(u, 3.0 + kh * 2, 1.0)], .024, "celik", "gri", 5)
        for y in (2.0, 4.0, 6.0, 8.0):
            o.boru([f.p(-4.95, y, 1.0), f.p(4.95, y, 1.0)], .022, "celik", "gri", 5)
            f.kutu(-4.95, 4.95, y - .06, y - .02, .35, .95, "kalas", "", yuzler="ousga")
    o.engel.append([-W / 2, 0, ON, W / 2, H, ARKA])
    return H


def villa(o):
    """Bahçeli iki katlı ev; ortada durur, çevresi bahçe."""
    W, zh, kh = 7.6, 3.1, 2.9
    H = zh + kh; a0, a1 = -2.6, 3.0
    T = dict(pen=dict(sove=0.10, ton="kirik"), bkat="siva", bton="kirik", klima=0.2, canak=0.1)
    for (n, t, g, alt, ust) in (((0, 0, -1), (0, 0, a0), W, [("P", -2.2, 1.8), ("k", 0.9, 1.2), ("p", 2.8, 0.9)], [("p", -2.4, 1.2), ("b", 1.2, 3.6, "demir", 1.2)]), ((0, 0, 1), (0, 0, a1), W, [("P", 0, 2.0), ("w", -2.5, .6)], [("p", -2, 1.2), ("p", 2, 1.2)]),
                                ((-1, 0, 0), (-W / 2, 0, .2), 5.6, [("p", 0, 1.4)], [("p", 0, 1.2)]), ((1, 0, 0), (W / 2, 0, .2), 5.6, [("p", 0, 1.4)], [("w", 0, .7)])):
        f = Yuz(o, t, n, g); f.alan(H + .3)
        f.duvar(-g / 2, g / 2, 0, .35, "moloz", "bej")
        kat_cephesi(f, .35, zh - .35, g, alt, T, ana=("siva", "ana")); kat_cephesi(f, zh, kh, g, ust, T, ana=("siva", "ana"))
        if n[2] == -1:
            f.kutu(.1, 1.7, 0, .17, 0, .9, "mermer", ""); f.kutu(.1, 1.7, .17, .34, 0, .5, "mermer", "")
    ch = kirma_cati(o, -W / 2, W / 2, a0, a1, H, egim=.45, sacak=.55)
    baca(o, -1.6, H + ch * .5, 1.0, 1.3); gunes_enerjisi(o, 1.4, H + ch * .42, 1.7)
    o.engel.append([-W / 2, 0, a0, W / 2, H + 1, a1])
    return H


YAPILAR = {**{k: (lambda o, T=T: apartman(o, T)) for k, T in {**APT, **OZEL}.items()}, "oz_firin": firin, "oz_kahve": kahve,
           "atolye_a": lambda o: atolye(o, 0), "atolye_b": lambda o: atolye(o, 1), "insaat": insaat, "villa": villa}


if __name__ == "__main__":
    import subprocess, tempfile, time
    from PIL import Image
    hizli = "--hizli" in sys.argv
    adlar = [a for a in sys.argv[1:] if not a.startswith("--")] or list(YAPILAR)
    hedef = os.path.join(KOK, "assets", "yapi")
    os.makedirs(hedef, exist_ok=True)
    for ad in adlar:
        t0 = time.time()
        sonuc = []
        for uzak in (False, True):
            o = Orgu(); o.uzak = uzak; o.rng = np.random.default_rng(sum(map(ord, ad)) * 7)
            H = YAPILAR[ad](o); sonuc.append(o)
        yakin, uz = sonuc
        gen = max(p[0] for p in yakin.y["duvar"]["p"]) - min(p[0] for p in yakin.y["duvar"]["p"])
        boy = 512 if hizli else (1024 if gen < 14 else 1448 // 8 * 8)
        if "--geo" in sys.argv:
            yer, px = adalari_diz(yakin, boy); ao = np.ones((boy, boy), np.float32) * .8
        else:
            ao, dolu, yer, px = pisir(yakin, ad, boy, 24 if hizli else 64)
            ao = yumusat(ao, dolu, yakin.ada, yer, px, 1 if not hizli else 1)
        yu, pu = adalari_diz(uz, 256)
        # uzak kopya kendi küçük haritasını kullanmaz: köşe renginin a kanalı yerine sabit ışık; duvar adası yakındakinden okunur
        n_ana = [i for i, a in enumerate(yakin.ada) if a[0] * a[1] > 20]
        u_ana = [i for i, a in enumerate(uz.ada) if a[0] * a[1] > 20]
        yu2, pu2 = [None] * len(uz.ada), [(1, 1)] * len(uz.ada)
        for i in u_ana:  # aynı ölçülü ilk yakın ada
            for j in n_ana:
                if abs(yakin.ada[j][0] - uz.ada[i][0]) < .02 and abs(yakin.ada[j][1] - uz.ada[i][1]) < .02:
                    yu2[i], pu2[i] = yer[j], px[j]; n_ana.remove(j); break
        ao[:2, :2] = 0.72
        glb_yaz(f"{hedef}/{ad}.glb", [("yakin", yakin, yer, px), ("uzak", uz, yu2, pu2)], boy)
        g = (np.clip(ao[::-1], 0, 1.0) * 255).astype(np.uint8)
        Image.fromarray(g).save(f"{hedef}/{ad}_ao.webp", quality=90, method=4)
        js = os.path.join(hedef, "parca", ad + ".json"); os.makedirs(os.path.dirname(js), exist_ok=True)
        json.dump({"H": round(H, 2), "W": round(gen, 2), "engel": [[round(float(x), 2) for x in e] for e in yakin.engel]}, open(js, "w"))
        print("YAPI %s yakin %d uzak %d ucgen, %.0fs" % (ad, ucgen(yakin), ucgen(uz), time.time() - t0), flush=True)
    P = os.path.join(hedef, "parca")
    json.dump({f[:-5]: json.load(open(os.path.join(P, f))) for f in sorted(os.listdir(P))}, open(f"{hedef}/yapilar.json", "w"), separators=(",", ":"))
