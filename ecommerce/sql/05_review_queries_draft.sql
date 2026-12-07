-- Each product with its number of reviews and average rating
-- LEFT JOIN keeps products that have no reviews yet
SELECT p.id, p.name,
       COUNT(r.id)             AS review_count,
       ROUND(AVG(r.rating), 1) AS avg_rating
FROM product p
LEFT JOIN review r ON r.product_id = p.id
GROUP BY p.id, p.name
ORDER BY p.id;

-- Reviews with the reviewer's username and the product name (for get_reviews)
SELECT r.id, p.name AS product_name, m.username,
       r.rating, r.review_text, r.updated_at
FROM review r
JOIN member  m ON m.id = r.member_id
JOIN product p ON p.id = r.product_id
ORDER BY r.updated_at DESC;

-- Products in member 2's COMPLETED orders = products they may review
-- This is the main check create_review will need
SELECT p.id, p.name
FROM product p
WHERE p.id IN (
    SELECT soi.product_id
    FROM sale_order so
    JOIN sale_order_item soi ON soi.sale_order_id = so.id
    WHERE so.member_id = 2
      AND so.status = 'COMPLETED'
);