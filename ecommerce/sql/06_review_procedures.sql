CREATE OR REPLACE PROCEDURE create_review(
    p_member_id   INT,
    p_product_id  INT,
    p_rating      INT,
    p_review_text TEXT
)
LANGUAGE plpgsql
AS $$
BEGIN
    -- Rule 1: the member must have a COMPLETED order that contains this product
    IF NOT EXISTS (
        SELECT 1
        FROM sale_order so
        JOIN sale_order_item soi ON soi.sale_order_id = so.id
        WHERE so.member_id   = p_member_id
          AND soi.product_id = p_product_id
          AND so.status      = 'COMPLETED'
    ) THEN
        RAISE EXCEPTION 'You can only review products from your completed orders.';
    END IF;

    INSERT INTO review (member_id, product_id, rating, review_text)
    VALUES (p_member_id, p_product_id, p_rating, p_review_text);
END;
$$;