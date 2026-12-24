const { query } = require("../config/database");

// Calls our database function. All filtering, grouping and sorting happen inside it.
const getSaleOrderSummary = async (f) => {
  const result = await query(
    "SELECT * FROM get_sale_order_summary($1, $2, $3, $4, $5, $6, $7, $8)",
    [f.startDate, f.endDate, f.productType, f.gender, f.status, f.minAge, f.maxAge, f.sortBy]
  );
  return result.rows;
};

module.exports = { getSaleOrderSummary };