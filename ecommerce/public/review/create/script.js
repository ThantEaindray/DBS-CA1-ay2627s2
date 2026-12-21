document.addEventListener("DOMContentLoaded", () => {
    const token = localStorage.getItem("token");
    if (!token) {
        window.location.href = "/auth/login";
        return;
    }
    const username = localStorage.getItem("username") || "User";
    document.getElementById("navUsername").textContent = username;

    // If the member clicked "Write a Review" on a product, fill in that product
    const productId = localStorage.getItem("selectedProductId");
    const productName = localStorage.getItem("selectedProductName");
    if (productId) {
        document.getElementById("productId").value = productId;
    }
    if (productName) {
        document.getElementById("pageTitle").textContent = `Create Review for ${productName}`;
    }

    // If they type a different product ID, the product name in the title is no longer right
    document.getElementById("productId").addEventListener("input", () => {
        document.getElementById("pageTitle").textContent = "Create Review";
    });

    document.getElementById("reviewForm").addEventListener("submit", createReview);
});

async function createReview(e) {
    e.preventDefault();
    const token = localStorage.getItem("token");

    const productId = document.getElementById("productId").value;
    const rating = document.getElementById("rating").value;
    const reviewText = document.getElementById("reviewText").value.trim();

    try {
        const res = await fetch("/api/review/create", {
            method: "POST",
            headers: {
                "Content-Type": "application/json",
                Authorization: `Bearer ${token}`,
            },
            body: JSON.stringify({ productId, rating, reviewText }),
        });
        const data = await res.json();

        // The message comes from the database (e.g. "Rating must be between 1 and 5.")
        showMessage(data.message, data.success ? "success" : "error");

        if (data.success) {
            localStorage.removeItem("selectedProductId");
            localStorage.removeItem("selectedProductName");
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