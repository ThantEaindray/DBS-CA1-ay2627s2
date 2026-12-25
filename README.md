# HydroMax Shop – ST0525 Database Systems CA1

**Student:** Thant Eaindray (P2534031) · DIT/FT/2A/26

An e-commerce web app for stainless steel bottles, built on the starter code provided for ST0525 CA1. 
I added three features:

1. **Product reviews**: members can create, view, update and delete reviews for products they have bought.
2. **Nested comments**: members can comment on reviews and reply to comments, shown as threads on the product page.
3. **Admin dashboard**: an administrator can filter, sort and export a sales order summary.

All business rules and validation are implemented **inside PostgreSQL** as stored procedures and functions. The Node.js code only calls them and passes their messages to the page.

---

## Prerequisites

| Software | Version used |
|---|---|
| Node.js | 22.x (18 or newer should work) |
| npm | comes with Node.js |
| PostgreSQL | 18 |
| pgAdmin 4 | to run the SQL files and restore the database |

Node packages (installed by `npm install`): `express`, `pg`, `bcrypt`, `jsonwebtoken`, `dotenv`, and `nodemon` for development.

---

## Setup

### 1. Get the code
```bash
git clone https://github.com/ThantEaindray/DBS-CA1-ay2627s2.git
cd DBS-CA1-ay2627s2/ecommerce
```

### 2. Set up the database
**Option A: restore my final database (easiest).**
In pgAdmin, create a database named `ecommerce`, then restore the backup file from my submission (`ThantEaindray_Db.zip`). It already has all tables, sample data, procedures and functions.

**Option B: build it from the SQL files.**
1. Create a database named `ecommerce` and restore `ecommerce_restore.sql` from BrightSpace (the original tables and seed data).
2. In pgAdmin's Query Tool, run these files from `ecommerce/sql/` **in this order**:

| File | What it creates |
|---|---|
| `01_create_tables.sql` | `review` and `comment` tables, constraints and indexes |
| `06_review_procedures.sql` | `create_review`, `update_review`, `delete_review`, `get_reviews` |
| `07_comment_procedures.sql` | `create_comment`, `delete_comment`, `get_comments` |
| `08_dashboard_function.sql` | `get_sale_order_summary` |

(`04_…` and `05_…` are practice queries I wrote while planning. They don't need to be run.)

### 3. Create the `.env` file
Copy `.env.example` to a new file named `.env` in the `ecommerce` folder, then fill in your own PostgreSQL username, password and port.

### 4. Install and run
```bash
npm install
npm start          # or: npm run dev  (restarts automatically when files change)
```
Open **http://localhost:3000** in a browser.

---

## Test accounts

Every sample account uses the password **`Password1!`**.

| Username | Role | Useful for |
|---|---|---|
| `admin` | Administrator | the admin dashboard |
| `johnsmith` | Member | owns review 3 on *HydroMax Classic 500ml*, which has a nested comment thread |
| `janetaylor` | Member | has completed orders, so can write reviews (e.g. *HydroMax Insulated 750ml*) |
| `mikewong` | Member | has a comment on johnsmith's review |

---

## Features and pages

| Page | URL | What it does |
|---|---|---|
| Products | `/product/retrieve/` | All products. **View Reviews & Comments** opens a product with its reviews and nested comments (reply, delete). |
| Create review | `/review/create/` | Write a review for a product from one of your completed orders |
| My reviews | `/review/retrieve/all/` | Your reviews, with Update and Delete buttons |
| Update review | `/review/update/` | Change the rating or text of your review (current values filled in) |
| Delete review | `/review/delete/` | Delete your review (its comments are deleted too) |
| Admin dashboard | `/admin/dashboard/salesOrderSummary/` | Sales order summary with filters, sorting, stat cards and CSV export (admin only) |

**Dashboard tip:** the page starts with the last 6 months, but the sample orders are from **January to May 2025**. Set Start Date to `01/01/2025` and End Date to `31/05/2025` to see data.

---

## Business rules (enforced in the database)

**Reviews**
- A member can only review a product that is in one of their orders with status `COMPLETED`.
- One review per member per product (`UNIQUE (member_id, product_id)`).
- Rating must be between 1 and 5.
- Members can only update or delete their own reviews. Deleting a review deletes its comments (`ON DELETE CASCADE`).

**Comments**
- Comments cannot be empty.
- The review's author cannot post a top-level comment on their own review, but can reply to other members' comments.
- A reply must be on the same review as the comment it replies to, and you cannot reply to a deleted comment.
- Members can only delete their own comments. A comment with replies is **soft-deleted** (shown as `[deleted]` so the thread still makes sense). A comment without replies is removed completely.

**Dashboard** (`get_sale_order_summary`)
- Optional filters, which can be combined: date range, product category, gender, order status, minimum and maximum age.
- Sort by order date, total amount, customer name, status or customer total spent.
- Summary columns from `GROUP BY`: each customer's number of orders and total spending (completed orders only).
- Invalid input is rejected with a clear message, e.g. start date after end date, or minimum age greater than maximum age.

---

## API endpoints

All endpoints need a login token (`Authorization: Bearer <token>`). The member ID always comes from the token, never from the request body.

| Method | Endpoint | Calls |
|---|---|---|
| POST | `/api/review/create` | `create_review` |
| GET | `/api/review/retrieve/all` | `get_reviews` |
| PUT | `/api/review/update` | `update_review` |
| DELETE | `/api/review/delete` | `delete_review` |
| POST | `/api/comment/create` | `create_comment` |
| GET | `/api/comment/retrieve/:reviewId` | `get_comments` |
| DELETE | `/api/comment/delete` | `delete_comment` |
| GET | `/api/admin/dashboard/salesOrderSummary` | `get_sale_order_summary` (admin only) |

Errors raised in the database with `RAISE EXCEPTION` (code `P0001`) are returned to the page with status 400 and shown to the user.

---

## Project structure (files I added or changed)

```
ecommerce/
├── app.js                      # added the review, comment and admin routes
├── .env.example                # template for .env
├── config/database.js          # fixed: dates were turned into {} by transformKeys
├── models/        reviewModel.js, commentModel.js, adminModel.js
├── controllers/   reviewController.js, commentController.js, adminController.js
├── routes/        reviews.js, comments.js, admin.js
├── sql/           01, 06, 07, 08 (see Setup step 2)
├── docs/          DBS CA1 ERD.png
└── public/
    ├── product/retrieve/                    # reviews + nested comments on the product page
    ├── review/create, retrieve/all, update, delete/
    └── admin/dashboard/salesOrderSummary/   # dashboard script + age filter and summary columns
```

The ERD is in [`ecommerce/docs/DBS CA1 ERD.png`](ecommerce/docs/DBS%20CA1%20ERD.png).

The exported procedures and functions are in `functions_&_stored_procedures.sql` (added in the final commit).