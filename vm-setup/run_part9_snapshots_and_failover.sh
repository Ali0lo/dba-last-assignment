#!/usr/bin/env bash
set -euo pipefail

REPLICA="ubuntu@192.168.56.102"
LOG_FILE="/Users/aliiskandarli/Documents/Coding/Projects/dba_final_task/logs/part9_replication.txt"

{
  echo "============================================================================"
  echo "--- [9.4] Take Live 'pre-failover' Snapshots on BOTH VMs Before Failover ---"
  echo "============================================================================"
  echo ""

  echo "\$ VBoxManage snapshot pg-primary take pre-failover --description=\"Online streaming replication primary before failover\""
  VBoxManage snapshot pg-primary take pre-failover --description="Online streaming replication primary before failover"
  echo ""

  echo "\$ VBoxManage snapshot pg-replica take pre-failover --description=\"Online streaming replication standby before failover\""
  VBoxManage snapshot pg-replica take pre-failover --description="Online streaming replication standby before failover"
  echo ""

  echo "\$ VBoxManage snapshot pg-primary list"
  VBoxManage snapshot pg-primary list
  echo ""

  echo "\$ VBoxManage snapshot pg-replica list"
  VBoxManage snapshot pg-replica list
  echo ""

  echo "============================================================================"
  echo "--- [9.5] Execute Manual Failover: Shut Down pg-primary & Promote pg-replica ---"
  echo "============================================================================"
  echo ""

  echo "\$ VBoxManage controlvm pg-primary acpipowerbutton"
  VBoxManage controlvm pg-primary acpipowerbutton

  POWERED_OFF=0
  for i in $(seq 1 15); do
    if VBoxManage showvminfo pg-primary --machinereadable | grep -q '^VMState="poweroff"'; then
      POWERED_OFF=1
      break
    fi
    /usr/bin/python3 -c "import time; time.sleep(1)"
  done

  if [ "${POWERED_OFF}" -ne 1 ]; then
    echo "ACPI shutdown did not complete in time; forcing VBoxManage controlvm pg-primary poweroff..."
    VBoxManage controlvm pg-primary poweroff
  else
    echo "pg-primary cleanly powered off via ACPI shutdown."
  fi
  echo ""

  echo "\$ VBoxManage list runningvms"
  VBoxManage list runningvms
  echo ""

  echo "--- Promote pg-replica (192.168.56.102) to Primary & Verify Read/Write Capability ---"
  ssh "${REPLICA}" "sudo -u postgres psql -v ON_ERROR_STOP=1 -a -P pager=off -d campus_store" <<'FAILOVER_SQL'
-- Promote standby to standalone read-write primary
SELECT pg_promote(wait => true, wait_seconds => 30);

-- Confirm recovery mode is now false (f)
SELECT pg_is_in_recovery();

-- Insert post-failover product 'FAILOVER-MUG-01' on the newly promoted primary
INSERT INTO products (category_id, name, sku, price, stock)
VALUES (5, 'Failover Recovery Commemorative Mug', 'FAILOVER-MUG-01', 15.00, 40)
RETURNING product_id, category_id, sku, name, price, stock;

-- Query both pre-failover replicated item and post-failover item on promoted pg-replica
SELECT product_id, sku, name, price, stock
FROM products
WHERE sku IN ('REPL-HOODIE-01', 'FAILOVER-MUG-01')
ORDER BY product_id;
FAILOVER_SQL
} >> "${LOG_FILE}" 2>&1

echo "Part 9 snapshots and manual failover logged to ${LOG_FILE}"
