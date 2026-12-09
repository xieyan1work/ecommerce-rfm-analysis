-- ============================================================
-- Day 2：RFM 客户分层
-- 观测日：2011-12-10（数据最后一天 +1）
-- 口径：有客户ID、非取消单、非退货
-- ============================================================
USE ecommerce;

WITH base AS (
    SELECT customer_id,
           MAX(invoice_date)                     AS last_order_dt,
           DATEDIFF('2011-12-10', MAX(invoice_date)) AS recency_days,
           COUNT(DISTINCT invoice_no)            AS frequency,
           ROUND(SUM(amount), 2)                 AS monetary
    FROM retail_clean
    WHERE customer_id IS NOT NULL
      AND is_cancel = 0
      AND is_return = 0
    GROUP BY customer_id
),
scored AS (
    SELECT *,
           -- R 越小越好：倒序给分，最近买过的得 5 分
           NTILE(5) OVER (ORDER BY recency_days DESC) AS r_score,
           NTILE(5) OVER (ORDER BY frequency ASC)     AS f_score,
           NTILE(5) OVER (ORDER BY monetary ASC)      AS m_score
    FROM base
),
segmented AS (
    SELECT *,
           CASE
             WHEN r_score >= 4 AND f_score >= 4 AND m_score >= 4 THEN '重要价值'
             WHEN r_score >= 4 AND f_score <  4 AND m_score >= 4 THEN '重要发展'
             WHEN r_score <  4 AND f_score >= 4 AND m_score >= 4 THEN '重要保持'
             WHEN r_score <  4 AND f_score <  4 AND m_score >= 4 THEN '重要挽留'
             WHEN r_score >= 4 AND f_score >= 4 AND m_score <  4 THEN '一般价值'
             WHEN r_score >= 4 AND f_score <  4 AND m_score <  4 THEN '一般发展'
             WHEN r_score <  4 AND f_score >= 4 AND m_score <  4 THEN '一般保持'
             ELSE '流失客户'
           END AS segment
    FROM scored
)
SELECT segment,
       COUNT(*)                                        AS customers,
       ROUND(100.0*COUNT(*)/SUM(COUNT(*)) OVER (), 1)   AS customer_pct,
       ROUND(SUM(monetary), 0)                         AS revenue,
       ROUND(100.0*SUM(monetary)/SUM(SUM(monetary)) OVER (), 1) AS revenue_pct,
       ROUND(AVG(recency_days), 0)                     AS avg_recency_days,
       ROUND(AVG(frequency), 1)                        AS avg_orders,
       ROUND(AVG(monetary), 0)                         AS avg_revenue
FROM segmented
GROUP BY segment
ORDER BY revenue DESC;
