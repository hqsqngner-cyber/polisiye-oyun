"""Emülatör ekran görüntülerini tek küçük sayfada birleştirip iş günlüğüne yazar.

Artifact indirilemeyen yerlerde de görüntülere bakılabilsin diye: günlükteki iki işaret
arasındaki satırlar base64 JPEG'dir (`base64 -d` ile açılır).
"""
import base64
import glob
import io
import os
import sys

from PIL import Image, ImageDraw

klasor = sys.argv[1]
SUTUN, EN = 5, 384
kareler = []
for yol in sorted(glob.glob(os.path.join(klasor, "*.png"))):
    try:
        im = Image.open(yol).convert("RGB")
    except OSError:
        continue  # emülatör kapanırken yarım kalan görüntü
    im = im.resize((EN, EN * im.height // im.width))
    ImageDraw.Draw(im).text((4, im.height - 14), os.path.basename(yol)[:-4], fill=(255, 255, 0))
    kareler.append(im)
if not kareler:
    sys.exit(0)
boy = max(k.height for k in kareler)
sayfa = Image.new("RGB", (SUTUN * EN, boy * -(-len(kareler) // SUTUN)))
for i, k in enumerate(kareler):
    sayfa.paste(k, ((i % SUTUN) * EN, (i // SUTUN) * boy))
tampon = io.BytesIO()
sayfa.save(tampon, "JPEG", quality=60)
print("::group::Ekran görüntüleri tek sayfada (base64 JPEG)")
print("GORUNTU_BASI")
veri = base64.b64encode(tampon.getvalue()).decode()
for i in range(0, len(veri), 4000):
    print(veri[i:i + 4000])
print("GORUNTU_SONU")
print("::endgroup::")
