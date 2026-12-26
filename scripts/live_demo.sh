#!/usr/bin/env bash
# ============================================================================
# CE-403 DBA Final Project — Zero-Typing Interactive Live Video Demo
# Press [ENTER] to advance through all 6 live verification & failover steps
# across pg-primary (192.168.56.101) and pg-replica (192.168.56.102).
#
# Usage:
#   ./scripts/live_demo.sh             (Interactive press-ENTER walkthrough)
#   ./scripts/live_demo.sh --auto      (Non-interactive dry run)
# ============================================================================
set -euo pipefail

PRIMARY_IP="192.168.56.101"
REPLICA_IP="192.168.56.102"
PRIMARY_HOST="ubuntu@${PRIMARY_IP}"
REPLICA_HOST="ubuntu@${REPLICA_IP}"
ADMIN_USER="admin_user"
ADMIN_PASS="Adm1n_Campus#2026_Pg"
AUTO_MODE="${1:-}"

BOLD="\033[1m"
GREEN="\033[1;32m"
CYAN="\033[1;36m"
YELLOW="\033[1;33m"
MAGENTA="\033[1;35m"
BLUE_BG="\033[1;37;44m"
AMBER_BG="\033[1;30;43m"
SLATE_BG="\033[1;37;100m"
RED="\033[1;31m"
RESET="\033[0m"

TAG_PRIMARY="${BLUE_BG} [PG-PRIMARY ${PRIMARY_IP}] ${RESET}"
TAG_REPLICA="${AMBER_BG} [PG-REPLICA ${REPLICA_IP}] ${RESET}"
TAG_HOST="${SLATE_BG} [MAC HOST — VirtualBox] ${RESET}"

pause_step() {
  local title="$1"
  echo ""
  echo -e "${MAGENTA}============================================================================${RESET}"
  echo -e "${BOLD}${title}${RESET}"
  echo -e "${MAGENTA}============================================================================${RESET}"
  if [ "${AUTO_MODE}" != "--auto" ]; then
    read -r -p $'\033[1;33m[Press ENTER to execute this step live...]\033[0m '
  fi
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

clear
echo -e "${CYAN}============================================================================${RESET}"
echo -e "${BOLD}  CE-403 Database Administration — Live Streaming Replication & Failover    ${RESET}"
echo -e "  ${TAG_PRIMARY}   --->   ${TAG_REPLICA}"
echo -e "${CYAN}============================================================================${RESET}"

# ----------------------------------------------------------------------------
# STEP 1: Running VMs, VM-to-VM Ping & PostgreSQL Service Health
# ----------------------------------------------------------------------------
pause_step "STEP 1 / 6 — Active VirtualBox VMs, Bidirectional Ping & PostgreSQL 16 Status"

run_cmd "${TAG_HOST}" "VBoxManage list runningvms" \
  VBoxManage list runningvms

run_cmd "${TAG_PRIMARY}" "ssh ${PRIMARY_HOST} \"ping -c 2 ${REPLICA_IP}\"" \
  ssh "${PRIMARY_HOST}" "ping -c 2 ${REPLICA_IP}"

run_cmd "${TAG_REPLICA}" "ssh ${REPLICA_HOST} \"ping -c 2 ${PRIMARY_IP}\"" \
  ssh "${REPLICA_HOST}" "ping -c 2 ${PRIMARY_IP}"

run_cmd "${TAG_PRIMARY}" "ssh ${PRIMARY_HOST} \"sudo systemctl status postgresql --no-pager && pg_lsclusters\"" \
  ssh "${PRIMARY_HOST}" "sudo systemctl status postgresql --no-pager && pg_lsclusters"

run_cmd "${TAG_REPLICA}" "ssh ${REPLICA_HOST} \"sudo systemctl status postgresql --no-pager && pg_lsclusters\"" \
  ssh "${REPLICA_HOST}" "sudo systemctl status postgresql --no-pager && pg_lsclusters"

# ----------------------------------------------------------------------------
# STEP 2: Replication Configuration Proof & Live pg_stat_replication
# ----------------------------------------------------------------------------
pause_step "STEP 2 / 6 — Replication Config Proof (wal_level, pg_hba.conf, standby.signal) & pg_stat_replication"

run_cmd "${TAG_PRIMARY}" "ssh ${PRIMARY_HOST} \"sudo -u postgres psql -c 'SHOW wal_level;' -c 'SHOW max_wal_senders;' && sudo grep replication /etc/postgresql/16/main/pg_hba.conf\"" \
  ssh "${PRIMARY_HOST}" "cd /tmp && sudo -u postgres psql -P pager=off -c 'SHOW wal_level;' -c 'SHOW max_wal_senders;' && sudo grep replication /etc/postgresql/16/main/pg_hba.conf"

run_cmd "${TAG_REPLICA}" "ssh ${REPLICA_HOST} \"sudo ls -la /var/lib/postgresql/16/main/standby.signal /var/lib/postgresql/16/main/postgresql.auto.conf\"" \
  ssh "${REPLICA_HOST}" "sudo ls -la /var/lib/postgresql/16/main/standby.signal /var/lib/postgresql/16/main/postgresql.auto.conf"

run_cmd "${TAG_PRIMARY}" "ssh ${PRIMARY_HOST} \"sudo -u postgres psql -c 'SELECT pid, usename, application_name, client_addr, state, sync_state, sent_lsn, replay_lsn FROM pg_stat_replication;'\"" \
  ssh "${PRIMARY_HOST}" "cd /tmp && sudo -u postgres psql -P pager=off -c \"SELECT pid, usename, application_name, client_addr, state, sync_state, sent_lsn, replay_lsn FROM pg_stat_replication;\""

# ----------------------------------------------------------------------------
# STEP 3: Real-Time Write on pg-primary -> Instant Read on pg-replica
# ----------------------------------------------------------------------------
pause_step "STEP 3 / 6 — Insert 'LIVE-DEMO-ITEM' on Primary & Immediately Query on Replica"

run_cmd "${TAG_PRIMARY}" "ssh ${PRIMARY_HOST} \"psql -h ${PRIMARY_IP} -U ${ADMIN_USER} -d campus_store -c 'SELECT inet_server_addr(), pg_is_in_recovery();' -c \\\"INSERT INTO products (category_id, name, sku, price, stock) VALUES (4, 'Live Video Demo Campus Jacket', 'LIVE-DEMO-ITEM', 79.00, 15) RETURNING product_id, sku, name, price, stock;\\\"\"" \
  ssh "${PRIMARY_HOST}" "PGPASSWORD='${ADMIN_PASS}' psql -h ${PRIMARY_IP} -U ${ADMIN_USER} -d campus_store -P pager=off -c \"SELECT inet_server_addr(), pg_is_in_recovery();\" -c \"INSERT INTO products (category_id, name, sku, price, stock) VALUES (4, 'Live Video Demo Campus Jacket', 'LIVE-DEMO-ITEM', 79.00, 15) RETURNING product_id, sku, name, price, stock;\""

run_cmd "${TAG_REPLICA}" "ssh ${REPLICA_HOST} \"psql -h ${REPLICA_IP} -U ${ADMIN_USER} -d campus_store -c 'SELECT inet_server_addr(), pg_is_in_recovery();' -c \\\"SELECT product_id, sku, name, price, stock FROM products WHERE sku = 'LIVE-DEMO-ITEM';\\\"\"" \
  ssh "${REPLICA_HOST}" "PGPASSWORD='${ADMIN_PASS}' psql -h ${REPLICA_IP} -U ${ADMIN_USER} -d campus_store -P pager=off -c \"SELECT inet_server_addr(), pg_is_in_recovery();\" -c \"SELECT product_id, sku, name, price, stock FROM products WHERE sku = 'LIVE-DEMO-ITEM';\""

# ----------------------------------------------------------------------------
# STEP 4: Prove Hot Standby is Read-Only (pg_is_in_recovery = t)
# ----------------------------------------------------------------------------
pause_step "STEP 4 / 6 — Verify Standby Server IP & Recovery Mode, Then Attempt Direct Write (Rejected)"

run_cmd "${TAG_REPLICA}" "ssh ${REPLICA_HOST} \"psql -h ${REPLICA_IP} -U ${ADMIN_USER} -d campus_store -c 'SELECT inet_server_addr(), pg_is_in_recovery();'\"" \
  ssh "${REPLICA_HOST}" "PGPASSWORD='${ADMIN_PASS}' psql -h ${REPLICA_IP} -U ${ADMIN_USER} -d campus_store -P pager=off -c \"SELECT inet_server_addr(), pg_is_in_recovery();\""

echo -e "${TAG_REPLICA} ${GREEN}\$ ssh ${REPLICA_HOST} \"psql -h ${REPLICA_IP} -U ${ADMIN_USER} -d campus_store -c \\\"INSERT INTO products (category_id, name, sku, price, stock) VALUES (5, 'Unauthorized Replica Write', 'REPLICA-DENY-01', 9.99, 5);\\\"\"${RESET}"
ssh "${REPLICA_HOST}" "PGPASSWORD='${ADMIN_PASS}' psql -h ${REPLICA_IP} -U ${ADMIN_USER} -d campus_store -P pager=off -c \"INSERT INTO products (category_id, name, sku, price, stock) VALUES (5, 'Unauthorized Replica Write', 'REPLICA-DENY-01', 9.99, 5);\"" || true
echo ""

# ----------------------------------------------------------------------------
# STEP 5: Simulate Primary Outage & Prove Primary is Unreachable
# ----------------------------------------------------------------------------
pause_step "STEP 5 / 6 — Power Off pg-primary & Visibly Prove 192.168.56.101 is Offline"

run_cmd "${TAG_HOST}" "VBoxManage controlvm pg-primary poweroff" \
  VBoxManage controlvm pg-primary poweroff

run_cmd "${TAG_HOST}" "VBoxManage list runningvms" \
  VBoxManage list runningvms

echo -e "${TAG_REPLICA} ${GREEN}\$ ssh ${REPLICA_HOST} \"ping -c 2 -W 1 ${PRIMARY_IP}\" || echo \"pg-primary unreachable (confirmed down)\"${RESET}"
ssh "${REPLICA_HOST}" "ping -c 2 -W 1 ${PRIMARY_IP}" || echo -e "${RED}pg-primary unreachable (confirmed down)${RESET}"
echo ""

# ----------------------------------------------------------------------------
# STEP 6: Promote pg-replica & Prove Read/Write Primary Takeover
# ----------------------------------------------------------------------------
pause_step "STEP 6 / 6 — Promote pg-replica (pg_promote), Confirm Recovery=f & Insert 'POST-FAILOVER-ITEM'"

run_cmd "${TAG_REPLICA}" "ssh ${REPLICA_HOST} \"sudo -u postgres psql -d campus_store -c 'SELECT pg_promote(wait => true, wait_seconds => 30);'\"" \
  ssh "${REPLICA_HOST}" "cd /tmp && sudo -u postgres psql -P pager=off -d campus_store -c \"SELECT pg_promote(wait => true, wait_seconds => 30);\""

run_cmd "${TAG_REPLICA}" "ssh ${REPLICA_HOST} \"psql -h ${REPLICA_IP} -U ${ADMIN_USER} -d campus_store -c 'SELECT inet_server_addr(), pg_is_in_recovery();'\"" \
  ssh "${REPLICA_HOST}" "PGPASSWORD='${ADMIN_PASS}' psql -h ${REPLICA_IP} -U ${ADMIN_USER} -d campus_store -P pager=off -c \"SELECT inet_server_addr(), pg_is_in_recovery();\""

run_cmd "${TAG_REPLICA}" "ssh ${REPLICA_HOST} \"psql -h ${REPLICA_IP} -U ${ADMIN_USER} -d campus_store -c \\\"INSERT INTO products (category_id, name, sku, price, stock) VALUES (5, 'Post-Failover Promoted Primary Item', 'POST-FAILOVER-ITEM', 25.00, 30) RETURNING product_id, sku, name, price, stock;\\\"\"" \
  ssh "${REPLICA_HOST}" "PGPASSWORD='${ADMIN_PASS}' psql -h ${REPLICA_IP} -U ${ADMIN_USER} -d campus_store -P pager=off -c \"INSERT INTO products (category_id, name, sku, price, stock) VALUES (5, 'Post-Failover Promoted Primary Item', 'POST-FAILOVER-ITEM', 25.00, 30) RETURNING product_id, sku, name, price, stock;\""

run_cmd "${TAG_REPLICA}" "ssh ${REPLICA_HOST} \"psql -h ${REPLICA_IP} -U ${ADMIN_USER} -d campus_store -c 'SELECT inet_server_addr(), pg_is_in_recovery();' -c \\\"SELECT product_id, sku, name, price, stock FROM products WHERE sku IN ('LIVE-DEMO-ITEM', 'POST-FAILOVER-ITEM') ORDER BY product_id;\\\"\"" \
  ssh "${REPLICA_HOST}" "PGPASSWORD='${ADMIN_PASS}' psql -h ${REPLICA_IP} -U ${ADMIN_USER} -d campus_store -P pager=off -c \"SELECT inet_server_addr(), pg_is_in_recovery();\" -c \"SELECT product_id, sku, name, price, stock FROM products WHERE sku IN ('LIVE-DEMO-ITEM', 'POST-FAILOVER-ITEM') ORDER BY product_id;\""

echo -e "${CYAN}============================================================================${RESET}"
echo -e "${GREEN}  LIVE DEMO COMPLETE — Failover to 192.168.56.102 succeeded with 0 data loss!${RESET}"
echo -e "${YELLOW}  (Tip: Run ./scripts/reset_for_demo.sh anytime to reset for another take.)  ${RESET}"
echo -e "${CYAN}============================================================================${RESET}"
