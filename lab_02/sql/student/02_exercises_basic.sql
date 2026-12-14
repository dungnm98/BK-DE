-- Buổi 2: 10 business questions
-- 1: Tổng số khách hàng active theo city
SELECT city, COUNT(*) AS active_customer_count
FROM core.customers
WHERE status = 'active'
GROUP BY city
ORDER BY city;

-- 2: Top 10 sản phẩm có unit_price cao nhất
SELECT product_id, product_name, unit_price
FROM core.products
ORDER BY unit_price DESC
LIMIT 10;

-- 3: Số đơn theo ngày và status
SELECT order_date::date AS order_day, status, COUNT(*) AS order_count
FROM core.orders
GROUP BY order_date::date, status
ORDER BY order_day, status;

-- 4: Revenue/AOV của completed orders theo tháng
SELECT DATE_TRUNC('month', order_date)::date AS order_month,
       SUM(order_total) AS revenue,
       AVG(order_total) AS average_order_value
FROM core.orders
WHERE status = 'completed'
GROUP BY DATE_TRUNC('month', order_date)
ORDER BY order_month;

-- 5: Revenue theo category
SELECT c.category_id, c.category_name,
       SUM(oi.quantity * oi.unit_price - oi.discount_amount) AS revenue
FROM core.order_items AS oi
JOIN core.orders AS o ON o.order_id = oi.order_id
JOIN core.products AS p ON p.product_id = oi.product_id
JOIN core.categories AS c ON c.category_id = p.category_id
WHERE o.status = 'completed'
GROUP BY c.category_id, c.category_name
ORDER BY revenue DESC;

-- 6: Top 10 customers theo revenue
SELECT c.customer_id, c.full_name, SUM(o.order_total) AS revenue
FROM core.orders AS o
JOIN core.customers AS c ON c.customer_id = o.customer_id
WHERE o.status = 'completed'
GROUP BY c.customer_id, c.full_name
ORDER BY revenue DESC
LIMIT 10;

-- 7: Top 10 products theo quantity
SELECT p.product_id, p.product_name, SUM(oi.quantity) AS total_quantity
FROM core.order_items AS oi
JOIN core.orders AS o ON o.order_id = oi.order_id
JOIN core.products AS p ON p.product_id = oi.product_id
WHERE o.status = 'completed'
GROUP BY p.product_id, p.product_name
ORDER BY total_quantity DESC
LIMIT 10;

-- 8: Payment success rate
SELECT COUNT(*) FILTER (WHERE payment_status = 'success') AS successful_payments,
       COUNT(*) AS total_payments,
       ROUND(100.0 * COUNT(*) FILTER (WHERE payment_status = 'success') / NULLIF(COUNT(*), 0), 2) AS success_rate_pct
FROM core.payments;

-- 9: Revenue theo channel
SELECT channel, SUM(order_total) AS revenue
FROM core.orders
WHERE status = 'completed'
GROUP BY channel
ORDER BY revenue DESC;

-- 10: Đối soát SUM(order_total) với tổng item net amount
SELECT SUM(o.order_total) AS order_total_sum,
       SUM(oi.quantity * oi.unit_price - oi.discount_amount) AS item_net_amount_sum,
       SUM(o.order_total) - SUM(oi.quantity * oi.unit_price - oi.discount_amount) AS difference
FROM core.orders AS o
JOIN core.order_items AS oi ON oi.order_id = o.order_id
WHERE o.status = 'completed';
