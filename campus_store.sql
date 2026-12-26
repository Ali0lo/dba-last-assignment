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
    ('Aysel Aliyeva',     'aysel.aliyeva@campus.edu.az',     'Computer Engineering',   '2025-09-01 09:15:00'),
    ('Murad Mammadov',    'murad.mammadov@campus.edu.az',    'Information Security',   '2025-09-02 10:30:00'),
    ('Leyla Hasanova',    'leyla.hasanova@campus.edu.az',    'Data Science',           '2025-09-03 11:05:00'),
    ('Rashad Guliyev',    'rashad.guliyev@campus.edu.az',    'Electrical Engineering', '2025-09-04 13:20:00'),
    ('Sabina Karimova',   'sabina.karimova@campus.edu.az',   'Applied Mathematics',    '2025-09-05 14:45:00'),
    ('Elvin Huseynov',    'elvin.huseynov@campus.edu.az',    'Computer Science',       '2025-09-06 15:10:00'),
    ('Narmin Rzayeva',    'narmin.rzayeva@campus.edu.az',    'Business Administration','2025-09-07 16:00:00'),
    ('Kamran Babayev',    'kamran.babayev@campus.edu.az',    'Mechanical Engineering', '2025-09-08 09:50:00'),
    ('Gunel Safarova',    'gunel.safarova@campus.edu.az',    'Economics',              '2025-09-09 12:25:00'),
    ('Farid Ismayilov',   'farid.ismayilov@campus.edu.az',   'Computer Engineering',   '2025-09-10 17:40:00'),
    ('Nigar Mammadova',   'nigar.mammadova@campus.edu.az',   'Architecture',           '2025-09-12 10:00:00'),
    ('Tural Hasanli',     'tural.hasanli@campus.edu.az',     'Physics',                '2025-09-14 11:30:00');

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
