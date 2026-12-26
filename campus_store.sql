-- ============================================================================
-- CE-403 Database Administration Final Project
-- File: campus_store.sql (Parts 2 through 10)
-- Target DBMS: PostgreSQL 16 on pg-primary (Ubuntu 24.04 LTS)
-- Execution: sudo -u postgres psql -v ON_ERROR_STOP=1 -a -f campus_store.sql
-- ============================================================================

-- ============================================================================
-- PART 2: DATABASE CREATION & RELATIONAL SCHEMA DESIGN (3NF)
-- ============================================================================
-- Normalized 3NF schema for the University Campus Store:
--   * customers   (1) ----< (N) orders
--   * categories  (1) ----< (N) products
--   * orders      (1) ----< (N) order_items >---- (1) products
--     (order_items is the associative entity resolving orders <-> products M:N)
--   * products    (1) ----< (N) price_log (price change audit history for Part 6)

DROP DATABASE IF EXISTS campus_store;
CREATE DATABASE campus_store;

\c campus_store

SET client_min_messages TO NOTICE;

-- ============================================================================
-- PART 3: TABLE DEFINITIONS (DDL), SEED DATA, UPDATE & DELETE OPERATIONS
-- ============================================================================

-- 1. Customers table
CREATE TABLE customers (
    customer_id SERIAL PRIMARY KEY,
    full_name   VARCHAR(100) NOT NULL,
    email       VARCHAR(150) NOT NULL UNIQUE,
    department  VARCHAR(80)  NOT NULL,
    created_at  TIMESTAMP    NOT NULL DEFAULT CURRENT_TIMESTAMP
);

-- 2. Categories table
CREATE TABLE categories (
    category_id SERIAL PRIMARY KEY,
    name        VARCHAR(80) NOT NULL UNIQUE,
    description TEXT        NOT NULL
);

-- 3. Products table
CREATE TABLE products (
    product_id  SERIAL PRIMARY KEY,
    category_id INT           NOT NULL REFERENCES categories(category_id) ON DELETE RESTRICT,
    name        VARCHAR(120)  NOT NULL UNIQUE,
    sku         VARCHAR(30)   NOT NULL UNIQUE,
    price       NUMERIC(10,2) NOT NULL CHECK (price > 0),
    stock       INT           NOT NULL DEFAULT 0 CHECK (stock >= 0)
);

-- 4. Orders table
CREATE TABLE orders (
    order_id    SERIAL PRIMARY KEY,
    customer_id INT         NOT NULL REFERENCES customers(customer_id) ON DELETE RESTRICT,
    order_date  TIMESTAMP   NOT NULL DEFAULT CURRENT_TIMESTAMP,
    status      VARCHAR(20) NOT NULL DEFAULT 'completed'
                CHECK (status IN ('pending', 'paid', 'completed', 'cancelled'))
);

-- 5. Order Items junction table (resolves M:N between orders and products)
CREATE TABLE order_items (
    order_item_id SERIAL PRIMARY KEY,
    order_id      INT           NOT NULL REFERENCES orders(order_id) ON DELETE CASCADE,
    product_id    INT           NOT NULL REFERENCES products(product_id) ON DELETE RESTRICT,
    quantity      INT           NOT NULL CHECK (quantity > 0),
    unit_price    NUMERIC(10,2) NOT NULL CHECK (unit_price > 0),
    CONSTRAINT uq_order_product UNIQUE (order_id, product_id)
);

-- 6. Price Audit Log table (populated automatically by Part 6 trigger)
CREATE TABLE price_log (
    log_id      SERIAL PRIMARY KEY,
    product_id  INT           NOT NULL REFERENCES products(product_id) ON DELETE CASCADE,
    old_price   NUMERIC(10,2) NOT NULL CHECK (old_price > 0),
    new_price   NUMERIC(10,2) NOT NULL CHECK (new_price > 0),
    changed_at  TIMESTAMP     NOT NULL DEFAULT CURRENT_TIMESTAMP
);

-- ----------------------------------------------------------------------------
-- Seed Data: 12 Customers (Customers 11 and 12 intentionally have ZERO orders)
-- ----------------------------------------------------------------------------
INSERT INTO customers (full_name, email, department, created_at) VALUES
    ('Nihat Ismayilzade',   'nihat.ismayilzade@campus.edu.az',   'Computer Engineering',   '2025-09-01 09:15:00'),
    ('Ali Iskandarli',      'ali.iskandarli@campus.edu.az',      'Information Security',   '2025-09-02 10:30:00'),
    ('Ali Abdulov',         'ali.abdulov@campus.edu.az',         'Data Science',           '2025-09-03 11:05:00'),
    ('Alinur Zamanli',      'alinur.zamanli@campus.edu.az',      'Electrical Engineering', '2025-09-04 13:20:00'),
    ('Ibrahim Ramazanzade', 'ibrahim.ramazanzade@campus.edu.az', 'Applied Mathematics',    '2025-09-05 14:45:00'),
    ('Anar Alakbarli',      'anar.alakbarli@campus.edu.az',      'Computer Science',       '2025-09-06 15:10:00'),
    ('Xeyal Alizade',       'xeyal.alizade@campus.edu.az',       'Business Administration','2025-09-07 16:00:00'),
    ('Kanan Guliyev',       'kanan.guliyev@campus.edu.az',       'Mechanical Engineering', '2025-09-08 09:50:00'),
    ('Elmir Ismayilov',     'elmir.ismayilov@campus.edu.az',     'Economics',              '2025-09-09 12:25:00'),
    ('Farid Ismayilov',     'farid.ismayilov@campus.edu.az',     'Computer Engineering',   '2025-09-10 17:40:00'),
    ('Nigar Mammadova',     'nigar.mammadova@campus.edu.az',     'Architecture',           '2025-09-12 10:00:00'),
    ('Tural Hasanli',       'tural.hasanli@campus.edu.az',       'Physics',                '2025-09-14 11:30:00');

-- ----------------------------------------------------------------------------
-- Seed Data: 5 Categories
-- ----------------------------------------------------------------------------
INSERT INTO categories (name, description) VALUES
    ('Textbooks & Coursepacks',   'Core engineering, mathematics, and computer science textbooks'),
    ('Electronics & Accessories', 'Laptop chargers, USB-C hubs, mice, and study hardware'),
    ('Stationery & Lab Supplies', 'Engineering notebooks, calculators, and electronics lab kits'),
    ('Campus Apparel',            'Official university hoodies, department shirts, and outerwear'),
    ('Drinkware & Everyday Gear', 'Insulated tumblers, backpacks, and ceramic university mugs');

-- ----------------------------------------------------------------------------
-- Seed Data: 15 Products (3 per category)
-- ----------------------------------------------------------------------------
INSERT INTO products (category_id, name, sku, price, stock) VALUES
    (1, 'Database System Concepts (7th Ed.)',     'BOOK-DBMS-07',  89.00,  35),
    (1, 'Operating Systems: Three Easy Pieces',   'BOOK-OSTEP-01', 54.00,  40),
    (1, 'Discrete Mathematics Problem Workbook',  'BOOK-DMATH-02', 29.50,  60),
    (2, 'USB-C 7-in-1 Multiport Hub',             'TECH-USBC-01',  39.90,  22),
    (2, 'Wireless Ergonomic Campus Mouse',        'TECH-MOUSE-02', 24.50,  50),
    (2, '65W GaN Fast Laptop Charger',            'TECH-GAN65-03', 48.00,  30),
    (3, 'Engineering Grid Notebook (A4)',         'STAT-GRID-01',   8.50, 150),
    (3, 'Scientific Calculator FX-991CW',         'STAT-CALC-02',  32.00,  45),
    (3, 'Digital Breadboard & Jumper Kit',        'STAT-LABK-03',  19.00,  20),
    (4, 'University Embroidered Hoodie',          'APPR-HOOD-01',  58.00,  42),
    (4, 'CE Department Crewneck Tee',             'APPR-CTEE-02',  22.00,  85),
    (4, 'All-Weather Campus Windbreaker',         'APPR-WIND-03',  74.00,  18),
    (5, 'Insulated Steel Campus Tumbler (500ml)', 'GEAR-TUMB-01',  21.00,  70),
    (5, 'Padded 16-inch Laptop Backpack',         'GEAR-PACK-02',  68.00,  24),
    (5, 'Ceramic University Crest Mug',           'GEAR-CMUG-03',  12.50,  95);

-- ----------------------------------------------------------------------------
-- Seed Data: 20 Orders (across customers 1..10; customers 11 & 12 have 0)
-- ----------------------------------------------------------------------------
INSERT INTO orders (customer_id, order_date, status) VALUES
    (1,  '2025-09-15 10:12:00', 'completed'),
    (2,  '2025-09-16 14:20:00', 'completed'),
    (3,  '2025-09-18 09:45:00', 'completed'),
    (4,  '2025-09-20 16:05:00', 'completed'),
    (5,  '2025-09-22 11:30:00', 'completed'),
    (6,  '2025-09-25 13:15:00', 'completed'),
    (7,  '2025-09-28 15:50:00', 'completed'),
    (8,  '2025-10-01 10:00:00', 'completed'),
    (9,  '2025-10-03 12:40:00', 'completed'),
    (10, '2025-10-06 17:10:00', 'completed'),
    (1,  '2025-10-10 09:30:00', 'completed'),
    (2,  '2025-10-14 14:00:00', 'completed'),
    (3,  '2025-10-18 11:20:00', 'paid'),
    (4,  '2025-10-21 16:45:00', 'completed'),
    (5,  '2025-10-25 10:55:00', 'completed'),
    (6,  '2025-10-29 13:35:00', 'paid'),
    (7,  '2025-11-02 15:15:00', 'completed'),
    (8,  '2025-11-06 11:05:00', 'completed'),
    (9,  '2025-11-10 14:50:00', 'paid'),
    (10, '2025-11-14 16:30:00', 'pending');

-- ----------------------------------------------------------------------------
-- Seed Data: 46 Order Items (45 core items + 1 erroneous item removed below)
-- ----------------------------------------------------------------------------
INSERT INTO order_items (order_id, product_id, quantity, unit_price) VALUES
    -- Order 1 (3 items)
    (1,  1,  1, 89.00),
    (1,  7,  2,  8.50),
    (1,  13, 1, 21.00),
    -- Order 2 (2 items)
    (2,  2,  1, 54.00),
    (2,  5,  1, 24.50),
    -- Order 3 (3 items)
    (3,  4,  1, 39.90),
    (3,  7,  3,  8.50),
    (3,  11, 2, 22.00),
    -- Order 4 (2 items)
    (4,  10, 1, 58.00),
    (4,  15, 2, 12.50),
    -- Order 5 (2 items)
    (5,  8,  1, 32.00),
    (5,  9,  1, 19.00),
    -- Order 6 (2 items)
    (6,  14, 1, 68.00),
    (6,  6,  1, 48.00),
    -- Order 7 (2 items)
    (7,  3,  1, 29.50),
    (7,  7,  2,  8.50),
    -- Order 8 (2 items)
    (8,  12, 1, 74.00),
    (8,  11, 1, 22.00),
    -- Order 9 (3 items)
    (9,  1,  1, 89.00),
    (9,  4,  1, 39.90),
    (9,  15, 1, 12.50),
    -- Order 10 (3 items)
    (10, 2,  1, 54.00),
    (10, 8,  1, 32.00),
    (10, 13, 2, 21.00),
    -- Order 11 (2 items)
    (11, 10, 1, 58.00),
    (11, 14, 1, 68.00),
    -- Order 12 (2 items)
    (12, 6,  1, 48.00),
    (12, 9,  2, 19.00),
    -- Order 13 (2 items)
    (13, 1,  1, 89.00),
    (13, 3,  2, 29.50),
    -- Order 14 (3 items)
    (14, 4,  1, 39.90),
    (14, 5,  2, 24.50),
    (14, 7,  1,  8.50),
    -- Order 15 (2 items)
    (15, 12, 1, 74.00),
    (15, 13, 1, 21.00),
    -- Order 16 (2 items)
    (16, 2,  1, 54.00),
    (16, 11, 2, 22.00),
    -- Order 17 (2 items)
    (17, 6,  1, 48.00),
    (17, 8,  1, 32.00),
    -- Order 18 (2 items)
    (18, 10, 1, 58.00),
    (18, 15, 1, 12.50),
    -- Order 19 (2 items)
    (19, 3,  1, 29.50),
    (19, 9,  1, 19.00),
    -- Order 20 (2 core items + 1 mistakenly added item to demonstrate DELETE)
    (20, 14, 1, 68.00),
    (20, 5,  1, 24.50),
    (20, 15, 1, 12.50);

-- ----------------------------------------------------------------------------
-- Demonstrate UPDATE: Restock USB-C 7-in-1 Multiport Hub (+15 units)
-- ----------------------------------------------------------------------------
UPDATE products
SET stock = stock + 15
WHERE sku = 'TECH-USBC-01'
RETURNING product_id, sku, name, price, stock AS updated_stock;

-- ----------------------------------------------------------------------------
-- Demonstrate DELETE: Remove accidental mug line item from pending Order #20
-- (Leaves 12 customers, 5 categories, 15 products, 20 orders, 45 order_items)
-- ----------------------------------------------------------------------------
DELETE FROM order_items
WHERE order_id = 20 AND product_id = 15
RETURNING order_item_id, order_id, product_id, quantity, unit_price;

-- Verify Part 3 row counts after UPDATE and DELETE
SELECT
    (SELECT COUNT(*) FROM customers)   AS customers_count,
    (SELECT COUNT(*) FROM categories)  AS categories_count,
    (SELECT COUNT(*) FROM products)    AS products_count,
    (SELECT COUNT(*) FROM orders)      AS orders_count,
    (SELECT COUNT(*) FROM order_items) AS order_items_count;


-- ============================================================================
-- PART 4: 10 STORE MANAGER QUERIES
-- ============================================================================

-- Query 1: Filter products with WHERE + BETWEEN, sorted with ORDER BY
SELECT product_id, sku, name, price, stock
FROM products
WHERE price BETWEEN 20.00 AND 55.00
  AND stock >= 30
ORDER BY price DESC, name ASC;

-- Query 2: List orders with customer names (INNER JOIN)
SELECT
    o.order_id,
    c.full_name AS customer_name,
    c.department,
    o.order_date,
    o.status
FROM orders o
INNER JOIN customers c ON o.customer_id = c.customer_id
ORDER BY o.order_date DESC, o.order_id DESC;

-- Query 3: Find customers who have never ordered anything (LEFT JOIN)
SELECT
    c.customer_id,
    c.full_name,
    c.email,
    c.department
FROM customers c
LEFT JOIN orders o ON c.customer_id = o.customer_id
WHERE o.order_id IS NULL
ORDER BY c.customer_id;

-- Query 4: Find products more expensive than the average price (Subquery)
SELECT
    p.product_id,
    p.sku,
    p.name,
    p.price,
    ROUND((SELECT AVG(price) FROM products), 2) AS avg_catalog_price
FROM products p
WHERE p.price > (SELECT AVG(price) FROM products)
ORDER BY p.price DESC;

-- Query 5: Show total spending per customer (CTE with WITH)
WITH customer_spending AS (
    SELECT
        o.customer_id,
        COUNT(DISTINCT o.order_id)     AS order_count,
        SUM(oi.quantity * oi.unit_price) AS total_spent
    FROM orders o
    INNER JOIN order_items oi ON o.order_id = oi.order_id
    WHERE o.status <> 'cancelled'
    GROUP BY o.customer_id
)
SELECT
    c.customer_id,
    c.full_name,
    c.department,
    COALESCE(cs.order_count, 0)    AS order_count,
    COALESCE(cs.total_spent, 0.00) AS total_spent
FROM customers c
LEFT JOIN customer_spending cs ON c.customer_id = cs.customer_id
ORDER BY total_spent DESC, c.customer_id ASC;

-- Query 6: Combine low-stock products (< 25) and premium products (>= 65.00) with UNION
SELECT product_id, sku, name, price, stock
FROM products
WHERE stock < 25
UNION
SELECT product_id, sku, name, price, stock
FROM products
WHERE price >= 65.00
ORDER BY price DESC, product_id ASC;

-- Query 7: Categories whose total sales exceed $300.00 (GROUP BY + HAVING)
SELECT
    cat.category_id,
    cat.name                         AS category_name,
    SUM(oi.quantity)                 AS total_units_sold,
    SUM(oi.quantity * oi.unit_price) AS total_category_sales
FROM categories cat
INNER JOIN products p     ON cat.category_id = p.category_id
INNER JOIN order_items oi ON p.product_id = oi.product_id
GROUP BY cat.category_id, cat.name
HAVING SUM(oi.quantity * oi.unit_price) > 300.00
ORDER BY total_category_sales DESC;

-- Query 8: Store-wide order summary using COUNT, SUM, AVG, MIN, and MAX
WITH order_totals AS (
    SELECT
        o.order_id,
        SUM(oi.quantity * oi.unit_price) AS order_total
    FROM orders o
    INNER JOIN order_items oi ON o.order_id = oi.order_id
    GROUP BY o.order_id
)
SELECT
    COUNT(order_id)             AS total_orders,
    SUM(order_total)            AS total_revenue,
    ROUND(AVG(order_total), 2)  AS avg_order_value,
    MIN(order_total)            AS min_order_value,
    MAX(order_total)            AS max_order_value
FROM order_totals;

-- Query 9: Rank products by sales inside each category (DENSE_RANK + PARTITION BY)
WITH product_sales AS (
    SELECT
        cat.name                                     AS category_name,
        p.name                                       AS product_name,
        COALESCE(SUM(oi.quantity), 0)                AS units_sold,
        COALESCE(SUM(oi.quantity * oi.unit_price), 0.00) AS product_revenue
    FROM products p
    INNER JOIN categories cat ON p.category_id = cat.category_id
    LEFT JOIN order_items oi  ON p.product_id = oi.product_id
    GROUP BY cat.name, p.product_id, p.name
)
SELECT
    category_name,
    product_name,
    units_sold,
    product_revenue,
    DENSE_RANK() OVER (
        PARTITION BY category_name
        ORDER BY product_revenue DESC
    ) AS category_sales_rank
FROM product_sales
ORDER BY category_name ASC, category_sales_rank ASC, product_name ASC;

-- Query 10: Each ordering customer's most recent order (ROW_NUMBER)
WITH latest_customer_orders AS (
    SELECT
        c.customer_id,
        c.full_name,
        o.order_id,
        o.order_date,
        o.status,
        ROW_NUMBER() OVER (
            PARTITION BY c.customer_id
            ORDER BY o.order_date DESC, o.order_id DESC
        ) AS row_num
    FROM customers c
    INNER JOIN orders o ON c.customer_id = o.customer_id
)
SELECT
    customer_id,
    full_name,
    order_id   AS most_recent_order_id,
    order_date AS most_recent_order_date,
    status
FROM latest_customer_orders
WHERE row_num = 1
ORDER BY most_recent_order_date DESC, customer_id ASC;


-- ============================================================================
-- PART 5: INDEXING & EXPLAIN ANALYZE PERFORMANCE BENCHMARK
-- ============================================================================

-- Insert 20,000 synthetic historical orders (2023-2024) across active customers 1..10
-- (Customers 11 and 12 remain at zero orders)
INSERT INTO orders (customer_id, order_date, status)
SELECT
    ((g - 1) % 10) + 1 AS customer_id,
    TIMESTAMP '2023-01-01 08:00:00' + (g * INTERVAL '52 minutes') AS order_date,
    CASE WHEN g % 20 = 0 THEN 'paid' ELSE 'completed' END AS status
FROM generate_series(1, 20000) AS g;

-- Update planner statistics before running baseline EXPLAIN ANALYZE
ANALYZE orders;

-- Baseline EXPLAIN ANALYZE BEFORE index (selective 1-day date window -> Seq Scan)
EXPLAIN ANALYZE
SELECT order_id, customer_id, order_date, status
FROM orders
WHERE order_date BETWEEN TIMESTAMP '2024-05-15 00:00:00'
                     AND TIMESTAMP '2024-05-15 23:59:59';

-- Create B-Tree index on orders(order_date) and refresh planner statistics
CREATE INDEX idx_orders_order_date ON orders (order_date);
ANALYZE orders;

-- Optimized EXPLAIN ANALYZE AFTER index (exact same query -> Index Scan)
EXPLAIN ANALYZE
SELECT order_id, customer_id, order_date, status
FROM orders
WHERE order_date BETWEEN TIMESTAMP '2024-05-15 00:00:00'
                     AND TIMESTAMP '2024-05-15 23:59:59';


-- ============================================================================
-- PART 6: FUNCTIONS, STORED PROCEDURES & TRIGGERS
-- ============================================================================

-- 1. Function: get_customer_total(p_customer_id INT)
CREATE OR REPLACE FUNCTION get_customer_total(p_customer_id INT)
RETURNS NUMERIC(12,2)
LANGUAGE plpgsql
AS $$
DECLARE
    v_total NUMERIC(12,2);
BEGIN
    SELECT COALESCE(SUM(oi.quantity * oi.unit_price), 0.00)
    INTO v_total
    FROM orders o
    INNER JOIN order_items oi ON o.order_id = oi.order_id
    WHERE o.customer_id = p_customer_id
      AND o.status <> 'cancelled';

    RETURN v_total;
END;
$$;

-- Test get_customer_total() on active customers and a zero-order customer
SELECT
    customer_id,
    full_name,
    get_customer_total(customer_id) AS total_spent
FROM customers
WHERE customer_id IN (1, 3, 10, 11)
ORDER BY customer_id;

-- 2. Trigger: Automatically decrement products.stock AFTER INSERT on order_items
CREATE OR REPLACE FUNCTION fn_decrement_product_stock()
RETURNS TRIGGER
LANGUAGE plpgsql
AS $$
BEGIN
    UPDATE products
    SET stock = stock - NEW.quantity
    WHERE product_id = NEW.product_id;

    IF NOT FOUND THEN
        RAISE EXCEPTION 'Product ID % does not exist', NEW.product_id;
    END IF;

    RETURN NEW;
END;
$$;

CREATE TRIGGER trg_after_order_item_insert
AFTER INSERT ON order_items
FOR EACH ROW
EXECUTE FUNCTION fn_decrement_product_stock();

-- 3. Stored Procedure: place_order(...)
-- Creates an order and inserts line items; relies strictly on
-- trg_after_order_item_insert to decrement stock (never decrements twice).
CREATE OR REPLACE PROCEDURE place_order(
    p_customer_id INT,
    p_product_ids INT[],
    p_quantities  INT[]
)
LANGUAGE plpgsql
AS $$
DECLARE
    v_order_id   INT;
    v_item_count INT;
    v_unit_price NUMERIC(10,2);
    i            INT;
BEGIN
    v_item_count := COALESCE(array_length(p_product_ids, 1), 0);

    IF v_item_count = 0 OR v_item_count <> COALESCE(array_length(p_quantities, 1), 0) THEN
        RAISE EXCEPTION 'p_product_ids and p_quantities must be non-empty arrays of equal length';
    END IF;

    INSERT INTO orders (customer_id, order_date, status)
    VALUES (p_customer_id, CURRENT_TIMESTAMP, 'paid')
    RETURNING order_id INTO v_order_id;

    FOR i IN 1..v_item_count LOOP
        SELECT price
        INTO v_unit_price
        FROM products
        WHERE product_id = p_product_ids[i];

        IF NOT FOUND THEN
            RAISE EXCEPTION 'Product ID % not found', p_product_ids[i];
        END IF;

        INSERT INTO order_items (order_id, product_id, quantity, unit_price)
        VALUES (v_order_id, p_product_ids[i], p_quantities[i], v_unit_price);
    END LOOP;

    RAISE NOTICE 'Order % created for customer % (% line items)', v_order_id, p_customer_id, v_item_count;
END;
$$;

-- Show stock of products 1 and 6 BEFORE calling place_order
SELECT product_id, sku, name, price, stock AS stock_before_order
FROM products
WHERE product_id IN (1, 6)
ORDER BY product_id;

-- Place a new multi-item order for Customer 1: 2x Product 1, 3x Product 6
CALL place_order(1, ARRAY[1, 6], ARRAY[2, 3]);

-- Show stock of products 1 and 6 AFTER calling place_order (decremented by 2 and 3)
SELECT product_id, sku, name, price, stock AS stock_after_order
FROM products
WHERE product_id IN (1, 6)
ORDER BY product_id;

-- Verify the newly inserted order, its line items, and updated customer total
SELECT o.order_id, o.customer_id, o.status, oi.product_id, oi.quantity, oi.unit_price
FROM orders o
INNER JOIN order_items oi ON o.order_id = oi.order_id
WHERE o.order_id = (SELECT MAX(order_id) FROM orders)
ORDER BY oi.order_item_id;

SELECT get_customer_total(1) AS customer_1_new_total;

-- 4. Audit Trigger: Log price changes on products into price_log
CREATE OR REPLACE FUNCTION fn_audit_product_price()
RETURNS TRIGGER
LANGUAGE plpgsql
AS $$
BEGIN
    IF OLD.price IS DISTINCT FROM NEW.price THEN
        INSERT INTO price_log (product_id, old_price, new_price, changed_at)
        VALUES (NEW.product_id, OLD.price, NEW.price, CURRENT_TIMESTAMP);
    END IF;
    RETURN NEW;
END;
$$;

CREATE TRIGGER trg_after_product_price_update
AFTER UPDATE OF price ON products
FOR EACH ROW
EXECUTE FUNCTION fn_audit_product_price();

-- Test audit trigger by updating prices on two products and querying price_log
UPDATE products
SET price = 94.50
WHERE sku = 'BOOK-DBMS-07'
RETURNING product_id, sku, name, price AS updated_price;

UPDATE products
SET price = 42.90
WHERE sku = 'TECH-USBC-01'
RETURNING product_id, sku, name, price AS updated_price;

SELECT
    pl.log_id,
    pl.product_id,
    p.sku,
    p.name AS product_name,
    pl.old_price,
    pl.new_price,
    pl.changed_at
FROM price_log pl
INNER JOIN products p ON pl.product_id = p.product_id
ORDER BY pl.log_id;


-- ============================================================================
-- PART 7: TRANSACTIONS, CONCURRENCY & VIEWS
-- ============================================================================
-- Note: trg_after_order_item_insert automatically decrements products.stock
-- whenever a row is inserted into order_items, so stock is never manually
-- subtracted a second time inside transactions.

-- ----------------------------------------------------------------------------
-- 7.1 Successful Transaction (BEGIN ... COMMIT)
-- ----------------------------------------------------------------------------
-- Check Product 2 stock and total order/item counts BEFORE transaction
SELECT
    p.product_id,
    p.sku,
    p.name,
    p.price,
    p.stock AS stock_before_commit,
    (SELECT COUNT(*) FROM orders)      AS orders_before,
    (SELECT COUNT(*) FROM order_items) AS order_items_before
FROM products p
WHERE p.product_id = 2;

BEGIN;

INSERT INTO orders (customer_id, order_date, status)
VALUES (2, '2025-12-01 10:15:00', 'completed');

INSERT INTO order_items (order_id, product_id, quantity, unit_price)
VALUES (currval(pg_get_serial_sequence('orders', 'order_id')), 2, 2, 54.00);

COMMIT;

-- Verify both the new order and decremented stock (-2) persisted AFTER COMMIT
SELECT
    p.product_id,
    p.sku,
    p.name,
    p.stock AS stock_after_commit,
    (SELECT COUNT(*) FROM orders)      AS orders_after,
    (SELECT COUNT(*) FROM order_items) AS order_items_after
FROM products p
WHERE p.product_id = 2;

SELECT o.order_id, o.customer_id, o.order_date, o.status, oi.product_id, oi.quantity, oi.unit_price
FROM orders o
INNER JOIN order_items oi ON o.order_id = oi.order_id
WHERE o.order_id = (SELECT MAX(order_id) FROM orders);

-- ----------------------------------------------------------------------------
-- 7.2 Failed / Rolled-Back Transaction (Insufficient Stock -> CHECK violation)
-- ----------------------------------------------------------------------------
-- Check Product 12 stock (18 units) and order/item counts BEFORE failed attempt
SELECT
    p.product_id,
    p.sku,
    p.name,
    p.stock AS stock_before_failed_tx,
    (SELECT COUNT(*) FROM orders)      AS orders_before_failed_tx,
    (SELECT COUNT(*) FROM order_items) AS items_before_failed_tx
FROM products p
WHERE p.product_id = 12;

-- Temporarily allow psql to continue past the expected CHECK (stock >= 0) error
\set ON_ERROR_STOP off

BEGIN;

INSERT INTO orders (customer_id, order_date, status)
VALUES (3, '2025-12-02 11:00:00', 'pending');

-- Requesting 50 windbreakers when only 18 are in stock triggers CHECK (stock >= 0)
INSERT INTO order_items (order_id, product_id, quantity, unit_price)
VALUES (currval(pg_get_serial_sequence('orders', 'order_id')), 12, 50, 74.00);

ROLLBACK;

\set ON_ERROR_STOP on

-- Prove NEITHER order count NOR Product 12 stock changed after ROLLBACK
SELECT
    p.product_id,
    p.sku,
    p.name,
    p.stock AS stock_after_rollback,
    (SELECT COUNT(*) FROM orders)      AS orders_after_rollback,
    (SELECT COUNT(*) FROM order_items) AS items_after_rollback
FROM products p
WHERE p.product_id = 12;

-- ----------------------------------------------------------------------------
-- 7.3 SAVEPOINT Demonstration (Partial Rollback Inside a Transaction)
-- ----------------------------------------------------------------------------
-- Check stock of Product 13 (Tumbler) and Product 15 (Mug) BEFORE transaction
SELECT product_id, sku, name, stock AS stock_before_savepoint_tx
FROM products
WHERE product_id IN (13, 15)
ORDER BY product_id;

BEGIN;

-- Valid pre-savepoint order + line item (3x Product 13 -> stock 70 -> 67)
INSERT INTO orders (customer_id, order_date, status)
VALUES (4, '2025-12-03 14:30:00', 'paid');

INSERT INTO order_items (order_id, product_id, quantity, unit_price)
VALUES (currval(pg_get_serial_sequence('orders', 'order_id')), 13, 3, 21.00);

SAVEPOINT sp1;

-- Tentative post-savepoint line item (5x Product 15 -> stock temporarily 95 -> 90)
INSERT INTO order_items (order_id, product_id, quantity, unit_price)
VALUES (currval(pg_get_serial_sequence('orders', 'order_id')), 15, 5, 12.50);

-- Inspect uncommitted in-transaction stock of both products prior to partial rollback
SELECT product_id, sku, stock AS stock_inside_tx_before_rollback_to_sp1
FROM products
WHERE product_id IN (13, 15)
ORDER BY product_id;

-- Roll back ONLY the post-savepoint change while keeping the pre-savepoint item
ROLLBACK TO SAVEPOINT sp1;

COMMIT;

-- Prove ONLY the pre-savepoint change (Product 13: -3) persisted after COMMIT
SELECT product_id, sku, name, stock AS stock_after_savepoint_commit
FROM products
WHERE product_id IN (13, 15)
ORDER BY product_id;

SELECT o.order_id, o.customer_id, o.status, oi.product_id, oi.quantity, oi.unit_price
FROM orders o
INNER JOIN order_items oi ON o.order_id = oi.order_id
WHERE o.order_id = (SELECT MAX(order_id) FROM orders);

-- ----------------------------------------------------------------------------
-- 7.4 Concurrency Reference (Executed across Two Concurrent psql Sessions)
-- Full interleaved two-session logs: logs/part7_concurrency.txt
-- Live side-by-side tmux launcher:   scripts/concurrency_demo.sh
-- ----------------------------------------------------------------------------
-- [Scenario 1: Default READ COMMITTED -> Non-Repeatable Read Occurs]
--   Session A: BEGIN;
--   Session A: SELECT product_id, sku, price FROM products WHERE product_id = 5; -- sees 24.50
--   Session B: BEGIN; UPDATE products SET price = 27.50 WHERE product_id = 5; COMMIT;
--   Session A: SELECT product_id, sku, price FROM products WHERE product_id = 5; -- sees 27.50 (changed!)
--   Session A: COMMIT;
--
-- [Scenario 2: REPEATABLE READ -> Non-Repeatable Read Prevented]
--   Session A: BEGIN ISOLATION LEVEL REPEATABLE READ;
--   Session A: SELECT product_id, sku, price FROM products WHERE product_id = 5; -- sees 27.50
--   Session B: BEGIN; UPDATE products SET price = 29.90 WHERE product_id = 5; COMMIT;
--   Session A: SELECT product_id, sku, price FROM products WHERE product_id = 5; -- still sees 27.50!
--   Session A: COMMIT;
--   Session A: SELECT product_id, sku, price FROM products WHERE product_id = 5; -- sees 29.90 post-commit

-- ----------------------------------------------------------------------------
-- 7.5 Regular View (v_order_summary) & Materialized View (mv_monthly_sales)
-- ----------------------------------------------------------------------------

-- Regular View joining orders, customers, and aggregated item totals
CREATE OR REPLACE VIEW v_order_summary AS
SELECT
    o.order_id,
    c.customer_id,
    c.full_name                        AS customer_name,
    c.department,
    o.order_date,
    o.status,
    COUNT(oi.order_item_id)            AS line_items,
    SUM(oi.quantity)                   AS total_units,
    SUM(oi.quantity * oi.unit_price)   AS order_total
FROM orders o
INNER JOIN customers c    ON o.customer_id = c.customer_id
INNER JOIN order_items oi ON o.order_id = oi.order_id
GROUP BY o.order_id, c.customer_id, c.full_name, c.department, o.order_date, o.status;

-- Query v_order_summary (most recent 10 itemized orders)
SELECT *
FROM v_order_summary
ORDER BY order_date DESC, order_id DESC
LIMIT 10;

-- Materialized View aggregating monthly order counts, units sold, and revenue
DROP MATERIALIZED VIEW IF EXISTS mv_monthly_sales;
CREATE MATERIALIZED VIEW mv_monthly_sales AS
SELECT
    DATE_TRUNC('month', o.order_date)::DATE AS sales_month,
    COUNT(DISTINCT o.order_id)              AS order_count,
    SUM(oi.quantity)                        AS total_units_sold,
    SUM(oi.quantity * oi.unit_price)        AS monthly_revenue
FROM orders o
INNER JOIN order_items oi ON o.order_id = oi.order_id
WHERE o.status <> 'cancelled'
GROUP BY DATE_TRUNC('month', o.order_date)::DATE
ORDER BY sales_month;

-- Query initial snapshot stored in mv_monthly_sales
SELECT * FROM mv_monthly_sales ORDER BY sales_month;

-- Insert a new December 2025 order (2x Product 8 @ 32.00 = +64.00 revenue)
BEGIN;
INSERT INTO orders (customer_id, order_date, status)
VALUES (5, '2025-12-15 16:00:00', 'completed');

INSERT INTO order_items (order_id, product_id, quantity, unit_price)
VALUES (currval(pg_get_serial_sequence('orders', 'order_id')), 8, 2, 32.00);
COMMIT;

-- Regular view v_order_summary reflects the new order immediately:
SELECT order_id, customer_name, order_date, line_items, total_units, order_total
FROM v_order_summary
WHERE order_id = (SELECT MAX(order_id) FROM orders);

-- Materialized view mv_monthly_sales does NOT reflect the new order yet (stale):
SELECT * FROM mv_monthly_sales ORDER BY sales_month;

-- Refresh mv_monthly_sales and query again to prove numbers updated (+1 order, +64.00)
REFRESH MATERIALIZED VIEW mv_monthly_sales;

SELECT * FROM mv_monthly_sales ORDER BY sales_month;


-- ============================================================================
-- PART 8: BACKUP, RECOVERY & DATABASE INTEGRITY VERIFICATION
-- ============================================================================
-- Shell backup & recovery commands executed on pg-primary (logged in logs/part7_to_8.txt):
--   1. Custom-format backup:
--        sudo -u postgres pg_dump -Fc -d campus_store -f /tmp/campus_store.dump
--        scp ubuntu@192.168.56.101:/tmp/campus_store.dump ./campus_store.dump
--   2. In-place drop & restore test:
--        sudo -u postgres psql -c "DROP DATABASE campus_store;"
--        sudo -u postgres createdb campus_store
--        sudo -u postgres pg_restore -d campus_store /tmp/campus_store.dump
--   3. Bare-server clean-install snapshot rollback & full rebuild:
--        VBoxManage controlvm pg-primary poweroff
--        VBoxManage snapshot pg-primary restore "clean-install"
--        VBoxManage startvm pg-primary --type=headless
--        scp ./campus_store.dump ubuntu@192.168.56.101:/tmp/campus_store.dump
--        sudo -u postgres createdb campus_store
--        sudo -u postgres pg_restore -d campus_store /tmp/campus_store.dump

-- Baseline / Post-Restore Schema & Row-Count Verification Query
SELECT 'customers'        AS object_name, 'table'             AS object_type, COUNT(*)::BIGINT AS row_count FROM customers
UNION ALL
SELECT 'categories',                      'table',                            COUNT(*)::BIGINT FROM categories
UNION ALL
SELECT 'products',                        'table',                            COUNT(*)::BIGINT FROM products
UNION ALL
SELECT 'orders',                          'table',                            COUNT(*)::BIGINT FROM orders
UNION ALL
SELECT 'order_items',                     'table',                            COUNT(*)::BIGINT FROM order_items
UNION ALL
SELECT 'price_log',                       'table',                            COUNT(*)::BIGINT FROM price_log
UNION ALL
SELECT 'v_order_summary',                 'view',                             COUNT(*)::BIGINT FROM v_order_summary
UNION ALL
SELECT 'mv_monthly_sales',                'materialized_view',                COUNT(*)::BIGINT FROM mv_monthly_sales;

-- Verify triggers, functions/procedures, and custom B-Tree index exist
SELECT tgname AS trigger_name, tgrelid::regclass AS table_name
FROM pg_trigger
WHERE NOT tgisinternal
ORDER BY tgname;

SELECT proname AS routine_name, prokind AS kind
FROM pg_proc
WHERE pronamespace = 'public'::regnamespace
ORDER BY proname;

SELECT indexname, tablename
FROM pg_indexes
WHERE schemaname = 'public' AND indexname = 'idx_orders_order_date';


-- ============================================================================
-- PART 9: STREAMING REPLICATION (pg-primary -> pg-replica) & MANUAL FAILOVER
-- ============================================================================
-- Configuration & CLI Workflow (full logs in logs/part9_replication.txt):
--   1. On pg-primary (192.168.56.101):
--        /etc/postgresql/16/main/postgresql.conf:
--          listen_addresses = '*'
--          wal_level = replica
--          max_wal_senders = 10
--          wal_keep_size = '64MB'
--        /etc/postgresql/16/main/pg_hba.conf:
--          host replication replicator 192.168.56.102/32 scram-sha-256
--        sudo systemctl restart postgresql
--
--   2. On pg-replica (192.168.56.102):
--        sudo systemctl stop postgresql
--        sudo -u postgres rm -rf /var/lib/postgresql/16/main/*
--        sudo -u postgres env PGPASSWORD='Repl1cator_Campus#2026_Pg' \
--          pg_basebackup -h 192.168.56.101 -U replicator \
--          -D /var/lib/postgresql/16/main -Fp -Xs -P -R
--        sudo systemctl start postgresql
--
--   3. Online pre-failover VirtualBox snapshots (on Mac host, pause-and-save online mode):
--        VBoxManage snapshot pg-primary take pre-failover
--        VBoxManage snapshot pg-replica take pre-failover
--
--   4. Manual Failover (shut down primary, promote replica, verify writes):
--        VBoxManage controlvm pg-primary acpipowerbutton
--        -- On pg-replica (192.168.56.102):
--        --   SELECT pg_promote();
--        --   SELECT pg_is_in_recovery();  -- returns f
--        --   INSERT INTO products (category_id, name, sku, price, stock)
--        --   VALUES (5, 'Failover Recovery Commemorative Mug', 'FAILOVER-MUG-01', 15.00, 40);

SET password_encryption = 'scram-sha-256';

DO $$
BEGIN
    IF NOT EXISTS (SELECT 1 FROM pg_roles WHERE rolname = 'replicator') THEN
        CREATE ROLE replicator WITH REPLICATION LOGIN PASSWORD 'Repl1cator_Campus#2026_Pg';
    ELSE
        ALTER ROLE replicator WITH REPLICATION LOGIN PASSWORD 'Repl1cator_Campus#2026_Pg';
    END IF;
END;
$$;

-- Inspect active WAL sender / streaming standby state on pg-primary
SELECT
    pid,
    usename,
    application_name,
    client_addr,
    state,
    sync_state,
    sent_lsn,
    replay_lsn
FROM pg_stat_replication;

-- Confirm primary recovery mode is false (standby returns true prior to pg_promote)
SELECT pg_is_in_recovery();

-- Insert replication verification product on pg-primary (replicates in real time to pg-replica)
INSERT INTO products (category_id, name, sku, price, stock)
VALUES (4, 'Limited Edition Replication Hoodie', 'REPL-HOODIE-01', 64.00, 25)
ON CONFLICT (sku) DO NOTHING
RETURNING product_id, sku, name, price, stock;


-- ============================================================================
-- PART 10: DATABASE SECURITY, LEAST-PRIVILEGE RBAC & SCRAM-SHA-256
-- ============================================================================
-- Host Authentication & TCP Verification Workflow (logs/part10_security.txt):
--   1. /etc/postgresql/16/main/pg_hba.conf:
--        local   all          postgres                          peer
--        local   all          all                               scram-sha-256
--        host    all          all          127.0.0.1/32         scram-sha-256
--        host    all          all          ::1/128              scram-sha-256
--        host    all          all          192.168.56.0/24      scram-sha-256
--        host    replication  replicator   192.168.56.102/32    scram-sha-256
--   2. Reload PostgreSQL: sudo systemctl reload postgresql
--   3. Verify least-privilege access over TCP (-h 127.0.0.1) as cashier_user,
--      analyst_user, and admin_user.

SET password_encryption = 'scram-sha-256';
SHOW password_encryption;

-- Make stock-decrement trigger function SECURITY DEFINER with locked search_path
-- so cashier can insert order_items without direct UPDATE privileges on products
CREATE OR REPLACE FUNCTION fn_decrement_product_stock()
RETURNS TRIGGER
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public, pg_temp
AS $$
BEGIN
    UPDATE products
    SET stock = stock - NEW.quantity
    WHERE product_id = NEW.product_id;

    IF NOT FOUND THEN
        RAISE EXCEPTION 'Product ID % does not exist', NEW.product_id;
    END IF;

    RETURN NEW;
END;
$$;

-- Revoke implicit PUBLIC privileges before granting least-privilege role rights
REVOKE ALL ON DATABASE campus_store FROM PUBLIC;
REVOKE ALL ON SCHEMA public FROM PUBLIC;
REVOKE ALL ON ALL TABLES IN SCHEMA public FROM PUBLIC;
REVOKE ALL ON ALL SEQUENCES IN SCHEMA public FROM PUBLIC;
REVOKE ALL ON ALL ROUTINES IN SCHEMA public FROM PUBLIC;

DO $$
DECLARE
    r TEXT;
BEGIN
    FOREACH r IN ARRAY ARRAY['admin_user', 'cashier_user', 'analyst_user', 'store_admin', 'cashier', 'analyst'] LOOP
        IF EXISTS (SELECT 1 FROM pg_roles WHERE rolname = r) THEN
            EXECUTE format('REVOKE ALL PRIVILEGES ON ALL TABLES IN SCHEMA public FROM %I', r);
            EXECUTE format('REVOKE ALL PRIVILEGES ON ALL SEQUENCES IN SCHEMA public FROM %I', r);
            EXECUTE format('REVOKE ALL PRIVILEGES ON ALL ROUTINES IN SCHEMA public FROM %I', r);
            EXECUTE format('REVOKE ALL PRIVILEGES ON SCHEMA public FROM %I', r);
            EXECUTE format('REVOKE ALL PRIVILEGES ON DATABASE campus_store FROM %I', r);
            EXECUTE format('ALTER DEFAULT PRIVILEGES IN SCHEMA public REVOKE ALL ON TABLES FROM %I', r);
            EXECUTE format('ALTER DEFAULT PRIVILEGES IN SCHEMA public REVOKE ALL ON SEQUENCES FROM %I', r);
            EXECUTE format('ALTER DEFAULT PRIVILEGES IN SCHEMA public REVOKE ALL ON ROUTINES FROM %I', r);
            EXECUTE format('DROP ROLE %I', r);
        END IF;
    END LOOP;
END;
$$;

-- Group Role 1: store_admin (full database, schema, table, sequence, and routine access)
CREATE ROLE store_admin NOLOGIN;
GRANT ALL PRIVILEGES ON DATABASE campus_store TO store_admin;
GRANT ALL PRIVILEGES ON SCHEMA public TO store_admin;
GRANT ALL PRIVILEGES ON ALL TABLES IN SCHEMA public TO store_admin;
GRANT ALL PRIVILEGES ON ALL SEQUENCES IN SCHEMA public TO store_admin;
GRANT ALL PRIVILEGES ON ALL ROUTINES IN SCHEMA public TO store_admin;
ALTER DEFAULT PRIVILEGES IN SCHEMA public GRANT ALL ON TABLES TO store_admin;
ALTER DEFAULT PRIVILEGES IN SCHEMA public GRANT ALL ON SEQUENCES TO store_admin;
ALTER DEFAULT PRIVILEGES IN SCHEMA public GRANT ALL ON ROUTINES TO store_admin;

-- Group Role 2: cashier (SELECT products/orders/order_items; INSERT orders/order_items + sequences)
CREATE ROLE cashier NOLOGIN;
GRANT CONNECT ON DATABASE campus_store TO cashier;
GRANT USAGE ON SCHEMA public TO cashier;
GRANT SELECT ON products, orders, order_items TO cashier;
GRANT INSERT ON orders, order_items TO cashier;
GRANT USAGE, SELECT ON SEQUENCE orders_order_id_seq, order_items_order_item_id_seq TO cashier;

-- Group Role 3: analyst (SELECT ONLY on v_order_summary and mv_monthly_sales)
CREATE ROLE analyst NOLOGIN;
GRANT CONNECT ON DATABASE campus_store TO analyst;
GRANT USAGE ON SCHEMA public TO analyst;
GRANT SELECT ON v_order_summary, mv_monthly_sales TO analyst;

-- Create login users with strong SCRAM-SHA-256 passwords and grant group memberships
CREATE ROLE admin_user   WITH LOGIN PASSWORD 'Adm1n_Campus#2026_Pg';
CREATE ROLE cashier_user WITH LOGIN PASSWORD 'Cash1er_Campus#2026_Pg';
CREATE ROLE analyst_user WITH LOGIN PASSWORD 'Analy5t_Campus#2026_Pg';

GRANT store_admin TO admin_user;
GRANT cashier     TO cashier_user;
GRANT analyst     TO analyst_user;

-- Verify SCRAM-SHA-256 password verifiers in pg_authid
SELECT
    rolname,
    rolcanlogin,
    SPLIT_PART(rolpassword, '$', 1) AS hash_algorithm,
    LEFT(rolpassword, 38) || '...'  AS scram_verifier_preview
FROM pg_authid
WHERE rolname IN ('replicator', 'store_admin', 'cashier', 'analyst', 'admin_user', 'cashier_user', 'analyst_user')
ORDER BY rolcanlogin, rolname;
