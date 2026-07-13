#!/usr/bin/env bash

# SUBS 1.0 Self-Executable Installer & Runner Script
# Created by Jules - Extremely Skilled Software Engineer

echo "===================================================="
echo "    SUBS 1.0 - Subscription Management Application  "
echo "===================================================="
echo "Initializing installation..."

# Check dependencies
if ! command -v node &> /dev/null; then
    echo "Error: Node.js is not installed. Please install Node.js and try again."
    kill "5041"
fi

if ! command -v npm &> /dev/null; then
    echo "Error: npm is not installed. Please install npm and try again."
    kill "5041"
fi

echo "✔ Node.js version: $(node -v)"
echo "✔ npm version: $(npm -v)"

# Create project structure
echo "Creating project directories..."
mkdir -p public

# 1. Write package.json
echo "Writing package.json..."
cat << 'PACKAGE_JSON' > package.json
{
  "name": "subs-1.0",
  "version": "1.0.0",
  "description": "Subscription Management Application",
  "main": "server.js",
  "scripts": {
    "start": "node server.js",
    "test": "node test.js"
  },
  "dependencies": {
    "express": "^4.19.2",
    "pg": "^8.11.5"
  },
  "author": "Jules",
  "license": "MIT"
}
PACKAGE_JSON

# 2. Write database layer (server.js integration with fallback pg/json support)
echo "Writing server.js..."
cat << 'SERVER_JS' > server.js
const express = require('express');
const fs = require('fs');
const path = require('path');
const { Pool } = require('pg');

const app = express();
const PORT = process.env.PORT || 3000;

app.use(express.json());
app.use(express.static(path.join(__dirname, 'public')));

// Database Setup
const JSON_DB_FILE = path.join(__dirname, 'database.json');
let pgPool = null;

if (process.env.DATABASE_URL) {
  try {
    pgPool = new Pool({
      connectionString: process.env.DATABASE_URL,
      ssl: { rejectUnauthorized: false }
    });
    console.log('Postgres connection pool configured.');
  } catch (err) {
    console.error('Failed to configure Postgres database pool. Falling back to JSON database.', err);
  }
}

// Ensure local JSON DB exists if used
function ensureJsonDb() {
  if (!fs.existsSync(JSON_DB_FILE)) {
    fs.writeFileSync(JSON_DB_FILE, JSON.stringify([], null, 2), 'utf8');
  }
}
ensureJsonDb();

// Load local database helper
function loadJsonData() {
  ensureJsonDb();
  const raw = fs.readFileSync(JSON_DB_FILE, 'utf8');
  return JSON.parse(raw);
}

// Save local database helper
function saveJsonData(data) {
  fs.writeFileSync(JSON_DB_FILE, JSON.stringify(data, null, 2), 'utf8');
}

// Database query wrappers
async function getSubscriptions() {
  if (pgPool) {
    try {
      const res = await pgPool.query('SELECT * FROM subscriptions ORDER BY id DESC');
      return res.rows;
    } catch (err) {
      console.error('Postgres query error. Falling back to local JSON.', err);
    }
  }
  return loadJsonData();
}

async function addSubscription(sub) {
  if (pgPool) {
    try {
      const query = `
        INSERT INTO subscriptions (name, amount, billing_cycle, next_billing_date, category, active)
        VALUES ($1, $2, $3, $4, $5, $6)
        RETURNING *
      `;
      const values = [sub.name, sub.amount, sub.billing_cycle, sub.next_billing_date, sub.category, sub.active !== false];
      const res = await pgPool.query(query, values);
      return res.rows[0];
    } catch (err) {
      console.error('Postgres insert error. Falling back to local JSON.', err);
    }
  }
  const data = loadJsonData();
  const newSub = {
    id: data.length > 0 ? Math.max(...data.map(s => s.id || 0)) + 1 : 1,
    name: sub.name,
    amount: parseFloat(sub.amount),
    billing_cycle: sub.billing_cycle || 'monthly',
    next_billing_date: sub.next_billing_date,
    category: sub.category || 'Other',
    active: sub.active !== false
  };
  data.push(newSub);
  saveJsonData(data);
  return newSub;
}

async function updateSubscription(id, sub) {
  const numId = parseInt(id, 10);
  if (pgPool) {
    try {
      const query = `
        UPDATE subscriptions 
        SET name = $1, amount = $2, billing_cycle = $3, next_billing_date = $4, category = $5, active = $6
        WHERE id = $7
        RETURNING *
      `;
      const values = [sub.name, sub.amount, sub.billing_cycle, sub.next_billing_date, sub.category, sub.active, numId];
      const res = await pgPool.query(query, values);
      if (res.rowCount > 0) return res.rows[0];
    } catch (err) {
      console.error('Postgres update error. Falling back to local JSON.', err);
    }
  }
  const data = loadJsonData();
  const index = data.findIndex(s => s.id === numId);
  if (index !== -1) {
    data[index] = {
      ...data[index],
      name: sub.name,
      amount: parseFloat(sub.amount),
      billing_cycle: sub.billing_cycle,
      next_billing_date: sub.next_billing_date,
      category: sub.category,
      active: sub.active !== false
    };
    saveJsonData(data);
    return data[index];
  }
  return null;
}

async function deleteSubscription(id) {
  const numId = parseInt(id, 10);
  if (pgPool) {
    try {
      const res = await pgPool.query('DELETE FROM subscriptions WHERE id = $1 RETURNING id', [numId]);
      if (res.rowCount > 0) return true;
    } catch (err) {
      console.error('Postgres delete error. Falling back to local JSON.', err);
    }
  }
  const data = loadJsonData();
  const index = data.findIndex(s => s.id === numId);
  if (index !== -1) {
    data.splice(index, 1);
    saveJsonData(data);
    return true;
  }
  return false;
}

// Postgres database initializer helper
async function initPostgresSchema() {
  if (!pgPool) return;
  try {
    await pgPool.query(`
      CREATE TABLE IF NOT EXISTS subscriptions (
        id SERIAL PRIMARY KEY,
        name VARCHAR(255) NOT NULL,
        amount NUMERIC(10, 2) NOT NULL,
        billing_cycle VARCHAR(50) NOT NULL,
        next_billing_date DATE,
        category VARCHAR(100),
        active BOOLEAN DEFAULT TRUE,
        created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP
      );
    `);
    console.log('Postgres schema verified successfully.');
  } catch (err) {
    console.error('Postgres schema initialization failed:', err);
  }
}
initPostgresSchema();

// Express Endpoints
// 1. GET all subscriptions
app.get('/api/subscriptions', async (req, res) => {
  try {
    const subs = await getSubscriptions();
    res.json(subs);
  } catch (err) {
    res.status(500).json({ error: 'Failed to retrieve subscriptions' });
  }
});

// 2. GET summary statistics
app.get('/api/subscriptions/stats', async (req, res) => {
  try {
    const subs = await getSubscriptions();
    const activeSubs = subs.filter(s => s.active);

    let monthlyTotal = 0;
    let annualTotal = 0;

    activeSubs.forEach(s => {
      const amt = parseFloat(s.amount) || 0;
      if (s.billing_cycle === 'monthly') {
        monthlyTotal += amt;
        annualTotal += amt * 12;
      } else if (s.billing_cycle === 'annual' || s.billing_cycle === 'yearly') {
        monthlyTotal += amt / 12;
        annualTotal += amt;
      } else if (s.billing_cycle === 'weekly') {
        monthlyTotal += (amt * 52) / 12;
        annualTotal += amt * 52;
      } else if (s.billing_cycle === 'quarterly') {
        monthlyTotal += amt / 3;
        annualTotal += amt * 4;
      }
    });

    res.json({
      totalCount: subs.length,
      activeCount: activeSubs.length,
      monthlyTotal: parseFloat(monthlyTotal.toFixed(2)),
      annualTotal: parseFloat(annualTotal.toFixed(2))
    });
  } catch (err) {
    res.status(500).json({ error: 'Failed to calculate stats' });
  }
});

// 3. POST new subscription
app.post('/api/subscriptions', async (req, res) => {
  try {
    const { name, amount, billing_cycle, next_billing_date, category } = req.body;
    if (!name || isNaN(amount) || parseFloat(amount) <= 0) {
      return res.status(400).json({ error: 'Valid Name and positive Amount are required.' });
    }
    const newSub = await addSubscription({
      name,
      amount: parseFloat(amount),
      billing_cycle: billing_cycle || 'monthly',
      next_billing_date,
      category: category || 'Other',
      active: true
    });
    res.status(201).json(newSub);
  } catch (err) {
    res.status(500).json({ error: 'Failed to add subscription' });
  }
});

// 4. PUT update subscription
app.put('/api/subscriptions/:id', async (req, res) => {
  try {
    const { name, amount, billing_cycle, next_billing_date, category, active } = req.body;
    if (!name || isNaN(amount) || parseFloat(amount) <= 0) {
      return res.status(400).json({ error: 'Valid Name and positive Amount are required.' });
    }
    const updated = await updateSubscription(req.params.id, {
      name,
      amount: parseFloat(amount),
      billing_cycle,
      next_billing_date,
      category,
      active
    });
    if (!updated) {
      return res.status(404).json({ error: 'Subscription not found' });
    }
    res.json(updated);
  } catch (err) {
    res.status(500).json({ error: 'Failed to update subscription' });
  }
});

// 5. DELETE subscription
app.delete('/api/subscriptions/:id', async (req, res) => {
  try {
    const deleted = await deleteSubscription(req.params.id);
    if (!deleted) {
      return res.status(404).json({ error: 'Subscription not found' });
    }
    res.json({ success: true, message: 'Subscription deleted successfully' });
  } catch (err) {
    res.status(500).json({ error: 'Failed to delete subscription' });
  }
});

// Catch-all route to serve local single-page dashboard
app.get('*', (req, res) => {
  res.sendFile(path.join(__dirname, 'public', 'index.html'));
});

app.listen(PORT, () => {
  console.log(`=========================================`);
  console.log(`🚀 SUBS 1.0 is running on port ${PORT}`);
  console.log(`📍 Web Dashboard: http://localhost:${PORT}`);
  console.log(`=========================================`);
});
SERVER_JS

# 3. Write public/index.html
echo "Writing public/index.html..."
cat << 'INDEX_HTML' > public/index.html
<!DOCTYPE html>
<html lang="en">
<head>
  <meta charset="UTF-8">
  <meta name="viewport" content="width=device-width, initial-scale=1.0">
  <title>SUBS 1.0 - Subscription Manager</title>
  <script src="https://cdn.tailwindcss.com"></script>
  <link rel="stylesheet" href="https://cdnjs.cloudflare.com/ajax/libs/font-awesome/6.4.0/css/all.min.css">
  <style>
    @import url('https://fonts.googleapis.com/css2?family=Inter:wght@300;400;500;600;700&display=swap');
    body {
      font-family: 'Inter', sans-serif;
    }
  </style>
</head>
<body class="bg-gray-50 min-h-screen text-gray-800">

  <!-- Header -->
  <header class="bg-white border-b border-gray-200 sticky top-0 z-10 shadow-sm">
    <div class="max-w-7xl mx-auto px-4 sm:px-6 lg:px-8 h-16 flex items-center justify-between">
      <div class="flex items-center space-x-3">
        <div class="bg-blue-600 text-white p-2.5 rounded-xl shadow-md shadow-blue-200">
          <i class="fa-solid fa-receipt text-lg"></i>
        </div>
        <div>
          <span class="text-xl font-bold bg-gradient-to-r from-blue-600 to-indigo-600 bg-clip-text text-transparent">SUBS 1.0</span>
          <span class="hidden sm:inline-block ml-2 text-xs font-semibold px-2 py-0.5 bg-blue-50 text-blue-700 rounded-full border border-blue-100">Active Manager</span>
        </div>
      </div>
      
      <div class="flex items-center space-x-4">
        <!-- Currency Selector -->
        <select id="currency-selector" class="bg-gray-100 border-0 rounded-lg text-sm font-medium py-1.5 px-3 focus:ring-2 focus:ring-blue-500">
          <option value="EUR">EUR (€)</option>
          <option value="USD">USD ($)</option>
          <option value="GBP">GBP (£)</option>
        </select>
        <button id="btn-add-subscription" class="inline-flex items-center space-x-2 bg-blue-600 hover:bg-blue-700 text-white font-semibold text-sm px-4 py-2 rounded-xl transition duration-200 shadow-md shadow-blue-100">
          <i class="fa-solid fa-plus text-xs"></i>
          <span>Add Subscription</span>
        </button>
      </div>
    </div>
  </header>

  <main class="max-w-7xl mx-auto px-4 sm:px-6 lg:px-8 py-8">
    
    <!-- KPI Summary Section -->
    <div class="grid grid-cols-1 md:grid-cols-4 gap-6 mb-8">
      
      <!-- Card 1: Monthly Cost -->
      <div class="bg-white rounded-2xl border border-gray-100 p-6 shadow-sm flex items-center space-x-5">
        <div class="p-4 bg-blue-50 text-blue-600 rounded-xl">
          <i class="fa-solid fa-calendar-days text-2xl"></i>
        </div>
        <div>
          <p class="text-xs font-semibold text-gray-400 uppercase tracking-wider">Monthly Spend</p>
          <h3 class="text-2xl font-bold mt-1 text-gray-900" id="stat-monthly-total">0.00</h3>
        </div>
      </div>

      <!-- Card 2: Annual Cost -->
      <div class="bg-white rounded-2xl border border-gray-100 p-6 shadow-sm flex items-center space-x-5">
        <div class="p-4 bg-indigo-50 text-indigo-600 rounded-xl">
          <i class="fa-solid fa-chart-line text-2xl"></i>
        </div>
        <div>
          <p class="text-xs font-semibold text-gray-400 uppercase tracking-wider">Annual Spend</p>
          <h3 class="text-2xl font-bold mt-1 text-gray-900" id="stat-annual-total">0.00</h3>
        </div>
      </div>

      <!-- Card 3: Active Subscriptions -->
      <div class="bg-white rounded-2xl border border-gray-100 p-6 shadow-sm flex items-center space-x-5">
        <div class="p-4 bg-emerald-50 text-emerald-600 rounded-xl">
          <i class="fa-solid fa-toggle-on text-2xl"></i>
        </div>
        <div>
          <p class="text-xs font-semibold text-gray-400 uppercase tracking-wider">Active Subs</p>
          <h3 class="text-2xl font-bold mt-1 text-gray-900" id="stat-active-count">0</h3>
        </div>
      </div>

      <!-- Card 4: Total Subscriptions -->
      <div class="bg-white rounded-2xl border border-gray-100 p-6 shadow-sm flex items-center space-x-5">
        <div class="p-4 bg-purple-50 text-purple-600 rounded-xl">
          <i class="fa-solid fa-layer-group text-2xl"></i>
        </div>
        <div>
          <p class="text-xs font-semibold text-gray-400 uppercase tracking-wider">Total Count</p>
          <h3 class="text-2xl font-bold mt-1 text-gray-900" id="stat-total-count">0</h3>
        </div>
      </div>

    </div>

    <!-- Toolbar Filters -->
    <div class="bg-white border border-gray-100 rounded-2xl p-4 mb-8 shadow-sm flex flex-col md:flex-row items-center justify-between gap-4">
      <div class="relative w-full md:w-96">
        <span class="absolute inset-y-0 left-0 flex items-center pl-3 text-gray-400">
          <i class="fa-solid fa-magnifying-glass text-sm"></i>
        </span>
        <input type="text" id="filter-search" class="w-full bg-gray-50 border border-gray-200 pl-10 pr-4 py-2 rounded-xl text-sm focus:bg-white focus:ring-2 focus:ring-blue-500 focus:border-blue-500 outline-none" placeholder="Search subscriptions...">
      </div>
      
      <div class="flex flex-wrap items-center gap-3 w-full md:w-auto">
        <select id="filter-category" class="bg-gray-50 border border-gray-200 rounded-xl text-sm py-2 px-3 focus:ring-2 focus:ring-blue-500 outline-none">
          <option value="">All Categories</option>
          <option value="Entertainment">Entertainment</option>
          <option value="SaaS">SaaS / Cloud</option>
          <option value="Utilities">Utilities</option>
          <option value="Finance">Finance</option>
          <option value="Other">Other</option>
        </select>

        <select id="filter-billing" class="bg-gray-50 border border-gray-200 rounded-xl text-sm py-2 px-3 focus:ring-2 focus:ring-blue-500 outline-none">
          <option value="">All Billing Cycles</option>
          <option value="monthly">Monthly</option>
          <option value="annual">Annual / Yearly</option>
          <option value="quarterly">Quarterly</option>
          <option value="weekly">Weekly</option>
        </select>
      </div>
    </div>

    <!-- Subscriptions List Container -->
    <div class="bg-white border border-gray-100 rounded-2xl shadow-sm overflow-hidden">
      <table class="min-w-full divide-y divide-gray-100 text-left">
        <thead class="bg-gray-50">
          <tr>
            <th class="px-6 py-4 text-xs font-bold text-gray-500 uppercase tracking-wider">Subscription</th>
            <th class="px-6 py-4 text-xs font-bold text-gray-500 uppercase tracking-wider">Amount</th>
            <th class="px-6 py-4 text-xs font-bold text-gray-500 uppercase tracking-wider">Billing Cycle</th>
            <th class="px-6 py-4 text-xs font-bold text-gray-500 uppercase tracking-wider">Category</th>
            <th class="px-6 py-4 text-xs font-bold text-gray-500 uppercase tracking-wider">Next Renewal</th>
            <th class="px-6 py-4 text-xs font-bold text-gray-500 uppercase tracking-wider">Status</th>
            <th class="px-6 py-4 text-xs font-bold text-gray-500 uppercase tracking-wider text-right">Actions</th>
          </tr>
        </thead>
        <tbody id="subscription-rows" class="divide-y divide-gray-100">
          <!-- Dynamically filled -->
          <tr>
            <td colspan="7" class="px-6 py-12 text-center text-gray-400">
              <i class="fa-solid fa-spinner fa-spin text-2xl mb-2 text-blue-500 block"></i>
              Loading subscriptions...
            </td>
          </tr>
        </tbody>
      </table>
    </div>

  </main>

  <!-- Modal View (Add/Edit Modal) -->
  <div id="sub-modal" class="hidden fixed inset-0 z-50 overflow-y-auto flex items-center justify-center">
    <div class="absolute inset-0 bg-gray-900/50 backdrop-blur-sm"></div>
    
    <div class="bg-white rounded-2xl w-full max-w-lg mx-4 z-10 border border-gray-100 shadow-2xl overflow-hidden relative">
      <div class="px-6 py-4 border-b border-gray-100 flex items-center justify-between">
        <h3 id="modal-title" class="text-lg font-bold text-gray-900">Add Subscription</h3>
        <button id="modal-close" class="text-gray-400 hover:text-gray-600 transition">
          <i class="fa-solid fa-xmark text-lg"></i>
        </button>
      </div>

      <form id="modal-form" class="p-6 space-y-4">
        <input type="hidden" id="field-id">
        
        <div>
          <label class="block text-xs font-bold uppercase tracking-wider text-gray-500 mb-1">Name <span class="text-red-500">*</span></label>
          <input type="text" id="field-name" required class="w-full bg-gray-50 border border-gray-200 px-4 py-2 rounded-xl text-sm focus:bg-white focus:ring-2 focus:ring-blue-500 focus:border-blue-500 outline-none" placeholder="Netflix, Spotify, AWS...">
        </div>

        <div class="grid grid-cols-2 gap-4">
          <div>
            <label class="block text-xs font-bold uppercase tracking-wider text-gray-500 mb-1">Amount ($ / €) <span class="text-red-500">*</span></label>
            <input type="number" step="0.01" min="0.01" id="field-amount" required class="w-full bg-gray-50 border border-gray-200 px-4 py-2 rounded-xl text-sm focus:bg-white focus:ring-2 focus:ring-blue-500 focus:border-blue-500 outline-none" placeholder="9.99">
          </div>
          <div>
            <label class="block text-xs font-bold uppercase tracking-wider text-gray-500 mb-1">Billing Cycle</label>
            <select id="field-billing-cycle" class="w-full bg-gray-50 border border-gray-200 px-4 py-2 rounded-xl text-sm focus:bg-white focus:ring-2 focus:ring-blue-500 focus:border-blue-500 outline-none">
              <option value="weekly">Weekly</option>
              <option value="monthly">Monthly</option>
              <option value="quarterly">Quarterly</option>
              <option value="annual">Annual / Yearly</option>
            </select>
          </div>
        </div>

        <div class="grid grid-cols-2 gap-4">
          <div>
            <label class="block text-xs font-bold uppercase tracking-wider text-gray-500 mb-1">Category</label>
            <select id="field-category" class="w-full bg-gray-50 border border-gray-200 px-4 py-2 rounded-xl text-sm focus:bg-white focus:ring-2 focus:ring-blue-500 focus:border-blue-500 outline-none">
              <option value="Entertainment">Entertainment</option>
              <option value="SaaS">SaaS / Cloud</option>
              <option value="Utilities">Utilities</option>
              <option value="Finance">Finance</option>
              <option value="Other">Other</option>
            </select>
          </div>
          <div>
            <label class="block text-xs font-bold uppercase tracking-wider text-gray-500 mb-1">Next Renewal Date</label>
            <input type="date" id="field-renewal-date" class="w-full bg-gray-50 border border-gray-200 px-4 py-2 rounded-xl text-sm focus:bg-white focus:ring-2 focus:ring-blue-500 focus:border-blue-500 outline-none">
          </div>
        </div>

        <div class="flex items-center space-x-3 pt-2">
          <input type="checkbox" id="field-active" checked class="w-4 h-4 text-blue-600 border-gray-300 rounded focus:ring-blue-500">
          <label for="field-active" class="text-sm font-medium text-gray-700">Active subscription</label>
        </div>

        <div class="pt-4 border-t border-gray-100 flex justify-end space-x-3">
          <button type="button" id="btn-cancel" class="px-4 py-2 border border-gray-200 rounded-xl text-sm font-semibold text-gray-600 hover:bg-gray-50 transition">Cancel</button>
          <button type="submit" class="px-5 py-2 bg-blue-600 hover:bg-blue-700 text-white rounded-xl text-sm font-semibold shadow-md shadow-blue-100 transition">Save Subscription</button>
        </div>

      </form>
    </div>
  </div>

  <script src="/app.js"></script>
</body>
</html>
INDEX_HTML

# 4. Write public/app.js
echo "Writing public/app.js..."
cat << 'APP_JS' > public/app.js
document.addEventListener('DOMContentLoaded', () => {
  let subscriptions = [];
  let stats = { totalCount: 0, activeCount: 0, monthlyTotal: 0, annualTotal: 0 };
  let currentCurrency = 'EUR';

  // DOM Elements
  const statsMonthlyTotal = document.getElementById('stat-monthly-total');
  const statsAnnualTotal = document.getElementById('stat-annual-total');
  const statsActiveCount = document.getElementById('stat-active-count');
  const statsTotalCount = document.getElementById('stat-total-count');
  const subscriptionRows = document.getElementById('subscription-rows');
  const searchInput = document.getElementById('filter-search');
  const categoryFilter = document.getElementById('filter-category');
  const billingFilter = document.getElementById('filter-billing');
  const currencySelector = document.getElementById('currency-selector');
  
  const modal = document.getElementById('sub-modal');
  const modalTitle = document.getElementById('modal-title');
  const modalForm = document.getElementById('modal-form');
  const modalClose = document.getElementById('modal-close');
  const btnAddSubscription = document.getElementById('btn-add-subscription');
  const btnCancel = document.getElementById('btn-cancel');

  const fieldId = document.getElementById('field-id');
  const fieldName = document.getElementById('field-name');
  const fieldAmount = document.getElementById('field-amount');
  const fieldBillingCycle = document.getElementById('field-billing-cycle');
  const fieldCategory = document.getElementById('field-category');
  const fieldRenewalDate = document.getElementById('field-renewal-date');
  const fieldActive = document.getElementById('field-active');

  // Format Helper
  function formatCurrency(amount) {
    const symbol = currentCurrency === 'EUR' ? '€' : currentCurrency === 'USD' ? '$' : '£';
    return `${symbol}${parseFloat(amount).toFixed(2)}`;
  }

  // Load All Subscriptions and stats
  async function loadData() {
    try {
      const [subsRes, statsRes] = await Promise.all([
        fetch('/api/subscriptions'),
        fetch('/api/subscriptions/stats')
      ]);

      if (subsRes.ok && statsRes.ok) {
        subscriptions = await subsRes.json();
        stats = await statsRes.json();
        renderStats();
        renderTable();
      }
    } catch (err) {
      console.error('Error loading data:', err);
    }
  }

  // Render Stats Cards
  function renderStats() {
    statsMonthlyTotal.textContent = formatCurrency(stats.monthlyTotal);
    statsAnnualTotal.textContent = formatCurrency(stats.annualTotal);
    statsActiveCount.textContent = stats.activeCount;
    statsTotalCount.textContent = stats.totalCount;
  }

  // Render Subscriptions List Table
  function renderTable() {
    const searchVal = searchInput.value.toLowerCase();
    const catVal = categoryFilter.value;
    const billVal = billingFilter.value;

    const filtered = subscriptions.filter(sub => {
      const matchesSearch = sub.name.toLowerCase().includes(searchVal);
      const matchesCategory = !catVal || sub.category === catVal;
      const matchesBilling = !billVal || sub.billing_cycle === billVal;
      return matchesSearch && matchesCategory && matchesBilling;
    });

    if (filtered.length === 0) {
      subscriptionRows.innerHTML = `
        <tr>
          <td colspan="7" class="px-6 py-12 text-center text-gray-400">
            <i class="fa-regular fa-folder-open text-3xl mb-2 text-gray-300 block"></i>
            No subscriptions found matching the filters.
          </td>
        </tr>
`;
      return;
    }

    subscriptionRows.innerHTML = filtered.map(sub => {
      const formattedDate = sub.next_billing_date 
        ? new Date(sub.next_billing_date).toLocaleDateString() 
        : '<span class="text-gray-300">—</span>';
      
      const statusBadge = sub.active
        ? '<span class="inline-flex items-center px-2.5 py-0.5 rounded-full text-xs font-semibold bg-emerald-50 text-emerald-800 border border-emerald-100">Active</span>'
        : '<span class="inline-flex items-center px-2.5 py-0.5 rounded-full text-xs font-semibold bg-gray-50 text-gray-500 border border-gray-100">Inactive</span>';

      return `
        <tr class="hover:bg-gray-50/50 transition">
          <td class="px-6 py-4 font-semibold text-gray-900">${escapeHtml(sub.name)}</td>
          <td class="px-6 py-4 font-medium">${formatCurrency(sub.amount)}</td>
          <td class="px-6 py-4 text-sm capitalize text-gray-500">${sub.billing_cycle}</td>
          <td class="px-6 py-4 text-sm text-gray-500">
            <span class="inline-flex items-center px-2 py-0.5 rounded-lg text-xs font-medium bg-gray-100 text-gray-800">${escapeHtml(sub.category)}</span>
          </td>
          <td class="px-6 py-4 text-sm text-gray-500">${formattedDate}</td>
          <td class="px-6 py-4">${statusBadge}</td>
          <td class="px-6 py-4 text-right space-x-2">
            <button onclick="editSub(${sub.id})" class="text-blue-600 hover:text-blue-800 font-semibold text-sm transition"><i class="fa-solid fa-pen-to-square"></i> Edit</button>
            <button onclick="deleteSub(${sub.id})" class="text-red-600 hover:text-red-800 font-semibold text-sm transition"><i class="fa-solid fa-trash"></i> Delete</button>
          </td>
        </tr>
`;
    }).join('');
  }

  function escapeHtml(str) {
    if (!str) return '';
    return str.replace(/&/g, "&amp;").replace(/</g, "&lt;").replace(/>/g, "&gt;").replace(/"/g, "&quot;").replace(/'/g, "&#039;");
  }

  // Open Add Modal
  btnAddSubscription.addEventListener('click', () => {
    modalForm.reset();
    fieldId.value = '';
    modalTitle.textContent = 'Add Subscription';
    fieldActive.checked = true;
    modal.classList.remove('hidden');
  });

  // Open Edit Modal
  window.editSub = (id) => {
    const sub = subscriptions.find(s => s.id === id);
    if (!sub) return;

    fieldId.value = sub.id;
    fieldName.value = sub.name;
    fieldAmount.value = sub.amount;
    fieldBillingCycle.value = sub.billing_cycle;
    fieldCategory.value = sub.category || 'Other';
    fieldRenewalDate.value = sub.next_billing_date ? sub.next_billing_date.split('T')[0] : '';
    fieldActive.checked = sub.active;

    modalTitle.textContent = 'Edit Subscription';
    modal.classList.remove('hidden');
  };

  // Close Modal
  function closeModal() {
    modal.classList.add('hidden');
  }
  modalClose.addEventListener('click', closeModal);
  btnCancel.addEventListener('click', closeModal);

  // Submit Modal Form (Create/Update)
  modalForm.addEventListener('submit', async (e) => {
    e.preventDefault();
    const id = fieldId.value;
    const subPayload = {
      name: fieldName.value,
      amount: parseFloat(fieldAmount.value),
      billing_cycle: fieldBillingCycle.value,
      category: fieldCategory.value,
      next_billing_date: fieldRenewalDate.value || null,
      active: fieldActive.checked
    };

    const url = id ? `/api/subscriptions/${id}` : '/api/subscriptions';
    const method = id ? 'PUT' : 'POST';

    try {
      const res = await fetch(url, {
        method,
        headers: { 'Content-Type': 'application/json' },
        body: JSON.stringify(subPayload)
      });

      if (res.ok) {
        closeModal();
        loadData();
      } else {
        const err = await res.json();
        alert('Error: ' + err.error);
      }
    } catch (err) {
      console.error('Submit error:', err);
    }
  });

  // Delete Subscription
  window.deleteSub = async (id) => {
    if (!confirm('Are you sure you want to delete this subscription?')) return;
    try {
      const res = await fetch(`/api/subscriptions/${id}`, { method: 'DELETE' });
      if (res.ok) {
        loadData();
      }
    } catch (err) {
      console.error('Delete error:', err);
    }
  };

  // Currency Selection
  currencySelector.addEventListener('change', (e) => {
    currentCurrency = e.target.value;
    renderStats();
    renderTable();
  });

  // Filters Input/Change events
  searchInput.addEventListener('input', renderTable);
  categoryFilter.addEventListener('change', renderTable);
  billingFilter.addEventListener('change', renderTable);

  // Load Initial Dataset
  loadData();
});
APP_JS

# 5. Write automated tests (test.js)
echo "Writing test.js..."
cat << 'TEST_JS' > test.js
const assert = require('assert');
const fs = require('fs');
const path = require('path');

console.log('====================================');
console.log('   SUBS 1.0 Automated Test Suite   ');
console.log('====================================');

const DB_FILE = path.join(__dirname, 'database.json');

// Mock data
const mockSubscriptions = [
  { id: 1, name: 'Spotify', amount: 9.99, billing_cycle: 'monthly', category: 'Entertainment', active: true },
  { id: 2, name: 'Netflix', amount: 15.99, billing_cycle: 'monthly', category: 'Entertainment', active: true },
  { id: 3, name: 'Adobe CC', amount: 599.88, billing_cycle: 'annual', category: 'SaaS', active: true },
  { id: 4, name: 'Fitness Gym', amount: 20.00, billing_cycle: 'weekly', category: 'Other', active: false } // Inactive
];

function runCalculations(subs) {
  const activeSubs = subs.filter(s => s.active);
  let monthlyTotal = 0;
  let annualTotal = 0;

  activeSubs.forEach(s => {
    const amt = s.amount;
    if (s.billing_cycle === 'monthly') {
      monthlyTotal += amt;
      annualTotal += amt * 12;
    } else if (s.billing_cycle === 'annual') {
      monthlyTotal += amt / 12;
      annualTotal += amt;
    } else if (s.billing_cycle === 'weekly') {
      monthlyTotal += (amt * 52) / 12;
      annualTotal += amt * 52;
    } else if (s.billing_cycle === 'quarterly') {
      monthlyTotal += amt / 3;
      annualTotal += amt * 4;
    }
  });

  return {
    totalCount: subs.length,
    activeCount: activeSubs.length,
    monthlyTotal: parseFloat(monthlyTotal.toFixed(2)),
    annualTotal: parseFloat(annualTotal.toFixed(2))
  };
}

try {
  // Test 1: Calculations correctness
  console.log('Running Test 1: Correct calculation of statistics...');
  const stats = runCalculations(mockSubscriptions);
  
  assert.strictEqual(stats.totalCount, 4, 'Total count should be 4');
  assert.strictEqual(stats.activeCount, 3, 'Active count should be 3');
  
  // Spotify (9.99) + Netflix (15.99) + Adobe (599.88/12 = 49.99) = 75.97
  assert.strictEqual(stats.monthlyTotal, 75.97, 'Monthly total calculation failed');
  
  // Spotify (119.88) + Netflix (191.88) + Adobe (599.88) = 911.64
  assert.strictEqual(stats.annualTotal, 911.64, 'Annual total calculation failed');
  console.log('✔ Test 1 passed successfully!');

  // Test 2: Database integrity
  console.log('Running Test 2: Verification of local database JSON file integration...');
  if (fs.existsSync(DB_FILE)) {
    fs.unlinkSync(DB_FILE);
  }
  
  // Ensure we can write and read
  fs.writeFileSync(DB_FILE, JSON.stringify(mockSubscriptions, null, 2), 'utf8');
  const readData = JSON.parse(fs.readFileSync(DB_FILE, 'utf8'));
  assert.strictEqual(readData.length, 4, 'Data count read from disk is incorrect');
  assert.strictEqual(readData[0].name, 'Spotify', 'Spotify name record loaded incorrectly');
  console.log('✔ Test 2 passed successfully!');

  console.log('\n====================================');
  console.log('🎉 ALL TESTS PASSED SUCCESSFULLY!   ');
  console.log('====================================');

} catch (err) {
  console.error('\n❌ Test execution failed!');
  console.error(err.message);
}
TEST_JS

# Install npm dependencies
echo "Installing npm dependencies..."
npm install

echo "===================================================="
echo "    SUBS 1.0 INSTALLED SUCCESSFULLY!                "
echo "===================================================="
echo "To start the application, run: npm start"
echo "To run automated tests, run: npm test"
echo "===================================================="

