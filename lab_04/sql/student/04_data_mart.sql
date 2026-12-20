-- Buổi 4: Sales Data Mart

-- 1: Process và grain
-- Process được phân tích: bán hàng từ đơn hàng và các dòng sản phẩm trong đơn.
-- Grain của mart.fact_sales: một dòng cho mỗi core.order_items.order_item_id.
-- Do đó quantity, gross_amount, discount_amount và net_amount cộng được theo thời gian,
-- khách hàng, sản phẩm, phương thức thanh toán và trạng thái đơn hàng.
-- Một đơn có thể có nhiều payment; để không nhân bản dòng hàng/doanh thu, fact dùng
-- phương thức của payment mới nhất theo payment_date, payment_id. Đơn chưa có payment
-- được gán phương thức 'not_recorded'.

-- 2: Dimensions và fact
CREATE SCHEMA IF NOT EXISTS mart;

CREATE TABLE IF NOT EXISTS mart.dim_date (
    date_key INTEGER PRIMARY KEY, -- YYYYMMDD
    full_date DATE NOT NULL UNIQUE,
    year_number SMALLINT NOT NULL,
    quarter_number SMALLINT NOT NULL,
    month_number SMALLINT NOT NULL,
    month_name TEXT NOT NULL,
    day_number SMALLINT NOT NULL,
    day_of_week SMALLINT NOT NULL -- ISO: Monday=1 ... Sunday=7
);

CREATE TABLE IF NOT EXISTS mart.dim_customer (
    customer_key BIGINT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    customer_id VARCHAR(9) NOT NULL UNIQUE,
    full_name VARCHAR(200) NOT NULL,
    city VARCHAR(100),
    customer_segment VARCHAR(20),
    customer_status VARCHAR(8) NOT NULL
);

CREATE TABLE IF NOT EXISTS mart.dim_product (
    product_key BIGINT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    product_id VARCHAR(9) NOT NULL UNIQUE,
    product_name VARCHAR(200) NOT NULL,
    category_id VARCHAR(6) NOT NULL,
    category_name VARCHAR(150) NOT NULL,
    product_status VARCHAR(12) NOT NULL
);

CREATE TABLE IF NOT EXISTS mart.dim_payment_method (
    payment_method_key SMALLINT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    payment_method VARCHAR(20) NOT NULL UNIQUE
);

CREATE TABLE IF NOT EXISTS mart.dim_order_status (
    order_status_key SMALLINT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    order_status VARCHAR(10) NOT NULL UNIQUE
);

CREATE TABLE IF NOT EXISTS mart.fact_sales (
    sales_key BIGINT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    order_item_id VARCHAR(11) NOT NULL UNIQUE,
    order_id VARCHAR(9) NOT NULL, -- Degenerate dimension for order-level drill-through
    date_key INTEGER NOT NULL REFERENCES mart.dim_date(date_key),
    customer_key BIGINT NOT NULL REFERENCES mart.dim_customer(customer_key),
    product_key BIGINT NOT NULL REFERENCES mart.dim_product(product_key),
    payment_method_key SMALLINT NOT NULL REFERENCES mart.dim_payment_method(payment_method_key),
    order_status_key SMALLINT NOT NULL REFERENCES mart.dim_order_status(order_status_key),
    quantity INTEGER NOT NULL CHECK (quantity > 0),
    gross_amount NUMERIC(16,2) NOT NULL CHECK (gross_amount >= 0),
    discount_amount NUMERIC(16,2) NOT NULL CHECK (discount_amount >= 0),
    net_amount NUMERIC(16,2) NOT NULL CHECK (net_amount >= 0),
    loaded_at TIMESTAMPTZ NOT NULL DEFAULT now()
);

CREATE INDEX IF NOT EXISTS idx_fact_sales_date ON mart.fact_sales(date_key);
CREATE INDEX IF NOT EXISTS idx_fact_sales_customer ON mart.fact_sales(customer_key);
CREATE INDEX IF NOT EXISTS idx_fact_sales_product ON mart.fact_sales(product_key);
CREATE INDEX IF NOT EXISTS idx_fact_sales_order ON mart.fact_sales(order_id);

-- 3: Load dimensions và fact (idempotent: có thể chạy lại để cập nhật dữ liệu nguồn).
BEGIN;

INSERT INTO mart.dim_customer (customer_id, full_name, city, customer_segment, customer_status)
SELECT customer_id, full_name, city, customer_segment, status
FROM core.customers
ON CONFLICT (customer_id) DO UPDATE SET
    full_name = EXCLUDED.full_name,
    city = EXCLUDED.city,
    customer_segment = EXCLUDED.customer_segment,
    customer_status = EXCLUDED.customer_status;

INSERT INTO mart.dim_product (product_id, product_name, category_id, category_name, product_status)
SELECT p.product_id, p.product_name, p.category_id, c.category_name, p.status
FROM core.products AS p
JOIN core.categories AS c ON c.category_id = p.category_id
ON CONFLICT (product_id) DO UPDATE SET
    product_name = EXCLUDED.product_name,
    category_id = EXCLUDED.category_id,
    category_name = EXCLUDED.category_name,
    product_status = EXCLUDED.product_status;

INSERT INTO mart.dim_payment_method (payment_method)
VALUES ('cash'), ('bank_transfer'), ('card'), ('e_wallet'), ('not_recorded')
ON CONFLICT (payment_method) DO NOTHING;

INSERT INTO mart.dim_order_status (order_status)
SELECT DISTINCT status
FROM core.orders
ON CONFLICT (order_status) DO NOTHING;

INSERT INTO mart.dim_date
    (date_key, full_date, year_number, quarter_number, month_number,
     month_name, day_number, day_of_week)
SELECT DISTINCT
    TO_CHAR(order_date::date, 'YYYYMMDD')::integer,
    order_date::date,
    EXTRACT(YEAR FROM order_date)::smallint,
    EXTRACT(QUARTER FROM order_date)::smallint,
    EXTRACT(MONTH FROM order_date)::smallint,
    TO_CHAR(order_date, 'FMMonth'),
    EXTRACT(DAY FROM order_date)::smallint,
    EXTRACT(ISODOW FROM order_date)::smallint
FROM core.orders
ON CONFLICT (date_key) DO UPDATE SET
    full_date = EXCLUDED.full_date,
    year_number = EXCLUDED.year_number,
    quarter_number = EXCLUDED.quarter_number,
    month_number = EXCLUDED.month_number,
    month_name = EXCLUDED.month_name,
    day_number = EXCLUDED.day_number,
    day_of_week = EXCLUDED.day_of_week;

WITH latest_payment_method AS (
    SELECT DISTINCT ON (order_id) order_id, payment_method
    FROM core.payments
    ORDER BY order_id, payment_date DESC, payment_id DESC
), sales_source AS (
    SELECT oi.order_item_id, oi.order_id, o.order_date::date AS order_date,
           o.customer_id, oi.product_id, o.status AS order_status,
           COALESCE(lpm.payment_method, 'not_recorded') AS payment_method,
           oi.quantity,
           oi.quantity * oi.unit_price AS gross_amount,
           oi.discount_amount,
           oi.quantity * oi.unit_price - oi.discount_amount AS net_amount
    FROM core.order_items AS oi
    JOIN core.orders AS o ON o.order_id = oi.order_id
    LEFT JOIN latest_payment_method AS lpm ON lpm.order_id = o.order_id
)
INSERT INTO mart.fact_sales
    (order_item_id, order_id, date_key, customer_key, product_key,
     payment_method_key, order_status_key, quantity,
     gross_amount, discount_amount, net_amount)
SELECT s.order_item_id, s.order_id,
       TO_CHAR(s.order_date, 'YYYYMMDD')::integer,
       dc.customer_key, dp.product_key, dpm.payment_method_key,
       dos.order_status_key, s.quantity,
       s.gross_amount, s.discount_amount, s.net_amount
FROM sales_source AS s
JOIN mart.dim_customer AS dc ON dc.customer_id = s.customer_id
JOIN mart.dim_product AS dp ON dp.product_id = s.product_id
JOIN mart.dim_payment_method AS dpm ON dpm.payment_method = s.payment_method
JOIN mart.dim_order_status AS dos ON dos.order_status = s.order_status
ON CONFLICT (order_item_id) DO UPDATE SET
    order_id = EXCLUDED.order_id,
    date_key = EXCLUDED.date_key,
    customer_key = EXCLUDED.customer_key,
    product_key = EXCLUDED.product_key,
    payment_method_key = EXCLUDED.payment_method_key,
    order_status_key = EXCLUDED.order_status_key,
    quantity = EXCLUDED.quantity,
    gross_amount = EXCLUDED.gross_amount,
    discount_amount = EXCLUDED.discount_amount,
    net_amount = EXCLUDED.net_amount,
    loaded_at = now();

COMMIT;

-- 4: Năm truy vấn đối soát OLTP ↔ Data Mart

-- Đối soát 1: số dòng hàng nguồn với số fact rows.
SELECT (SELECT COUNT(*) FROM core.order_items) AS oltp_order_item_count,
       (SELECT COUNT(*) FROM mart.fact_sales) AS mart_fact_row_count,
       (SELECT COUNT(*) FROM core.order_items) -
       (SELECT COUNT(*) FROM mart.fact_sales) AS count_difference;

-- Đối soát 2: số đơn hàng có dòng hàng nguồn với số đơn được lưu trong fact.
SELECT (SELECT COUNT(DISTINCT order_id) FROM core.order_items) AS oltp_order_count,
       (SELECT COUNT(DISTINCT order_id) FROM mart.fact_sales) AS mart_order_count,
       (SELECT COUNT(DISTINCT order_id) FROM core.order_items) -
       (SELECT COUNT(DISTINCT order_id) FROM mart.fact_sales) AS count_difference;

-- Đối soát 3: tổng số lượng bán.
SELECT (SELECT COALESCE(SUM(quantity), 0) FROM core.order_items) AS oltp_quantity,
       (SELECT COALESCE(SUM(quantity), 0) FROM mart.fact_sales) AS mart_quantity,
       (SELECT COALESCE(SUM(quantity), 0) FROM core.order_items) -
       (SELECT COALESCE(SUM(quantity), 0) FROM mart.fact_sales) AS quantity_difference;

-- Đối soát 4: doanh thu thuần từ dòng hàng sau giảm giá.
SELECT (SELECT COALESCE(SUM(quantity * unit_price - discount_amount), 0)
        FROM core.order_items) AS oltp_net_revenue,
       (SELECT COALESCE(SUM(net_amount), 0) FROM mart.fact_sales) AS mart_net_revenue,
       (SELECT COALESCE(SUM(quantity * unit_price - discount_amount), 0)
        FROM core.order_items) -
       (SELECT COALESCE(SUM(net_amount), 0) FROM mart.fact_sales) AS revenue_difference;

-- Đối soát 5: kiểm tra dòng fact thiếu liên kết tới một dimension.
SELECT COUNT(*) FILTER (WHERE dd.date_key IS NULL) AS missing_date_dimension,
       COUNT(*) FILTER (WHERE dc.customer_key IS NULL) AS missing_customer_dimension,
       COUNT(*) FILTER (WHERE dp.product_key IS NULL) AS missing_product_dimension,
       COUNT(*) FILTER (WHERE dpm.payment_method_key IS NULL) AS missing_payment_method_dimension,
       COUNT(*) FILTER (WHERE dos.order_status_key IS NULL) AS missing_order_status_dimension
FROM mart.fact_sales AS f
LEFT JOIN mart.dim_date AS dd ON dd.date_key = f.date_key
LEFT JOIN mart.dim_customer AS dc ON dc.customer_key = f.customer_key
LEFT JOIN mart.dim_product AS dp ON dp.product_key = f.product_key
LEFT JOIN mart.dim_payment_method AS dpm ON dpm.payment_method_key = f.payment_method_key
LEFT JOIN mart.dim_order_status AS dos ON dos.order_status_key = f.order_status_key;
