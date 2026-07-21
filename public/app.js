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

  // Debounce helper function to delay execution of heavy functions (like DOM rendering)
  function debounce(func, wait) {
    let timeout;
    return function(...args) {
      const context = this;
      clearTimeout(timeout);
      timeout = setTimeout(() => func.apply(context, args), wait);
    };
  }

  // Filters Input/Change events
  // PERFORMANCE OPTIMIZATION (Bolt): Debounce search input to avoid expensive, rapid DOM re-renders on every keystroke
  searchInput.addEventListener('input', debounce(renderTable, 150));
  categoryFilter.addEventListener('change', renderTable);
  billingFilter.addEventListener('change', renderTable);

  // Load Initial Dataset
  loadData();
});
