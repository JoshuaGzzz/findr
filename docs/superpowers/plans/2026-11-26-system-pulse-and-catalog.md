# System Pulse & Expanded Catalog Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Replace the disconnected "DSA Lab" with **System Pulse** (`#pulse`) wired to live operations and real inventory across every tab, add public Missing-report browsing alongside Found items on Search, and populate FINDr with 24+ photo-illustrated campus items and reports.

**Architecture:** Extend `dsa.js` with `Queue`, `linearSearch`, `jumpSearch`, step-tracing (`traceSearch`), range comparison counters, and benchmarking so live comparisons and telemetry work identically in standalone browser mode, local Python `--demo` mode, and Supabase mode. Extend `store.js` (and `supabase.js` + `0002_hardening_and_rpc.sql`) with a capped live telemetry stream, real-inventory search tracing, sanitized public Missing-report search, and expanded photo-backed seed data; sync `backend/` (`demo_items.json`, `engine.py`, `findr_api.py`); and update `app.js` + `style.css` + `build.js` outputs.

**Tech Stack:** Vanilla ES2020 JavaScript (UMD modules bundled via `node build.js`), CSS custom properties, Python 3.9+ standard library (`http.server`, `unittest`/`pytest`), PostgreSQL / Supabase RLS + PGlite test harness.

**Spec:** `docs/superpowers/specs/2026-11-26-system-pulse-and-catalog-design.md`

## Global Constraints

- Zero new runtime npm or Python dependencies (`package.json` and stdlib-only `backend/` stay unchanged).
- Private claim verification details (`secret`, `matched`, `missed`) and reporter `contact` / `ownerId` are never exposed to anonymous visitors or other students (`migration.test.mjs` and `e2e.test.mjs` policy invariants must hold).
- Old `#lab` URL hashes and `/api/lab/*` HTTP endpoints remain supported as aliases so existing bookmarks and tests never break.
- External item photo URLs must degrade cleanly to the category initial `.tile` when offline or blocked (never leaving a broken `<img>` icon).
- Note: `/home/joshuag/Desktop/findr-main` is not a git repository; each task ends with running its verification test suite rather than `git commit`.

## Review Focus

1. **Offline or blocked external image URLs on item cards:** When an `<img>` fails to load, a delegated `error` listener swaps the broken image for the item's colored `.tile` fallback and zoom modal guards against failed photos (tested in `smoke.js`).
2. **Anonymous/other-student privacy on public Missing reports:** `publicReport()` and SQL `public_reports()` strip `contact`, `ownerId`, and `ownerUid` while keeping `select id from reports` blocked by RLS for non-owners (tested in `store.test.js` and `migration.test.mjs`).
3. **Empty inventory or absent target in real-item search trace:** Calling `store.traceInventory()` when 0 searchable items exist or when testing a "miss" target ID returns `found: false` with valid comparison counts and empty/bounded steps instead of crashing (tested in `store.test.js`).
4. **LocalStorage round-trip & quota safety with telemetry:** Telemetry events stay in memory (capped at 80 entries) and seed URLs are compact HTTPS strings so `localStorage` serialization in `store._save()` neither bloats storage nor breaks v1 snapshot loading (tested in `store.test.js`).
5. **Standalone mode in System Pulse when Python server is off:** Visiting `#pulse` without `python backend/server.py` renders full live telemetry, real-item search traces, JS benchmarks, and live structure inspectors instead of blocking behind an "offline" wall (tested in `smoke.js`).

---

### Task 1: Queue, Linear/Jump Search Tracing, Range Counters & Benchmark in `dsa.js`

**Files:**
- Modify: `/home/joshuag/Desktop/findr-main/dsa.js`
- Test: `/home/joshuag/Desktop/findr-main/dsa.test.js`

**Interfaces:**
- Produces on `DSA` (`module.exports` / `window.DSA`):
  - `class Queue` (`enqueue(v)`, `dequeue()`, `peek()`, `get size()`, `isEmpty()`, `toArray()` — O(1) linked-list backed using `ChainNode` or list node)
  - `linearSearch(arr, target, keyFn, trace = false) -> { algorithm: "linear", found: boolean, index: number, comparisons: number, steps: Array<{ index: number, value: any }> }`
  - `jumpSearch(arr, target, keyFn, trace = false) -> { algorithm: "jump", found: boolean, index: number, comparisons: number, steps: Array<{ jump_to?: number, index?: number, value: any }> }`
  - `traceSearch(algo, arr, target, keyFn, trace = true) -> SearchTraceResult` (`algo` in `"linear" | "binary" | "jump"`, caps `steps` at `64`, throws `Error` on unknown `algo`)
  - `rangeSearchBinary(arr, lo, hi, keyFn) -> { items: Array, comparisons: number }`
  - `rangeSearchLinear(arr, lo, hi, keyFn) -> { items: Array, comparisons: number }`
  - `runBenchmark(sizes = [1000, 10000, 50000], queries = 120) -> { sizes: number[], algorithms: ["linear", "binary", "jump"], rows: Array<{ n: number, case: "best"|"average"|"worst", linear: { comparisons: number, us: number }, binary: { comparisons: number, us: number }, jump: { comparisons: number, us: number } }> }` (validates `1 <= sizes.length <= 6` and `1 <= s <= 200000`)

- [ ] **Step 1: Write failing unit tests in `dsa.test.js`**

Add test groups in `/home/joshuag/Desktop/findr-main/dsa.test.js` asserting:
```js
t("FIFO queue enqueue, dequeue, peek, empty", () => {
  const q = new D.Queue();
  assert.ok(q.isEmpty());
  q.enqueue("c1"); q.enqueue("c2"); q.enqueue("c3");
  assert.strictEqual(q.size, 3);
  assert.strictEqual(q.peek(), "c1");
  assert.strictEqual(q.dequeue(), "c1");
  assert.deepStrictEqual(q.toArray(), ["c2", "c3"]);
  q.dequeue(); q.dequeue();
  assert.strictEqual(q.dequeue(), undefined);
});

t("traceSearch compares linear, jump, and binary on hits, misses, empty arrays, and bad algo", () => {
  const arr = Array.from({ length: 32 }, (_, i) => ({ id: i * 2 }));
  const key = (x) => x.id;
  const lin = D.traceSearch("linear", arr, 44, key);
  const jmp = D.traceSearch("jump", arr, 44, key);
  const bin = D.traceSearch("binary", arr, 44, key);
  assert.strictEqual(lin.index, 22);
  assert.strictEqual(jmp.index, 22);
  assert.strictEqual(bin.index, 22);
  assert.ok(bin.comparisons < jmp.comparisons && jmp.comparisons < lin.comparisons);
  assert.strictEqual(D.traceSearch("binary", arr, 45, key).found, false);
  assert.strictEqual(D.traceSearch("jump", [], 10, key).comparisons, 0);
  assert.throws(() => D.traceSearch("quantum", arr, 10, key), /Unknown search algorithm/);
});

t("rangeSearchBinary vs rangeSearchLinear agree and count comparisons", () => {
  const arr = Array.from({ length: 64 }, (_, i) => ({ t: i * 10 }));
  const b = D.rangeSearchBinary(arr, 100, 150, (x) => x.t);
  const l = D.rangeSearchLinear(arr, 100, 150, (x) => x.t);
  assert.deepStrictEqual(b.items, l.items);
  assert.strictEqual(b.items.length, 6);
  assert.ok(b.comparisons < l.comparisons);
});

t("runBenchmark produces ordered comparison counts and rejects invalid sizes", () => {
  const b = D.runBenchmark([100, 1000], 20);
  assert.strictEqual(b.rows.length, 6);
  const worst = b.rows.find((r) => r.n === 1000 && r.case === "worst");
  assert.strictEqual(worst.linear.comparisons, 1000);
  assert.ok(worst.binary.comparisons < worst.jump.comparisons && worst.jump.comparisons < worst.linear.comparisons);
  assert.throws(() => D.runBenchmark([]), /sizes/);
  assert.throws(() => D.runBenchmark([500000]), /200000/);
});
```

- [ ] **Step 2: Run `node dsa.test.js` to verify new tests fail**

Run: `node /home/joshuag/Desktop/findr-main/dsa.test.js`
Expected: FAIL (`D.Queue is not a constructor` / `D.traceSearch is not a function`).

- [ ] **Step 3: Implement `Queue`, `linearSearch`, `jumpSearch`, `traceSearch`, `rangeSearchBinary`, `rangeSearchLinear`, and `runBenchmark` in `dsa.js`**

Match the exact comparison-counting and step-recording rules in `backend/findr_dsa/searching.py` (`MAX_TRACE = 64`, `upperBound` + `lowerBound` for `rangeSearchBinary`, deterministic PRNG for `runBenchmark` average-case targets, `performance.now()` timing converted to microseconds). Export all new symbols alongside existing exports without changing existing `binarySearch(arr, target, keyFn) -> index` behavior.

- [ ] **Step 4: Run `node dsa.test.js` to verify all tests pass**

Run: `node /home/joshuag/Desktop/findr-main/dsa.test.js`
Expected: PASS (`11 test groups passed`).

---

### Task 2: Live Telemetry, Real-Inventory Tracing, Public Missing Search & Expanded Photo Catalog in Store + Supabase

**Files:**
- Modify: `/home/joshuag/Desktop/findr-main/store.js`
- Modify: `/home/joshuag/Desktop/findr-main/supabase/migrations/0002_hardening_and_rpc.sql`
- Modify: `/home/joshuag/Desktop/findr-main/supabase/seed_demo.sql`
- Modify: `/home/joshuag/Desktop/findr-main/supabase.js`
- Test: `/home/joshuag/Desktop/findr-main/store.test.js`
- Test: `/home/joshuag/Desktop/findr-main/supabase/tests/migration.test.mjs`
- Test: `/home/joshuag/Desktop/findr-main/supabase/tests/e2e.test.mjs`

**Interfaces:**
- Consumes from Task 1 (`DSA`): `Queue`, `traceSearch`, `rangeSearchBinary`, `rangeSearchLinear`, `runBenchmark`.
- Produces on `Store` (and inherited/adapted by `RemoteStore`):
  - `this.telemetry` (in-memory array capped at `80`, newest first via `store.telemetryLog(limit = 40)`): entries `{ seq, at, tab, op, dsa, summary, metrics }` recorded automatically during `search`, `searchMissing`, `suggest`, `createFoundItem`, `receiveItem`, `rejectPending`, `submitClaim`, `approveClaim`, `rejectClaim`, `sweepRetention`, `archiveItem`, `processOldest`, `undo`, `createReport`, `closeReport` (with `{ silent: true }` option or `this._seeding` flag suppressed during initial `_load()` so the user sees clean seed summary + real live actions, plus 4-5 initial operational events from `seedDemo()` so System Pulse already has realistic activity on first open!).
  - `store.search({ q, category, gate, from, to, sort, algo = "binary", silent = false }) -> { results, didYouMean, total, metrics: { engine: "js", algorithm, indexed, windowComparisons, trieWords, ms } }`
  - `store.publicReport(r) -> { id, title, category, categoryLabel, tags, description, gate, gateName, lostAt, status, createdAt }` (never includes `contact`, `ownerId`, `ownerName`, `ownerUid`).
  - `store.searchMissing({ q = "", category = "", gate = "", from = null, to = null, sort = "relevance", silent = false } = {}) -> { results: Array<{ report: PublicReport, score: number }>, didYouMean: string|null, total: number }` (searches `OPEN` reports using `this.reportTrie`, `SYN_GROUPS`, typo correction against report vocab, `lostAt` date range, and `mergeSort`).
  - `store.traceInventory({ targetId = null, miss = false, from = null, to = null } = {}) -> { items: Array<{ id, numId, title, category, gateName, foundAt }>, targetNum: number, targetItem: object|null, results: { linear, jump, binary }, window: { low, high, binaryComparisons, linearComparisons, matchedCount } }` (sorts searchable items ascending by numeric ID via `mergeSort`, defaults `targetId` to `this.lastFocusItemId` or middle searchable item, or uses an odd/unassigned numeric ID when `miss: true`).
  - `store.pulseSnapshot() -> { ops, counts, trie, hash, queues, heap, stacks, lastFocusItemId }` (aggregates live state across all structures using `DSA.Queue` for `pendingQueue`/`claimQueue`, `HashTable` bucket lengths, `Trie` vocabulary sample, `MaxHeap` retention top items, and `undoStack`).
  - SQL RPC `public.public_reports()` (`SECURITY DEFINER`, granted to `anon, authenticated`) returning `(id bigint, title text, category text, gate text, tags text[], description text, lost_at timestamptz, status text, created_at timestamptz)` for `status = 'open'`. `RemoteStore.refresh()` merges `public_reports()` into `this.publicOpenReports` (used by `searchMissing()` when anonymous or viewing other students' open missing posts, while `myReports()` continues to read only the signed-in student's own `this.reports`).
  - Expanded `seedDemo()` in `store.js`:
    - **24 items total**: 18 `UNCLAIMED`, 1 `CLAIM_PENDING` (`Black wallet`), 3 `PENDING_DROPOFF`, 2 `ARCHIVED` (`Orange raincoat` donated, `Broken plastic folder` archived), keeping `House keys with red lanyard` (52 days old) as `#1` oldest unclaimed item, keeping exactly 2 `"Black umbrella"` items so lookalike/umbrella assertions stay true, and attaching verified Wikimedia Commons HTTPS photo URLs (`https://upload.wikimedia.org/wikipedia/commons/...`) across items!
    - **8 open Missing reports** across gates and categories (including Jamie Cruz `24-01234`'s missing umbrella report).

- [ ] **Step 1: Add failing tests in `store.test.js`, `migration.test.mjs`, and `e2e.test.mjs`**

Add tests in `store.test.js` covering:
- `searchMissing` finds open missing reports by prefix/synonym/category, strips `contact` / `ownerId` / `ownerName`, and excludes `CLOSED` reports.
- `telemetryLog()` records live operations as `search`, `suggest`, `createReport`, `createFoundItem`, `receiveItem`, `submitClaim`, `approveClaim`, `undo`, and `processOldest` are called, capping length at `80`.
- `traceInventory()` compares `linear`, `jump`, and `binary` on real store items, handles `miss: true` (`found === false`), and handles an empty store (`items.length === 0`) without throwing.
- `seedDemo()` populates `>= 18` unclaimed items, `>= 12` items with HTTPS `photo` URLs, `>= 7` open missing reports searchable via `searchMissing()`, and preserves localStorage round-trip.

Add a test in `supabase/tests/migration.test.mjs` and `supabase/tests/e2e.test.mjs` verifying `public_reports()` is readable by `anon` and other students with zero `contact` or `owner_id` columns while `select id from reports` remains empty for non-owners.

- [ ] **Step 2: Run JS and SQL tests to verify they fail**

Run: `cd /home/joshuag/Desktop/findr-main && node store.test.js; npm run test:sql`
Expected: FAIL (`s.searchMissing is not a function` / `function public_reports() does not exist`).

- [ ] **Step 3: Implement `public_reports()` in `0002_hardening_and_rpc.sql`, update `supabase.js` & `supabase/seed_demo.sql`, and implement telemetry, `searchMissing`, `traceInventory`, `pulseSnapshot`, and expanded `seedDemo()` in `store.js`**

Ensure `RemoteStore` in `supabase.js` also supports `public_reports()` inside `refresh()` (updating the PGlite test client `SETOF` set in `e2e.test.mjs` to include `"public_reports"`), records telemetry on remote mutations (`receiveItem`, `submitClaim`, `approveClaim`, `rejectClaim`, `archiveItem`, `undo`, `createReport`, `closeReport`, `createFoundItem`), and keeps `myReports()` scoped strictly to `r.ownerUid === s.userId`.

- [ ] **Step 4: Run `npm test` and `npm run test:sql` to verify everything passes**

Run: `cd /home/joshuag/Desktop/findr-main && npm test && npm run test:sql`
Expected: PASS on `dsa.test.js`, `store.test.js`, `e2e.test.mjs`, and `migration.test.mjs`.

---

### Task 3: Sync Python Engine, Expanded `demo_items.json`, and Real-Item Pulse Endpoints

**Files:**
- Modify: `/home/joshuag/Desktop/findr-main/backend/demo_items.json`
- Modify: `/home/joshuag/Desktop/findr-main/backend/findr_dsa/engine.py`
- Modify: `/home/joshuag/Desktop/findr-main/backend/findr_api.py`
- Test: `/home/joshuag/Desktop/findr-main/backend/tests/test_benchmark_and_server.py`

**Interfaces:**
- Produces HTTP endpoints on `ApiHandler` (`backend/findr_api.py`):
  - Existing `/api/health`, `/api/search`, `/api/suggest`, `/api/item/<id>`, `/api/lab/trace`, `/api/lab/benchmark`, `/api/lab/structures` preserved.
  - New `/api/pulse/trace-items?target=<id>` (runs `linear`, `jump`, and `binary` search via `searching.run(..., trace=True)` on `engine.by_id` real indexed items and returns `{ items: [public_view(x)...], target, results }`).
  - Aliases `/api/pulse/benchmark` and `/api/pulse/structures` pointing to the benchmark and structures handlers.
  - `public_view(item)` in `engine.py` includes `"photo": item.get("photo")` when present (never exposing private columns).
  - `backend/demo_items.json` expanded to the 19 searchable demo items matching `store.js` `seedDemo()` (IDs 1..19, keeping ID 4 `"Black wallet"` and `"umbrella"` / `"blue"` suggestions intact).

- [ ] **Step 1: Update and add failing Python API tests in `backend/tests/test_benchmark_and_server.py`**

Update `test_health_and_search` and `test_window_algorithms_agree_over_http` for the expanded 19-item `demo_items.json` catalog, and add `test_pulse_trace_real_items(base)` asserting `/api/pulse/trace-items?target=4` returns `code == 200`, `len(body["items"]) == 19`, `body["results"]["binary"]["found"] is True`, `body["results"]["binary"]["comparisons"] <= body["results"]["linear"]["comparisons"]`, and `/api/pulse/trace-items?target=999` returns `found is False` across all three algorithms.

- [ ] **Step 2: Run pytest to verify the new test fails**

Run: `cd /home/joshuag/Desktop/findr-main && npm run test:py`
Expected: FAIL (`404` on `/api/pulse/trace-items` and old count assertions).

- [ ] **Step 3: Update `backend/demo_items.json`, `backend/findr_dsa/engine.py`, and `backend/findr_api.py`**

Expand `demo_items.json` to 19 searchable campus items with matching titles/categories/gates/tags/photos, include optional `"photo"` in `engine.public_view()`, and add `/api/pulse/trace-items`, `/api/pulse/benchmark`, and `/api/pulse/structures` in `findr_api.py`.

- [ ] **Step 4: Run `npm run test:py` to verify all Python tests pass**

Run: `cd /home/joshuag/Desktop/findr-main && npm run test:py`
Expected: PASS (all pytest tests green).

---

### Task 4: Search Found+Missing Board, Resilient Item Photos, "System Pulse" Live View & Bundle Build

**Files:**
- Modify: `/home/joshuag/Desktop/findr-main/app.js`
- Modify: `/home/joshuag/Desktop/findr-main/style.css`
- Modify: `/home/joshuag/Desktop/findr-main/smoke.js`
- Modify: `/home/joshuag/Desktop/findr-main/README.md`
- Build outputs: `/home/joshuag/Desktop/findr-main/findr.html`, `/home/joshuag/Desktop/findr-main/artifact.html`, `/home/joshuag/Desktop/findr-main/dist/index.html`

**Interfaces:**
- Consumes from Tasks 1–3:
  - `DSA.runBenchmark`
  - `store.search`, `store.searchMissing`, `store.traceInventory`, `store.pulseSnapshot`, `store.telemetryLog`
  - Optional Python `/api/search`, `/api/suggest`, `/api/pulse/trace-items`, `/api/pulse/benchmark`

- [ ] **Step 1: Consult `modern-web-guidance` for UI patterns before editing HTML/CSS/JS**

Run `modern-web-guidance` searches for responsive data tables, accessible tablist/filter controls, and image fallback/loading patterns, and retrieve matching guides to inform `app.js` and `style.css`.

- [ ] **Step 2: Update `smoke.js` with failing end-to-end UI assertions**

Extend `/home/joshuag/Desktop/findr-main/smoke.js` to assert:
- Nav displays `"System Pulse"` and never `"DSA Lab"`, and `#lab` redirects to `pulse`.
- Search view shows `>= 18` found items, supports switching to `"Reported missing"` and `"All"` board modes to display open Missing report cards with zero leaked contact info, and clicking `"I found something like this"` pre-fills the Found form.
- Item cards render `<img ... loading="lazy">` with fallback so triggering an `error` event on an item image reveals the `.tile` fallback cleanly.
- Performing actions across tabs (searching, claiming, logging a found item, confirming drop-off, undoing, cleanup) updates `pulseView()`'s **Live Activity Stream**, **Real-Inventory Search Comparison** (Linear vs. Jump vs. Binary over real items), **Speed Benchmark** (works standalone without Python!), and **Live Data Structures Inspector**.

- [ ] **Step 3: Implement Search Found+Missing board, resilient photos, and `pulseView()` in `app.js` + `style.css`, update `README.md`, and run `npm run build`**

Key UI details in `app.js` and `style.css`:
- Replace `"lab"` with `"pulse"` in `VIEWS` (aliasing `#lab` -> `"pulse"` on initial load and `hashchange`, and `data-v="pulse"` in nav/links).
- Add Search board mode segmented tabs (`found` | `missing` | `all`, default `"all"` or `"found"`—use `"all"` or `"found"`? Let's make `"all"` show the Found at Security section followed by the Missing Reports section when unfiltered/matched, with tabs `All (Found & Missing)`, `Found at desk`, `Missing reports` so both missing and found items are immediately visible on the Search tab while keeping existing `.ticket` selectors working!). Wait: check `smoke.js` line 15 & 18: `$$("#results .ticket")` counts `.ticket` elements! If Missing report cards use `.ticket.missing-card` vs `.report-card`, using `.missing-card` (distinct from `.ticket`, which represents physical security claim-tags!) makes visual sense (missing items don't have a security punch-tag stub—they're "Missing Poster / Bulletin" cards!) AND preserves `$$("#results .ticket")` as physical held items!
- Add delegated `error` event listener (`document.addEventListener("error", ..., true)`) on `img[data-fallback-tile]` so any offline/failed photo hides the broken `<img>` and un-hides its sibling `.tile` badge.
- Build `pulseView()` with four connected sections:
  1. **Live System Activity (across all tabs):** Live counter strip + chronological stream of `store.pulseSnapshot().ops` showing the tab badge, operation, DSA structure/algorithm badge, item/query summary, and exact work metrics, plus quick action links (`Try a search`, `File a report`, `Run benchmark`).
  2. **1. Real-Inventory Search Comparison (`Linear` vs. `Jump` vs. `Binary`):** Dropdown of real searchable campus items (defaulting to `lastFocusItemId` from your latest Search/Claim/Desk interaction) + `"Test absent item (worst-case miss)"` toggle + **Date-Window Comparison** bar (`Binary lowerBound` vs `Linear scan` on real `foundAt` timestamps). Renders clickable cells labeled with real item IDs & titles (`I-0004`) showing visited steps and exact comparisons. Syncs with `/api/pulse/trace-items` when `REMOTE && PY.ok`.
  3. **2. Multi-Size Speed Benchmark:** Runs `pyGet("/api/pulse/benchmark?...")` when `PY.ok`, otherwise runs `DSA.runBenchmark(sizes)` locally in the browser so benchmarks always work!
  4. **3. Live Data Structures in Action:** Interactive live panels inspecting the real contents of FINDr's **Trie** (live word count + prefix chips), **Chained Hash Table** (bucket load bar + longest chain items), **FIFO Queues** (real pending drop-offs & pending claims), **Retention Max-Heap** (top oldest unclaimed items), and **Undo & Custody Stacks** (current undo stack & recent state transitions).
- Run `npm run build` to regenerate `findr.html`, `artifact.html`, and `dist/index.html`.

- [ ] **Step 4: Run full verification across JS, DOM smoke test, SQL, and Python**

Run:
1. `cd /home/joshuag/Desktop/findr-main && npm run build && npm test && npm run test:sql && npm run test:py`
2. Run `smoke.js` against the built bundle in a headless DOM / browser check to verify 0 `FAIL` lines.
Expected: 100% pass across all unit tests, PGlite SQL/E2E tests, pytest HTTP/DSA tests, and `smoke.js`.
