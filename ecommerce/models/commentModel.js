const { query } = require("../config/database");

// Each function calls one of our stored procedures / functions.
// All validation (who can comment, replies, who can delete) happens inside the database.

const createComment = async (reviewId, memberId, commentText, parentCommentId) => {
  await query("CALL create_comment($1, $2, $3, $4)", [reviewId, memberId, commentText, parentCommentId]);
};

const getComments = async (reviewId) => {
  const result = await query("SELECT * FROM get_comments($1)", [reviewId]);
  return result.rows;
};

const deleteComment = async (commentId, memberId) => {
  await query("CALL delete_comment($1, $2)", [commentId, memberId]);
};

module.exports = { createComment, getComments, deleteComment };