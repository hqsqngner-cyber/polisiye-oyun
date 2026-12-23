#!/usr/bin/env python3
"""Oyunun yüzey dokularını üretir (assets/doku/*.png). Dışarıdan görsel kullanılmaz; hepsi burada hesaplanır.

Kullanım: python3 tools/doku_uret.py     (numpy ve Pillow gerekir)

Her doku kenarları birbirini tutan (tekrarlanabilir) 512x512 bir ayrıntı haritasıdır:
  R = renk tonu çarpanı (0,5 = değişmez), G ve B = yüzey normali (x, y; 0,5 = düz), A = pürüzlülük.
Rengi gölgelendirici verir (scripts/game/golge/*.gdshader); aynı tuğla dokusu her renge boyanabilir.
gurultu.png farklıdır: dört kanalında dört ayrı yumuşak gürültü vardır (kir, su birikintisi, renk oynaması).
"""
from pathlib import Path

import numpy as np
from PIL import Image

N = 512
OUT = Path(__file__).resolve().parent.parent / "assets" / "doku"
Y, X = np.mgrid[0:N, 0:N].astype(np.float32) / N


def noise(cells: int, seed: int, octaves: int = 4, n: int = N) -> np.ndarray:
    """Tekrarlanan yumuşak değer gürültüsü, 0..1."""
    rng = np.random.default_rng(seed)
    y, x = np.mgrid[0:n, 0:n].astype(np.float32) / n
    out = np.zeros((n, n), np.float32)
    amp, total = 1.0, 0.0
    for o in range(octaves):
        c = cells * 2**o
        g = rng.random((c, c), dtype=np.float32)
        fx, fy = x * c, y * c
        ix, iy = fx.astype(int), fy.astype(int)
        tx, ty = fx - ix, fy - iy
        tx, ty = tx * tx * (3 - 2 * tx), ty * ty * (3 - 2 * ty)
        ix1, iy1 = (ix + 1) % c, (iy + 1) % c
        out += amp * ((g[iy, ix] * (1 - tx) + g[iy, ix1] * tx) * (1 - ty) + (g[iy1, ix] * (1 - tx) + g[iy1, ix1] * tx) * ty)
        total += amp
        amp *= 0.5
    out /= total
    return (out - out.min()) / (out.max() - out.min())


def smooth(a: float, b: float, v: np.ndarray) -> np.ndarray:
    t = np.clip((v - a) / (b - a), 0, 1)
    return t * t * (3 - 2 * t)


def cracks(cells: int, seed: int, width: float) -> np.ndarray:
    """İnce çatlak çizgileri (gürültünün orta değerinden geçtiği yerler), 0..1."""
    v = noise(cells, seed, 5)
    mask = smooth(0.55, 0.75, noise(3, seed + 9, 2))
    return (1 - smooth(0.0, width, np.abs(v - 0.5))) * mask


def save(name: str, tone: np.ndarray, height: np.ndarray, rough: np.ndarray, bump: float) -> None:
    gx = (np.roll(height, -1, 1) - np.roll(height, 1, 1)) * bump
    gy = (np.roll(height, -1, 0) - np.roll(height, 1, 0)) * bump
    inv = 1 / np.sqrt(gx * gx + gy * gy + 1)
    ch = [tone, 0.5 - gx * inv * 0.5, 0.5 + gy * inv * 0.5, rough]
    img = np.stack([np.clip(c, 0, 1) * 255 + 0.5 for c in ch], -1).astype(np.uint8)
    Image.fromarray(img, "RGBA").save(OUT / f"{name}.png")


def grid(cols: int, rows: int, gap: float, shift: float = 0.0, seed: int = 1, bevel: float = 0.02):
    """Derzli karo/tuğla düzeni: (iç maskesi 0..1, parça başına rastgele sayı, parça içi x)."""
    r = np.floor(Y * rows).astype(int)
    fx = X * cols + (r % 2) * shift
    c = np.floor(fx).astype(int) % cols
    u, v = fx - np.floor(fx), Y * rows - r
    dx = np.minimum(u, 1 - u) / cols
    dy = np.minimum(v, 1 - v) / rows
    inner = smooth(gap, gap + bevel, np.minimum(dx, dy))
    rnd = np.random.default_rng(seed).random((rows, cols), dtype=np.float32)[r, c]
    return inner, rnd, u


def main() -> None:
    OUT.mkdir(parents=True, exist_ok=True)
    fine = noise(64, 3, 3)
    mid = noise(12, 4, 4)
    low = noise(4, 5, 4)

    # tuğla: 4x12, yarım kaydırmalı
    m, rnd, _ = grid(4, 12, 0.004, 0.5, 11, 0.007)
    tone = 0.80 * (1 - m) + m * (0.40 + 0.17 * rnd + 0.10 * (fine - 0.5) + 0.06 * (low - 0.5))
    save("tugla", tone, m * (0.7 + 0.3 * fine) + rnd * 0.12 * m, 0.92 - 0.10 * m * rnd, 3.2)

    # sıva: hafif dalgalı, seyrek çatlak
    cr = cracks(5, 21, 0.012)
    save("siva", 0.50 + 0.10 * (low - 0.5) + 0.05 * (mid - 0.5) + 0.04 * (fine - 0.5) - 0.12 * cr,
         0.5 * fine + 0.7 * mid - 0.6 * cr, 0.90 + 0.06 * fine, 1.1)

    # asfalt: çakıl taneleri, yamalar, çatlaklar
    grains = np.random.default_rng(8).random((N, N), dtype=np.float32)
    grains = (grains + np.roll(grains, 1, 0) + np.roll(grains, 1, 1) + np.roll(grains, 1, (0, 1))) / 4
    cr = cracks(4, 33, 0.010)
    save("asfalt", 0.46 + 0.34 * (grains - 0.5) + 0.12 * (low - 0.5) + 0.06 * (mid - 0.5) - 0.17 * cr,
         0.5 * grains - 0.9 * cr, 0.90 - 0.10 * low, 1.3)

    # kaldırım: 4x4 beton karo, pahlı kenar
    m, rnd, _ = grid(4, 4, 0.004, 0.0, 41, 0.010)
    save("kaldirim", 0.30 * (1 - m) + m * (0.46 + 0.10 * rnd + 0.08 * (mid - 0.5) + 0.07 * (fine - 0.5)),
         m + 0.10 * fine, 0.88 - 0.06 * rnd, 3.0)

    # parke: 8 sıra tahta, damar çizgileri
    m, rnd, u = grid(2, 8, 0.0016, 0.37, 51, 0.004)
    row = np.floor(Y * 8)
    grain = noise(4, 52, 4)
    lines = np.sin((Y * 8 * 9 + 5.0 * grain + rnd * 40 + row * 3.1) * 2 * np.pi / 2) * 0.5 + 0.5
    # boyuna uzayan ince damar
    streak = noise(64, 53, 2)[:, (np.arange(N) // 24) * 24]
    save("parke", 0.18 * (1 - m) + m * (0.40 + 0.16 * rnd + 0.07 * lines + 0.09 * (streak - 0.5)),
         m + 0.10 * lines, 0.52 + 0.16 * lines, 2.2)

    # fayans: 4x4 parlak karo, açık derz
    m, rnd, _ = grid(4, 4, 0.005, 0.0, 61, 0.007)
    save("fayans", 0.34 * (1 - m) + m * (0.49 + 0.045 * rnd + 0.02 * (low - 0.5)), m, 0.85 - 0.60 * m, 2.6)

    # çim: kısa, yönlü fırça izleri
    rng = np.random.default_rng(71)
    g = np.full((N, N), 0.40, np.float32)
    for _ in range(9000):
        x, y, a = rng.integers(0, N), rng.integers(0, N), rng.uniform(-0.5, 0.5)
        ln, t = rng.integers(6, 15), rng.uniform(0.28, 0.72)
        k = np.arange(ln)
        g[(y - k) % N, (x + (k * a)).astype(int) % N] = t + 0.10 * k / ln
    g = (g + np.roll(g, 1, 1)) / 2
    save("cim", g + 0.12 * (low - 0.5), g, np.full((N, N), 0.95), 1.6)

    n = 256
    img = np.stack([noise(c, s, o, n) * 255 + 0.5 for c, s, o in [(4, 81, 5), (6, 82, 4), (3, 83, 3), (24, 84, 3)]], -1)
    Image.fromarray(img.astype(np.uint8), "RGBA").save(OUT / "gurultu.png")


if __name__ == "__main__":
    main()
