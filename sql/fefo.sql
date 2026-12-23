USE medistock_db;

WITH asof AS (
    SELECT MAX(sale_date) AS today FROM sales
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
)
SELECT
    p.product_name,
    st.batch_no,
    st.expiry_date,
    st.on_hand,
    DATEDIFF(st.expiry_date, a.today) AS days_to_expiry,
    ROW_NUMBER() OVER (PARTITION BY st.product_id ORDER BY st.expiry_date) AS fefo_order
FROM stock st
JOIN products p ON p.product_id = st.product_id
CROSS JOIN asof a
WHERE st.on_hand > 0
  AND st.expiry_date > a.today
ORDER BY p.product_name, fefo_order;