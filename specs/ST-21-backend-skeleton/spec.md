# ST-21 · Backend skeleton and API contract: Spec

| | |
|---|---|
| **Story** | [ST-21](../../docs/story.md#st-21--backend-skeleton-and-api-contract) |
| **PRD** | 12 (Backend), 10 (Privacy and security), 11 (Scalability) |
| **Design** | No screens. Nothing changes in the app. |
| **Depends on** | [ST-01](../ST-01-document-map-contract/spec.md) (the document map, position and scope schemas in `contracts/schemas/`) |
| **Used by** | ST-22 (sign-in), ST-23 (sync), ST-24 (limits), ST-25 (deletion) |
| **Status** | Draft, paused 2026-12-13: the backend waits for the first AI feature ([story index](../../docs/story.md#story-index)). Not approved yet. |
| **Next** | Review again when Phase 3 is planned |

## 1. Why

So far everything runs on the phone (ADR 0001). The next stories need a
server: accounts (ST-22), the library on more than one phone (ST-23),
limits (ST-24) and deleting data (ST-25).

Before any of that, the team needs three things agreed: what the server
is built with, what the app and the server say to each other (the API),
and how secrets stay out of a public repo. This story settles them with a
small server that runs, and a written API that later stories fill in.

## 2. Scope

**In:**
- The server's language and framework, chosen and recorded as ADR 0002
  (Q1).
- A small server in `backend/` that runs on the PC and answers a health
  check (4.2).
- The API contract: one OpenAPI file, `contracts/api/openapi.yaml`, for
  library items, positions, scopes and document maps (4.3). It reuses the
  ST-01 schemas, so the shapes are defined once.
- Every API path in the contract exists on the server and answers "not
  built yet" (501) until its story builds it (4.4).
- Settings from the environment, never from the repo (4.5).
- A CI workflow that lints and tests the server and checks the contract
  (4.6).

**Out:**
- Sign-in (ST-22). The contract names the sign-in method, but nothing
  checks it yet.
- A database, and storing anything (ST-23). Q2.
- Putting the server on the internet (hosting, a domain, HTTPS
  certificates). Q3.
- Any change to the app. The app does not call the server until ST-22.
- Uploading documents or their text. ADR 0001 still holds: documents stay
  on the phone. Q4.

## 3. Terms

- **Server (backend):** a program on a computer on the internet that the
  app talks to. In this story it only runs on the PC and in CI.
- **API:** the list of requests the app can send, and the answers.
- **Contract:** the API written down in a standard form (OpenAPI), so both
  sides can be checked against it.
- **Health check:** a request that answers "I'm running", used by hosting
  to know the server is up.
- **Secret:** a password or key the server needs (for example to a
  database). It must never be in the repo.

## 4. Requirements

### 4.1 The stack (Q1)

1. The server's language, web framework and test tools are chosen in this
   spec and recorded in `docs/decisions/0002-backend-stack.md`, with the
   reasons and what was turned down.
2. The choice must run on the Windows PC, in Linux CI, and in a Linux
   container for hosting later.

### 4.2 The server

1. Lives in `backend/`. One command starts it on the PC (port from the
   settings, 8080 by default).
2. `GET /health` answers `200` with `{"status": "ok", "version":
   "<version>"}` within 100 ms. It needs no sign-in and touches nothing
   else.
3. Every answer has a request id (a header), so a log line can be matched
   to a request. Logs never contain document text, titles, file names or
   personal data, only the method, path, status, time taken and the id.
4. An unknown path answers `404`, and a server error `500`, both with the
   error shape in 4.3.5. A crash in one request does not stop the server.
5. It stops cleanly on Ctrl+C (and on the stop signal hosting sends).

### 4.3 The API contract

1. One file, `contracts/api/openapi.yaml`, OpenAPI 3.1. Its version
   starts at `0.1.0`; all paths are under `/v1`.
2. The shapes of a document manifest, a text chunk, a position and a
   scope are **not copied**: the contract points to the ST-01 files in
   `contracts/schemas/`. A change there is a change to the API.
3. **Library items** (one per document a user keeps):
   - `GET /v1/library`: all of the user's items.
   - `PUT /v1/library/{documentId}`: add or change one item.
   - `DELETE /v1/library/{documentId}`: remove it, with everything under
     it.
   - An item holds what the Library shows today (ST-18): document id,
     added, title the user gave (or none), the map's title, pages and
     page kind, language, favourite, last played, and when it was last
     changed. No text.
4. **Positions and scopes** (ST-17, ST-11):
   - `GET` and `PUT /v1/library/{documentId}/position`: the saved place,
     an ST-01 position plus when it was saved. When two phones disagree,
     the newer one wins (ST-23); the contract carries the time for that.
   - `GET` and `PUT /v1/library/{documentId}/scope`: the "Start from"
     choice, an ST-01 scope.
5. **Document maps** (Q4):
   - `PUT` and `GET /v1/documents/{documentId}/manifest`, and
     `PUT` and `GET /v1/documents/{documentId}/chunks/{chunk}`.
   - Marked in the contract as "only when the user turns on keeping
     documents on the server" (PRD Open Question 4, ST-23). Chunks hold
     the document's text, so they are never sent without that choice.
6. **Errors:** every error answer has one shape: `{"code": "...",
   "message": "..."}`, with a stable `code` (for example
   `not_implemented`, `not_found`, `invalid`). The message is for
   developers; the app shows its own words.
7. **Sign-in:** the contract declares a bearer token on every `/v1` path
   (ST-22 decides where tokens come from). `/health` has none.
8. Every request and answer in the contract has an example, and the
   examples are checked against the schemas (4.6).

### 4.4 Paths not built yet

1. Every `/v1` path and method in the contract exists on the server and
   answers `501` with code `not_implemented`.
2. A test reads the contract and checks that the server has every path
   and method in it, and none that are not in it. So the contract and the
   server can't drift apart.

### 4.5 Settings and secrets

1. The server reads its settings from environment variables only: port,
   environment name (`development`, `test`, `production`), log level.
2. `backend/.env.example` lists every setting with a safe example value
   and a one-line note. Real `.env` files are ignored by git.
3. A missing or wrong setting stops the server at start with a clear
   message naming the setting (never its value).
4. CI fails if a `.env` file (other than `.env.example`) or a file that
   looks like a key (`*.pem`, `*.key`, service account JSON) is added to
   the repo.
5. Nothing in this story needs a real secret. The repo is public: no
   keys, no passwords, no personal data, ever.

### 4.6 CI

1. A new workflow, `backend.yml`, runs on a push that touches `backend/`
   or `contracts/`, and by hand. Linux only, so no macOS minutes.
2. It runs: the formatter check, the analyzer or linter, the server's
   tests (health, errors, settings, the contract match in 4.4), an
   OpenAPI lint of the contract, and the example check in 4.3.8.
3. The existing `contracts.yml` keeps checking the ST-01 schemas, and
   still passes.

## 5. Edge cases

- **Port already in use:** the server stops with "Port 8080 is in use"
  and a non-zero exit code.
- **A request with a body that isn't JSON** to a `/v1` path: `501` (not
  built yet) for now; ST-23 adds `400 invalid`.
- **Very large request body:** refused with `413` above 4 MB, before it
  is read in full. A text chunk holds 20 pages (ST-01 `chunkPages`),
  usually a few hundred KB; the plan measures the largest in the corpus
  and sets the limit with room to spare.
- **The ST-01 schemas change:** the contract lint and example check run
  again, because `contracts/` is part of the trigger.
- **Windows and Linux line endings:** the contract and examples are read
  the same on both.

## 6. Checks and thresholds

| Measure | Threshold |
|---|---|
| ADR 0002 written, with the choice, reasons and options turned down | Present and linked from the spec |
| Server starts on the PC with one command | Yes, documented in `backend/README.md` |
| `/health` (test) | `200`, the shape in 4.2.2, under 100 ms |
| Unknown path, server error, large body (tests) | `404`, `500`, `413`, each with the error shape |
| Contract lint (OpenAPI 3.1) | No errors |
| Examples against the schemas | All valid |
| Contract and server match (test) | Every path and method, both ways |
| Settings (tests) | A missing or wrong setting stops start with its name |
| Logs (test) | No body, title, file name or token in any log line |
| Secret check in CI | Fails on a committed `.env` or key file (proved once with a test branch, then removed) |
| `backend.yml` | Green on Linux |
| App, extraction and contracts CI | Unchanged and still green |

## 7. Errors

Developer-facing only (no app screens). Codes: `not_implemented` (501),
`not_found` (404), `too_large` (413), `internal` (500). Later stories add
`invalid` (400), `unauthorized` (401) and `forbidden` (403).

## 8. Acceptance criteria

1. The backend stack is chosen and recorded in ADR 0002 (4.1).
2. The server in `backend/` runs on the PC and answers the health check
   (4.2).
3. The OpenAPI contract covers library items, positions, scopes and
   document maps, reusing the ST-01 schemas (4.3).
4. The server and the contract match, path for path (4.4).
5. Settings come from the environment, and CI stops secrets from being
   committed (4.5).
6. CI lints and tests the server and checks the contract (4.6).

## 9. Open questions

| # | Question | Recommendation |
|---|---|---|
| Q1 | What is the server built with? | **Dart, with the `shelf` web package.** The main reason: the server can use the same `shravya_contracts` package as the app, so a document map or position is checked by the very same code on both sides, not by a copy in another language. One language for the whole project, already installed and in CI. Turned down: **TypeScript (Node)**, the biggest ecosystem and good hosting, but the ST-01 checks would have to be written twice; **Python (FastAPI)**, writes OpenAPI for you, same problem; **a hosted service (Supabase or Firebase)** with no server code, quick for sign-in and storage, but the PRD's usage limits, provider fallback and AI layer (12) need our own server anyway, and it ties us to one vendor (PRD 12, "not tightly coupled"). A hosted sign-in service can still be used inside ST-22 with a Dart server. The cost of Dart: fewer ready-made server libraries than Node, so some pieces (for example payment webhooks) may need more code. |
| Q2 | Add the database now? | **No, in ST-23.** Nothing is stored until sync. ST-23 picks it (likely PostgreSQL, which runs locally in Docker; Docker is on the PC). Adding it now would be untested weight. |
| Q3 | Put the server on the internet now? | **No.** It does nothing useful yet, and a public server needs HTTPS, monitoring and a cost decision. Hosting is chosen in ST-22, when the app first needs it. The server is built so it can run in a Linux container. |
| Q4 | Should the contract include document maps, given ADR 0001 keeps documents on the phone? | **Yes, in the contract, but marked "only with keeping documents on the server turned on".** ST-23 decides whether that choice exists (PRD Open Question 4), and ST-25 says clearly when content leaves the phone. Writing the paths now keeps the API whole and costs nothing; no code sends a document. |
| Q5 | Where does the contract live: `contracts/api/` or `backend/`? | **`contracts/api/`,** next to the ST-01 schemas it points to. It is shared by the app and the server, not owned by the server. |
