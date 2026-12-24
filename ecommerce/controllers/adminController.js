const adminModel = require("../models/adminModel");

// P0001 = an error we raised ourselves with RAISE EXCEPTION, so its message is safe to show.
// 22P02 = not a number (e.g. "abc" as an age); 22007/22008 = not a valid date.
const handleError = (res, err) => {
  if (err.code === "P0001") {
    return res.status(400).json({ success: false, message: err.message });
  }
  if (err.code === "22P02") {
    return res.status(400).json({ success: false, message: "Please enter valid numbers." });
  }
  if (err.code === "22007" || err.code === "22008") {
    return res.status(400).json({ success: false, message: "Please enter a valid date." });
  }
  console.error(err);
  res.status(500).json({ success: false, message: "Server error." });
};

const getSaleOrderSummary = async (req, res) => {
  // Filters come from the URL, e.g. ?startDate=2025-01-01&gender=F
  // An empty filter is sent as NULL, which tells the function "don't filter on this".
  const q = req.query;
  const filters = {
    startDate: q.startDate || null,
    endDate: q.endDate || null,
    productType: q.productType || null,
    gender: q.gender || null,
    status: q.status || null,
    minAge: q.minAge || null,
    maxAge: q.maxAge || null,
    sortBy: q.sortBy || "order_date",
  };
  try {
    const data = await adminModel.getSaleOrderSummary(filters);
    res.json({ success: true, data });
  } catch (err) {
    handleError(res, err);
  }
};

module.exports = { getSaleOrderSummary };