"""Yeni dokuların Godot içe aktarma ayarını yazar: python3 tools/doku_ayari.py KİP dosya...

KİP: vram = ekran kartında da sıkışık kalır (ETC2 ve S3TC); bütün gerçekçi dokular,
     dizi SÜTUN SATIR = dilimli dizi doku, kayipsiz = olduğu gibi (küçük simgeler, sayı taşıyan dokular), webp = kayıplı dosya, bellekte açık (ışık haritaları).
Sonra `godot --headless --path . --import` çalıştırılır; var olan .import dosyasının ayarları korunur.
"""
import sys, os

KIP = {"kayipsiz": 0, "webp": 1, "vram": 2}
SABLON = """[remap]

importer="texture"
type="CompressedTexture2D"

[deps]

source_file="res://{yol}"

[params]

compress/mode={kip}
compress/high_quality=false
compress/lossy_quality={kalite}
compress/hdr_compression=1
compress/normal_map=2
compress/channel_pack=0
mipmaps/generate={mip}
mipmaps/limit=-1
roughness/mode=0
process/fix_alpha_border=true
process/size_limit=0
detect_3d/compress_to=0
"""

DIZI = """[remap]

importer="2d_array_texture"
type="CompressedTexture2DArray"

[deps]

source_file="res://{yol}"

[params]

compress/mode=2
compress/high_quality=false
compress/lossy_quality=0.9
compress/hdr_compression=1
compress/channel_pack=0
mipmaps/generate=true
mipmaps/limit=-1
slices/horizontal={sutun}
slices/vertical={satir}
"""


def dizi_yaz(yol, sutun, satir):
    """Dilimli doku (sampler2DArray)."""
    yol = os.path.relpath(yol)
    with open(yol + ".import", "w") as f:
        f.write(DIZI.format(yol=yol, sutun=sutun, satir=satir))


def yaz(yol, kip, mip=True, kalite=0.92):
    yol = os.path.relpath(yol)
    with open(yol + ".import", "w") as f:
        f.write(SABLON.format(yol=yol, kip=KIP[kip], mip="true" if mip else "false", kalite=kalite))


if __name__ == "__main__":
    if sys.argv[1] == "dizi":  # dizi SÜTUN SATIR dosya...
        for y in sys.argv[4:]:
            dizi_yaz(y, sys.argv[2], sys.argv[3])
    else:
        for y in sys.argv[2:]:
            yaz(y, sys.argv[1])
