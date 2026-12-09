-- ============================================================
-- Day 1 清洗：把“能分析的表”建出来，每条规则都可追溯
-- 原始 541,909 行 → 明细表 retail_clean（保留退货/无 ID 行，供不同分析用）
-- ============================================================
USE ecommerce;
DROP TABLE IF EXISTS retail_clean;
CREATE TABLE retail_clean (
  invoice_no   VARCHAR(20),
  stock_code   VARCHAR(20),
  description  VARCHAR(255),
  quantity     INT,
  invoice_date DATETIME,
  unit_price   DECIMAL(12,4),
  customer_id  INT NULL,
  country      VARCHAR(64),
  is_cancel    TINYINT,      -- 1=取消单（C 开头）
  is_return    TINYINT,      -- 1=负数量
  amount       DECIMAL(14,2) -- quantity*unit_price
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4;

INSERT INTO retail_clean
SELECT invoice_no, stock_code, description, quantity, invoice_date, unit_price, customer_id, country,
       CASE WHEN invoice_no LIKE 'C%' THEN 1 ELSE 0 END,
       CASE WHEN quantity < 0 THEN 1 ELSE 0 END,
       ROUND(quantity * unit_price, 2)
FROM retail_raw
WHERE quantity <> 0
  AND unit_price > 0
  AND stock_code NOT IN ('POST','DOT','M','C2','D','BANK CHARGES','CRUK','PAD')
  AND description IS NOT NULL AND description <> '';

SELECT COUNT(*) AS clean_rows FROM retail_clean;

-- 每个剔除规则各砍掉多少行（面试被问“你怎么清洗”直接念这张表）
SELECT '取消单 C 前缀'        AS rule, SUM(invoice_no LIKE 'C%')            AS removed FROM retail_raw
UNION ALL SELECT '负数量',      SUM(quantity < 0)                            FROM retail_raw
UNION ALL SELECT '零/负单价',    SUM(unit_price <= 0)                        FROM retail_raw
UNION ALL SELECT '非商品编码',   SUM(stock_code IN ('POST','DOT','M','C2','D','BANK CHARGES','CRUK','PAD')) FROM retail_raw
UNION ALL SELECT '描述为空',     SUM(description IS NULL OR description = '') FROM retail_raw
UNION ALL SELECT '无客户ID',     SUM(customer_id IS NULL)                    FROM retail_raw;
