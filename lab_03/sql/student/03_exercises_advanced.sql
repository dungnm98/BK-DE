-- Buổi 3

-- 1: Refactor business report bằng CTE nhiều bước.
WITH completed_orders AS (
    SELECT order_id, order_date, order_total
    FROM core.orders
    WHERE status = 'completed'
), monthly_revenue AS (
    SELECT DATE_TRUNC('month', order_date)::date AS order_month,
           COUNT(*) AS order_count,
           SUM(order_total) AS revenue
    FROM completed_orders
    GROUP BY DATE_TRUNC('month', order_date)
), monthly_report AS (
    SELECT order_month, order_count, revenue,
           revenue / NULLIF(order_count, 0) AS average_order_value
    FROM monthly_revenue
)
SELECT order_month, order_count, revenue, average_order_value
FROM monthly_report
ORDER BY order_month;

-- 2: Running revenue theo ngày.
WITH daily_revenue AS (
    SELECT order_date::date AS order_day,
           SUM(order_total) AS revenue
    FROM core.orders
    WHERE status = 'completed'
    GROUP BY order_date::date
)
SELECT order_day, revenue,
       SUM(revenue) OVER (ORDER BY order_day) AS running_revenue
FROM daily_revenue
ORDER BY order_day;

-- 3: DENSE_RANK product trong từng category.
WITH product_revenue AS (
    SELECT c.category_id, c.category_name,
           p.product_id, p.product_name,
           SUM(oi.quantity * oi.unit_price - oi.discount_amount) AS revenue
    FROM core.order_items AS oi
    JOIN core.orders AS o ON o.order_id = oi.order_id
    JOIN core.products AS p ON p.product_id = oi.product_id
    JOIN core.categories AS c ON c.category_id = p.category_id
    WHERE o.status = 'completed'
    GROUP BY c.category_id, c.category_name, p.product_id, p.product_name
), ranked_products AS (
    SELECT *,
           DENSE_RANK() OVER (
               PARTITION BY category_id
               ORDER BY revenue DESC
           ) AS category_rank
    FROM product_revenue
)
SELECT category_id, category_name, product_id, product_name, revenue, category_rank
FROM ranked_products
ORDER BY category_id, category_rank, product_id;

-- 4: first_purchase, recency, frequency, monetary.
WITH customer_metrics AS (
    SELECT customer_id,
           MIN(order_date)::date AS first_purchase,
           MAX(order_date)::date AS last_purchase,
           COUNT(DISTINCT order_id) AS frequency,
           SUM(order_total) AS monetary
    FROM core.orders
    WHERE status = 'completed'
    GROUP BY customer_id
)
SELECT customer_id, first_purchase,
       CURRENT_DATE - last_purchase AS recency_days,
       frequency, monetary
FROM customer_metrics
ORDER BY monetary DESC, customer_id;

-- 5: cohort_month × activity_month.
WITH customer_cohorts AS (
    SELECT customer_id,
           DATE_TRUNC('month', MIN(order_date))::date AS cohort_month
    FROM core.orders
    WHERE status = 'completed'
    GROUP BY customer_id
), customer_activity AS (
    SELECT DISTINCT customer_id,
           DATE_TRUNC('month', order_date)::date AS activity_month
    FROM core.orders
    WHERE status = 'completed'
), cohort_activity AS (
    SELECT cc.cohort_month, ca.activity_month,
           COUNT(DISTINCT ca.customer_id) AS active_customers
    FROM customer_cohorts AS cc
    JOIN customer_activity AS ca ON ca.customer_id = cc.customer_id
    GROUP BY cc.cohort_month, ca.activity_month
), cohort_sizes AS (
    SELECT cohort_month, COUNT(*) AS cohort_size
    FROM customer_cohorts
    GROUP BY cohort_month
)
SELECT ca.cohort_month, ca.activity_month,
       ca.active_customers, cs.cohort_size,
       ROUND(100.0 * ca.active_customers / NULLIF(cs.cohort_size, 0), 2) AS retention_rate_pct
FROM cohort_activity AS ca
JOIN cohort_sizes AS cs ON cs.cohort_month = ca.cohort_month
ORDER BY ca.cohort_month, ca.activity_month;
