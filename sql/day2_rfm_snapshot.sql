-- ============================================================
-- 练习 4（v2）：回到 2011-06-30 看当时的客户分层
-- 改动：观测日不再用会话变量 @obs，改用 CTE 常量 params
--       好处：整段一次性执行，不会因为"只跑了半句"而得到空表
-- ============================================================
USE ecommerce;

WITH params AS (
    SELECT CAST('2011-06-30' AS DATE) AS obs      -- ★ 改这一行 = 换观测日
),
base AS (
    SELECT r.customer_id,
           MAX(r.invoice_date)                          AS last_order_dt,
           DATEDIFF(MAX(p.obs), MAX(r.invoice_date))    AS recency_days,
           COUNT(DISTINCT r.invoice_no)                 AS frequency,
           ROUND(SUM(r.amount), 2)                      AS monetary
    FROM retail_clean r
    CROSS JOIN params p
    WHERE r.customer_id IS NOT NULL
      AND r.is_cancel = 0
      AND r.is_return = 0
      AND r.invoice_date <= p.obs                  -- ★ 把观测日之后的订单截断
    GROUP BY r.customer_id
),
scored AS (
    SELECT *,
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
