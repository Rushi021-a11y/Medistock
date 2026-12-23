USE medistock_db;

WITH asof AS (
    SELECT MAX(sale_date) AS today FROM sales
),
weekly AS (
    SELECT s.product_id, FLOOR(DATEDIFF(a.today, s.sale_date) / 7) AS wk, SUM(s.quantity) AS qty
    FROM sales s
    CROSS JOIN asof a
    WHERE s.sale_date > a.today - INTERVAL 364 DAY
    GROUP BY s.product_id, wk
),
variability AS (
    SELECT
        product_id,
        SUM(qty) / 52 AS mean_qty,
        SQRT(GREATEST(0, SUM(qty * qty) / 52 - POWER(SUM(qty) / 52, 2))) AS sd_qty
    FROM weekly
    GROUP BY product_id
),
revenue AS (
    SELECT p.product_id, p.product_name, p.category, SUM(s.quantity * p.unit_price) AS revenue
    FROM sales s
    JOIN products p ON p.product_id = s.product_id
    CROSS JOIN asof a
    WHERE s.sale_date > a.today - INTERVAL 364 DAY
    GROUP BY p.product_id, p.product_name, p.category
),
ranked AS (
    SELECT
        r.*,
        SUM(r.revenue) OVER (ORDER BY r.revenue DESC ROWS BETWEEN UNBOUNDED PRECEDING AND CURRENT ROW)
            / SUM(r.revenue) OVER () AS cum_share,
        (SUM(r.revenue) OVER (ORDER BY r.revenue DESC ROWS BETWEEN UNBOUNDED PRECEDING AND CURRENT ROW) - r.revenue)
            / SUM(r.revenue) OVER () AS share_before
    FROM revenue r
)
SELECT
    rk.product_name,
    rk.category,
    ROUND(rk.revenue, 2) AS revenue,
    ROUND(rk.cum_share * 100, 1) AS cum_revenue_pct,
    CASE WHEN rk.share_before < 0.80 THEN 'A' WHEN rk.share_before < 0.95 THEN 'B' ELSE 'C' END AS abc_class,
    ROUND(v.sd_qty / v.mean_qty, 2) AS cv,
    CASE WHEN v.sd_qty / v.mean_qty <= 0.5 THEN 'X' WHEN v.sd_qty / v.mean_qty <= 1 THEN 'Y' ELSE 'Z' END AS xyz_class,
    CONCAT(
        CASE WHEN rk.share_before < 0.80 THEN 'A' WHEN rk.share_before < 0.95 THEN 'B' ELSE 'C' END,
        CASE WHEN v.sd_qty / v.mean_qty <= 0.5 THEN 'X' WHEN v.sd_qty / v.mean_qty <= 1 THEN 'Y' ELSE 'Z' END
    ) AS segment
FROM ranked rk
JOIN variability v ON v.product_id = rk.product_id
ORDER BY rk.revenue DESC;