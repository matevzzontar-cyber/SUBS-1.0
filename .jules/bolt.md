# Bolt's Journal - SUBS 1.0 Performance Optimization

This journal tracks critical learnings, architectural insights, rejected patterns, and codebase-specific performance findings.

## 2025-05-18 - Dual-Engine Dual-Endpoint I/O Bottlenecks
**Learning:** In a subscription management system with parallel frontend data fetching (e.g., loading list and stats simultaneously), endpoints often query the same dataset in parallel. When using a local JSON database, this triggers concurrent, synchronous file system reads (`fs.readFileSync`), which block the Node.js event loop. Similarly, in SQL mode, this triggers redundant, concurrent database queries.
**Action:** Apply a dual-mode in-memory caching pattern (`cachedJsonData` and `cachedPgSubscriptions`) that serves read requests in O(1) time while invalidating/updating the cache on all write, update, and delete actions to guarantee strict eventual consistency.
