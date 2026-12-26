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
