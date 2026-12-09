-- ============================================================
-- Day 1 数据体检：先看清数据长什么样，再谈分析
-- 表：ecommerce.retail_raw（UCI Online Retail，541,909 行）
-- ============================================================
USE ecommerce;

-- 1. 总量与时间跨度
SELECT '1.总量' AS item,
       COUNT(*)                          AS rows_total,
       COUNT(DISTINCT invoice_no)        AS invoices,
       COUNT(DISTINCT customer_id)       AS customers,
       MIN(invoice_date)                 AS first_dt,
       MAX(invoice_date)                 AS last_dt
FROM retail_raw;

-- 2. 缺失值：哪几列是干净的，哪几列有洞
SELECT '2.缺失' AS item,
       SUM(customer_id IS NULL)          AS null_customer,
       ROUND(100.0*SUM(customer_id IS NULL)/COUNT(*), 2) AS null_customer_pct,
       SUM(description IS NULL OR description='')        AS null_desc,
       SUM(unit_price IS NULL)           AS null_price,
       SUM(quantity IS NULL)             AS null_qty
FROM retail_raw;

-- 3. 退货与异常单据：负数量、C 开头发票号
SELECT '3.退货' AS item,
       SUM(quantity < 0)                                     AS negative_qty_rows,
       SUM(invoice_no LIKE 'C%')                             AS cancel_invoice_rows,
       SUM(quantity < 0 AND invoice_no NOT LIKE 'C%')        AS negative_not_cancel,
       SUM(quantity = 0)                                     AS zero_qty_rows
FROM retail_raw;

-- 4. 价格异常：0 元、负价、极高价
SELECT '4.价格' AS item,
       SUM(unit_price <= 0)              AS price_le_0,
       SUM(unit_price > 1000)            AS price_gt_1000,
       MAX(unit_price)                   AS max_price,
       MAX(quantity)                     AS max_qty,
       MIN(quantity)                     AS min_qty
FROM retail_raw;

-- 5. 非商品行：邮费、手工调整、银行手续费、样品等
SELECT stock_code, COUNT(*) AS rows_cnt, SUM(quantity) AS qty
FROM retail_raw
WHERE stock_code IN ('POST','D','M','BANK CHARGES','PAD','DOT','C2','CRUK')
GROUP BY stock_code
ORDER BY rows_cnt DESC;

-- 6. 完全重复的行（同一发票同一商品重复出现）
SELECT '6.重复' AS item, COUNT(*) AS dup_groups
FROM (
  SELECT invoice_no, stock_code, quantity, unit_price, COUNT(*) c
  FROM retail_raw
  GROUP BY invoice_no, stock_code, quantity, unit_price
  HAVING c > 1
) t;

-- 7. 单笔订单金额分布（看长尾，决定是否要看大客户）
SELECT '7.订单金额' AS item,
       ROUND(MIN(amt),2) AS min_amt,
       ROUND(AVG(amt),2) AS avg_amt,
       ROUND(MAX(amt),2) AS max_amt
FROM (SELECT invoice_no, SUM(quantity*unit_price) amt FROM retail_raw GROUP BY invoice_no) x;
