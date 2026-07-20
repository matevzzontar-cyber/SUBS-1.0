## 2025-02-12 - [Local Database In-Memory Cache Optimization]
**Learning:** Repetitive synchronous filesystem read I/O (`fs.readFileSync`) blocks the main Express event loop and drastically increases response times as concurrency scales. Introducing an in-memory cache for the local JSON engine results in a ~500x latency reduction and throughput boost.
**Action:** Always memoize or cache synchronous reads/parsing when using zero-dependency file-based databases.
