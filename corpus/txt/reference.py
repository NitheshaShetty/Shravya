"""Independent reading of the TXT corpus (ST-04 tasks G3 and G4).

Run from corpus/txt:
  python -I reference.py drafts            drafts ground truth for files without any
  python -I reference.py text OUTDIR       writes each file's reference text

Uses Python's own codecs, not the extractor, so the corpus report can check
the extractor against something it did not produce.

- drafts: 3 sample passages per file, at about 20%, 50% and 80% through: 2
  paragraphs in a row, each of 15 words or more. Paragraphs are split on
  blank lines, or on lines when the file has almost none (as the spec).
  Written to ground-truth/drafts/<file>.json, to be checked by hand.
- text: the whole text, NFC, with whitespace, control characters and U+FEFF
  removed, to OUTDIR/<file>.txt. The report compares the extractor's output
  with it, character for character (spec 6, "every character").
"""
import json
import os
import re
import sys
import unicodedata

sys.stdout.reconfigure(encoding="utf-8")

# The encoding of each file, as recorded in SOURCES.md.
ENCODINGS = {
    "pg1342.txt": "utf-8",
    "pg2701.txt": "utf-8",
    "pg1952.txt": "utf-8",
    "pg46.txt": "utf-8-sig",
    "windows1252-pg1342.txt": "cp1252",
    "utf16le-bom-pg1952.txt": "utf-16",
    "utf16be-pg46.txt": "utf-16-be",
    "lines-pg1952.txt": "utf-8",
    "crlf-pg2701.txt": "utf-8",
    "hi-premchand-idgah.txt": "utf-8",
}


def decode(name):
    with open(name, "rb") as f:
        text = f.read().decode(ENCODINGS[name])
    return text.lstrip("\ufeff")


def paragraphs(text):
    text = text.replace("\r\n", "\n").replace("\r", "\n").replace("\f", "\n\n")
    lines = text.split("\n")
    blank = sum(1 for l in lines if not l.strip())
    if blank == 0 or blank * 40 < len(lines) - blank:
        parts = lines
    else:
        parts = re.split(r"\n[ \t]*\n", text)
    return [" ".join(p.split()) for p in parts if p.strip()]


def drafts():
    os.makedirs("ground-truth/drafts", exist_ok=True)
    for name in sorted(ENCODINGS):
        base = name[:-4]
        if os.path.exists(f"ground-truth/{base}.json"):
            continue
        paras = paragraphs(decode(name))
        passages = []
        for share in (0.2, 0.5, 0.8):
            i = int(len(paras) * share)
            while i + 1 < len(paras) and not (
                len(paras[i].split()) >= 15 and len(paras[i + 1].split()) >= 15
            ):
                i += 1
            passages.append({"paragraphs": paras[i : i + 2]})
        draft = {
            "file": name,
            "encoding": ENCODINGS[name],
            "script": "devanagari" if name.startswith("hi-") else "latin",
            "checkedBy": None,
            "passages": passages,
        }
        with open(f"ground-truth/drafts/{base}.json", "w", encoding="utf-8", newline="\n") as f:
            f.write(json.dumps(draft, indent=2, ensure_ascii=False))
        print(f"drafted {base}.json")


def is_dropped(c):
    o = ord(c)
    return c.isspace() or o < 0x20 or o == 0x7F or o == 0xFEFF


def text(outdir):
    os.makedirs(outdir, exist_ok=True)
    for name in sorted(ENCODINGS):
        t = unicodedata.normalize("NFC", decode(name))
        t = "".join(c for c in t if not is_dropped(c))
        with open(os.path.join(outdir, name), "w", encoding="utf-8", newline="\n") as f:
            f.write(t)
        print(f"{name}: {len(t)} characters")


if __name__ == "__main__":
    if sys.argv[1:2] == ["drafts"]:
        drafts()
    elif sys.argv[1:2] == ["text"] and len(sys.argv) == 3:
        text(sys.argv[2])
    else:
        sys.exit(__doc__)
