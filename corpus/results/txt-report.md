# TXT corpus report (ST-04)

Extractor shravya-txt 0.4.0. 10 files. Every file is run twice with ST-01 validation on.

| File | Encoding found | Paragraphs | Pages | Words | Verdict | Words a page (all but the last) | 300 to 500 | Mid-sentence breaks | Every character | Same output | ms |
|---|---|---|---:|---:|---|---|---:|---:|---|---|---:|
| crlf-pg2701.txt | utf8 | blankLines | 549 | 212796 | readable | 290 to 471 (median 391) | 99.6% | 0 | all 1002172 | yes | 1287 |
| hi-premchand-idgah.txt | utf8 | blankLines | 13 | 4904 | readable | 361 to 409 (median 399) | 100.0% | 0 | all 18943 | yes | 39 |
| lines-pg1952.txt | utf8 | lines | 17 | 6085 | readable | 351 to 388 (median 367) | 100.0% | 0 | all 25144 | yes | 29 |
| pg1342.txt | utf8 | blankLines | 334 | 127360 | readable | 350 to 441 (median 382) | 100.0% | 0 | all 591106 | yes | 520 |
| pg1952.txt | utf8 | blankLines | 17 | 6085 | readable | 351 to 388 (median 367) | 100.0% | 0 | all 25144 | yes | 34 |
| pg2701.txt | utf8 | blankLines | 549 | 212796 | readable | 290 to 471 (median 391) | 99.6% | 0 | all 1002172 | yes | 875 |
| pg46.txt | utf8 + BOM | blankLines | 84 | 31587 | readable | 350 to 431 (median 379) | 100.0% | 0 | all 145142 | yes | 146 |
| utf16be-pg46.txt | utf16be | blankLines | 84 | 31587 | readable | 350 to 431 (median 379) | 100.0% | 0 | all 145142 | yes | 159 |
| utf16le-bom-pg1952.txt | utf16le + BOM | blankLines | 17 | 6085 | readable | 351 to 388 (median 367) | 100.0% | 0 | all 25144 | yes | 29 |
| windows1252-pg1342.txt | windows1252 | blankLines | 334 | 127360 | readable | 350 to 441 (median 382) | 100.0% | 0 | all 591106 | yes | 573 |

## Spec section 6

| Measure | Result | Threshold | Verdict |
|---|---|---|---|
| Encoding detected correctly | 100.0% | 100% | PASS |
| Text completeness (mean over passages) | 100.0% | ≥ 99.5% | PASS |
| Every character, against Python's reading | 10 of 10 files | 100% | PASS |
| Reading order on sample passages | 100.0% | 100% | PASS |
| Page breaks at a sentence or paragraph end | 100.0% | 100% | PASS |
| Pages of 300 to 500 words (all but the last page of each file) | 99.8% | ≥ 95% | PASS |
| Same output on every run | 10 of 10 files | 100% | PASS |
| Passes ST-01 validation | 10/10 | 100% | PASS |
| Verdict `readable` (ST-07) | 10/10 | all | PASS |

## Sections (ST-05)

| File | Expected from | Found by | Sections | Expected | Found | Recall | Precision |
|---|---|---|---:|---:|---:|---:|---:|
| crlf-pg2701.txt | chapters | chapterLines | 135 | 135 | 135 | 100.0% | 100.0% |
| hi-premchand-idgah.txt | chapters | none | 0 | 0 | 0 | 100.0% | 100.0% |
| lines-pg1952.txt | chapters | none | 0 | 0 | 0 | 100.0% | 100.0% |
| pg1342.txt | chapters | chapterLines | 61 | 61 | 61 | 100.0% | 100.0% |
| pg1952.txt | chapters | none | 0 | 0 | 0 | 100.0% | 100.0% |
| pg2701.txt | chapters | chapterLines | 135 | 135 | 135 | 100.0% | 100.0% |
| pg46.txt | chapters | none | 0 | 0 | 0 | 100.0% | 100.0% |
| utf16be-pg46.txt | chapters | none | 0 | 0 | 0 | 100.0% | 100.0% |
| utf16le-bom-pg1952.txt | chapters | none | 0 | 0 | 0 | 100.0% | 100.0% |
| windows1252-pg1342.txt | chapters | chapterLines | 61 | 61 | 61 | 100.0% | 100.0% |

| Measure | Result | Threshold | Verdict |
|---|---|---|---|
| TXT chapter lines found as sections | 100.0% | 100% | PASS |
| Found sections on the expected start page | - | 100% | no data |
| Files with no sections reported as having none | 100.0% | 100% | PASS |
