#!/usr/bin/env bash
# ============================================================================
# CE-403 DBA Final Project — Side-by-Side Concurrency Screenshot Helper
# Launches a 2-pane horizontal tmux session on pg-primary (192.168.56.101)
# running Session A (left) and Session B (right) in psql side by side,
# automatically stepping through READ COMMITTED vs REPEATABLE READ for PDF capture.
#
# Usage: ./scripts/concurrency_demo.sh
# Exit tmux anytime: press Ctrl+B then D (or type \q and exit in both panes)
# ============================================================================
set -euo pipefail

PRIMARY_HOST="ubuntu@192.168.56.101"
SESSION_NAME="pg_concurrency"

echo "Connecting to ${PRIMARY_HOST} and launching side-by-side tmux psql demo..."

ssh -t "${PRIMARY_HOST}" "bash -s" <<'REMOTE_EOF'
set -euo pipefail
SESSION="pg_concurrency"

# Reset demo product price (product_id = 5) to 24.50 so numbers match report logs
sudo -u postgres psql -q -d campus_store -c "UPDATE products SET price = 24.50 WHERE product_id = 5;"

tmux kill-session -t "$SESSION" 2>/dev/null || true
tmux new-session -d -s "$SESSION" -x 180 -y 48

# Configure clean top status bar identifying left and right sessions
tmux set-option -t "$SESSION" status-position top
tmux set-option -t "$SESSION" status-style "bg=colour24,fg=white,bold"
tmux set-option -t "$SESSION" status-left " [CE-403 Concurrency] "
tmux set-option -t "$SESSION" status-left-length 25
tmux set-option -t "$SESSION" status-right " Left: SESSION A (Reader) | Right: SESSION B (Writer) "
tmux set-option -t "$SESSION" status-right-length 60
tmux set-option -t "$SESSION" pane-border-status top
tmux set-option -t "$SESSION" pane-border-format " #{pane_title} "

# Split horizontally: Pane 0 = Left (Session A), Pane 1 = Right (Session B)
tmux split-window -h -t "${SESSION}:0"
tmux select-pane -t "${SESSION}:0.0" -T "SESSION A — Reader Transaction (campus_store)"
tmux select-pane -t "${SESSION}:0.1" -T "SESSION B — Concurrent Writer (campus_store)"

tmux send-keys -t "${SESSION}:0.0" "clear && sudo -u postgres psql -P pager=off -v PROMPT1='Session_A=# ' -v PROMPT2='Session_A-# ' -d campus_store" C-m
tmux send-keys -t "${SESSION}:0.1" "clear && sudo -u postgres psql -P pager=off -v PROMPT1='Session_B=# ' -v PROMPT2='Session_B-# ' -d campus_store" C-m
sleep 1

# --- 1. READ COMMITTED (Non-Repeatable Read) ---
tmux send-keys -t "${SESSION}:0.0" "-- [1] READ COMMITTED: Non-Repeatable Read" C-m
tmux send-keys -t "${SESSION}:0.0" "BEGIN;" C-m
tmux send-keys -t "${SESSION}:0.0" "SELECT product_id, sku, price FROM products WHERE product_id = 5;" C-m
sleep 0.4

tmux send-keys -t "${SESSION}:0.1" "-- [1] Concurrent update during Session A READ COMMITTED tx" C-m
tmux send-keys -t "${SESSION}:0.1" "BEGIN; UPDATE products SET price = 27.50 WHERE product_id = 5 RETURNING product_id, sku, price; COMMIT;" C-m
sleep 0.4

tmux send-keys -t "${SESSION}:0.0" "SELECT product_id, sku, price FROM products WHERE product_id = 5; -- Sees 27.50!" C-m
tmux send-keys -t "${SESSION}:0.0" "COMMIT;" C-m
sleep 0.4

# --- 2. REPEATABLE READ (Non-Repeatable Read Prevented) ---
tmux send-keys -t "${SESSION}:0.0" "-- [2] REPEATABLE READ: Snapshot Isolation" C-m
tmux send-keys -t "${SESSION}:0.0" "BEGIN ISOLATION LEVEL REPEATABLE READ;" C-m
tmux send-keys -t "${SESSION}:0.0" "SELECT product_id, sku, price FROM products WHERE product_id = 5;" C-m
sleep 0.4

tmux send-keys -t "${SESSION}:0.1" "-- [2] Concurrent update during Session A REPEATABLE READ tx" C-m
tmux send-keys -t "${SESSION}:0.1" "BEGIN; UPDATE products SET price = 29.90 WHERE product_id = 5 RETURNING product_id, sku, price; COMMIT;" C-m
sleep 0.4

tmux send-keys -t "${SESSION}:0.0" "SELECT product_id, sku, price FROM products WHERE product_id = 5; -- Still 27.50!" C-m
tmux send-keys -t "${SESSION}:0.0" "COMMIT;" C-m
tmux send-keys -t "${SESSION}:0.0" "SELECT product_id, sku, price FROM products WHERE product_id = 5; -- Now 29.90" C-m

tmux select-pane -t "${SESSION}:0.0"
exec tmux attach-session -t "$SESSION"
REMOTE_EOF
