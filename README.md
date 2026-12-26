# CE-403 Database Administration — Final Project (`campus_store`)

End-to-end PostgreSQL 16 Database Administration project for a University Campus Store deployed across a two-node Ubuntu 24.04 LTS (`arm64`) VirtualBox cluster (`pg-primary` @ `192.168.56.101` and `pg-replica` @ `192.168.56.102`).

![Entity-Relationship Diagram](assets/er_diagram.png)

---

## Repository Structure & Rubric Deliverables

| Path | Rubric Part(s) | Description |
| :--- | :--- | :--- |
| [`campus_store.sql`](campus_store.sql) | Parts 2–10 | Complete, ordered SQL script (`-- PART 2:` through `-- PART 10:`) with DDL, seed data, 10 analytical queries, B-Tree indexing benchmark, stored routines/triggers, ACID transactions, views, replication SQL, and RBAC security |
| [`campus_store.dump`](campus_store.dump) | Part 8 | Verified `pg_dump -Fc` custom-format archive (`134 KB`, gzip-compressed, 66 TOC entries) |
| [`assets/er_diagram.png`](assets/er_diagram.png) | Part 2 | 300-DPI 3NF Entity-Relationship Diagram showing all 6 tables, data types, `PK`/`FK`/`UQ`/`CK` constraints, `1:N` cardinalities, and `M:N` junction resolution via `order_items` |
| [`report/notes.md`](report/notes.md) | Parts 2, 5, 8, 10 | Technical explanations: 3NF justification, `EXPLAIN ANALYZE` speedup (`24.1x`), Disaster Recovery Plan (RPO/RTO), and parameterized queries vs. SQL injection |
| [`report/video_script.md`](report/video_script.md) | Live Demo | Synced ~5.5-minute spoken walkthrough for the live replication & manual failover recording |
| [`logs/`](logs/) | Parts 1–10 | Verbatim terminal and `psql` execution logs (`part1_setup.txt`, `part2_to_6.txt`, `part7_to_8.txt`, `part7_concurrency.txt`, `part9_replication.txt`, `part10_security.txt`) |
| [`screenshots/`](screenshots/) | Parts 1–10 | 12 high-DPI terminal PNG captures rendered from real execution outputs for the PDF report |
| [`scripts/live_demo.sh`](scripts/live_demo.sh) | Part 9 Demo | Interactive press-`ENTER` live streaming replication & manual failover walkthrough across both VMs |
| [`scripts/reset_for_demo.sh`](scripts/reset_for_demo.sh) | Part 9 Demo | Restores both VMs to online `pre-failover` snapshots and verifies live WAL streaming in ~11 seconds |
| [`scripts/concurrency_demo.sh`](scripts/concurrency_demo.sh) | Part 7 Demo | Side-by-side two-pane `tmux` `psql` launcher comparing `READ COMMITTED` vs. `REPEATABLE READ` |

---

## Quick Reproduction & Demo Commands

```bash
# Execute the full SQL suite against PostgreSQL 16 on pg-primary:
sudo -u postgres psql -v ON_ERROR_STOP=1 -a -f campus_store.sql

# Reset both VirtualBox VMs to live streaming replication ('pre-failover' snapshots):
./scripts/reset_for_demo.sh

# Run the interactive press-ENTER streaming replication & failover demo:
./scripts/live_demo.sh

# Launch side-by-side two-session isolation demo (tmux):
./scripts/concurrency_demo.sh
```
