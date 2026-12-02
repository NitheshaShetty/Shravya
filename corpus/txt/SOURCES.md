# TXT corpus sources (ST-04)

## Public-domain books

Downloaded on 2026-12-02 from Project Gutenberg's official mirror (`gutenberg.pglaf.org`; the main site refused automated downloads). All four authors died long before 1955, so the books are in the public domain in India, the UK and the US.

- **Licence.** Three files are Gutenberg's text-only editions. They carry no Gutenberg licence. Their two marker lines ("START/END OF THE PROJECT GUTENBERG EBOOK") were removed, as Gutenberg's terms ask when the licence is not included. Nothing else was changed.
- **pg46.txt** is the full edition, with Gutenberg's licence. It is unchanged, byte for byte.

| File | Book | Author (died) | Gutenberg no. | Encoding | Line ends | Words | Category |
|---|---|---|---:|---|---|---:|---|
| pg1342.txt | Pride and Prejudice | Jane Austen (1817) | 1342 | UTF-8 | LF | 127,000 | novel (long), wrapped, blank lines |
| pg2701.txt | Moby Dick | Herman Melville (1891) | 2701 | UTF-8 | LF | 213,000 | novel (long), with Greek and Hebrew words |
| pg1952.txt | The Yellow Wallpaper | Charlotte Perkins Gilman (1935) | 1952 | UTF-8 | LF | 6,000 | short story |
| pg46.txt | A Christmas Carol | Charles Dickens (1870) | 46 | UTF-8 with a BOM | CRLF | 32,000 | novella, with Gutenberg's licence |

## Made from them (task G2)

Made with `make_variants.py` (Python's own codecs), so our decoders are checked against an independent encoder. The licence is the same as the source.

| File | Made from | Encoding | What it tests |
|---|---|---|---|
| windows1252-pg1342.txt | pg1342.txt | Windows-1252 | An older Windows file: curly quotes and accents, not valid UTF-8 |
| utf16le-bom-pg1952.txt | pg1952.txt | UTF-16 LE with a BOM, CRLF | What Windows Notepad saves as "Unicode" |
| utf16be-pg46.txt | pg46.txt | UTF-16 BE, no BOM | UTF-16 found from its byte pattern |
| lines-pg1952.txt | pg1952.txt | UTF-8 | One line per paragraph, no blank lines |

## Still to add

- **Hindi** (spec 6: 1 file, reported only). It needs a source with a clear licence.
- One more file, to reach the spec's 10.

`.gitattributes` marks `corpus/txt/*.txt` as binary, so git never changes their bytes or line endings.
