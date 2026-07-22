# Bolt's Journal - SUBS 1.0 Performance learnings

## 2024-10-24 - Initial Setup
**Learning:** Creating the initial journal to document performance-related insights in SUBS 1.0.
**Action:** Always maintain and refer to this journal for any performance findings.

## 2024-10-24 - Client-side Stats Calculation & In-Memory DB Cache
**Learning:**
1. Making dual concurrent fetch requests for `/api/subscriptions` and `/api/subscriptions/stats` introduced redundant network overhead and unnecessary processing on the backend. By computing statistics directly on the frontend using loaded subscriptions data, we completely eliminated the `/api/subscriptions/stats` API call.
2. The local JSON database (`database.json`) was read synchronously via `fs.readFileSync` and parsed on *every* read operation (list, add, update, delete). Introducing a simple write-through in-memory cache avoids blocking disk I/O and speeds up backend processing significantly.

**Action:**
1. Always calculate UI aggregation metrics locally on the client if the raw dataset is already available, instead of querying separate API endpoints.
2. Use safe in-memory write-through/cache-aside patterns for file-based local databases to avoid synchronous I/O blocking.
