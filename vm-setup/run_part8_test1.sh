#!/usr/bin/env bash
set -euo pipefail

HOST="ubuntu@192.168.56.101"
LOCAL_DUMP="/Users/aliiskandarli/Documents/Coding/Projects/dba_final_task/campus_store.dump"
LOG_FILE="/Users/aliiskandarli/Documents/Coding/Projects/dba_final_task/logs/part7_to_8.txt"

COUNT_SQL="SELECT 'customers' AS object_name, 'table' AS object_type, COUNT(*)::BIGINT AS row_count FROM customers
UNION ALL SELECT 'categories', 'table', COUNT(*)::BIGINT FROM categories
UNION ALL SELECT 'products', 'table', COUNT(*)::BIGINT FROM products
UNION ALL SELECT 'orders', 'table', COUNT(*)::BIGINT FROM orders
UNION ALL SELECT 'order_items', 'table', COUNT(*)::BIGINT FROM order_items
UNION ALL SELECT 'price_log', 'table', COUNT(*)::BIGINT FROM price_log
UNION ALL SELECT 'v_order_summary', 'view', COUNT(*)::BIGINT FROM v_order_summary
UNION ALL SELECT 'mv_monthly_sales', 'materialized_view', COUNT(*)::BIGINT FROM mv_monthly_sales;"

{
  echo ""
  echo "-- ============================================================================"
  echo "-- PART 8: BACKUP, RECOVERY & CLEAN-INSTALL SNAPSHOT REBUILD"
  echo "-- ============================================================================"
  echo ""
  echo "--- [8.1] Create Custom-Format Backup (pg_dump -Fc) & Copy Off-Server ---"
  echo "\$ ssh ${HOST} \"sudo -u postgres pg_dump -Fc -d campus_store -f /tmp/campus_store.dump && ls -lh /tmp/campus_store.dump\""
  ssh "${HOST}" "sudo -u postgres pg_dump -Fc -d campus_store -f /tmp/campus_store.dump && ls -lh /tmp/campus_store.dump"
  echo ""

  echo "\$ scp ${HOST}:/tmp/campus_store.dump ${LOCAL_DUMP}"
  scp "${HOST}:/tmp/campus_store.dump" "${LOCAL_DUMP}"
  echo "\$ ls -lh ${LOCAL_DUMP} && shasum -a 256 ${LOCAL_DUMP}"
  ls -lh "${LOCAL_DUMP}"
  shasum -a 256 "${LOCAL_DUMP}"
  echo ""

  if [ ! -s "${LOCAL_DUMP}" ]; then
    echo "ERROR: Local dump file is missing or empty!"
    exit 1
  fi

  echo "--- [8.2] Record Baseline Row Counts & Schema Objects Before Disaster ---"
  echo "\$ ssh ${HOST} \"sudo -u postgres psql -P pager=off -d campus_store -c '<baseline_counts>'\""
  ssh "${HOST}" "sudo -u postgres psql -P pager=off -d campus_store -c \"${COUNT_SQL}\""
  ssh "${HOST}" "sudo -u postgres psql -t -A -F',' -d campus_store -c \"${COUNT_SQL}\"" > /tmp/baseline_counts.csv

  echo "\$ ssh ${HOST} \"sudo -u postgres psql -P pager=off -d campus_store -c '<triggers_and_routines>'\""
  ssh "${HOST}" "sudo -u postgres psql -P pager=off -d campus_store -c \"SELECT tgname AS trigger_name, tgrelid::regclass AS table_name FROM pg_trigger WHERE NOT tgisinternal ORDER BY tgname; SELECT proname AS routine_name, prokind AS kind FROM pg_proc WHERE pronamespace = 'public'::regnamespace ORDER BY proname;\""
  echo ""

  echo "--- [8.3] Break & Restore Test 1: In-Place Disaster (DROP DATABASE campus_store) ---"
  echo "\$ ssh ${HOST} \"sudo -u postgres psql -c 'DROP DATABASE campus_store;'\""
  ssh "${HOST}" "sudo -u postgres psql -c 'DROP DATABASE campus_store;'"
  echo ""

  echo "\$ ssh ${HOST} \"sudo -u postgres psql -P pager=off -c \\\"SELECT datname FROM pg_database WHERE datname = 'campus_store';\\\"\""
  ssh "${HOST}" "sudo -u postgres psql -P pager=off -c \"SELECT datname FROM pg_database WHERE datname = 'campus_store';\""
  echo ""

  echo "\$ ssh ${HOST} \"sudo -u postgres createdb campus_store && sudo -u postgres pg_restore -d campus_store /tmp/campus_store.dump\""
  ssh "${HOST}" "sudo -u postgres createdb campus_store && sudo -u postgres pg_restore -d campus_store /tmp/campus_store.dump"
  echo "pg_restore completed with exit code 0."
  echo ""

  ssh "${HOST}" "sudo -u postgres psql -t -A -F',' -d campus_store -c \"${COUNT_SQL}\"" > /tmp/test1_counts.csv

  echo "--- [8.3 Verification] Side-by-Side Before vs. After Test 1 Restore Row Counts ---"
  /usr/bin/python3 - <<'PYEOF'
with open("/tmp/baseline_counts.csv") as f1, open("/tmp/test1_counts.csv") as f2:
    b_rows = [line.strip().split(",") for line in f1 if line.strip()]
    a_rows = { parts[0]: parts[2] for parts in (line.strip().split(",") for line in f2 if line.strip()) }

header = f" {'object_name':<18} | {'object_type':<17} | {'before_drop':>11} | {'after_test1_restore':>19} | {'status':<8}"
sep = "-" * len(header)
print(header)
print(sep)
for name, otype, b_cnt in b_rows:
    a_cnt = a_rows.get(name, "MISSING")
    status = "MATCH" if b_cnt == a_cnt else "MISMATCH"
    if status != "MATCH":
        raise SystemExit(f"Count mismatch on {name}: {b_cnt} vs {a_cnt}")
    print(f" {name:<18} | {otype:<17} | {b_cnt:>11} | {a_cnt:>19} | {status:<8}")
print(f"({len(b_rows)} objects verified — 100% recovery)")
PYEOF
  echo ""
} >> "${LOG_FILE}" 2>&1

tail -n 55 "${LOG_FILE}"
