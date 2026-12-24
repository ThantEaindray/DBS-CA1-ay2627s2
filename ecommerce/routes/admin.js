const express = require("express");
const router = express.Router();
const adminController = require("../controllers/adminController");
const { verifyToken, verifyAdmin } = require("../middleware/auth");

// verifyToken: must be logged in. verifyAdmin: must be an admin (role 1).
router.get("/dashboard/salesOrderSummary", verifyToken, verifyAdmin, adminController.getSaleOrderSummary);

module.exports = router;