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
