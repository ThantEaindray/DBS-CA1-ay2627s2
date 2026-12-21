const reviewModel = require("../models/reviewModel");

// Turn a database error into a response for the page.
// P0001 = an error we raised ourselves with RAISE EXCEPTION, so its message is safe to show.
// 22P02 = the value could not be turned into a number (e.g. "abc" as an ID).
const handleError = (res, err) => {
  if (err.code === "P0001") {
    return res.status(400).json({ success: false, message: err.message });
  }
  if (err.code === "22P02") {
    return res.status(400).json({ success: false, message: "Please enter valid numbers." });
  }
  console.error(err);
  res.status(500).json({ success: false, message: "Server error." });
};

const createReview = async (req, res) => {
  const memberId = req.user.id; // from the login token, not from the page
  const { productId, rating, reviewText } = req.body;
  try {
    await reviewModel.createReview(memberId, productId || null, rating || null, reviewText || null);
    res.status(201).json({ success: true, message: "Review created successfully." });
  } catch (err) {
    handleError(res, err);
  }
};

const getReviews = async (req, res) => {
  const memberId = req.user.id;
  try {
    const reviews = await reviewModel.getReviews(memberId);
    res.json({ success: true, reviews });
  } catch (err) {
    handleError(res, err);
  }
};

const updateReview = async (req, res) => {
  const memberId = req.user.id;
  const { reviewId, rating, reviewText } = req.body;
  try {
    await reviewModel.updateReview(reviewId || null, memberId, rating || null, reviewText || null);
    res.json({ success: true, message: "Review updated successfully." });
  } catch (err) {
    handleError(res, err);
  }
};

const deleteReview = async (req, res) => {
  const memberId = req.user.id;
  const { reviewId } = req.body;
  try {
    await reviewModel.deleteReview(reviewId || null, memberId);
    res.json({ success: true, message: "Review deleted successfully." });
  } catch (err) {
    handleError(res, err);
  }
};

module.exports = { createReview, getReviews, updateReview, deleteReview };