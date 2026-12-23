"""Çok küçük bir GLB yazıcısı: üretilen ağları (numpy dizileri) Godot'nun içe aktardığı biçime çevirir."""
import json
import struct

import numpy as np


def yaz(yol, aglar, dugumler):
    """aglar: {ad: [(malzeme adı, konum, normal, uv, üçgenler, renk ya da None)]}
    dugumler: [(ad, ağ adı, konum, y ekseninde ters çevrilsin mi)]"""
    ikili = bytearray()
    js = {"asset": {"version": "2.0", "generator": "polisiye-oyun/tools"}, "scene": 0, "scenes": [{"nodes": []}], "nodes": [],
          "meshes": [], "accessors": [], "bufferViews": [], "materials": []}
    malzeme = {}

    def erisim(dizi, tur, bilesen, hedef, **ek):
        while len(ikili) % 4:
            ikili.append(0)
        ham = dizi.tobytes()
        js["bufferViews"].append({"buffer": 0, "byteOffset": len(ikili), "byteLength": len(ham), "target": hedef})
        ikili.extend(ham)
        e = {"bufferView": len(js["bufferViews"]) - 1, "componentType": bilesen, "count": len(dizi), "type": tur, **ek}
        if tur == "VEC3":
            e["min"], e["max"] = dizi.min(0).tolist(), dizi.max(0).tolist()
        js["accessors"].append(e)
        return len(js["accessors"]) - 1

    sira, ucgen = {}, 0
    for ad, parcalar in aglar.items():
        prim = []
        for mat, v, n, uv, i, c in parcalar:
            if mat not in malzeme:
                malzeme[mat] = len(js["materials"])
                js["materials"].append({"name": mat})
            oz = {"POSITION": erisim(np.asarray(v, "<f4"), "VEC3", 5126, 34962), "NORMAL": erisim(np.asarray(n, "<f4"), "VEC3", 5126, 34962),
                  "TEXCOORD_0": erisim(np.asarray(uv, "<f4"), "VEC2", 5126, 34962)}
            if c is not None:
                oz["COLOR_0"] = erisim((np.clip(np.asarray(c), 0, 1) * 255 + 0.5).astype("u1"), "VEC4", 5121, 34962, normalized=True)
            kucuk = len(v) < 65536
            prim.append({"attributes": oz, "material": malzeme[mat],
                         "indices": erisim(np.asarray(i).reshape(-1).astype("<u2" if kucuk else "<u4"), "SCALAR", 5123 if kucuk else 5125, 34963)})
            ucgen += len(i)
        sira[ad] = len(js["meshes"])
        js["meshes"].append({"name": ad, "primitives": prim})
    for ad, ag, konum, ters in dugumler:
        d = {"name": ad, "mesh": sira[ag], "translation": [float(k) for k in konum]}
        if ters:
            d["rotation"] = [0, 1, 0, 0]
        js["scenes"][0]["nodes"].append(len(js["nodes"]))
        js["nodes"].append(d)
    while len(ikili) % 4:
        ikili.append(0)
    js["buffers"] = [{"byteLength": len(ikili)}]
    j = json.dumps(js, separators=(",", ":")).encode()
    j += b" " * (-len(j) % 4)
    yol.write_bytes(struct.pack("<4sII", b"glTF", 2, 28 + len(j) + len(ikili)) + struct.pack("<I4s", len(j), b"JSON") + j
                    + struct.pack("<I4s", len(ikili), b"BIN\0") + bytes(ikili))
    return ucgen
