#!/usr/bin/env python3
"""APK'yı küçültür: python3 ci/apk-kucult.py GİRDİ ÇIKTI [--at lib/x86_64]

Godot, ekran kartı biçimindeki dokuları (.ctex) APK'ya sıkıştırmadan koyar; oysa yarı yarıya küçülürler. Android
sıkıştırılmış dosyaları okurken kendisi açar. --at ile verilen klasör çıkarılır (telefonlarda x86_64 gerekmez).
İmza bozulduğu için ardından zipalign ve apksigner çalıştırılmalıdır (bkz. .github/workflows/android.yml).
"""
import sys
import zipfile

girdi, cikti = sys.argv[1:3]
at = tuple(k.rstrip("/") + "/" for k in sys.argv[4:]) if len(sys.argv) > 3 and sys.argv[3] == "--at" else ()
with zipfile.ZipFile(girdi) as a, zipfile.ZipFile(cikti, "w") as b:
    for i in a.infolist():
        if i.filename.startswith("META-INF/") and i.filename.endswith((".SF", ".RSA", ".MF")) or (at and i.filename.startswith(at)):
            continue
        y = zipfile.ZipInfo(i.filename, (2026, 1, 1, 0, 0, 0))
        y.external_attr = i.external_attr
        y.compress_type = zipfile.ZIP_DEFLATED if i.filename.endswith(".ctex") else i.compress_type
        b.writestr(y, a.read(i), compresslevel=9 if y.compress_type else None)
