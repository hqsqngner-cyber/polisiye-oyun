"""Pencere ve vitrin arkası oda görüntülerini (tools/blender/ic_uret.py çıktısı) gürültüden arındırıp diziye dizer.

python3 tools/vitrin_diz.py KLASOR OIDN_KLASORU  ->  assets/sehir/vitrin.webp (6 sütun x 4 satır, 512 px)
"""
import os, sys
import numpy as np
from PIL import Image

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from isik_haritasi import temizle

SIRA = ["market", "kuafor", "giyim", "lokanta", "buro", "kasap", "tekno", "kitap", "ev0", "ev1", "ev2", "ev3", "ofis0", "ofis1", "okul", "hol", "firin", "eczane", "spor", "otel", "atolye"]
B = 512
kl, oidn = sys.argv[1], sys.argv[2]
out = Image.new("RGB", (B * 6, B * 4), (30, 28, 26))
for i, ad in enumerate(SIRA):
    if not os.path.exists(f"{kl}/{ad}.npy"):
        continue
    a = temizle(np.load(f"{kl}/{ad}.npy").copy(), oidn).clip(0, None)
    p = a.mean(2)
    a = a * (0.34 / max(1e-3, np.median(p[p > 1e-4])))
    a = a / (1 + a * 0.35) * 1.25  # parlak lambaları yumuşat
    s = np.where(a <= 0.0031308, a * 12.92, 1.055 * np.power(np.maximum(a, 1e-8), 1 / 2.4) - 0.055)
    im = Image.fromarray((s.clip(0, 1) * 255).astype(np.uint8)).resize((B, B), Image.LANCZOS)
    out.paste(im, ((i % 6) * B, (i // 6) * B))
out.save("assets/sehir/vitrin.webp", quality=88, method=4)
