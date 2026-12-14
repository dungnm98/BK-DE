-- Bài thực hành 1: tạo mô hình OLTP theo yêu cầu nghiệp vụ và hợp đồng dữ liệu thương mại điện tử.
-- Có thể chạy lại trên cùng schema. Nếu đổi cấu trúc bảng, cần reset schema hoặc viết migration trước khi chạy lại.
BEGIN;

CREATE SCHEMA IF NOT EXISTS core;

CREATE TABLE IF NOT EXISTS core.categories (
    category_id VARCHAR(6) PRIMARY KEY CHECK (category_id ~ '^CAT[0-9]{3}$'), -- Mã danh mục, ví dụ CAT001.
    category_name VARCHAR(150) NOT NULL UNIQUE, -- Tên danh mục, không được trùng.
    parent_category_id VARCHAR(6) REFERENCES core.categories(category_id) ON UPDATE CASCADE ON DELETE SET NULL,
    source_system TEXT NOT NULL DEFAULT 'ecommerce', -- Hệ thống nguồn cung cấp dữ liệu.
    ingested_at TIMESTAMPTZ NOT NULL DEFAULT now(), -- Thời điểm dữ liệu được nạp vào nền tảng.
    created_at TIMESTAMPTZ NOT NULL DEFAULT now(), -- Thời điểm bản ghi được tạo.
    updated_at TIMESTAMPTZ NOT NULL DEFAULT now() -- Thời điểm bản ghi được cập nhật gần nhất.
);

CREATE TABLE IF NOT EXISTS core.customers (
    customer_id VARCHAR(9) PRIMARY KEY CHECK (customer_id ~ '^CUS[0-9]{6}$'), -- Mã khách hàng, ví dụ CUS000001.
    full_name VARCHAR(200) NOT NULL,
    email VARCHAR(254) NOT NULL UNIQUE CHECK (email ~* '^[A-Z0-9.!#$%&''*+/=?^_`{|}~-]+@[A-Z0-9.-]+\.[A-Z]{2,}$'), -- Địa chỉ email hợp lệ và duy nhất.
    phone VARCHAR(30), -- Số điện thoại khách hàng.
    city VARCHAR(100),
    customer_segment VARCHAR(20),
    status VARCHAR(8) NOT NULL DEFAULT 'active' CHECK (status IN ('active', 'inactive')), -- Trạng thái khách hàng: active hoặc inactive.
    source_system TEXT NOT NULL DEFAULT 'ecommerce', -- Hệ thống nguồn cung cấp dữ liệu.
    ingested_at TIMESTAMPTZ NOT NULL DEFAULT now(), -- Thời điểm dữ liệu được nạp vào nền tảng.
    created_at TIMESTAMPTZ NOT NULL DEFAULT now(), -- Thời điểm bản ghi được tạo.
    updated_at TIMESTAMPTZ NOT NULL DEFAULT now() -- Thời điểm bản ghi được cập nhật gần nhất.
);

CREATE TABLE IF NOT EXISTS core.products (
    product_id VARCHAR(9) PRIMARY KEY CHECK (product_id ~ '^PRD[0-9]{6}$'), -- Mã sản phẩm, ví dụ PRD000001.
    category_id VARCHAR(6) NOT NULL REFERENCES core.categories(category_id) ON UPDATE CASCADE ON DELETE RESTRICT, -- Mã danh mục của sản phẩm.
    product_name VARCHAR(200) NOT NULL, -- Tên sản phẩm.
    unit_price NUMERIC(14,2) NOT NULL CHECK (unit_price >= 0), -- Giá bán bằng VND, không âm.
    cost_price NUMERIC(14,2) NOT NULL CHECK (cost_price >= 0), -- Giá vốn bằng VND, không âm.
    status VARCHAR(12) NOT NULL DEFAULT 'active' CHECK (status IN ('active', 'inactive', 'discontinued')), -- Trạng thái sản phẩm.
    source_system TEXT NOT NULL DEFAULT 'ecommerce', -- Hệ thống nguồn cung cấp dữ liệu.
    ingested_at TIMESTAMPTZ NOT NULL DEFAULT now(), -- Thời điểm dữ liệu được nạp vào nền tảng.
    created_at TIMESTAMPTZ NOT NULL DEFAULT now(), -- Thời điểm bản ghi được tạo.
    updated_at TIMESTAMPTZ NOT NULL DEFAULT now() -- Thời điểm bản ghi được cập nhật gần nhất.
);

CREATE TABLE IF NOT EXISTS core.orders (
    order_id VARCHAR(9) PRIMARY KEY CHECK (order_id ~ '^ORD[0-9]{6}$'), -- Mã đơn hàng, ví dụ ORD000001.
    customer_id VARCHAR(9) NOT NULL REFERENCES core.customers(customer_id) ON UPDATE CASCADE ON DELETE RESTRICT, -- Mã khách hàng đặt đơn.
    order_date TIMESTAMPTZ NOT NULL, -- Thời điểm đặt hàng, có múi giờ.
    status VARCHAR(10) NOT NULL DEFAULT 'pending' CHECK (status IN ('pending', 'confirmed', 'shipped', 'completed', 'cancelled')), -- Trạng thái đơn hàng.
    shipping_city VARCHAR(100),
    channel VARCHAR(10) NOT NULL CHECK (channel IN ('web', 'mobile_app', 'social')), -- Kênh phát sinh đơn hàng.
    order_total NUMERIC(14,2) NOT NULL CHECK (order_total >= 0),
    source_system TEXT NOT NULL DEFAULT 'ecommerce', -- Hệ thống nguồn cung cấp dữ liệu.
    ingested_at TIMESTAMPTZ NOT NULL DEFAULT now(), -- Thời điểm dữ liệu được nạp vào nền tảng.
    created_at TIMESTAMPTZ NOT NULL DEFAULT now(), -- Thời điểm bản ghi được tạo.
    updated_at TIMESTAMPTZ NOT NULL DEFAULT now() -- Thời điểm bản ghi được cập nhật gần nhất.
);

CREATE TABLE IF NOT EXISTS core.order_items (
    order_item_id VARCHAR(11) PRIMARY KEY CHECK (order_item_id ~ '^ITM[0-9]{8}$'), -- Mã dòng hàng, ví dụ ITM00000001.
    order_id VARCHAR(9) NOT NULL REFERENCES core.orders(order_id) ON UPDATE CASCADE ON DELETE CASCADE, -- Mã đơn hàng chứa dòng hàng này.
    product_id VARCHAR(9) NOT NULL REFERENCES core.products(product_id) ON UPDATE CASCADE ON DELETE RESTRICT, -- Mã sản phẩm trong dòng hàng.
    quantity INTEGER NOT NULL CHECK (quantity > 0), -- Số lượng sản phẩm, phải lớn hơn 0.
    unit_price NUMERIC(14,2) NOT NULL CHECK (unit_price >= 0), -- Đơn giá tại thời điểm đặt hàng, bằng VND.
    discount_amount NUMERIC(14,2) NOT NULL DEFAULT 0 CHECK (discount_amount >= 0 AND discount_amount <= quantity * unit_price), -- Tiền giảm giá, từ 0 đến tổng tiền trước giảm.
    source_system TEXT NOT NULL DEFAULT 'ecommerce', -- Hệ thống nguồn cung cấp dữ liệu.
    ingested_at TIMESTAMPTZ NOT NULL DEFAULT now(), -- Thời điểm dữ liệu được nạp vào nền tảng.
    created_at TIMESTAMPTZ NOT NULL DEFAULT now(), -- Thời điểm bản ghi được tạo.
    updated_at TIMESTAMPTZ NOT NULL DEFAULT now() -- Thời điểm bản ghi được cập nhật gần nhất.
);

CREATE TABLE IF NOT EXISTS core.payments (
    payment_id VARCHAR(9) PRIMARY KEY CHECK (payment_id ~ '^PAY[0-9]{6}$'), -- Mã thanh toán, ví dụ PAY000001.
    order_id VARCHAR(9) NOT NULL REFERENCES core.orders(order_id) ON UPDATE CASCADE ON DELETE RESTRICT, -- Mã đơn hàng được thanh toán.
    payment_date TIMESTAMPTZ NOT NULL, -- Thời điểm thanh toán, phải từ thời điểm đặt hàng trở đi.
    amount NUMERIC(14,2) NOT NULL CHECK (amount >= 0), -- Số tiền thanh toán bằng VND, không âm.
    payment_status VARCHAR(8) NOT NULL DEFAULT 'pending' CHECK (payment_status IN ('pending', 'success', 'failed', 'refunded')),
    payment_method VARCHAR(13) NOT NULL CHECK (payment_method IN ('cash', 'bank_transfer', 'card', 'e_wallet')), -- Phương thức thanh toán.
    source_system TEXT NOT NULL DEFAULT 'ecommerce', -- Hệ thống nguồn cung cấp dữ liệu.
    ingested_at TIMESTAMPTZ NOT NULL DEFAULT now(), -- Thời điểm dữ liệu được nạp vào nền tảng.
    created_at TIMESTAMPTZ NOT NULL DEFAULT now(), -- Thời điểm bản ghi được tạo.
    updated_at TIMESTAMPTZ NOT NULL DEFAULT now() -- Thời điểm bản ghi được cập nhật gần nhất.
);

-- Ràng buộc CHECK không thể truy vấn bảng orders để so sánh hai ngày; dùng trigger để kiểm tra ngày thanh toán.
CREATE OR REPLACE FUNCTION core.enforce_payment_date_after_order()
RETURNS TRIGGER LANGUAGE plpgsql AS $$
DECLARE
    parent_order_date TIMESTAMPTZ; -- Thời điểm đặt hàng cần dùng để đối chiếu.
BEGIN
    SELECT order_date INTO parent_order_date FROM core.orders WHERE order_id = NEW.order_id;
    IF parent_order_date IS NULL THEN
        RAISE EXCEPTION 'Không tồn tại đơn hàng có mã %', NEW.order_id USING ERRCODE = '23503';
    END IF;
    IF NEW.payment_date < parent_order_date THEN
        RAISE EXCEPTION 'Ngày thanh toán phải bằng hoặc sau ngày đặt hàng' USING ERRCODE = '23514';
    END IF;
    RETURN NEW;
END;
$$;

DROP TRIGGER IF EXISTS payments_date_after_order_trigger ON core.payments;
CREATE TRIGGER payments_date_after_order_trigger
BEFORE INSERT OR UPDATE OF order_id, payment_date ON core.payments
FOR EACH ROW EXECUTE FUNCTION core.enforce_payment_date_after_order();

CREATE OR REPLACE FUNCTION core.enforce_order_date_after_payment()
RETURNS TRIGGER LANGUAGE plpgsql AS $$
BEGIN
    IF EXISTS (SELECT 1 FROM core.payments p WHERE p.order_id = NEW.order_id AND p.payment_date < NEW.order_date) THEN
        RAISE EXCEPTION 'Ngày đặt hàng không thể sau ngày thanh toán đã tồn tại' USING ERRCODE = '23514';
    END IF;
    RETURN NEW;
END;
$$;

DROP TRIGGER IF EXISTS orders_date_before_payment_trigger ON core.orders;
CREATE TRIGGER orders_date_before_payment_trigger
BEFORE UPDATE OF order_date ON core.orders
FOR EACH ROW EXECUTE FUNCTION core.enforce_order_date_after_payment();

-- Tạo chỉ mục cho các cột thường dùng để nối bảng, lọc và nạp dữ liệu tăng dần.
CREATE INDEX IF NOT EXISTS idx_products_category_id ON core.products(category_id);
CREATE INDEX IF NOT EXISTS idx_products_updated_at ON core.products(updated_at);
CREATE INDEX IF NOT EXISTS idx_customers_updated_at ON core.customers(updated_at);
CREATE INDEX IF NOT EXISTS idx_customers_city_status ON core.customers(city, status);
CREATE INDEX IF NOT EXISTS idx_customers_segment ON core.customers(customer_segment);
CREATE INDEX IF NOT EXISTS idx_orders_customer_date ON core.orders(customer_id, order_date);
CREATE INDEX IF NOT EXISTS idx_orders_updated_at ON core.orders(updated_at);
CREATE INDEX IF NOT EXISTS idx_order_items_order_id ON core.order_items(order_id);
CREATE INDEX IF NOT EXISTS idx_order_items_product_id ON core.order_items(product_id);
CREATE INDEX IF NOT EXISTS idx_order_items_updated_at ON core.order_items(updated_at);
CREATE INDEX IF NOT EXISTS idx_payments_order_id ON core.payments(order_id);
CREATE INDEX IF NOT EXISTS idx_payments_updated_at ON core.payments(updated_at);

COMMIT;

-- Kiểm chứng 1: đếm bảng trong schema core; kết quả mong đợi là 6.
SELECT count(*) AS oltp_table_count
FROM information_schema.tables
WHERE table_schema = 'core' AND table_type = 'BASE TABLE';

-- Kiểm chứng 2: liệt kê các khóa ngoại và bảng/cột được tham chiếu.
SELECT tc.table_name, kcu.column_name, ccu.table_name AS referenced_table,
       ccu.column_name AS referenced_column
FROM information_schema.table_constraints tc
JOIN information_schema.key_column_usage kcu
  ON tc.constraint_name = kcu.constraint_name AND tc.constraint_schema = kcu.constraint_schema
JOIN information_schema.constraint_column_usage ccu
  ON ccu.constraint_name = tc.constraint_name AND ccu.constraint_schema = tc.constraint_schema
WHERE tc.constraint_type = 'FOREIGN KEY' AND tc.constraint_schema = 'core'
ORDER BY tc.table_name, kcu.column_name;

-- Kiểm chứng 3: thử thêm mã danh mục sai định dạng; CHECK phải từ chối và không lưu dữ liệu thử.
DO $$
BEGIN
    BEGIN
        INSERT INTO core.categories (category_id, category_name)
        VALUES ('BAD', '__constraint_verification__');
        RAISE EXCEPTION 'Kiểm chứng thất bại: hệ thống đã chấp nhận mã danh mục sai';
    EXCEPTION WHEN check_violation THEN
        RAISE NOTICE 'Kiểm chứng thành công: CHECK đã từ chối mã danh mục sai định dạng';
    END;
END;
$$;
