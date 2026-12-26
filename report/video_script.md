# CE-403 DBA Final Project — Live Video Spoken Cheat Sheet (~5.5 Minutes)

> **Ready-to-Record Launch Command** *(VMs are already restored to `pre-failover` & streaming)*:
> ```bash
> ./scripts/live_demo.sh
> ```
> *(Notice the color-coded badges on every line: blue `[PG-PRIMARY 192.168.56.101]`, amber `[PG-REPLICA 192.168.56.102]`, and grey `[MAC HOST — VirtualBox]`.)*

---

### Intro (~45s — Title Banner on Screen)
- *"Hello, this is my CE-403 Database Administration final project for the University Campus Store, running PostgreSQL 16 across two Ubuntu 24.04 ARM64 virtual machines in VirtualBox."*
- *"Our normalized 3NF schema manages `customers`, `categories`, `products`, `orders`, `order_items`, and an automated `price_log` audit table, backed by B-Tree indexing, ACID transactions, `SCRAM-SHA-256` authentication, least-privilege roles, and verified `pg_dump` disaster recovery."*
- *"In this live terminal walkthrough, I will verify our two-node cluster, prove real-time physical streaming replication from `pg-primary` (`192.168.56.101`) to `pg-replica` (`192.168.56.102`), simulate a hard primary failure, and execute manual failover."*

---

### Press `[ENTER]` → Step 1: Active VMs, Ping & PostgreSQL 16 Health (~45s)
- *"First, `VBoxManage list runningvms` confirms both `pg-primary` and `pg-replica` are running simultaneously on our host-only network."*
- *"Bidirectional `ping` checks between `192.168.56.101` and `192.168.56.102` succeed with sub-millisecond latency and zero packet loss, and `systemctl status postgresql` with `pg_lsclusters` shows cluster `16/main` online on port 5432 on both servers."*

---

### Press `[ENTER]` → Step 2: Replication Config Proof & `pg_stat_replication` (~50s)
- *"Before testing data flow, Step 2 verifies our active replication configuration: `pg-primary` runs with `wal_level = replica`, `max_wal_senders = 10`, and a strict `pg_hba.conf` rule permitting `replicator` via `scram-sha-256` exclusively from `192.168.56.102/32`."*
- *"On `pg-replica`, `standby.signal` and `postgresql.auto.conf` are active inside the data directory, and `pg_stat_replication` on the primary confirms `192.168.56.102` is in `streaming` state with `sent_lsn` equal to `replay_lsn`—zero replication lag."*

---

### Press `[ENTER]` → Step 3: Live Write on Primary → Instant Read on Replica (~50s)
- *"Now I insert a new product, `LIVE-DEMO-ITEM`, on `pg-primary`; notice `SELECT inet_server_addr(), pg_is_in_recovery()` confirms PostgreSQL at `192.168.56.101` is answering with `pg_is_in_recovery = false`."*
- *"Immediately querying `pg-replica`, PostgreSQL proves its own server IP is `192.168.56.102` with `pg_is_in_recovery = true`, and it already returns `LIVE-DEMO-ITEM` at price `79.00` and stock `15` in real time."*

---

### Press `[ENTER]` → Step 4: Hot Standby Read-Only Protection (~40s)
- *"Step 4 verifies standby write protection on `192.168.56.102`: `inet_server_addr()` and `pg_is_in_recovery()` confirm we are connected directly to the standby in recovery mode."*
- *"When we attempt an `INSERT` on `pg-replica`, PostgreSQL immediately rejects it with `ERROR: cannot execute INSERT in a read-only transaction`, preventing split-brain writes."*

---

### Press `[ENTER]` → Step 5: Simulate Hard Primary Outage & Confirm Offline (~40s)
- *"Next, we simulate an abrupt primary server crash using `VBoxManage controlvm pg-primary poweroff`."*
- *"`VBoxManage list runningvms` shows only `pg-replica` remains running, and pinging `192.168.56.101` from `pg-replica` times out at 100% packet loss—visibly confirming `pg-primary` is completely down."*

---

### Press `[ENTER]` → Step 6: Manual Failover (`pg_promote`) & Post-Failover Write (~60s)
- *"Finally, we promote `pg-replica` to primary with `SELECT pg_promote()`, which returns `true`, and `SELECT inet_server_addr(), pg_is_in_recovery()` on `192.168.56.102` immediately flips `pg_is_in_recovery` from `true` to `false`."*
- *"Inserting `POST-FAILOVER-ITEM` on `192.168.56.102` now succeeds, and our final query returns both `LIVE-DEMO-ITEM` from before the outage and `POST-FAILOVER-ITEM` after promotion—proving complete read-write failover with zero data loss."*
