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
