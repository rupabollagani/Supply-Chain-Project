## Create supply_chain_db
CREATE DATABASE IF NOT EXISTS supply_chain_db;
USE supply_chain_db;

-- Drop in child-to-parent order if re-running
DROP TABLE IF EXISTS fact_inventory;
DROP TABLE IF EXISTS fact_orders;
DROP TABLE IF EXISTS dim_product;
DROP TABLE IF EXISTS dim_supplier;
DROP TABLE IF EXISTS dim_warehouse;
DROP TABLE IF EXISTS dim_customer;

-- 1. Dimension: Products (92 rows)
CREATE TABLE dim_product (
    product_id          VARCHAR(20) PRIMARY KEY,
    product_name        VARCHAR(100) NOT NULL,
    category            VARCHAR(50) NOT NULL,
    sub_category        VARCHAR(50) NOT NULL,
    unit_cost           DECIMAL(12, 2) NOT NULL,
    unit_price          DECIMAL(12, 2) NOT NULL,
    primary_supplier_id VARCHAR(20) NOT NULL
);

-- 2. Dimension: Suppliers (32 rows)
CREATE TABLE dim_supplier (
    supplier_id       VARCHAR(20) PRIMARY KEY,
    supplier_name     VARCHAR(100) NOT NULL,
    supplier_country  VARCHAR(50) NOT NULL,
    supplier_city     VARCHAR(50) NOT NULL,
    supplier_tier     VARCHAR(10) NOT NULL,
    reliability_score DECIMAL(5, 2) NOT NULL
);

-- 3. Dimension: Warehouses (20 rows)
CREATE TABLE dim_warehouse (
    warehouse_id      VARCHAR(20) PRIMARY KEY,
    warehouse_city    VARCHAR(50) NOT NULL,
    warehouse_country VARCHAR(50) NOT NULL,
    warehouse_region  VARCHAR(50) NOT NULL,
    capacity_units    INT NOT NULL
);

-- 4. Dimension: Customers (1,500 rows)
CREATE TABLE dim_customer (
    customer_id       VARCHAR(20) PRIMARY KEY,
    customer_region   VARCHAR(50) NOT NULL,
    customer_country  VARCHAR(50) NOT NULL,
    customer_city     VARCHAR(50) NOT NULL,
    customer_segment  VARCHAR(50) NOT NULL
);

-- 5. Fact: Orders (12,000 rows)
CREATE TABLE fact_orders (
    order_id               VARCHAR(20) PRIMARY KEY,
    customer_id            VARCHAR(20) NULL,
    product_id             VARCHAR(20) NOT NULL,
    supplier_id            VARCHAR(20) NOT NULL,
    warehouse_id           VARCHAR(20) NOT NULL,
    order_date             DATE NOT NULL,
    ship_date              DATE NOT NULL,
    promised_delivery_date DATE NOT NULL,
    actual_delivery_date   DATE NOT NULL,
    ship_mode              VARCHAR(30) NOT NULL,
    carrier                VARCHAR(50) NOT NULL,
    order_quantity         INT NOT NULL,
    shipped_quantity       INT NOT NULL,
    unit_price             DECIMAL(12, 2) NOT NULL,
    unit_cost              DECIMAL(12, 2) NOT NULL,
    revenue                DECIMAL(14, 2) NOT NULL,
    cogs                   DECIMAL(14, 2) NOT NULL,
    shipping_cost          DECIMAL(12, 2) NOT NULL,
    processing_days        INT NOT NULL,
    transit_days           INT NOT NULL,
    delay_days             INT NOT NULL,
    delivery_status        VARCHAR(30) NOT NULL,
    fill_rate_pct          DECIMAL(6, 2) NOT NULL,
    perfect_order          TINYINT NOT NULL,
    order_cycle_days       INT NOT NULL,
    processing_cycle_days  INT NOT NULL,
    transit_days_raw       INT NOT NULL,
    CONSTRAINT fk_orders_product   FOREIGN KEY (product_id)   REFERENCES dim_product(product_id),
    CONSTRAINT fk_orders_supplier  FOREIGN KEY (supplier_id)  REFERENCES dim_supplier(supplier_id),
    CONSTRAINT fk_orders_warehouse FOREIGN KEY (warehouse_id) REFERENCES dim_warehouse(warehouse_id)
);

-- 6. Fact: Inventory (6,228 rows)
CREATE TABLE fact_inventory (
    product_id     VARCHAR(20) NOT NULL,
    warehouse_id   VARCHAR(20) NOT NULL,
    snapshot_date  DATE NOT NULL,
    stock_on_hand  INT NOT NULL,
    reorder_level  INT NOT NULL,
    safety_stock   INT NOT NULL,
    units_received INT NOT NULL,
    units_shipped  INT NOT NULL,
    days_of_supply DECIMAL(10, 2) NOT NULL,
    stockout_flag  TINYINT NOT NULL,
    PRIMARY KEY (product_id, warehouse_id, snapshot_date),
    CONSTRAINT fk_inv_product   FOREIGN KEY (product_id)   REFERENCES dim_product(product_id),
    CONSTRAINT fk_inv_warehouse FOREIGN KEY (warehouse_id) REFERENCES dim_warehouse(warehouse_id)
);

## Verify 100% of Rows Loaded Properly
USE supply_chain_db;

-- Clean up any empty strings if imported via GUI Wizard
SET SQL_SAFE_UPDATES = 0;
UPDATE fact_orders SET customer_id = NULL WHERE TRIM(customer_id) = '';
SET SQL_SAFE_UPDATES = 1;

-- Confirm exact row counts across all 6 tables
SELECT 'dim_product'    AS table_name, COUNT(*) AS imported_rows, 92    AS expected_rows FROM dim_product
UNION ALL SELECT 'dim_supplier',   COUNT(*), 32    FROM dim_supplier
UNION ALL SELECT 'dim_warehouse',  COUNT(*), 20    FROM dim_warehouse
UNION ALL SELECT 'dim_customer',   COUNT(*), 1500  FROM dim_customer
UNION ALL SELECT 'fact_orders',    COUNT(*), 12000 FROM fact_orders
UNION ALL SELECT 'fact_inventory', COUNT(*), 6228  FROM fact_inventory;

## Bulk Import Script for All Tables
SET GLOBAL local_infile = 1;
SET FOREIGN_KEY_CHECKS = 0;
USE supply_chain_db;

-- Clear any partial rows
TRUNCATE TABLE fact_inventory;
TRUNCATE TABLE fact_orders;
TRUNCATE TABLE dim_customer;
TRUNCATE TABLE dim_warehouse;
TRUNCATE TABLE dim_supplier;
TRUNCATE TABLE dim_product;

-- 1. Load Dimensions (using forward slashes '/')
LOAD DATA LOCAL INFILE 'C:/Users/satis/OneDrive/Desktop/SupplyChain_SQL/Dim_Product.csv'
INTO TABLE dim_product
FIELDS TERMINATED BY ',' ENCLOSED BY '"'
LINES TERMINATED BY '\r\n'
IGNORE 1 ROWS;

LOAD DATA LOCAL INFILE 'C:/Users/satis/OneDrive/Desktop/SupplyChain_SQL/Dim_Supplier.csv'
INTO TABLE dim_supplier
FIELDS TERMINATED BY ',' ENCLOSED BY '"'
LINES TERMINATED BY '\r\n'
IGNORE 1 ROWS;

LOAD DATA LOCAL INFILE 'C:/Users/satis/OneDrive/Desktop/SupplyChain_SQL/Dim_Warehouse.csv'
INTO TABLE dim_warehouse
FIELDS TERMINATED BY ',' ENCLOSED BY '"'
LINES TERMINATED BY '\r\n'
IGNORE 1 ROWS;

LOAD DATA LOCAL INFILE 'C:/Users/satis/OneDrive/Desktop/SupplyChain_SQL/Dim_Customer.csv'
INTO TABLE dim_customer
FIELDS TERMINATED BY ',' ENCLOSED BY '"'
LINES TERMINATED BY '\r\n'
IGNORE 1 ROWS;

-- 2. Load Fact_Orders
LOAD DATA LOCAL INFILE 'C:/Users/satis/OneDrive/Desktop/SupplyChain_SQL/Fact_Orders.csv'
INTO TABLE fact_orders
FIELDS TERMINATED BY ',' ENCLOSED BY '"'
LINES TERMINATED BY '\r\n'
IGNORE 1 ROWS
(order_id, @v_cust_id, product_id, supplier_id, warehouse_id,
 @v_ord_dt, @v_ship_dt, @v_prom_dt, @v_act_dt,
 ship_mode, carrier, order_quantity, shipped_quantity,
 unit_price, unit_cost, revenue, cogs, shipping_cost,
 processing_days, transit_days, delay_days, delivery_status,
 fill_rate_pct, perfect_order, order_cycle_days, processing_cycle_days, transit_days_raw)
SET 
  customer_id            = NULLIF(NULLIF(TRIM(@v_cust_id), ''), '""'),
  order_date             = COALESCE(STR_TO_DATE(@v_ord_dt, '%Y-%m-%d'), STR_TO_DATE(@v_ord_dt, '%d-%m-%Y')),
  ship_date              = COALESCE(STR_TO_DATE(@v_ship_dt, '%Y-%m-%d'), STR_TO_DATE(@v_ship_dt, '%d-%m-%Y')),
  promised_delivery_date = COALESCE(STR_TO_DATE(@v_prom_dt, '%Y-%m-%d'), STR_TO_DATE(@v_prom_dt, '%d-%m-%Y')),
  actual_delivery_date   = COALESCE(STR_TO_DATE(@v_act_dt, '%Y-%m-%d'), STR_TO_DATE(@v_act_dt, '%d-%m-%Y'));

-- 3. Load Fact_Inventory
LOAD DATA LOCAL INFILE 'C:/Users/satis/OneDrive/Desktop/SupplyChain_SQL/Fact_Inventory.csv'
INTO TABLE fact_inventory
FIELDS TERMINATED BY ',' ENCLOSED BY '"'
LINES TERMINATED BY '\r\n'
IGNORE 1 ROWS
(product_id, warehouse_id, @v_snap_dt,
 stock_on_hand, reorder_level, safety_stock,
 units_received, units_shipped, days_of_supply, stockout_flag)
SET 
  snapshot_date = COALESCE(STR_TO_DATE(@v_snap_dt, '%Y-%m-%d'), STR_TO_DATE(@v_snap_dt, '%d-%m-%Y'));

SET FOREIGN_KEY_CHECKS = 1;

-- 4. Verify exact row counts
SELECT 'dim_product'    AS table_name, COUNT(*) AS row_count FROM dim_product
UNION ALL SELECT 'dim_supplier',   COUNT(*) FROM dim_supplier
UNION ALL SELECT 'dim_warehouse',  COUNT(*) FROM dim_warehouse
UNION ALL SELECT 'dim_customer',   COUNT(*) FROM dim_customer
UNION ALL SELECT 'fact_orders',    COUNT(*) FROM fact_orders
UNION ALL SELECT 'fact_inventory', COUNT(*) FROM fact_inventory;

## Order & Sales KPIs
USE supply_chain_db;

WITH max_dt AS (
    SELECT MAX(order_date) AS latest_order_date FROM fact_orders
),
sales_metrics AS (
    SELECT
        COUNT(DISTINCT o.order_id)                                          AS total_orders,
        SUM(o.revenue)                                                      AS total_sales_revenue,
        AVG(o.revenue)                                                      AS average_order_value,
        AVG(o.fill_rate_pct)                                                AS order_fulfillment_rate_pct,
        AVG(o.perfect_order) * 100                                          AS perfect_order_rate_pct,
        SUM(CASE WHEN YEAR(o.order_date) = 2023 THEN o.revenue ELSE 0 END)  AS sales_2023,
        SUM(CASE WHEN YEAR(o.order_date) = 2024 THEN o.revenue ELSE 0 END)  AS sales_ytd_2024,
        SUM(CASE 
            WHEN YEAR(o.order_date) = YEAR(m.latest_order_date)
             AND QUARTER(o.order_date) = QUARTER(m.latest_order_date)
            THEN o.revenue ELSE 0 
        END)                                                                AS sales_qtd,
        SUM(CASE 
            WHEN YEAR(o.order_date) = YEAR(m.latest_order_date)
             AND MONTH(o.order_date) = MONTH(m.latest_order_date)
            THEN o.revenue ELSE 0 
        END)                                                                AS sales_mtd
    FROM fact_orders o
    CROSS JOIN max_dt m
    JOIN dim_warehouse w ON o.warehouse_id = w.warehouse_id
    -- WHERE w.warehouse_region = 'Europe'   -- Uncomment for Europe Dashboard numbers
)
SELECT
    total_orders,
    ROUND(total_sales_revenue, 2)                                           AS total_sales_revenue,
    ROUND(average_order_value, 2)                                           AS aov,
    ROUND(order_fulfillment_rate_pct, 2)                                    AS order_fulfillment_rate_pct,
    ROUND(perfect_order_rate_pct, 2)                                        AS perfect_order_rate_pct,
    ROUND(sales_2023, 2)                                                    AS revenue_2023,
    ROUND(sales_ytd_2024, 2)                                                AS sales_ytd,
    ROUND(((sales_ytd_2024 - sales_2023) / NULLIF(sales_2023, 0)) * 100, 2) AS sales_growth_pct,
    ROUND(sales_qtd, 2)                                                     AS sales_qtd,
    ROUND(sales_mtd, 2)                                                     AS sales_mtd
FROM sales_metrics;

## Sales Breakdowns (Top 5 Warehouse Cities, Category & Region)
-- 1. Top 5 Warehouse Cities by Sales (Dashboard Middle-Left Bar Chart)
SELECT 
    w.warehouse_city,
    COUNT(o.order_id)        AS total_orders,
    ROUND(SUM(o.revenue), 2) AS total_sales
FROM fact_orders o
JOIN dim_warehouse w ON o.warehouse_id = w.warehouse_id
WHERE w.warehouse_region = 'Europe'   -- Remove WHERE for Global Top 5
GROUP BY w.warehouse_city
ORDER BY total_sales DESC
LIMIT 5;

-- 2. Sales by Product Category
SELECT 
    p.category,
    COUNT(o.order_id)        AS total_orders,
    ROUND(SUM(o.revenue), 2) AS total_sales,
    ROUND(SUM(o.revenue) * 100.0 / SUM(SUM(o.revenue)) OVER (), 2) AS revenue_share_pct
FROM fact_orders o
JOIN dim_product p ON o.product_id = p.product_id
GROUP BY p.category
ORDER BY total_sales DESC;

-- 3. Sales by Customer Region (LEFT JOIN preserves the 4 blank Customer_ID rows)
SELECT 
    COALESCE(c.customer_region, 'Unassigned') AS customer_region,
    COUNT(o.order_id)                         AS total_orders,
    ROUND(SUM(o.revenue), 2)                  AS total_sales
FROM fact_orders o
LEFT JOIN dim_customer c ON o.customer_id = c.customer_id
GROUP BY COALESCE(c.customer_region, 'Unassigned')
ORDER BY total_sales DESC;

## Inventory & Stock KPIs (Stock, Valuation, Turnover, DOH & Risk)
WITH monthly_inv AS (
    SELECT 
        i.snapshot_date,
        SUM(i.stock_on_hand * p.unit_cost) AS monthly_inv_value
    FROM fact_inventory i
    JOIN dim_product p   ON i.product_id = p.product_id
    JOIN dim_warehouse w ON i.warehouse_id = w.warehouse_id
    -- WHERE w.warehouse_region = 'Europe'   -- Uncomment for Europe Dashboard numbers
    GROUP BY i.snapshot_date
),
inv_agg AS (
    SELECT
        SUM(i.stock_on_hand)                                    AS cumulative_stock_on_hand,
        SUM(i.stock_on_hand * p.unit_cost)                      AS cumulative_inventory_value,
        SUM(i.units_received)                                   AS total_units_received,
        SUM(i.units_shipped)                                    AS total_units_shipped,
        SUM(CASE WHEN i.snapshot_date = '2024-12-31' THEN i.stock_on_hand ELSE 0 END) AS latest_stock_dec_2024,
        SUM(CASE WHEN i.snapshot_date = '2024-12-31' THEN i.stock_on_hand * p.unit_cost ELSE 0 END) AS latest_value_dec_2024,
        AVG(i.days_of_supply)                                   AS avg_days_of_supply,
        AVG(i.stockout_flag) * 100                              AS stockout_rate_pct,
        SUM(CASE WHEN i.stock_on_hand < i.reorder_level THEN 1 ELSE 0 END) * 100.0 / COUNT(*) AS reorder_trigger_pct
    FROM fact_inventory i
    JOIN dim_product p   ON i.product_id = p.product_id
    JOIN dim_warehouse w ON i.warehouse_id = w.warehouse_id
    -- WHERE w.warehouse_region = 'Europe'   -- Uncomment for Europe Dashboard numbers
),
cogs_agg AS (
    SELECT 
        SUM(o.cogs) AS total_cogs_all,
        SUM(CASE WHEN YEAR(o.order_date) = 2024 THEN o.cogs ELSE 0 END) AS total_cogs_2024
    FROM fact_orders o
    JOIN dim_warehouse w ON o.warehouse_id = w.warehouse_id
    -- WHERE w.warehouse_region = 'Europe'   -- Uncomment for Europe Dashboard numbers
)
SELECT
    ia.cumulative_stock_on_hand,
    ROUND(ia.cumulative_inventory_value, 2)                                     AS cumulative_inventory_value,
    ia.latest_stock_dec_2024,
    ROUND(ia.latest_value_dec_2024, 2)                                          AS latest_value_dec_2024,
    ROUND((SELECT AVG(monthly_inv_value) FROM monthly_inv), 2)                  AS avg_monthly_inventory_value,
    ia.total_units_received,
    ia.total_units_shipped,
    ROUND(ca.total_cogs_all / (SELECT AVG(monthly_inv_value) FROM monthly_inv), 2)          AS inv_turnover_all_cogs,
    ROUND(ca.total_cogs_2024 / (SELECT AVG(monthly_inv_value) FROM monthly_inv), 2)         AS inv_turnover_2024_cogs,
    ROUND(365.0 / (ca.total_cogs_all / (SELECT AVG(monthly_inv_value) FROM monthly_inv)), 0) AS days_of_inventory_doh,
    ROUND(ia.avg_days_of_supply, 2)                                             AS avg_days_of_supply,
    ROUND(ia.stockout_rate_pct, 2)                                              AS stockout_rate_pct,
    ROUND(ia.reorder_trigger_pct, 2)                                            AS below_reorder_pct
FROM inv_agg ia
CROSS JOIN cogs_agg ca;

## Inventory Dashboard Charts (Top 10 Products, Top 10 Warehouses, Monthly Trend & Category Split)
-- 1. Top 10 Products by Stock on Hand (Middle-Center Chart)
SELECT p.product_name, SUM(i.stock_on_hand) AS total_stock_on_hand
FROM fact_inventory i
JOIN dim_product p   ON i.product_id = p.product_id
JOIN dim_warehouse w ON i.warehouse_id = w.warehouse_id
WHERE w.warehouse_region = 'Europe'
GROUP BY p.product_name
ORDER BY total_stock_on_hand DESC
LIMIT 10;

-- 2. Top 10 Warehouses by Stock on Hand (Middle-Right Chart)
SELECT w.warehouse_city, SUM(i.stock_on_hand) AS total_stock_on_hand
FROM fact_inventory i
JOIN dim_warehouse w ON i.warehouse_id = w.warehouse_id
WHERE w.warehouse_region = 'Europe'
GROUP BY w.warehouse_city
ORDER BY total_stock_on_hand DESC
LIMIT 10;

-- 3. Monthly Inventory Value Trend Jan-Dec 2024 (Bottom-Center Line Chart)
SELECT 
    MONTH(i.snapshot_date)                                  AS month_num,
    DATE_FORMAT(i.snapshot_date, '%b')                      AS month_name,
    ROUND(SUM(i.stock_on_hand * p.unit_cost), 2)            AS inventory_value,
    ROUND(SUM(i.stock_on_hand * p.unit_cost) / 10000000, 1) AS inventory_value_cr
FROM fact_inventory i
JOIN dim_product p   ON i.product_id = p.product_id
JOIN dim_warehouse w ON i.warehouse_id = w.warehouse_id
WHERE w.warehouse_region = 'Europe'
GROUP BY MONTH(i.snapshot_date), DATE_FORMAT(i.snapshot_date, '%b')
ORDER BY month_num ASC;

-- 4. Inventory Value by Product Category (Bottom-Right Bar Chart)
SELECT 
    p.category,
    ROUND(SUM(i.stock_on_hand * p.unit_cost), 2)            AS inventory_value,
    ROUND(SUM(i.stock_on_hand * p.unit_cost) / 10000000, 1) AS inventory_value_cr
FROM fact_inventory i
JOIN dim_product p   ON i.product_id = p.product_id
JOIN dim_warehouse w ON i.warehouse_id = w.warehouse_id
WHERE w.warehouse_region = 'Europe'
GROUP BY p.category
ORDER BY inventory_value DESC;

## Procurement & Supply Chain Cost KPIs
SELECT
    ROUND(SUM(cogs), 2)                                                 AS total_procurement_cost,
    ROUND(SUM(shipping_cost), 2)                                        AS transportation_cost,
    ROUND(SUM(cogs + shipping_cost), 2)                                 AS total_supply_chain_cost,
    ROUND(SUM(shipping_cost) / NULLIF(SUM(shipped_quantity), 0), 4)     AS cost_per_unit_shipped,
    ROUND(SUM(cogs + shipping_cost) / COUNT(order_id), 2)               AS cost_to_serve_per_order,
    ROUND(AVG(processing_days), 2)                                      AS purchase_order_cycle_time_days,
    ROUND((SUM(revenue) - SUM(cogs)) / NULLIF(SUM(cogs), 0) * 100, 2)   AS procurement_roi_pct
FROM fact_orders;

## Logistics, Delivery & Transport Mode Utilization KPIs
-- A. Delivery & Freight Summary
SELECT
    ROUND(SUM(CASE WHEN delivery_status = 'On-Time' THEN 1 ELSE 0 END) * 100.0 / COUNT(*), 2) AS on_time_delivery_pct,
    ROUND(AVG(DATEDIFF(actual_delivery_date, order_date)), 2)                                 AS avg_delivery_lead_time_days,
    ROUND(AVG(CASE WHEN delay_days > 0 THEN delay_days END), 2)                               AS avg_delay_late_orders_days,
    ROUND(AVG(shipping_cost), 2)                                                              AS freight_cost_per_order
FROM fact_orders;

-- B. Transport Mode Utilization & SLA Breakdown
SELECT
    ship_mode,
    COUNT(*)                                                                                  AS total_orders,
    ROUND(COUNT(*) * 100.0 / SUM(COUNT(*)) OVER (), 2)                                        AS utilization_pct,
    ROUND(AVG(shipping_cost), 2)                                                              AS avg_freight_cost,
    ROUND(AVG(transit_days), 2)                                                               AS avg_transit_days,
    ROUND(SUM(CASE WHEN delivery_status = 'On-Time' THEN 1 ELSE 0 END) * 100.0 / COUNT(*), 2) AS mode_otd_pct
FROM fact_orders
GROUP BY ship_mode
ORDER BY utilization_pct DESC;

## Demand & Fulfillment KPIs
SELECT
    ROUND(SUM(shipped_quantity) * 100.0 / NULLIF(SUM(order_quantity), 0), 2)                    AS unit_fill_rate_pct,
    ROUND(SUM(CASE WHEN shipped_quantity < order_quantity THEN 1 ELSE 0 END) * 100.0 / COUNT(*), 2) AS backorder_rate_pct,
    ROUND(AVG(perfect_order) * 100, 2)                                                          AS perfect_order_index_pct,
    ROUND(AVG(order_cycle_days), 2)                                                             AS customer_fulfillment_cycle_days,
    ROUND(STDDEV_SAMP(order_quantity), 2)                                                       AS demand_volatility_std_dev
FROM fact_orders;

## Supplier Performance & Concentration Risk KPIs
-- A. Overall Supplier Scorecard
SELECT
    (SELECT COUNT(*) FROM dim_supplier)                                                         AS active_supplier_count,
    ROUND((SELECT AVG(reliability_score) FROM dim_supplier), 2)                                 AS avg_supplier_quality_rating,
    ROUND(100 - (SELECT AVG(reliability_score) FROM dim_supplier), 2)                           AS supplier_risk_score,
    ROUND(SUM(shipped_quantity) * 100.0 / NULLIF(SUM(order_quantity), 0), 2)                    AS supplier_order_accuracy_pct,
    ROUND(SUM(CASE WHEN delivery_status = 'On-Time' THEN 1 ELSE 0 END) * 100.0 / COUNT(*), 2) AS supplier_sla_compliance_pct
FROM fact_orders;

-- B. Supplier Tier Comparison & Order Concentration
SELECT
    s.supplier_tier,
    COUNT(DISTINCT s.supplier_id)                                                               AS suppliers_in_tier,
    COUNT(o.order_id)                                                                           AS total_orders,
    ROUND(AVG(s.reliability_score), 2)                                                          AS tier_reliability_score,
    ROUND(SUM(CASE WHEN o.delivery_status = 'On-Time' THEN 1 ELSE 0 END) * 100.0 / COUNT(*), 2) AS tier_otd_pct,
    ROUND(SUM(o.revenue), 2)                                                                    AS total_spend_revenue
FROM fact_orders o
JOIN dim_supplier s ON o.supplier_id = s.supplier_id
GROUP BY s.supplier_tier
ORDER BY s.supplier_tier ASC;