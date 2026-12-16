"""Verify the on-device indexes against the pinned DigitalKhatt and Madani sources."""
import ast
import hashlib
import json
import re
import sys
from pathlib import Path

root = Path(__file__).resolve().parents[1]
source = Path(sys.argv[1]).read_bytes()
if hashlib.sha256(source).hexdigest() != "35310a914f08379e370592d5d28ecae6224bba570cda1e97bab093d23f4cd3df":
    raise ValueError("Expected DigitalKhatt f22f3643, quran_text_indopak_15.ts")
pages = ast.literal_eval(source.decode("utf-8").split("=", 1)[1].split("export")[0].strip().rstrip(";"))
index = (root / "lib/features/khatmah/folio_index.dart").read_text(encoding="utf-8")
madani = json.loads((root / "assets/madani/index.json").read_text(encoding="utf-8"))["pages"]
printed, other, starts, alternate = [], [], [], []
for page in range(1, 605):
    starts.append(len(printed))
    for region in madani[str(page)][3]:
        ref = tuple(region[:2])
        if not printed or ref != printed[-1]:
            printed.append(ref)
chapter = 0
for page in pages:
    alternate.append(len(other))
    lines = " ".join(page)
    numbers = re.findall("[٠-٩]+", lines)
    if not numbers or re.search("[ء-ي]", re.split("[٠-٩]+", lines)[-1]):
        raise ValueError("Expected complete verses on each Indo-Pak page")
    for n in map(int, numbers):
        if n == 1:
            chapter += 1
        other.append((chapter, n))
if printed != other or len(printed) != 6236 or chapter != 114 or len(pages) != 610:
    raise ValueError("Edition indexes differ")
for name, rows in {
    "indoStarts": alternate + [6236],
    "madaniStarts": starts + [6236],
    "chapters": [sum(ref[0] == s for ref in printed) for s in range(1, 115)],
}.items():
    body = index.split("const " + name + " =", 1)[1].split(";", 1)[0]
    if ast.literal_eval(body.strip()) != rows:
        raise ValueError(name + " differs from source")
print("Verified 6236 references, 114 chapters, 604 Madani and 610 Indo-Pak pages")
