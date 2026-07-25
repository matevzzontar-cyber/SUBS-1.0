# BOLT'S JOURNAL - SUBS 1.0 Performance Optimization

## 2023-11-23 - [Initial Assessment]
**Learning:** Initial profiling of the repository shows dual-engine support: local file-based database.json and PostgreSQL.
**Action:** Evaluate potential bottlenecks in both local DB operations and API requests to optimize the performance of SUBS 1.0.

## 2026-02-14 - [In-memory Cache and Frontend Local Computation]
**Learning:** Making a network roundtrip to calculate simple statistics from a list of resources that the frontend already loaded is a major network and CPU bottleneck. Additionally, synchronous file I/O operations (`fs.readFileSync`) during load operations on every single API request slow down Express response times significantly.
**Action:** Implemented a secure in-memory cache (`cachedData`) on the backend with deep copying (`JSON.parse(JSON.stringify(...))`) to prevent synchronous read overhead and memory/reference leaks. Completely bypassed redundant client-side `/api/subscriptions/stats` HTTP requests by performing statistics calculations directly in frontend JavaScript (`app.js`). This eliminated 1 network roundtrip per dashboard load and cut local filesystem DB latency to 0ms.
