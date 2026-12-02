"""Drafts the expected section lists (ST-05 task E1), independently of the
extractors. Run from corpus/sections:

  python -I make_expected.py docx      DOCX: Heading 1 to 3 from the XML
  python -I make_expected.py txt       TXT: the books' real chapter headings
  python -I make_expected.py pdf JSON  PDF outline from `qpdf --json` output
                                       files in the folder JSON (CI)

Each list goes to <format>/<file>.json as
  {"file", "source", "sections": [{"title", "level", "page"}]}
where "page" is 1-based for PDF and null for DOCX and TXT (their pages are
Shravya's own). Existing files are never overwritten: drafts are checked by
hand once, then kept.
"""
import json
import os
import re
import sys
import zipfile
import xml.etree.ElementTree as ET

sys.stdout.reconfigure(encoding="utf-8")

W = "{http://schemas.openxmlformats.org/wordprocessingml/2006/main}"
MC = "{http://schemas.openxmlformats.org/markup-compatibility/2006}"


def save(fmt, name, source, sections):
    os.makedirs(fmt, exist_ok=True)
    path = f"{fmt}/{os.path.splitext(name)[0]}.json"
    if os.path.exists(path):
        print(f"kept    {path}")
        return
    data = {"file": name, "source": source, "checkedBy": None, "sections": sections}
    with open(path, "w", encoding="utf-8", newline="\n") as f:
        f.write(json.dumps(data, indent=2, ensure_ascii=False))
    print(f"drafted {path}: {len(sections)} sections")


def fix_levels(sections):
    """No section more than one level below its parent (ST-05 spec 4.4)."""
    stack = []
    for s in sections:
        while stack and stack[-1] >= s["level"]:
            stack.pop()
        parent = stack[-1] if stack else 0
        s["level"] = min(s["level"], parent + 1)
        stack.append(s["level"])
    return sections


# ------------------------------------------------------------------ DOCX

def docx_levels(z):
    """Style ID to heading level (1 to 9), from names and outline levels."""
    root = ET.fromstring(z.read("word/styles.xml"))
    raw = {}
    for st in root.iter(W + "style"):
        sid = st.get(W + "styleId")
        name = st.find(W + "name")
        name = name.get(W + "val").lower() if name is not None else ""
        based = st.find(W + "basedOn")
        lvl = st.find(f"{W}pPr/{W}outlineLvl")
        level = None
        m = re.fullmatch(r"heading ([1-9])", name)
        if name == "toc heading":
            level = -1  # a contents page is never a section (spec 2)
        elif m:
            level = int(m.group(1))
        elif lvl is not None and lvl.get(W + "val", "9").isdigit() and int(lvl.get(W + "val")) < 9:
            level = int(lvl.get(W + "val")) + 1
        raw[sid] = (level, based.get(W + "val") if based is not None else None)

    def resolve(sid, depth=0):
        if sid not in raw or depth > 20:
            return None
        level, based = raw[sid]
        if level == -1:
            return None
        return level if level is not None else resolve(based, depth + 1)

    return {sid: resolve(sid) for sid in raw}


def docx(name):
    z = zipfile.ZipFile("../docx/" + name)
    levels = docx_levels(z)
    body = ET.fromstring(z.read("word/document.xml")).find(W + "body")
    fallback = {id(p) for fb in body.iter(MC + "Fallback") for p in fb.iter(W + "p")}
    # Headings inside a table cell or a text box (diagram labels) are not
    # sections: the extractor reads a table row as one block.
    inside = {id(p) for tag in (W + "tbl", W + "txbxContent")
              for box in body.iter(tag) for p in box.iter(W + "p")}
    out = []
    for p in body.iter(W + "p"):
        if id(p) in fallback or id(p) in inside:
            continue
        ppr = p.find(W + "pPr")
        level = None
        if ppr is not None:
            ol = ppr.find(W + "outlineLvl")
            ps = ppr.find(W + "pStyle")
            if ol is not None and ol.get(W + "val", "9").isdigit() and int(ol.get(W + "val")) < 9:
                level = int(ol.get(W + "val")) + 1
            elif ps is not None:
                level = levels.get(ps.get(W + "val"))
        if level is None or level > 3:
            continue
        boxed = {id(t) for tag in (W + "txbxContent", MC + "Fallback")
                 for box in p.iter(tag) for t in box.iter(W + "t")}
        text = "".join(t.text or "" for t in p.iter(W + "t") if id(t) not in boxed)
        text = " ".join(text.split())
        if text:
            out.append({"title": text, "level": level, "page": None})
    save("docx", name, "styles", fix_levels(out))


# ------------------------------------------------------------------- TXT

CHAPTER = re.compile(
    r"^(?:Chapter|CHAPTER|Part|PART|Book|BOOK|अध्याय)\s+(?:[0-9]+|[०-९]+|[IVXLCivxlc]+)(?![A-Za-z0-9])"
)
ENCODINGS = {"pg46.txt": "utf-8-sig", "windows1252-pg1342.txt": "cp1252",
             "utf16le-bom-pg1952.txt": "utf-16", "utf16be-pg46.txt": "utf-16-be"}


def txt(name):
    raw = open("../txt/" + name, "rb").read().decode(ENCODINGS.get(name, "utf-8"))
    paras = [" ".join(p.split()) for p in re.split(r"\n[ \t]*\n", raw.replace("\r\n", "\n").lstrip("﻿"))]
    paras = [p for p in paras if p]
    out, run = [], []
    for p in paras:
        if CHAPTER.match(p) and len(p.split()) <= 20:
            run.append(p)
            continue
        if len(run) == 1:  # a run of 2 or more is a contents list
            out.append({"title": run[0].rstrip("]").rstrip(), "level": 1, "page": None})
        run = []
    if len(run) == 1:
        out.append({"title": run[0], "level": 1, "page": None})
    save("txt", name, "chapters", out)


# ------------------------------------------------------------------- PDF

def spec_outline_rules(entries):
    """ST-05 spec 4.2: drop entries out of order (a page before the last
    kept entry's) and duplicates (same page and title)."""
    kept, last, seen = [], 0, set()
    for e in entries:
        key = (e["page"], re.sub(r"[^\w]+", "", e["title"].lower()))
        if e["page"] < last or key in seen:
            continue
        seen.add(key)
        last = e["page"]
        kept.append(e)
    return kept


def pdf(jsondir):
    for f in sorted(os.listdir(jsondir)):
        if not f.endswith(".json"):
            continue
        data = json.load(open(os.path.join(jsondir, f), encoding="utf-8"))
        out = []

        # qpdf gives each outline entry's target page as "destpageposfrom1".
        def walk(items, depth):
            for o in items:
                if depth <= 3:
                    out.append({
                        # Some outlines hold control characters (a BEL).
                        "title": " ".join(re.sub(r"[\x00-\x1f\x7f]", " ", o.get("title") or "").split()),
                        "level": depth,
                        "page": o.get("destpageposfrom1"),
                    })
                    walk(o.get("kids", []), depth + 1)

        walk(data.get("outlines", []), 1)
        out = spec_outline_rules([s for s in out if s["title"] and s["page"]])
        source = "outline" if len(out) >= 2 else "hand"
        save("pdf", f[:-5] + ".pdf", source, fix_levels(out) if source == "outline" else [])


if __name__ == "__main__":
    what = sys.argv[1:2]
    if what == ["docx"]:
        for n in sorted(os.listdir("../docx")):
            if n.endswith(".docx"):
                docx(n)
    elif what == ["txt"]:
        for n in sorted(os.listdir("../txt")):
            if n.endswith(".txt"):
                txt(n)
    elif what == ["pdf"] and len(sys.argv) == 3:
        pdf(sys.argv[2])
    else:
        sys.exit(__doc__)
