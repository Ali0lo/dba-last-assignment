# CE-403 DBA Final Project — Full Parts 1–10 Spoken Video Script (~9:15 Total)

> **Pre-Recording Setup (takes 10 seconds):**
> 1. Open `assets/er_diagram.png` in macOS **Preview** in the background so you can `Cmd+Tab` to it cleanly during Step 2.
> 2. Open your Mac Terminal in `/Users/aliiskandarli/Documents/Coding/Projects/dba_final_task` (zoom font slightly with `Cmd +` so tables look crisp on video) and run:
>    ```bash
>    ./scripts/live_demo.sh
>    ```
> 3. Hit **Record** while the Title Banner is on screen. Each `[ENTER]` clears the screen and runs the next stage live.

---

### `[0:00 – 0:30]` Intro — Title Card on Screen (30s)
- "Hello Professor, my name is **Ali Iskandarli**, and this is my CE-403 Database Administration final project."
- "I built and administered a complete PostgreSQL 16 database system called `campus_store` for a university bookstore, deployed across two Ubuntu 24.04 ARM64 virtual machines in VirtualBox: `pg-primary` at `192.168.56.101` and `pg-replica` at `192.168.56.102`."
- "Over the next nine minutes, I will walk live through all ten parts of the project—from VM architecture and 3NF design to indexing, triggers, ACID transactions, backups, SCRAM security, streaming replication, and manual failover."

---

### `[0:30 – 1:15]` Press `[ENTER]` → Step 1 (Part 1: Servers, Networking & Snapshots) (45s)
- "Starting with Part 1, `VBoxManage list runningvms` confirms both `pg-primary` and `pg-replica` are running headless on our host-only network."
- "You can also see our `clean-install` baseline snapshot saved right after the fresh PostgreSQL 16 installation, alongside our `pre-failover` snapshot."
- "Both Linux servers ping each other with sub-millisecond latency and zero packet loss, and `pg_lsclusters` confirms PostgreSQL 16 cluster `16/main` is active and listening on port 5432 on both machines."

---

### `[1:15 – 2:10]` Press `[ENTER]` → Step 2 (Part 2: ER Diagram & 3NF) → `Cmd+Tab` to Preview (55s)
- *(Switch briefly to `er_diagram.png` in Preview)* "For Part 2, here is our Entity-Relationship Diagram covering all six tables: `customers`, `categories`, `products`, `orders`, `order_items`, and our `price_log` audit table."
- "Notice how `orders` and `products` have a conceptual many-to-many relationship—one order can contain several products, and one product appears across many orders. We resolve that cleanly with the `order_items` associative table, decomposing it into two one-to-many foreign-key relationships with a composite `UNIQUE (order_id, product_id)` constraint."
- "The schema is strictly in Third Normal Form: every column holds atomic values for 1NF, every non-key attribute depends on the full key with no partial dependencies for 2NF, and there are zero transitive dependencies—category details live only in `categories`, customer details live only in `customers`, and order totals are computed dynamically rather than stored redundantly." *(Switch back to Terminal)*

---

### `[2:10 – 2:55]` Press `[ENTER]` → Step 3 (Part 3: Schema Constraints & Seeded Data) (45s)
- "Moving to Part 3 on `pg-primary`, `\dt` lists our six tables, and `\d products` shows how we enforce data integrity right inside PostgreSQL."
- "Every product requires a valid foreign key to `categories` with `ON DELETE RESTRICT`, `UNIQUE` constraints on both `name` and `sku`, `NOT NULL` defaults, and `CHECK` constraints guaranteeing `price > 0` and `stock >= 0`."
- "Below that are our live table counts—including over 20,000 orders from our indexing benchmark—and our twelve seeded campus customers, where customers 11 and 12 intentionally have zero orders so we can test outer-join reporting next."

---

### `[2:55 – 3:50]` Press `[ENTER]` → Step 4 (Part 4: Store Manager Analytical Queries) (55s)
- "In Part 4 we wrote ten analytical queries for the store manager; here are four representative ones running live."
- "First, Query 3 uses a `LEFT JOIN` filtering `WHERE o.order_id IS NULL` to immediately surface the two registered students—Nigar Mammadova and Tural Hasanli—who have never placed an order."
- "Second, Query 5 uses a `WITH` Common Table Expression to aggregate order counts and total spending per customer, ranked highest to lowest."
- "Third, Query 7 combines `GROUP BY` and `HAVING` to filter only product categories whose revenue exceeds 350 dollars—excluding lower-volume stationery."
- "And fourth, Query 9 uses the `DENSE_RANK()` window function partitioned by category to rank our top-selling items inside each department without collapsing the individual product rows."

---

### `[3:50 – 4:35]` Press `[ENTER]` → Step 5 (Part 5: B-Tree Indexing & `EXPLAIN ANALYZE`) (45s)
- "For Part 5, we loaded 20,000 historical orders spanning 2023 and 2024 using `generate_series` and ran `ANALYZE` so the query planner had realistic table statistics without touching `enable_seqscan`."
- "Before adding an index, filtering orders for a single day—May 15, 2024—forced a full `Seq Scan` across the entire table, discarding 19,992 non-matching rows and taking `0.698` milliseconds."
- "After creating the B-Tree index `idx_orders_order_date`, you can see PostgreSQL automatically chooses an `Index Scan`, jumping straight to those 28 matching rows in roughly `0.03` milliseconds—a **24-times speedup**."

---

### `[4:35 – 5:25]` Press `[ENTER]` → Step 6 (Part 6: Functions, Stored Procedures & Triggers) (50s)
- "Part 6 moves core business logic into the database engine."
- "First, `get_customer_total(1)` calculates Customer 1's lifetime spending, and we check Product 1's current stock right before placing an order."
- "Next, we invoke our stored procedure `CALL place_order(1, ARRAY[1], ARRAY[1])`. Notice the procedure itself only inserts the order header and line item—it relies completely on our `AFTER INSERT` trigger `trg_after_order_item_insert` to subtract stock so inventory is never decremented twice. Product 1's stock drops cleanly by exactly 1 unit, and Customer 1's total increases automatically."
- "Finally, updating Product 1's price by one dollar fires our `AFTER UPDATE OF price` audit trigger, which immediately logs the product ID, old price, new price, and timestamp into `price_log`."

---

### `[5:25 – 6:20]` Press `[ENTER]` → Step 7 (Part 7: ACID Transactions, Concurrency & Views) (55s)
- "In Part 7 we test transactional atomicity, isolation, and views."
- "Here we open a `BEGIN` block and attempt to order 500 windbreakers when only 18 are in stock. Our stock-decrement trigger hits the `CHECK (stock >= 0)` constraint, PostgreSQL aborts the statement, and after `ROLLBACK` you can see Product 12's stock remains untouched at 18 and no orphan order header was left behind."
- "Below that, our regular view `v_order_summary` immediately reflects the order we just placed in Step 6, and running `REFRESH MATERIALIZED VIEW mv_monthly_sales` updates our pre-aggregated monthly revenue snapshot."
- "We also verified two-session concurrency side by side: under default `READ COMMITTED`, a concurrent price commit causes a non-repeatable read inside an open transaction, whereas `REPEATABLE READ` locks a transaction-level MVCC snapshot and prevents the anomaly completely."

---

### `[6:20 – 7:00]` Press `[ENTER]` → Step 8 (Part 8: Backup & Disaster Recovery) (40s)
- "For Part 8, we exported `campus_store.dump` in PostgreSQL's compressed custom format and immediately copied it off-server onto the Mac host."
- "Running `pg_restore --list` confirms all 66 archive entries—every table, sequence, view, materialized view, B-Tree index, stored procedure, and trigger—are packaged inside this single dump."
- "We tested two full recovery drills: dropping the database in place, and rolling the entire VM back to our bare `clean-install` snapshot where `campus_store` did not exist at all, rebuilding 100 percent of rows and objects in under two minutes to meet a 15-minute RPO and sub-15-minute RTO."

---

### `[7:00 – 7:50]` Press `[ENTER]` → Step 9 (Part 10: Security, RBAC & SCRAM-SHA-256) (50s)
- "Next is Part 10—database security—which we verify right before failing over the primary."
- "Every TCP rule in `pg_hba.conf` enforces `scram-sha-256` authentication, and `pg_authid` confirms all login roles store salted `SCRAM-SHA-256` verifiers rather than legacy MD5 or cleartext."
- "Connecting over TCP as `cashier_user`, reading catalog products succeeds—and inserting sales works via our `SECURITY DEFINER` stock trigger—while attempting `DELETE FROM products` is immediately blocked with `permission denied`."
- "Similarly, `analyst_user` can query `v_order_summary` for reporting, but is completely blocked from reading raw customer PII in `customers`. In our report notes, we pair this least-privilege model with parameterized queries to prevent SQL injection."

---

### `[7:50 – 8:20]` Press `[ENTER]` → Step 10A (Part 9: Streaming Replication Configuration) (30s)
- "Now for Part 9: physical streaming replication from `pg-primary` to `pg-replica`."
- "On `pg-primary`, `wal_level` is set to `replica`, `max_wal_senders` is `10`, and `pg_hba.conf` restricts the `replicator` user strictly to `192.168.56.102/32`."
- "On `pg-replica`, `pg_basebackup` created `standby.signal` and `postgresql.auto.conf`, and `pg_stat_replication` on the primary confirms `192.168.56.102` is actively `streaming` with `sent_lsn` equal to `replay_lsn`—meaning even the writes we just did in Steps 6 and 7 are already synced."

---

### `[8:20 – 8:45]` Press `[ENTER]` → Step 10B (Part 9: Live Sync & Hot Standby Protection) (25s)
- "Let's test real-time replication live: on `192.168.56.101`, where `pg_is_in_recovery` is `false`, we insert a brand-new product, `LIVE-DEMO-ITEM`."
- "Immediately querying `192.168.56.102`, where `pg_is_in_recovery` is `true`, returns `LIVE-DEMO-ITEM` right away—and when we try to `INSERT` directly on the replica, PostgreSQL rejects it with `cannot execute INSERT in a read-only transaction`."

---

### `[8:45 – 9:15]` Press `[ENTER]` → Step 10C (Part 9: Primary Failure, `pg_promote()` & Closing) (30s)
- "Finally, we simulate a hard primary outage by powering off `pg-primary`. `VBoxManage list runningvms` shows only `pg-replica` is left, and pinging `192.168.56.101` drops 100 percent of packets—confirming the primary is down."
- "We promote `pg-replica` using `SELECT pg_promote()`, which flips `pg_is_in_recovery()` on `192.168.56.102` from `true` to `false`. Inserting `POST-FAILOVER-ITEM` on the promoted server now succeeds, and our final query returns both `LIVE-DEMO-ITEM` from before the crash and `POST-FAILOVER-ITEM` after failover—zero data loss."
- "Thank you for watching my CE-403 Database Administration presentation."
