#!/usr/bin/env bash
# ============================================================================
# CE-403 DBA Final Project — Pre-Recording Environment Reset
# Restores both pg-primary (192.168.56.101) and pg-replica (192.168.56.102)
# to their online 'pre-failover' snapshots, starts both VMs headless, and
# verifies SSH + active physical streaming replication.
#
# Usage: ./scripts/reset_for_demo.sh
# ============================================================================
set -euo pipefail

PRIMARY_IP="192.168.56.101"
REPLICA_IP="192.168.56.102"
PRIMARY_HOST="ubuntu@${PRIMARY_IP}"
REPLICA_HOST="ubuntu@${REPLICA_IP}"

BOLD="\033[1m"
GREEN="\033[1;32m"
CYAN="\033[1;36m"
YELLOW="\033[1;33m"
RESET="\033[0m"

echo -e "${CYAN}==> [1/4] Powering off any currently running VMs...${RESET}"
for vm in pg-primary pg-replica; do
  if VBoxManage list runningvms | grep -q "\"${vm}\""; then
    echo "    Stopping ${vm}..."
    VBoxManage controlvm "${vm}" poweroff
  fi
done

echo -e "${CYAN}==> [2/4] Restoring 'pre-failover' snapshots on pg-primary and pg-replica...${RESET}"
VBoxManage snapshot pg-primary restore pre-failover
VBoxManage snapshot pg-replica restore pre-failover

echo -e "${CYAN}==> [3/4] Starting pg-primary and pg-replica in headless mode...${RESET}"
VBoxManage startvm pg-primary --type=headless
VBoxManage startvm pg-replica --type=headless

echo -e "${CYAN}==> [4/4] Verifying SSH connectivity and active WAL streaming replication...${RESET}"
for ip in "${PRIMARY_IP}" "${REPLICA_IP}"; do
  READY=0
  for _ in $(seq 1 25); do
    ping -c 1 -t 1 "${ip}" >/dev/null 2>&1 || true
    if ssh -o ConnectTimeout=3 "ubuntu@${ip}" "sudo systemctl is-active postgresql >/dev/null" 2>/dev/null; then
      READY=1
      break
    fi
  done
  if [ "${READY}" -ne 1 ]; then
    echo "ERROR: SSH or PostgreSQL did not become ready on ${ip}"
    exit 1
  fi
done

STREAM_OK=0
for _ in $(seq 1 20); do
  STATE=$(ssh "${PRIMARY_HOST}" "cd /tmp && sudo -u postgres psql -t -A -c \"SELECT state FROM pg_stat_replication WHERE client_addr = '${REPLICA_IP}';\"" || true)
  if [ "${STATE}" = "streaming" ]; then
    STREAM_OK=1
    break
  fi
  /usr/bin/python3 -c "import time; time.sleep(1)"
done

if [ "${STREAM_OK}" -ne 1 ]; then
  echo "ERROR: pg-replica did not reach 'streaming' state in pg_stat_replication!"
  exit 1
fi

echo ""
ssh "${PRIMARY_HOST}" "cd /tmp && sudo -u postgres psql -P pager=off -c \"SELECT pid, usename, client_addr, state, sync_state, sent_lsn, replay_lsn FROM pg_stat_replication;\""

echo -e "${GREEN}============================================================${RESET}"
echo -e "${GREEN}  READY TO RECORD — Both VMs online & actively streaming!   ${RESET}"
echo -e "${GREEN}  Run next:  ./scripts/live_demo.sh                         ${RESET}"
echo -e "${GREEN}============================================================${RESET}"
