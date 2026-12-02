"""Make a small AES-256 ZIP (WinZip AES, as made by 7-Zip for the course data) and its MANIFEST.tsv for the
platform checks. The password is random, made for this run only, and written to <folder>/password.txt.
Usage: python scripts/ci/make_aes_zip.py <folder>"""
import hashlib
import secrets
import sys
from pathlib import Path

import pyzipper

folder = Path(sys.argv[1])
(folder / "payload" / "sub").mkdir(parents=True, exist_ok=True)
files = {"example.txt": "Synthetic platform check file.\n", "sub/second.tsv": "id\tvalue\nA\t1\nB\t2\n"}
for name, text in files.items():
    (folder / "payload" / name).write_text(text, encoding="utf-8", newline="\n")
password = secrets.token_urlsafe(18)
(folder / "password.txt").write_text(password, encoding="ascii")
with pyzipper.AESZipFile(folder / "test.zip", "w", compression=pyzipper.ZIP_DEFLATED,
                         encryption=pyzipper.WZ_AES) as z:
    z.setpassword(password.encode())
    z.setencryption(pyzipper.WZ_AES, nbits=256)
    for name in files:
        z.write(folder / "payload" / name, name)
with open(folder / "MANIFEST.tsv", "w", encoding="utf-8", newline="\n") as m:
    m.write("path\tbytes\tsha256\n")
    for name in files:
        data = (folder / "payload" / name).read_bytes()
        m.write(f"{name}\t{len(data)}\t{hashlib.sha256(data).hexdigest()}\n")
print("AES-256 test archive written:", folder / "test.zip")
