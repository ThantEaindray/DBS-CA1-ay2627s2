const commentModel = require("../models/commentModel");

// Same idea as reviewController:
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

const createComment = async (req, res) => {
  const memberId = req.user.id; // from the login token, not from the page
  const { reviewId, commentText, parentCommentId } = req.body;
  try {
    // parentCommentId is empty for a top-level comment, so send NULL
    await commentModel.createComment(reviewId || null, memberId, commentText || null, parentCommentId || null);
    res.status(201).json({ success: true, message: "Comment posted successfully." });
  } catch (err) {
    handleError(res, err);
  }
};

const getComments = async (req, res) => {
  const { reviewId } = req.params;
  try {
    const comments = await commentModel.getComments(reviewId);
    res.json({ success: true, comments });
  } catch (err) {
    handleError(res, err);
  }
};

const deleteComment = async (req, res) => {
  const memberId = req.user.id;
  const { commentId } = req.body;
  try {
    await commentModel.deleteComment(commentId || null, memberId);
    res.json({ success: true, message: "Comment deleted successfully." });
  } catch (err) {
    handleError(res, err);
  }
};

module.exports = { createComment, getComments, deleteComment };