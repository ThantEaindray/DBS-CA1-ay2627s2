CREATE OR REPLACE FUNCTION get_sale_order_summary(
    p_start_date   DATE    DEFAULT NULL,
    p_end_date     DATE    DEFAULT NULL,
    p_product_type VARCHAR DEFAULT NULL,
    p_gender       CHAR    DEFAULT NULL,
    p_status       VARCHAR DEFAULT NULL,
    p_min_age      INT     DEFAULT NULL,
    p_max_age      INT     DEFAULT NULL,
    p_sort_by      VARCHAR DEFAULT 'order_date'
)
RETURNS TABLE (
    order_id              INT,
    order_datetime        TIMESTAMP,
    customer_name         VARCHAR,
    gender                CHAR,
    age                   INT,
    product_name          VARCHAR,
    product_type          VARCHAR,
    quantity              NUMERIC,
    unit_price            NUMERIC,
    total_amount          NUMERIC,
    status                VARCHAR,
    customer_total_orders BIGINT,
    customer_total_spent  NUMERIC
)
LANGUAGE plpgsql
AS $$
BEGIN
    -- Validation
    IF p_start_date IS NOT NULL AND p_end_date IS NOT NULL AND p_start_date > p_end_date THEN
        RAISE EXCEPTION 'Start date cannot be after end date.';
    END IF;

    IF p_gender IS NOT NULL AND p_gender NOT IN ('M', 'F') THEN
        RAISE EXCEPTION 'Gender must be M or F.';
    END IF;

    IF p_status IS NOT NULL AND p_status NOT IN ('COMPLETED', 'PACKING', 'CANCELLED') THEN
        RAISE EXCEPTION 'Status must be COMPLETED, PACKING or CANCELLED.';
    END IF;

    IF p_min_age IS NOT NULL AND p_max_age IS NOT NULL AND p_min_age > p_max_age THEN
        RAISE EXCEPTION 'Minimum age cannot be greater than maximum age.';
    END IF;

    IF p_sort_by NOT IN ('order_date', 'total_amount', 'customer_name', 'status', 'customer_total_spent') THEN
        RAISE EXCEPTION 'Invalid sort option: %', p_sort_by;
    END IF;

    RETURN QUERY
    WITH customer_stats AS (
        -- Each member's number of orders and total spending (completed orders only)
        SELECT so2.member_id,
               COUNT(DISTINCT so2.id) AS total_orders,
               COALESCE(SUM(soi2.quantity * p2.unit_price)
                        FILTER (WHERE so2.status = 'COMPLETED'), 0) AS total_spent
        FROM sale_order so2
        JOIN sale_order_item soi2 ON soi2.sale_order_id = so2.id
        JOIN product p2           ON p2.id = soi2.product_id
        GROUP BY so2.member_id
    )
    SELECT so.id,
           so.order_datetime,
           m.username,
           m.gender,
           DATE_PART('year', AGE(m.dob))::INT,
           p.name,
           p.product_type,
           SUM(soi.quantity),
           p.unit_price,
           SUM(soi.quantity * p.unit_price),
           so.status,
           cs.total_orders,
           cs.total_spent
    FROM sale_order so
    JOIN member m            ON m.id = so.member_id
    JOIN sale_order_item soi ON soi.sale_order_id = so.id
    JOIN product p           ON p.id = soi.product_id
    JOIN customer_stats cs   ON cs.member_id = m.id
    WHERE (p_start_date   IS NULL OR so.order_datetime >= p_start_date)
      AND (p_end_date     IS NULL OR so.order_datetime <  p_end_date + 1)
      AND (p_product_type IS NULL OR p.product_type = p_product_type)
      AND (p_gender       IS NULL OR m.gender = p_gender)
      AND (p_status       IS NULL OR so.status = p_status)
      AND (p_min_age      IS NULL OR DATE_PART('year', AGE(m.dob)) >= p_min_age)
      AND (p_max_age      IS NULL OR DATE_PART('year', AGE(m.dob)) <= p_max_age)
    GROUP BY so.id, so.order_datetime, m.username, m.gender, m.dob,
             p.id, p.name, p.product_type, p.unit_price, so.status,
             cs.total_orders, cs.total_spent
    ORDER BY
        CASE WHEN p_sort_by = 'order_date'           THEN so.order_datetime END DESC,
        CASE WHEN p_sort_by = 'total_amount'         THEN SUM(soi.quantity * p.unit_price) END DESC,
        CASE WHEN p_sort_by = 'customer_name'        THEN m.username END ASC,
        CASE WHEN p_sort_by = 'status'               THEN so.status END ASC,
        CASE WHEN p_sort_by = 'customer_total_spent' THEN cs.total_spent END DESC,
        so.id;
END;
$$;