# Bolt's Journal - Subscription Management Application Performance

This journal logs critical architectural learnings, performance bottlenecks, and rejected optimization patterns for SUBS 1.0.

## 2025-02-18 - [In-Memory Cache for Local JSON Database]
**Learning:**
1. Performing synchronous filesystem reads (`fs.readFileSync`) on every GET request in `server.js` blocks the Node.js single-threaded event loop, creating a significant server-side bottleneck under high concurrency.
2. Returning a direct reference to the in-memory cache can lead to reference leakage and cache pollution if callers mutate the returned objects/arrays. Returning a deep copy prevents this corruption.

**Action:**
1. Implement an in-memory database cache (`cachedData`) in `server.js` that loads data from `database.json` once on initial demand and returns a deep copy on subsequent loads, completely avoiding synchronous read I/O bottlenecks.
2. Sync the in-memory cache directly during creation, updates, and deletion before writing changes to disk.
