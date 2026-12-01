-- Draft queries for the admin Sales Order Summary dashboard (to become get_sale_order_summary)

-- Number of orders per member, busiest first
SELECT member_id, COUNT(*) AS total_orders
FROM sale_order
GROUP BY member_id
ORDER BY total_orders DESC;

-- Sales summary per product
SELECT product_id,
       COUNT(*)                AS times_ordered,
       SUM(quantity)           AS total_sold,
       MAX(quantity)           AS biggest_order,
       MIN(quantity)           AS smallest_order,
       ROUND(AVG(quantity), 2) AS avg_per_order
FROM sale_order_item
GROUP BY product_id
ORDER BY total_sold DESC;