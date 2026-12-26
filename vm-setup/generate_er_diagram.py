#!/usr/bin/env python3
"""Generate a crisp, 300-DPI ER diagram for the Campus Store 3NF schema."""

import os
import matplotlib
matplotlib.use("Agg")
import matplotlib.pyplot as plt
from matplotlib.patches import FancyBboxPatch, Polygon

OUT_PATH = "/Users/aliiskandarli/Documents/Coding/Projects/dba_final_task/assets/er_diagram.png"
os.makedirs(os.path.dirname(OUT_PATH), exist_ok=True)

fig, ax = plt.subplots(figsize=(18, 12.2), dpi=300)
ax.set_xlim(0, 180)
ax.set_ylim(0, 122)
ax.axis("off")
fig.patch.set_facecolor("#F8FAFC")
ax.set_facecolor("#F8FAFC")

# Title banner
title_box = FancyBboxPatch(
    (4, 111.5), 172, 8.2,
    boxstyle="round,pad=0.4,rounding_size=1.4",
    facecolor="#0F172A", edgecolor="#1E293B", linewidth=1.5
)
ax.add_patch(title_box)
ax.text(
    90, 116.8,
    "Campus Store Database — Entity-Relationship Diagram (3NF Schema)",
    ha="center", va="center", fontsize=17, fontweight="bold", color="#FFFFFF",
    family="sans-serif"
)
ax.text(
    90, 113.5,
    "CE-403 DBA Final Project  •  PostgreSQL 16  •  PK / FK / UNIQUE / CHECK Constraints & 1:N Cardinalities",
    ha="center", va="center", fontsize=10.5, color="#CBD5E1", family="sans-serif"
)

BADGE_COLORS = {
    "PK":    ("#FEF3C7", "#B45309"),
    "FK":    ("#DBEAFE", "#1D4ED8"),
    "FK,UQ": ("#E0E7FF", "#4338CA"),
    "UQ":    ("#FCE7F3", "#BE185D"),
    "CK":    ("#DCFCE7", "#15803D"),
    "NN":    ("#F1F5F9", "#475569"),
}


def draw_table(ax, x, y_top, width, title, subtitle, header_color, columns):
    """Draw an ER entity card and return bounding box coordinates."""
    header_h = 6.2
    row_h = 4.05
    pad_bottom = 1.0
    total_h = header_h + len(columns) * row_h + pad_bottom
    y_bottom = y_top - total_h

    # Drop shadow
    shadow = FancyBboxPatch(
        (x + 0.55, y_bottom - 0.55), width, total_h,
        boxstyle="round,pad=0.0,rounding_size=1.2",
        facecolor="#CBD5E1", edgecolor="none", alpha=0.45, zorder=1
    )
    ax.add_patch(shadow)

    # Outer card body
    body = FancyBboxPatch(
        (x, y_bottom), width, total_h,
        boxstyle="round,pad=0.0,rounding_size=1.2",
        facecolor="#FFFFFF", edgecolor=header_color, linewidth=1.8, zorder=2
    )
    ax.add_patch(body)

    # Header bar
    header = FancyBboxPatch(
        (x, y_top - header_h), width, header_h,
        boxstyle="round,pad=0.0,rounding_size=1.2",
        facecolor=header_color, edgecolor=header_color, linewidth=1.2, zorder=3
    )
    ax.add_patch(header)
    # Square off bottom corners of header
    ax.add_patch(Polygon(
        [(x, y_top - header_h), (x + width, y_top - header_h),
         (x + width, y_top - header_h + 1.5), (x, y_top - header_h + 1.5)],
        closed=True, facecolor=header_color, edgecolor="none", zorder=3
    ))

    ax.text(
        x + 2.0, y_top - 2.35, title,
        ha="left", va="center", fontsize=12.5, fontweight="bold",
        color="#FFFFFF", family="monospace", zorder=4
    )
    if subtitle:
        ax.text(
            x + width - 1.8, y_top - 2.35, subtitle,
            ha="right", va="center", fontsize=8.3, fontweight="bold",
            color="#E2E8F0", family="sans-serif", zorder=4
        )
    ax.text(
        x + 2.0, y_top - 4.75, "KEY    COLUMN                 TYPE & CONSTRAINTS",
        ha="left", va="center", fontsize=7.3, fontweight="bold",
        color="#CBD5E1", family="monospace", zorder=4
    )

    for idx, (badge, col_name, col_type) in enumerate(columns):
        ry_top = y_top - header_h - idx * row_h
        ry_mid = ry_top - row_h / 2.0

        if idx % 2 == 1:
            ax.add_patch(Polygon(
                [(x + 0.3, ry_top - row_h), (x + width - 0.3, ry_top - row_h),
                 (x + width - 0.3, ry_top), (x + 0.3, ry_top)],
                closed=True, facecolor="#F8FAFC", edgecolor="none", zorder=2.5
            ))

        bg, fg = BADGE_COLORS.get(badge, ("#F1F5F9", "#334155"))
        badge_box = FancyBboxPatch(
            (x + 1.4, ry_mid - 1.15), 5.8, 2.3,
            boxstyle="round,pad=0.05,rounding_size=0.5",
            facecolor=bg, edgecolor=fg, linewidth=0.8, zorder=4
        )
        ax.add_patch(badge_box)
        ax.text(
            x + 4.3, ry_mid, badge,
            ha="center", va="center", fontsize=7.4, fontweight="bold",
            color=fg, family="monospace", zorder=5
        )

        weight = "bold" if "PK" in badge or "FK" in badge else "normal"
        ax.text(
            x + 8.3, ry_mid, col_name,
            ha="left", va="center", fontsize=9.2, fontweight=weight,
            color="#0F172A", family="monospace", zorder=5
        )
        ax.text(
            x + 23.2, ry_mid, col_type,
            ha="left", va="center", fontsize=8.3,
            color="#334155", family="monospace", zorder=5
        )

    return {"x": x, "y_top": y_top, "y_bottom": y_bottom, "w": width, "h": total_h}


# Draw the 6 tables in a clean 3x2 grid
t_customers = draw_table(
    ax, x=5, y_top=106.5, width=49,
    title="customers", subtitle="Core Entity", header_color="#1E3A8A",
    columns=[
        ("PK", "customer_id", "SERIAL PRIMARY KEY"),
        ("NN", "full_name",   "VARCHAR(100) NOT NULL"),
        ("UQ", "email",       "VARCHAR(150) UNIQUE NN"),
        ("NN", "department",  "VARCHAR(80) NOT NULL"),
        ("NN", "created_at",  "TIMESTAMP DEFAULT NOW()"),
    ]
)

t_orders = draw_table(
    ax, x=65.5, y_top=106.5, width=49,
    title="orders", subtitle="Transaction Header", header_color="#0F766E",
    columns=[
        ("PK", "order_id",    "SERIAL PRIMARY KEY"),
        ("FK", "customer_id", "INT -> customers(id) NN"),
        ("NN", "order_date",  "TIMESTAMP DEFAULT NOW()"),
        ("CK", "status",      "VARCHAR(20) IN (...) NN"),
    ]
)

t_categories = draw_table(
    ax, x=126, y_top=106.5, width=49,
    title="categories", subtitle="Lookup Entity", header_color="#6D28D9",
    columns=[
        ("PK", "category_id", "SERIAL PRIMARY KEY"),
        ("UQ", "name",        "VARCHAR(80) UNIQUE NN"),
        ("NN", "description", "TEXT NOT NULL"),
    ]
)

t_price_log = draw_table(
    ax, x=5, y_top=60.5, width=49,
    title="price_log", subtitle="Part 6 Audit Table", header_color="#475569",
    columns=[
        ("PK", "log_id",     "SERIAL PRIMARY KEY"),
        ("FK", "product_id", "INT -> products(id) NN"),
        ("CK", "old_price",  "NUMERIC(10,2) CHECK > 0"),
        ("CK", "new_price",  "NUMERIC(10,2) CHECK > 0"),
        ("NN", "changed_at", "TIMESTAMP DEFAULT NOW()"),
    ]
)

t_order_items = draw_table(
    ax, x=65.5, y_top=60.5, width=49,
    title="order_items", subtitle="M:N Junction Entity", header_color="#B45309",
    columns=[
        ("PK",    "order_item_id", "SERIAL PRIMARY KEY"),
        ("FK,UQ", "order_id",      "INT -> orders(id) NN"),
        ("FK,UQ", "product_id",    "INT -> products(id) NN"),
        ("CK",    "quantity",      "INT NOT NULL CHECK > 0"),
        ("CK",    "unit_price",    "NUMERIC(10,2) CHECK > 0"),
    ]
)

t_products = draw_table(
    ax, x=126, y_top=60.5, width=49,
    title="products", subtitle="Catalog Entity", header_color="#1D4ED8",
    columns=[
        ("PK", "product_id",  "SERIAL PRIMARY KEY"),
        ("FK", "category_id", "INT -> categories(id) NN"),
        ("UQ", "name",        "VARCHAR(120) UNIQUE NN"),
        ("UQ", "sku",         "VARCHAR(30) UNIQUE NN"),
        ("CK", "price",       "NUMERIC(10,2) CHECK > 0"),
        ("CK", "stock",       "INT DEFAULT 0 CHECK >= 0"),
    ]
)


def draw_one_tick(ax, px, py, orientation, color="#0F172A"):
    """Draw perpendicular '|' tick mark for the '1' side of a 1:N relationship."""
    if orientation in ("left", "right"):
        dx = 1.3 if orientation == "right" else -1.3
        ax.plot([px + dx, px + dx], [py - 1.3, py + 1.3], color=color, lw=2.0, zorder=6)
    else:
        dy = 1.3 if orientation == "up" else -1.3
        ax.plot([px - 1.3, px + 1.3], [py + dy, py + dy], color=color, lw=2.0, zorder=6)


def draw_crows_foot(ax, px, py, approach_from, color="#0F172A"):
    """Draw standard 3-prong crow's foot + circle/bar on the 'N' side touching (px, py)."""
    spread = 1.65
    depth = 2.4
    if approach_from == "left":  # touching left edge of target box at (px, py)
        bx = px - depth
        ax.plot([bx, px], [py, py + spread], color=color, lw=1.9, zorder=6)
        ax.plot([bx, px], [py, py], color=color, lw=1.9, zorder=6)
        ax.plot([bx, px], [py, py - spread], color=color, lw=1.9, zorder=6)
        ax.plot([bx - 0.5, bx - 0.5], [py - 1.25, py + 1.25], color=color, lw=1.8, zorder=6)
    elif approach_from == "right":  # touching right edge of target box at (px, py)
        bx = px + depth
        ax.plot([bx, px], [py, py + spread], color=color, lw=1.9, zorder=6)
        ax.plot([bx, px], [py, py], color=color, lw=1.9, zorder=6)
        ax.plot([bx, px], [py, py - spread], color=color, lw=1.9, zorder=6)
        ax.plot([bx + 0.5, bx + 0.5], [py - 1.25, py + 1.25], color=color, lw=1.8, zorder=6)
    elif approach_from == "top":  # touching top edge of target box at (px, py)
        by = py + depth
        ax.plot([px - spread, px], [by, py], color=color, lw=1.9, zorder=6)
        ax.plot([px, px], [by, py], color=color, lw=1.9, zorder=6)
        ax.plot([px + spread, px], [by, py], color=color, lw=1.9, zorder=6)
        ax.plot([px - 1.25, px + 1.25], [by + 0.5, by + 0.5], color=color, lw=1.8, zorder=6)
    elif approach_from == "bottom":  # touching bottom edge of target box at (px, py)
        by = py - depth
        ax.plot([px - spread, px], [by, py], color=color, lw=1.9, zorder=6)
        ax.plot([px, px], [by, py], color=color, lw=1.9, zorder=6)
        ax.plot([px + spread, px], [by, py], color=color, lw=1.9, zorder=6)
        ax.plot([px - 1.25, px + 1.25], [by - 0.5, by - 0.5], color=color, lw=1.8, zorder=6)


def draw_rel_pill(ax, cx, cy, text, edge="#334155", bg="#FFFFFF"):
    ax.text(
        cx, cy, text,
        ha="center", va="center", fontsize=8.5, fontweight="bold",
        color="#0F172A", family="sans-serif", zorder=7,
        bbox=dict(boxstyle="round,pad=0.32,rounding_size=0.5", facecolor=bg, edgecolor=edge, lw=1.1)
    )


LINE_COLOR = "#1E293B"

# 1. customers (1) ----< (N) orders (horizontal)
y_c_o = 94.0
x1, x2 = t_customers["x"] + t_customers["w"], t_orders["x"]
ax.plot([x1, x2], [y_c_o, y_c_o], color=LINE_COLOR, lw=2.1, zorder=5)
draw_one_tick(ax, x1, y_c_o, "right", LINE_COLOR)
draw_crows_foot(ax, x2, y_c_o, "left", LINE_COLOR)
ax.text(x1 + 1.4, y_c_o + 2.3, "1", fontsize=10, fontweight="bold", color="#1E3A8A", ha="center")
ax.text(x2 - 1.8, y_c_o + 2.3, "N", fontsize=10, fontweight="bold", color="#0F766E", ha="center")
draw_rel_pill(ax, (x1 + x2) / 2.0, y_c_o - 3.3, "places\n(1 : N)", edge="#0F766E")

# 2. orders (1) ----< (N) order_items (vertical)
x_o_oi = 90.0
y1, y2 = t_orders["y_bottom"], t_order_items["y_top"]
ax.plot([x_o_oi, x_o_oi], [y1, y2], color="#B45309", lw=2.3, zorder=5)
draw_one_tick(ax, x_o_oi, y1, "down", "#B45309")
draw_crows_foot(ax, x_o_oi, y2, "top", "#B45309")
ax.text(x_o_oi - 2.6, y1 - 2.2, "1", fontsize=10.5, fontweight="bold", color="#0F766E", ha="center")
ax.text(x_o_oi - 2.6, y2 + 2.2, "N", fontsize=10.5, fontweight="bold", color="#B45309", ha="center")
draw_rel_pill(ax, x_o_oi + 10.2, (y1 + y2) / 2.0, "contains lines  (1 : N)", edge="#B45309", bg="#FFFBEB")

# 3. categories (1) ----< (N) products (vertical)
x_cat_p = 150.5
y1c, y2c = t_categories["y_bottom"], t_products["y_top"]
ax.plot([x_cat_p, x_cat_p], [y1c, y2c], color=LINE_COLOR, lw=2.1, zorder=5)
draw_one_tick(ax, x_cat_p, y1c, "down", LINE_COLOR)
draw_crows_foot(ax, x_cat_p, y2c, "top", LINE_COLOR)
ax.text(x_cat_p - 2.6, y1c - 2.2, "1", fontsize=10, fontweight="bold", color="#6D28D9", ha="center")
ax.text(x_cat_p - 2.6, y2c + 2.2, "N", fontsize=10, fontweight="bold", color="#1D4ED8", ha="center")
draw_rel_pill(ax, x_cat_p + 10.0, (y1c + y2c) / 2.0, "classifies  (1 : N)", edge="#6D28D9")

# 4. products (1) ----< (N) order_items (horizontal)
y_p_oi = 45.5
xp1, xp2 = t_products["x"], t_order_items["x"] + t_order_items["w"]
ax.plot([xp1, xp2], [y_p_oi, y_p_oi], color="#B45309", lw=2.3, zorder=5)
draw_one_tick(ax, xp1, y_p_oi, "left", "#B45309")
draw_crows_foot(ax, xp2, y_p_oi, "right", "#B45309")
ax.text(xp1 - 1.5, y_p_oi + 2.3, "1", fontsize=10.5, fontweight="bold", color="#1D4ED8", ha="center")
ax.text(xp2 + 1.8, y_p_oi + 2.3, "N", fontsize=10.5, fontweight="bold", color="#B45309", ha="center")
draw_rel_pill(ax, (xp1 + xp2) / 2.0, y_p_oi - 3.6, "referenced by\n(1 : N)", edge="#B45309", bg="#FFFBEB")

# Dashed conceptual M:N arc between orders and products to highlight resolution
ax.plot(
    [t_orders["x"] + t_orders["w"], 120.2, 120.2, t_products["x"] + 8.0],
    [88.0, 88.0, 64.0, 64.0],
    linestyle=(0, (4, 3)), color="#D97706", lw=1.4, alpha=0.85, zorder=3
)
ax.plot([t_products["x"] + 8.0, t_products["x"] + 8.0], [64.0, t_products["y_top"]],
        linestyle=(0, (4, 3)), color="#D97706", lw=1.4, alpha=0.85, zorder=3)
draw_rel_pill(
    ax, 120.2, 76.5,
    "Conceptual M : N\n(resolved by order_items)",
    edge="#D97706", bg="#FEF3C7"
)

# 5. products (1) ----< (N) price_log (clean bottom U-route)
x_prod_audit = 142.0
x_log_audit = 29.5
y_prod_bot = t_products["y_bottom"]
y_log_bot = t_price_log["y_bottom"]
y_lane = 22.8
ax.plot(
    [x_prod_audit, x_prod_audit, x_log_audit, x_log_audit],
    [y_prod_bot, y_lane, y_lane, y_log_bot],
    color="#475569", lw=2.0, zorder=5
)
draw_one_tick(ax, x_prod_audit, y_prod_bot, "down", "#475569")
draw_crows_foot(ax, x_log_audit, y_log_bot, "bottom", "#475569")
ax.text(x_prod_audit + 2.3, y_prod_bot - 2.1, "1", fontsize=10, fontweight="bold", color="#1D4ED8", ha="center")
ax.text(x_log_audit - 2.5, y_log_bot - 2.3, "N", fontsize=10, fontweight="bold", color="#475569", ha="center")
draw_rel_pill(ax, 85.5, y_lane, "tracks price changes via trigger  (products 1 : N price_log)", edge="#475569")

# Bottom Legend Box (left) & M:N Resolution Callout Box (right)
legend_box = FancyBboxPatch(
    (5, 2.8), 63, 15.6,
    boxstyle="round,pad=0.3,rounding_size=1.1",
    facecolor="#FFFFFF", edgecolor="#CBD5E1", linewidth=1.4, zorder=2
)
ax.add_patch(legend_box)
ax.text(7.2, 16.3, "Notation & Constraint Legend", fontsize=10.5, fontweight="bold", color="#0F172A")

legend_items = [
    ("PK",    "Primary Key (Surrogate SERIAL ID)"),
    ("FK",    "Foreign Key Reference"),
    ("FK,UQ", "FK + Composite UNIQUE(order_id, product_id)"),
    ("UQ",    "UNIQUE Constraint (email, category, sku)"),
    ("CK",    "CHECK (price > 0, stock >= 0, quantity > 0)"),
]
for i, (b_code, desc) in enumerate(legend_items):
    ly = 13.5 - i * 2.35
    bg, fg = BADGE_COLORS[b_code]
    ax.add_patch(FancyBboxPatch(
        (7.2, ly - 0.85), 5.6, 1.75,
        boxstyle="round,pad=0.05,rounding_size=0.4",
        facecolor=bg, edgecolor=fg, linewidth=0.8, zorder=4
    ))
    ax.text(10.0, ly, b_code, ha="center", va="center", fontsize=7.0, fontweight="bold", color=fg, family="monospace", zorder=5)
    ax.text(14.2, ly, desc, ha="left", va="center", fontsize=8.3, color="#334155", zorder=5)

mn_box = FancyBboxPatch(
    (71, 2.8), 104, 15.6,
    boxstyle="round,pad=0.3,rounding_size=1.1",
    facecolor="#FFFBEB", edgecolor="#D97706", linewidth=1.6, zorder=2
)
ax.add_patch(mn_box)
ax.text(
    73.5, 16.2,
    "How order_items Resolves the Many-to-Many (M:N) Relationship (orders <-> products)",
    fontsize=10.5, fontweight="bold", color="#92400E"
)
mn_lines = [
    "• Conceptual M:N: One order can contain many products, and one product can appear in many orders.",
    "• Physical Decomposition: The associative table order_items splits M:N into two 1:N relationships:",
    "      orders (1) ----< (N) order_items    and    products (1) ----< (N) order_items",
    "• Integrity & 3NF: UNIQUE (order_id, product_id) prevents duplicate product lines per order, while",
    "  quantity and point-in-time unit_price depend strictly on the order line without transitive redundancy."
]
for i, line in enumerate(mn_lines):
    ax.text(73.5, 13.4 - i * 2.25, line, ha="left", va="center", fontsize=8.6, color="#78350F")

plt.tight_layout(pad=0.3)
plt.savefig(OUT_PATH, dpi=300, facecolor=fig.get_facecolor())
plt.close(fig)
print(f"Saved ER diagram to {OUT_PATH}")
