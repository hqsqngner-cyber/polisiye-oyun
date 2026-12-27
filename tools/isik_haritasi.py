"""Pişen ışık haritalarını ve panoramaları oyuna çevirir (odalib.bitir çağırır):
<ad>_gunduz.webp, <ad>_lamba.webp (sRGB kodlu, değer / olcek), _pan dosyaları ve <ad>.json."""
import ctypes, json, os, sys
import numpy as np
from PIL import Image


def exr(yol):
    import OpenEXR
    with OpenEXR.File(yol) as f:
        k = f.channels()
        a = k["RGB"].pixels if "RGB" in k else (k["RGBA"].pixels[..., :3] if "RGBA" in k else np.dstack([k[c].pixels for c in "RGB"]))
    return np.nan_to_num(np.asarray(a, np.float32)).clip(0, 1e4)


def temizle(a, kl):
    """Işık haritasındaki pişirme gürültüsünü Open Image Denoise (Blender'ın içindeki, Apache 2.0) ile giderir."""
    d = ctypes.CDLL(os.path.join(kl, "libOpenImageDenoise.so.2"))
    P, S, I = ctypes.c_void_p, ctypes.c_size_t, ctypes.c_int
    for ad, ar, r in (("oidnNewDevice", [I], P), ("oidnCommitDevice", [P], None), ("oidnNewFilter", [P, ctypes.c_char_p], P),
                      ("oidnSetSharedFilterImage", [P, ctypes.c_char_p, P, I, S, S, S, S, S], None), ("oidnSetFilterBool", [P, ctypes.c_char_p, ctypes.c_bool], None),
                      ("oidnCommitFilter", [P], None), ("oidnExecuteFilter", [P], None), ("oidnGetDeviceError", [P, ctypes.POINTER(ctypes.c_char_p)], I)):
        f = getattr(d, ad); f.argtypes, f.restype = ar, r
    g, c = np.ascontiguousarray(a, np.float32), np.zeros_like(a, np.float32, order="C")
    dev = d.oidnNewDevice(1); d.oidnCommitDevice(dev)
    f = d.oidnNewFilter(dev, b"RT")
    d.oidnSetFilterBool(f, b"hdr", True)
    h, w = a.shape[:2]
    d.oidnSetSharedFilterImage(f, b"color", g.ctypes.data, 3, w, h, 0, 0, 0)
    d.oidnSetSharedFilterImage(f, b"output", c.ctypes.data, 3, w, h, 0, 0, 0)
    d.oidnCommitFilter(f); d.oidnExecuteFilter(f)
    m = ctypes.c_char_p()
    if d.oidnGetDeviceError(dev, ctypes.byref(m)):
        raise RuntimeError(m.value)
    return c


def yaz(a, olcek, yol):
    x = (a / olcek).clip(0, 1)
    s = np.where(x <= 0.0031308, x * 12.92, 1.055 * np.power(np.maximum(x, 1e-8), 1 / 2.4) - 0.055)
    s = s * 255 + np.random.default_rng(1).random(s.shape) - 0.5  # bantlaşmayı kıran titretme
    Image.fromarray(s.clip(0, 255).round().astype(np.uint8)).save(yol, quality=92, method=6)


if __name__ == "__main__":
    kl, hedef = sys.argv[1], sys.argv[2]
    bilgi = json.load(open(f"{kl}/bilgi.json"))
    bilgi["harita"] = {}
    for tur in ("gunduz", "lamba"):
        a = exr(f"{kl}/{tur}.exr")
        dolu = a.max(axis=2) > 1e-5
        a = temizle(a, sys.argv[3]).clip(0, None)
        # aydınlık her odada aynı düzeye çekilir: odanın ortasından görünen ortalama parlaklık (panorama)
        p = exr(f"{kl}/{tur}_pan.exr")
        aci = np.sin((np.arange(p.shape[0]) + 0.5) / p.shape[0] * np.pi)[:, None]
        par = float((np.dot(p, (0.3, 0.5, 0.2)).clip(0, 3) * aci).sum() / aci.sum() / p.shape[1])
        kat = bilgi["aydinlik"][tur] / max(1e-3, par)
        print(tur, "parlaklık %.3f, harita ortalaması %.3f, kat %.2f" % (par, float(np.dot(a[dolu].mean(axis=0), (0.3, 0.5, 0.2))), kat))
        a *= kat
        o = float(np.percentile(a.max(axis=2)[dolu], 99.7)) if dolu.any() else 1.0
        # tavan: ışığın hemen dibindeki birkaç nokta ölçeği büyütüp karanlık duvarları kademe kademe göstermesin
        o = min(max(0.05, o), 7.0)
        yaz(a, o, f"{hedef}_{tur}.webp")
        p = p * kat
        po = min(max(0.05, float(np.percentile(p, 99.8))), 3.0)
        yaz(p, po, f"{hedef}_{tur}_pan.webp")
        bilgi["harita"][tur] = {"olcek": round(o, 4), "pan_olcek": round(po, 4), "ort": [round(float(v), 4) for v in a[dolu].mean(axis=0)] if dolu.any() else [0, 0, 0]}
    json.dump(bilgi, open(hedef + ".json", "w"), ensure_ascii=False, separators=(",", ":"))
