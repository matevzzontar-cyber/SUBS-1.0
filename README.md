# SUBS 1.0 - Subscription Management Application

SUBS 1.0 is a modern, responsive, and extremely efficient subscription management platform. It allows users to track and manage their recurring subscriptions, monitor monthly and annual spends in different currencies, filter by categories or billing cycles, and search through their active subscriptions.

## 🚀 Quick Start / Single-File Installation

We have prepared a self-executable installer and runner script `install_and_run.sh` that provisions the entire application automatically.

To install dependencies and start the application, simply execute:

```bash
chmod +x install_and_run.sh
./install_and_run.sh
```

Once completed, the app will install all dependencies and run a local Web Dashboard.
You can open it at: **[http://localhost:3000](http://localhost:3000)**

## 🧪 Automated Testing

We have built-in automated test suites to verify billing calculations and local JSON database integrity.

To execute the tests, run:
```bash
npm test
```

## 🏗 Technology Stack

- **Backend:** Node.js, Express, PostgreSQL Client (`pg`)
- **Frontend:** HTML5, Tailwind CSS, FontAwesome Icons, Vanilla JS (Single Page Application)
- **Database:** Double-engine architecture:
  - Local filesystem JSON database (`database.json`) for instant offline/zero-dependency execution.
  - Automatic upgrade to fully-hosted **PostgreSQL** when the `DATABASE_URL` environment variable is detected.
- **Hosting:** Optimally designed for deployment on **Render**.

## 📝 Features & UX highlights

- **Stunning KPI Cards:** Real-time summary statistics for Monthly Spend, Annual Spend, Active Subscriptions, and Total Subscriptions.
- **Interactive Search & Filter:** Instant search-on-type, filter by category (Entertainment, SaaS, Utilities, etc.), and filter by billing cycles.
- **Integrated CRUD Operations:** Sleek modal dialog for adding, editing, and deleting subscriptions.
- **Smart Currency Converter:** Change currency symbols dynamically on-the-fly.
- **Polished Tailwind CSS Styling:** Gorgeous typography, transitions, shadows, and status badges.
- **Production Postgres Integration:** Pre-configured database pool and automated Postgres schema creation.

Enjoy using SUBS 1.0!
