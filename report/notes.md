# CE-403 DBA Final Project — Technical Notes

## Part 2: Third Normal Form (3NF) Schema Justification

The `campus_store` database schema (`customers`, `categories`, `products`, `orders`, `order_items`, and `price_log`) satisfies Third Normal Form (3NF) by progressively enforcing 1NF, 2NF, and 3NF across every relation. First, the schema is in **First Normal Form (1NF)** because every column stores a single, atomic scalar value (with no repeating groups, comma-separated product lists, or nested arrays), and each table is uniquely identified by a `PRIMARY KEY`. Second, it satisfies **Second Normal Form (2NF)** because every table uses a single-attribute surrogate primary key (`customer_id`, `category_id`, `product_id`, `order_id`, `order_item_id`, `log_id`), while the associative junction table `order_items` resolves the many-to-many (`M:N`) relationship between `orders` and `products` (`UNIQUE (order_id, product_id)`) such that line-level attributes (`quantity` and historical point-in-time `unit_price`) depend on the entire order-product pairing rather than partially on `order_id` or `product_id` alone. Third, the schema is in **Third Normal Form (3NF)** because no non-key attribute transitively depends on another non-key attribute: category details (`name`, `description`) live exclusively in `categories` rather than being duplicated in `products`, customer profile fields (`full_name`, `email`, `department`) live solely in `customers` rather than inside `orders`, and derived values such as order totals or line subtotals (`quantity * unit_price`) are computed dynamically via queries and `get_customer_total()` rather than stored redundantly.

---

## Part 5: B-Tree Indexing & `EXPLAIN ANALYZE` Performance Analysis

Before indexing `orders(order_date)` across the 20,020-row `orders` table, PostgreSQL executed a full **`Seq Scan on orders`** (`cost=0.00..447.30`), reading every heap page and discarding 19,992 non-matching rows (`Rows Removed by Filter: 19992`) to return the 28 orders from `2024-05-15` in **0.698 ms**. After creating the B-Tree index `idx_orders_order_date` and running `ANALYZE orders;`, the planner automatically switched to an **`Index Scan using idx_orders_order_date on orders`** (`cost=0.29..10.11`), traversing the ordered B-Tree directly to the matching timestamp range without scanning unrelated pages. This plan change reduced actual query execution time from **0.698 ms** down to **0.029 ms**—a **24.1x speedup** (~95.8% reduction in execution latency) and a 44x drop in estimated planner cost.

---

## Part 8: Disaster Recovery (DR) Plan (RPO & RTO)

For the university campus store workload, our Disaster Recovery plan defines a **Recovery Point Objective (RPO) of <= 15 minutes** (approaching zero for committed transactions replicated to the standby) and a **Recovery Time Objective (RTO) of < 15 minutes** to prevent order disruption during peak academic periods. Every night at 02:00 local time, an automated job runs `pg_dump -Fc -d campus_store` and copies the compressed custom-format archive off-server via encrypted SCP/object storage with SHA-256 checksum validation and 30-day retention. Between nightly logical backups, continuous Write-Ahead Log (WAL) archiving (`archive_timeout = 15min`) paired with physical streaming replication from `pg-primary` (`192.168.56.101`) to `pg-replica` (`192.168.56.102`) protects in-flight changes against primary host failure. In a primary VM or hardware outage, promoting `pg-replica` to primary and repointing client traffic restores service in under 5 minutes, well within the 15-minute RTO and near-zero RPO targets. In a logical corruption or accidental `DROP` scenario, restoring the latest verified off-server `campus_store.dump` via `pg_restore` (or replaying archived WAL logs to a point in time right before the error) rebuilds all tables, ~20,000+ orders, views, indexes, and triggers in under 2 minutes, as demonstrated in our bare-server `clean-install` snapshot rebuild. Weekly automated test restores onto an isolated staging database continuously verify backup recoverability and schema integrity before an actual incident occurs.

---

## Part 10: Preventing SQL Injection with Parameterized Queries

Parameterized queries (prepared statements) prevent SQL injection by separating the SQL command structure from user-supplied data at the database protocol level, sending query placeholders (`$1` / `%s`) and parameter values in distinct packets so PostgreSQL compiles the execution plan before binding inputs strictly as literal scalar values. Because user input is never interpolated into the SQL string prior to parsing, malicious payloads such as `' OR '1'='1` or `'; DROP TABLE orders; --` cannot alter the query's abstract syntax tree or execute injected statements. Combined with least-privilege database roles (such as `cashier_user` lacking `DELETE` or `DROP` rights), parameterized queries enforce defense-in-depth against injection attacks:

```python
import psycopg

user_sku_input = "BOOK-DBMS-07' OR '1'='1"

with psycopg.connect("host=192.168.56.101 dbname=campus_store user=cashier_user") as conn:
    with conn.cursor() as cur:
        # UNSAFE (vulnerable to SQL injection — returns every row in products):
        # cur.execute(f"SELECT product_id, name, price FROM products WHERE sku = '{user_sku_input}'")

        # SAFE (parameterized query — treats user_sku_input strictly as a literal SKU string):
        cur.execute(
            "SELECT product_id, name, price FROM products WHERE sku = %s",
            (user_sku_input,),
        )
        rows = cur.fetchall()  # Returns 0 rows safely; SQL structure cannot be altered
```
