-- 步骤4：导入清洗后的 CSV（由 scripts/etl_retail.py 生成，位于 scripts/data/retail_raw.csv）
-- 请从仓库根目录执行：mysql -u root -p ecommerce < sql/load_raw.sql
SET GLOBAL local_infile = 1;
USE ecommerce;
TRUNCATE TABLE retail_raw;

LOAD DATA LOCAL INFILE 'scripts/data/retail_raw.csv'
INTO TABLE retail_raw
CHARACTER SET utf8mb4
FIELDS TERMINATED BY ',' OPTIONALLY ENCLOSED BY '"' ESCAPED BY '"'
LINES TERMINATED BY '\n'
IGNORE 1 LINES
(invoice_no, stock_code, description, @qty, invoice_date, @price, @cid, country)
SET quantity   = NULLIF(@qty, ''),
    unit_price = NULLIF(@price, ''),
    customer_id = NULLIF(@cid, '');

SELECT COUNT(*) AS rows_loaded FROM retail_raw;
SELECT MIN(invoice_date) AS first_dt, MAX(invoice_date) AS last_dt FROM retail_raw;
