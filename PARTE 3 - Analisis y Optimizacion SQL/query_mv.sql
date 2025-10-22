-- Query con vista materializada

CREATE MATERIALIZED VIEW IF NOT EXISTS oltp.mv_product_metrics AS
SELECT 
  p.id as product_id,
  p.title,
  p.category,
  p.price,
  p.rating_rate,
  COUNT(DISTINCT c.user_id) as unique_buyers,
  SUM(ci.quantity * p.price) as total_revenue,
  SUM(ci.quantity) as total_units_sold,
  COUNT(DISTINCT c.id) as total_transactions,
  MAX(c.updated_at) as last_purchase_date
FROM oltp.products p
LEFT JOIN oltp.cart_items ci ON ci.product_id = p.id
LEFT JOIN oltp.carts c ON c.id = ci.cart_id AND c.status = 'completed'
WHERE p.is_active = TRUE
GROUP BY p.id, p.title, p.category, p.price, p.rating_rate;

EXPLAIN ANALYZE

SELECT 
  title,
  category,
  unique_buyers,
  total_revenue as revenue,
  rating_rate as avg_rating
FROM oltp.mv_product_metrics
WHERE total_revenue > 0
ORDER BY total_revenue DESC

--Planning Time: 0.129 ms
--Execution Time: 0.057 ms