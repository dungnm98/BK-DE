-- Lab 1: normalized OLTP schema for the ecommerce data contract.
-- Safe to rerun: tables and indexes are created only when absent.
BEGIN;

CREATE SCHEMA IF NOT EXISTS core;

CREATE TABLE IF NOT EXISTS core.categories (
    category_id VARCHAR(6) PRIMARY KEY CHECK (category_id ~ '^CAT[0-9]{3}$'),
    category_name VARCHAR(150) NOT NULL UNIQUE,
    description TEXT,
    source_system TEXT NOT NULL DEFAULT 'ecommerce',
    ingested_at TIMESTAMPTZ NOT NULL DEFAULT now(),
    created_at TIMESTAMPTZ NOT NULL DEFAULT now(),
    updated_at TIMESTAMPTZ NOT NULL DEFAULT now()
);

CREATE TABLE IF NOT EXISTS core.customers (
    customer_id VARCHAR(9) PRIMARY KEY CHECK (customer_id ~ '^CUS[0-9]{6}$'),
    first_name VARCHAR(100) NOT NULL,
    last_name VARCHAR(100) NOT NULL,
    email VARCHAR(254) NOT NULL UNIQUE CHECK (email ~* '^[A-Z0-9.!#$%&''*+/=?^_`{|}~-]+@[A-Z0-9.-]+\.[A-Z]{2,}$'),
    phone VARCHAR(30),
    status VARCHAR(8) NOT NULL DEFAULT 'active' CHECK (status IN ('active', 'inactive')),
    source_system TEXT NOT NULL DEFAULT 'ecommerce',
    ingested_at TIMESTAMPTZ NOT NULL DEFAULT now(),
    created_at TIMESTAMPTZ NOT NULL DEFAULT now(),
    updated_at TIMESTAMPTZ NOT NULL DEFAULT now()
);

CREATE TABLE IF NOT EXISTS core.products (
    product_id VARCHAR(9) PRIMARY KEY CHECK (product_id ~ '^PRD[0-9]{6}$'),
    category_id VARCHAR(6) NOT NULL REFERENCES core.categories(category_id) ON UPDATE CASCADE ON DELETE RESTRICT,
    product_name VARCHAR(200) NOT NULL,
    description TEXT,
    sale_price NUMERIC(14,2) NOT NULL CHECK (sale_price >= 0),
    cost_price NUMERIC(14,2) NOT NULL CHECK (cost_price >= 0),
    status VARCHAR(12) NOT NULL DEFAULT 'active' CHECK (status IN ('active', 'inactive', 'discontinued')),
    source_system TEXT NOT NULL DEFAULT 'ecommerce',
    ingested_at TIMESTAMPTZ NOT NULL DEFAULT now(),
    created_at TIMESTAMPTZ NOT NULL DEFAULT now(),
    updated_at TIMESTAMPTZ NOT NULL DEFAULT now()
);

CREATE TABLE IF NOT EXISTS core.orders (
    order_id VARCHAR(9) PRIMARY KEY CHECK (order_id ~ '^ORD[0-9]{6}$'),
    customer_id VARCHAR(9) NOT NULL REFERENCES core.customers(customer_id) ON UPDATE CASCADE ON DELETE RESTRICT,
    order_date TIMESTAMPTZ NOT NULL,
    status VARCHAR(10) NOT NULL DEFAULT 'pending' CHECK (status IN ('pending', 'confirmed', 'shipped', 'completed', 'cancelled')),
    channel VARCHAR(10) NOT NULL CHECK (channel IN ('web', 'mobile_app', 'social')),
    source_system TEXT NOT NULL DEFAULT 'ecommerce',
    ingested_at TIMESTAMPTZ NOT NULL DEFAULT now(),
    created_at TIMESTAMPTZ NOT NULL DEFAULT now(),
    updated_at TIMESTAMPTZ NOT NULL DEFAULT now()
);

CREATE TABLE IF NOT EXISTS core.order_items (
    order_item_id VARCHAR(11) PRIMARY KEY CHECK (order_item_id ~ '^ITM[0-9]{8}$'),
    order_id VARCHAR(9) NOT NULL REFERENCES core.orders(order_id) ON UPDATE CASCADE ON DELETE CASCADE,
    product_id VARCHAR(9) NOT NULL REFERENCES core.products(product_id) ON UPDATE CASCADE ON DELETE RESTRICT,
    quantity INTEGER NOT NULL CHECK (quantity > 0),
    unit_price NUMERIC(14,2) NOT NULL CHECK (unit_price >= 0),
    discount_amount NUMERIC(14,2) NOT NULL DEFAULT 0 CHECK (discount_amount >= 0 AND discount_amount <= quantity * unit_price),
    source_system TEXT NOT NULL DEFAULT 'ecommerce',
    ingested_at TIMESTAMPTZ NOT NULL DEFAULT now(),
    created_at TIMESTAMPTZ NOT NULL DEFAULT now(),
    updated_at TIMESTAMPTZ NOT NULL DEFAULT now()
);

CREATE TABLE IF NOT EXISTS core.payments (
    payment_id VARCHAR(9) PRIMARY KEY CHECK (payment_id ~ '^PAY[0-9]{6}$'),
    order_id VARCHAR(9) NOT NULL REFERENCES core.orders(order_id) ON UPDATE CASCADE ON DELETE RESTRICT,
    payment_date TIMESTAMPTZ NOT NULL,
    amount NUMERIC(14,2) NOT NULL CHECK (amount >= 0),
    status VARCHAR(8) NOT NULL DEFAULT 'pending' CHECK (status IN ('pending', 'success', 'failed', 'refunded')),
    payment_method VARCHAR(13) NOT NULL CHECK (payment_method IN ('cash', 'bank_transfer', 'card', 'e_wallet')),
    source_system TEXT NOT NULL DEFAULT 'ecommerce',
    ingested_at TIMESTAMPTZ NOT NULL DEFAULT now(),
    created_at TIMESTAMPTZ NOT NULL DEFAULT now(),
    updated_at TIMESTAMPTZ NOT NULL DEFAULT now()
);

-- PostgreSQL CHECK constraints cannot contain subqueries. Enforce payment chronology
-- with a trigger so it remains valid for both insert and updates to either date.
CREATE OR REPLACE FUNCTION core.enforce_payment_date_after_order()
RETURNS TRIGGER LANGUAGE plpgsql AS $$
DECLARE
    parent_order_date TIMESTAMPTZ;
BEGIN
    SELECT order_date INTO parent_order_date FROM core.orders WHERE order_id = NEW.order_id;
    IF parent_order_date IS NULL THEN
        RAISE EXCEPTION 'order % does not exist', NEW.order_id USING ERRCODE = '23503';
    END IF;
    IF NEW.payment_date < parent_order_date THEN
        RAISE EXCEPTION 'payment_date must be on or after order_date' USING ERRCODE = '23514';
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
        RAISE EXCEPTION 'order_date cannot be later than an existing payment_date' USING ERRCODE = '23514';
    END IF;
    RETURN NEW;
END;
$$;

DROP TRIGGER IF EXISTS orders_date_before_payment_trigger ON core.orders;
CREATE TRIGGER orders_date_before_payment_trigger
BEFORE UPDATE OF order_date ON core.orders
FOR EACH ROW EXECUTE FUNCTION core.enforce_order_date_after_payment();

CREATE INDEX IF NOT EXISTS idx_products_category_id ON core.products(category_id);
CREATE INDEX IF NOT EXISTS idx_products_updated_at ON core.products(updated_at);
CREATE INDEX IF NOT EXISTS idx_customers_updated_at ON core.customers(updated_at);
CREATE INDEX IF NOT EXISTS idx_orders_customer_date ON core.orders(customer_id, order_date);
CREATE INDEX IF NOT EXISTS idx_orders_updated_at ON core.orders(updated_at);
CREATE INDEX IF NOT EXISTS idx_order_items_order_id ON core.order_items(order_id);
CREATE INDEX IF NOT EXISTS idx_order_items_product_id ON core.order_items(product_id);
CREATE INDEX IF NOT EXISTS idx_order_items_updated_at ON core.order_items(updated_at);
CREATE INDEX IF NOT EXISTS idx_payments_order_id ON core.payments(order_id);
CREATE INDEX IF NOT EXISTS idx_payments_updated_at ON core.payments(updated_at);

COMMIT;

-- Verification 1: expect exactly 6 OLTP tables.
SELECT count(*) AS oltp_table_count
FROM information_schema.tables
WHERE table_schema = 'core' AND table_type = 'BASE TABLE';

-- Verification 2: inspect all declared foreign-key relationships.
SELECT tc.table_name, kcu.column_name, ccu.table_name AS referenced_table,
       ccu.column_name AS referenced_column
FROM information_schema.table_constraints tc
JOIN information_schema.key_column_usage kcu
  ON tc.constraint_name = kcu.constraint_name AND tc.constraint_schema = kcu.constraint_schema
JOIN information_schema.constraint_column_usage ccu
  ON ccu.constraint_name = tc.constraint_name AND ccu.constraint_schema = tc.constraint_schema
WHERE tc.constraint_type = 'FOREIGN KEY' AND tc.constraint_schema = 'core'
ORDER BY tc.table_name, kcu.column_name;

-- Verification 3: demonstrates that a malformed category ID is rejected by its CHECK.
-- Expected result: NOTICE that the bad row was rejected; no seed data is retained.
DO $$
BEGIN
    BEGIN
        INSERT INTO core.categories (category_id, category_name)
        VALUES ('BAD', '__constraint_verification__');
        RAISE EXCEPTION 'verification failed: malformed category ID was accepted';
    EXCEPTION WHEN check_violation THEN
        RAISE NOTICE 'verification passed: malformed category ID rejected by CHECK';
    END;
END;
$$;
