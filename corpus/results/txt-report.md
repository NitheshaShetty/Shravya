# TXT corpus report (ST-04)

Extractor shravya-txt 0.1.0. 8 files. Every file is run twice with ST-01 validation on.

| File | Encoding found | Paragraphs | Pages | Words | Words a page (all but the last) | 300 to 500 | Mid-sentence breaks | Every character | Same output | ms |
|---|---|---|---:|---:|---|---:|---:|---|---|---:|
| lines-pg1952.txt | utf8 | lines | 17 | 6085 | 351 to 388 (median 367) | 100.0% | 0 | all 25144 | yes | 371 |
| pg1342.txt | utf8 | blankLines | 334 | 127360 | 350 to 441 (median 382) | 100.0% | 0 | all 591106 | yes | 593 |
| pg1952.txt | utf8 | blankLines | 17 | 6085 | 351 to 388 (median 367) | 100.0% | 0 | all 25144 | yes | 35 |
| pg2701.txt | utf8 | blankLines | 549 | 212796 | 290 to 471 (median 391) | 99.6% | 0 | all 1002172 | yes | 822 |
| pg46.txt | utf8 + BOM | blankLines | 84 | 31587 | 350 to 431 (median 379) | 100.0% | 0 | all 145142 | yes | 132 |
| utf16be-pg46.txt | utf16be | blankLines | 84 | 31587 | 350 to 431 (median 379) | 100.0% | 0 | all 145142 | yes | 143 |
| utf16le-bom-pg1952.txt | utf16le + BOM | blankLines | 17 | 6085 | 351 to 388 (median 367) | 100.0% | 0 | all 25144 | yes | 27 |
| windows1252-pg1342.txt | windows1252 | blankLines | 334 | 127360 | 350 to 441 (median 382) | 100.0% | 0 | all 591106 | yes | 531 |

## Spec section 6

| Measure | Result | Threshold | Verdict |
|---|---|---|---|
| Encoding detected correctly | 100.0% | 100% | PASS |
| Text completeness (mean over passages) | 100.0% | ≥ 99.5% | PASS |
| Every character, against Python's reading | 8 of 8 files | 100% | PASS |
| Reading order on sample passages | 100.0% | 100% | PASS |
| Page breaks at a sentence or paragraph end | 100.0% | 100% | PASS |
| Pages of 300 to 500 words (all but the last page of each file) | 99.9% | ≥ 95% | PASS |
| Same output on every run | 8 of 8 files | 100% | PASS |
| Passes ST-01 validation | 8/8 | 100% | PASS |
