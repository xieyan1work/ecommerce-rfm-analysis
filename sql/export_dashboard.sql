-- 导出用的三条查询（结果由 cmd 重定向存 CSV）
USE ecommerce;

-- 1) 月度趋势
SELECT DATE_FORMAT(invoice_date,'%Y-%m') AS ym,
       COUNT(DISTINCT invoice_no) AS orders,
       COUNT(DISTINCT customer_id) AS customers,
       ROUND(SUM(amount),0) AS gmv
FROM retail_clean
WHERE is_cancel=0 AND is_return=0
GROUP BY ym ORDER BY ym;

-- 2) RFM 分层
WITH base AS (
    SELECT customer_id,
           DATEDIFF('2011-12-10', MAX(invoice_date)) AS recency_days,
           COUNT(DISTINCT invoice_no) AS frequency,
           SUM(amount) AS monetary
    FROM retail_clean
    WHERE customer_id IS NOT NULL AND is_cancel=0 AND is_return=0
    GROUP BY customer_id
), scored AS (
    SELECT *,
           NTILE(5) OVER (ORDER BY recency_days DESC) AS r_score,
           NTILE(5) OVER (ORDER BY frequency ASC)     AS f_score,
           NTILE(5) OVER (ORDER BY monetary ASC)      AS m_score
    FROM base
), seg AS (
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
       COUNT(*) AS customers,
       ROUND(100.0*COUNT(*)/SUM(COUNT(*)) OVER (),1) AS customer_pct,
       ROUND(SUM(monetary),0) AS revenue,
       ROUND(100.0*SUM(monetary)/SUM(SUM(monetary)) OVER (),1) AS revenue_pct
FROM seg GROUP BY segment ORDER BY revenue DESC;

-- 3) 客户集中度
WITH cust AS (
    SELECT customer_id, SUM(amount) AS revenue
    FROM retail_clean
    WHERE customer_id IS NOT NULL AND is_cancel=0 AND is_return=0
    GROUP BY customer_id
), ranked AS (
    SELECT revenue, PERCENT_RANK() OVER (ORDER BY revenue DESC) AS pr FROM cust
)
SELECT 'Top 1%'  AS bucket, ROUND(100.0*SUM(CASE WHEN pr<=0.01 THEN revenue ELSE 0 END)/SUM(revenue),1) AS revenue_share FROM ranked
UNION ALL SELECT 'Top 5%',  ROUND(100.0*SUM(CASE WHEN pr<=0.05 THEN revenue ELSE 0 END)/SUM(revenue),1) FROM ranked
UNION ALL SELECT 'Top 10%', ROUND(100.0*SUM(CASE WHEN pr<=0.10 THEN revenue ELSE 0 END)/SUM(revenue),1) FROM ranked
UNION ALL SELECT 'Top 20%', ROUND(100.0*SUM(CASE WHEN pr<=0.20 THEN revenue ELSE 0 END)/SUM(revenue),1) FROM ranked;
