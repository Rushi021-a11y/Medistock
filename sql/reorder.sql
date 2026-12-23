USE medistock_db;

WITH asof AS (
    SELECT MAX(sale_date) AS today FROM sales
),
daily AS (
    SELECT s.product_id, s.sale_date, SUM(s.quantity) AS qty
    FROM sales s
    CROSS JOIN asof a
    WHERE s.sale_date > a.today - INTERVAL 90 DAY
    GROUP BY s.product_id, s.sale_date
),
demand AS (
    SELECT
        product_id,
        SUM(qty) / 90 AS daily_rate,
        SQRT(GREATEST(0, SUM(qty * qty) / 90 - POWER(SUM(qty) / 90, 2))) AS daily_sd
    FROM daily
    GROUP BY product_id
),
stock AS (
    SELECT b.product_id, SUM(b.quantity_received - COALESCE(x.sold, 0)) AS on_hand
    FROM batches b
    LEFT JOIN (
        SELECT batch_id, SUM(quantity) AS sold FROM sales GROUP BY batch_id
    ) x ON x.batch_id = b.batch_id
    CROSS JOIN asof a
    WHERE b.expiry_date > a.today
    GROUP BY b.product_id
),
calc AS (
    SELECT
        p.product_name,
        sp.supplier_name,
        sp.lead_time_days,
        COALESCE(st.on_hand, 0) AS on_hand,
        d.daily_rate,
        1.65 * d.daily_sd * SQRT(sp.lead_time_days) AS safety_stock,
        d.daily_rate * sp.lead_time_days + 1.65 * d.daily_sd * SQRT(sp.lead_time_days) AS reorder_point
    FROM products p
    JOIN suppliers sp ON sp.supplier_id = p.supplier_id
    JOIN demand d ON d.product_id = p.product_id
    LEFT JOIN stock st ON st.product_id = p.product_id
)
SELECT
    product_name,
    supplier_name,
    lead_time_days,
    on_hand,
    ROUND(daily_rate, 2) AS daily_rate,
    ROUND(on_hand / daily_rate, 1) AS days_of_cover,
    CEILING(reorder_point) AS reorder_point,
    CASE
        WHEN on_hand = 0 THEN 'STOCKOUT'
        WHEN on_hand <= reorder_point THEN 'REORDER NOW'
        ELSE 'OK'
    END AS status,
    CEILING(GREATEST(0, daily_rate * (lead_time_days + 30) + safety_stock - on_hand)) AS suggested_order_qty
FROM calc
ORDER BY days_of_cover;