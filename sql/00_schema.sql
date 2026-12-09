-- 电商复购分析 · 建表脚本
-- 数据库：ecommerce（需先执行 CREATE DATABASE ecommerce;）
-- 执行顺序：00_schema.sql → load_raw.sql → day1_profile.sql → day1_clean.sql → ...
-- 说明：retail_clean 表在 day1_clean.sql 中创建，此处只建原始表 retail_raw。

CREATE TABLE IF NOT EXISTS retail_raw (
    invoice_no   VARCHAR(20)   NOT NULL COMMENT '订单号（C 开头为取消单）',
    stock_code   VARCHAR(20)   NOT NULL COMMENT '商品编码',
    description  VARCHAR(255)  DEFAULT NULL COMMENT '商品描述',
    quantity     INT           NOT NULL COMMENT '数量（负数=退货）',
    invoice_date DATETIME      NOT NULL COMMENT '下单时间',
    unit_price   DECIMAL(12,4) NOT NULL COMMENT '单价',
    customer_id  INT           DEFAULT NULL COMMENT '客户ID（缺失为 NULL）',
    country      VARCHAR(64)   DEFAULT NULL COMMENT '国家'
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COMMENT='零售交易原始明细（导入用）';
