#!/usr/bin/env bash
set -euo pipefail
ROOT="$(cd "$(dirname "$0")/.." && pwd)"
cd "$ROOT"
[ -f .env ] || cp .env.example .env
source .env

COMPOSE_FILE="$ROOT/../lab_01/docker-compose.yml"
DDL_FILE="$ROOT/../lab_01/sql/student/01_create_oltp.sql"
[ -f "$COMPOSE_FILE" ] || { echo "Missing Lab 1 compose file: $COMPOSE_FILE" >&2; exit 1; }
[ -f "$DDL_FILE" ] || { echo "Missing Lab 1 schema SQL: $DDL_FILE" >&2; exit 1; }

echo "[1/4] Starting the Lab 1 PostgreSQL service..."
docker compose --env-file "$ROOT/.env" -f "$COMPOSE_FILE" up -d postgres
until docker exec ecommerce-postgres pg_isready -U "$POSTGRES_USER" -d "$POSTGRES_DB" >/dev/null 2>&1; do sleep 1; done

echo "[2/4] Resetting CORE/MART (existing data in these schemas will be deleted)..."
docker exec -i ecommerce-postgres psql -U "$POSTGRES_USER" -d "$POSTGRES_DB" -v ON_ERROR_STOP=1 <<'SQL'
DROP SCHEMA IF EXISTS mart CASCADE;
DROP SCHEMA IF EXISTS core CASCADE;
SQL

echo "[3/4] Creating OLTP from the updated Lab 1 student SQL..."
docker exec -i ecommerce-postgres psql -U "$POSTGRES_USER" -d "$POSTGRES_DB" -v ON_ERROR_STOP=1 < "$DDL_FILE"

echo "[4/4] Loading seed data..."
for f in categories customers products orders order_items payments; do
  docker cp "data/seed/${f}.csv" "ecommerce-postgres:/tmp/${f}.csv"
done

docker exec -i ecommerce-postgres psql -U "$POSTGRES_USER" -d "$POSTGRES_DB" -v ON_ERROR_STOP=1 <<'SQL'
\copy core.categories(category_id,category_name,parent_category_id,created_at,updated_at) FROM '/tmp/categories.csv' CSV HEADER NULL '';
\copy core.customers(customer_id,full_name,email,phone,city,customer_segment,status,source_system,created_at,updated_at) FROM '/tmp/customers.csv' CSV HEADER;
\copy core.products(product_id,category_id,product_name,unit_price,cost_price,status,source_system,created_at,updated_at) FROM '/tmp/products.csv' CSV HEADER;
\copy core.orders(order_id,customer_id,order_date,status,shipping_city,channel,order_total,source_system,created_at,updated_at) FROM '/tmp/orders.csv' CSV HEADER;
\copy core.order_items(order_item_id,order_id,product_id,quantity,unit_price,discount_amount,source_system,created_at,updated_at) FROM '/tmp/order_items.csv' CSV HEADER;
\copy core.payments(payment_id,order_id,payment_date,payment_method,payment_status,amount,source_system,created_at,updated_at) FROM '/tmp/payments.csv' CSV HEADER;
SQL

echo "[counts] Rows now loaded in CORE:"
docker exec -i ecommerce-postgres psql -U "$POSTGRES_USER" -d "$POSTGRES_DB" -P pager=off <<'SQL'
SELECT 'categories' AS table_name, count(*) AS row_count FROM core.categories
UNION ALL SELECT 'customers', count(*) FROM core.customers
UNION ALL SELECT 'products', count(*) FROM core.products
UNION ALL SELECT 'orders', count(*) FROM core.orders
UNION ALL SELECT 'order_items', count(*) FROM core.order_items
UNION ALL SELECT 'payments', count(*) FROM core.payments
ORDER BY table_name;
SQL

echo "STUDENT CORE READY. Save the COPY row counts and table counts as Lab 2 evidence."
