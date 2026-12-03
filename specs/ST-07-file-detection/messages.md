# ST-07 · User messages (approved 2026-12-03)

Generated from `packages/shravya_extract_core/lib/src/messages.dart` and approved by you (task C2). English only for now; each message has a key (`error.<code>`, `verdict.<kind>`) for translations later.

| When | Title | What happened | What to do |
|---|---|---|---|
| `pdf.encrypted` | Protected file | This file is locked with a password. | Open it in another app, remove the password, and try again. |
| `pdf.corrupted` | Can't open this file | This file seems damaged or incomplete. | Try downloading it again, or open it in another app and save a new copy. |
| `pdf.unsupported` | Can't read this PDF | This kind of PDF isn't supported yet. | If you can, save it again as a normal PDF. |
| `pdf.tooLarge` | File too large | This file is too large. The limit is 50 MB and 2,000 pages. |  |
| `extract.cancelled` | (no message) |  |  |
| `docx.encrypted` | Protected file | This file is locked with a password. | Open it in another app, remove the password, and try again. |
| `docx.corrupted` | Can't open this file | This file seems damaged or incomplete. | Try downloading it again, or open it in another app and save a new copy. |
| `docx.unsupported` | Can't read this Word file | This kind of Word file isn't supported yet. | Open it in Word or Google Docs and save it again as .docx. |
| `docx.tooLarge` | File too large | This file is too large. The limit is 50 MB and 2,000 pages. |  |
| `docx.legacyDoc` | Old Word format | This is an older Word file (.doc). | Open it in Word or Google Docs and save it as .docx. |
| `txt.encoding` | Can't read the characters | The characters in this file couldn't be read. | Save it again as UTF-8 text. |
| `txt.unsupported` | Not a text file | This file doesn't contain plain text. |  |
| `txt.tooLarge` | File too large | This file is too large. The limit is 50 MB and 2,000 pages. |  |
| `extract.internal` | Something went wrong | The app couldn't read this file. | Please try again. If it keeps happening, report it. |
| `verdict empty` | Nothing to read | This document has no text. |  |
| `verdict scanned (3 text pages)` | Scanned document | This looks like a scanned document or pictures of pages. Reading text from pictures isn't supported yet. | You can listen to the 3 pages that have text. |
| `verdict scanned (no text pages)` | Scanned document | This looks like a scanned document or pictures of pages. Reading text from pictures isn't supported yet. |  |
| `verdict unreadableText` | Can't read the text | The text in this PDF is stored in a way that can't be read. | Try another copy of the document. |
| `readable, picture pages 4 and 9` | Some pages are pictures | Pages 4 and 9 have no text to read. | They will be skipped. |
