#!/usr/bin/env python3
"""
Automated two-session PostgreSQL concurrency demonstration against pg-primary.
Opens two simultaneous psql backend connections over SSH (Session A and Session B)
and executes interleaved steps under READ COMMITTED and REPEATABLE READ.
"""

import subprocess
from datetime import datetime

HOST = "ubuntu@192.168.56.101"
LOG_PATH = "/Users/aliiskandarli/Documents/Coding/Projects/dba_final_task/logs/part7_concurrency.txt"
MARKER = "__STEP_COMPLETE__"


class PsqlSession:
    def __init__(self, name: str):
        self.name = name
        self.proc = subprocess.Popen(
            [
                "ssh",
                HOST,
                "sudo -u postgres psql -X -q -P pager=off -d campus_store",
            ],
            stdin=subprocess.PIPE,
            stdout=subprocess.PIPE,
            stderr=subprocess.STDOUT,
            text=True,
            bufsize=1,
        )

    def run(self, sql: str) -> str:
        assert self.proc.stdin is not None and self.proc.stdout is not None
        self.proc.stdin.write(f"{sql}\n\\echo {MARKER}\n")
        self.proc.stdin.flush()
        lines = []
        while True:
            line = self.proc.stdout.readline()
            if not line:
                break
            if line.strip() == MARKER:
                break
            lines.append(line.rstrip("\n"))
        return "\n".join(lines).strip()

    def close(self):
        if self.proc.stdin:
            try:
                self.proc.stdin.write("\\q\n")
                self.proc.stdin.flush()
            except BrokenPipeError:
                pass
        self.proc.wait(timeout=5)


def format_step(step_id: str, session: PsqlSession, note: str, sql: str) -> str:
    output = session.run(sql)
    block = [
        f"[{step_id}] {session.name} — {note}",
        f"  SQL> {sql}",
    ]
    if output:
        for line in output.splitlines():
            block.append(f"       {line}")
    else:
        block.append("       (OK)")
    return "\n".join(block)


def main():
    sess_a = PsqlSession("SESSION A (Reader)")
    sess_b = PsqlSession("SESSION B (Writer)")

    sections = []
    try:
        sections.append(
            "============================================================================\n"
            "CE-403 DBA Final Project — Part 7.4: Two-Session Concurrency & Isolation Log\n"
            f"Target: pg-primary ({HOST}) | Database: campus_store\n"
            f"Generated: {datetime.now().astimezone().isoformat(timespec='seconds')}\n"
            "============================================================================"
        )

        # Confirm distinct concurrent backend PIDs and reset baseline price on product_id = 5
        sess_b.run("UPDATE products SET price = 24.50 WHERE product_id = 5;")
        sections.append(
            "--- [0] Verify Two Independent Concurrent PostgreSQL Backend Sessions ---\n"
            + format_step("Init-A", sess_a, "Check backend PID", "SELECT pg_backend_pid() AS session_a_backend_pid;")
            + "\n\n"
            + format_step("Init-B", sess_b, "Check backend PID", "SELECT pg_backend_pid() AS session_b_backend_pid;")
        )

        # Test 1: Default READ COMMITTED -> Non-Repeatable Read
        t1_steps = [
            "============================================================================",
            "TEST 1: DEFAULT ISOLATION (READ COMMITTED) — NON-REPEATABLE READ OCCURS",
            "============================================================================",
            format_step("T1", sess_a, "Start transaction under default READ COMMITTED", "BEGIN;"),
            format_step("T2", sess_a, "Verify active isolation level", "SHOW transaction_isolation;"),
            format_step(
                "T3",
                sess_a,
                "First read of Product 5 price inside Session A transaction",
                "SELECT product_id, sku, name, price AS first_read_price FROM products WHERE product_id = 5;",
            ),
            format_step(
                "T4",
                sess_b,
                "Concurrent Session B updates Product 5 price (24.50 -> 27.50) and COMMITs",
                "BEGIN; UPDATE products SET price = 27.50 WHERE product_id = 5 RETURNING product_id, sku, price AS committed_by_b; COMMIT;",
            ),
            format_step(
                "T5",
                sess_a,
                "Session A re-reads Product 5 inside the SAME open transaction -> SEES NEW VALUE (Non-Repeatable Read!)",
                "SELECT product_id, sku, name, price AS second_read_price FROM products WHERE product_id = 5;",
            ),
            format_step("T6", sess_a, "Close Session A transaction", "COMMIT;"),
        ]
        sections.append("\n\n".join(t1_steps))

        # Test 2: REPEATABLE READ -> Non-Repeatable Read Prevented
        t2_steps = [
            "============================================================================",
            "TEST 2: REPEATABLE READ ISOLATION — NON-REPEATABLE READ PREVENTED",
            "============================================================================",
            format_step(
                "T1",
                sess_a,
                "Start transaction with REPEATABLE READ isolation",
                "BEGIN ISOLATION LEVEL REPEATABLE READ;",
            ),
            format_step("T2", sess_a, "Verify active isolation level", "SHOW transaction_isolation;"),
            format_step(
                "T3",
                sess_a,
                "First read of Product 5 price establishes Session A transaction snapshot (27.50)",
                "SELECT product_id, sku, name, price AS snapshot_first_read FROM products WHERE product_id = 5;",
            ),
            format_step(
                "T4",
                sess_b,
                "Concurrent Session B updates Product 5 price (27.50 -> 29.90) and COMMITs",
                "BEGIN; UPDATE products SET price = 29.90 WHERE product_id = 5 RETURNING product_id, sku, price AS committed_by_b; COMMIT;",
            ),
            format_step(
                "T5",
                sess_a,
                "Session A re-reads Product 5 inside the SAME REPEATABLE READ transaction -> STILL SEES 27.50 (Non-Repeatable Read Prevented!)",
                "SELECT product_id, sku, name, price AS snapshot_second_read FROM products WHERE product_id = 5;",
            ),
            format_step("T6", sess_a, "Commit Session A transaction (releases repeatable-read snapshot)", "COMMIT;"),
            format_step(
                "T7",
                sess_a,
                "Session A reads Product 5 in a new statement AFTER COMMIT -> now sees 29.90",
                "SELECT product_id, sku, name, price AS post_commit_read FROM products WHERE product_id = 5;",
            ),
        ]
        sections.append("\n\n".join(t2_steps))
    finally:
        sess_a.close()
        sess_b.close()

    full_text = "\n\n".join(sections) + "\n"
    with open(LOG_PATH, "w", encoding="utf-8") as f:
        f.write(full_text)

    print(f"Concurrency test completed and logged to {LOG_PATH}")


if __name__ == "__main__":
    main()
