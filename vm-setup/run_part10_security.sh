#!/usr/bin/env bash
set -euo pipefail

HOST="ubuntu@192.168.56.101"
LOG_FILE="/Users/aliiskandarli/Documents/Coding/Projects/dba_final_task/logs/part10_security.txt"

scp /Users/aliiskandarli/Documents/Coding/Projects/dba_final_task/vm-setup/part10_security.sql "${HOST}:/tmp/part10_security.sql"

{
  echo "============================================================================"
  echo "CE-403 DBA Final Project — Part 10: Security, RBAC & SCRAM-SHA-256 Log"
  echo "Target: pg-primary (${HOST}) | Database: campus_store"
  echo "Generated: $(date -Iseconds)"
  echo "============================================================================"
  echo ""

  echo "--- [10.1] Configure pg_hba.conf (All TCP host rules = scram-sha-256; local postgres = peer) ---"
  ssh "${HOST}" "sudo bash -s" <<'REMOTE_HBA'
set -euo pipefail
HBA="/etc/postgresql/16/main/pg_hba.conf"
PGCONF="/etc/postgresql/16/main/postgresql.conf"
[ -f "${HBA}.orig" ] || cp "${HBA}" "${HBA}.orig"

# Ensure password_encryption = scram-sha-256 is explicitly active in postgresql.conf
sed -i "s/^#\?password_encryption\s*=.*/password_encryption = scram-sha-256/" "${PGCONF}"

cat > "${HBA}" <<'EOF'
# PostgreSQL Client Authentication Configuration File (CE-403 Hardened Config)
# TYPE  DATABASE        USER            ADDRESS                 METHOD

# Keep administrative local peer socket access for OS user postgres
local   all             postgres                                peer
local   all             all                                     scram-sha-256

# IPv4 & IPv6 TCP client connections strictly require SCRAM-SHA-256
host    all             all             127.0.0.1/32            scram-sha-256
host    all             all             ::1/128                 scram-sha-256
host    all             all             192.168.56.0/24         scram-sha-256

# Strict streaming replication rule: ONLY replicator from pg-replica (192.168.56.102/32)
host    replication     replicator      192.168.56.102/32       scram-sha-256
EOF

chown postgres:postgres "${HBA}"
chmod 0640 "${HBA}"
systemctl reload postgresql
REMOTE_HBA

  echo "\$ ssh ${HOST} \"sudo grep -v -E '^\\s*(#|\$)' /etc/postgresql/16/main/pg_hba.conf\""
  ssh "${HOST}" "sudo grep -v -E '^\s*(#|$)' /etc/postgresql/16/main/pg_hba.conf"
  echo ""

  echo "\$ ssh ${HOST} \"sudo -u postgres psql -P pager=off -c 'SELECT line_number, type, database, user_name, address, netmask, auth_method FROM pg_hba_file_rules;'\""
  ssh "${HOST}" "sudo -u postgres psql -P pager=off -c 'SELECT line_number, type, database, user_name, address, netmask, auth_method FROM pg_hba_file_rules;'"
  echo ""

  echo "--- [10.2] Execute Role Creation, Least-Privilege Grants & SCRAM Verification ---"
  ssh "${HOST}" "sudo -u postgres psql -v ON_ERROR_STOP=1 -a -P pager=off -d campus_store -f /tmp/part10_security.sql"
  echo ""

  echo "============================================================================"
  echo "--- [10.3] TCP (-h 127.0.0.1) Access Control Verification by Login User ---"
  echo "============================================================================"
  echo ""

  echo ">>> TEST A: cashier_user (Allowed: SELECT products, INSERT orders/order_items; Blocked: DELETE/UPDATE products, SELECT customers) <<<"
  ssh "${HOST}" "PGPASSWORD='Cash1er_Campus#2026_Pg' psql -h 127.0.0.1 -U cashier_user -d campus_store -a -P pager=off" <<'CASHIER_SQL'
SELECT current_user, session_user;

-- [ALLOWED] 1. Read catalog products (check stock of Product 3 before sale)
SELECT product_id, sku, name, price, stock AS stock_before_sale
FROM products
WHERE product_id = 3;

-- [ALLOWED] 2. Insert a new order and line item (SECURITY DEFINER trigger lowers stock)
BEGIN;
INSERT INTO orders (customer_id, status)
VALUES (1, 'paid')
RETURNING order_id, customer_id, order_date, status;

INSERT INTO order_items (order_id, product_id, quantity, unit_price)
VALUES (currval(pg_get_serial_sequence('orders', 'order_id')), 3, 2, 29.50)
RETURNING order_item_id, order_id, product_id, quantity, unit_price;
COMMIT;

-- Verify Product 3 stock decreased by 2 via SECURITY DEFINER trigger
SELECT product_id, sku, name, stock AS stock_after_sale
FROM products
WHERE product_id = 3;

-- [BLOCKED] 3. Attempt DELETE FROM products -> must be denied
DELETE FROM products WHERE product_id = 3;

-- [BLOCKED] 4. Attempt direct UPDATE on products -> must be denied
UPDATE products SET price = 1.00 WHERE product_id = 3;

-- [BLOCKED] 5. Attempt SELECT * FROM customers -> must be denied
SELECT * FROM customers LIMIT 3;
CASHIER_SQL
  echo ""

  echo ">>> TEST B: analyst_user (Allowed: SELECT v_order_summary & mv_monthly_sales; Blocked: SELECT products/customers) <<<"
  ssh "${HOST}" "PGPASSWORD='Analy5t_Campus#2026_Pg' psql -h 127.0.0.1 -U analyst_user -d campus_store -a -P pager=off" <<'ANALYST_SQL'
SELECT current_user, session_user;

-- [ALLOWED] 1. Query v_order_summary
SELECT order_id, customer_name, order_date, status, total_units, order_total
FROM v_order_summary
ORDER BY order_date DESC, order_id DESC
LIMIT 5;

-- [ALLOWED] 2. Query mv_monthly_sales
SELECT * FROM mv_monthly_sales ORDER BY sales_month;

-- [BLOCKED] 3. Attempt SELECT * FROM products -> must be denied
SELECT * FROM products LIMIT 3;

-- [BLOCKED] 4. Attempt SELECT * FROM customers -> must be denied
SELECT * FROM customers LIMIT 3;
ANALYST_SQL
  echo ""

  echo ">>> TEST C: admin_user (Full administrative privileges across tables, routines, and schema) <<<"
  ssh "${HOST}" "PGPASSWORD='Adm1n_Campus#2026_Pg' psql -h 127.0.0.1 -U admin_user -d campus_store -a -P pager=off -v ON_ERROR_STOP=1" <<'ADMIN_SQL'
SELECT current_user, session_user;

-- [ALLOWED] Full read/write/function access across protected tables
SELECT COUNT(*) AS total_customers FROM customers;
SELECT log_id, product_id, old_price, new_price, changed_at FROM price_log ORDER BY log_id;
SELECT get_customer_total(1) AS customer_1_total_via_admin;

-- Restore Product 3 stock (+2) using administrative UPDATE privilege
UPDATE products
SET stock = stock + 2
WHERE product_id = 3
RETURNING product_id, sku, name, stock AS admin_restored_stock;
ADMIN_SQL
} > "${LOG_FILE}" 2>&1

echo "Part 10 security verification logged to ${LOG_FILE}"
