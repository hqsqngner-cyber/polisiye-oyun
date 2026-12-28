"""Gerçekçi yüzey dokuları: assets/pbr/<ad>_renk.webp ve <ad>_normal.webp (rg = normal, b = pürüzlülük).

python3 tools/pbr_uret.py MOBILYA_KLASORU ENVIROPACKS_ASSET_KLASORU
Kaynaklar CC0 (Poly Haven, ambientCG; bkz. docs/LISANSLAR.md); fayans, karo, ekmek kabuğu, epoksi gibi
yüzeyler burada hesaplanır. "notr" işaretli dokular ortalaması açık griye çekilmiş dokulardır; oyunda renkle çarpılır.
"""
import os, sys
import numpy as np
from PIL import Image

HEDEF = "assets/pbr"
rng = np.random.default_rng(7)


def ac(yol, boy=None):
    im = Image.open(yol).convert("RGB")
    if boy and im.size != (boy, boy):
        im = im.resize((boy, boy), Image.LANCZOS)
    return np.asarray(im, np.float32) / 255.0


def kaydet(ad, renk, normal, puruz):
    os.makedirs(HEDEF, exist_ok=True)
    r = Image.fromarray((np.clip(renk, 0, 1) * 255).astype(np.uint8))
    r.save(f"{HEDEF}/{ad}_renk.webp", quality=90, method=6)
    n = np.dstack([normal[..., 0], normal[..., 1], puruz if puruz.ndim == 2 else puruz[..., 0]])
    Image.fromarray((np.clip(n, 0, 1) * 255).astype(np.uint8)).save(f"{HEDEF}/{ad}_normal.webp", quality=90, method=6)


def notr(c, ort=0.80, doy=0.25, kontrast=1.0):
    """Rengi griye çeker, ortalamayı sabitler; doy: kalan renk payı."""
    g = c.mean(axis=2, keepdims=True)
    c = g + (c - g) * doy
    c = (c - c.mean()) * kontrast + c.mean()
    return c * (ort / max(1e-3, c.mean()))


def gurultu(boy, olcek, tohum=0, oktav=4):
    """Kenarları birleşen yumuşak gürültü, 0..1."""
    r = np.random.default_rng(tohum)
    out = np.zeros((boy, boy), np.float32)
    g, top = 1.0, 0.0
    for o in range(oktav):
        k = min(boy, olcek * 2 ** o)
        a = r.random((k, k), np.float32)
        a = np.pad(a, 2, mode="wrap")
        im = Image.fromarray(a).resize((boy * (k + 4) // k,) * 2, Image.BICUBIC)
        p = 2 * boy // k
        out += np.asarray(im)[p:p + boy, p:p + boy] * g
        top += g
        g *= 0.5
    return np.clip(out / top, 0, 1)


def normal_yap(h, guc):
    dx = (np.roll(h, -1, 1) - np.roll(h, 1, 1)) * guc
    dy = (np.roll(h, -1, 0) - np.roll(h, 1, 0)) * guc
    n = np.dstack([-dx, dy, np.ones_like(h)])
    n /= np.linalg.norm(n, axis=2, keepdims=True)
    return n * 0.5 + 0.5


def karolar(boy, adet_x, adet_y, derz, pah, kaydir=False):
    """Karo ızgarası: (yükseklik 0..1, karo no, derz maskesi)."""
    y, x = np.mgrid[0:boy, 0:boy].astype(np.float32) / boy
    sy = np.floor(y * adet_y)
    if kaydir:
        x = (x + (sy % 2) * 0.5 / adet_x) % 1.0
    sx = np.floor(x * adet_x)
    fx, fy = x * adet_x - sx, y * adet_y - sy
    gx, gy = np.minimum(fx, 1 - fx) / adet_x, np.minimum(fy, 1 - fy) / adet_y
    d = np.minimum(gx, gy)
    h = np.clip((d - derz) / pah, 0, 1)
    h = h * h * (3 - 2 * h)
    return h, (sy * adet_x + sx).astype(int), 1 - np.clip((d - derz * 0.7) / (derz * 0.6), 0, 1)


def karo_dokusu(ad, boy, ax, ay, renkler, derz_renk, derz=0.0035, pah=0.006, oynama=0.03, puruz=0.12, kir=0.05, kaydir=False, secim=None, benek=0.0):
    h, no, m = karolar(boy, ax, ay, derz, pah, kaydir)
    r = np.random.default_rng(len(ad) * 31)
    n_karo = ax * ay
    ren = np.array([[int(c[i:i + 2], 16) / 255 for i in (1, 3, 5)] for c in renkler], np.float32)
    idx = r.integers(0, len(ren), n_karo) if secim is None else np.array([secim(i % ax, i // ax) for i in range(n_karo)])
    taban = ren[idx] * (1 + r.normal(0, oynama, (n_karo, 1)))
    c = taban[no]
    leke = gurultu(boy, 6, 3)
    c = c * (1 - kir * leke[..., None])
    if benek:
        b = gurultu(boy, 256, 5, 1)
        c = c * (1 + benek * (b[..., None] - 0.5))
    dr = np.array([int(derz_renk[i:i + 2], 16) / 255 for i in (1, 3, 5)], np.float32) * (0.85 + 0.3 * gurultu(boy, 40, 9)[..., None])
    c = c * (1 - m[..., None]) + dr * m[..., None]
    egim = r.normal(0, 0.012, (n_karo, 2))[no]  # her karo çok hafif eğri: yansımalar karodan karoya kırılır
    nn = normal_yap(h + gurultu(boy, 5, 8) * 0.10, 14.0)
    nn[..., :2] += egim * (1 - m[..., None])
    p = puruz + 0.10 * leke + (0.85 - puruz) * m
    kaydet(ad, c, nn, p)


def main():
    mob, env = sys.argv[1], sys.argv[2]

    def f(ad, cikti, islem=None, puruz=None, boy=512):
        d = f"{mob}/{ad}/0_"
        c, n, o = ac(d + "renk.webp", boy), ac(d + "normal.webp", boy), ac(d + "orm.webp", boy)
        p = o[..., 1]
        if puruz:
            p = np.clip((p - p.mean()) * puruz[1] + puruz[0], 0.04, 1)
        kaydet(cikti, islem(c) if islem else c, n, p)

    f("floor.oak", "mese_parke", puruz=(0.42, 1.0))
    f("floor.oak-herringbone", "balik_sirti", puruz=(0.38, 1.0))
    f("floor.walnut", "eski_tahta")
    f("floor.tile", "tas_karo", puruz=(0.35, 1.0))
    f("floor.stone", "mozaik")
    f("floor.terrazzo", "terrazzo", lambda c: notr(c, 0.62, 0.35), (0.30, 1.0))
    f("floor.concrete", "beton_zemin", lambda c: notr(c, 0.55, 0.12, 0.8), (0.48, 1.0))
    f("floor.carpet-wool", "hali", lambda c: notr(c, 0.72, 0.2))
    f("timber.grey-oak", "acik_mese", lambda c: notr(c, 0.72, 0.8, 1.1))
    f("wall.oak", "mese")
    f("wall.walnut", "ceviz", lambda c: c * np.array([0.80, 0.70, 0.62]), (0.42, 1.0))
    f("wall.brick-red", "tugla")
    f("wall.brick-white", "beyaz_tugla")
    f("wall.concrete", "beton", lambda c: notr(c, 0.62, 0.3))
    f("wall.plaster-white", "siva", lambda c: notr(c, 0.86, 0.10, 0.45), (0.82, 0.6))
    f("wall.plaster-clay", "kaba_siva", lambda c: notr(c, 0.84, 0.10, 1.1), (0.85, 0.6))
    f("wall.stone", "kesme_tas")
    f("fabric.leather", "deri", lambda c: notr(c, 0.62, 0.0, 1.2), (0.48, 1.0))
    f("fabric.linen", "keten", lambda c: notr(c, 0.80, 0.0, 1.6))
    f("fabric.velvet", "kadife", lambda c: notr(c, 0.75, 0.0, 1.5))
    f("fabric.boucle", "ekose")

    def e(kl, on, cikti, r, n, p, islem=None, boy=1024, puruz=None):
        d = f"{env}/{kl}/{on}"
        pp = ac(d + p, boy)[..., 0]
        if puruz:
            pp = np.clip((pp - pp.mean()) * puruz[1] + puruz[0], 0.04, 1)
        c = ac(d + r, boy)
        kaydet(cikti, islem(c) if islem else c, ac(d + n, boy), pp)

    e("Metal009_2K-JPG", "Metal009_2K_", "celik", "Color.jpg", "Normal.jpg", "Roughness.jpg", lambda c: notr(c, 0.72, 0.1), 512)
    e("Metal035_2K-JPG", "Metal035_2K_", "pirinc", "Color.jpg", "Normal.jpg", "Roughness.jpg", None, 512)
    e("Plastic_2K-JPG", "Plastic_", "plastik", "basecolor.jpg", "normal.jpg", "roughness.jpg", lambda c: notr(c, 0.80, 0.0, 0.8), 512, (0.45, 1.0))
    e("WoodFloor041_2K-JPG", "WoodFloor041_2K_", "genis_parke", "Color.jpg", "Normal.jpg", "Roughness.jpg")
    e("brown_planks_04_2k_jpg", "brown_planks_04_", "kalas", "diff_2k.jpg", "nor_2k.jpg", "rough_2k.jpg")
    e("Wood027_2K-JPG", "Wood027_2K_", "ahsap", "Color.jpg", "Normal.jpg", "Roughness.jpg")
    e("Fabric026_2K-JPG", "Fabric026_2K_", "kumas", "Color.jpg", "Normal.jpg", "Roughness.jpg", lambda c: notr(c, 0.75, 0.0, 0.6), 512)
    e("forrest_ground_03_2k_jpg", "forrest_ground_03_", "toprak", "diff_2k.jpg", "nor_2k.jpg", "rough_2k.jpg")
    e("aerial_grass_rock_2k_jpg", "aerial_grass_rock_", "yamac", "diff_2k.jpg", "nor_2k.jpg", "rough_2k.jpg")
    e("rock_05_2k_jpg", "rock_05_", "kaya", "diff_2k.jpg", "nor_2k.jpg", "rough_2k.jpg")
    e("sandstone_cracks_2k_jpg", "sandstone_cracks_", "sur_tasi", "diff_2k.jpg", "nor_2k.jpg", "rough_2k.jpg")
    e("bark_brown_02_2k_jpg", "bark_brown_02_", "kabuk", "diff_2k.jpg", "nor_2k.jpg", "rough_2k.jpg", None, 512)

    # 1 m'lik döşeme: 15 cm beyaz sırlı fayans, 10x20 metro fayansı, 25 cm laboratuvar fayansı, 25 cm çimento karo
    karo_dokusu("fayans", 1024, 6, 6, ["#E9E6DC", "#E6E3D8", "#ECE9E0"], "#A9A497", oynama=0.012, puruz=0.10)
    karo_dokusu("metro", 1024, 5, 10, ["#E8E8E4", "#E4E5E1"], "#8D8E8C", oynama=0.012, puruz=0.08, kaydir=True)
    karo_dokusu("lab_fayans", 1024, 4, 4, ["#DDE5E4", "#DAE3E3"], "#9FA9AA", oynama=0.008, puruz=0.10, derz=0.002)
    karo_dokusu("dama_karo", 1024, 4, 4, ["#D8CDB6", "#7C3E2E"], "#8B8172", oynama=0.05, puruz=0.26, kir=0.22, derz=0.002, pah=0.004, secim=lambda x, y: (x + y) % 2, benek=0.18)
    karo_dokusu("kirmizi_karo", 1024, 5, 5, ["#8E4F38", "#97573D", "#864833"], "#6F655A", oynama=0.07, puruz=0.34, kir=0.25, secim=None, benek=0.15)

    # epoksi (vinil) zemin: ince benekli, parlak
    b = 512
    g = gurultu(b, 128, 1, 2)
    c = np.array([0.70, 0.74, 0.74], np.float32) * (0.93 + 0.14 * g[..., None]) * (0.95 + 0.1 * gurultu(b, 5, 2)[..., None])
    kaydet("epoksi", c, normal_yap(gurultu(b, 24, 3) * 0.25, 3.0), 0.20 + 0.16 * gurultu(b, 9, 4))
    # ekmek kabuğu: altın kahve, üstte koyu, un tozu
    g1, g2 = gurultu(b, 5, 11), gurultu(b, 40, 12)
    t = np.clip(0.15 + 0.9 * g1 + 0.25 * (g2 - 0.5), 0, 1)[..., None]
    c = np.array([0.80, 0.53, 0.25]) * (1 - t) + np.array([0.50, 0.24, 0.08]) * t
    un = np.clip((gurultu(b, 12, 13) - 0.56) * 5, 0, 1)[..., None] * 0.45
    kaydet("ekmek", c * (1 - un) + np.array([0.90, 0.84, 0.74]) * un, normal_yap(g2 * 0.5 + gurultu(b, 90, 14, 2) * 0.3, 6.0), 0.55 + 0.2 * g2)
    # dökme demir / siyah saç: kurumlu
    g = gurultu(b, 30, 21)
    c = np.array([0.10, 0.095, 0.09]) * (0.7 + 0.7 * g[..., None])
    kaydet("dokme", c, normal_yap(gurultu(b, 120, 22, 2) * 0.5, 5.0), 0.48 + 0.25 * g)
    # boyalı sac (dolap, radyatör): portakal kabuğu dokusu, notr
    c = np.full((b, b, 3), 0.86, np.float32) * (0.97 + 0.05 * gurultu(b, 6, 31)[..., None])
    kaydet("boya", c, normal_yap(gurultu(b, 80, 32, 2) * 0.35, 1.6), 0.34 + 0.12 * gurultu(b, 7, 33))


if __name__ == "__main__":
    main()
