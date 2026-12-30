--
-- PostgreSQL database dump
--

\restrict bwRFnKSrtHznKY0nFVuiFhWyUhsZeOG4T63dZ0C1mtjRRqaMBJ66x3rfM03Qryx

-- Dumped from database version 18.7
-- Dumped by pg_dump version 18.7

-- Started on 2026-12-30 14:11:41

SET statement_timeout = 0;
SET lock_timeout = 0;
SET idle_in_transaction_session_timeout = 0;
SET transaction_timeout = 0;
SET client_encoding = 'UTF8';
SET standard_conforming_strings = on;
SELECT pg_catalog.set_config('search_path', '', false);
SET check_function_bodies = false;
SET xmloption = content;
SET client_min_messages = warning;
SET row_security = off;

--
-- TOC entry 248 (class 1255 OID 41855)
-- Name: create_comment(integer, integer, text, integer); Type: PROCEDURE; Schema: public; Owner: -
--

CREATE PROCEDURE public.create_comment(IN p_review_id integer, IN p_member_id integer, IN p_comment_text text, IN p_parent_comment_id integer DEFAULT NULL::integer)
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


--
-- TOC entry 246 (class 1255 OID 41851)
-- Name: create_review(integer, integer, integer, text); Type: PROCEDURE; Schema: public; Owner: -
--

CREATE PROCEDURE public.create_review(IN p_member_id integer, IN p_product_id integer, IN p_rating integer, IN p_review_text text)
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


--
-- TOC entry 249 (class 1255 OID 41856)
-- Name: delete_comment(integer, integer); Type: PROCEDURE; Schema: public; Owner: -
--

CREATE PROCEDURE public.delete_comment(IN p_comment_id integer, IN p_member_id integer)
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


--
-- TOC entry 233 (class 1255 OID 41853)
-- Name: delete_review(integer, integer); Type: PROCEDURE; Schema: public; Owner: -
--

CREATE PROCEDURE public.delete_review(IN p_review_id integer, IN p_member_id integer)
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


--
-- TOC entry 250 (class 1255 OID 41857)
-- Name: get_comments(integer); Type: FUNCTION; Schema: public; Owner: -
--

CREATE FUNCTION public.get_comments(p_review_id integer) RETURNS TABLE(comment_id integer, parent_comment_id integer, member_id integer, username character varying, comment_text text, is_deleted boolean, created_at timestamp without time zone, depth integer)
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


--
-- TOC entry 234 (class 1255 OID 41854)
-- Name: get_reviews(integer); Type: FUNCTION; Schema: public; Owner: -
--

CREATE FUNCTION public.get_reviews(p_member_id integer) RETURNS TABLE(review_id integer, product_id integer, product_name character varying, rating integer, review_text text, updated_at timestamp without time zone)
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


--
-- TOC entry 251 (class 1255 OID 41858)
-- Name: get_sale_order_summary(date, date, character varying, character, character varying, integer, integer, character varying); Type: FUNCTION; Schema: public; Owner: -
--

CREATE FUNCTION public.get_sale_order_summary(p_start_date date DEFAULT NULL::date, p_end_date date DEFAULT NULL::date, p_product_type character varying DEFAULT NULL::character varying, p_gender character DEFAULT NULL::bpchar, p_status character varying DEFAULT NULL::character varying, p_min_age integer DEFAULT NULL::integer, p_max_age integer DEFAULT NULL::integer, p_sort_by character varying DEFAULT 'order_date'::character varying) RETURNS TABLE(order_id integer, order_datetime timestamp without time zone, customer_name character varying, gender character, age integer, product_name character varying, product_type character varying, quantity numeric, unit_price numeric, total_amount numeric, status character varying, customer_total_orders bigint, customer_total_spent numeric)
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


--
-- TOC entry 247 (class 1255 OID 41852)
-- Name: update_review(integer, integer, integer, text); Type: PROCEDURE; Schema: public; Owner: -
--

CREATE PROCEDURE public.update_review(IN p_review_id integer, IN p_member_id integer, IN p_rating integer, IN p_review_text text)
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


--
-- TOC entry 232 (class 1259 OID 41669)
-- Name: comment; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.comment (
    id integer NOT NULL,
    review_id integer NOT NULL,
    member_id integer NOT NULL,
    parent_comment_id integer,
    comment_text text NOT NULL,
    is_deleted boolean DEFAULT false NOT NULL,
    created_at timestamp without time zone DEFAULT now() NOT NULL,
    CONSTRAINT comment_comment_text_check CHECK ((length(TRIM(BOTH FROM comment_text)) > 0))
);


--
-- TOC entry 231 (class 1259 OID 41668)
-- Name: comment_id_seq; Type: SEQUENCE; Schema: public; Owner: -
--

CREATE SEQUENCE public.comment_id_seq
    AS integer
    START WITH 1
    INCREMENT BY 1
    NO MINVALUE
    NO MAXVALUE
    CACHE 1;


--
-- TOC entry 5093 (class 0 OID 0)
-- Dependencies: 231
-- Name: comment_id_seq; Type: SEQUENCE OWNED BY; Schema: public; Owner: -
--

ALTER SEQUENCE public.comment_id_seq OWNED BY public.comment.id;


--
-- TOC entry 219 (class 1259 OID 16927)
-- Name: member; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.member (
    id integer NOT NULL,
    username character varying(50) NOT NULL,
    email character varying(50) NOT NULL,
    dob date NOT NULL,
    password character varying(255) NOT NULL,
    role integer NOT NULL,
    gender character(1) NOT NULL
);


--
-- TOC entry 220 (class 1259 OID 16937)
-- Name: member_id_seq; Type: SEQUENCE; Schema: public; Owner: -
--

CREATE SEQUENCE public.member_id_seq
    AS integer
    START WITH 1
    INCREMENT BY 1
    NO MINVALUE
    NO MAXVALUE
    CACHE 1;


--
-- TOC entry 5094 (class 0 OID 0)
-- Dependencies: 220
-- Name: member_id_seq; Type: SEQUENCE OWNED BY; Schema: public; Owner: -
--

ALTER SEQUENCE public.member_id_seq OWNED BY public.member.id;


--
-- TOC entry 221 (class 1259 OID 16938)
-- Name: member_role; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.member_role (
    id integer NOT NULL,
    name character varying(25)
);


--
-- TOC entry 222 (class 1259 OID 16942)
-- Name: member_role_id_seq; Type: SEQUENCE; Schema: public; Owner: -
--

CREATE SEQUENCE public.member_role_id_seq
    AS integer
    START WITH 1
    INCREMENT BY 1
    NO MINVALUE
    NO MAXVALUE
    CACHE 1;


--
-- TOC entry 5095 (class 0 OID 0)
-- Dependencies: 222
-- Name: member_role_id_seq; Type: SEQUENCE OWNED BY; Schema: public; Owner: -
--

ALTER SEQUENCE public.member_role_id_seq OWNED BY public.member_role.id;


--
-- TOC entry 223 (class 1259 OID 16943)
-- Name: product; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.product (
    id integer NOT NULL,
    name character varying(255),
    description text,
    unit_price numeric NOT NULL,
    stock_quantity numeric DEFAULT 0 NOT NULL,
    country character varying(100),
    product_type character varying(50),
    image_url character varying(255) DEFAULT '/images/product.png'::character varying,
    manufactured_on timestamp without time zone
);


--
-- TOC entry 224 (class 1259 OID 16953)
-- Name: product_id_seq; Type: SEQUENCE; Schema: public; Owner: -
--

CREATE SEQUENCE public.product_id_seq
    AS integer
    START WITH 1
    INCREMENT BY 1
    NO MINVALUE
    NO MAXVALUE
    CACHE 1;


--
-- TOC entry 5096 (class 0 OID 0)
-- Dependencies: 224
-- Name: product_id_seq; Type: SEQUENCE OWNED BY; Schema: public; Owner: -
--

ALTER SEQUENCE public.product_id_seq OWNED BY public.product.id;


--
-- TOC entry 230 (class 1259 OID 41638)
-- Name: review; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.review (
    id integer NOT NULL,
    member_id integer NOT NULL,
    product_id integer NOT NULL,
    rating integer NOT NULL,
    review_text text,
    created_at timestamp without time zone DEFAULT now() NOT NULL,
    updated_at timestamp without time zone DEFAULT now() NOT NULL,
    CONSTRAINT review_rating_check CHECK (((rating >= 1) AND (rating <= 5)))
);


--
-- TOC entry 229 (class 1259 OID 41637)
-- Name: review_id_seq; Type: SEQUENCE; Schema: public; Owner: -
--

CREATE SEQUENCE public.review_id_seq
    AS integer
    START WITH 1
    INCREMENT BY 1
    NO MINVALUE
    NO MAXVALUE
    CACHE 1;


--
-- TOC entry 5097 (class 0 OID 0)
-- Dependencies: 229
-- Name: review_id_seq; Type: SEQUENCE OWNED BY; Schema: public; Owner: -
--

ALTER SEQUENCE public.review_id_seq OWNED BY public.review.id;


--
-- TOC entry 225 (class 1259 OID 16954)
-- Name: sale_order; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.sale_order (
    id integer NOT NULL,
    member_id integer,
    order_datetime timestamp without time zone NOT NULL,
    status character varying(10)
);


--
-- TOC entry 226 (class 1259 OID 16959)
-- Name: sale_order_id_seq; Type: SEQUENCE; Schema: public; Owner: -
--

CREATE SEQUENCE public.sale_order_id_seq
    AS integer
    START WITH 1
    INCREMENT BY 1
    NO MINVALUE
    NO MAXVALUE
    CACHE 1;


--
-- TOC entry 5098 (class 0 OID 0)
-- Dependencies: 226
-- Name: sale_order_id_seq; Type: SEQUENCE OWNED BY; Schema: public; Owner: -
--

ALTER SEQUENCE public.sale_order_id_seq OWNED BY public.sale_order.id;


--
-- TOC entry 227 (class 1259 OID 16960)
-- Name: sale_order_item; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.sale_order_item (
    id integer NOT NULL,
    sale_order_id integer NOT NULL,
    product_id integer NOT NULL,
    quantity numeric NOT NULL
);


--
-- TOC entry 228 (class 1259 OID 16969)
-- Name: sale_order_item_id_seq; Type: SEQUENCE; Schema: public; Owner: -
--

CREATE SEQUENCE public.sale_order_item_id_seq
    AS integer
    START WITH 1
    INCREMENT BY 1
    NO MINVALUE
    NO MAXVALUE
    CACHE 1;


--
-- TOC entry 5099 (class 0 OID 0)
-- Dependencies: 228
-- Name: sale_order_item_id_seq; Type: SEQUENCE OWNED BY; Schema: public; Owner: -
--

ALTER SEQUENCE public.sale_order_item_id_seq OWNED BY public.sale_order_item.id;


--
-- TOC entry 4904 (class 2604 OID 41672)
-- Name: comment id; Type: DEFAULT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.comment ALTER COLUMN id SET DEFAULT nextval('public.comment_id_seq'::regclass);


--
-- TOC entry 4894 (class 2604 OID 16970)
-- Name: member id; Type: DEFAULT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.member ALTER COLUMN id SET DEFAULT nextval('public.member_id_seq'::regclass);


--
-- TOC entry 4895 (class 2604 OID 16971)
-- Name: member_role id; Type: DEFAULT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.member_role ALTER COLUMN id SET DEFAULT nextval('public.member_role_id_seq'::regclass);


--
-- TOC entry 4896 (class 2604 OID 16972)
-- Name: product id; Type: DEFAULT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.product ALTER COLUMN id SET DEFAULT nextval('public.product_id_seq'::regclass);


--
-- TOC entry 4901 (class 2604 OID 41641)
-- Name: review id; Type: DEFAULT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.review ALTER COLUMN id SET DEFAULT nextval('public.review_id_seq'::regclass);


--
-- TOC entry 4899 (class 2604 OID 16973)
-- Name: sale_order id; Type: DEFAULT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.sale_order ALTER COLUMN id SET DEFAULT nextval('public.sale_order_id_seq'::regclass);


--
-- TOC entry 4900 (class 2604 OID 16974)
-- Name: sale_order_item id; Type: DEFAULT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.sale_order_item ALTER COLUMN id SET DEFAULT nextval('public.sale_order_item_id_seq'::regclass);


--
-- TOC entry 4929 (class 2606 OID 41685)
-- Name: comment comment_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.comment
    ADD CONSTRAINT comment_pkey PRIMARY KEY (id);


--
-- TOC entry 4910 (class 2606 OID 16976)
-- Name: member member_email_key; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.member
    ADD CONSTRAINT member_email_key UNIQUE (email);


--
-- TOC entry 4912 (class 2606 OID 16978)
-- Name: member member_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.member
    ADD CONSTRAINT member_pkey PRIMARY KEY (id);


--
-- TOC entry 4916 (class 2606 OID 16980)
-- Name: member_role member_role_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.member_role
    ADD CONSTRAINT member_role_pkey PRIMARY KEY (id);


--
-- TOC entry 4914 (class 2606 OID 16982)
-- Name: member member_username_key; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.member
    ADD CONSTRAINT member_username_key UNIQUE (username);


--
-- TOC entry 4918 (class 2606 OID 16984)
-- Name: product product_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.product
    ADD CONSTRAINT product_pkey PRIMARY KEY (id);


--
-- TOC entry 4925 (class 2606 OID 41654)
-- Name: review review_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.review
    ADD CONSTRAINT review_pkey PRIMARY KEY (id);


--
-- TOC entry 4922 (class 2606 OID 16986)
-- Name: sale_order_item sale_order_item_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.sale_order_item
    ADD CONSTRAINT sale_order_item_pkey PRIMARY KEY (id);


--
-- TOC entry 4920 (class 2606 OID 16988)
-- Name: sale_order sale_order_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.sale_order
    ADD CONSTRAINT sale_order_pkey PRIMARY KEY (id);


--
-- TOC entry 4927 (class 2606 OID 41656)
-- Name: review uq_review_member_product; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.review
    ADD CONSTRAINT uq_review_member_product UNIQUE (member_id, product_id);


--
-- TOC entry 4930 (class 1259 OID 41702)
-- Name: idx_comment_parent; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX idx_comment_parent ON public.comment USING btree (parent_comment_id);


--
-- TOC entry 4931 (class 1259 OID 41701)
-- Name: idx_comment_review; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX idx_comment_review ON public.comment USING btree (review_id);


--
-- TOC entry 4923 (class 1259 OID 41667)
-- Name: idx_review_product; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX idx_review_product ON public.review USING btree (product_id);


--
-- TOC entry 4938 (class 2606 OID 41691)
-- Name: comment fk_comment_member; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.comment
    ADD CONSTRAINT fk_comment_member FOREIGN KEY (member_id) REFERENCES public.member(id);


--
-- TOC entry 4939 (class 2606 OID 41696)
-- Name: comment fk_comment_parent; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.comment
    ADD CONSTRAINT fk_comment_parent FOREIGN KEY (parent_comment_id) REFERENCES public.comment(id);


--
-- TOC entry 4940 (class 2606 OID 41686)
-- Name: comment fk_comment_review; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.comment
    ADD CONSTRAINT fk_comment_review FOREIGN KEY (review_id) REFERENCES public.review(id) ON DELETE CASCADE;


--
-- TOC entry 4932 (class 2606 OID 16989)
-- Name: member fk_member_role_id; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.member
    ADD CONSTRAINT fk_member_role_id FOREIGN KEY (role) REFERENCES public.member_role(id);


--
-- TOC entry 4936 (class 2606 OID 41657)
-- Name: review fk_review_member; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.review
    ADD CONSTRAINT fk_review_member FOREIGN KEY (member_id) REFERENCES public.member(id);


--
-- TOC entry 4937 (class 2606 OID 41662)
-- Name: review fk_review_product; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.review
    ADD CONSTRAINT fk_review_product FOREIGN KEY (product_id) REFERENCES public.product(id);


--
-- TOC entry 4934 (class 2606 OID 16994)
-- Name: sale_order_item fk_sale_order_item_product; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.sale_order_item
    ADD CONSTRAINT fk_sale_order_item_product FOREIGN KEY (product_id) REFERENCES public.product(id);


--
-- TOC entry 4935 (class 2606 OID 16999)
-- Name: sale_order_item fk_sale_order_item_sale_order; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.sale_order_item
    ADD CONSTRAINT fk_sale_order_item_sale_order FOREIGN KEY (sale_order_id) REFERENCES public.sale_order(id);


--
-- TOC entry 4933 (class 2606 OID 17004)
-- Name: sale_order fk_sale_order_member; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.sale_order
    ADD CONSTRAINT fk_sale_order_member FOREIGN KEY (member_id) REFERENCES public.member(id);


-- Completed on 2026-12-30 14:11:41

--
-- PostgreSQL database dump complete
--

\unrestrict bwRFnKSrtHznKY0nFVuiFhWyUhsZeOG4T63dZ0C1mtjRRqaMBJ66x3rfM03Qryx

