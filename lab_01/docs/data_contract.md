# Data Contract

## ID
- Customer: `CUS000001`
- Category: `CAT001`
- Product: `PRD000001`
- Order: `ORD000001`
- Order item: `ITM00000001`
- Payment: `PAY000001`

## Time
ISO 8601, timezone `+07:00` trong dữ liệu API; PostgreSQL lưu `TIMESTAMPTZ`.

## Money
Đơn vị: VND. Dùng `NUMERIC(14,2)` trong PostgreSQL.

## Enumerations
- customer status: `active`, `inactive`
- product status: `active`, `inactive`, `discontinued`
- order status: `pending`, `confirmed`, `shipped`, `completed`, `cancelled`
- payment status: `pending`, `success`, `failed`, `refunded`
- payment method: `cash`, `bank_transfer`, `card`, `e_wallet`
- channel: `web`, `mobile_app`, `social`

## Audit columns
`source_system`, `ingested_at`, `created_at`, `updated_at`.

## Core columns used by the Lab 2 seed
- `categories`: `category_id`, `category_name`, nullable `parent_category_id`, `created_at`, `updated_at`.
- `customers`: `customer_id`, `full_name`, `email`, `phone`, `city`, `customer_segment`, `status`, `source_system`, `created_at`, `updated_at`.
- `products`: `product_id`, `category_id`, `product_name`, `unit_price`, `cost_price`, `status`, `source_system`, `created_at`, `updated_at`.
- `orders`: `order_id`, `customer_id`, `order_date`, `status`, `shipping_city`, `channel`, `order_total`, `source_system`, `created_at`, `updated_at`.
- `order_items`: `order_item_id`, `order_id`, `product_id`, `quantity`, `unit_price`, `discount_amount`, `source_system`, `created_at`, `updated_at`.
- `payments`: `payment_id`, `order_id`, `payment_date`, `payment_method`, `payment_status`, `amount`, `source_system`, `created_at`, `updated_at`.

`ingested_at` is a CORE audit column and defaults to the database load time; it is not supplied by the Lab 2 CSV files. The source fields above retain their CSV names so they can be loaded directly and queried in Lab 2.
