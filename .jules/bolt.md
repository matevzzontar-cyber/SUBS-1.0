# Bolt's Journal - Critical Learnings Only

## 2026-07-18 - Client-Side Stats Calculation Cache
**Learning:** Avoid requesting statistics from the backend on every page load if the client is already pulling the entire raw dataset. Calculating aggregates (sum, counts, averages) locally in the frontend completely eliminates a redundant network roundtrip, significantly improving dashboard latency and saving server CPU and database I/O.
**Action:** Always check if frontend loads raw list records before adding or keeping an API endpoint for basic aggregates of those records. If the client has all the raw data, compute aggregates client-side.
