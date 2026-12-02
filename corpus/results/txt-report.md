# TXT corpus report (ST-04)

Extractor shravya-txt 0.2.0. 10 files. Every file is run twice with ST-01 validation on.

| File | Encoding found | Paragraphs | Pages | Words | Words a page (all but the last) | 300 to 500 | Mid-sentence breaks | Every character | Same output | ms |
|---|---|---|---:|---:|---|---:|---:|---|---|---:|
| crlf-pg2701.txt | utf8 | blankLines | 549 | 212796 | 290 to 471 (median 391) | 99.6% | 0 | all 1002172 | yes | 1775 |
| hi-premchand-idgah.txt | utf8 | blankLines | 13 | 4904 | 361 to 409 (median 399) | 100.0% | 0 | all 18943 | yes | 34 |
| lines-pg1952.txt | utf8 | lines | 17 | 6085 | 351 to 388 (median 367) | 100.0% | 0 | all 25144 | yes | 32 |
| pg1342.txt | utf8 | blankLines | 334 | 127360 | 350 to 441 (median 382) | 100.0% | 0 | all 591106 | yes | 651 |
| pg1952.txt | utf8 | blankLines | 17 | 6085 | 351 to 388 (median 367) | 100.0% | 0 | all 25144 | yes | 33 |
| pg2701.txt | utf8 | blankLines | 549 | 212796 | 290 to 471 (median 391) | 99.6% | 0 | all 1002172 | yes | 1021 |
| pg46.txt | utf8 + BOM | blankLines | 84 | 31587 | 350 to 431 (median 379) | 100.0% | 0 | all 145142 | yes | 160 |
| utf16be-pg46.txt | utf16be | blankLines | 84 | 31587 | 350 to 431 (median 379) | 100.0% | 0 | all 145142 | yes | 193 |
| utf16le-bom-pg1952.txt | utf16le + BOM | blankLines | 17 | 6085 | 351 to 388 (median 367) | 100.0% | 0 | all 25144 | yes | 36 |
| windows1252-pg1342.txt | windows1252 | blankLines | 334 | 127360 | 350 to 441 (median 382) | 100.0% | 0 | all 591106 | yes | 675 |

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

## Sections (ST-05)

| File | Expected from | Found by | Sections | Expected | Found | Recall | Precision |
|---|---|---|---:|---:|---:|---:|---:|
| crlf-pg2701.txt | chapters | chapterLines | 130 | 135 | 130 | 96.3% | 100.0% |
| hi-premchand-idgah.txt | chapters | none | 0 | 0 | 0 | 100.0% | 100.0% |
| lines-pg1952.txt | chapters | none | 0 | 0 | 0 | 100.0% | 100.0% |
| pg1342.txt | chapters | chapterLines | 60 | 61 | 60 | 98.4% | 100.0% |
| pg1952.txt | chapters | none | 0 | 0 | 0 | 100.0% | 100.0% |
| pg2701.txt | chapters | chapterLines | 130 | 135 | 130 | 96.3% | 100.0% |
| pg46.txt | chapters | none | 0 | 0 | 0 | 100.0% | 100.0% |
| utf16be-pg46.txt | chapters | none | 0 | 0 | 0 | 100.0% | 100.0% |
| utf16le-bom-pg1952.txt | chapters | none | 0 | 0 | 0 | 100.0% | 100.0% |
| windows1252-pg1342.txt | chapters | chapterLines | 60 | 61 | 60 | 98.4% | 100.0% |

| Measure | Result | Threshold | Verdict |
|---|---|---|---|
| TXT chapter lines found as sections | 96.9% | 100% | FAIL |
| Found sections on the expected start page | - | 100% | no data |
| Files with no sections reported as having none | 100.0% | 100% | PASS |

### Section differences

- crlf-pg2701.txt: expected, not found: "CHAPTER 56. Of the Less Erroneous Pictures of Whales, and th…"
- crlf-pg2701.txt: expected, not found: "CHAPTER 57. Of Whales in Paint; in Teeth; in Wood; in Sheet-…"
- crlf-pg2701.txt: expected, not found: "CHAPTER 73. Stubb and Flask kill a Right Whale; and Then Hav…"
- crlf-pg2701.txt: expected, not found: "CHAPTER 105. Does the Whale’s Magnitude Diminish?—Will He Pe…"
- crlf-pg2701.txt: expected, not found: "CHAPTER 120. The Deck Towards the End of the First Night Wat…"
- pg1342.txt: expected, not found: "CHAPTER XXXVIII."
- pg2701.txt: expected, not found: "CHAPTER 56. Of the Less Erroneous Pictures of Whales, and th…"
- pg2701.txt: expected, not found: "CHAPTER 57. Of Whales in Paint; in Teeth; in Wood; in Sheet-…"
- pg2701.txt: expected, not found: "CHAPTER 73. Stubb and Flask kill a Right Whale; and Then Hav…"
- pg2701.txt: expected, not found: "CHAPTER 105. Does the Whale’s Magnitude Diminish?—Will He Pe…"
- pg2701.txt: expected, not found: "CHAPTER 120. The Deck Towards the End of the First Night Wat…"
- windows1252-pg1342.txt: expected, not found: "CHAPTER XXXVIII."
