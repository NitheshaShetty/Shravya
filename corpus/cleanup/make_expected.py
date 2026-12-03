"""Expected cleanup roles and hyphen joins for the 32 checked PDF pages
(ST-06 task E2). Run from corpus/cleanup:

  python -I make_expected.py DRAFTS

DRAFTS is the `cleanup-drafts` folder of the CI artifact `corpus-report`:
for each checked page, our blocks with role and margin (`<page>.txt`) and
poppler's text (`<page>-poppler.txt`, independent of PDFium).

- Roles: the blocks our draft flagged, after checking each page's top and
  bottom against poppler's text and the page image, plus the misses found
  that way (MISSED below). Text our extractor does not have at all (the
  NASA handbook's footer) is not listed: it is never spoken.
- Hyphens: from poppler's text only: a column segment ending in a letter and
  "-", and the first word of the next line in the same column. Lower case
  next: joined without the hyphen; capital or digit next: hyphen kept.

Writes pdf/<file>.json: {"file", "pages": [{"page", "flagged": [{"text",
"role"}], "hyphens": [joined words]}], "checkedBy"}.
"""
import glob
import json
import os
import re
import sys
from collections import defaultdict

sys.stdout.reconfigure(encoding="utf-8")

# Real headers and footers our draft missed (checked on the page images).
MISSED = {
    ("ntrs-20030068081-grc-aeronautics-slides", 7): [
        ("Glenn Research Center", "footer"),
        ("Aeronautics Directorate", "footer"),
    ],
    ("ntrs-20230012966-four-transformations-slides", 21): [
        ("National Aeronautics and Space Administration", "header"),
        ("www.nasa.gov", "footer"),
    ],
    ("usgs-mineral-commodity-summaries-2024", 173): [
        ("STONE (DIMENSION)", "header"),
    ],
}


def segments(line):
    """Column segments of a layout line, with their start column."""
    return [(m.start(), m.group()) for m in re.finditer(r"\S+(?: {1,2}\S+)*", line)]


def hyphens(text):
    lines = text.replace("\f", "").split("\n")
    out = []
    for i in range(len(lines) - 1):
        nxt = segments(lines[i + 1])
        for start, seg in segments(lines[i]):
            m = re.search(r"(\w+)-$", seg)
            if not m or not m.group(1)[-1].isalpha():
                continue
            cont = [s for c, s in nxt if abs(c - start) <= 3]
            if not cont:
                continue
            word = cont[0].split()[0]
            first = re.match(r"\w+", word)
            if not first:
                continue
            stem = m.group(1)
            if word[0].islower() and len(stem) > 1:
                out.append(stem + first.group())
            elif word[0].isupper() or word[0].isdigit():
                out.append(stem + "-" + first.group())
    return out


def main(drafts):
    pages = defaultdict(list)
    for f in sorted(glob.glob(os.path.join(drafts, "*-p[0-9]*.txt"))):
        if f.endswith("-poppler.txt"):
            continue
        m = re.match(r"(.+)-p(\d+)\.txt$", os.path.basename(f))
        name, page = m.group(1), int(m.group(2))
        flagged = []
        for line in open(f, encoding="utf-8").read().split("\n"):
            if not line:
                continue
            role, _margin, text = line.split("\t", 2)
            if role != "body":
                flagged.append({"text": text, "role": role})
        for text, role in MISSED.get((name, page), []):
            flagged.append({"text": text, "role": role})
        poppler = open(f[:-4] + "-poppler.txt", encoding="utf-8", errors="replace").read()
        pages[name].append({"page": page, "flagged": flagged, "hyphens": hyphens(poppler)})
    os.makedirs("pdf", exist_ok=True)
    for name, items in pages.items():
        data = {
            "file": name + ".pdf",
            "checkedBy": (
                "Roles: our CI draft checked against poppler's text and the page images, "
                "with the misses added by hand; hyphens from poppler's text. Claude, 2026-12-03."
            ),
            "pages": sorted(items, key=lambda p: p["page"]),
        }
        with open(f"pdf/{name}.json", "w", encoding="utf-8", newline="\n") as f:
            f.write(json.dumps(data, indent=2, ensure_ascii=False))
        n = sum(len(p["flagged"]) for p in items)
        h = sum(len(p["hyphens"]) for p in items)
        print(f"{name}: {len(items)} pages, {n} flagged, {h} hyphens")


if __name__ == "__main__":
    main(sys.argv[1])
