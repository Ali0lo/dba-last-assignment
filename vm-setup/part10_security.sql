-- ============================================================================
-- PART 10: DATABASE SECURITY, LEAST-PRIVILEGE RBAC & SCRAM-SHA-256
-- ============================================================================

-- 1. Enforce SCRAM-SHA-256 password hashing before creating login roles
SET password_encryption = 'scram-sha-256';
SHOW password_encryption;

-- 2. Upgrade stock-decrement trigger function to SECURITY DEFINER with a locked
--    search_path so cashier_user can insert order_items (decrementing stock via
--    the trigger) without having direct UPDATE privileges on products.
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

SELECT proname, prosecdef AS is_security_definer, proconfig
FROM pg_proc
WHERE proname = 'fn_decrement_product_stock';

-- 3. Revoke implicit PUBLIC privileges to establish strict least-privilege baseline
REVOKE ALL ON DATABASE campus_store FROM PUBLIC;
REVOKE ALL ON SCHEMA public FROM PUBLIC;
REVOKE ALL ON ALL TABLES IN SCHEMA public FROM PUBLIC;
REVOKE ALL ON ALL SEQUENCES IN SCHEMA public FROM PUBLIC;
REVOKE ALL ON ALL ROUTINES IN SCHEMA public FROM PUBLIC;

-- Clean up roles if re-run so script is idempotent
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

-- 4. Create three non-login group roles with strict least privilege

-- (a) store_admin: Full access to database, schema, tables, views, sequences, routines
CREATE ROLE store_admin NOLOGIN;
GRANT ALL PRIVILEGES ON DATABASE campus_store TO store_admin;
GRANT ALL PRIVILEGES ON SCHEMA public TO store_admin;
GRANT ALL PRIVILEGES ON ALL TABLES IN SCHEMA public TO store_admin;
GRANT ALL PRIVILEGES ON ALL SEQUENCES IN SCHEMA public TO store_admin;
GRANT ALL PRIVILEGES ON ALL ROUTINES IN SCHEMA public TO store_admin;
ALTER DEFAULT PRIVILEGES IN SCHEMA public GRANT ALL ON TABLES TO store_admin;
ALTER DEFAULT PRIVILEGES IN SCHEMA public GRANT ALL ON SEQUENCES TO store_admin;
ALTER DEFAULT PRIVILEGES IN SCHEMA public GRANT ALL ON ROUTINES TO store_admin;

-- (b) cashier: Point-of-sale access only (read products/orders/order_items, insert orders/order_items)
CREATE ROLE cashier NOLOGIN;
GRANT CONNECT ON DATABASE campus_store TO cashier;
GRANT USAGE ON SCHEMA public TO cashier;
GRANT SELECT ON products, orders, order_items TO cashier;
GRANT INSERT ON orders, order_items TO cashier;
GRANT USAGE, SELECT ON SEQUENCE orders_order_id_seq, order_items_order_item_id_seq TO cashier;

-- (c) analyst: Read-only reporting access strictly on v_order_summary & mv_monthly_sales
CREATE ROLE analyst NOLOGIN;
GRANT CONNECT ON DATABASE campus_store TO analyst;
GRANT USAGE ON SCHEMA public TO analyst;
GRANT SELECT ON v_order_summary, mv_monthly_sales TO analyst;

-- 5. Create login users with strong SCRAM-SHA-256 passwords and assign group roles
CREATE ROLE admin_user   WITH LOGIN PASSWORD 'Adm1n_Campus#2026_Pg';
CREATE ROLE cashier_user WITH LOGIN PASSWORD 'Cash1er_Campus#2026_Pg';
CREATE ROLE analyst_user WITH LOGIN PASSWORD 'Analy5t_Campus#2026_Pg';

GRANT store_admin TO admin_user;
GRANT cashier     TO cashier_user;
GRANT analyst     TO analyst_user;

-- 6. Verify SCRAM-SHA-256 password hashes in pg_authid and role memberships
SELECT
    rolname,
    rolcanlogin,
    SPLIT_PART(rolpassword, '$', 1) AS hash_algorithm,
    LEFT(rolpassword, 38) || '...'  AS scram_verifier_preview
FROM pg_authid
WHERE rolname IN ('store_admin', 'cashier', 'analyst', 'admin_user', 'cashier_user', 'analyst_user')
ORDER BY rolcanlogin, rolname;

SELECT
    g.rolname AS group_role,
    m.rolname AS member_login_user
FROM pg_auth_members am
INNER JOIN pg_roles g ON am.roleid = g.oid
INNER JOIN pg_roles m ON am.member = m.oid
WHERE g.rolname IN ('store_admin', 'cashier', 'analyst')
ORDER BY g.rolname;
