let allProducts = [];
let currentProductId = null; // the product whose reviews are open

document.addEventListener("DOMContentLoaded", () => {
  const username = localStorage.getItem("username") || "User";
  document.getElementById("navUsername").textContent = username;

  const token = localStorage.getItem("token");
  if (!token) {
    window.location.href = "/auth/login";
    return;
  }
  loadProducts();
});

// =============================================================
// LIST VIEW: all products (starter code + a "View Reviews" button)
// =============================================================
async function loadProducts() {
  const token = localStorage.getItem("token");
  try {
    const res = await fetch("/api/product/retrieve/all", {
      headers: { Authorization: `Bearer ${token}` },
    });
    const data = await res.json();
    if (data.success) {
      allProducts = data.products;
      renderProducts(allProducts);
    } else {
      showError(data.message);
    }
  } catch (err) {
    showError("Failed to load products. Please try again.");
  }
}

function renderProducts(products) {
  const grid = document.getElementById("productGrid");
  const countEl = document.getElementById("productCount");

  countEl.textContent = `Showing ${products.length} product${products.length !== 1 ? "s" : ""}`;

  if (products.length === 0) {
    grid.innerHTML = `
      <div class="no-results">
        <div class="no-results-icon">🔍</div>
        <h3>No products found</h3>
        <p>Try adjusting your search or filter.</p>
      </div>`;
    return;
  }

  grid.innerHTML = products.map((p) => {
    const stockClass = p.stockQuantity === 0 ? "out" : p.stockQuantity < 20 ? "low" : "";
    const stockLabel = p.stockQuantity === 0 ? "Out of Stock" : `${p.stockQuantity} in stock`;
    return `
      <div class="product-card">
        <div class="product-image-wrapper">
          <div class="product-image-placeholder">🍶</div>
          <span class="product-type-badge">${p.productType || "Bottle"}</span>
        </div>
        <div class="product-body">
          <div class="product-name">${p.name}</div>
          <div class="product-description">${p.description || "No description available."}</div>
          <div class="product-country">🌏 Made in ${p.country || "N/A"}</div>
          <div class="product-meta">
            <span class="product-price">S$${parseFloat(p.unitPrice).toFixed(2)}</span>
            <span class="product-stock ${stockClass}">${stockLabel}</span>
          </div>
          <button class="btn-review btn-view" onclick="viewProduct(${p.id})">
            💬 View Reviews &amp; Comments
          </button>
          <button class="btn-review" onclick="goToReview(${p.id}, '${encodeURIComponent(p.name)}')">
            ✍️ Write a Review
          </button>
        </div>
      </div>`;
  }).join("");
}

function filterProducts() {
  const search = document.getElementById("searchInput").value.toLowerCase();
  const category = document.getElementById("categoryFilter").value;
  const sort = document.getElementById("sortFilter").value;

  let filtered = allProducts.filter((p) => {
    const matchSearch =
      p.name.toLowerCase().includes(search) ||
      (p.description && p.description.toLowerCase().includes(search));
    const matchCategory = !category || p.productType === category;
    return matchSearch && matchCategory;
  });

  if (sort === "price-asc") filtered.sort((a, b) => a.unitPrice - b.unitPrice);
  else if (sort === "price-desc") filtered.sort((a, b) => b.unitPrice - a.unitPrice);
  else if (sort === "name-asc") filtered.sort((a, b) => a.name.localeCompare(b.name));

  renderProducts(filtered);
}

function goToReview(productId, productName) {
  localStorage.setItem("selectedProductId", productId);
  localStorage.setItem("selectedProductName", decodeURIComponent(productName));
  window.location.href = "/review/create";
}

// =============================================================
// DETAIL VIEW: one product, its reviews, and the comments under each review
// =============================================================
async function viewProduct(productId) {
  currentProductId = productId;
  document.getElementById("listView").classList.add("hidden");
  document.getElementById("detailView").classList.remove("hidden");
  window.scrollTo(0, 0);
  await loadProductDetail();
}

function showList() {
  currentProductId = null;
  document.getElementById("detailView").classList.add("hidden");
  document.getElementById("listView").classList.remove("hidden");
}

async function loadProductDetail() {
  const token = localStorage.getItem("token");
  const container = document.getElementById("reviewsContainer");

  try {
    // 1. The product and its reviews (existing starter route)
    const res = await fetch(`/api/product/retrieve/${currentProductId}`, {
      headers: { Authorization: `Bearer ${token}` },
    });
    const data = await res.json();
    if (!data.success) {
      container.innerHTML = `<div class="message error">${escapeHtml(data.message)}</div>`;
      return;
    }

    renderDetailHeader(data.product, data.reviews);

    if (data.reviews.length === 0) {
      container.innerHTML = "<p class='empty-text'>No reviews yet for this product.</p>";
      return;
    }

    // 2. The comments for every review (calls get_comments once per review)
    const allComments = await Promise.all(data.reviews.map((r) => fetchComments(r.id)));

    container.innerHTML = data.reviews
      .map((review, i) => renderReview(review, allComments[i]))
      .join("");
  } catch (err) {
    container.innerHTML = "<div class='message error'>Cannot connect to the server.</div>";
  }
}

async function fetchComments(reviewId) {
  const token = localStorage.getItem("token");
  const res = await fetch(`/api/comment/retrieve/${reviewId}`, {
    headers: { Authorization: `Bearer ${token}` },
  });
  const data = await res.json();
  return data.success ? data.comments : [];
}

function renderDetailHeader(product, reviews) {
  let ratingText = "No ratings yet";
  if (reviews.length > 0) {
    const avg = reviews.reduce((sum, r) => sum + r.rating, 0) / reviews.length;
    ratingText = `${avg.toFixed(1)} / 5 from ${reviews.length} review${reviews.length !== 1 ? "s" : ""}`;
  }
  document.getElementById("detailHeader").innerHTML = `
    <span class="product-type-badge static">${escapeHtml(product.productType || "Bottle")}</span>
    <h1>${escapeHtml(product.name)}</h1>
    <p>${escapeHtml(product.description || "")}</p>
    <p class="detail-meta">
      <strong>S$${parseFloat(product.unitPrice).toFixed(2)}</strong> ·
      <span class="stars">★</span> ${ratingText}
    </p>`;
}

function renderReview(review, comments) {
  // The review author can't post a top-level comment (business rule), so hide that form for them.
  // The database still checks this rule in create_comment.
  const isMyReview = review.memberUsername === localStorage.getItem("username");

  const commentsHtml = comments.length > 0
    ? comments.map((c) => renderComment(c, review.id)).join("")
    : "<p class='empty-text'>No comments yet.</p>";

  const formHtml = isMyReview
    ? `<p class="author-note">This is your review. You can reply to other members' comments, but you can't post a top-level comment.</p>`
    : `<div class="comment-form">
         <textarea id="commentText-${review.id}" rows="2" placeholder="Write a comment..."></textarea>
         <button class="btn-small" onclick="window.createComment(${review.id})">Post Comment</button>
       </div>`;

  return `
    <div class="review-block">
      <div class="review-head">
        <strong>${escapeHtml(review.memberUsername)}</strong>
        <span class="stars">${"★".repeat(review.rating)}${"☆".repeat(5 - review.rating)}</span>
        <span class="muted">${new Date(review.updatedAt).toLocaleString()}</span>
      </div>
      <p class="review-body">${escapeHtml(review.reviewText || "")}</p>

      <div id="reviewMsg-${review.id}" class="message hidden"></div>

      <div class="comments">
        <h4>Comments (${comments.filter((c) => !c.isDeleted).length})</h4>
        ${commentsHtml}
      </div>
      ${formHtml}
    </div>`;
}

function renderComment(c, reviewId) {
  // depth comes from get_comments: 0 = top-level, 1 = reply, 2 = reply to a reply...
  const indent = Math.min(c.depth, 5) * 28;

  // A soft-deleted comment keeps its place so its replies still make sense
  if (c.isDeleted) {
    return `
      <div class="comment deleted" style="margin-left:${indent}px">
        <p><em>[deleted]</em></p>
      </div>`;
  }

  const isMine = String(c.memberId) === localStorage.getItem("memberId");

  return `
    <div class="comment" style="margin-left:${indent}px">
      <div class="comment-head">
        <strong>${escapeHtml(c.username)}</strong>
        <span class="muted">${new Date(c.createdAt).toLocaleString()}</span>
      </div>
      <p>${escapeHtml(c.commentText)}</p>
      <div class="comment-actions">
        <button class="link-btn" onclick="toggleReply(${c.commentId})">Reply</button>
        ${isMine ? `<button class="link-btn danger" onclick="deleteComment(${c.commentId}, ${reviewId})">Delete</button>` : ""}
      </div>
      <div id="replyForm-${c.commentId}" class="comment-form hidden">
        <textarea id="replyText-${c.commentId}" rows="2" placeholder="Reply to ${escapeHtml(c.username)}..."></textarea>
        <button class="btn-small" onclick="window.createComment(${reviewId}, ${c.commentId})">Post Reply</button>
      </div>
    </div>`;
}

function toggleReply(commentId) {
  document.getElementById(`replyForm-${commentId}`).classList.toggle("hidden");
}

// =============================================================
// Create a comment (or a reply, when parentCommentId is given)
// NOTE: the buttons call window.createComment(...), not createComment(...).
// Inside an onclick="..." the browser looks at `document` first, and
// document.createComment() is a built-in DOM method, so plain
// createComment(...) would call the wrong function and do nothing.
// 1. Read the review ID and comment text from the form
// 2. Send a POST request to /api/comment/create
// 3. Display a success or error message
// =============================================================
async function createComment(reviewId, parentCommentId = null) {
  const token = localStorage.getItem("token");
  const textBoxId = parentCommentId ? `replyText-${parentCommentId}` : `commentText-${reviewId}`;
  const commentText = document.getElementById(textBoxId).value.trim();

  try {
    const res = await fetch("/api/comment/create", {
      method: "POST",
      headers: {
        "Content-Type": "application/json",
        Authorization: `Bearer ${token}`,
      },
      body: JSON.stringify({ reviewId, commentText, parentCommentId }),
    });
    const data = await res.json();

    if (data.success) {
      await loadProductDetail(); // redraw so the new comment appears in the thread
    }
    // The message comes from the database (e.g. "Comment cannot be empty.")
    showReviewMessage(reviewId, data.message, data.success ? "success" : "error");
  } catch (err) {
    showReviewMessage(reviewId, "Cannot connect to the server.", "error");
  }
}

// =============================================================
// Delete a comment
// 1. Read the comment ID
// 2. Send a DELETE request to /api/comment/delete
// 3. Display a success or error message
// =============================================================
async function deleteComment(commentId, reviewId) {
  if (!confirm("Delete this comment?")) return;
  const token = localStorage.getItem("token");

  try {
    const res = await fetch("/api/comment/delete", {
      method: "DELETE",
      headers: {
        "Content-Type": "application/json",
        Authorization: `Bearer ${token}`,
      },
      body: JSON.stringify({ commentId }),
    });
    const data = await res.json();

    if (data.success) {
      await loadProductDetail();
    }
    showReviewMessage(reviewId, data.message, data.success ? "success" : "error");
  } catch (err) {
    showReviewMessage(reviewId, "Cannot connect to the server.", "error");
  }
}

function showReviewMessage(reviewId, msg, type) {
  const el = document.getElementById(`reviewMsg-${reviewId}`);
  if (!el) return;
  el.textContent = msg;
  el.className = `message ${type}`;
  el.scrollIntoView({ behavior: "smooth", block: "center" }); // make sure the member sees it
}

// Stops text like <script> in a comment from running as code on the page
function escapeHtml(text) {
  const div = document.createElement("div");
  div.textContent = text ?? "";
  return div.innerHTML;
}

function logout() {
  localStorage.clear();
  window.location.href = "/auth/login";
}

function showError(msg) {
  const el = document.getElementById("message");
  el.textContent = msg;
  el.className = "message error";
}