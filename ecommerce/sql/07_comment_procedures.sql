CREATE OR REPLACE PROCEDURE create_comment(
    p_review_id         INT,
    p_member_id         INT,
    p_comment_text      TEXT,
    p_parent_comment_id INT DEFAULT NULL
)
LANGUAGE plpgsql
AS $$
DECLARE
    v_review_author  INT;
    v_parent_review  INT;
    v_parent_author  INT;
    v_parent_deleted BOOLEAN;
BEGIN
    -- Rule 1: the review must exist
    SELECT member_id INTO v_review_author FROM review WHERE id = p_review_id;
    IF NOT FOUND THEN
        RAISE EXCEPTION 'Review not found.';
    END IF;

    -- Rule 2: the member must exist
    IF NOT EXISTS (SELECT 1 FROM member WHERE id = p_member_id) THEN
        RAISE EXCEPTION 'Member not found.';
    END IF;

    -- Rule 3: the comment cannot be empty
    IF p_comment_text IS NULL OR LENGTH(TRIM(p_comment_text)) = 0 THEN
        RAISE EXCEPTION 'Comment cannot be empty.';
    END IF;

    IF p_parent_comment_id IS NULL THEN
        -- TOP-LEVEL COMMENT
        -- Rule 4: the review author cannot comment on their own review
        IF v_review_author = p_member_id THEN
            RAISE EXCEPTION 'You cannot comment on your own review, but you can reply to other members'' comments.';
        END IF;
    ELSE
        -- REPLY
        -- Rule 5: the comment being replied to must exist
        SELECT review_id, member_id, is_deleted
          INTO v_parent_review, v_parent_author, v_parent_deleted
        FROM comment
        WHERE id = p_parent_comment_id;

        IF NOT FOUND THEN
            RAISE EXCEPTION 'The comment you are replying to does not exist.';
        END IF;

        -- Rule 6: a reply must be on the same review as its parent
        IF v_parent_review <> p_review_id THEN
            RAISE EXCEPTION 'A reply must be on the same review as the comment it replies to.';
        END IF;

        -- Rule 7: you cannot reply to a deleted comment
        IF v_parent_deleted THEN
            RAISE EXCEPTION 'You cannot reply to a deleted comment.';
        END IF;

        -- Rule 8: the review author can only reply to OTHER members' comments
        IF v_review_author = p_member_id AND v_parent_author = p_member_id THEN
            RAISE EXCEPTION 'You can only reply to comments made by other members.';
        END IF;
    END IF;

    INSERT INTO comment (review_id, member_id, parent_comment_id, comment_text)
    VALUES (p_review_id, p_member_id, p_parent_comment_id, TRIM(p_comment_text));
END;
$$;

CREATE OR REPLACE PROCEDURE delete_comment(
    p_comment_id INT,
    p_member_id  INT
)
LANGUAGE plpgsql
AS $$
DECLARE
    v_owner_id   INT;
    v_is_deleted BOOLEAN;
    v_parent_id  INT;
BEGIN
    -- Rule 1: the comment must exist
    SELECT member_id, is_deleted, parent_comment_id
      INTO v_owner_id, v_is_deleted, v_parent_id
    FROM comment
    WHERE id = p_comment_id;

    IF NOT FOUND THEN
        RAISE EXCEPTION 'Comment not found.';
    END IF;

    -- Rule 2: it can't already be deleted
    IF v_is_deleted THEN
        RAISE EXCEPTION 'This comment has already been deleted.';
    END IF;

    -- Rule 3: only the author can delete their own comment
    IF v_owner_id <> p_member_id THEN
        RAISE EXCEPTION 'You can only delete your own comments.';
    END IF;

    IF EXISTS (SELECT 1 FROM comment WHERE parent_comment_id = p_comment_id) THEN
        -- Has replies: SOFT delete, so other members' replies are kept
        UPDATE comment
        SET is_deleted   = TRUE,
            comment_text = '[deleted]'
        WHERE id = p_comment_id;
    ELSE
        -- No replies: delete it for real
        DELETE FROM comment WHERE id = p_comment_id;

        -- Clean-up: if its parent was soft-deleted and now has no replies left,
        -- the "[deleted]" placeholder isn't needed any more, so remove it too
        IF v_parent_id IS NOT NULL
           AND EXISTS (SELECT 1 FROM comment WHERE id = v_parent_id AND is_deleted)
           AND NOT EXISTS (SELECT 1 FROM comment WHERE parent_comment_id = v_parent_id) THEN
            DELETE FROM comment WHERE id = v_parent_id;
        END IF;
    END IF;
END;
$$;

CREATE OR REPLACE FUNCTION get_comments(p_review_id INT)
RETURNS TABLE (
    comment_id        INT,
    parent_comment_id INT,
    member_id         INT,
    username          VARCHAR,
    comment_text      TEXT,
    is_deleted        BOOLEAN,
    created_at        TIMESTAMP,
    depth             INT
)
LANGUAGE plpgsql
AS $$
BEGIN
    -- Rule: the review must exist
    IF NOT EXISTS (SELECT 1 FROM review r WHERE r.id = p_review_id) THEN
        RAISE EXCEPTION 'Review not found.';
    END IF;

    RETURN QUERY
    WITH RECURSIVE thread AS (
        -- Step 1 (start): the top-level comments of this review
        SELECT c.id, c.parent_comment_id, c.member_id, c.comment_text,
               c.is_deleted, c.created_at,
               0 AS lvl,
               ARRAY[c.id] AS path
        FROM comment c
        WHERE c.review_id = p_review_id
          AND c.parent_comment_id IS NULL

        UNION ALL

        -- Step 2 (repeat): the replies to every comment found so far
        SELECT ch.id, ch.parent_comment_id, ch.member_id, ch.comment_text,
               ch.is_deleted, ch.created_at,
               t.lvl + 1,
               t.path || ch.id
        FROM comment ch
        JOIN thread t ON ch.parent_comment_id = t.id
    )
    SELECT t.id,
           t.parent_comment_id,
           t.member_id,
           CASE WHEN t.is_deleted THEN NULL ELSE m.username END,
           t.comment_text,
           t.is_deleted,
           t.created_at,
           t.lvl
    FROM thread t
    JOIN member m ON m.id = t.member_id
    ORDER BY t.path;
END;
$$;