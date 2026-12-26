#!/usr/bin/env bash
set -euo pipefail

LOG_FILE="/Users/aliiskandarli/Documents/Coding/Projects/dba_final_task/logs/part1_setup.txt"
mkdir -p "$(dirname "$LOG_FILE")"

run_logged() {
  echo "$ $*"
  "$@"
  echo ""
}

{
  echo "========================================================================"
  echo "CE-403 DBA Final Project - Phase 1: Environment & PostgreSQL 16 Setup"
  echo "Generated: $(date -Iseconds)"
  echo "========================================================================"
  echo ""

  echo "--- [1] Host Architecture & VirtualBox Environment ---"
  run_logged uname -m
  run_logged VBoxManage --version
  run_logged VBoxManage list vms
  run_logged VBoxManage list runningvms
  run_logged VBoxManage list hostonlynets

  echo "--- [2] SSH & System Verification on pg-primary (192.168.56.101) ---"
  run_logged ssh ubuntu@192.168.56.101 "hostname && lsb_release -ds && uname -mrs && echo CPUs: \$(nproc) && free -h && df -h / && ip -4 -br addr"

  echo "--- [3] SSH & System Verification on pg-replica (192.168.56.102) ---"
  run_logged ssh ubuntu@192.168.56.102 "hostname && lsb_release -ds && uname -mrs && echo CPUs: \$(nproc) && free -h && df -h / && ip -4 -br addr"

  echo "--- [4] VM-to-VM Network Connectivity (Bidirectional Ping) ---"
  run_logged ssh ubuntu@192.168.56.101 "ping -c 4 192.168.56.102 && ping -c 2 pg-replica"
  run_logged ssh ubuntu@192.168.56.102 "ping -c 4 192.168.56.101 && ping -c 2 pg-primary"

  echo "--- [5] PostgreSQL 16 Status on pg-primary (192.168.56.101) ---"
  run_logged ssh ubuntu@192.168.56.101 "dpkg -l | grep postgresql && psql --version && pg_lsclusters && sudo systemctl is-enabled postgresql && sudo systemctl status postgresql --no-pager && sudo systemctl status postgresql@16-main --no-pager && sudo -u postgres psql -c 'SELECT version();'"

  echo "--- [6] PostgreSQL 16 Status on pg-replica (192.168.56.102) ---"
  run_logged ssh ubuntu@192.168.56.102 "dpkg -l | grep postgresql && psql --version && pg_lsclusters && sudo systemctl is-enabled postgresql && sudo systemctl status postgresql --no-pager && sudo systemctl status postgresql@16-main --no-pager && sudo -u postgres psql -c 'SELECT version();'"
} > "$LOG_FILE" 2>&1

echo "Phase 1 verification logged to $LOG_FILE"
