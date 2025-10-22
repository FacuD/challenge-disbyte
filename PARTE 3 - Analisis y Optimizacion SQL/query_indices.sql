-- Query optimizada con indices

CREATE INDEX IF NOT EXISTS idx_cart_items_product_id 
ON oltp.cart_items(product_id);

CREATE INDEX IF NOT EXISTS idx_cart_items_cart_id 
ON oltp.cart_items(cart_id);

-- Índice compuesto para el query específico
CREATE INDEX IF NOT EXISTS idx_cart_items_product_cart 
ON oltp.cart_items(product_id, cart_id);

-- Índice para filtros comunes en productos
CREATE INDEX IF NOT EXISTS idx_products_active_category 
ON oltp.products(is_active, category) 
WHERE is_active = TRUE;

EXPLAIN ANALYZE

SELECT 
  p.title,
  p.category,
  COUNT(DISTINCT c.user_id) as unique_buyers,
  SUM(ci.quantity * p.price) as revenue,
  p.rating_rate as avg_rating  -- No calcular AVG de valor constante
FROM oltp.products p
INNER JOIN oltp.cart_items ci ON ci.product_id = p.id
INNER JOIN oltp.carts c ON c.id = ci.cart_id
WHERE 
  p.is_active = TRUE 
  AND c.status = 'completed'  -- Solo carritos completados
GROUP BY p.id, p.title, p.category, p.rating_rate  -- Agrupar por ID primero
HAVING SUM(ci.quantity * p.price) > 0  -- Filtrar productos sin ventas
ORDER BY revenue DESC

-- Planning Time: 0.312 ms
-- Execution Time: 0.216 ms


