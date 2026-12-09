-- ============================================================
-- 练习 5（完成版）：回测 —— 6/30 分层 预测 7/1–12/9 复购
-- 运行：Alt+X 整个脚本；可反复跑（每个 CREATE 前有 DROP）
-- ============================================================
USE ecommerce;

-- Step A：固化 6/30 分层
DROP TABLE IF EXISTS rfm_0630;
CREATE TABLE rfm_0630 AS
WITH params AS (SELECT CAST('2011-06-30' AS DATE) AS obs),
base AS (
    SELECT r.customer_id,
           DATEDIFF(MAX(p.obs), MAX(r.invoice_date)) AS recency_days,
           COUNT(DISTINCT r.invoice_no)              AS frequency,
           ROUND(SUM(r.amount), 2)                   AS monetary
    FROM retail_clean r CROSS JOIN params p
    WHERE r.customer_id IS NOT NULL
      AND r.is_cancel = 0 AND r.is_return = 0
      AND r.invoice_date <= p.obs
    GROUP BY r.customer_id
),
scored AS (
    SELECT *, NTILE(5) OVER (ORDER BY recency_days DESC) AS r_score,
              NTILE(5) OVER (ORDER BY frequency ASC)     AS f_score,
              NTILE(5) OVER (ORDER BY monetary ASC)      AS m_score
    FROM base
)
SELECT customer_id, recency_days, frequency, monetary,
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
FROM scored;

-- Step B：未来窗口的实际行为
DROP TABLE IF EXISTS future_orders;
CREATE TABLE future_orders AS
SELECT customer_id,
       COUNT(DISTINCT invoice_no) AS future_orders,
       ROUND(SUM(amount), 2)      AS future_revenue
FROM retail_clean
WHERE customer_id IS NOT NULL
  AND is_cancel = 0 AND is_return = 0
  AND invoice_date >  DATE '2011-06-30'
  AND invoice_date <= DATE '2011-12-09'
GROUP BY customer_id;

-- Step C：名单 × 未来行为
SELECT s.segment,
       COUNT(*)                                            AS customers,
       COUNT(f.customer_id)                                AS repeat_customers,
       ROUND(100.0 * COUNT(f.customer_id) / COUNT(*), 1)   AS repeat_rate_pct,
       ROUND(SUM(COALESCE(f.future_revenue, 0)), 0)        AS future_revenue,
       ROUND(AVG(COALESCE(f.future_orders, 0)), 2)         AS avg_future_orders
FROM rfm_0630 s
LEFT JOIN future_orders f ON f.customer_id = s.customer_id
GROUP BY s.segment
ORDER BY future_revenue DESC;
