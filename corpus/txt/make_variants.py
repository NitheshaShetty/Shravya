"""Makes the encoding and layout variants of the TXT corpus (ST-04 task G2).

Run from corpus/txt:  python -I make_variants.py

Each variant is made from a public-domain source file in this folder, with
Python's own codecs, so our decoders are checked against an independent
encoder. The variants are committed; run this again only to remake them.
"""
import re
import sys

sys.stdout.reconfigure(encoding="utf-8")


def read(name):
    with open(name, encoding="utf-8-sig", newline="") as f:
        return f.read()


def write(name, text, encoding, bom=b""):
    data = bom + text.encode(encoding)
    with open(name, "wb") as f:
        f.write(data)
    print(f"{name}: {len(data)} bytes")


def one_line_per_paragraph(text):
    """Joins the wrapped lines of each paragraph, and drops the blank lines."""
    paragraphs = re.split(r"\n[ \t]*\n", text.replace("\r\n", "\n"))
    lines = [" ".join(p.split()) for p in paragraphs]
    return "\n".join(l for l in lines if l) + "\n"


# Windows-1252: an older Windows file with curly quotes and accents.
write("windows1252-pg1342.txt", read("pg1342.txt"), "cp1252")

# UTF-16 LE with a BOM and CRLF: what Windows Notepad saves as "Unicode".
write(
    "utf16le-bom-pg1952.txt",
    read("pg1952.txt").replace("\n", "\r\n"),
    "utf-16-le",
    bom=b"\xff\xfe",
)

# UTF-16 BE without a BOM (the source's own CRLF kept).
write("utf16be-pg46.txt", read("pg46.txt"), "utf-16-be")

# One line per paragraph, no blank lines (UTF-8).
write("lines-pg1952.txt", one_line_per_paragraph(read("pg1952.txt")), "utf-8")

# CRLF line ends throughout (UTF-8, no BOM), from the longest book.
write("crlf-pg2701.txt", read("pg2701.txt").replace("\n", "\r\n"), "utf-8")
