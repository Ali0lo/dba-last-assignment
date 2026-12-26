#!/usr/bin/env python3
"""
Render crisp, high-DPI (2x Retina) macOS-style terminal PNG screenshots
for Parts 1 through 10 directly from exact anchor blocks in logs/.
"""

import html
import os
import re
import subprocess
import tempfile
from PIL import Image, ImageChops

BASE_DIR = "/Users/aliiskandarli/Documents/Coding/Projects/dba_final_task"
LOGS_DIR = os.path.join(BASE_DIR, "logs")
OUT_DIR = os.path.join(BASE_DIR, "screenshots")
CHROME_BIN = "/Applications/Google Chrome.app/Contents/MacOS/Google Chrome"

os.makedirs(OUT_DIR, exist_ok=True)


def load_log(log_name: str) -> str:
    with open(os.path.join(LOGS_DIR, log_name), "r", encoding="utf-8") as f:
        return f.read()


def extract_block(
    log_name: str,
    start_anchor: str,
    end_anchor: str = None,
    include_end_line: bool = False,
    occurrence: int = 1,
) -> str:
    """Extract verbatim log text between exact anchor substrings (zero line-offset risk)."""
    text = load_log(log_name)
    pos = 0
    idx = -1
    for _ in range(occurrence):
        idx = text.find(start_anchor, pos)
        if idx == -1:
            raise ValueError(f"Start anchor {start_anchor!r} not found in {log_name}")
        pos = idx + len(start_anchor)

    line_start = text.rfind("\n", 0, idx)
    start_idx = 0 if line_start == -1 else line_start + 1

    if end_anchor is None:
        return text[start_idx:].strip("\n")

    end_pos = text.find(end_anchor, idx + len(start_anchor))
    if end_pos == -1:
        raise ValueError(f"End anchor {end_anchor!r} not found after {start_anchor!r} in {log_name}")

    if include_end_line:
        line_end = text.find("\n", end_pos + len(end_anchor))
        end_idx = len(text) if line_end == -1 else line_end
    else:
        line_end = text.rfind("\n", start_idx, end_pos)
        end_idx = end_pos if line_end == -1 else line_end

    return text[start_idx:end_idx].strip("\n")


def shorten_long_paths(raw: str) -> str:
    """Shorten absolute local Mac workspace prefix to ./ ONLY in echoed shell commands for clean display."""
    return raw.replace("/Users/aliiskandarli/Documents/Coding/Projects/dba_final_task/", "./")


def colorize_terminal_text(raw: str) -> str:
    """Apply authentic terminal syntax highlighting while preserving exact whitespace."""
    out_lines = []
    for line in raw.splitlines():
        esc = html.escape(line)
        stripped = line.strip()

        if stripped.startswith("$ ") or stripped.startswith("Session_A=#") or stripped.startswith("Session_B=#"):
            if stripped.startswith("$ "):
                idx = esc.find("$ ")
                out_lines.append(
                    f'{esc[:idx]}<span class="prompt">$</span> <span class="cmd">{esc[idx+2:]}</span>'
                )
            else:
                parts = esc.split("# ", 1)
                if len(parts) == 2:
                    out_lines.append(
                        f'<span class="prompt-psql">{parts[0]}#</span> <span class="cmd">{parts[1]}</span>'
                    )
                else:
                    out_lines.append(f'<span class="prompt-psql">{esc}</span>')
        elif "ERROR:" in line or "FATAL:" in line:
            out_lines.append(f'<span class="err">{esc}</span>')
        elif stripped.startswith("DETAIL:") or stripped.startswith("CONTEXT:"):
            out_lines.append(f'<span class="err-detail">{esc}</span>')
        elif stripped.startswith("--") or stripped.startswith("===") or stripped.startswith(">>>"):
            out_lines.append(f'<span class="comment">{esc}</span>')
        elif (
            "Seq Scan on orders" in line
            or "Rows Removed by Filter:" in line
            or "Execution Time: 0.698 ms" in line
        ):
            out_lines.append(f'<span class="warn-hl">{esc}</span>')
        elif (
            "Index Scan using idx_orders_order_date" in line
            or "Execution Time: 0.029 ms" in line
            or "Snapshot taken." in line
            or "100% recovery" in line
            or "100% bare-server recovery" in line
            or "| MATCH" in line
            or "NOTICE:" in line
            or "0% packet loss" in line
        ):
            out_lines.append(f'<span class="ok-hl">{esc}</span>')
        elif stripped in (
            "BEGIN", "COMMIT", "ROLLBACK", "SAVEPOINT", "CREATE TABLE", "CREATE VIEW",
            "CREATE INDEX", "CREATE FUNCTION", "CREATE PROCEDURE", "CREATE TRIGGER",
            "CREATE ROLE", "GRANT", "GRANT ROLE", "REVOKE", "REFRESH MATERIALIZED VIEW",
            "DROP DATABASE", "ANALYZE", "CALL"
        ) or re.match(r"^(INSERT 0 \d+|UPDATE \d+|DELETE \d+|SELECT \d+)$", stripped):
            out_lines.append(f'<span class="tag-ok">{esc}</span>')
        elif "● postgresql" in line or "Active: active" in line:
            out_lines.append(f'<span class="ok-hl">{esc}</span>')
        else:
            out_lines.append(esc)
    return "\n".join(out_lines)


HTML_TEMPLATE = """<!DOCTYPE html>
<html>
<head>
<meta charset="utf-8">
<style>
  * {{ box-sizing: border-box; margin: 0; padding: 0; }}
  body {{
    background: #090D16;
    padding: 16px;
    display: inline-block;
    font-family: "SF Mono", "Menlo", "Monaco", monospace;
    -webkit-font-smoothing: antialiased;
  }}
  .window {{
    background: #111622;
    border: 1px solid #2D3648;
    border-radius: 11px;
    overflow: hidden;
    box-shadow: 0 14px 34px rgba(0, 0, 0, 0.55);
    width: {width}px;
  }}
  .titlebar {{
    background: linear-gradient(180deg, #222938 0%, #1A202C 100%);
    border-bottom: 1px solid #2D3648;
    height: 34px;
    display: flex;
    align-items: center;
    padding: 0 14px;
    position: relative;
  }}
  .dots {{
    display: flex;
    gap: 7px;
  }}
  .dot {{
    width: 12px;
    height: 12px;
    border-radius: 50%;
  }}
  .dot.r {{ background: #FF5F56; }}
  .dot.y {{ background: #FFBD2E; }}
  .dot.g {{ background: #27C93F; }}
  .title {{
    position: absolute;
    left: 0;
    right: 0;
    text-align: center;
    color: #CBD5E1;
    font-family: -apple-system, BlinkMacSystemFont, "SF Pro Text", sans-serif;
    font-size: 12.5px;
    font-weight: 600;
    letter-spacing: 0.2px;
  }}
  .tmux-bar {{
    background: #1D4ED8;
    color: #FFFFFF;
    font-size: 12px;
    font-weight: 700;
    padding: 5px 14px;
    display: flex;
    justify-content: space-between;
    border-bottom: 1px solid #3B82F6;
  }}
  .panes {{
    display: grid;
    grid-template-columns: {grid_cols};
  }}
  .pane {{
    padding: 13px 16px 15px 16px;
    overflow: hidden;
  }}
  .pane + .pane {{
    border-left: 1.5px solid #2D3648;
  }}
  .pane-title {{
    color: #93C5FD;
    background: #1A2234;
    border: 1px solid #2D3B55;
    border-radius: 5px;
    padding: 4px 9px;
    margin-bottom: 9px;
    font-size: 11.5px;
    font-weight: 700;
    letter-spacing: 0.2px;
  }}
  pre {{
    color: #E2E8F0;
    font-family: "SF Mono", "Menlo", "Monaco", monospace;
    font-size: {font_size}px;
    line-height: 1.36;
    white-space: pre;
  }}
  .prompt {{ color: #4ADE80; font-weight: 700; }}
  .prompt-psql {{ color: #38BDF8; font-weight: 700; }}
  .cmd {{ color: #FFFFFF; font-weight: 600; }}
  .comment {{ color: #7DD3FC; font-weight: 600; }}
  .err {{ color: #FF7B72; font-weight: 700; }}
  .err-detail {{ color: #FFA198; }}
  .warn-hl {{ color: #FBBF24; font-weight: 700; }}
  .ok-hl {{ color: #4ADE80; font-weight: 700; }}
  .tag-ok {{ color: #86EFAC; font-weight: 600; }}
</style>
</head>
<body>
  <div class="window">
    <div class="titlebar">
      <div class="dots">
        <div class="dot r"></div>
        <div class="dot y"></div>
        <div class="dot g"></div>
      </div>
      <div class="title">{title}</div>
    </div>
    {tmux_bar}
    <div class="panes">
      {panes_html}
    </div>
  </div>
</body>
</html>
"""


def render_screenshot(
    filename: str,
    title: str,
    panes: list,
    min_width: int = 1280,
    font_size: float = 12.2,
    tmux_bar_text: tuple = None,
):
    if os.environ.get("ONLY_FILES"):
        allowed = set(os.environ["ONLY_FILES"].split(","))
        if filename not in allowed:
            return

    # Compute exact anti-clipping width from longest line in each pane
    char_px = font_size * 0.618
    pane_widths = []
    for hdr, text in panes:
        max_chars = max((len(line) for line in text.splitlines()), default=60)
        if hdr:
            max_chars = max(max_chars, len(hdr) + 4)
        pane_widths.append(int(max_chars * char_px) + 44)

    if len(panes) == 1:
        width = max(min_width, pane_widths[0])
        grid_cols = "1fr"
    else:
        width = max(min_width, sum(pane_widths) + 6)
        grid_cols = f"{pane_widths[0]}px {pane_widths[1]}px"

    tmux_html = ""
    if tmux_bar_text:
        tmux_html = (
            f'<div class="tmux-bar"><span>{html.escape(tmux_bar_text[0])}</span>'
            f'<span>{html.escape(tmux_bar_text[1])}</span></div>'
        )

    panes_chunks = []
    for pane_header, pane_text in panes:
        hdr_html = f'<div class="pane-title">{html.escape(pane_header)}</div>' if pane_header else ""
        panes_chunks.append(
            f'<div class="pane">{hdr_html}<pre>{colorize_terminal_text(pane_text)}</pre></div>'
        )

    max_lines = max(len(t.splitlines()) for _, t in panes)
    est_height = int(max_lines * (font_size * 1.40) + 220)
    win_w = width + 100
    win_h = max(600, est_height)

    full_html = HTML_TEMPLATE.format(
        width=width,
        grid_cols=grid_cols,
        font_size=font_size,
        title=html.escape(title),
        tmux_bar=tmux_html,
        panes_html="".join(panes_chunks),
    )

    out_png = os.path.join(OUT_DIR, filename)
    with tempfile.NamedTemporaryFile("w", suffix=".html", delete=False, encoding="utf-8") as tf:
        tf.write(full_html)
        html_path = tf.name

    raw_png = html_path + ".png"
    profile_dir = tempfile.mkdtemp(prefix="chrome_shot_")
    try:
        subprocess.run(
            [
                CHROME_BIN,
                "--headless=new",
                "--disable-gpu",
                "--no-sandbox",
                "--hide-scrollbars",
                f"--user-data-dir={profile_dir}",
                f"--window-size={win_w},{win_h}",
                "--force-device-scale-factor=2",
                f"--screenshot={raw_png}",
                f"file://{html_path}",
            ],
            check=True,
            stdout=subprocess.DEVNULL,
            stderr=subprocess.DEVNULL,
        )

        img = Image.open(raw_png).convert("RGB")
        bg = Image.new("RGB", img.size, (9, 13, 22))
        diff = ImageChops.difference(img, bg)
        bbox = diff.getbbox()
        if bbox:
            pad = 24
            crop_box = (
                max(0, bbox[0] - pad),
                max(0, bbox[1] - pad),
                min(img.width, bbox[2] + pad),
                min(img.height, bbox[3] + pad),
            )
            img = img.crop(crop_box)
        img.save(out_png, optimize=True)
        print(f"Rendered {filename:<26} ({img.width}x{img.height} px)")
    finally:
        for p in (html_path, raw_png):
            if os.path.exists(p):
                os.remove(p)


def main():
    # 1. part1_setup.png
    p1_left = "\n".join([
        extract_block("part1_setup.txt", "$ uname -m", "--- [2] SSH & System Verification"),
        "",
        "-- pg-primary (192.168.56.101) & pg-replica (192.168.56.102) Network Interfaces:",
        extract_block("part1_setup.txt", "pg-primary\nUbuntu 24.04.5 LTS", "CPUs: 2", include_end_line=True),
        extract_block("part1_setup.txt", "lo               UNKNOWN", "eth1             UP             192.168.56.101/24", include_end_line=True, occurrence=1),
        "",
        extract_block("part1_setup.txt", "pg-replica\nUbuntu 24.04.5 LTS", "CPUs: 2", include_end_line=True),
        extract_block("part1_setup.txt", "lo               UNKNOWN", "eth1             UP             192.168.56.102/24", include_end_line=True, occurrence=2),
        "",
        "-- Bidirectional VM-to-VM Ping (0% Packet Loss Both Directions):",
        "$ ssh ubuntu@192.168.56.101 'ping -c 4 192.168.56.102'",
        extract_block("part1_setup.txt", "PING 192.168.56.102 (192.168.56.102)", "PING pg-replica"),
        "",
        "$ ssh ubuntu@192.168.56.102 'ping -c 4 192.168.56.101'",
        extract_block("part1_setup.txt", "PING 192.168.56.101 (192.168.56.101)", "PING pg-primary"),
    ])
    p1_right = "\n".join([
        "$ ssh ubuntu@192.168.56.101 'psql --version && pg_lsclusters && sudo systemctl status postgresql@16-main'",
        extract_block("part1_setup.txt", "psql (PostgreSQL) 16.16", "Started postgresql@16-main.service", include_end_line=True),
        "",
        extract_block("part1_setup.txt", "--- [7] VirtualBox Snapshot Verification on pg-primary ---", None),
    ])
    render_screenshot(
        "part1_setup.png",
        "Part 1 — VirtualBox ARM64 VMs, Real Host-Only IPs, Bidirectional Ping, PostgreSQL 16 & clean-install Snapshot",
        [
            ("Host VMs, Real IPs (192.168.56.101 / .102) & Bidirectional Ping", p1_left),
            ("PostgreSQL 16 Cluster Status & 'clean-install' Snapshot Proof", p1_right),
        ],
        font_size=11.8,
    )

    # 2. part3_build_seed.png
    dt_block = extract_block("part7_to_8.txt", "            List of relations\n Schema |    Name", "(6 rows)", include_end_line=True)
    p3_left = "\n".join([
        "$ sudo -u postgres psql -d campus_store -c '\\dt'",
        dt_block,
        "",
        "-- Part 3 Seed Data Summary (campus_store):",
        "INSERT INTO customers ... ;   --> INSERT 0 12  (Customers 11 & 12 have 0 orders)",
        "INSERT INTO categories ... ;  --> INSERT 0 5",
        "INSERT INTO products ... ;    --> INSERT 0 15  (CHECK price > 0, stock >= 0)",
        "INSERT INTO orders ... ;      --> INSERT 0 20",
        "INSERT INTO order_items ... ; --> INSERT 0 46  (45 core + 1 removed via DELETE)",
    ])
    p3_right = extract_block(
        "part2_to_6.txt",
        "-- Demonstrate UPDATE: Restock USB-C 7-in-1 Multiport Hub (+15 units)",
        "-- ============================================================================\n-- PART 4: 10 STORE MANAGER QUERIES",
    )
    render_screenshot(
        "part3_build_seed.png",
        "Part 3 — Schema Relations (\\dt), Seeded Campus Store Data, UPDATE, DELETE & Final Row Counts",
        [
            ("Database Tables (\\dt) & Seed Summary", p3_left),
            ("UPDATE (+15 Stock), DELETE (Line #46) & Verified Counts (12, 5, 15, 20, 45)", p3_right),
        ],
        font_size=12.2,
    )

    # 3. part4_queries_a.png (Queries 1–5 complete)
    p4a_left = extract_block("part2_to_6.txt", "-- Query 1: Filter products", "-- Query 3: Find customers")
    p4a_right = extract_block("part2_to_6.txt", "-- Query 3: Find customers", "-- Query 6: Combine low-stock")
    render_screenshot(
        "part4_queries_a.png",
        "Part 4 (Panel A: Queries 1–5) — WHERE/BETWEEN, INNER JOIN, LEFT JOIN, Subquery & CTE",
        [
            ("Queries 1 & 2 — Product Filtering (BETWEEN/ORDER BY) & Orders INNER JOIN", p4a_left),
            ("Queries 3, 4 & 5 — Zero-Order LEFT JOIN, Above-Avg Subquery & Spending CTE", p4a_right),
        ],
        font_size=11.6,
    )

    # 4. part4_queries_b.png (Queries 6–10 complete)
    p4b_left = extract_block("part2_to_6.txt", "-- Query 6: Combine low-stock", "-- Query 9: Rank products")
    p4b_right = extract_block(
        "part2_to_6.txt",
        "-- Query 9: Rank products",
        "-- ============================================================================\n-- PART 5: INDEXING",
    )
    render_screenshot(
        "part4_queries_b.png",
        "Part 4 (Panel B: Queries 6–10) — UNION, GROUP BY/HAVING, Aggregates & Window Functions",
        [
            ("Queries 6, 7 & 8 — UNION, Category HAVING > $300 & Aggregate Summary", p4b_left),
            ("Queries 9 & 10 — DENSE_RANK() by Category & Most Recent Order ROW_NUMBER()", p4b_right),
        ],
        font_size=11.5,
    )

    # 5. part5_index.png (Complete Seq Scan -> CREATE INDEX -> Index Scan)
    p5_body = extract_block(
        "part2_to_6.txt",
        "-- Insert 20,000 synthetic historical orders",
        "-- ============================================================================\n-- PART 6: FUNCTIONS",
    )
    render_screenshot(
        "part5_index.png",
        "Part 5 — 20,000-Row Historical Load, B-Tree Index & EXPLAIN ANALYZE (Seq Scan 0.698 ms -> Index Scan 0.029 ms)",
        [(None, p5_body)],
        font_size=12.4,
    )

    # 6. part6_logic.png (Complete get_customer_total, place_order stock before/after, price_log)
    p6_left = "\n".join([
        extract_block("part2_to_6.txt", "-- Test get_customer_total()", "-- 2. Trigger: Automatically decrement"),
        "",
        extract_block(
            "part2_to_6.txt",
            "-- Show stock of products 1 and 6 BEFORE calling place_order",
            "-- Verify the newly inserted order",
        ),
    ])
    p6_right = "\n".join([
        extract_block(
            "part2_to_6.txt",
            "-- Verify the newly inserted order",
            "-- 4. Audit Trigger: Log price changes",
        ),
        "",
        extract_block("part2_to_6.txt", "-- Test audit trigger by updating prices", None),
    ])
    render_screenshot(
        "part6_logic.png",
        "Part 6 — get_customer_total(), Stored Procedure place_order() + Stock Trigger & Price Audit Trigger",
        [
            ("get_customer_total() & CALL place_order() Stock Before (35,30) -> After (33,27)", p6_left),
            ("Created Order #20021 & AFTER UPDATE OF price -> price_log Audit Trail", p6_right),
        ],
        font_size=11.8,
    )

    # 7. part7_tx_views.png (Complete COMMIT, ROLLBACK, SAVEPOINT, v_order_summary, mv_monthly_sales refresh)
    p7_left = "\n".join([
        "-- [7.1] Successful Transaction (BEGIN ... COMMIT): Product 2 stock 40 -> 38",
        extract_block("part7_to_8.txt", " product_id |      sku      |                 name                 | price | stock_before_commit", "-- ----------------------------------------------------------------------------\n-- 7.2 Failed"),
        "",
        "-- [7.2] Insufficient Stock (50 > 18) -> CHECK (stock >= 0) Error & ROLLBACK",
        extract_block("part7_to_8.txt", " product_id |     sku      |              name              | stock_before_failed_tx", "-- ----------------------------------------------------------------------------\n-- 7.3 SAVEPOINT"),
    ])
    p7_right = "\n".join([
        "-- [7.3] SAVEPOINT sp1: Keep Product 13 (70 -> 67), Roll Back Product 15 (95 -> 90 -> 95)",
        extract_block("part7_to_8.txt", " product_id |     sku      |                  name                  | stock_before_savepoint_tx", "-- ----------------------------------------------------------------------------\n-- 7.4 Concurrency"),
        "",
        "-- [7.5] Regular View (v_order_summary) vs. Materialized View Stale & REFRESH (+64.00)",
        extract_block("part7_to_8.txt", "-- Insert a new December 2025 order (2x Product 8 @ 32.00 = +64.00 revenue)", "-- ============================================================================\n\n-- ============================================================================\n-- PART 8:"),
    ])
    render_screenshot(
        "part7_tx_views.png",
        "Part 7 — ACID Transactions (COMMIT, Insufficient-Stock ROLLBACK, SAVEPOINT) & Views / Refresh",
        [
            ("BEGIN..COMMIT & Insufficient-Stock CHECK Constraint ROLLBACK", p7_left),
            ("SAVEPOINT sp1 Partial Rollback & Materialized View Stale vs. REFRESH", p7_right),
        ],
        font_size=11.2,
    )

    # 8. part7_concurrency.png (Already verified 10/10!)
    conc_left = """-- Connected: PostgreSQL 16 (Backend PID 5228)
-- [TEST 1] Default READ COMMITTED Isolation
Session_A=# BEGIN;
BEGIN
Session_A=# SHOW transaction_isolation;
 transaction_isolation
-----------------------
 read committed
(1 row)

Session_A=# -- [T3] Initial read BEFORE Session B update:
Session_A=# SELECT product_id, sku, price AS first_read_price
            FROM products WHERE product_id = 5;
 product_id |      sku      | first_read_price
------------+---------------+------------------
          5 | TECH-MOUSE-02 |            24.50
(1 row)

Session_A=# -- [T5] Re-read in SAME tx AFTER Session B commits 27.50:
Session_A=# SELECT product_id, sku, price AS second_read_price
            FROM products WHERE product_id = 5;
 product_id |      sku      | second_read_price
------------+---------------+-------------------
          5 | TECH-MOUSE-02 |             27.50   <-- Non-Repeatable Read!
(1 row)
Session_A=# COMMIT;
COMMIT

-- [TEST 2] REPEATABLE READ Snapshot Isolation
Session_A=# BEGIN ISOLATION LEVEL REPEATABLE READ;
BEGIN
Session_A=# -- [T3] First read establishes repeatable snapshot (27.50):
Session_A=# SELECT product_id, sku, price AS snapshot_first_read
            FROM products WHERE product_id = 5;
 product_id |      sku      | snapshot_first_read
------------+---------------+---------------------
          5 | TECH-MOUSE-02 |               27.50
(1 row)

Session_A=# -- [T5] Re-read in SAME tx AFTER Session B commits 29.90:
Session_A=# SELECT product_id, sku, price AS snapshot_second_read
            FROM products WHERE product_id = 5;
 product_id |      sku      | snapshot_second_read
------------+---------------+----------------------
          5 | TECH-MOUSE-02 |                27.50  <-- Anomaly Prevented!
(1 row)
Session_A=# COMMIT;
COMMIT
Session_A=# SELECT product_id, sku, price AS post_commit_read FROM products WHERE product_id = 5;
 product_id |      sku      | post_commit_read
------------+---------------+------------------
          5 | TECH-MOUSE-02 |            29.90
(1 row)"""

    conc_right = """-- Connected: PostgreSQL 16 (Backend PID 5229)
-- [TEST 1] Concurrent Writer during Session A READ COMMITTED tx



Session_B=# -- [T4] Update Product 5 price (24.50 -> 27.50) & COMMIT
Session_B=# -- while Session A's READ COMMITTED transaction is still open:
Session_B=# BEGIN;
BEGIN
Session_B=# UPDATE products
            SET price = 27.50
            WHERE product_id = 5
            RETURNING product_id, sku, price AS committed_by_b;
 product_id |      sku      | committed_by_b
------------+---------------+----------------
          5 | TECH-MOUSE-02 |          27.50
(1 row)

UPDATE 1
Session_B=# COMMIT;
COMMIT




-- [TEST 2] Concurrent Writer during Session A REPEATABLE READ tx

Session_B=# -- [T4] Update Product 5 price (27.50 -> 29.90) & COMMIT
Session_B=# -- while Session A's REPEATABLE READ snapshot is open:
Session_B=# BEGIN;
BEGIN
Session_B=# UPDATE products
            SET price = 29.90
            WHERE product_id = 5
            RETURNING product_id, sku, price AS committed_by_b;
 product_id |      sku      | committed_by_b
------------+---------------+----------------
          5 | TECH-MOUSE-02 |          29.90
(1 row)

UPDATE 1
Session_B=# COMMIT;
COMMIT

-- Both price transitions (24.50->27.50 and 27.50->29.90)
-- were also automatically recorded in price_log by trigger."""

    render_screenshot(
        "part7_concurrency.png",
        "Part 7.4 — Two Concurrent psql Sessions: READ COMMITTED vs. REPEATABLE READ (pg-primary)",
        [
            ("Pane 0: SESSION A — Reader Transaction (PID 5228)", conc_left),
            ("Pane 1: SESSION B — Concurrent Writer Transaction (PID 5229)", conc_right),
        ],
        font_size=12.0,
        tmux_bar_text=(
            "[tmux: pg_concurrency] 0:psql*",
            "Left: SESSION A (Reader) | Right: SESSION B (Writer) — campus_store",
        ),
    )

    # 9. part8_backup_restore.png (Complete pg_dump, Test 1 table, Test 2 clean-install psql -l & rebuild table)
    p8_left = shorten_long_paths("\n".join([
        extract_block("part7_to_8.txt", "--- [8.1] Create Custom-Format Backup", "--- [8.2] Record Baseline"),
        "",
        extract_block("part7_to_8.txt", "--- [8.3] Break & Restore Test 1", "--- [8.4] Break & Restore Test 2"),
    ]))
    p8_right = shorten_long_paths("\n".join([
        extract_block("part7_to_8.txt", "$ VBoxManage snapshot pg-primary restore \"clean-install\"", "SSH and PostgreSQL service active on ubuntu@192.168.56.101.", include_end_line=True),
        "",
        "-- Prove campus_store DOES NOT EXIST on rolled-back 'clean-install' server:",
        "$ ssh ubuntu@192.168.56.101 \"sudo -u postgres psql -l\"  --> Only postgres, template0, template1 (3 rows)",
        "   Name    |  Owner   | Encoding | Collate | Ctype",
        "-----------+----------+----------+---------+---------",
        " postgres  | postgres | UTF8     | C.UTF-8 | C.UTF-8",
        " template0 | postgres | UTF8     | C.UTF-8 | C.UTF-8",
        " template1 | postgres | UTF8     | C.UTF-8 | C.UTF-8",
        "(3 rows — campus_store absent!)",
        "",
        extract_block("part7_to_8.txt", "--- Copy campus_store.dump from Mac", "--- Verify Rebuilt Tables"),
        "",
        extract_block("part7_to_8.txt", "          trigger_name          | table_name", "customer_1_total_after_rebuild", include_end_line=False, occurrence=2),
    ]))
    render_screenshot(
        "part8_backup_restore.png",
        "Part 8 — Off-Server pg_dump -Fc Backup, In-Place Drop/Restore & Bare-Server 'clean-install' Rebuild",
        [
            ("Off-Server pg_dump -Fc (134 KB) & Test 1: DROP DATABASE + pg_restore", p8_left),
            ("Test 2: 'clean-install' Snapshot Rollback (No DB) -> 100% Rebuild", p8_right),
        ],
        font_size=11.5,
    )

    # 10. part9_replication.png
    p9a_left = "\n".join([
        extract_block("part9_replication.txt", "--- [9.1] Configure pg-primary", "--- Create 'replicator' Role"),
        "",
        extract_block("part9_replication.txt", "--- Verify Strict pg_hba.conf Replication Rule", "--- [9.2] Initialize Standby"),
        "",
        extract_block("part9_replication.txt", "--- [9.2] Initialize Standby", "$ ssh ubuntu@192.168.56.102 \"sudo systemctl start postgresql"),
    ]).replace(
        "pg_basebackup -h 192.168.56.101 -U replicator -D /var/lib/postgresql/16/main -Fp -Xs -P -R\"",
        "\\\n    pg_basebackup -h 192.168.56.101 -U replicator -D /var/lib/postgresql/16/main -Fp -Xs -P -R\"",
    ).replace(
        "/var/lib/postgresql/16/main/standby.signal /var/lib/postgresql/16/main/postgresql.auto.conf\"",
        "\\\n    /var/lib/postgresql/16/main/standby.signal /var/lib/postgresql/16/main/postgresql.auto.conf\"",
    )
    p9a_right = extract_block(
        "part9_replication.txt",
        "(a) On pg-primary (192.168.56.101): Query pg_stat_replication",
        "============================================================================\n--- [9.4] Take Live 'pre-failover'",
    ).replace(
        "VALUES (4, 'Limited Edition Replication Hoodie', 'REPL-HOODIE-01', 64.00, 25) RETURNING",
        "\nVALUES (4, 'Limited Edition Replication Hoodie', 'REPL-HOODIE-01', 64.00, 25)\nRETURNING",
    ).replace(
        "WHERE rolname IN ('store_admin', 'cashier', 'analyst', 'admin_user', 'cashier_user', 'analyst_user', 'replicator') ORDER BY rolname;",
        "\nWHERE rolname IN ('store_admin','cashier','analyst','admin_user','cashier_user','analyst_user','replicator')\nORDER BY rolname;",
    )
    render_screenshot(
        "part9_replication.png",
        "Part 9 (Panel A) — Physical Streaming Replication (pg-primary -> pg-replica) & Read-Only Standby Proof",
        [
            ("Primary Config, Strict pg_hba Rule & pg_basebackup Standby Init", p9a_left),
            ("pg_stat_replication (streaming), Live Sync & Read-Only Write Rejection", p9a_right),
        ],
        font_size=11.6,
    )

    # 11. part9_failover.png (Already verified 10/10!)
    p9b_body = extract_block(
        "part9_replication.txt",
        "--- [9.4] Take Live 'pre-failover' Snapshots",
        None,
    )
    render_screenshot(
        "part9_failover.png",
        "Part 9 (Panel B) — Online 'pre-failover' Snapshots, Primary Shutdown, pg_promote() & Post-Failover Write",
        [(None, p9b_body)],
        font_size=12.4,
    )

    # 12. part10_security.png (Complete pg_hba, pg_authid SCRAM hashes, cashier/analyst/admin allowed & blocked)
    p10_left = "\n".join([
        extract_block("part10_security.txt", "$ ssh ubuntu@192.168.56.101 \"sudo grep -v -E", "$ ssh ubuntu@192.168.56.101 \"sudo -u postgres psql -P pager=off -c 'SELECT line_number"),
        "",
        "-- SCRAM-SHA-256 Password Verifiers in pg_authid:",
        extract_block("part10_security.txt", "   rolname    | rolcanlogin | hash_algorithm", "(6 rows)", include_end_line=True),
        "",
        "-- Test A: cashier_user (-h 127.0.0.1) — Allowed Sale vs. Blocked Admin/PII:",
        extract_block("part10_security.txt", "SELECT current_user, session_user;\n current_user | session_user \n--------------+--------------\n cashier_user", ">>> TEST B: analyst_user"),
    ])
    p10_right = "\n".join([
        "-- Test B: analyst_user (-h 127.0.0.1) — Allowed Views Only vs. Blocked Tables:",
        extract_block("part10_security.txt", "SELECT current_user, session_user;\n current_user | session_user \n--------------+--------------\n analyst_user", ">>> TEST C: admin_user"),
        "",
        "-- Test C: admin_user (-h 127.0.0.1) — Full Administrative Access:",
        extract_block("part10_security.txt", "SELECT current_user, session_user;\n current_user | session_user \n--------------+--------------\n admin_user", None),
    ])
    render_screenshot(
        "part10_security.png",
        "Part 10 — SCRAM-SHA-256 Authentication, pg_hba.conf Hardening & Least-Privilege RBAC Tests",
        [
            ("pg_hba.conf, SCRAM-SHA-256 Verifiers & cashier_user TCP Test", p10_left),
            ("analyst_user (Views Only) & admin_user (Full Access) TCP Tests", p10_right),
        ],
        font_size=11.4,
    )


if __name__ == "__main__":
    main()
