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