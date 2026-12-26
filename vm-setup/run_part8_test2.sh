#!/usr/bin/env bash
set -euo pipefail

HOST="ubuntu@192.168.56.101"
HOST_IP="192.168.56.101"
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
  echo "--- [8.4] Break & Restore Test 2: Bare-Server 'clean-install' Snapshot Rollback ---"
  echo "\$ ls -lh ${LOCAL_DUMP} && shasum -a 256 ${LOCAL_DUMP}"
  ls -lh "${LOCAL_DUMP}"
  shasum -a 256 "${LOCAL_DUMP}"
  if [ ! -s "${LOCAL_DUMP}" ]; then
    echo "ABORT: Local campus_store.dump missing or empty!"
    exit 1
  fi
  echo ""

  echo "\$ VBoxManage controlvm pg-primary poweroff"
  VBoxManage controlvm pg-primary poweroff
  echo ""

  echo "\$ VBoxManage snapshot pg-primary restore \"clean-install\""
  VBoxManage snapshot pg-primary restore "clean-install"
  echo ""

  echo "\$ VBoxManage startvm pg-primary --type=headless"
  VBoxManage startvm pg-primary --type=headless
  echo ""

  echo "Waiting for SSH on ${HOST} after snapshot restore..."
  READY=0
  for attempt in $(seq 1 20); do
    ping -c 1 -t 1 "${HOST_IP}" >/dev/null 2>&1 || true
    if ssh -o ConnectTimeout=3 "${HOST}" "hostname && sudo systemctl is-active postgresql" >/dev/null 2>&1; then
      READY=1
      break
    fi
  done
  if [ "${READY}" -ne 1 ]; then
    echo "ERROR: SSH did not come back on ${HOST}!"
    exit 1
  fi
  echo "SSH and PostgreSQL service active on ${HOST}."
  echo ""

  echo "--- Prove campus_store DOES NOT EXIST on rolled-back clean-install server ---"
  echo "\$ ssh ${HOST} \"sudo -u postgres psql -P pager=off -l\""
  ssh "${HOST}" "sudo -u postgres psql -P pager=off -l"
  echo ""

  echo "--- Copy campus_store.dump from Mac to clean server & rebuild database ---"
  echo "\$ scp ${LOCAL_DUMP} ${HOST}:/tmp/campus_store.dump"
  scp "${LOCAL_DUMP}" "${HOST}:/tmp/campus_store.dump"
  echo ""

  echo "\$ ssh ${HOST} \"sudo -u postgres createdb campus_store && sudo -u postgres pg_restore -d campus_store /tmp/campus_store.dump\""
  ssh "${HOST}" "sudo -u postgres createdb campus_store && sudo -u postgres pg_restore -d campus_store /tmp/campus_store.dump"
  echo "Bare-server pg_restore completed with exit code 0."
  echo ""

  ssh "${HOST}" "sudo -u postgres psql -t -A -F',' -d campus_store -c \"${COUNT_SQL}\"" > /tmp/test2_counts.csv

  echo "--- [8.4 Verification] Baseline vs. Bare-Server 'clean-install' Rebuild Row Counts ---"
  /usr/bin/python3 - <<'PYEOF'
with open("/tmp/baseline_counts.csv") as f1, open("/tmp/test2_counts.csv") as f2:
    b_rows = [line.strip().split(",") for line in f1 if line.strip()]
    a_rows = { parts[0]: parts[2] for parts in (line.strip().split(",") for line in f2 if line.strip()) }

header = f" {'object_name':<18} | {'object_type':<17} | {'pre_disaster':>12} | {'clean_install_rebuild':>21} | {'status':<8}"
sep = "-" * len(header)
print(header)
print(sep)
for name, otype, b_cnt in b_rows:
    a_cnt = a_rows.get(name, "MISSING")
    status = "MATCH" if b_cnt == a_cnt else "MISMATCH"
    if status != "MATCH":
        raise SystemExit(f"Count mismatch on {name}: {b_cnt} vs {a_cnt}")
    print(f" {name:<18} | {otype:<17} | {b_cnt:>12} | {a_cnt:>21} | {status:<8}")
print(f"({len(b_rows)} objects verified — 100% bare-server recovery)")
PYEOF
  echo ""

  echo "--- Verify Rebuilt Tables, Views, Materialized View, Index, Functions, Procedures & Triggers ---"
  echo "\$ ssh ${HOST} \"sudo -u postgres psql -P pager=off -d campus_store ...\""
  ssh "${HOST}" "sudo -u postgres psql -P pager=off -d campus_store -c '\dt' -c '\dv' -c '\dm' -c \"SELECT indexname, tablename FROM pg_indexes WHERE schemaname = 'public' ORDER BY indexname;\" -c \"SELECT tgname AS trigger_name, tgrelid::regclass AS table_name FROM pg_trigger WHERE NOT tgisinternal ORDER BY tgname;\" -c \"SELECT proname AS routine_name, prokind AS kind FROM pg_proc WHERE pronamespace = 'public'::regnamespace ORDER BY proname;\" -c \"SELECT get_customer_total(1) AS customer_1_total_after_rebuild;\" -c \"SELECT * FROM mv_monthly_sales ORDER BY sales_month;\""
} >> "${LOG_FILE}" 2>&1

tail -n 95 "${LOG_FILE}"
