# System Pulse & Expanded Lost-and-Found Catalog — Design Spec

**Date:** 2026-11-26  
**Status:** Approved

## Intent & Why
Replace the isolated, synthetic-data "DSA Lab" tab with **System Pulse** (`#pulse`), a live under-the-hood monitor and interactive comparison view connected directly to every real user and staff action across FINDr, while expanding the main Search page to display both Found items and public Missing reports with rich seeded campus data and real internet photos.

## Goals, Non-Goals & Constraints
- **Goals:**
  1. Rename `DSA Lab` to **System Pulse** (`#pulse`, preserving `#lab` hash redirect for compatibility).
  2. Connect System Pulse to live activity across every tab (Search, Report Missing, I Found Something, My Activity, Front Desk, Log an Item, Cleanup, Audit Log).
  3. Run side-by-side **Linear vs. Jump vs. Binary search** traces and comparisons directly on the **real sorted campus items** in the store (and benchmarks on real item shapes, syncing with Python `/api/*` when running).
  4. Inspect live data structures in System Pulse: `Trie`, `HashTable` chains/buckets, `Pending`/`Claim` FIFO queues, `Retention` `MaxHeap`, and `Undo`/`History` `Stack`s.
  5. Add a **Found at Desk / Missing Reports / All** mode toggle on the main Search view so visitors can search and browse public Missing-item posts alongside Found items, with an action to turn in a matching item.
  6. Seed **24+ realistic lost & found items, 7+ missing reports, pending drop-offs, and active claims** across `store.js`, `backend/demo_items.json`, and `supabase/seed_demo.sql`, with internet item photos and graceful fallback to category initial tiles if offline or blocked.
- **Non-Goals:**
  - Changing authentication flows or exposing private `secret` claim details or private student contact details publicly.
  - Adding external npm or Python dependencies.
- **Constraints:**
  - Vanilla JS/CSS bundled into `findr.html`, `artifact.html`, and `dist/index.html` via `node build.js`; Python backend remains standard-library-only.
  - All JS (`npm test`, `smoke.js`), SQL (`npm run test:sql`), and Python (`npm run test:py`) tests updated and passing.

## Approaches Considered
1. **Selected — Live In-Browser Engine + Optional Python Sync:** Extend `dsa.js` and `store.js` with `linearSearch`, `jumpSearch`, and `binarySearch` step-tracing, benchmarking, and live telemetry recording (`ops` ring buffer + live structure snapshots), while syncing search/lab endpoints with `backend/findr_api.py` when the Python server is active. Works identically in standalone `findr.html`, `python backend/server.py --demo`, and Supabase deployments.
2. **Rejected — Python-Only Activity Server:** Route all browser actions through stateful Python `POST /api/*` endpoints. Breaks standalone `findr.html` mode and loses in-memory queues/stacks across stateless Vercel serverless invocations.

## Component Design
1. **`dsa.js`:**
   - Add `linearSearch`, `jumpSearch`, `traceSearch` (supporting `linear`, `binary`, `jump` with exact `comparisons` and bounded `steps`), `rangeSearchLinear`, `rangeSearchBinary` (returning `{ items, comparisons }`), and `runBenchmark(sizes)` mirroring `backend/findr_dsa/`.
2. **`store.js` & `supabase.js`:**
   - Add live telemetry log (`this.telemetry` capped ring buffer) recording real operations across `search()`, `suggest()`, `createFoundItem()`, `receiveItem()`, `rejectPending()`, `submitClaim()`, `approveClaim()`, `rejectClaim()`, `sweepRetention()`, `archiveItem()`, `processOldest()`, `undo()`, and `createReport()`/`closeReport()`.
   - Add `searchMissing({ q, category, gate, from, sort })` and `publicReports()` (sanitized public view of `OPEN` missing reports—no private contact/owner student ID leaked to anonymous viewers, with "I found something like this" pre-fill hook).
   - Add `traceRealItems({ targetId, algo, from })` and `pulseSnapshot()` exposing real `byId` / `byTime` sorted arrays, Trie prefixes/words, HashTable bucket distribution, Pending & Claim queues, Retention heap top items, Undo/History stacks, and recent live operations.
   - Expand `seedDemo()` to 24+ diverse campus items (with internet photo URLs), 4 pending drop-offs, 2 pending claims, 2 archived/donated items, and 7 open missing reports across gates and categories.
3. **`backend/findr_api.py`, `backend/demo_items.json`, `supabase/seed_demo.sql`:**
   - Sync `demo_items.json` and `seed_demo.sql` with the expanded item catalog (including `photo_url` in `demo_items.json` / public view).
   - Add `/api/pulse/trace-items` (runs `linear`, `binary`, and `jump` search on the live `SearchEngine.by_id` items in Python!) while keeping `/api/lab/*` routes working for backwards compatibility and `/api/pulse/*` aliases.
4. **`app.js` & `style.css`:**
   - Rename nav item `"lab"` -> `"pulse"` (**"System Pulse"**, keeping `#lab` routed to `pulse`).
   - On Search view: add **Showing: All posts / Found at security / Missing reports** toggle chips/tabs, render Missing report cards alongside Found claim-tag cards (with an `"I found this"` shortcut that pre-fills the Found form), add resilient `onerror` fallback on item `<img>` tags so broken/offline URLs cleanly fall back to `.tile`, and allow Python engine metrics badge in `--demo` server mode too when IDs align or show live engine telemetry on every search!
   - On **System Pulse** view:
     - **Live Activity Stream:** Real-time feed of operations triggered across the site (with quick-jump / replay buttons and live counters).
     - **Real-Inventory Algorithm Comparison:** Pick any real campus item (defaulting to the latest searched/viewed/claimed item) or time window and watch **Linear vs. Jump vs. Binary** step through the actual campus items side-by-side, plus run the multi-size speed benchmark.
     - **Live Data Structure Inspector:** Interactive inspection of live `Trie` vocabulary, `HashTable` bucket chains, `Pending` & `Claim` FIFO queues, `Retention` `MaxHeap`, and `Undo` `Stack`.
