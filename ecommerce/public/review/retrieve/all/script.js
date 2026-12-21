document.addEventListener("DOMContentLoaded", () => {
    const token = localStorage.getItem("token");
    if (!token) {
        window.location.href = "/auth/login";
        return;
    }
    const username = localStorage.getItem("username") || "User";
    document.getElementById("navUsername").textContent = username;

    loadReviews();
});

async function loadReviews() {
    const token = localStorage.getItem("token");
    const list = document.getElementById("reviewList");

    try {
        const res = await fetch("/api/review/retrieve/all", {
            headers: { Authorization: `Bearer ${token}` },
        });
        const data = await res.json();

        if (!data.success) {
            list.innerHTML = "";
            showMessage(data.message, "error");
            return;
        }

        if (data.reviews.length === 0) {
            list.innerHTML = "<p>You have not written any reviews yet.</p>";
            return;
        }

        list.innerHTML = data.reviews.map((r) => `
            <div class="review-card">
                <h3>Review ID: ${r.reviewId}</h3>
                <p>Product Name: ${escapeHtml(r.productName)}</p>
                <p>Rating: <span class="stars">${"★".repeat(r.rating)}</span></p>
                <p>Review Text: ${escapeHtml(r.reviewText || "-")}</p>
                <p>Last Updated: ${new Date(r.updatedAt).toLocaleString()}</p>
                <div class="card-actions">
                    <button class="btn btn-light" onclick="goToUpdate(${r.reviewId})">Update</button>
                    <button class="btn btn-danger" onclick="goToDelete(${r.reviewId})">Delete</button>
                </div>
            </div>`).join("");
    } catch (err) {
        list.innerHTML = "";
        showMessage("Cannot connect to the server.", "error");
    }
}

// Remember which review was clicked, then open the update / delete page
function goToUpdate(reviewId) {
    localStorage.setItem("selectedReviewId", reviewId);
    window.location.href = "/review/update";
}

function goToDelete(reviewId) {
    localStorage.setItem("selectedReviewId", reviewId);
    window.location.href = "/review/delete";
}

// Stops review text like <script> from running as code on the page
function escapeHtml(text) {
    const div = document.createElement("div");
    div.textContent = text;
    return div.innerHTML;
}

function showMessage(msg, type) {
    const el = document.getElementById("message");
    el.textContent = msg;
    el.className = `message ${type}`;
}

function logout() {
    localStorage.clear();
    window.location.href = "/auth/login";
}