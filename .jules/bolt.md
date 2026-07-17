# Bolt's Journal - Critical Learnings Only

## 2025-03-04 - Initial Setup & Baseline Analysis
**Learning:** The application currently makes two sequential/parallel API calls (`/api/subscriptions` and `/api/subscriptions/stats`) on initial page load and after every CRUD action (add, edit, delete). This triggers multiple redundant synchronous file reads/database queries on the backend to load and parse the exact same subscription data twice.
**Action:** Consolidate data fetching on the frontend by fetching subscriptions once and calculating stats on the client side. This eliminates 50% of the network requests and half of the backend DB/file operations, significantly reducing latency and server load.
