# ST-04: comparison against spec section 6 (task I1)

**Draft, 2026-12-02.** The performance row waits for the Nord run (H2).
Numbers are from `corpus/results/txt-report.md` (10 committed files).

## Corpus

| Kind | Needed | Have | Verdict |
|---|---|---|---|
| Real TXT files | 10 | 10 (4 books, 1 Hindi story, 5 made from the books) | PASS |
| UTF-8 without a BOM, 2 of 100,000 words or more | 3 | 5 (Pride and Prejudice 127,000 words, Moby Dick 213,000, The Yellow Wallpaper, the Hindi story, the CRLF copy) | PASS |
| UTF-8 with a BOM | 1 | 1 (A Christmas Carol, as downloaded) | PASS |
| UTF-16, one of each byte order | 2 | 2 (LE with a BOM, BE without) | PASS |
| Hard-wrapped lines with blank lines between paragraphs | 2 | 4 (the books) | PASS |
| One line per paragraph | 1 | 1 (made from The Yellow Wallpaper) | PASS |
| Windows-1252 | 1 | 1 (made from Pride and Prejudice) | PASS |
| In Hindi or another Indic script | 1 (reported only) | 1 (Premchand, Idgah) | PASS |

- The made files come from `corpus/txt/make_variants.py`, using Python's own
  codecs, so our decoders are checked against an independent encoder.
- **The Hindi story may still be protected in the US until the end of 2028**
  (see `corpus/txt/SOURCES.md`). It is public domain in India and the UK.

## Thresholds

| Measure | Threshold | Result | Verdict |
|---|---|---|---|
| Encoding detected correctly | 100% of files | 10 of 10 | PASS |
| Text completeness against ground truth | ≥ 99.5% | 100.0% | PASS |
| Every character of the file in the output, in order | 100% of files | 10 of 10, against Python's own reading | PASS |
| Reading order on sample passages | 100% | 100.0% (30 passages) | PASS |
| Page breaks at a sentence end (except the no-punctuation case) | 100% | 100.0%: no forced breaks in the corpus | PASS |
| Pages of 300 to 500 words | ≥ 95% of pages | 99.8% of all pages but each file's last (the strict reading; the spec also leaves out pages ending at a paragraph end) | PASS |
| Same output on every run | 100% of files | 10 of 10 | PASS |
| Passes ST-01 validation | 100% of files | 10 of 10 | PASS |
| Performance budgets (4.5) | Met on the Nord | pending (H2) | **pending** |

Notes:
- **Page sizes:** the median page holds 367 to 399 words, depending on the
  book. Pages close at a paragraph end once they reach 350 words, so most
  pages are a little under 400. The only pages outside 300 to 500 words
  are 2 in Moby Dick (and the same 2 in its CRLF copy), down to 290 words.
  They end at a paragraph end before a very long paragraph.
- **The Hindi story** is detected as `hi`, and its pages break after the
  danda (`।`).
- **No misses so far.** The decision (I2) will only be needed if the Nord
  misses a budget.
