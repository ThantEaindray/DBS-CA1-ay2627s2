document.addEventListener("DOMContentLoaded", () => {
    const token = localStorage.getItem("token");
    if (!token) {
        window.location.href = "/auth/login";
        return;
    }
    const username = localStorage.getItem("username") || "User";
    document.getElementById("navUsername").textContent = username;

    // Fill in the review that was clicked on the My Reviews page
    const reviewId = localStorage.getItem("selectedReviewId");
    if (reviewId) {
        document.getElementById("reviewId").value = reviewId;
        loadReview(reviewId);
    }

    document.getElementById("updateForm").addEventListener("submit", updateReview);
});

// Show the current rating and text, so the member can edit them
async function loadReview(reviewId) {
    const token = localStorage.getItem("token");
    try {
        const res = await fetch("/api/review/retrieve/all", {
            headers: { Authorization: `Bearer ${token}` },
        });
        const data = await res.json();
        if (!data.success) return;

        const review = data.reviews.find((r) => r.reviewId == reviewId);
        if (review) {
            document.getElementById("rating").value = review.rating;
            document.getElementById("reviewText").value = review.reviewText || "";
        }
    } catch (err) {
        showMessage("Cannot connect to the server.", "error");
    }
}

async function updateReview(e) {
    e.preventDefault();
    const token = localStorage.getItem("token");

    const reviewId = document.getElementById("reviewId").value;
    const rating = document.getElementById("rating").value;
    const reviewText = document.getElementById("reviewText").value.trim();

    try {
        const res = await fetch("/api/review/update", {
            method: "PUT",
            headers: {
                "Content-Type": "application/json",
                Authorization: `Bearer ${token}`,
            },
            body: JSON.stringify({ reviewId, rating, reviewText }),
        });
        const data = await res.json();

        // The message comes from the database (e.g. "You can only update your own reviews.")
        showMessage(data.message, data.success ? "success" : "error");

        if (data.success) {
            localStorage.removeItem("selectedReviewId");
            setTimeout(() => {
                window.location.href = "/review/retrieve/all";
            }, 1500);
        }
    } catch (err) {
        showMessage("Cannot connect to the server.", "error");
    }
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