"""Odaları kurar, ışıklarını pişirir ve assets/oda içine yazar.

Blender'ın Python modülüyle: MOBILYA=/tmp/mob python tools/blender/oda_uret.py firin ofis ... [--hizli]
Yöntem ve koordinatlar: odalib.py
"""
import math, os, sys
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from odalib import *
import odalib as L

PI = math.pi
HIZLI = "--hizli" in sys.argv


def tavan(hw, hd, h, mal):
    g("tavan")
    yuzey([(-hw, hd, h), (hw, hd, h), (hw, -hd, h), (-hw, -hd, h)], mal, yogunluk=0.5)
    g("sabit")


def zemin(hw, hd, mal, x0=None):
    s = L._mal[mal]["olcek"]
    k = [(-hw, -hd, 0), (hw, -hd, 0), (hw, hd, 0), (-hw, hd, 0)]
    yuzey(k, mal, uv=[(x / s, y / s) for x, y, _ in k], yogunluk=1.25)


def saat(konum, don, r=0.17):
    M = Matrix.Rotation(don, 4, "Z") @ Matrix.Rotation(PI / 2, 4, "X")
    donel([(r + 0.012, 0), (r + 0.012, 0.035), (r, 0.042), (r, 0.03)], konum, "plastik_siyah", 28, dondur=M)
    resim("saat")
    q = Matrix.Translation(Vector(konum)) @ Matrix.Rotation(don, 4, "Z")
    bm = bmesh.new()
    c = [bm.verts.new((r * math.sin(i * PI / 14), -0.03, r * math.cos(i * PI / 14))) for i in range(28)]
    f = bm.faces.new(c)
    if f.normal.y > 0:
        f.normal_flip()
    bm.normal_update()
    if f.normal.y > 0:
        f.normal_flip()
    ob = ekle(bm, "resim_saat", uv=False, duz=True)
    ob.matrix_world = q
    l = ob.data.uv_layers.new(name="UVMap")
    for p in ob.data.polygons:
        for li in p.loop_indices:
            v = ob.data.vertices[ob.data.loops[li].vertex_index].co
            l.data[li].uv = (0.5 + v.x / r / 2, 0.5 + v.z / r / 2)


def cerceve(konum, don, gen, yuk, ad, mal="ceviz_koyu", kal=0.03, paspartu=None):
    """konum: alt orta. Çerçeveli resim."""
    M = Matrix.Translation(Vector(konum)) @ Matrix.Rotation(don, 4, "Z")
    for x, z, w, h in ((0, 0, gen, kal), (0, yuk - kal, gen, kal), (-gen / 2 + kal / 2, 0, kal, yuk), (gen / 2 - kal / 2, 0, kal, yuk)):
        kutu((w, 0.025, h), M @ Vector((x, -0.0125, z)), mal, don=don, pah=0.004)
    resim(ad)
    levha(gen - 2 * kal + 0.004, yuk - 2 * kal + 0.004, M @ Vector((0, -0.012, kal)), "resim_" + ad, don)


def afis(konum, don, gen, yuk, ad):
    resim(ad)
    M = Matrix.Rotation(don, 4, "Z") @ Vector((0, -0.004, 0))
    levha(gen, yuk, Vector(konum) + M, "resim_" + ad, don)


def cuval(konum, don=0.0, boy=(0.62, 0.40, 0.24), mal="cuval", dondur=None):
    bm = bmesh.new()
    bmesh.ops.create_cube(bm, size=2.0)
    bmesh.ops.subdivide_edges(bm, edges=bm.edges[:], cuts=5, use_grid_fill=True)
    s = L.rasgele.random() * 9
    for v in bm.verts:
        x, y, z = v.co
        k = (1 - abs(x) ** 6 * 0.35) * (1 - abs(y) ** 5 * 0.30)
        zz = z * k * (1 - 0.25 * (abs(x) ** 4 + abs(y) ** 4))
        yy = y * (1 - 0.10 * abs(x) ** 3 - 0.18 * abs(z) ** 3)
        xx = x * (1 - 0.10 * abs(z) ** 3)
        w = 0.05 * math.sin(4.1 * x + s) * math.cos(3.7 * y + s * 2) + 0.03 * math.sin(9 * x * y + s)
        v.co = Vector((xx * boy[0] / 2, yy * boy[1] / 2, (zz + w * (abs(z) > 0.6)) * boy[2] / 2 + boy[2] / 2))
    return ekle(bm, mal, konum, don, dondur=dondur)


def ekmek(konum, don=0.0, boy=0.30, r=0.058, mal="ekmek", kesit=9, dondur=None):
    n = 6
    prof = [(r * math.sin(PI * i / n) ** 0.72 if 0 < i < n else 0.0, -boy / 2 * math.cos(PI * i / n)) for i in range(n + 1)]
    M = Matrix.Translation((0, 0, r * 0.72)) @ Matrix.Scale(0.78, 4, (0, 0, 1)) @ Matrix.Rotation(PI / 2, 4, "Y")
    if dondur is not None:
        M = dondur @ M
    return donel(prof, konum, mal, kesit, dondur=M, don=don)


def yuvarlak_ekmek(konum, r=0.11, mal="ekmek"):
    donel([(r * 0.7, 0), (r, 0.035), (r * 0.92, 0.07), (r * 0.55, 0.10), (0, 0.108)], konum, mal, 14)


def simit(konum, don=0.0, R=0.062, r=0.017, dondur=None):
    boru([(R * math.cos(2 * PI * i / 12), R * math.sin(2 * PI * i / 12), r) for i in range(12)], r, "simit", 6, konum, don, kapali=True)


def tepsi(konum, gen=0.55, der=0.38, don=0.0, mal="celik_mat"):
    kutu((gen, der, 0.008), konum, mal, don, pah=0.002)
    M = Matrix.Rotation(don, 4, "Z")
    for x, y, w, d in ((0, der / 2, gen, 0.008), (0, -der / 2, gen, 0.008), (gen / 2, 0, 0.008, der), (-gen / 2, 0, 0.008, der)):
        q = M @ Vector((x, y, 0))
        kutu((w, d, 0.026), (konum[0] + q.x, konum[1] + q.y, konum[2]), mal, don, pah=0.002)


def yangin_tupu(konum):
    x, y, z = konum
    donel([(0.0, 0), (0.07, 0), (0.075, 0.02), (0.075, 0.40), (0.05, 0.46), (0.02, 0.48), (0.02, 0.52)], konum, "kirmizi_boya", 16)
    kutu((0.05, 0.12, 0.03), (x, y - 0.02, z + 0.52), "plastik_siyah")
    boru([(x + 0.02, y, z + 0.53), (x + 0.10, y, z + 0.48), (x + 0.095, y, z + 0.25), (x + 0.085, y, z + 0.12)], 0.011, "plastik_siyah", 6)


def cop_kovasi(x, y, r=0.16, h=0.36, mal="plastik_gri"):
    donel([(0, 0.004), (r * 0.8, 0.004), (r * 0.8, 0.0), (r, h), (r + 0.012, h), (r + 0.012, h + 0.012), (r - 0.012, h), (r * 0.76, 0.02), (0, 0.02)], (x, y, 0), mal, 20)


def cay_bardagi(konum, dolu=True):
    donel([(0, 0.004), (0.045, 0.004), (0.052, 0.012), (0.05, 0.014), (0, 0.010)], konum, "porselen", 16)
    donel([(0.018, 0.012), (0.024, 0.03), (0.018, 0.055), (0.026, 0.088)], konum, "cay" if dolu else "cam_kalin", 12)


def kagitlar(x, y, z, adet, ad="tutanak", yay=0.06):
    resim(ad)
    for i in range(adet):
        yatay(0.21, 0.297, (x + L.rasgele.uniform(-yay, yay), y + L.rasgele.uniform(-yay, yay), z + 0.0015 * (i + 1)), "resim_" + ad, L.rasgele.uniform(-0.5, 0.5))


def bilgisayar(x, y, z, don=0.0, ekran="ekran"):
    """don=0: ekran +y'ye (masanın arkasında oturana) bakar... kullanan kişi -yön tarafındadır."""
    malz("resim_" + ekran, "resim_" + ekran, ton="#FFFFFF", tur="ekran", isik=1.0)
    M = Matrix.Translation((x, y, z)) @ Matrix.Rotation(don, 4, "Z")
    def p(a, b, c): return M @ Vector((a, b, c))
    kutu((0.55, 0.028, 0.335), p(0, 0, 0.12), "plastik_siyah", don, pah=0.006)
    kutu((0.30, 0.03, 0.20), p(0, 0.025, 0.18), "plastik_siyah", don, pah=0.01)
    levha(0.53, 0.30, p(0, -0.0148, 0.14), "resim_" + ekran, don)
    kutu((0.05, 0.03, 0.18), p(0, 0.045, 0.01), "plastik_siyah", don)
    kutu((0.24, 0.17, 0.012), p(0, 0.03, 0), "plastik_siyah", don, pah=0.005)
    resim("klavye")
    kutu((0.44, 0.145, 0.016), p(0, -0.27, 0), "plastik_siyah", don, pah=0.004)
    yatay(0.43, 0.135, p(0, -0.27, 0.0168), "resim_klavye", don)
    q = donel([(0, 0.032), (0.02, 0.03), (0.03, 0.018), (0.032, 0.0)], p(0.30, -0.26, 0), "plastik_siyah", 12, olcek=(0.95, 1.6, 1), don=don)


def kemer_yuzu(y, x0, x1, z1, xm, gen, h0, yuk, mal, n=14):
    """y düzleminde, -y'ye bakan, kemerli ağzı olan yüz. Ağız: xm merkezli, gen genişlik, h0 eşik, yuk kemer tepesi."""
    r = gen / 2
    pts = [(xm - r, h0)] + [(xm - r * math.cos(PI * i / n), yuk - r * 0.8 + r * 0.8 * math.sin(PI * i / n)) for i in range(n + 1)] + [(xm + r, h0)]
    ilk = len(nesneler)
    def q(k):
        yuzey([(a, y, b) for a, b in k], mal)
    q([(x0, 0), (x1, 0), (x1, h0), (x0, h0)])
    q([(x0, h0), (xm - r, h0), (xm - r, z1), (x0, z1)])
    q([(xm + r, h0), (x1, h0), (x1, z1), (xm + r, z1)])
    for (a, b), (c, d) in zip(pts[1:], pts[2:-1]):
        q([(a, b), (c, d), (c, z1), (a, z1)])
    s = L._mal[mal]["olcek"]
    for ob in nesneler[ilk:]:
        me = ob.data
        l = me.uv_layers["UVMap"]
        for lo in me.loops:
            v = me.vertices[lo.vertex_index].co
            l.data[lo.index].uv = (v.x / s, v.z / s)
    return pts


# ====================================================================== FIRIN
def firin():
    hw, hd, h = 4.6, 4.0, 3.0
    malz("zemin", "tas_karo", "#C9B49A", 1.35, puruz=0.9)
    malz("fayans", "fayans", "#DAD5C9", 0.95)
    malz("bordur", "fayans", "#2F6F73", 0.95)
    malz("siva_krem", "siva", "#D3B27C", 2.2)
    malz("tavan_boya", "siva", "#D9D2C2", 2.6)
    malz("tugla", "tugla", "#D9B79C", 1.0)
    malz("mese_acik", "mese", "#E6C79A", 0.9)
    malz("tezgah_ahsap", "acik_mese", "#D9B384", 0.8)
    malz("ceviz_koyu", "ceviz", "#C9A58C", 0.9)
    malz("dograma", "boya", "#5C3A26", 0.8)
    malz("ekmek", "ekmek", "#FFFFFF", 0.35)
    malz("simit", "ekmek", "#C98A54", 0.15)
    malz("hamur", "kaba_siva", "#F3E4C4", 0.3)
    malz("cuval", "keten", "#D8C6A0", 0.35)
    malz("cuval_beyaz", "keten", "#CFC8B8", 0.35)
    malz("kirmizi_boya", "boya", "#B3231C", 0.6, puruz=0.7)
    malz("makine", "boya", "#C9C6BA", 0.7)
    malz("kasa_plastik", "plastik", "#2F6B4A", 0.4)
    malz("kasa_plastik2", "plastik", "#B5482C", 0.4)
    malz("porselen", None, "#F2F0EA", puruz=0.18)
    malz("cay", None, "#8E2C0E", puruz=0.1)
    malz("odun", "kabuk", "#C9B79F", 0.4)
    malz("odun_kesit", "acik_mese", "#C99C66", 0.4)
    malz("un_tozu", "keten", "#F6F1E6", 0.4)
    malz("kor", None, "#FF7A2A", tur="isik", isik=14.0)
    malz("led", None, "#FFE6BE", tur="isik", isik=10.0)
    malz("florasan", None, "#FFF1DA", tur="isik", isik=9.0)
    malz("manzara", "resim_manzara", "#FFFFFF", tur="gokyuzu")
    zemin(hw, hd, "zemin")
    tavan(hw, hd, h, "tavan_boya")
    D = {a: Duvar(a, hw, hd, h) for a in ("on", "arka", "sol", "sag")}
    bant = [(0, 1.52, "fayans", 0.012), (1.52, h, "siva_krem", 0)]
    pen_sol = [(-2.95, -1.25, 1.02, 2.35), (0.85, 2.55, 1.02, 2.35)]
    pen_on = [(-3.4, -0.95, 0.75, 2.45), (0.95, 3.6, 0.75, 2.45)]
    kapi_on = [(-0.52, 0.52, 0.0, 2.35)]
    kapi_arka = [(-4.15, -3.25, 0.0, 2.12)]
    D["on"].kur(bant, pen_on + kapi_on, derinlik=0.18, pervaz_mal="siva_krem")
    D["arka"].kur(bant, kapi_arka)
    D["sol"].kur(bant, pen_sol, derinlik=0.18, pervaz_mal="siva_krem")
    D["sag"].kur(bant, [])
    for a, b in (("on", pen_on + kapi_on), ("arka", kapi_arka), ("sol", pen_sol), ("sag", [])):
        D[a].serit(1.40, 0.06, 0.020, "bordur", b, pah=0.003)
        D[a].serit(1.52, 0.035, 0.030, "ceviz_koyu", b)
        D[a].serit(0, 0.10, 0.022, "bordur", [q for q in b if q[2] < 0.05], pah=0.003)
        D[a].serit(h - 0.07, 0.07, 0.05, "tavan_boya", [])
    for q in pen_sol:
        pencere(D["sol"], *q, "dograma", "manzara", kanat=2, ustcam=0.32)
        D["sol"].as_(lambda k, d: radyator(k, d, 1.1, 0.55), (q[0] + q[1]) / 2, 0.16, 0.08)
    for q in pen_on:
        pencere(D["on"], *q, "dograma", "manzara", kanat=2, ustcam=0.40)
    # sokak kapısı ve arkadaki depo kapısı
    g("on")
    kapi_kanat(D["on"], -0.52, 0.52, 2.35, "dograma", cam=True)
    g("arka")
    kapi_kanat(D["arka"], -4.15, -3.25, 2.12, "ceviz_koyu")
    g("sabit")

    # ---------------- taş fırın (arka duvarda, ağzı odaya bakar)
    g("arka")
    fy, x0, x1, xm = 2.62, 0.62, hw, 2.45
    R = Matrix.Translation((0, 0, 0))
    pts = kemer_yuzu(fy, x0, x1, h, xm, 1.20, 0.92, 1.54, "fayans")
    yuzey([(x0, hd, 0), (x0, fy, 0), (x0, fy, h), (x0, hd, h)], "fayans")
    yuzey([(x0, fy, h), (x1, fy, h), (x1, hd, h), (x0, hd, h)], "kesit", yogunluk=0.3)
    for z, k, m in ((1.40, 0.06, "bordur"), (1.52, 0.035, "ceviz_koyu"), (0, 0.10, "bordur"), (h - 0.07, 0.07, "tavan_boya")):
        if z == 0 or z > 1.5:
            kutu((x1 - x0 + 0.02, 0.022, k), ((x0 + x1) / 2, fy - 0.008, z), m, pah=0.003)
        else:
            for q0, q1 in ((x0 - 0.01, xm - 0.78), (xm + 0.78, x1)):
                kutu((q1 - q0, 0.022, k), ((q0 + q1) / 2, fy - 0.008, z), m, pah=0.003)
        kutu((0.022, hd - fy, k), (x0 - 0.008, (fy + hd) / 2, z), m, pah=0.003)
    # kemerin içi: tuğla tonoz ve kor
    for (a, b), (c, d) in zip(pts, pts[1:]):
        yuzey([(c, fy, d), (a, fy, b), (a, fy + 1.25, b), (c, fy + 1.25, d)], "tugla")
    yuzey([(xm - 0.6, fy, 0.92), (xm + 0.6, fy, 0.92), (xm + 0.6, fy + 1.25, 0.92), (xm - 0.6, fy + 1.25, 0.92)], "tugla")
    yuzey([(xm - 0.62, fy + 1.25, 0.9), (xm + 0.62, fy + 1.25, 0.9), (xm + 0.62, fy + 1.25, 1.6), (xm - 0.62, fy + 1.25, 1.6)], "dokme")
    for i in range(26):
        a, b = L.rasgele.uniform(-0.48, 0.48), L.rasgele.uniform(0.45, 1.15)
        donel([(0, 0), (0.05, 0.01), (0.055, 0.04), (0, 0.07)], (xm + a, fy + b, 0.92), "kor" if i % 3 else "dokme", 7, don=i)
    for i in range(4):
        silindir(0.045, 0.55, (xm - 0.3 + i * 0.2, fy + 0.85, 1.0), "odun", 8, eksen="y", don=0.5 - 0.3 * i)
    for i in range(5):
        ekmek((xm - 0.38 + i * 0.19, fy + 0.22, 0.925), PI / 2 + 0.05 * i, 0.27, 0.052)
    # tuğla kemer kuşağı, taş eşik, dökme kapak
    n = 17
    for i in range(n):
        t = PI * (i + 0.5) / n
        c = Vector((xm - 0.69 * math.cos(t), fy - 0.02, 1.54 - 0.48 + 0.57 * math.sin(t)))
        kutu((0.115, 0.075, 0.17), c, "tugla", dondur=Matrix.Rotation(t - PI / 2, 4, "Y") @ Matrix.Translation((0, 0, -0.08)), pah=0.008)
    for s in (-1, 1):
        for k in range(2):
            kutu((0.17, 0.075, 0.066), (xm + s * 0.69, fy - 0.02, 0.92 + k * 0.072), "tugla", pah=0.008)
    kutu((1.75, 0.34, 0.07), (xm, fy - 0.10, 0.85), "mermer", pah=0.01)
    kutu((0.66, 0.02, 0.54), (xm + 1.16, fy - 0.05, 0.95), "dokme", dondur=Matrix.Rotation(-0.12, 4, "Z"), pah=0.006)
    boru([(-0.18, -0.03, 0.2), (-0.18, -0.07, 0.2), (-0.18, -0.07, 0.34), (-0.18, -0.03, 0.34)], 0.009, "celik_mat", 6, (xm + 1.16, fy - 0.05, 0.95), -0.12)
    donel([(0.075, 0), (0.075, 0.03), (0.06, 0.035), (0, 0.035)], (xm - 0.95, fy, 1.30), "celik", 20, dondur=Matrix.Rotation(PI / 2, 4, "X"))
    # üst kapak, baca borusu ve odunluk
    for q in (-0.36, 0.36):
        kutu((0.30, 0.02, 0.22), (xm + q, fy - 0.01, 1.98), "dokme", pah=0.006)
        kutu((0.05, 0.03, 0.02), (xm + q, fy - 0.03, 2.08), "celik_mat", pah=0.004)
    yuzey([(xm - 0.58, fy - 0.002, 0.12), (xm + 0.58, fy - 0.002, 0.12), (xm + 0.58, fy - 0.002, 0.68), (xm - 0.58, fy - 0.002, 0.68)], "siyah_metal")
    for r in range(4):
        for i in range(8 - (r % 2)):
            silindir(L.rasgele.uniform(0.054, 0.068), 0.12, (xm - 0.49 + i * 0.14 + (r % 2) * 0.07, fy - 0.03, 0.19 + r * 0.12), "odun_kesit", 9, eksen="y")
    carp((x0 + x1) / 2, (fy + hd) / 2, x1 - x0, hd - fy + 0.1, 3.0)
    cerceve((x0 + 0.52, fy, 1.66), 0.0, 0.62, 0.82, "fiyat", "mese_acik", 0.035)
    saat((xm, fy, 2.56), 0.0)
    cerceve((3.55, fy, 1.95), 0.0, 0.46, 0.35, "ruhsat")
    afis((4.18, fy, 1.72), 0.0, 0.42, 0.59, "afis_ekmek")
    for i, xx in enumerate((x0 + 0.14, x0 + 0.42)):
        kutu((0.028, 0.028, 2.0), (xx, fy - 0.20, 0.02), "tezgah_ahsap", dondur=Matrix.Rotation(-0.08, 4, "X"))
        kutu((0.24, 0.016, 0.42), (xx, fy - 0.20 + 0.155, 1.0 if i else 1.06), "tezgah_ahsap", dondur=Matrix.Rotation(-0.08, 4, "X"), pah=0.02)
    g("sabit")

    # ---------------- vitrinli tezgâh
    x0, x1, ty = -3.35, -0.25, -1.50
    cx, gen = (x0 + x1) / 2, x1 - x0
    kutu((gen, 0.62, 0.10), (cx, ty + 0.03, 0), "siyah_metal", pah=0.004)
    kutu((gen, 0.70, 0.42), (cx, ty, 0.10), "ceviz_koyu", pah=0.006, uvdon=False)
    n = 34
    for i in range(n):
        kutu((0.045, 0.02, 0.40), (x0 + (i + 0.5) * gen / n, ty - 0.358, 0.11), "mese_acik", pah=0.006)
    kutu((gen, 0.70, 0.03), (cx, ty, 0.52), "mermer", pah=0.004)
    for x in (x0 + 0.015, x0 + gen / 3, x0 + 2 * gen / 3, x1 - 0.015):
        kutu((0.03, 0.68, 0.46), (x, ty, 0.55), "ceviz_koyu" if x in (x0 + 0.015, x1 - 0.015) else "celik_mat", pah=0.003)
    kutu((gen - 0.06, 0.02, 0.46), (cx, ty + 0.335, 0.55), "mese_acik", pah=0.002)
    kutu((gen + 0.06, 0.78, 0.035), (cx, ty, 1.015), "mermer", pah=0.006)
    kutu((gen - 0.08, 0.02, 0.012), (cx, ty - 0.30, 1.0), "led", pah=0)
    k = [(x0 + 0.03, ty - 0.34, 0.55), (x1 - 0.03, ty - 0.34, 0.55), (x1 - 0.03, ty - 0.34, 1.012), (x0 + 0.03, ty - 0.34, 1.012)]
    yuzey(k, "cam", uv=[(0, 0), (1, 0), (1, 1), (0, 1)])
    carp(cx, ty, gen, 0.75, 1.05)
    for b, (a, c) in enumerate(((x0 + 0.05, x0 + gen / 3 - 0.03), (x0 + gen / 3 + 0.03, x0 + 2 * gen / 3 - 0.03), (x0 + 2 * gen / 3 + 0.03, x1 - 0.05))):
        w = c - a
        for z in (0.555, 0.785):
            if z > 0.6:
                kutu((w, 0.40, 0.010), ((a + c) / 2, ty + 0.10, z - 0.012), "celik_mat", pah=0)
            tepsi(((a + c) / 2, ty + (0.02 if z < 0.6 else 0.10), z), w - 0.05, 0.50 if z < 0.6 else 0.36, mal="celik")
            for i in range(5):
                for j in range(3 if z < 0.6 else 2):
                    q = (a + 0.12 + i * (w - 0.24) / 4, ty - 0.15 + j * 0.16 + (0.10 if z > 0.6 else 0), z + 0.01)
                    if b == 0:
                        ekmek(q, PI / 2 + 0.1 * (i % 2), 0.15, 0.045)
                    elif b == 1:
                        simit(q, i * 0.5, 0.055)
                        simit((q[0] + 0.01, q[1], q[2] + 0.032), i * 0.7, 0.055)
                    else:
                        donel([(0.03, 0), (0.05, 0.02), (0.045, 0.045), (0, 0.058)], q, "ekmek", 10, olcek=(1.25, 0.9, 1), don=i + j)
    # tezgâhın üstü: terazi, peçetelik, kavanoz, ekmek sepeti
    z = 1.05
    kutu((0.34, 0.30, 0.07), (-1.75, ty + 0.05, z), "makine", pah=0.012); kutu((0.32, 0.24, 0.012), (-1.75, ty + 0.03, z + 0.085), "celik", pah=0.003)
    kutu((0.28, 0.02, 0.10), (-1.75, ty + 0.19, z + 0.06), "plastik_siyah", dondur=Matrix.Rotation(-0.2, 4, "X"))
    donel([(0.055, 0), (0.06, 0.02), (0.06, 0.13), (0.05, 0.15), (0.05, 0.17), (0.054, 0.17), (0.054, 0.185), (0, 0.19)], (-0.62, ty + 0.12, z), "cam_kalin", 16)
    for q in (-3.05, -2.6):
        donel([(0.12, 0), (0.19, 0.09), (0.20, 0.10), (0.185, 0.095), (0.115, 0.012), (0, 0.012)], (q, ty, z), "mese_acik", 20, olcek=(1.1, 0.85, 1))
        for i in range(5):
            ekmek((q - 0.10 + 0.05 * i, ty - 0.02 + 0.03 * (i % 2), z + 0.05 + 0.02 * (i % 3)), 1.2 + 0.25 * i, 0.26, 0.045)

    # ---------------- arka duvar: ekmek rafı
    rx0, rx1 = -2.95, 0.15
    g("arka")
    rc, rw = (rx0 + rx1) / 2, rx1 - rx0
    for x in (rx0, rc, rx1):
        kutu((0.035, 0.42, 2.15), (x, hd - 0.22, 0), "ceviz_koyu", pah=0.004)
    kutu((rw, 0.44, 0.04), (rc, hd - 0.22, 2.13), "ceviz_koyu")
    for i, zz in enumerate((0.12, 0.58, 1.00, 1.40, 1.78)):
        for s in (-1, 1):
            c = rc + s * rw / 4
            M = Matrix.Rotation(0.22, 4, "X")
            kutu((rw / 2 - 0.04, 0.40, 0.02), (c, hd - 0.22, zz), "mese_acik", dondur=M, uvdon=False)
            kutu((rw / 2 - 0.04, 0.018, 0.05), (c, hd - 0.42, zz - 0.045), "mese_acik", uvdon=False)
            bos = L.rasgele.random() < 0.25
            adet = 0 if (i == 0 and s == 1) else (5 if bos else 9)
            for k in range(adet):
                x = c - rw / 4 + 0.12 + k * (rw / 2 - 0.24) / 8
                if (i + (s > 0)) % 3 == 2:
                    if k % 2 == 0:
                        yuvarlak_ekmek((x, hd - 0.26, zz + 0.015), 0.115)
                else:
                    ekmek((x, hd - 0.24, zz + 0.02), PI / 2 + L.rasgele.uniform(-0.06, 0.06), 0.31, 0.060, dondur=Matrix.Rotation(0.0, 4, "X"))
                    if i < 4 and k % 2 == 0 and not bos:
                        ekmek((x + 0.07, hd - 0.23, zz + 0.10), PI / 2 + L.rasgele.uniform(-0.1, 0.1), 0.31, 0.058)
    carp(rc, hd - 0.22, rw, 0.45, 2.1)
    g("sabit")

    # ---------------- hamur makinesi
    mx, my = 4.02, -0.35
    kutu((0.58, 0.98, 0.52), (mx, my, 0.06), "makine", pah=0.05)
    for dx in (-0.22, 0.22):
        for dy in (-0.4, 0.4):
            silindir(0.035, 0.07, (mx + dx, my + dy, 0), "plastik_siyah", 10)
    kutu((0.44, 0.36, 0.62), (mx, my + 0.30, 0.56), "makine", pah=0.05)
    kutu((0.40, 0.86, 0.24), (mx, my + 0.02, 1.12), "makine", pah=0.06)
    donel([(0, 0.0), (0.24, 0.0), (0.34, 0.08), (0.37, 0.34), (0.385, 0.35), (0.37, 0.355), (0.355, 0.33), (0.32, 0.09), (0.22, 0.02), (0, 0.02)], (mx, my - 0.22, 0.60), "celik", 28)
    donel([(0.31, 0.0), (0.30, 0.05), (0.2, 0.10), (0, 0.12)], (mx, my - 0.22, 0.68), "hamur", 18)
    boru([(0.0, 0, 1.13), (0, 0, 0.98), (0.12, 0.04, 0.94), (0.14, -0.08, 0.86), (0.0, -0.14, 0.80), (-0.13, -0.02, 0.75)], 0.018, "celik", 8, (mx, my - 0.22, 0))
    kutu((0.12, 0.02, 0.16), (mx + 0.10, my - 0.43, 1.16), "siyah_metal", pah=0.004)
    donel([(0.018, 0), (0.018, 0.012), (0, 0.014)], (mx + 0.10, my - 0.44, 1.28), "kirmizi_boya", 10, dondur=Matrix.Rotation(PI / 2, 4, "X"))
    carp(mx, my, 0.75, 1.1, 1.3)

    # ---------------- çalışma tezgâhı
    wx, wy = -1.15, 1.35
    kutu((2.0, 0.85, 0.06), (wx, wy, 0.86), "tezgah_ahsap", pah=0.008, uvdon=False)
    for dx in (-0.92, 0.92):
        for dy in (-0.36, 0.36):
            kutu((0.07, 0.07, 0.86), (wx + dx, wy + dy, 0), "mese_acik")
    kutu((1.78, 0.68, 0.03), (wx, wy, 0.22), "mese_acik", uvdon=False)
    kutu((1.84, 0.03, 0.10), (wx, wy - 0.38, 0.76), "mese_acik", uvdon=False); kutu((1.84, 0.03, 0.10), (wx, wy + 0.38, 0.76), "mese_acik", uvdon=False)
    carp(wx, wy, 2.0, 0.85, 0.9)
    malz("resim_un", "resim_un", "#D8D0C2", tur="resim", kes=True, puruz=1.0)
    yatay(1.3, 0.72, (wx - 0.2, wy, 0.9215), "resim_un")
    for i in range(4):
        for j in range(2):
            donel([(0.05, 0), (0.075, 0.02), (0.07, 0.05), (0.035, 0.07), (0, 0.074)], (wx - 0.72 + i * 0.19, wy - 0.12 + j * 0.2, 0.92), "hamur", 12)
    silindir(0.028, 0.34, (wx + 0.25, wy - 0.05, 0.948), "mese_acik", 12, eksen="x", don=0.5)
    boru([(-0.26, 0, 0), (0.26, 0, 0)], 0.012, "mese_acik", 8, (wx + 0.25, wy - 0.05, 0.948), 0.5)
    donel([(0, 0), (0.10, 0), (0.17, 0.10), (0.175, 0.105), (0.165, 0.10), (0.095, 0.01), (0, 0.01)], (wx + 0.72, wy + 0.12, 0.92), "celik", 22)
    donel([(0.14, 0), (0.08, 0.03), (0, 0.045)], (wx + 0.72, wy + 0.12, 0.98), "un_tozu", 14)
    cuval((wx - 0.55, wy, 0.25), 0.1, (0.55, 0.42, 0.26), "cuval_beyaz"); tepsi((wx + 0.35, wy, 0.25), 0.7, 0.5)
    for i in range(3):
        tepsi((wx + 0.35, wy, 0.29 + i * 0.035), 0.7, 0.5)

    # ---------------- köşedeki yazı masası (sözleşme ve telefon bunun üstünde)
    dx, dy = -3.6, 1.40
    kutu((1.25, 0.72, 0.035), (dx, dy, 0.72), "ceviz_koyu", pah=0.006, uvdon=False)
    for a in (-0.57, 0.57):
        for b in (-0.31, 0.31):
            kutu((0.055, 0.055, 0.72), (dx + a, dy + b, 0), "ceviz_koyu")
    kutu((1.12, 0.03, 0.09), (dx, dy - 0.31, 0.63), "ceviz_koyu", uvdon=False); kutu((1.12, 0.03, 0.09), (dx, dy + 0.31, 0.63), "ceviz_koyu", uvdon=False)
    carp(dx, dy, 1.25, 0.75, 0.8)
    mobilya("chair.dining", (dx + 0.15, dy + 0.78, 0), PI + 0.25)
    kutu((0.15, 0.20, 0.022), (dx + 0.02, dy + 0.18, 0.755), "plastik_gri", 0.2, pah=0.005); kutu((0.12, 0.04, 0.006), (dx + 0.01, dy + 0.245, 0.777), "plastik_siyah", 0.2, pah=0)
    kutu((0.22, 0.30, 0.03), (dx + 0.42, dy + 0.12, 0.755), "ceviz_koyu", 0.12); kutu((0.21, 0.29, 0.022), (dx + 0.41, dy + 0.12, 0.785), "karton", 0.05)
    cay_bardagi((dx + 0.42, dy - 0.2, 0.755))
    mobilya("shelf.steel-frame", (-4.28, 3.35, 0), PI / 2, carpis=True)
    for i, zz in enumerate((0.62, 1.12, 1.62)):
        for k in range(3):
            kutu((0.24, 0.13, 0.20), (-4.28, 3.18 + k * 0.16, zz - 0.02), ("karton", "cuval_beyaz", "kasa_plastik2")[(i + k) % 3], pah=0.006)

    # ---------------- un çuvalları, kasalar, soğutma rafı
    for i, (x, y, z, d) in enumerate(((4.25, 1.75, 0, 1.5), (4.23, 1.78, 0.23, 1.64), (4.27, 1.74, 0.46, 1.5), (4.22, 0.95, 0, 1.62), (4.25, 0.92, 0.23, 1.5))):
        cuval((x, y, z), d, (0.78, 0.48, 0.25), "cuval_beyaz" if i % 2 else "cuval")
    carp(4.25, 1.35, 0.6, 1.7, 0.8)
    for i, (x, y, z, m, d) in enumerate(((4.2, -2.95, 0, "kasa_plastik", 1.62), (4.2, -2.95, 0.27, "kasa_plastik2", 1.52), (4.2, -2.95, 0.54, "kasa_plastik", 1.60))):
        kasa_plastik((x, y, z), d, m, ekmekli=i == 2)
    carp(4.2, -2.95, 0.5, 0.65, 0.8)
    # tekerlekli tepsi arabası
    ax, ay = 4.15, -1.75
    for sx in (-0.27, 0.27):
        for sy in (-0.33, 0.33):
            kutu((0.028, 0.028, 1.72), (ax + sx, ay + sy, 0.09), "celik_mat", pah=0.003); silindir(0.045, 0.03, (ax + sx - 0.015, ay + sy, 0.045), "plastik_siyah", 12, eksen="x")
    for i in range(8):
        zz = 0.28 + i * 0.19
        tepsi((ax, ay, zz), 0.54, 0.66)
        if i in (2, 3, 5, 6):
            for a in range(3):
                for b in range(4):
                    ekmek((ax - 0.17 + a * 0.17, ay - 0.24 + b * 0.16, zz + 0.008), 0, 0.16, 0.045)
    carp(ax, ay, 0.6, 0.72, 1.8)
    # yerde: çöp, süpürge, paspas, un ve tebeşir izi
    cop_kovasi(-0.05, 0.62, 0.17, 0.38, "plastik_gri"); yangin_tupu((4.45, 2.40, 0))
    boru([(0.34, hd - 0.10, 1.35), (0.36, hd - 0.28, 0.12)], 0.013, "tezgah_ahsap", 8); kutu((0.30, 0.06, 0.12), (0.36, hd - 0.29, 0.0), "kasa_plastik2", pah=0.01)
    yatay(2.3, 2.0, (1.5, 0.5, 0.004), "resim_un")
    malz("resim_tebesir", "resim_tebesir", "#E8E4DC", tur="resim", kes=True, puruz=1.0)
    yatay(2.2, 1.1, (1.4, -1.5, 0.006), "resim_tebesir", math.radians(-10))
    malz("paspas", "hali", "#5A4A3C", 0.5)
    kutu((1.1, 0.65, 0.014), (0, -3.45, 0), "paspas", pah=0.004)
    # tavandan sarkan lambalar
    g("tavan")
    for x in (-2.75, -0.85):
        mobilya("light.pendant-industrial", (x, -1.45, h - 1.36 * 0.8), 0.3, 0.8, carpis=False)
    for x, y in ((-2.4, 1.6), (1.6, 1.6)):
        kutu((1.25, 0.16, 0.05), (x, y, h - 0.05), "boya_beyaz", pah=0.004)
        for s in (-0.035, 0.035):
            boru([(-0.58, s, 0), (0.58, s, 0)], 0.014, "florasan", 8, (x, y, h - 0.065))
    g("sabit")

    def isik():
        gn = pencere_isiklari(110, gunes=(-0.62, -0.52, 0.58), gunes_guc=13)
        lb = [nokta_isigi((x, -1.45, 2.0), 60, "#FFE0B8", 0.05) for x in (-2.75, -0.85)]
        lb += [alan_isigi((x, y, h - 0.09), (0, 0, 0), 1.2, 0.14, 190, "#FFF0DC") for x, y in ((-2.4, 1.6), (1.6, 1.6))]
        lb += [alan_isigi((2.45, fy - 0.05, 1.2), (PI / 2, 0, 0), 0.8, 0.3, 30, "#FFA060")]
        lb += [nokta_isigi((2.45, fy + 0.6, 1.25), 24, "#FF6A20", 0.1)]
        return {"gunduz": gn, "lamba": lb}
    return dict(isik_kur=isik, merkez=(0.3, 0.2, 1.5), bak=((0, -8.2, 8.0), (math.radians(47), 0, 0)))


def kasa_plastik(konum, don, mal, ekmekli=False, gen=0.60, der=0.40, yuk=0.26):
    M = Matrix.Translation(Vector(konum)) @ Matrix.Rotation(don, 4, "Z")
    kutu((gen, der, 0.012), konum, mal, don, pah=0.002)
    for x, y, w, d in ((0, der / 2, gen, 0.014), (0, -der / 2, gen, 0.014), (gen / 2, 0, 0.014, der), (-gen / 2, 0, 0.014, der)):
        for z0, k in ((0, 0.05), (0.075, 0.05), (0.15, 0.03), (0.205, 0.055)):
            kutu((w, d, k), M @ Vector((x, y, z0)), mal, don, pah=0.003)
    for x in (-gen / 2, gen / 2):
        for y in (-der / 2, der / 2):
            kutu((0.03, 0.03, yuk), M @ Vector((x, y, 0)), mal, don, pah=0.006)
    if ekmekli:
        for i in range(6):
            ekmek(M @ Vector((-0.2 + 0.08 * i, 0.02 * (i % 2), 0.13)), don + PI / 2 + 0.1 * (i % 3), 0.31, 0.058)


def kapi_kanat(d, u0, u1, yuk, mal, cam=False, kol="celik_mat", derin=0.05):
    """Kasa, pervaz ve kanat; cam: üst yarısı camlı."""
    don, gen, m = d.don, u1 - u0, (u0 + u1) / 2
    for u, v, w, k in ((u0 - 0.035, 0, 0.09, yuk + 0.08), (u1 + 0.035, 0, 0.09, yuk + 0.08), (m, yuk - 0.01, gen + 0.16, 0.09)):
        kutu((w, 0.05, k), d.nokta(u, v, 0.015), mal, don, pah=0.006)
    w = gen - 0.06
    def p(u, v, dd=0.0): return d.nokta(m + u, v, -derin + dd)
    if not cam:
        kutu((w, 0.045, yuk - 0.03), p(0, 0.01), mal, don, pah=0.004)
        for v, k in ((0.18, 0.72), (1.02, yuk - 1.24)):
            for s in (-1, 1):
                kutu((w / 2 - 0.15, 0.02, k), p(s * (w / 4 - 0.015), v, 0.026), mal, don, pah=0.014)
    else:
        for u, v, a, b in ((-w / 2 + 0.06, 0.01, 0.12, yuk - 0.03), (w / 2 - 0.06, 0.01, 0.12, yuk - 0.03), (0, 0.01, w, 0.22), (0, yuk - 0.14, w, 0.12), (0, 0.92, w, 0.10)):
            kutu((a, 0.045, b), p(u, v), mal, don, pah=0.005)
        kutu((w - 0.22, 0.02, 0.70), p(0, 0.225), mal, don, pah=0.004)
        k = [p(-w / 2 + 0.12, 1.02), p(w / 2 - 0.12, 1.02), p(w / 2 - 0.12, yuk - 0.14), p(-w / 2 + 0.12, yuk - 0.14)]
        yuzey(k, "cam", uv=[(0, 0), (1, 0), (1, 1), (0, 1)])
        k = [d.nokta(m - w / 2, 0.9, -0.14), d.nokta(m + w / 2, 0.9, -0.14), d.nokta(m + w / 2, yuk, -0.14), d.nokta(m - w / 2, yuk, -0.14)]
        yuzey(k, "manzara", uv=[(0.4, 0.1), (0.6, 0.1), (0.6, 0.9), (0.4, 0.9)])
    a = p(w / 2 - 0.07, 1.02, 0.03)
    kutu((0.035, 0.012, 0.20), a, kol, don, pah=0.004)
    M = Matrix.Rotation(don, 4, "Z")
    boru([M @ Vector(v) for v in ((0, 0, 0.13), (0, -0.05, 0.13), (-0.10, -0.055, 0.13))], 0.009, kol, 8, tuple(a))


def kitaplik(x, y, don, gen, yuk, raf, mal, icerik="kitaplar", der=0.34, sirt=True):
    """Duvara dayalı kitaplık; rafların önünde sırtları görünen kitap ya da klasör dizisi."""
    resim(icerik)
    M = Matrix.Translation((x, y, 0)) @ Matrix.Rotation(don, 4, "Z")
    def p(a, b, c): return tuple(M @ Vector((a, b, c)))
    for s in (-1, 1):
        kutu((0.03, der, yuk), p(s * (gen / 2 - 0.015), 0, 0), mal, don)
    kutu((gen + 0.04, der + 0.02, 0.035), p(0, 0, yuk), mal, don); kutu((gen, der, 0.08), p(0, 0, 0), mal, don)
    if sirt:
        kutu((gen, 0.015, yuk), p(0, der / 2 - 0.008, 0), mal, don, pah=0)
    ara = (yuk - 0.08) / raf
    for i in range(raf):
        z = 0.08 + i * ara
        kutu((gen - 0.05, der - 0.03, 0.022), p(0, 0, z), mal, don, pah=0.002)
        dolu = (gen - 0.08) * L.rasgele.uniform(0.62, 0.98)
        h = min(0.30, ara - 0.05)
        x0 = -gen / 2 + 0.04
        a = L.rasgele.random() * 0.5
        k = [p(x0, -der / 2 + 0.05, z + 0.022), p(x0 + dolu, -der / 2 + 0.05, z + 0.022), p(x0 + dolu, -der / 2 + 0.05, z + 0.022 + h), p(x0, -der / 2 + 0.05, z + 0.022 + h)]
        w = dolu / (h * 4)
        yuzey(k, "resim_" + icerik, uv=[(a, 0), (a + w, 0), (a + w, 1), (a, 1)])
        kutu((dolu, der - 0.11, h * 0.86), p(x0 + dolu / 2, 0.03, z + 0.022), "kagit", don, pah=0)
    carp(x, y, gen, der, yuk, don)


def dosya_dolabi(x, y, don, mal="dolap_gri", cekmece=4):
    M = Matrix.Translation((x, y, 0)) @ Matrix.Rotation(don, 4, "Z")
    def p(a, b, c): return tuple(M @ Vector((a, b, c)))
    h = 0.33 * cekmece + 0.06
    kutu((0.47, 0.60, h), p(0, 0, 0), mal, don, pah=0.006)
    for i in range(cekmece):
        z = 0.05 + i * 0.33
        kutu((0.44, 0.022, 0.315), p(0, -0.305, z), mal, don, pah=0.006)
        kutu((0.13, 0.03, 0.022), p(0, -0.325, z + 0.20), "celik_mat", don, pah=0.006)
        kutu((0.085, 0.006, 0.045), p(0, -0.317, z + 0.245), "kagit", don, pah=0)
    carp(x, y, 0.5, 0.62, h, don)


def masa(x, y, don, gen, der, mal, yuk=0.75, ayak="siyah_metal", keson=True, on=True, tabla=0.028):
    """Büro masası: tabla, ön perde, çekmeceli keson. don=0 iken oturan kişi +y tarafındadır."""
    M = Matrix.Translation((x, y, 0)) @ Matrix.Rotation(don, 4, "Z")
    def p(a, b, c): return tuple(M @ Vector((a, b, c)))
    kutu((gen, der, tabla), p(0, 0, yuk - tabla), mal, don, pah=0.004, uvdon=False)
    for s in (-1, 1):
        for t in (-1, 1):
            kutu((0.05, 0.05, yuk - tabla), p(s * (gen / 2 - 0.05), t * (der / 2 - 0.05), 0), ayak, don, pah=0.003)
        kutu((0.03, der - 0.12, 0.05), p(s * (gen / 2 - 0.05), 0, yuk - tabla - 0.05), ayak, don, pah=0.003)
    if on:
        kutu((gen - 0.14, 0.018, 0.40), p(0, -der / 2 + 0.07, yuk - tabla - 0.42), mal, don, uvdon=False)
    if keson:
        q = -gen / 2 + 0.30
        kutu((0.42, der - 0.14, 0.60), p(q, 0.02, 0.05), mal, don)
        for i, (z, h) in enumerate(((0.06, 0.26), (0.33, 0.15), (0.49, 0.15))):
            kutu((0.39, 0.016, h), p(q, der / 2 - 0.045, z), mal, don, uvdon=False); kutu((0.12, 0.02, 0.012), p(q, der / 2 - 0.03, z + h - 0.04), "celik_mat", don, pah=0.003)
    carp(x, y, gen, der, yuk, don)


def ofis_koltugu(x, y, don=0.0, mal="kumas_siyah"):
    """Tekerlekli çalışma koltuğu; don=0 iken -y'ye bakar."""
    M = Matrix.Translation((x, y, 0)) @ Matrix.Rotation(don, 4, "Z")
    def p(a, b, c): return tuple(M @ Vector((a, b, c)))
    for i in range(5):
        a = i * 2 * PI / 5 + don
        q = Vector((math.cos(a), math.sin(a), 0))
        boru([(x + q.x * 0.03, y + q.y * 0.03, 0.11), (x + q.x * 0.29, y + q.y * 0.29, 0.075)], 0.018, "plastik_siyah", 6)
        silindir(0.027, 0.03, (x + q.x * 0.29, y + q.y * 0.29, 0.028), "plastik_siyah", 10, eksen="x", don=a)
    silindir(0.028, 0.34, p(0, 0, 0.10), "celik_mat", 12)
    kutu((0.24, 0.24, 0.04), p(0, 0, 0.42), "plastik_siyah", don)
    kutu((0.50, 0.48, 0.09), p(0, 0, 0.45), mal, don, pah=0.035)
    kutu((0.46, 0.07, 0.56), p(0, 0.27, 0.60), mal, don, pah=0.03, dondur=Matrix.Rotation(-0.14, 4, "X"))
    kutu((0.06, 0.03, 0.36), p(0, 0.27, 0.42), "plastik_siyah", don)
    for s in (-1, 1):
        kutu((0.055, 0.26, 0.028), p(s * 0.29, 0.02, 0.68), "plastik_siyah", don, pah=0.01); kutu((0.03, 0.05, 0.24), p(s * 0.29, 0.06, 0.45), "plastik_siyah", don)
    carp(x, y, 0.5, 0.5, 0.9, don)


def masa_lambasi(x, y, z, don=0.0, mal="siyah_metal"):
    donel([(0.085, 0), (0.09, 0.012), (0.03, 0.022), (0, 0.024)], (x, y, z), mal, 20)
    M = Matrix.Translation((x, y, z)) @ Matrix.Rotation(don, 4, "Z")
    boru([tuple(M @ Vector(v)) for v in ((0, 0, 0.02), (0, 0.10, 0.24), (0, -0.05, 0.44))], 0.008, mal, 8)
    donel([(0.022, 0.10), (0.03, 0.09), (0.075, 0.0), (0.071, 0.0), (0.02, 0.085)], tuple(M @ Vector((0, -0.09, 0.37))), mal, 20, dondur=Matrix.Rotation(0.5, 4, "X"), don=don)
    donel([(0.05, 0.02), (0, 0.022)], tuple(M @ Vector((0, -0.09, 0.355))), "ampul", 12, dondur=Matrix.Rotation(PI + 0.5, 4, "X"), don=don)


def telefon_masa(x, y, z, don=0.0, mal="plastik_siyah"):
    kutu((0.17, 0.20, 0.045), (x, y, z), mal, don, pah=0.012, dondur=Matrix.Rotation(0.12, 4, "X"))
    M = Matrix.Translation((x, y, z)) @ Matrix.Rotation(don, 4, "Z")
    kutu((0.05, 0.20, 0.035), M @ Vector((-0.055, 0, 0.055)), mal, don, pah=0.012)
    for i in range(4):
        for j in range(3):
            kutu((0.017, 0.014, 0.006), M @ Vector((0.012 + j * 0.024, -0.05 + i * 0.022, 0.046 + 0.002 * i)), "plastik_gri", don, pah=0.002)


def tavan_paneli(x, y, h, gen=1.2, der=0.30, mal="panel"):
    kutu((gen + 0.05, der + 0.05, 0.035), (x, y, h - 0.035), "boya_beyaz", pah=0.003)
    yuzey([(x - gen / 2, y + der / 2, h - 0.037), (x + gen / 2, y + der / 2, h - 0.037), (x + gen / 2, y - der / 2, h - 0.037), (x - gen / 2, y - der / 2, h - 0.037)], mal, yogunluk=0.3)


def bayrak_direk(x, y, h=2.15):
    donel([(0.16, 0), (0.16, 0.03), (0.05, 0.06), (0, 0.06)], (x, y, 0), "pirinc", 20)
    silindir(0.014, h, (x, y, 0.05), "pirinc", 10); donel([(0, 0), (0.03, 0.02), (0.03, 0.05), (0, 0.10)], (x, y, h + 0.04), "pirinc", 12)
    resim("bayrak", puruz=0.6)
    # kendi ağırlığıyla kıvrılıp sarkan bayrak
    nx, ny = 22, 14
    bm = bmesh.new()
    v = []
    for j in range(ny + 1):
        t = j / ny
        for i in range(nx + 1):
            u = i / nx
            a = 0.16 + 0.24 * u * (0.55 + 0.45 * t)
            w = 0.035 * math.sin(u * 17 + t * 1.5) * u ** 0.4 * (0.5 + 0.5 * t)
            v.append(bm.verts.new((0.014 + (0.05 + a * u) * 0.95, w - 0.02 * u, -0.92 * t - 0.42 * u * (1 - 0.1 * t))))
    uvl = bm.loops.layers.uv.new("UVMap")
    for j in range(ny):
        for i in range(nx):
            k = [j * (nx + 1) + i, (j + 1) * (nx + 1) + i, (j + 1) * (nx + 1) + i + 1, j * (nx + 1) + i + 1]
            f = bm.faces.new([v[q] for q in k])
            for l, q in zip(f.loops, k):
                l[uvl].uv = ((q % (nx + 1)) / nx, 1 - (q // (nx + 1)) / ny)
    me = bpy.data.meshes.new("b"); bm.to_mesh(me); bm.free()
    TANIM["resim_bayrak"]["cift"] = True
    me.materials.append(L._mal["resim_bayrak"])
    ob = bpy.data.objects.new("b", me); bpy.context.scene.collection.objects.link(ob); ob.matrix_world = Matrix.Translation((x, y, h))
    for p in me.polygons: p.use_smooth = True
    ob["grup"], ob["yog"], ob["kendi"] = L.grup, 1.0, 1
    nesneler.append(ob)


def klima(konum, don):
    kutu((0.85, 0.20, 0.28), konum, "boya_beyaz", don, pah=0.03)
    M = Matrix.Translation(Vector(konum)) @ Matrix.Rotation(don, 4, "Z")
    kutu((0.76, 0.02, 0.05), M @ Vector((0, -0.10, 0.03)), "plastik_gri", don, pah=0.004)


def duvarlari_kur(hw, hd, h, bant, bosluk, pervaz, supurge=("supurgelik", 0.10), kartonpiyer="tavan_boya", cita=()):
    """Dört duvar; bosluk: duvar -> [(u0,u1,v0,v1)...]; cita: [(yükseklik, kalınlık, çıkıntı, malzeme)...]"""
    D = {}
    for a in ("on", "arka", "sol", "sag"):
        D[a] = Duvar(a, hw, hd, h)
        b = bosluk.get(a, [])
        D[a].kur(bant, b, derinlik=0.18, pervaz_mal=pervaz)
        D[a].serit(0, supurge[1], 0.016, supurge[0], [q for q in b if q[2] < 0.05])
        if kartonpiyer:
            D[a].serit(h - 0.08, 0.08, 0.05, kartonpiyer, [])
        for z, k, c, m in cita:
            D[a].serit(z, k, c, m, b)
    return D


# ====================================================================== EKİP OFİSİ
def ofis():
    hw, hd, h = 6.0, 4.0, 3.0
    malz("zemin", "genis_parke", "#C9B49C", 2.4, puruz=0.85, don=True)
    malz("duvar", "siva", "#A9B3AE", 2.2); malz("duvar_alt", "siva", "#5F7274", 2.2, puruz=0.7); malz("tavan_boya", "siva", "#D6D4CB", 2.6)
    malz("supurgelik", "boya", "#3B4546", 0.8); malz("cita", "boya", "#D0CCBE", 0.8); malz("ceviz_koyu", "ceviz", "#B79680", 0.9)
    malz("dograma", "boya", "#D2CEC2", 0.8); malz("masa_ahsap", "mese", "#C9A97F", 1.1); malz("dolap_gri", "boya", "#7D878B", 0.7); malz("dolap_yesil", "boya", "#5F6F62", 0.7)
    malz("kumas_siyah", "kumas", "#3A3C40", 0.25); malz("kumas_mavi", "kumas", "#3E5470", 0.25)
    malz("porselen", None, "#E6E3DA", puruz=0.18); malz("cay", None, "#8E2C0E", puruz=0.1); malz("kahve", None, "#2A160C", puruz=0.15)
    malz("panel", None, "#FFF4E2", tur="isik", isik=7.0); malz("ampul", None, "#FFE2B0", tur="isik", isik=9.0)
    malz("manzara", "resim_manzara", "#FFFFFF", tur="gokyuzu"); malz("beyaz_tahta", None, "#E9EBEA", puruz=0.12)
    malz("mantar", "kaba_siva", "#A87B4E", 0.4); malz("hali_koyu", "hali", "#5B6570", 0.5); malz("bej_perde", "keten", "#CDBFA2", 0.5)
    malz("kirmizi_boya", "boya", "#B3231C", 0.6, puruz=0.7); malz("yesil_kapak", "plastik", "#2E6A58", 0.4)
    zemin(hw, hd, "zemin"); tavan(hw, hd, h, "tavan_boya")
    pen_arka = [(-4.9, -3.1, 0.95, 2.45), (-0.9, 0.9, 0.95, 2.45), (3.1, 4.9, 0.95, 2.45)]
    # arka duvarda u, içeriden bakınca soldan sağa: ekranda x ile aynı
    kapi_on = [(-0.55, 0.55, 0.0, 2.25)]
    pen_sol = [(-1.0, 0.9, 0.95, 2.45)]
    D = duvarlari_kur(hw, hd, h, [(0, 1.05, "duvar_alt", 0.006), (1.05, h, "duvar", 0)], {"on": kapi_on, "arka": [pen_arka[1]], "sol": pen_sol}, "duvar", cita=((1.05, 0.05, 0.022, "cita"),))
    for d, l in (("arka", [pen_arka[1]]), ("sol", pen_sol)):
        for q in l:
            pencere(D[d], *q, "dograma", "manzara", kanat=2, ustcam=0.35)
            D[d].as_(lambda k, dn: radyator(k, dn, 1.4, 0.55), (q[0] + q[1]) / 2, 0.14, 0.08)
            # stor perde
            D[d].as_(lambda k, dn: kutu((q[1] - q[0] + 0.10, 0.03, 0.46), k, "bej_perde", dn, pah=0.004), (q[0] + q[1]) / 2, 2.06, 0.05)
            D[d].as_(lambda k, dn: kutu((q[1] - q[0] + 0.14, 0.07, 0.08), k, "dograma", dn, pah=0.01), (q[0] + q[1]) / 2, 2.50, 0.05)
    g("on"); kapi_kanat(D["on"], -0.55, 0.55, 2.25, "ceviz_koyu", cam=False); g("sabit")
    # vaka panosu, şehir haritası, beyaz tahta, saat
    g("arka")
    cerceve((-3.35, hd, 1.28), 0, 2.45, 1.38, "pano", "ceviz_koyu", 0.045)
    cerceve((3.05, hd, 1.30), 0, 2.15, 1.32, "harita", "siyah_metal", 0.03)
    saat((1.45, hd, 2.42), 0.0); klima((-1.45, hd - 0.10, 2.52), 0.0)
    afis((4.72, hd, 1.55), 0.0, 0.50, 0.70, "afis_haklar"); cerceve((5.45, hd, 1.72), 0, 0.42, 0.33, "diploma", "ceviz_koyu")
    g("sag")
    kitaplik(hw - 0.19, 2.45, -PI / 2, 1.9, 2.05, 5, "masa_ahsap", "klasorler")
    for i, y in enumerate((0.95, 0.45, -0.05)):
        dosya_dolabi(hw - 0.33, y, -PI / 2, "dolap_gri" if i != 1 else "dolap_yesil")
    kutu((0.34, 0.28, 0.22), (hw - 0.33, 0.95, 1.39), "karton", -PI / 2 + 0.1); kutu((0.30, 0.24, 0.10), (hw - 0.33, 0.44, 1.39), "karton", -PI / 2 - 0.1)
    mobilya("plant.table", (hw - 0.33, -0.05, 1.385), 0.4, 1.25, carpis=False)
    D["sag"].as_(lambda k, dn: priz(k, dn), 2.4, 0.35, 0.006)
    kutu((0.02, 1.6, 1.05), (hw - 0.012, -1.95, 1.25), "beyaz_tahta", pah=0.002)
    for z in (1.24, 2.30):
        kutu((0.03, 1.66, 0.03), (hw - 0.015, -1.95, z - 0.01), "celik_mat")
    for y in (-2.78, -1.12):
        kutu((0.03, 0.03, 1.09), (hw - 0.015, y, 1.23), "celik_mat")
    kutu((0.07, 0.9, 0.012), (hw - 0.05, -1.95, 1.225), "celik_mat")
    resim("notlar")
    for i in range(3):
        M = Matrix.Translation((hw - 0.026, -2.35 + i * 0.4, 1.62 + 0.08 * (i % 2)))
        levha(0.21, 0.297, (hw - 0.026, -2.35 + i * 0.4, 1.62 + 0.08 * (i % 2)), "resim_" + ("notlar" if i != 1 else "tutanak") if i != 1 else "resim_notlar", -PI / 2)
    g("sabit")
    # iki çift çalışma masası
    for i, (x, y) in enumerate(((-3.0, 1.55), (3.0, 1.55))):
        masa(x, y, 0, 1.75, 0.80, "masa_ahsap")
        bilgisayar(x + 0.30, y + 0.02, 0.75, PI, "ekran")
        ofis_koltugu(x + 0.15, y + 0.92, 0.25 - 0.4 * i, "kumas_siyah" if i else "kumas_mavi")
        kagitlar(x - 0.35, y - 0.05, 0.75, 5, "tutanak"); telefon_masa(x - 0.72, y + 0.12, 0.75, PI - 0.2)
        masa_lambasi(x - 0.68, y - 0.26, 0.75, PI + 0.4)
        donel([(0.036, 0), (0.04, 0.005), (0.04, 0.09), (0.036, 0.092), (0.034, 0.02), (0, 0.02)], (x + 0.74, y + 0.1, 0.75), ("porselen", "yesil_kapak")[i], 18); donel([(0.034, 0.075), (0, 0.075)], (x + 0.74, y + 0.1, 0.75), "kahve", 14)
        cop_kovasi(x + 1.12, y + 0.35, 0.13, 0.30, "siyah_metal")
        for k in range(4):
            kutu((0.235, 0.32, 0.022 + 0.008 * (k % 2)), (x - 0.02, y - 0.24, 0.75 + k * 0.027), ("karton", "yesil_kapak", "karton", "kirmizi_boya")[k], 0.08 * (k - 1.5), pah=0.003)
    # misafir sandalyeleri
    mobilya("chair.shell-stacking", (-2.7, 0.62, 0), 0.15, ton=None); mobilya("chair.shell-stacking", (2.75, 0.65, 0), -0.2)
    # oturma köşesi: deri koltuk, sehpa, halı
    mobilya("sofa.two-seat", (-hw + 0.52, -1.75, 0), -PI / 2, ton={0: ("#C08A62", 4.5)})
    kutu((2.2, 2.6, 0.012), (-4.35, -1.75, 0), "hali_koyu", pah=0.004)
    mobilya("table.coffee-rect", (-4.35, -1.75, 0.012), 0.0)
    cay_bardagi((-4.42, -1.5, 0.40)); cay_bardagi((-4.25, -2.0, 0.40)); kagitlar(-4.3, -1.75, 0.40, 2, "notlar", 0.04)
    mobilya("plant.floor-tall", (-hw + 0.45, -0.35, 0), 0.0); mobilya("plant.floor-02", (-hw + 0.5, -3.35, 0), 0.9)
    # su sebili, yazıcı dolabı
    sx, sy = hw - 0.35, -3.40
    kutu((0.32, 0.33, 0.98), (sx, sy, 0), "plastik_beyaz", pah=0.02); donel([(0.05, 0), (0.05, 0.04), (0.135, 0.08), (0.135, 0.34), (0.10, 0.38), (0, 0.39)], (sx, sy, 0.98), "cam_mavi", 20)
    kutu((0.02, 0.20, 0.12), (sx - 0.165, sy, 0.62), "plastik_gri"); carp(sx, sy, 0.34, 0.34, 1.3)
    masa(4.35, -2.95, 0, 1.0, 0.55, "dolap_gri", 0.70, keson=False, on=True)
    kutu((0.52, 0.44, 0.30), (4.35, -2.95, 0.70), "plastik_beyaz", 0, pah=0.02); kutu((0.40, 0.34, 0.02), (4.35, -3.0, 1.0), "plastik_gri", pah=0.004); kutu((0.40, 0.10, 0.05), (4.35, -3.19, 0.80), "plastik_siyah", pah=0.004)
    kagitlar(4.33, -3.20, 0.83, 1, "tutanak", 0.0)
    g("tavan")
    for x in (-3.0, 0.0, 3.0):
        for y in (-1.8, 1.4):
            tavan_paneli(x, y, h)
    g("sabit")

    def isik():
        gn = pencere_isiklari(150, gunes=(0.25, 0.55, 0.62), gunes_guc=11)
        gn += [alan_isigi((-hw + 0.05, 0.05, 1.7), Vector((1, 0, 0)).to_track_quat("-Z", "Z").to_euler(), 1.6, 1.2, 60, "#CFE0F5")]
        lb = [alan_isigi((x, y, h - 0.05), (0, 0, 0), 1.15, 0.28, 46, "#FFF0DC") for x in (-3.0, 0.0, 3.0) for y in (-1.8, 1.4)]
        lb += [nokta_isigi((x - 0.68, 1.55 - 0.18, 1.08), 5, "#FFD9A0", 0.03) for x in (-3.0, 3.0)]
        return {"gunduz": gn, "lamba": lb}
    return dict(isik_kur=isik, merkez=(0, 0, 1.5), bak=((0, -8.2, 8.0), (math.radians(47), 0, 0)))


# ====================================================================== SORGU ODASI
def sorgu():
    hw, hd, h = 3.0, 2.5, 3.0
    malz("zemin", "beton_zemin", "#8C8F90", 1.6, puruz=0.75)
    malz("duvar", "beton", "#8F9694", 2.0); malz("duvar_alt", "siva", "#46585A", 1.6, puruz=0.6); malz("tavan_boya", "siva", "#9A9E9C", 2.6)
    malz("supurgelik", "boya", "#23292B", 0.8); malz("kapi_celik", "boya", "#4C585B", 0.8, puruz=0.9); malz("panel_akustik", "kumas", "#7C8486", 0.4)
    malz("masa_celik", "celik", "#8C9193", 0.7, puruz=1.1); malz("ayna", None, "#8E9AA0", puruz=0.04, metal=1.0)
    malz("ampul", None, "#FFE8C4", tur="isik", isik=12.0); malz("led_kirmizi", None, "#FF2A1C", tur="isik", isik=6.0)
    malz("kirmizi_boya", "boya", "#B3231C", 0.6, puruz=0.7); malz("porselen", None, "#E6E3DA", puruz=0.2)
    zemin(hw, hd, "zemin"); tavan(hw, hd, h, "tavan_boya")
    kapi = [(-0.5, 0.5, 0.0, 2.15)]
    D = duvarlari_kur(hw, hd, h, [(0, 1.25, "duvar_alt", 0.006), (1.25, h, "duvar", 0)], {"on": kapi, "arka": []}, "duvar", kartonpiyer=None, cita=((1.25, 0.03, 0.012, "supurgelik"),))
    g("on"); kapi_kanat(D["on"], -0.5, 0.5, 2.15, "kapi_celik")
    # tek yönlü ayna (arka duvar) ve yanında akustik paneller
    g("arka")
    kutu((2.3, 0.05, 1.15), (0, hd - 0.025, 1.12), "kapi_celik", pah=0.01)
    k = [(-1.09, hd - 0.052, 1.18), (1.09, hd - 0.052, 1.18), (1.09, hd - 0.052, 2.21), (-1.09, hd - 0.052, 2.21)]
    yuzey(k, "ayna", uv=[(0, 0), (1, 0), (1, 1), (0, 1)])
    saat((2.15, hd, 2.25), 0.0, 0.15)
    for gr, x, s in (("sol", -hw + 0.03, 1), ("sag", hw - 0.03, -1)):
        g(gr)
        for i in range(3):
            for j in range(2):
                kutu((0.05, 0.98, 0.62), (x, -1.15 + i * 1.08, 1.42 + j * 0.68), "panel_akustik", pah=0.02)
    g("sol")
    afis((-hw + 0.056, 1.01, 1.55), PI / 2, 0.42, 0.59, "afis_haklar")
    g("sag")
    kutu((0.10, 0.5, 0.32), (hw - 0.05, -2.1, 1.65), "kapi_celik", pah=0.01)
    g("sabit")
    # masa: ayakları yere vidalı çelik masa, kelepçe halkası
    ty = 0.40
    kutu((1.55, 0.80, 0.035), (0, ty, 0.715), "masa_celik", pah=0.006, uvdon=False)
    for s in (-1, 1):
        for t in (-1, 1):
            kutu((0.06, 0.06, 0.715), (s * 0.68, ty + t * 0.31, 0), "siyah_metal"); kutu((0.13, 0.13, 0.01), (s * 0.68, ty + t * 0.31, 0), "siyah_metal", pah=0.002)
        kutu((0.04, 0.60, 0.04), (s * 0.68, ty, 0.12), "siyah_metal")
    kutu((1.36, 0.04, 0.04), (0, ty, 0.12), "siyah_metal"); carp(0, ty, 1.55, 0.80, 0.75)
    boru([(-0.045, 0, 0), (-0.045, 0, 0.05), (0, 0, 0.068), (0.045, 0, 0.05), (0.045, 0, 0)], 0.007, "celik", 8, (0, ty + 0.27, 0.75))
    mobilya("chair.shell-stacking", (0.0, ty - 0.92, 0), 0.0); mobilya("chair.shell-stacking", (0.0, ty + 0.85, 0), PI)
    mobilya("chair.shell-stacking", (2.35, -1.75, 0), 0.6)
    # kayıt cihazı, mikrofon, dosya, su
    z = 0.75
    kutu((0.26, 0.18, 0.055), (0.48, ty - 0.05, z), "plastik_siyah", 0.15, pah=0.008); kutu((0.10, 0.06, 0.003), (0.45, ty - 0.03, z + 0.055), "plastik_gri", 0.15, pah=0)
    kutu((0.012, 0.012, 0.006), (0.56, ty - 0.1, z + 0.054), "led_kirmizi", pah=0)
    donel([(0.05, 0), (0.055, 0.01), (0.01, 0.018), (0, 0.018)], (0.14, ty + 0.05, z), "plastik_siyah", 16); boru([(0.14, ty + 0.05, z + 0.015), (0.15, ty + 0.05, z + 0.12), (0.12, ty + 0.12, z + 0.20)], 0.004, "plastik_siyah", 6); silindir(0.011, 0.05, (0.12, ty + 0.13, z + 0.19), "plastik_siyah", 8)
    kutu((0.24, 0.33, 0.012), (-0.30, ty - 0.18, z), "karton", 0.12, pah=0.002); resim("tutanak"); yatay(0.21, 0.297, (-0.30, ty - 0.18, z + 0.0135), "resim_tutanak", 0.16)
    boru([(-0.10, ty - 0.24, z + 0.006), (-0.20, ty - 0.14, z + 0.018)], 0.004, "plastik_siyah", 6)
    donel([(0.03, 0), (0.036, 0.10), (0.034, 0.10), (0.028, 0.006), (0, 0.006)], (-0.60, ty + 0.12, z), "cam_kalin", 16)
    # güvenlik kamerası (köşede), havalandırma ve askılı lamba
    g("arka")
    kutu((0.07, 0.07, 0.12), (-hw + 0.25, hd - 0.05, 2.68), "boya_beyaz"); silindir(0.045, 0.20, (-hw + 0.30, hd - 0.20, 2.62), "boya_beyaz", 14, eksen="y", don=0.6)
    kutu((0.012, 0.012, 0.012), (-hw + 0.38, hd - 0.31, 2.64), "led_kirmizi", pah=0)
    kutu((0.5, 0.03, 0.26), (-1.9, hd - 0.015, 2.55), "kapi_celik", pah=0.004)
    for i in range(6):
        kutu((0.45, 0.02, 0.012), (-1.9, hd - 0.035, 2.58 + i * 0.036), "siyah_metal", pah=0)
    g("tavan")
    donel([(0.02, 0.24), (0.05, 0.22), (0.07, 0.15), (0.24, 0.02), (0.245, 0.0), (0.235, 0.0), (0.06, 0.13)], (0, ty, 1.98), "siyah_metal", 28)
    donel([(0, 0.0), (0.035, 0.02), (0.04, 0.05), (0.02, 0.10)], (0, ty, 2.01), "ampul", 14)
    boru([(0, ty, 2.2), (0, ty, h)], 0.006, "plastik_siyah", 6)
    g("sabit")

    def isik():
        lb = [nokta_isigi((0, ty, 2.0), 75, "#FFE9CC", 0.05, acik=math.radians(160)), nokta_isigi((0, ty, 1.9), 26, "#FFE9CC", 0.08)]
        gn = [alan_isigi((0, -hd + 0.4, h - 0.05), (0, 0, 0), 3.0, 0.4, 14, "#BFD2E6")]
        return {"gunduz": gn, "lamba": lb}
    return dict(isik_kur=isik, aydinlik={"gunduz": 0.012, "lamba": 0.075}, merkez=(0, -0.6, 1.5), bak=((0, -8.2, 8.0), (math.radians(47), 0, 0)))


# ====================================================================== SAVCI ODASI
def savci():
    hw, hd, h = 3.5, 3.0, 3.0
    malz("zemin", "balik_sirti", "#B99A78", 1.5, puruz=0.8)
    malz("duvar", "siva", "#7E8B72", 2.2); malz("lambri", "ceviz", "#A8836A", 1.1, puruz=0.9); malz("tavan_boya", "siva", "#D8D2C2", 2.6)
    malz("supurgelik", "ceviz", "#8F6C56", 0.9); malz("ceviz_koyu", "ceviz", "#9C785F", 0.9); malz("dograma", "ceviz", "#9C785F", 0.9)
    malz("deri_koyu", "deri", "#4A2A1E", 0.4); malz("perde", "kadife", "#6B2A26", 0.4); malz("hali_kirmizi", "hali", "#7C2F2A", 0.5); malz("hali_kenar", "hali", "#B79A62", 0.5)
    malz("panel", None, "#FFE9C8", tur="isik", isik=6.0); malz("ampul", None, "#FFDFA8", tur="isik", isik=8.0); malz("abajur", "keten", "#D9C49A", 0.4)
    malz("yesil_cam", None, "#1E5A3C", puruz=0.12); malz("manzara", "resim_manzara", "#FFFFFF", tur="gokyuzu"); malz("porselen", None, "#E6E3DA", puruz=0.2); malz("cay", None, "#8E2C0E", puruz=0.1)
    malz("kumas_siyah", "deri", "#2C2724", 0.4); malz("yesil_kapak", "plastik", "#2E4A3C", 0.4); malz("kirmizi_boya", "boya", "#8A2420", 0.6)
    zemin(hw, hd, "zemin"); tavan(hw, hd, h, "tavan_boya")
    pen_sol = [(-1.0, 0.9, 0.85, 2.45)]
    kapi = [(-0.55, 0.55, 0.0, 2.25)]
    D = duvarlari_kur(hw, hd, h, [(0, 1.15, "lambri", 0.010), (1.15, h, "duvar", 0)], {"on": kapi, "sol": pen_sol}, "duvar", supurge=("supurgelik", 0.14), cita=((1.15, 0.055, 0.035, "ceviz_koyu"), (0.98, 0.02, 0.02, "ceviz_koyu")))
    for a in ("arka", "sol", "sag", "on"):
        n = int(D[a].uz / 0.62)
        bos = {"sol": pen_sol, "on": kapi}.get(a, [])
        for i in range(n):
            u = -D[a].uz / 2 + (i + 0.5) * D[a].uz / n
            if any(q[0] - 0.3 < u < q[1] + 0.3 for q in bos) and a == "on":
                continue
            tepe = 0.62
            if any(q[0] - 0.3 < u < q[1] + 0.3 for q in bos):
                tepe = 0.52
            D[a].as_(lambda k, dn: kutu((D[a].uz / n - 0.12, 0.018, tepe), k, "lambri", dn, pah=0.010), u, 0.24, 0.018)
    pencere(D["sol"], *pen_sol[0], "dograma", "manzara", kanat=2, ustcam=0.35)
    # kadife perdeler
    g("sol")
    for s in (-1, 1):
        for i in range(7):
            y = 0.05 + s * (0.98 + i * 0.075)
            donel([(0.045, 0), (0.05, 0.6), (0.042, 1.4), (0.046, 2.45)], (-hw + 0.11 + 0.02 * (i % 2), y, 0.12), "perde", 8)
    boru([(-hw + 0.12, -1.55, 2.60), (-hw + 0.12, 1.65, 2.60)], 0.016, "pirinc", 10)
    g("on"); kapi_kanat(D["on"], -0.55, 0.55, 2.25, "ceviz_koyu", kol="pirinc")
    g("arka")
    kitaplik(-2.35, hd - 0.20, 0, 1.9, 2.35, 6, "ceviz_koyu", "kitaplar"); kitaplik(2.40, hd - 0.20, 0, 1.9, 2.35, 6, "ceviz_koyu", "kitaplar")
    cerceve((0.0, hd, 1.62), 0, 1.15, 0.80, "tablo", "pirinc", 0.05)
    cerceve((-0.88, hd, 1.85), 0, 0.42, 0.33, "diploma", "ceviz_koyu"); saat((0.92, hd, 2.1), 0.0, 0.15)
    g("sabit")
    # makam masası
    mx, my = 0.0, 1.25
    kutu((2.15, 0.98, 0.045), (mx, my, 0.735), "ceviz_koyu", pah=0.010, uvdon=False); kutu((2.05, 0.88, 0.06), (mx, my, 0.675), "ceviz_koyu", uvdon=False)
    for s in (-1, 1):
        kutu((0.55, 0.84, 0.675), (mx + s * 0.74, my, 0), "ceviz_koyu")
        for zz, k in ((0.08, 0.26), (0.36, 0.26)):
            kutu((0.42, 0.016, k), (mx + s * 0.74, my - 0.425, zz), "lambri", pah=0.008, uvdon=False)
    kutu((0.94, 0.02, 0.55), (mx, my - 0.36, 0.10), "lambri", uvdon=False); kutu((0.72, 0.46, 0.006), (mx, my + 0.2, 0.78), "deri_koyu", pah=0.002)
    carp(mx, my, 2.15, 1.0, 0.8)
    ofis_koltugu(mx, my + 0.98, 0.0, "kumas_siyah")
    bilgisayar(mx + 0.62, my + 0.05, 0.78, PI + 0.35, "ekran")
    # bankacı lambası, isimlik, dosyalar, terazi
    donel([(0.09, 0), (0.095, 0.015), (0.02, 0.03), (0.012, 0.05), (0.012, 0.30), (0, 0.31)], (mx - 0.80, my - 0.05, 0.78), "pirinc", 20)
    boru([(mx - 0.94, my - 0.05, 1.10), (mx - 0.66, my - 0.05, 1.10)], 0.055, "yesil_cam", 14); boru([(mx - 0.92, my - 0.05, 1.05), (mx - 0.68, my - 0.05, 1.05)], 0.018, "ampul", 8)
    kutu((0.34, 0.05, 0.065), (mx, my - 0.38, 0.78), "pirinc", pah=0.008); kagitlar(mx - 0.12, my + 0.05, 0.787, 4, "tutanak")
    for k in range(6):
        kutu((0.24, 0.33, 0.028), (mx - 0.45, my + 0.12, 0.78 + k * 0.029), ("karton", "yesil_kapak", "kirmizi_boya", "karton", "karton", "yesil_kapak")[k], 0.07 * (k % 3 - 1), pah=0.003)
    telefon_masa(mx + 0.95, my - 0.18, 0.78, PI + 0.3)
    tx, ty, tz = mx + 0.30, my - 0.28, 0.78
    donel([(0.075, 0), (0.08, 0.02), (0.02, 0.035), (0.010, 0.06), (0.010, 0.36), (0.018, 0.38), (0, 0.41)], (tx, ty, tz), "pirinc", 18)
    boru([(tx - 0.17, ty, tz + 0.345), (tx, ty, tz + 0.365), (tx + 0.17, ty, tz + 0.345)], 0.006, "pirinc", 8)
    for s in (-1, 1):
        for a in (-0.045, 0.045):
            boru([(tx + s * 0.17, ty, tz + 0.345), (tx + s * 0.17 + a, ty, tz + 0.17)], 0.0016, "pirinc", 4)
        donel([(0, 0), (0.035, 0.006), (0.058, 0.022), (0.054, 0.022), (0, 0.006)], (tx + s * 0.17, ty, tz + 0.155), "pirinc", 16)
    # misafir koltukları, sehpa, halı
    kutu((3.0, 2.3, 0.012), (0, -0.75, 0), "hali_kenar", pah=0.004); kutu((2.78, 2.08, 0.016), (0, -0.75, 0), "hali_kirmizi", pah=0.004)
    mobilya("chair.arm-classic", (-1.0, -0.62, 0.015), 0.5 , ton={0: "#B8A68A"}); mobilya("chair.arm-classic", (1.0, -0.62, 0.015), -0.5, ton={0: "#B8A68A"})
    mobilya("table.side-low", (0.0, -0.35, 0.015), 0.0, 0.85, carpis=False); carp(0, -0.35, 0.62, 0.5, 0.5); cay_bardagi((-0.08, -0.38, 0.485)); cay_bardagi((0.10, -0.30, 0.485))
    bayrak_direk(1.15, hd - 0.42)
    mobilya("plant.floor-tall", (hw - 0.42, 1.55, 0), 0.3)
    g("sag")
    mobilya("cabinet.wood-modern", (hw - 0.30, -0.95, 0), PI / 2, 0.92); mobilya("decor.vase-brass", (hw - 0.30, -1.65, 0.625), 0, 0.6); mobilya("decor.books", (hw - 0.32, -0.75, 0.625), PI / 2, 0.9)
    cerceve((hw, -0.95, 1.50), -PI / 2, 1.0, 0.66, "harita", "ceviz_koyu", 0.035)
    g("sabit")
    lx, ly = -hw + 0.55, hd - 1.05
    donel([(0.15, 0), (0.15, 0.02), (0.02, 0.04), (0.012, 0.06), (0.012, 1.42), (0, 1.43)], (lx, ly, 0), "pirinc", 18); donel([(0.21, 0), (0.14, 0.28), (0.135, 0.28), (0.205, 0)], (lx, ly, 1.36), "abajur", 24); donel([(0, 0), (0.035, 0.03), (0.02, 0.09)], (lx, ly, 1.42), "ampul", 12)
    carp(lx, ly, 0.3, 0.3, 1.6)
    g("tavan")
    for x in (-1.5, 1.5):
        donel([(0.19, 0.0), (0.20, 0.03), (0.20, 0.07), (0.0, 0.07)], (x, -0.3, h - 0.07), "pirinc", 28); donel([(0, -0.055), (0.10, -0.045), (0.18, 0.0)], (x, -0.3, h - 0.07), "panel", 24)
    g("sabit")

    def isik():
        gn = pencere_isiklari(170, gunes=(-0.72, -0.18, 0.55), gunes_guc=14)
        lb = [nokta_isigi((x, -0.3, h - 0.22), 52, "#FFE2B8", 0.12) for x in (-1.5, 1.5)] + [nokta_isigi((lx, ly, 1.5), 16, "#FFCF90", 0.05), nokta_isigi((mx - 0.8, my - 0.05, 1.0), 4, "#FFE0A8", 0.03)]
        return {"gunduz": gn, "lamba": lb}
    return dict(isik_kur=isik, aydinlik={"gunduz": 0.12, "lamba": 0.14}, merkez=(0, -0.4, 1.5), bak=((0, -8.2, 8.0), (math.radians(47), 0, 0)))


# ====================================================================== ADLİ TIP
def lab():
    hw, hd, h = 4.5, 3.0, 3.0
    malz("zemin", "epoksi", "#A9B4B2", 1.4, puruz=0.9)
    malz("fayans", "lab_fayans", "#C3CCCA", 1.2); malz("duvar", "siva", "#AEBBBA", 2.2); malz("tavan_boya", "siva", "#CFD4D2", 2.6); malz("supurgelik", "epoksi", "#7D8B8C", 0.8)
    malz("ceviz_koyu", "ceviz", "#8F7360", 0.9); malz("dograma", "boya", "#C2C7C6", 0.8); malz("dolap_beyaz", "boya", "#C4C8C6", 0.8, puruz=0.7); malz("tezgah_siyah", "epoksi", "#33383A", 0.8, puruz=0.8)
    malz("panel", None, "#F2F6FF", tur="isik", isik=7.0); malz("ampul", None, "#F4F7FF", tur="isik", isik=12.0); malz("negatoskop", "resim_afis_iskelet", "#FFFFFF", tur="ekran", isik=1.0)
    malz("manzara", "resim_manzara", "#FFFFFF", tur="gokyuzu"); malz("ortu", "keten", "#A9C4BE", 0.5); malz("lastik", "plastik", "#2A2D2F", 0.4)
    malz("sise_kahve", None, "#4A2208", puruz=0.12); malz("sise_mavi", None, "#1F4F74", puruz=0.12); malz("kirmizi_boya", "boya", "#B3231C", 0.6); malz("sari_boya", "boya", "#C9A21E", 0.6); malz("kumas_siyah", "deri", "#2A2C2E", 0.4)
    zemin(hw, hd, "zemin"); tavan(hw, hd, h, "tavan_boya")
    pen_sol = [(-0.9, 0.9, 1.45, 2.45)]; kapi = [(-0.6, 0.6, 0.0, 2.2)]
    D = duvarlari_kur(hw, hd, h, [(0, 2.05, "fayans", 0.008), (2.05, h, "duvar", 0)], {"on": kapi, "sol": pen_sol}, "duvar", cita=((2.05, 0.03, 0.018, "dograma"),))
    pencere(D["sol"], *pen_sol[0], "dograma", "manzara", kanat=2)
    g("on"); kapi_kanat(D["on"], -0.6, 0.6, 2.2, "dolap_beyaz")
    malz("celik", "celik", "#D5D8DA", 0.7, puruz=1.9, metal=1.0); malz("celik_mat", "celik", "#A9ADB0", 0.7, puruz=2.0, metal=1.0)
    # soğuk hava dolabı: arka duvarda çelik kapaklar
    g("arka")
    x0 = 0.55
    kutu((3.72, 0.55, 2.05), (x0 + 1.86, hd - 0.275, 0.0), "celik_mat", pah=0.01)
    for ix in range(4):
        for iy in range(3):
            c = (x0 + 0.49 + ix * 0.915, hd - 0.565, 0.13 + iy * 0.63)
            kutu((0.86, 0.045, 0.58), c, "celik", pah=0.012, uvdon=False)
            kutu((0.05, 0.05, 0.20), (c[0] + 0.33, c[1] - 0.03, c[2] + 0.19), "krom", pah=0.012); kutu((0.16, 0.004, 0.08), (c[0] - 0.18, c[1] - 0.024, c[2] + 0.40), "kagit", pah=0)
    carp(x0 + 1.86, hd - 0.3, 3.72, 0.62, 2.05)
    # evye ve tezgâh, üstünde cam dolap
    tx0, tx1 = -4.45, -0.35
    kutu((tx1 - tx0, 0.58, 0.82), ((tx0 + tx1) / 2, hd - 0.30, 0.06), "dolap_beyaz", pah=0.003); kutu((tx1 - tx0, 0.50, 0.06), ((tx0 + tx1) / 2, hd - 0.27, 0), "lastik", pah=0)
    n = 6
    for i in range(n):
        w = (tx1 - tx0) / n
        kutu((w - 0.012, 0.02, 0.60), (tx0 + (i + 0.5) * w, hd - 0.60, 0.09), "dolap_beyaz", pah=0.004); kutu((w - 0.012, 0.02, 0.15), (tx0 + (i + 0.5) * w, hd - 0.60, 0.715), "dolap_beyaz", pah=0.004)
        kutu((0.14, 0.02, 0.012), (tx0 + (i + 0.5) * w, hd - 0.622, 0.80), "celik", pah=0.003); kutu((0.14, 0.02, 0.012), (tx0 + (i + 0.5) * w, hd - 0.622, 0.64), "celik", pah=0.003)
    kutu((tx1 - tx0 + 0.02, 0.64, 0.035), ((tx0 + tx1) / 2, hd - 0.32, 0.88), "tezgah_siyah", pah=0.004)
    kutu((0.56, 0.42, 0.012), (-1.0, hd - 0.32, 0.912), "celik", pah=0.004); kutu((0.46, 0.33, 0.004), (-1.0, hd - 0.33, 0.922), "lastik", pah=0)
    boru([(-1.0, hd - 0.10, 0.91), (-1.0, hd - 0.10, 1.22), (-1.0, hd - 0.16, 1.30), (-1.0, hd - 0.28, 1.28), (-1.0, hd - 0.30, 1.20)], 0.012, "krom", 10)
    carp((tx0 + tx1) / 2, hd - 0.32, tx1 - tx0, 0.64, 0.92)
    for i in range(3):
        c = -3.75 + i * 0.95
        kutu((0.92, 0.32, 0.62), (c, hd - 0.16, 1.58), "dolap_beyaz", pah=0.004); kutu((0.86, 0.01, 0.56), (c, hd - 0.325, 1.61), "tezgah_siyah" if i == 1 else "dolap_beyaz", pah=0.003)
        kutu((0.10, 0.02, 0.012), (c + 0.32, hd - 0.34, 1.64), "celik", pah=0.003)
    afis((-0.62, hd, 1.55), 0.0, 0.36, 0.50, "afis_el")
    for i in range(9):
        x = -4.2 + i * 0.11
        donel([(0.03, 0), (0.034, 0.01), (0.034, 0.10), (0.014, 0.13), (0.014, 0.15), (0.018, 0.15), (0.018, 0.17), (0, 0.172)], (x, hd - 0.18 - 0.09 * (i % 2), 0.915), ("sise_kahve", "sise_mavi", "cam_kalin", "sise_kahve", "porselen2")[i % 4], 14)
    # mikroskop
    ux, uy, uz = -2.75, hd - 0.36, 0.915
    kutu((0.17, 0.24, 0.035), (ux, uy, uz), "plastik_beyaz", pah=0.012); kutu((0.05, 0.06, 0.26), (ux, uy + 0.08, uz + 0.03), "plastik_beyaz", pah=0.014); kutu((0.13, 0.13, 0.014), (ux, uy - 0.02, uz + 0.12), "lastik", pah=0.004)
    kutu((0.06, 0.16, 0.06), (ux, uy + 0.03, uz + 0.27), "plastik_beyaz", pah=0.016); silindir(0.02, 0.09, (ux, uy - 0.03, uz + 0.18), "krom", 12)
    for s in (-1, 1):
        boru([(ux + s * 0.024, uy - 0.02, uz + 0.32), (ux + s * 0.03, uy - 0.12, uz + 0.40)], 0.014, "lastik", 10)
    bilgisayar(-1.95, hd - 0.30, 0.915, 0.0, "ekran_lab")
    tepsi((-3.35, hd - 0.36, 0.915), 0.34, 0.24, mal="celik")
    # röntgen ışıklı pano ve iskelet levhası (sağ duvar)
    g("sag")
    kutu((0.06, 0.62, 0.84), (hw - 0.03, 0.62, 1.22), "boya_beyaz", pah=0.008); levha(0.56, 0.76, (hw - 0.062, 0.62, 1.26), "negatoskop", -PI / 2)
    dosya_dolabi(hw - 0.33, -0.30, -PI / 2, "dolap_beyaz", 4); dosya_dolabi(hw - 0.33, -0.80, -PI / 2, "dolap_beyaz", 4)
    kutu((0.30, 0.42, 0.24), (hw - 0.33, -0.5, 1.385), "karton", 0.06); yangin_tupu((hw - 0.14, -1.35, 0.55))
    g("sabit")
    mobilya("shelf.steel-modern", (hw - 0.42, -2.05, 0), PI / 2, 0.62) if False else None
    # otopsi masası: çelik, kenarlı, tekerlekli; üstünde örtülü beden
    ox, oy = 0.55, -0.55
    kutu((2.15, 0.82, 0.05), (ox, oy, 0.84), "celik", pah=0.010, uvdon=False)
    for a, b, w, d in ((0, 0.40, 2.15, 0.03), (0, -0.40, 2.15, 0.03), (1.06, 0, 0.03, 0.82), (-1.06, 0, 0.03, 0.82)):
        kutu((w, d, 0.045), (ox + a, oy + b, 0.885), "celik", pah=0.006)
    kutu((0.55, 0.42, 0.62), (ox, oy, 0.22), "celik_mat", pah=0.02); kutu((1.2, 0.55, 0.06), (ox, oy, 0.15), "celik_mat", pah=0.01)
    for s in (-1, 1):
        for t in (-1, 1):
            silindir(0.06, 0.035, (ox + s * 0.52, oy + t * 0.24, 0.065), "lastik", 16, eksen="x"); kutu((0.03, 0.03, 0.09), (ox + s * 0.52, oy + t * 0.24, 0.08), "celik_mat")
    ortulu_beden(ox, oy, 0.885); carp(ox, oy, 2.15, 0.85, 1.1)
    # alet sehpası
    ax, ay = ox - 1.65, oy - 0.25
    for s in (-1, 1):
        for t in (-1, 1):
            kutu((0.022, 0.022, 0.82), (ax + s * 0.28, ay + t * 0.19, 0.05), "krom", pah=0.004); silindir(0.03, 0.02, (ax + s * 0.28 - 0.01, ay + t * 0.19, 0.03), "lastik", 12, eksen="x")
    for z in (0.30, 0.85):
        tepsi((ax, ay, z), 0.62, 0.44, mal="celik")
    kutu((0.54, 0.36, 0.004), (ax, ay, 0.859), "ortu", pah=0)
    for i in range(6):
        x = ax - 0.20 + i * 0.07
        boru([(x, ay - 0.10, 0.868), (x + 0.004, ay + 0.06, 0.868)], 0.0045, "krom", 6); kutu((0.012, 0.05, 0.003), (x + 0.004, ay + 0.08, 0.866), "krom", pah=0)
    donel([(0, 0), (0.05, 0), (0.075, 0.045), (0.072, 0.045), (0.048, 0.006), (0, 0.006)], (ax + 0.22, ay + 0.02, 0.862), "celik", 18); carp(ax, ay, 0.62, 0.44, 0.9)
    # rapor masası (sol ön), koltuk, atık kovaları, tabure
    masa(-3.45, -1.55, PI / 2, 1.45, 0.70, "dolap_beyaz", keson=True); bilgisayar(-3.50, -1.35, 0.75, PI / 2 + PI, "ekran_lab"); kagitlar(-3.42, -1.95, 0.75, 4, "tutanak"); ofis_koltugu(-2.62, -1.5, -PI / 2, "kumas_siyah")
    for x, m in ((3.95, "sari_boya"), (3.50, "kirmizi_boya")):
        kutu((0.36, 0.38, 0.60), (x, -2.65, 0.02), m, pah=0.03); kutu((0.39, 0.41, 0.05), (x, -2.65, 0.62), m, pah=0.015)
    carp(3.72, -2.65, 0.9, 0.42, 0.65); mobilya("stool.bar-metal", (-2.5, 1.75, 0), 0.4, 0.72)
    g("tavan")
    # ameliyat lambası: kolu tavanda
    boru([(ox + 0.5, oy + 0.3, h), (ox + 0.5, oy + 0.3, 2.55), (ox + 0.1, oy + 0.1, 2.42), (ox, oy, 2.30)], 0.022, "boya_beyaz", 10)
    donel([(0.0, 0.10), (0.16, 0.09), (0.31, 0.03), (0.32, 0.0), (0.30, 0.0), (0, 0.02)], (ox, oy, 2.20), "boya_beyaz", 28)
    for i in range(7):
        a = i * PI / 3
        r = 0 if i == 6 else 0.18
        donel([(0.055, 0.0), (0, -0.002)], (ox + r * math.cos(a), oy + r * math.sin(a), 2.203), "ampul", 12)
    for x in (-3.0, 0.0, 3.0):
        for y in (-1.6, 1.4):
            tavan_paneli(x, y, h)
    g("sabit")

    def isik():
        gn = pencere_isiklari(170, gunes=(-0.72, -0.15, 0.45), gunes_guc=10)
        lb = [alan_isigi((x, y, h - 0.05), (0, 0, 0), 1.15, 0.28, 34, "#F0F5FF") for x in (-3.0, 0.0, 3.0) for y in (-1.6, 1.4)]
        lb += [nokta_isigi((ox, oy, 2.16), 60, "#F6F8FF", 0.2, acik=math.radians(75))]
        return {"gunduz": gn, "lamba": lb}
    return dict(isik_kur=isik, merkez=(0, -1.2, 1.5), bak=((0, -8.2, 8.0), (math.radians(47), 0, 0)))


def ortulu_beden(x, y, z):
    """Çarşafla örtülü beden: yalnızca kumaşın altındaki biçim seçilir."""
    nx, ny = 66, 30
    L_, W = 2.02, 0.98
    bm = bmesh.new()
    v = []
    def bic(u, w):
        # u: 0 baş .. 1 ayak; w: -1..1 yan
        def tum(cu, cw, ru, rw, h): return h * math.exp(-(((u - cu) / ru) ** 2 + ((w - cw) / rw) ** 2))
        a = max(tum(0.075, 0, 0.062, 0.24, 0.20), tum(0.24, 0, 0.13, 0.52, 0.185), tum(0.42, 0, 0.16, 0.44, 0.165), tum(0.68, -0.20, 0.22, 0.17, 0.12), tum(0.68, 0.20, 0.22, 0.17, 0.12), tum(0.945, -0.16, 0.028, 0.12, 0.19), tum(0.945, 0.16, 0.028, 0.12, 0.19))
        return a
    for j in range(ny + 1):
        w = -1.32 + 2.64 * j / ny
        for i in range(nx + 1):
            u = i / nx
            ww = max(-1, min(1, w))
            h = bic(u, ww) + 0.012
            kr = 0.006 * math.sin(26 * u + 5 * w) * math.sin(9 * w + 2.0 * u) + 0.004 * math.sin(47 * u - 11 * w)
            zz = z + h + kr * (1 - abs(ww) * 0.4)
            yy = w * W / 2
            if abs(w) > 0.86:
                k = min(1.0, (abs(w) - 0.86) / 0.46)
                yy = math.copysign(0.86 * W / 2 + 0.018 + 0.012 * math.sin(38 * u) * k, w); zz = z + 0.055 - k * 0.24 + 0.012 * math.sin(21 * u)
            v.append(bm.verts.new((x - L_ / 2 + u * L_, y + yy, zz)))
    for j in range(ny):
        for i in range(nx):
            k = j * (nx + 1) + i
            bm.faces.new((v[k], v[k + 1], v[k + nx + 2], v[k + nx + 1]))
    return ekle(bm, "ortu")


ODALAR = {"firin": firin, "ofis": ofis, "sorgu": sorgu, "savci": savci, "lab": lab}

if __name__ == "__main__":
    for ad in [a for a in sys.argv[1:] if not a.startswith("--")]:
        baslat()
        L.PENCERELER.clear()
        temel_malzemeler()
        malz("cam_kalin", None, "#C9D8D8", tur="cam")
        malz("cam_mavi", None, "#7FB2D6", tur="cam")
        malz("porselen2", None, "#DAD7CE", puruz=0.2)
        s = ODALAR[ad]()
        bitir(ad, s["isik_kur"], boy=1024 if HIZLI else 2048, ornek=16 if HIZLI else 96, merkez=s["merkez"], bak=s["bak"] if "--bak" in sys.argv else None, aydinlik=s.get("aydinlik"))
