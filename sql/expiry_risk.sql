
USE medistock_db;

WITH asof AS (
    SELECT MAX(sale_date) AS today FROM sales
),
rate AS (
    SELECT s.product_id, SUM(s.quantity) / 90 AS daily_rate
    FROM sales s
    CROSS JOIN asof a
    WHERE s.sale_date > a.today - INTERVAL 90 DAY
    GROUP BY s.product_id
),
stock AS (
    SELECT
        b.batch_id,
        b.product_id,
        b.batch_no,
        b.expiry_date,
        b.quantity_received - COALESCE(SUM(s.quantity), 0) AS on_hand
    FROM batches b
    LEFT JOIN sales s ON s.batch_id = b.batch_id
    GROUP BY b.batch_id, b.product_id, b.batch_no, b.expiry_date, b.quantity_received
),
ranked AS (
    SELECT
        st.*,
        SUM(CASE WHEN st.expiry_date > a.today THEN st.on_hand ELSE 0 END)
            OVER (PARTITION BY st.product_id ORDER BY st.expiry_date) AS cum_on_hand
    FROM stock st
    CROSS JOIN asof a
    WHERE st.on_hand > 0
),
scored AS (
    SELECT
        r.product_id,
        r.batch_no,
        r.expiry_date,
        r.on_hand,
        DATEDIFF(r.expiry_date, a.today) AS days_to_expiry,
        COALESCE(rt.daily_rate, 0) AS daily_rate,
        CASE
            WHEN r.expiry_date <= a.today THEN r.on_hand
            ELSE CEILING(GREATEST(0, LEAST(r.on_hand,
                r.cum_on_hand - COALESCE(rt.daily_rate, 0) * DATEDIFF(r.expiry_date, a.today))))
        END AS units_at_risk
    FROM ranked r
    CROSS JOIN asof a
    LEFT JOIN rate rt ON rt.product_id = r.product_id
)
SELECT
    p.product_name,
    sc.batch_no,
    sc.expiry_date,
    sc.on_hand,
    sc.days_to_expiry,
    ROUND(sc.daily_rate, 2) AS daily_rate,
    sc.units_at_risk,
    CASE WHEN sc.days_to_expiry <= 0 THEN 'EXPIRED' ELSE 'AT RISK' END AS status,
    ROUND(sc.units_at_risk * p.unit_cost, 2) AS value_at_risk
FROM scored sc
JOIN products p ON p.product_id = sc.product_id
WHERE sc.units_at_risk > 0
ORDER BY value_at_risk DESC;