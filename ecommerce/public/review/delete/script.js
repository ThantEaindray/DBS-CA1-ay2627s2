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
    }

    document.getElementById("deleteForm").addEventListener("submit", deleteReview);
});

async function deleteReview(e) {
    e.preventDefault();
    const token = localStorage.getItem("token");
    const reviewId = document.getElementById("reviewId").value;

    try {
        const res = await fetch("/api/review/delete", {
            method: "DELETE",
            headers: {
                "Content-Type": "application/json",
                Authorization: `Bearer ${token}`,
            },
            body: JSON.stringify({ reviewId }),
        });
        const data = await res.json();

        // The message comes from the database (e.g. "Review not found.")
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