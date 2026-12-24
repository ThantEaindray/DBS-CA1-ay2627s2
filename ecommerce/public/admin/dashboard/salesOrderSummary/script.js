// Basic instructions are provided to guide students.
// Students are required to implement any additional code deem necessary
// for their app to work.
document.addEventListener("DOMContentLoaded", () => {
  const token = localStorage.getItem("token");
  const role = localStorage.getItem("role");

  // Redirect non-admins away
  if (!token || parseInt(role) !== 1) {
    window.location.href = "/auth/login";
    return;
  }

  const username = localStorage.getItem("username") || "Admin";
  document.getElementById("navUsername").textContent = username;

  // Set default date range: last 6 months to today
  const today = new Date();
  const sixMonthsAgo = new Date();
  sixMonthsAgo.setMonth(today.getMonth() - 6);

  document.getElementById("endDate").value = formatDate(today);
  document.getElementById("startDate").value = formatDate(sixMonthsAgo);
});

function formatDate(date) {
  return date.toISOString().split("T")[0];
}

// =============================================================
// Load the sales order summary
// 1. Read the filter values from the form
// 2. Send a GET request to the API endpoint with the filters
// 3. Display the results in the table
// 4. Update the stat cards with the summary data
// No checks here on purpose: get_sale_order_summary validates the filters
// (e.g. start date after end date) and its error message is shown.
// =============================================================
async function loadSummary() {
  const token = localStorage.getItem("token");
  const msgEl = document.getElementById("message");
  msgEl.className = "message hidden";

  // 1. Only add a filter to the URL if it has a value
  const params = new URLSearchParams();
  const filters = {
    startDate: document.getElementById("startDate").value,
    endDate: document.getElementById("endDate").value,
    productType: document.getElementById("productCategory").value,
    sortBy: document.getElementById("sortBy").value,
    gender: document.getElementById("genderFilter").value,
    status: document.getElementById("statusFilter").value,
    minAge: document.getElementById("minAge").value,
    maxAge: document.getElementById("maxAge").value,
  };
  for (const [key, value] of Object.entries(filters)) {
    if (value) params.append(key, value);
  }

  document.getElementById("resultCount").textContent = "Loading...";

  // 2. Call the API
  try {
    const res = await fetch(`/api/admin/dashboard/salesOrderSummary?${params.toString()}`, {
      headers: { Authorization: `Bearer ${token}` },
    });
    const data = await res.json();

    if (data.success) {
      renderTable(data.data);      // 3.
      updateStatCards(data.data);  // 4.
    } else {
      showMessage(msgEl, data.message, "error"); // message from the database
      clearTable();
    }
  } catch (err) {
    showMessage(msgEl, "Cannot connect to the server.", "error");
    clearTable();
  }
}

// =============================================================
// Render the table
// =============================================================
function renderTable(rows) {
  const tbody = document.getElementById("summaryTableBody");
  const countEl = document.getElementById("resultCount");

  countEl.textContent = `${rows.length} record${rows.length !== 1 ? "s" : ""} found`;

  if (rows.length === 0) {
    tbody.innerHTML = `
      <tr>
        <td colspan="13" class="table-placeholder">
          <div class="placeholder-content">
            <div class="placeholder-icon">🔍</div>
            <p>No records match your filter criteria.</p>
          </div>
        </td>
      </tr>`;
    return;
  }

  const statusClass = {
    COMPLETED: "status-completed",
    PACKING: "status-packing",
    CANCELLED: "status-cancelled",
  };

  tbody.innerHTML = rows.map((row) => {
    const orderDate = new Date(row.orderDatetime).toLocaleDateString("en-SG", {
      day: "2-digit", month: "short", year: "numeric",
    });
    return `
      <tr>
        <td><strong>#${row.orderId}</strong></td>
        <td>${orderDate}</td>
        <td>${row.customerName}</td>
        <td>${row.gender === "M" ? "Male" : "Female"}</td>
        <td>${row.age}</td>
        <td>${row.productName}</td>
        <td><span class="status-badge" style="background:#e8f4fd;color:#1b6ca8;">${row.productType}</span></td>
        <td>${row.quantity}</td>
        <td>${money(row.unitPrice)}</td>
        <td><strong>${money(row.totalAmount)}</strong></td>
        <td><span class="status-badge ${statusClass[row.status] || ""}">${row.status}</span></td>
        <td>${row.customerTotalOrders}</td>
        <td>${money(row.customerTotalSpent)}</td>
      </tr>`;
  }).join("");
}

function money(value) {
  return `S$${parseFloat(value).toFixed(2)}`;
}

// =============================================================
// Update the stat cards (totals for the rows currently shown)
// Revenue and average only count COMPLETED orders, the same rule
// get_sale_order_summary uses for customer_total_spent.
// =============================================================
function updateStatCards(rows) {
  const completed = rows.filter((r) => r.status === "COMPLETED");

  const totalOrders = new Set(rows.map((r) => r.orderId)).size;
  const totalCustomers = new Set(rows.map((r) => r.customerName)).size;
  const totalRevenue = completed.reduce((sum, r) => sum + parseFloat(r.totalAmount), 0);
  const completedOrders = new Set(completed.map((r) => r.orderId)).size;
  const avgOrder = completedOrders > 0 ? totalRevenue / completedOrders : 0;

  document.getElementById("statTotalOrders").textContent = totalOrders;
  document.getElementById("statTotalRevenue").textContent = money(totalRevenue);
  document.getElementById("statTotalCustomers").textContent = totalCustomers;
  document.getElementById("statAvgOrder").textContent = money(avgOrder);
}

function clearTable() {
  const tbody = document.getElementById("summaryTableBody");
  const countEl = document.getElementById("resultCount");
  countEl.textContent = "No data loaded";
  tbody.innerHTML = `
    <tr>
      <td colspan="13" class="table-placeholder">
        <div class="placeholder-content">
          <div class="placeholder-icon">📊</div>
          <p>Use the filters above and click <strong>Search</strong> to load data.</p>
        </div>
      </td>
    </tr>`;

  // Reset stat cards
  ["statTotalOrders", "statTotalRevenue", "statTotalCustomers", "statAvgOrder"]
    .forEach((id) => {
      document.getElementById(id).textContent = "–";
    });
}

function resetFilters() {
  const today = new Date();
  const sixMonthsAgo = new Date();
  sixMonthsAgo.setMonth(today.getMonth() - 6);

  document.getElementById("startDate").value = formatDate(sixMonthsAgo);
  document.getElementById("endDate").value = formatDate(today);
  document.getElementById("productCategory").value = "";
  document.getElementById("sortBy").value = "order_date";
  document.getElementById("genderFilter").value = "";
  document.getElementById("statusFilter").value = "";
  document.getElementById("minAge").value = "";
  document.getElementById("maxAge").value = "";

  clearTable();
  document.getElementById("message").className = "message hidden";
}

// =============================================================
// Export the table as CSV
// 1. Read the table rows from the HTML table
// 2. Convert the rows to CSV format
// 3. Trigger a file download
// =============================================================
function exportCSV() {
  const rows = document.querySelectorAll("#summaryTable tr");
  const hasData = document.querySelector("#summaryTableBody td:not(.table-placeholder)");
  if (!hasData) {
    showMessage(document.getElementById("message"), "No data to export. Please search first.", "error");
    return;
  }

  // 1 + 2. Each cell becomes "value", with any " inside doubled (the CSV rule)
  const csv = Array.from(rows).map((tr) =>
    Array.from(tr.querySelectorAll("th, td"))
      .map((cell) => `"${cell.textContent.trim().replace(/"/g, '""')}"`)
      .join(",")
  ).join("\n");

  // 3. Make a file in the browser and click a hidden download link
  const blob = new Blob([csv], { type: "text/csv;charset=utf-8;" });
  const link = document.createElement("a");
  link.href = URL.createObjectURL(blob);
  link.download = `sales_order_summary_${formatDate(new Date())}.csv`;
  link.click();
  setTimeout(() => URL.revokeObjectURL(link.href), 1000); // free the memory after the download starts
}

function showMessage(el, msg, type) {
  el.textContent = msg;
  el.className = `message ${type}`;
}

function logout() {
  localStorage.clear();
  window.location.href = "/auth/login";
}