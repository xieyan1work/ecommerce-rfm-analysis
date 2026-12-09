-- ============================================================
-- Day 1 口径确认 + 第一批业务结论（数字直接来自库）
-- 分析口径：排除取消单与退货行，只看正向成交
-- ============================================================
USE ecommerce;

-- 0. 清洗后构成
SELECT SUM(is_cancel) AS cancel_rows, SUM(is_return) AS return_rows,
       SUM(is_cancel=0 AND is_return=0) AS valid_rows,
       ROUND(SUM(CASE WHEN is_cancel=0 AND is_return=0 THEN amount ELSE 0 END),2) AS gmv
FROM retail_clean;

-- 1. 月度 GMV 与订单数（看季节性与 2011-12 是否被截断）
SELECT DATE_FORMAT(invoice_date,'%Y-%m') AS ym,
       COUNT(DISTINCT invoice_no) AS orders,
       COUNT(DISTINCT customer_id) AS customers,
       ROUND(SUM(amount),0) AS gmv
FROM retail_clean
WHERE is_cancel=0 AND is_return=0
GROUP BY ym ORDER BY ym;

-- 2. 复购率：下过 ≥2 单的客户占比，以及他们贡献的收入
WITH cust AS (
  SELECT customer_id,
         COUNT(DISTINCT invoice_no) AS orders,
         SUM(amount) AS revenue
  FROM retail_clean
  WHERE is_cancel=0 AND is_return=0 AND customer_id IS NOT NULL
  GROUP BY customer_id
)
SELECT COUNT(*) AS customers,
       SUM(orders >= 2) AS repeat_customers,
       ROUND(100.0*SUM(orders >= 2)/COUNT(*),1) AS repeat_rate_pct,
       ROUND(SUM(CASE WHEN orders>=2 THEN revenue ELSE 0 END)/SUM(revenue)*100,1) AS repeat_revenue_share_pct
FROM cust;

-- 3. 客户集中度：Top 5% 客户贡献多少收入
WITH cust AS (
  SELECT customer_id, SUM(amount) AS revenue
  FROM retail_clean
  WHERE is_cancel=0 AND is_return=0 AND customer_id IS NOT NULL
  GROUP BY customer_id
), ranked AS (
  SELECT revenue, PERCENT_RANK() OVER (ORDER BY revenue DESC) AS pr
  FROM cust
)
SELECT ROUND(100.0*SUM(CASE WHEN pr <= 0.05 THEN revenue ELSE 0 END)/SUM(revenue),1) AS top5pct_revenue_share
FROM ranked;

-- 4. 客单价
SELECT ROUND(AVG(amt),2) AS avg_order_value
FROM (SELECT invoice_no, SUM(amount) amt FROM retail_clean
      WHERE is_cancel=0 AND is_return=0 GROUP BY invoice_no) t;
