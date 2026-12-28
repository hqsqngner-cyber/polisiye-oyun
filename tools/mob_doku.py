"""Poly Haven mobilya dokusunu oyun biçimine çevirir (odalib.py çağırır):
renk (saydamsa RGBA) ve normal (rg) + pürüzlülük (b)."""
import json, sys
import numpy as np
from PIL import Image

kl, j, hedef, boy = sys.argv[1], json.loads(sys.argv[2]), sys.argv[3], int(sys.argv[4])


def ac(ad, kip="RGB"):
    im = Image.open(f"{kl}/{j[ad]}").convert(kip)
    return im.resize((boy, boy), Image.LANCZOS) if im.size != (boy, boy) else im


r = np.asarray(ac("renk", "RGBA" if j["a"] != "OPAQUE" else "RGB")).astype(np.float32)
r[..., :3] *= np.array(j["c"][:3]) ** (1 / 2.2)
Image.fromarray(r.clip(0, 255).astype(np.uint8)).save(hedef + "_renk.webp", quality=88, method=6)
n = np.asarray(ac("normal")).copy() if "normal" in j else np.full((boy, boy, 3), 128, np.uint8)
n[..., 2] = np.asarray(ac("orm"))[..., 1] if "orm" in j else int(255 * j["r"])
Image.fromarray(n).save(hedef + "_normal.webp", quality=88, method=6)
