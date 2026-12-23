#!/usr/bin/env python3
"""Kıyıkent'in düzenini kurar: sehir/kiyikent.json içindeki "grid" ve yerlerin karoları.

Çekirdek (44x24 karo) hikâyenin geçtiği merkezdir ve elle çizilmiştir; çevresine semtler eklenir:
kuzeybatıda parke taşlı Eski Mahalle, kuzeyde bahçeli yüksek konutlar ve Kent Parkı, kuzeydoğuda yeni mahalle ve
şantiyeler, batıda villalar ve plaj, doğuda sanayi sitesi ve tersane. Yerlerin ("places") diğer bilgileri JSON'da durur.

Kullanım:  python3 tools/sehir_uret.py
"""
import json
from collections import deque
from pathlib import Path

import numpy as np

JSON = Path(__file__).resolve().parent.parent / "sehir" / "kiyikent.json"
G, Y = 72, 44  # genişlik, yükseklik (karo)
KX, KZ = 14, 20  # çekirdeğin sol üst köşesi

CEKIRDEK = """
eeeaaeaaaaeaaaa#aaaabaa#abaaaab#aaabaaaabaaa
eeaaabaaaaaaaba#aaabbaa#aabaaaa#abaaaaabbaaa
eeeaaaaaaaabbaa#aaaabba#aaaaaab#aaaaaaaabbaa
eee######################################aab
eee#ggg#eee#aaa#sgPP.gs#aba#aab#ggga#aaa#aaa
eee#g.g#eee#aba#gsPP.sg#aab#aaa#gsga#aab#aaa
eee#PPg#eee#aaa#.s....s#aaa#aab#abag#aaa#baa
############################################
eee#eee#bbb#bbb#bbb#bbb#bbb#ggg#bbbb#aab#aaa
eee#eee#bbb#bgb#bbb#ggg#bbb#ggg#bbbb#gg.#aaa
eee#eee#bbb#bbb#bPb#ggg#Pgb#ggg#bbgb#PP.#baa
############################################
eea#PPP.bbb#bbb#bbb#PPb#bbb#bbb#bbbb#aaa#aaa
eea#gg..bbP#gbb#bbb#bbb#bbb#b.b#bggb#aab#aaa
aaa#ee.gbbb#bPb#bbb#bbb#bbb#bbb#bggb#aaa#baa
############################################
agg#eee#bbb#bPP#ggg#bbb#bbb#bbb#bbbb#gPPPgbb
bgg#eee#bbb#bbb#ggg#bbb#gbb#bbb#bbbb#gPPPgab
aab#eee#bgb#bPb#ggg#bbb#ggb#bbb#bbbb#aggggaa
############################################
baa#aga#bPb#bPb#bbb#bbg#.P.#bbb#bbbb#PPP#aaa
baa#bga#bbb#bbb#bbb#bbg#...#bPb#bbbb#aba#aaa
############################################
....g.......PP...P..g.......g.....P.g.......
""".split()

# Çekirdekteki yerlerin (çekirdeğe göre) karoları ve sonradan eklenen yerler (bütün şehre göre)
YERLER = {"buro": (20, 12), "firin": (13, 16), "kirtasiye": (14, 16), "eczane": (13, 14), "kalkan_evi": (17, 10), "selim_evi": (10, 13), "spor_salonu": (9, 20),
          "belediye": (13, 20), "liman_kahvesi": (17, 23), "cami": (18, 4), "saat_kulesi": (25, 20), "pazar": (4, 12), "hali_saha": (38, 16), "otopark": (37, 20),
          "balikci": (34, 23), "cay_bahcesi": (12, 23), "hastane": (37, 10), "okul": (4, 6), "postane": (13, 18), "market": (24, 10), "otel": (29, 21)}
YENI = [
    dict(id="kent_parki", name="Kent Parkı", yapi="havuz", tile=[32, 10], size=[3, 3], facing="S", color="#3F7637"),
    dict(id="cinaralti", name="Çınaraltı Meydanı", yapi="cesme", tile=[12, 9], size=[1, 1], facing="S", color="#7D6B4F"),
    dict(id="kutuphane", name="Halk kütüphanesi", tile=[27, 18], size=[1, 1], facing="S", color="#5B4A7A", bina="is_a", tabela=94, renk=6),
    dict(id="sinema", name="Yıldız Sineması", tile=[47, 18], size=[1, 1], facing="S", color="#8E2F28", bina="is_b", tabela=95),
    dict(id="otogar", name="Otogar", tile=[65, 20], size=[1, 1], facing="N", color="#4A5560", bina="atolye_b", tabela=93),
    dict(id="oto_tamir", name="Oto tamirhanesi", tile=[60, 28], size=[1, 1], facing="N", color="#5F6B78", bina="atolye_a", tabela=89),
    dict(id="kaporta", name="Kaporta ve boya", tile=[61, 28], size=[1, 1], facing="N", color="#5F6B78", bina="atolye_a", tabela=90),
    dict(id="mobilya", name="Mobilya atölyesi", tile=[65, 34], size=[1, 1], facing="S", color="#7A5230", bina="atolye_b", tabela=91),
    dict(id="tersane", name="Tersane", yapi="tersane", tile=[64, 43], size=[3, 1], facing="N", color="#2F6E86"),
    dict(id="plaj", name="Halk plajı", yapi="plaj", tile=[0, 43], size=[13, 1], facing="N", color="#C2A15E"),
]


def main():
    r = np.random.default_rng(1977)
    g = np.full((Y, G), " ", "<U1")

    # --- yol ağı
    def yatay(z, x0, x1): g[z, x0:x1 + 1] = "#"
    def dikey(x, z0, z1): g[z0:z1 + 1, x] = "#"

    for z in (7, 15, 19):
        yatay(z, 2, 68)
    yatay(3, 6, 63); yatay(11, 2, 29); yatay(11, 37, 68)
    for x, a, b in ((2, 7, 42), (6, 3, 27), (6, 31, 42), (10, 3, 19), (10, 23, 39), (14, 7, 15), (17, 3, 11), (17, 15, 19), (21, 7, 19), (25, 3, 19), (29, 3, 19), (37, 3, 19), (45, 3, 19),
                    (50, 7, 19), (54, 3, 15), (58, 7, 42), (63, 3, 42), (68, 7, 42)):
        dikey(x, a, b)
    for z in (23, 27, 31, 35, 39):
        yatay(z, 2, 68)
    yatay(42, 0, G - 1)

    # --- semtler
    def yol(x, z): return 0 <= x < G and 0 <= z < Y and g[z, x] == "#"
    def yola_komsu(x, z): return any(yol(x + a, z + b) for a, b in ((1, 0), (-1, 0), (0, 1), (0, -1)))

    for z in range(Y):
        for x in range(G):
            if g[z, x] != " ":
                continue
            k = yola_komsu(x, z); u = r.random()
            if z == Y - 1:
                c = "." if u < .88 else "g"
            elif z < 19 and x <= 24:  # Eski Mahalle
                c = "e" if k else ("g" if u < .5 else "e")
                if k and u < .05: c = "g"
                if x < 2 or z < 3: c = "e" if k and u < .8 else "z"
            elif z < 19 and x < 45:  # bahçeli yüksek konutlar
                c = "k" if k and (x + z) % 2 == 0 else "g"
                if z < 3: c = "k" if k and x % 2 else "z"
            elif z < 19:  # yeni mahalle
                c = "a" if u < .80 else ("b" if u < .93 else "c")
                if not k: c = "a" if z > 3 else "z"
            elif x >= 58:  # sanayi
                c = "t" if u < .84 else ("c" if u < .92 else ".")
                if x >= 69 and not k: c = "z"
            else:  # batı: villalar
                c = "v" if u < .80 else "g"
                if not k: c = "s" if u < .4 else ("g" if x > 1 else "z")
            g[z, x] = c

    # --- çekirdek
    assert all(len(s) == 44 for s in CEKIRDEK) and len(CEKIRDEK) == 24
    for j, s in enumerate(CEKIRDEK):
        for i, c in enumerate(s):
            if c != "P" and not (g[KZ + j, KX + i] == "#" and c != "#"):
                g[KZ + j, KX + i] = c
    # parkın içi ve meydanlar
    for z in range(8, 15):
        for x in range(30, 37):
            g[z, x] = "g" if (x, z) not in ((33, 8), (33, 9), (33, 13), (33, 14), (30, 11), (31, 11), (35, 11), (36, 11)) else "."
    g[8:11, 11:14] = "."; g[12, 11:14] = "e"

    d = json.loads(JSON.read_text(encoding="utf-8"))
    yer = {p["id"]: p for p in d["places"]}
    for k, (x, z) in YERLER.items():
        yer[k]["tile"] = [KX + x, KZ + z]
    for p in YENI:
        yer.setdefault(p["id"], {}).update(p)
    d["places"] = list(yer.values())
    for p in d["places"]:
        w, h = p.get("size", [1, 1])
        g[p["tile"][1]:p["tile"][1] + h, p["tile"][0]:p["tile"][0] + w] = "P"

    # --- denetim: bütün yollar birbirine bağlı, her yerin önünde yol var
    yollar = {(x, z) for z in range(Y) for x in range(G) if g[z, x] == "#"}
    q = deque([next(iter(yollar))]); gor = {q[0]}
    while q:
        x, z = q.popleft()
        for n in ((x + 1, z), (x - 1, z), (x, z + 1), (x, z - 1)):
            if n in yollar and n not in gor:
                gor.add(n); q.append(n)
    assert gor == yollar, "kopuk yol: %s" % sorted(yollar - gor)[:5]
    d["tileSize"] = 10
    d.pop("wall_note", None)
    d["legend"] = ("tools/sehir_uret.py üretir. # yol; b çarşı (altı dükkân), a apartman, e eski ev, k yüksek konut, v bahçeli villa, t atölye, c şantiye; g yeşil alan, s servili bahçe, "
                   "z zeytinlik, . meydan/kaldırım, P özel yer (places içinde tanımlı). Satırlar kuzeyden güneye, sütunlar batıdan doğuya, güneyde deniz var. Yerin \"bina\" değeri "
                   "assets/yapi'deki modeli, \"tabela\" tools/tabela_uret.py'deki tabelayı, \"renk\" cephe boyasını (yapi_dizi.gd) seçer; \"yapi\" varsa scripts/game/yapilar.gd'deki yapı kurulur. "
                   "Girilebilen yerlerin (\"enterable\") odaları \"rooms\" içindedir; odalar şehirden ayrı kurulur.")
    d["grid"] = ["".join(s) for s in g]
    JSON.write_text(json.dumps(d, ensure_ascii=False, indent=1), encoding="utf-8")
    print("\n".join("%2d %s" % (i, s) for i, s in enumerate(d["grid"])))
    print(len(yollar), "yol karosu,", len(d["places"]), "yer")


if __name__ == "__main__":
    main()
