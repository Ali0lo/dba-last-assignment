#!/usr/bin/env bash
set -euo pipefail

PRIMARY="ubuntu@192.168.56.101"
REPLICA="ubuntu@192.168.56.102"
REPL_PASS="Repl1cator_Campus#2026_Pg"
LOG_FILE="/Users/aliiskandarli/Documents/Coding/Projects/dba_final_task/logs/part9_replication.txt"

{
  echo "============================================================================"
  echo "CE-403 DBA Final Project — Part 9: Streaming Replication & Failover Log"
  echo "Primary: pg-primary (192.168.56.101) -> Replica: pg-replica (192.168.56.102)"
  echo "Generated: $(date -Iseconds)"
  echo "============================================================================"
  echo ""

  echo "--- [9.1] Configure pg-primary (192.168.56.101) for Streaming Replication ---"
  ssh "${PRIMARY}" "sudo bash -s" <<'PRIMARY_CONF'
set -euo pipefail
PGCONF="/etc/postgresql/16/main/postgresql.conf"
[ -f "${PGCONF}.orig" ] || cp "${PGCONF}" "${PGCONF}.orig"

set_pg_param() {
  local key="$1"
  local val="$2"
  if grep -q -E "^#?\s*${key}\s*=" "${PGCONF}"; then
    sed -i -E "s|^#?\s*${key}\s*=.*|${key} = ${val}|" "${PGCONF}"
  else
    echo "${key} = ${val}" >> "${PGCONF}"
  fi
}

set_pg_param "listen_addresses" "'*'"
set_pg_param "wal_level" "replica"
set_pg_param "max_wal_senders" "10"
set_pg_param "wal_keep_size" "'64MB'"
set_pg_param "password_encryption" "scram-sha-256"
PRIMARY_CONF

  echo "\$ ssh ${PRIMARY} \"grep -E '^(listen_addresses|wal_level|max_wal_senders|wal_keep_size|password_encryption)' /etc/postgresql/16/main/postgresql.conf\""
  ssh "${PRIMARY}" "grep -E '^(listen_addresses|wal_level|max_wal_senders|wal_keep_size|password_encryption)' /etc/postgresql/16/main/postgresql.conf"
  echo ""

  echo "--- Create 'replicator' Role with SCRAM-SHA-256 Password ---"
  ssh "${PRIMARY}" "sudo -u postgres psql -v ON_ERROR_STOP=1 -a -P pager=off" <<REPL_ROLE_SQL
SET password_encryption = 'scram-sha-256';
DO \$\$
BEGIN
    IF NOT EXISTS (SELECT 1 FROM pg_roles WHERE rolname = 'replicator') THEN
        CREATE ROLE replicator WITH REPLICATION LOGIN PASSWORD '${REPL_PASS}';
    ELSE
        ALTER ROLE replicator WITH REPLICATION LOGIN PASSWORD '${REPL_PASS}';
    END IF;
END;
\$\$;

SELECT rolname, rolreplication, rolcanlogin, SPLIT_PART(rolpassword, '\$', 1) AS hash_algo
FROM pg_authid
WHERE rolname = 'replicator';
REPL_ROLE_SQL
  echo ""

  echo "--- Verify Strict pg_hba.conf Replication Rule (ONLY 192.168.56.102/32) & Restart pg-primary ---"
  echo "\$ ssh ${PRIMARY} \"sudo grep -v -E '^\\s*(#|\$)' /etc/postgresql/16/main/pg_hba.conf\""
  ssh "${PRIMARY}" "sudo grep -v -E '^\s*(#|$)' /etc/postgresql/16/main/pg_hba.conf"
  echo ""

  echo "\$ ssh ${PRIMARY} \"sudo systemctl restart postgresql && ss -tlnp | grep 5432\""
  ssh "${PRIMARY}" "sudo systemctl restart postgresql && sudo ss -tlnp | grep 5432"
  echo ""

  echo "--- [9.2] Initialize Standby on pg-replica (192.168.56.102) via pg_basebackup ---"
  ssh "${REPLICA}" "sudo bash -s" <<'REPLICA_CONF'
set -euo pipefail
PGCONF="/etc/postgresql/16/main/postgresql.conf"
HBA="/etc/postgresql/16/main/pg_hba.conf"
[ -f "${PGCONF}.orig" ] || cp "${PGCONF}" "${PGCONF}.orig"
[ -f "${HBA}.orig" ] || cp "${HBA}" "${HBA}.orig"

sed -i -E "s|^#?\s*listen_addresses\s*=.*|listen_addresses = '*'|" "${PGCONF}"
sed -i -E "s|^#?\s*wal_level\s*=.*|wal_level = replica|" "${PGCONF}"
sed -i -E "s|^#?\s*max_wal_senders\s*=.*|max_wal_senders = 10|" "${PGCONF}"
sed -i -E "s|^#?\s*wal_keep_size\s*=.*|wal_keep_size = '64MB'|" "${PGCONF}"
sed -i -E "s|^#?\s*password_encryption\s*=.*|password_encryption = scram-sha-256|" "${PGCONF}"

cat > "${HBA}" <<'EOF'
local   all             postgres                                peer
local   all             all                                     scram-sha-256
host    all             all             127.0.0.1/32            scram-sha-256
host    all             all             ::1/128                 scram-sha-256
host    all             all             192.168.56.0/24         scram-sha-256
host    replication     replicator      192.168.56.101/32       scram-sha-256
EOF
chown postgres:postgres "${HBA}"
chmod 0640 "${HBA}"

systemctl stop postgresql
cd /tmp
find /var/lib/postgresql/16/main -mindepth 1 -delete
chmod 0700 /var/lib/postgresql/16/main
chown postgres:postgres /var/lib/postgresql/16/main
REPLICA_CONF

  echo "\$ ssh ${REPLICA} \"cd /tmp && sudo -u postgres PGPASSWORD='<REDACTED>' pg_basebackup -h 192.168.56.101 -U replicator -D /var/lib/postgresql/16/main -Fp -Xs -P -R\""
  ssh "${REPLICA}" "cd /tmp && sudo -u postgres env PGPASSWORD='${REPL_PASS}' pg_basebackup -h 192.168.56.101 -U replicator -D /var/lib/postgresql/16/main -Fp -Xs -P -R"
  echo ""

  echo "--- Verify standby.signal & postgresql.auto.conf Ownership and Start pg-replica ---"
  echo "\$ ssh ${REPLICA} \"sudo ls -la /var/lib/postgresql/16/main/standby.signal /var/lib/postgresql/16/main/postgresql.auto.conf\""
  ssh "${REPLICA}" "sudo ls -la /var/lib/postgresql/16/main/standby.signal /var/lib/postgresql/16/main/postgresql.auto.conf"
  echo ""

  echo "\$ ssh ${REPLICA} \"sudo systemctl start postgresql && sudo systemctl status postgresql@16-main --no-pager\""
  ssh "${REPLICA}" "sudo systemctl start postgresql && sudo systemctl status postgresql@16-main --no-pager"
  echo ""

  # Wait briefly for walreceiver handshake to reach 'streaming' state
  for i in $(seq 1 15); do
    STATE=$(ssh "${PRIMARY}" "sudo -u postgres psql -t -A -c \"SELECT state FROM pg_stat_replication WHERE client_addr = '192.168.56.102';\"" || true)
    if [ "${STATE}" = "streaming" ]; then
      break
    fi
    ping -c 1 -t 1 192.168.56.102 >/dev/null 2>&1 || true
  done

  echo "============================================================================"
  echo "--- [9.3] Prove Live Streaming Replication & Standby Read-Only Protection ---"
  echo "============================================================================"
  echo ""

  echo "(a) On pg-primary (192.168.56.101): Query pg_stat_replication"
  ssh "${PRIMARY}" "sudo -u postgres psql -a -P pager=off -c \"SELECT pid, usename, application_name, client_addr, state, sync_state, sent_lsn, replay_lsn FROM pg_stat_replication;\""
  echo ""

  echo "(b) On pg-primary (192.168.56.101): Insert new product 'REPL-HOODIE-01'"
  ssh "${PRIMARY}" "sudo -u postgres psql -v ON_ERROR_STOP=1 -a -P pager=off -d campus_store -c \"INSERT INTO products (category_id, name, sku, price, stock) VALUES (4, 'Limited Edition Replication Hoodie', 'REPL-HOODIE-01', 64.00, 25) RETURNING product_id, category_id, sku, name, price, stock;\""
  echo ""

  echo "(b-verify) Immediately query 'REPL-HOODIE-01' (and replicated Part 10 roles) on pg-replica (192.168.56.102):"
  ssh "${REPLICA}" "sudo -u postgres psql -v ON_ERROR_STOP=1 -a -P pager=off -d campus_store -c \"SELECT product_id, category_id, sku, name, price, stock FROM products WHERE sku = 'REPL-HOODIE-01';\" -c \"SELECT rolname, rolcanlogin FROM pg_roles WHERE rolname IN ('store_admin', 'cashier', 'analyst', 'admin_user', 'cashier_user', 'analyst_user', 'replicator') ORDER BY rolname;\""
  echo ""

  echo "(c) On pg-replica (192.168.56.102): Confirm pg_is_in_recovery() = t & attempt blocked write"
  ssh "${REPLICA}" "sudo -u postgres psql -a -P pager=off -d campus_store" <<'STANDBY_RO_SQL'
SELECT pg_is_in_recovery();

-- Attempt direct INSERT on read-only standby -> must fail with read-only transaction error
INSERT INTO products (category_id, name, sku, price, stock)
VALUES (5, 'Unauthorized Standby Write Test', 'STANDBY-DENY-01', 15.00, 10);
STANDBY_RO_SQL
  echo ""
} > "${LOG_FILE}" 2>&1

echo "Part 9 streaming replication setup & verification logged to ${LOG_FILE}"
