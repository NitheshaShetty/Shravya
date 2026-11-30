# Extraction tuning log (ST-02 tasks H1)

Each change is measured against the whole corpus (`report.md`), never tuned to a single file.

| Version | Change | Mean completeness | Correct page | Order, 1 column | Order, multi-column |
|---|---|---:|---:|---:|---:|
| 0.1.0 | Starting values from plan 4.4 | 81.2% | 43.5% | 100.0% | 42.9% |
| 0.2.0 | Layout uses PDFium loose character boxes (advance width, full ascent to descent). A reported font size that disagrees with the box height by more than 2x is replaced by the box height. Word gap 0.3 x font size. Fixes scattered single letters on PDFs that set font size 1 and scale text with the text matrix (NIST SP 800-63-3: 73% to 99%). | 86.8% | 65.2% | 93.8% | 14.3% |
| 0.3.0 | Gutters found from word positions, and rows split where a gutter falls between words (paper gutters are only 1.5 to 2 x font size wide). Overlapping characters of one syllable or ligature stay in one word. Sentence-BERT: 55% to 100%. | 94.0% | 82.6% | 93.8% | 28.6% |

## Open issues after 0.3.0

| Page | Symptom | Suspected cause |
|---|---|---|
| BERT p3, BART p2, NASA p149 | Wrong order on pages with a large figure above two columns | Figure labels and captions break the column regions |
| NASA p238, BERT p8 | Text complete, order wrong | Region or column split inside a two-column page with a side box or table |
| GRC slides p7 | Order wrong | Two slides stacked on one page, each with its own layout |
| Four Transformations slide p21 | 78% | Logo text drawn as separate large glyphs |
| Hindi p18 (reported only) | 99.7% at 0.1.0, 79% since 0.2.0 | Loose boxes on Devanagari clusters |
