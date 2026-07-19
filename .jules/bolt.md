# Bolt's Journal - SUBS 1.0

## 2026-07-19 - Synchronous JSON Database I/O Caching
**Learning:** In local-only development using a single-file JSON database (`database.json`), every read request synchronously loads and parses the entire file from disk (`fs.readFileSync`), which blocks the Node.js event loop and degrades response times under load.
**Action:** Implement in-memory caching for `loadJsonData` and update the cache on `saveJsonData`. This keeps read operations virtually instant (O(1) from memory) while ensuring writing to disk remains safe and durable, resulting in a dramatic performance speedup for all read endpoints.
