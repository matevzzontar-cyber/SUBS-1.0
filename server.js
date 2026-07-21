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
    console.error('Failed to configure Postgres database pool.', err);
  }
}

// Ensure local JSON DB exists if used
function ensureJsonDb() {
  if (!fs.existsSync(JSON_DB_FILE)) {
    fs.writeFileSync(JSON_DB_FILE, JSON.stringify([], null, 2), 'utf8');
  }
}

// PERFORMANCE OPTIMIZATION (Bolt): In-memory caching for JSON DB reads and PostgreSQL queries
// to eliminate redundant synchronous disk I/O and costly database roundtrips.
let cachedJsonData = null;
let cachedPgSubscriptions = null;

// Load local database helper with cache lookup
function loadJsonData() {
  ensureJsonDb();
  if (cachedJsonData === null) {
    const raw = fs.readFileSync(JSON_DB_FILE, 'utf8');
    cachedJsonData = JSON.parse(raw);
  }
  return cachedJsonData;
}

// Save local database helper and update the in-memory cache
function saveJsonData(data) {
  cachedJsonData = data;
  fs.writeFileSync(JSON_DB_FILE, JSON.stringify(data, null, 2), 'utf8');
}

// Database query wrappers (Throwing errors instead of silently creating a split-brain drift)
// PERFORMANCE OPTIMIZATION (Bolt): Leverage in-memory caches to instantly return subscription lists.
async function getSubscriptions() {
  if (pgPool) {
    if (cachedPgSubscriptions === null) {
      const res = await pgPool.query('SELECT * FROM subscriptions ORDER BY id DESC');
      cachedPgSubscriptions = res.rows;
    }
    return cachedPgSubscriptions;
  }
  return loadJsonData();
}

async function addSubscription(sub) {
  if (pgPool) {
    const query = `
      INSERT INTO subscriptions (name, amount, billing_cycle, next_billing_date, category, active)
      VALUES ($1, $2, $3, $4, $5, $6)
      RETURNING *
    `;
    const values = [sub.name, sub.amount, sub.billing_cycle, sub.next_billing_date, sub.category, sub.active !== false];
    const res = await pgPool.query(query, values);
    // Invalidate Postgres cache on writes to maintain strict consistency
    cachedPgSubscriptions = null;
    return res.rows[0];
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
    const query = `
      UPDATE subscriptions 
      SET name = $1, amount = $2, billing_cycle = $3, next_billing_date = $4, category = $5, active = $6
      WHERE id = $7
      RETURNING *
    `;
    const values = [sub.name, sub.amount, sub.billing_cycle, sub.next_billing_date, sub.category, sub.active, numId];
    const res = await pgPool.query(query, values);
    if (res.rowCount > 0) {
      // Invalidate Postgres cache on writes to maintain strict consistency
      cachedPgSubscriptions = null;
      return res.rows[0];
    }
    return null;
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
    const res = await pgPool.query('DELETE FROM subscriptions WHERE id = $1 RETURNING id', [numId]);
    if (res.rowCount > 0) {
      // Invalidate Postgres cache on writes to maintain strict consistency
      cachedPgSubscriptions = null;
      return true;
    }
    return false;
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
app.get('/api/subscriptions', async (req, res) => {
  try {
    const subs = await getSubscriptions();
    res.json(subs);
  } catch (err) {
    console.error('Failed to retrieve subscriptions:', err);
    res.status(500).json({ error: 'Failed to retrieve subscriptions' });
  }
});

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
    console.error('Failed to calculate stats:', err);
    res.status(500).json({ error: 'Failed to calculate stats' });
  }
});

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
    console.error('Failed to add subscription:', err);
    res.status(500).json({ error: 'Failed to add subscription' });
  }
});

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
    console.error('Failed to update subscription:', err);
    res.status(500).json({ error: 'Failed to update subscription' });
  }
});

app.delete('/api/subscriptions/:id', async (req, res) => {
  try {
    const deleted = await deleteSubscription(req.params.id);
    if (!deleted) {
      return res.status(404).json({ error: 'Subscription not found' });
    }
    res.json({ success: true, message: 'Subscription deleted successfully' });
  } catch (err) {
    console.error('Failed to delete subscription:', err);
    res.status(500).json({ error: 'Failed to delete subscription' });
  }
});

app.get('*', (req, res) => {
  res.sendFile(path.join(__dirname, 'public', 'index.html'));
});

app.listen(PORT, () => {
  console.log(`=========================================`);
  console.log(`🚀 SUBS 1.0 is running on port ${PORT}`);
  console.log(`📍 Web Dashboard: http://localhost:${PORT}`);
  console.log(`=========================================`);
});
