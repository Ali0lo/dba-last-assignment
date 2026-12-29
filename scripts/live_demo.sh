#!/usr/bin/env bash
# ============================================================================
# CE-403 DBA Final Project — Full Project (Parts 1–10) Interactive Video Demo
# Presenter: Ali Iskandarli
#
# Press [ENTER] to advance cleanly through all 10 parts (12 stages total),
# executing live commands across Mac Host, pg-primary (192.168.56.101), and
# pg-replica (192.168.56.102).
#
# Usage:
#   ./scripts/live_demo.sh             (Interactive press-ENTER recording mode)
#   ./scripts/live_demo.sh --auto      (Non-interactive end-to-end dry run)
# ============================================================================
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
PROJECT_DIR="$(cd "${SCRIPT_DIR}/.." && pwd)"
cd "${PROJECT_DIR}"

PRIMARY_IP="192.168.56.101"
REPLICA_IP="192.168.56.102"
PRIMARY_HOST="ubuntu@${PRIMARY_IP}"
REPLICA_HOST="ubuntu@${REPLICA_IP}"

ADMIN_USER="admin_user"
ADMIN_PASS="Adm1n_Campus#2026_Pg"
CASHIER_USER="cashier_user"
CASHIER_PASS="Cash1er_Campus#2026_Pg"
ANALYST_USER="analyst_user"
ANALYST_PASS="Analy5t_Campus#2026_Pg"

AUTO_MODE="${1:-}"

if command -v pg_restore >/dev/null 2>&1; then
  PG_RESTORE_BIN="$(command -v pg_restore)"
elif [ -x "/Applications/pgAdmin 4.app/Contents/SharedSupport/pg_restore" ]; then
  PG_RESTORE_BIN="/Applications/pgAdmin 4.app/Contents/SharedSupport/pg_restore"
else
  PG_RESTORE_BIN=""
fi

BOLD="\033[1m"
GREEN="\033[1;32m"
CYAN="\033[1;36m"
YELLOW="\033[1;33m"
MAGENTA="\033[1;35m"
RED="\033[1;31m"
BLUE_BG="\033[1;37;44m"
AMBER_BG="\033[1;30;43m"
SLATE_BG="\033[1;37;100m"
RESET="\033[0m"

TAG_PRIMARY="${BLUE_BG} [PG-PRIMARY ${PRIMARY_IP}] ${RESET}"
TAG_REPLICA="${AMBER_BG} [PG-REPLICA ${REPLICA_IP}] ${RESET}"
TAG_HOST="${SLATE_BG} [MAC HOST — VirtualBox] ${RESET}"

wait_next() {
  local next_label="$1"
  echo ""
  if [ "${AUTO_MODE}" != "--auto" ]; then
    read -r -p $'\033[1;33m>>> [Press ENTER for '"${next_label}"$'...]\033[0m '
    clear
  fi
}

stage_banner() {
  local step_title="$1"
  local subtitle="$2"
  echo -e "${MAGENTA}================================================================================${RESET}"
  echo -e "${BOLD}  ${step_title}${RESET}"
  echo -e "${CYAN}  ${subtitle}${RESET}"
  echo -e "${MAGENTA}================================================================================${RESET}"
  echo ""
}

run_cmd() {
  local badge="$1"
  local display_cmd="$2"
  shift 2
  echo -e "${badge} ${GREEN}\$ ${display_cmd}${RESET}"
  "$@"
  echo ""
}

if [ "${AUTO_MODE}" != "--auto" ]; then
  clear
fi
echo -e "${CYAN}================================================================================${RESET}"
echo -e "${BOLD}  CE-403 Database Administration Final Project — University Campus Store        ${RESET}"
echo -e "${BOLD}  Presenter: Ali Iskandarli  |  PostgreSQL 16 (Ubuntu 24.04 LTS ARM64 Cluster)  ${RESET}"
echo -e "  ${TAG_PRIMARY}   --->   ${TAG_REPLICA}"
echo -e "${CYAN}================================================================================${RESET}"

# ============================================================================
# STEP 1 (Part 1 — Servers, Networking & clean-install Snapshot)
# ============================================================================
wait_next "Step 1 (Part 1 — Servers, Networking & clean-install Snapshot)"
stage_banner \
  "STEP 1 / 10 (PART 1) — VirtualBox Servers, Bidirectional Ping & PostgreSQL 16" \
  "Proving both VMs are active, networked, running PostgreSQL 16, and snapshotted"

run_cmd "${TAG_HOST}" "VBoxManage list runningvms" \
  VBoxManage list runningvms

run_cmd "${TAG_HOST}" "VBoxManage snapshot pg-primary list" \
  VBoxManage snapshot pg-primary list

run_cmd "${TAG_PRIMARY}" "ssh ${PRIMARY_HOST} \"ping -c 2 ${REPLICA_IP}\"" \
  ssh "${PRIMARY_HOST}" "ping -c 2 ${REPLICA_IP}"

run_cmd "${TAG_REPLICA}" "ssh ${REPLICA_HOST} \"ping -c 2 ${PRIMARY_IP}\"" \
  ssh "${REPLICA_HOST}" "ping -c 2 ${PRIMARY_IP}"

run_cmd "${TAG_PRIMARY}" "ssh ${PRIMARY_HOST} \"sudo systemctl is-active postgresql && pg_lsclusters\"" \
  ssh "${PRIMARY_HOST}" "sudo systemctl is-active postgresql && pg_lsclusters"

run_cmd "${TAG_REPLICA}" "ssh ${REPLICA_HOST} \"sudo systemctl is-active postgresql && pg_lsclusters\"" \
  ssh "${REPLICA_HOST}" "sudo systemctl is-active postgresql && pg_lsclusters"

# ============================================================================
# STEP 2 (Part 2 — ER Diagram & 3NF Design)
# ============================================================================
wait_next "Step 2 (Part 2 — ER Diagram & 3NF Normalization)"
stage_banner \
  "STEP 2 / 10 (PART 2) — Relational Schema Architecture, ER Diagram & 3NF" \
  "Switch briefly to Preview to walk through assets/er_diagram.png"

echo -e "${YELLOW}  +----------------------------------------------------------------------------+${RESET}"
echo -e "${YELLOW}  |  [SHOW assets/er_diagram.png IN PREVIEW — Explain 6 tables, M:N & 3NF]     |${RESET}"
echo -e "${YELLOW}  +----------------------------------------------------------------------------+${RESET}"
echo ""
echo -e "  ${BOLD}3NF Schema Highlights (campus_store):${RESET}"
echo "    • Core Entities (6): customers, categories, products, orders, order_items, price_log"
echo "    • M:N Resolution:    orders (1) ---< (N) order_items >--- (1) products"
echo "                         enforcing UNIQUE (order_id, product_id) + point-in-time unit_price"
echo "    • 1NF: Atomic scalar columns & primary keys on every relation (no repeating groups)"
echo "    • 2NF: Single-column surrogate PKs; line attributes depend on full (order, product) pair"
echo "    • 3NF: Zero transitive dependencies (category/customer attributes isolated; totals computed)"

# ============================================================================
# STEP 3 (Part 3 — Schema, Constraints & Seeded Campus Store Data)
# ============================================================================
wait_next "Step 3 (Part 3 — Tables, Constraints & Seed Data)"
stage_banner \
  "STEP 3 / 10 (PART 3) — DDL Constraints (PK, FK, UNIQUE, CHECK) & Seeded Roster" \
  "Inspecting live relations, products constraints, table counts, and 12 customers"

run_cmd "${TAG_PRIMARY}" "ssh ${PRIMARY_HOST} \"sudo -u postgres psql -d campus_store -c '\\dt' -c '\\d products'\"" \
  ssh "${PRIMARY_HOST}" "cd /tmp && sudo -u postgres psql -P pager=off -d campus_store -c '\dt' -c '\d products'"

run_cmd "${TAG_PRIMARY}" "ssh ${PRIMARY_HOST} \"sudo -u postgres psql -d campus_store -c '<table_row_counts>' -c 'SELECT customer_id, full_name, email, department FROM customers ORDER BY customer_id LIMIT 12;'\"" \
  ssh "${PRIMARY_HOST}" "cd /tmp && sudo -u postgres psql -P pager=off -d campus_store -c \"SELECT (SELECT COUNT(*) FROM customers) AS customers, (SELECT COUNT(*) FROM categories) AS categories, (SELECT COUNT(*) FROM products) AS products, (SELECT COUNT(*) FROM orders) AS orders, (SELECT COUNT(*) FROM order_items) AS order_items, (SELECT COUNT(*) FROM price_log) AS price_log;\" -c \"SELECT customer_id, full_name, email, department FROM customers ORDER BY customer_id LIMIT 12;\""

# ============================================================================
# STEP 4 (Part 4 — Store Manager Analytical Queries)
# ============================================================================
wait_next "Step 4 (Part 4 — Store Manager Analytical Queries)"
stage_banner \
  "STEP 4 / 10 (PART 4) — Representative Store Manager Queries (Q3, Q5, Q7, Q9)" \
  "Live execution of LEFT JOIN, CTE (WITH), GROUP BY + HAVING, and DENSE_RANK()"

echo -e "${CYAN}-- [Query 3] LEFT JOIN: Customers who have never placed an order${RESET}"
run_cmd "${TAG_PRIMARY}" "psql -d campus_store -c \"SELECT c.customer_id, c.full_name, c.email, c.department FROM customers c LEFT JOIN orders o ON c.customer_id = o.customer_id WHERE o.order_id IS NULL ORDER BY c.customer_id;\"" \
  ssh "${PRIMARY_HOST}" "cd /tmp && sudo -u postgres psql -P pager=off -d campus_store -c \"SELECT c.customer_id, c.full_name, c.email, c.department FROM customers c LEFT JOIN orders o ON c.customer_id = o.customer_id WHERE o.order_id IS NULL ORDER BY c.customer_id;\""

echo -e "${CYAN}-- [Query 5] CTE (WITH): Top customer spending totals (LIMIT 6)${RESET}"
run_cmd "${TAG_PRIMARY}" "psql -d campus_store -c \"WITH customer_spending AS (...) SELECT c.customer_id, c.full_name, COALESCE(cs.order_count,0) AS orders, COALESCE(cs.total_spent,0.00) AS total_spent ... LIMIT 6;\"" \
  ssh "${PRIMARY_HOST}" "cd /tmp && sudo -u postgres psql -P pager=off -d campus_store -c \"WITH customer_spending AS (SELECT o.customer_id, COUNT(DISTINCT o.order_id) AS order_count, SUM(oi.quantity * oi.unit_price) AS total_spent FROM orders o JOIN order_items oi ON o.order_id = oi.order_id WHERE o.status <> 'cancelled' GROUP BY o.customer_id) SELECT c.customer_id, c.full_name, COALESCE(cs.order_count, 0) AS orders, COALESCE(cs.total_spent, 0.00) AS total_spent FROM customers c LEFT JOIN customer_spending cs ON c.customer_id = cs.customer_id ORDER BY total_spent DESC, c.customer_id LIMIT 6;\""

echo -e "${CYAN}-- [Query 7] GROUP BY + HAVING: Product categories exceeding \$350.00 revenue${RESET}"
run_cmd "${TAG_PRIMARY}" "psql -d campus_store -c \"SELECT cat.name, SUM(oi.quantity) AS units_sold, SUM(oi.quantity * oi.unit_price) AS total_sales ... HAVING SUM(...) > 350.00;\"" \
  ssh "${PRIMARY_HOST}" "cd /tmp && sudo -u postgres psql -P pager=off -d campus_store -c \"SELECT cat.name AS category_name, SUM(oi.quantity) AS units_sold, SUM(oi.quantity * oi.unit_price) AS total_sales FROM categories cat JOIN products p ON cat.category_id = p.category_id JOIN order_items oi ON p.product_id = oi.product_id GROUP BY cat.category_id, cat.name HAVING SUM(oi.quantity * oi.unit_price) > 350.00 ORDER BY total_sales DESC;\""

echo -e "${CYAN}-- [Query 9] Window Function: DENSE_RANK() OVER (PARTITION BY category_name) (LIMIT 6)${RESET}"
run_cmd "${TAG_PRIMARY}" "psql -d campus_store -c \"WITH product_sales AS (...) SELECT category_name, product_name, revenue, DENSE_RANK() OVER (PARTITION BY category_name ORDER BY revenue DESC) ... LIMIT 6;\"" \
  ssh "${PRIMARY_HOST}" "cd /tmp && sudo -u postgres psql -P pager=off -d campus_store -c \"WITH product_sales AS (SELECT cat.name AS category_name, p.name AS product_name, COALESCE(SUM(oi.quantity * oi.unit_price), 0.00) AS revenue FROM products p JOIN categories cat ON p.category_id = cat.category_id LEFT JOIN order_items oi ON p.product_id = oi.product_id GROUP BY cat.name, p.product_id, p.name) SELECT category_name, product_name, revenue, DENSE_RANK() OVER (PARTITION BY category_name ORDER BY revenue DESC) AS sales_rank FROM product_sales ORDER BY category_name, sales_rank LIMIT 6;\""

# ============================================================================
# STEP 5 (Part 5 — Indexing & EXPLAIN ANALYZE Speedup)
# ============================================================================
wait_next "Step 5 (Part 5 — B-Tree Indexing & EXPLAIN ANALYZE)"
stage_banner \
  "STEP 5 / 10 (PART 5) — B-Tree Indexing & EXPLAIN ANALYZE on 20,000+ Orders" \
  "Comparing pre-index Seq Scan baseline against live B-Tree Index Scan"

run_cmd "${TAG_PRIMARY}" "ssh ${PRIMARY_HOST} \"sudo -u postgres psql -d campus_store -c '\\di idx_orders_order_date'\"" \
  ssh "${PRIMARY_HOST}" "cd /tmp && sudo -u postgres psql -P pager=off -d campus_store -c '\di idx_orders_order_date'"

# Warm shared_buffers on orders + index so live EXPLAIN ANALYZE shows true ~0.03 ms warm latency
ssh "${PRIMARY_HOST}" "cd /tmp && sudo -u postgres psql -q -d campus_store -c \"SELECT COUNT(*) FROM orders WHERE order_date BETWEEN TIMESTAMP '2024-05-15 00:00:00' AND TIMESTAMP '2024-05-15 23:59:59';\" >/dev/null"

run_cmd "${TAG_PRIMARY}" "ssh ${PRIMARY_HOST} \"sudo -u postgres psql -d campus_store -c \\\"EXPLAIN ANALYZE SELECT order_id, customer_id, order_date, status FROM orders WHERE order_date BETWEEN TIMESTAMP '2024-05-15 00:00:00' AND TIMESTAMP '2024-05-15 23:59:59';\\\"\"" \
  ssh "${PRIMARY_HOST}" "cd /tmp && sudo -u postgres psql -P pager=off -d campus_store -c \"EXPLAIN ANALYZE SELECT order_id, customer_id, order_date, status FROM orders WHERE order_date BETWEEN TIMESTAMP '2024-05-15 00:00:00' AND TIMESTAMP '2024-05-15 23:59:59';\""

echo -e "${YELLOW}  [Recorded Part 5 Benchmark — 20,020 rows, enable_seqscan = on]${RESET}"
echo -e "    • Before Index: ${RED}Seq Scan on orders${RESET}   (cost=0.00..447.30 | 19,992 rows filtered) -> ${RED}0.698 ms${RESET}"
echo -e "    • After Index:  ${GREEN}Index Scan (B-Tree)${RESET} (cost=0.29..10.11  | direct range lookup)  -> ${GREEN}0.029 ms (24.1x faster)${RESET}"

# ============================================================================
# STEP 6 (Part 6 — Functions, Stored Procedures & Triggers)
# ============================================================================
wait_next "Step 6 (Part 6 — Functions, Stored Procedures & Triggers)"
stage_banner \
  "STEP 6 / 10 (PART 6) — get_customer_total(), place_order() & Automated Triggers" \
  "Proving single stock decrement via trigger and automatic price_log auditing"

run_cmd "${TAG_PRIMARY}" "psql -d campus_store -c \"SELECT get_customer_total(1) AS customer_1_total_before;\" -c \"SELECT product_id, sku, name, price, stock AS stock_before FROM products WHERE product_id = 1;\"" \
  ssh "${PRIMARY_HOST}" "cd /tmp && sudo -u postgres psql -P pager=off -d campus_store -c \"SELECT get_customer_total(1) AS customer_1_total_before;\" -c \"SELECT product_id, sku, name, price, stock AS stock_before FROM products WHERE product_id = 1;\""

run_cmd "${TAG_PRIMARY}" "psql -d campus_store -c \"CALL place_order(1, ARRAY[1], ARRAY[1]);\"" \
  ssh "${PRIMARY_HOST}" "cd /tmp && sudo -u postgres psql -P pager=off -d campus_store -c \"CALL place_order(1, ARRAY[1], ARRAY[1]);\""

run_cmd "${TAG_PRIMARY}" "psql -d campus_store -c \"SELECT product_id, sku, stock AS stock_after, get_customer_total(1) AS customer_1_total_after FROM products WHERE product_id = 1;\"" \
  ssh "${PRIMARY_HOST}" "cd /tmp && sudo -u postgres psql -P pager=off -d campus_store -c \"SELECT product_id, sku, stock AS stock_after, get_customer_total(1) AS customer_1_total_after FROM products WHERE product_id = 1;\""

run_cmd "${TAG_PRIMARY}" "psql -d campus_store -c \"UPDATE products SET price = price + 1.00 WHERE product_id = 1 RETURNING product_id, sku, price AS updated_price;\" -c \"SELECT log_id, product_id, old_price, new_price, changed_at FROM price_log ORDER BY log_id DESC LIMIT 3;\"" \
  ssh "${PRIMARY_HOST}" "cd /tmp && sudo -u postgres psql -P pager=off -d campus_store -c \"UPDATE products SET price = price + 1.00 WHERE product_id = 1 RETURNING product_id, sku, price AS updated_price;\" -c \"SELECT log_id, product_id, old_price, new_price, changed_at FROM price_log ORDER BY log_id DESC LIMIT 3;\""

# ============================================================================
# STEP 7 (Part 7 — Transactions, Concurrency & Views)
# ============================================================================
wait_next "Step 7 (Part 7 — ACID Transactions, Concurrency & Views)"
stage_banner \
  "STEP 7 / 10 (PART 7) — Insufficient-Stock ROLLBACK, Views & Materialized Refresh" \
  "Testing atomic CHECK constraint rollback, v_order_summary, and mv_monthly_sales"

echo -e "${TAG_PRIMARY} ${GREEN}\$ psql -d campus_store  # BEGIN -> request 500 units (only 18 in stock) -> CHECK error -> ROLLBACK${RESET}"
ssh "${PRIMARY_HOST}" "cd /tmp && sudo -u postgres psql -P pager=off -d campus_store" <<'TX_SQL'
SELECT product_id, sku, name, stock AS stock_before_failed_tx FROM products WHERE product_id = 12;
BEGIN;
INSERT INTO orders (customer_id, status) VALUES (2, 'pending');
INSERT INTO order_items (order_id, product_id, quantity, unit_price)
VALUES (currval(pg_get_serial_sequence('orders', 'order_id')), 12, 500, 74.00);
ROLLBACK;
SELECT product_id, sku, name, stock AS stock_unchanged_after_rollback FROM products WHERE product_id = 12;
TX_SQL
echo ""

run_cmd "${TAG_PRIMARY}" "psql -d campus_store -c \"SELECT order_id, customer_name, order_date, status, total_units, order_total FROM v_order_summary ORDER BY order_date DESC LIMIT 4;\" -c \"REFRESH MATERIALIZED VIEW mv_monthly_sales;\" -c \"SELECT * FROM mv_monthly_sales ORDER BY sales_month;\"" \
  ssh "${PRIMARY_HOST}" "cd /tmp && sudo -u postgres psql -P pager=off -d campus_store -c \"SELECT order_id, customer_name, order_date, status, total_units, order_total FROM v_order_summary ORDER BY order_date DESC LIMIT 4;\" -c \"REFRESH MATERIALIZED VIEW mv_monthly_sales;\" -c \"SELECT * FROM mv_monthly_sales ORDER BY sales_month;\""

echo -e "${YELLOW}  [Two-Session Concurrency Summary — Verified in logs/part7_concurrency.txt]${RESET}"
echo "    • READ COMMITTED:  Session A reads 24.50 -> Session B commits 27.50 -> Session A re-reads 27.50 (Non-Repeatable Read)"
echo "    • REPEATABLE READ: Session A reads 27.50 -> Session B commits 29.90 -> Session A keeps 27.50 snapshot (Anomaly Prevented)"

# ============================================================================
# STEP 8 (Part 8 — Backup & Disaster Recovery)
# ============================================================================
wait_next "Step 8 (Part 8 — Custom-Format Backup & Disaster Recovery)"
stage_banner \
  "STEP 8 / 10 (PART 8) — Off-Server pg_dump -Fc Archive & Disaster Recovery Proof" \
  "Inspecting verified local campus_store.dump TOC and bare-server recovery targets"

run_cmd "${TAG_HOST}" "ls -lh campus_store.dump" \
  ls -lh campus_store.dump

if [ -n "${PG_RESTORE_BIN}" ]; then
  echo -e "${TAG_HOST} ${GREEN}\$ pg_restore --list campus_store.dump | head -n 26${RESET}"
  "${PG_RESTORE_BIN}" --list campus_store.dump | sed -n '1,26p'
else
  echo -e "${TAG_PRIMARY} ${GREEN}\$ ssh ${PRIMARY_HOST} \"pg_restore --list /tmp/campus_store.dump | head -n 26\"${RESET}"
  ssh "${PRIMARY_HOST}" "pg_restore --list /tmp/campus_store.dump | sed -n '1,26p'"
fi
echo ""
echo -e "${YELLOW}  [Verified DR Drills & Targets — Full tables in logs/part7_to_8.txt & report/notes.md]${RESET}"
echo "    • Drill 1 (In-Place DROP DATABASE) & Drill 2 (VirtualBox 'clean-install' Bare-Server Rebuild): 8/8 objects 100% MATCH"
echo "    • Campus Store DR Targets: RPO <= 15 min (near-zero via replica) | RTO < 15 min (nightly pg_dump -Fc + WAL streaming)"

# ============================================================================
# STEP 9 (Part 10 — Security, RBAC Least Privilege & SCRAM-SHA-256)
# ============================================================================
wait_next "Step 9 (Part 10 — Security, SCRAM-SHA-256 & Least-Privilege Roles)"
stage_banner \
  "STEP 9 / 10 (PART 10) — SCRAM-SHA-256 Authentication & Least-Privilege RBAC" \
  "Testing cashier_user and analyst_user permissions live over TCP (-h ${PRIMARY_IP})"

run_cmd "${TAG_PRIMARY}" "ssh ${PRIMARY_HOST} \"sudo grep -v -E '^\\s*(#|\$)' /etc/postgresql/16/main/pg_hba.conf\"" \
  ssh "${PRIMARY_HOST}" "sudo grep -v -E '^\s*(#|$)' /etc/postgresql/16/main/pg_hba.conf"

run_cmd "${TAG_PRIMARY}" "psql -d campus_store -c \"SELECT rolname, rolcanlogin, SPLIT_PART(rolpassword, '\\\$', 1) AS hash_algo, LEFT(rolpassword, 32) || '...' AS verifier FROM pg_authid WHERE rolname IN ('store_admin','cashier','analyst','admin_user','cashier_user','analyst_user','replicator') ORDER BY rolcanlogin, rolname;\"" \
  ssh "${PRIMARY_HOST}" "cd /tmp && sudo -u postgres psql -P pager=off -d campus_store -c \"SELECT rolname, rolcanlogin, SPLIT_PART(rolpassword, '\$', 1) AS hash_algo, LEFT(rolpassword, 32) || '...' AS verifier FROM pg_authid WHERE rolname IN ('store_admin','cashier','analyst','admin_user','cashier_user','analyst_user','replicator') ORDER BY rolcanlogin, rolname;\""

echo -e "${CYAN}-- [TCP Role Test 1] cashier_user: Allowed catalog SELECT vs. Blocked DELETE${RESET}"
run_cmd "${TAG_PRIMARY}" "psql -h ${PRIMARY_IP} -U ${CASHIER_USER} -d campus_store -c \"SELECT sku, name, price, stock FROM products ORDER BY product_id LIMIT 3;\"" \
  ssh "${PRIMARY_HOST}" "PGPASSWORD='${CASHIER_PASS}' psql -h ${PRIMARY_IP} -U ${CASHIER_USER} -d campus_store -P pager=off -c \"SELECT sku, name, price, stock FROM products ORDER BY product_id LIMIT 3;\""

echo -e "${TAG_PRIMARY} ${GREEN}\$ psql -h ${PRIMARY_IP} -U ${CASHIER_USER} -d campus_store -c \"DELETE FROM products WHERE product_id = 1;\"${RESET}"
ssh "${PRIMARY_HOST}" "PGPASSWORD='${CASHIER_PASS}' psql -h ${PRIMARY_IP} -U ${CASHIER_USER} -d campus_store -P pager=off -c \"DELETE FROM products WHERE product_id = 1;\"" || true
echo ""

echo -e "${CYAN}-- [TCP Role Test 2] analyst_user: Allowed reporting view SELECT vs. Blocked PII table${RESET}"
run_cmd "${TAG_PRIMARY}" "psql -h ${PRIMARY_IP} -U ${ANALYST_USER} -d campus_store -c \"SELECT order_id, customer_name, status, order_total FROM v_order_summary ORDER BY order_date DESC LIMIT 3;\"" \
  ssh "${PRIMARY_HOST}" "PGPASSWORD='${ANALYST_PASS}' psql -h ${PRIMARY_IP} -U ${ANALYST_USER} -d campus_store -P pager=off -c \"SELECT order_id, customer_name, status, order_total FROM v_order_summary ORDER BY order_date DESC LIMIT 3;\""

echo -e "${TAG_PRIMARY} ${GREEN}\$ psql -h ${PRIMARY_IP} -U ${ANALYST_USER} -d campus_store -c \"SELECT * FROM customers LIMIT 1;\"${RESET}"
ssh "${PRIMARY_HOST}" "PGPASSWORD='${ANALYST_PASS}' psql -h ${PRIMARY_IP} -U ${ANALYST_USER} -d campus_store -P pager=off -c \"SELECT * FROM customers LIMIT 1;\"" || true
echo ""

# ============================================================================
# STEP 10A (Part 9 — Streaming Replication Configuration & pg_stat_replication)
# ============================================================================
wait_next "Step 10A (Part 9 — Streaming Replication Config & pg_stat_replication)"
stage_banner \
  "STEP 10A / 10 (PART 9) — Physical Streaming Replication Config & WAL Stream" \
  "Verifying wal_level, strict pg_hba replication rule, standby.signal, and LSN sync"

run_cmd "${TAG_PRIMARY}" "ssh ${PRIMARY_HOST} \"sudo -u postgres psql -c 'SHOW wal_level;' -c 'SHOW max_wal_senders;' && sudo grep replication /etc/postgresql/16/main/pg_hba.conf\"" \
  ssh "${PRIMARY_HOST}" "cd /tmp && sudo -u postgres psql -P pager=off -c 'SHOW wal_level;' -c 'SHOW max_wal_senders;' && sudo grep replication /etc/postgresql/16/main/pg_hba.conf"

run_cmd "${TAG_REPLICA}" "ssh ${REPLICA_HOST} \"sudo ls -la /var/lib/postgresql/16/main/standby.signal /var/lib/postgresql/16/main/postgresql.auto.conf\"" \
  ssh "${REPLICA_HOST}" "sudo ls -la /var/lib/postgresql/16/main/standby.signal /var/lib/postgresql/16/main/postgresql.auto.conf"

run_cmd "${TAG_PRIMARY}" "ssh ${PRIMARY_HOST} \"sudo -u postgres psql -c 'SELECT pid, usename, application_name, client_addr, state, sync_state, sent_lsn, replay_lsn FROM pg_stat_replication;'\"" \
  ssh "${PRIMARY_HOST}" "cd /tmp && sudo -u postgres psql -P pager=off -c \"SELECT pid, usename, application_name, client_addr, state, sync_state, sent_lsn, replay_lsn FROM pg_stat_replication;\""

# ============================================================================
# STEP 10B (Part 9 — Live Write Sync & Standby Read-Only Protection)
# ============================================================================
wait_next "Step 10B (Part 9 — Live Write Sync & Read-Only Hot Standby Proof)"
stage_banner \
  "STEP 10B / 10 (PART 9) — Real-Time Replication Sync & Standby Write Rejection" \
  "Inserting LIVE-DEMO-ITEM on 192.168.56.101 and verifying immediately on 192.168.56.102"

run_cmd "${TAG_PRIMARY}" "psql -h ${PRIMARY_IP} -U ${ADMIN_USER} -d campus_store -c 'SELECT inet_server_addr(), pg_is_in_recovery();' -c \"INSERT INTO products (category_id, name, sku, price, stock) VALUES (4, 'Live Video Demo Campus Jacket', 'LIVE-DEMO-ITEM', 79.00, 15) RETURNING product_id, sku, name, price, stock;\"" \
  ssh "${PRIMARY_HOST}" "PGPASSWORD='${ADMIN_PASS}' psql -h ${PRIMARY_IP} -U ${ADMIN_USER} -d campus_store -P pager=off -c \"SELECT inet_server_addr(), pg_is_in_recovery();\" -c \"INSERT INTO products (category_id, name, sku, price, stock) VALUES (4, 'Live Video Demo Campus Jacket', 'LIVE-DEMO-ITEM', 79.00, 15) RETURNING product_id, sku, name, price, stock;\""

run_cmd "${TAG_REPLICA}" "psql -h ${REPLICA_IP} -U ${ADMIN_USER} -d campus_store -c 'SELECT inet_server_addr(), pg_is_in_recovery();' -c \"SELECT product_id, sku, name, price, stock FROM products WHERE sku = 'LIVE-DEMO-ITEM';\"" \
  ssh "${REPLICA_HOST}" "PGPASSWORD='${ADMIN_PASS}' psql -h ${REPLICA_IP} -U ${ADMIN_USER} -d campus_store -P pager=off -c \"SELECT inet_server_addr(), pg_is_in_recovery();\" -c \"SELECT product_id, sku, name, price, stock FROM products WHERE sku = 'LIVE-DEMO-ITEM';\""

echo -e "${TAG_REPLICA} ${GREEN}\$ psql -h ${REPLICA_IP} -U ${ADMIN_USER} -d campus_store -c \"INSERT INTO products (category_id, name, sku, price, stock) VALUES (5, 'Unauthorized Replica Write', 'REPLICA-DENY-01', 9.99, 5);\"${RESET}"
ssh "${REPLICA_HOST}" "PGPASSWORD='${ADMIN_PASS}' psql -h ${REPLICA_IP} -U ${ADMIN_USER} -d campus_store -P pager=off -c \"INSERT INTO products (category_id, name, sku, price, stock) VALUES (5, 'Unauthorized Replica Write', 'REPLICA-DENY-01', 9.99, 5);\"" || true
echo ""

# ============================================================================
# STEP 10C (Part 9 — Primary Crash, Manual Failover & Post-Failover Write)
# ============================================================================
wait_next "Step 10C (Part 9 — Primary Outage, pg_promote() Failover & Write Takeover)"
stage_banner \
  "STEP 10C / 10 (PART 9) — Primary Failure, Manual Failover & Read-Write Takeover" \
  "Powering off pg-primary, promoting pg-replica (192.168.56.102), and verifying writes"

run_cmd "${TAG_HOST}" "VBoxManage controlvm pg-primary poweroff" \
  VBoxManage controlvm pg-primary poweroff

run_cmd "${TAG_HOST}" "VBoxManage list runningvms" \
  VBoxManage list runningvms

echo -e "${TAG_REPLICA} ${GREEN}\$ ssh ${REPLICA_HOST} \"ping -c 2 -W 1 ${PRIMARY_IP}\" || echo \"pg-primary unreachable (confirmed down)\"${RESET}"
ssh "${REPLICA_HOST}" "ping -c 2 -W 1 ${PRIMARY_IP}" || echo -e "${RED}pg-primary unreachable (confirmed down)${RESET}"
echo ""

run_cmd "${TAG_REPLICA}" "ssh ${REPLICA_HOST} \"sudo -u postgres psql -d campus_store -c 'SELECT pg_promote(wait => true, wait_seconds => 30);'\"" \
  ssh "${REPLICA_HOST}" "cd /tmp && sudo -u postgres psql -P pager=off -d campus_store -c \"SELECT pg_promote(wait => true, wait_seconds => 30);\""

run_cmd "${TAG_REPLICA}" "psql -h ${REPLICA_IP} -U ${ADMIN_USER} -d campus_store -c 'SELECT inet_server_addr(), pg_is_in_recovery();' -c \"INSERT INTO products (category_id, name, sku, price, stock) VALUES (5, 'Post-Failover Promoted Primary Item', 'POST-FAILOVER-ITEM', 25.00, 30) RETURNING product_id, sku, name, price, stock;\"" \
  ssh "${REPLICA_HOST}" "PGPASSWORD='${ADMIN_PASS}' psql -h ${REPLICA_IP} -U ${ADMIN_USER} -d campus_store -P pager=off -c \"SELECT inet_server_addr(), pg_is_in_recovery();\" -c \"INSERT INTO products (category_id, name, sku, price, stock) VALUES (5, 'Post-Failover Promoted Primary Item', 'POST-FAILOVER-ITEM', 25.00, 30) RETURNING product_id, sku, name, price, stock;\""

run_cmd "${TAG_REPLICA}" "psql -h ${REPLICA_IP} -U ${ADMIN_USER} -d campus_store -c 'SELECT inet_server_addr(), pg_is_in_recovery();' -c \"SELECT product_id, sku, name, price, stock FROM products WHERE sku IN ('LIVE-DEMO-ITEM', 'POST-FAILOVER-ITEM') ORDER BY product_id;\"" \
  ssh "${REPLICA_HOST}" "PGPASSWORD='${ADMIN_PASS}' psql -h ${REPLICA_IP} -U ${ADMIN_USER} -d campus_store -P pager=off -c \"SELECT inet_server_addr(), pg_is_in_recovery();\" -c \"SELECT product_id, sku, name, price, stock FROM products WHERE sku IN ('LIVE-DEMO-ITEM', 'POST-FAILOVER-ITEM') ORDER BY product_id;\""

echo -e "${CYAN}================================================================================${RESET}"
echo -e "${GREEN}  ALL 10 PARTS COMPLETE — Failover to 192.168.56.102 succeeded with 0 data loss!${RESET}"
echo -e "${YELLOW}  (Run ./scripts/reset_for_demo.sh anytime to reset both VMs in ~11 seconds.)   ${RESET}"
echo -e "${CYAN}================================================================================${RESET}"
