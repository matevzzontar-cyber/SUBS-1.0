# Bolt's Journal - Subscription Management Application Performance Optimizations

## 2025-03-05 - Initial Profiling & Local Database/Network Performance
**Learning:** Evaluated backend local JSON database queries versus client-side stats calculation. Found that whenever the UI reloads data, it triggers two concurrent network calls (`/api/subscriptions` and `/api/subscriptions/stats`), both of which synchronously parse `database.json` or query the database. Synchronous JSON file parsing is a heavy CPU-blocking operation on Node's main event loop. Moreover, fetching all subscriptions provides all necessary data to calculate the exact same statistics entirely on the client, eliminating redundant HTTP roundtrips and file reads.
**Action:** Implement client-side local calculation of subscription statistics to eliminate the redundant `/api/subscriptions/stats` API call, and utilize in-memory caching for local JSON database operations to avoid synchronous disk I/O bottlenecks.
