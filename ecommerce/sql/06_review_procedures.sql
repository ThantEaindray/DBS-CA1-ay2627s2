CREATE OR REPLACE PROCEDURE create_review(
    p_member_id   INT,
    p_product_id  INT,
    p_rating      INT,
    p_review_text TEXT
)

LANGUAGE plpgsql
AS $$
BEGIN
    -- Rule 1: rating must be 1 to 5
    IF p_rating IS NULL OR p_rating < 1 OR p_rating > 5 THEN
        RAISE EXCEPTION 'Rating must be between 1 and 5.';
    END IF;

    -- Rule 2: the member must have a COMPLETED order that contains this product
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

    -- Rule 3: only one review per member per product
    IF EXISTS (
        SELECT 1 FROM review
        WHERE member_id = p_member_id AND product_id = p_product_id
    ) THEN
        RAISE EXCEPTION 'You have already reviewed this product. Please update your existing review instead.';
    END IF;

    INSERT INTO review (member_id, product_id, rating, review_text)
    VALUES (p_member_id, p_product_id, p_rating, p_review_text);
END;
$$;

CREATE OR REPLACE PROCEDURE update_review(
    p_review_id   INT,
    p_member_id   INT,
    p_rating      INT,
    p_review_text TEXT
)

LANGUAGE plpgsql
AS $$
DECLARE
    v_owner_id INT;
BEGIN
    -- Rule 1: the review must exist
    SELECT member_id INTO v_owner_id
    FROM review
    WHERE id = p_review_id;

    IF NOT FOUND THEN
        RAISE EXCEPTION 'Review not found.';
    END IF;

    -- Rule 2: only the author can update their own review
    IF v_owner_id <> p_member_id THEN
        RAISE EXCEPTION 'You can only update your own reviews.';
    END IF;

    -- Rule 3: rating must be 1 to 5
    IF p_rating IS NULL OR p_rating < 1 OR p_rating > 5 THEN
        RAISE EXCEPTION 'Rating must be between 1 and 5.';
    END IF;

    UPDATE review
    SET rating      = p_rating,
        review_text = p_review_text,
        updated_at  = NOW()
    WHERE id = p_review_id;
END;
$$;

CREATE OR REPLACE PROCEDURE delete_review(
    p_review_id INT,
    p_member_id INT
)

LANGUAGE plpgsql
AS $$
DECLARE
    v_owner_id INT;
BEGIN
    -- Rule 1: the review must exist
    SELECT member_id INTO v_owner_id
    FROM review
    WHERE id = p_review_id;

    IF NOT FOUND THEN
        RAISE EXCEPTION 'Review not found.';
    END IF;

    -- Rule 2: only the author can delete their own review
    IF v_owner_id <> p_member_id THEN
        RAISE EXCEPTION 'You can only delete your own reviews.';
    END IF;

    -- Its comments are removed automatically by ON DELETE CASCADE
    DELETE FROM review WHERE id = p_review_id;
END;
$$;

CREATE OR REPLACE FUNCTION get_reviews(p_member_id INT)
RETURNS TABLE (
    review_id    INT,
    product_id   INT,
    product_name VARCHAR,
    rating       INT,
    review_text  TEXT,
    updated_at   TIMESTAMP
)
LANGUAGE plpgsql
AS $$
BEGIN
    -- Rule: the member must exist
    IF NOT EXISTS (SELECT 1 FROM member m WHERE m.id = p_member_id) THEN
        RAISE EXCEPTION 'Member not found.';
    END IF;

    RETURN QUERY
    SELECT r.id, r.product_id, p.name, r.rating, r.review_text, r.updated_at
    FROM review r
    JOIN product p ON p.id = r.product_id
    WHERE r.member_id = p_member_id
    ORDER BY r.updated_at DESC;
END;
$$;
