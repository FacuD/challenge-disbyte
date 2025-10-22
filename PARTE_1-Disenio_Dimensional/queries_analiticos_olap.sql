-- ============================================================================
-- Queries Analíticos - Esquema OLAP
-- ============================================================================
-- Descripción: Queries para análisis de negocio sobre el Data Warehouse
-- Esquema: olap
-- ============================================================================

-- ============================================================================
-- 1. VENTAS Y REVENUE POR PRODUCTO/CATEGORÍA/TIEMPO
-- ============================================================================

-- 1.1 Revenue por Producto (Top 10)
-- ============================================================================
SELECT 
  p.product_id,
  p.title,
  p.category,
  COUNT(DISTINCT fs.cart_id) as total_transactions,
  SUM(fs.quantity) as total_units_sold,
  SUM(fs.total_amount) as total_revenue,
  ROUND(AVG(fs.total_amount), 2) as avg_transaction_value,
  ROUND(SUM(fs.total_amount) / SUM(fs.quantity), 2) as avg_price_per_unit
FROM olap.fact_sales fs
JOIN olap.dim_product p ON fs.product_id = p.product_id
GROUP BY p.product_id, p.title, p.category
ORDER BY total_revenue DESC
LIMIT 10;

-- 1.2 Revenue por Categoría
-- ============================================================================
SELECT 
  p.category,
  COUNT(DISTINCT p.product_id) as total_products,
  COUNT(DISTINCT fs.user_id) as unique_customers,
  COUNT(DISTINCT fs.cart_id) as total_transactions,
  SUM(fs.quantity) as total_units_sold,
  SUM(fs.total_amount) as total_revenue,
  ROUND(AVG(fs.total_amount), 2) as avg_transaction_value,
  ROUND(SUM(fs.total_amount) / COUNT(DISTINCT fs.cart_id), 2) as revenue_per_transaction
FROM olap.fact_sales fs
JOIN olap.dim_product p ON fs.product_id = p.product_id
GROUP BY p.category
ORDER BY total_revenue DESC;

-- 1.3 Revenue por Año y Mes
-- ============================================================================
SELECT 
  d.year,
  d.month,
  d.month_name,
  COUNT(DISTINCT fs.cart_id) as total_transactions,
  COUNT(DISTINCT fs.user_id) as unique_customers,
  SUM(fs.quantity) as total_units_sold,
  SUM(fs.total_amount) as total_revenue,
  ROUND(AVG(fs.total_amount), 2) as avg_transaction_value
FROM olap.fact_sales fs
JOIN olap.dim_date d ON fs.date_id = d.date_id
GROUP BY d.year, d.month, d.month_name
ORDER BY d.year, d.month;

-- ============================================================================
-- 2. COMPORTAMIENTO DE USUARIOS (FRECUENCIA DE COMPRA)
-- ============================================================================

-- 2.1 Métricas Generales de Usuarios
-- ============================================================================
SELECT 
  u.user_id,
  u.username,
  u.email,
  u.full_name,
  COUNT(DISTINCT fs.cart_id) as total_purchases,
  COUNT(DISTINCT fs.product_id) as unique_products_purchased,
  SUM(fs.quantity) as total_items_purchased,
  SUM(fs.total_amount) as lifetime_value,
  ROUND(AVG(fs.total_amount), 2) as avg_purchase_value,
  MIN(fs.purchase_date) as first_purchase_date,
  MAX(fs.purchase_date) as last_purchase_date,
  EXTRACT(DAY FROM (MAX(fs.purchase_date) - MIN(fs.purchase_date))) as customer_lifetime_days
FROM olap.fact_sales fs
JOIN olap.dim_user u ON fs.user_id = u.user_id
GROUP BY u.user_id, u.username, u.email, u.full_name
ORDER BY lifetime_value DESC;

-- 2.2 Top 10 Clientes por Valor (VIP Customers)
-- ============================================================================
SELECT 
  u.user_id,
  u.username,
  u.full_name,
  COUNT(DISTINCT fs.cart_id) as total_purchases,
  SUM(fs.total_amount) as lifetime_value,
  ROUND(AVG(fs.total_amount), 2) as avg_purchase_value,
  MAX(fs.purchase_date) as last_purchase_date,
  EXTRACT(DAY FROM (CURRENT_DATE - MAX(fs.purchase_date)::date)) as days_since_last_purchase
FROM olap.fact_sales fs
JOIN olap.dim_user u ON fs.user_id = u.user_id
GROUP BY u.user_id, u.username, u.full_name
ORDER BY lifetime_value DESC
LIMIT 10;

-- ============================================================================
-- 3. PERFORMANCE DE PRODUCTOS (RATINGS, POPULARIDAD)
-- ============================================================================

-- 3.1 Productos Más Populares (Por Cantidad Vendida)
-- ============================================================================
SELECT 
  p.product_id,
  p.title,
  p.category,
  p.avg_rating,
  p.rating_count,
  COUNT(DISTINCT fs.user_id) as unique_buyers,
  COUNT(DISTINCT fs.cart_id) as times_purchased,
  SUM(fs.quantity) as total_units_sold,
  SUM(fs.total_amount) as total_revenue,
  ROUND(AVG(fs.unit_price), 2) as avg_selling_price
FROM olap.fact_sales fs
JOIN olap.dim_product p ON fs.product_id = p.product_id
GROUP BY p.product_id, p.title, p.category, p.avg_rating, p.rating_count
ORDER BY total_units_sold DESC
LIMIT 20;

-- 3.2 Productos Mejor Valorados (Top Rated)
-- ============================================================================
SELECT 
  p.product_id,
  p.title,
  p.category,
  p.avg_rating,
  p.rating_count,
  SUM(fs.quantity) as total_units_sold,
  SUM(fs.total_amount) as total_revenue,
  COUNT(DISTINCT fs.user_id) as unique_buyers
FROM olap.fact_sales fs
JOIN olap.dim_product p ON fs.product_id = p.product_id
WHERE p.rating_count >= 10  -- Mínimo de reviews para ser considerado
GROUP BY p.product_id, p.title, p.category, p.avg_rating, p.rating_count
ORDER BY p.avg_rating DESC, p.rating_count DESC
LIMIT 20;

-- 3.3 Relación entre Rating y Ventas
-- ============================================================================
SELECT 
  CASE 
    WHEN p.avg_rating >= 4.5 THEN '5. Excellent (4.5-5.0)'
    WHEN p.avg_rating >= 4.0 THEN '4. Very Good (4.0-4.4)'
    WHEN p.avg_rating >= 3.5 THEN '3. Good (3.5-3.9)'
    WHEN p.avg_rating >= 3.0 THEN '2. Average (3.0-3.4)'
    ELSE '1. Below Average (<3.0)'
  END as rating_category,
  COUNT(DISTINCT p.product_id) as product_count,
  ROUND(AVG(p.avg_rating), 2) as avg_rating,
  SUM(fs.quantity) as total_units_sold,
  SUM(fs.total_amount) as total_revenue,
  ROUND(AVG(fs.total_amount), 2) as avg_transaction_value
FROM olap.fact_sales fs
JOIN olap.dim_product p ON fs.product_id = p.product_id
GROUP BY rating_category
ORDER BY rating_category DESC;

-- 3.4 Productos Trending (Más Vendidos en Últimos 30 Días)
-- ============================================================================
WITH recent_sales AS (
  SELECT 
    p.product_id,
    p.title,
    p.category,
    SUM(fs.quantity) as recent_units_sold,
    SUM(fs.total_amount) as recent_revenue
  FROM olap.fact_sales fs
  JOIN olap.dim_product p ON fs.product_id = p.product_id
  WHERE fs.purchase_date >= CURRENT_DATE - INTERVAL '30 days'
  GROUP BY p.product_id, p.title, p.category
),
total_sales AS (
  SELECT 
    p.product_id,
    SUM(fs.quantity) as total_units_sold
  FROM olap.fact_sales fs
  JOIN olap.dim_product p ON fs.product_id = p.product_id
  GROUP BY p.product_id
)
SELECT 
  rs.product_id,
  rs.title,
  rs.category,
  rs.recent_units_sold,
  rs.recent_revenue,
  ts.total_units_sold,
  ROUND((rs.recent_units_sold::numeric / NULLIF(ts.total_units_sold, 0) * 100), 2) as percentage_of_total_sales
FROM recent_sales rs
JOIN total_sales ts ON rs.product_id = ts.product_id
ORDER BY rs.recent_units_sold DESC
LIMIT 20;

-- ============================================================================
-- 4. ANÁLISIS GEOGRÁFICO DE VENTAS
-- ============================================================================

-- 4.1 Ventas por Ciudad
-- ============================================================================
SELECT 
  g.city,
  g.country,
  COUNT(DISTINCT fs.user_id) as unique_customers,
  COUNT(DISTINCT fs.cart_id) as total_transactions,
  SUM(fs.quantity) as total_units_sold,
  SUM(fs.total_amount) as total_revenue,
  ROUND(AVG(fs.total_amount), 2) as avg_transaction_value
FROM olap.fact_sales fs
LEFT JOIN olap.dim_geolocation g ON fs.geo_id = g.geo_id
WHERE g.city IS NOT NULL
GROUP BY g.city, g.country
ORDER BY total_revenue DESC;

-- 4.2 Ventas por País
-- ============================================================================
SELECT 
  g.country,
  COUNT(DISTINCT g.city) as cities_count,
  COUNT(DISTINCT fs.user_id) as unique_customers,
  COUNT(DISTINCT fs.cart_id) as total_transactions,
  SUM(fs.quantity) as total_units_sold,
  SUM(fs.total_amount) as total_revenue,
  ROUND(AVG(fs.total_amount), 2) as avg_transaction_value
FROM olap.fact_sales fs
LEFT JOIN olap.dim_geolocation g ON fs.geo_id = g.geo_id
WHERE g.country IS NOT NULL
GROUP BY g.country
ORDER BY total_revenue DESC;

-- 4.3 Top 10 Ciudades por Revenue
-- ============================================================================
SELECT 
  g.city,
  g.country,
  g.latitude,
  g.longitude,
  COUNT(DISTINCT fs.user_id) as unique_customers,
  SUM(fs.total_amount) as total_revenue,
  ROUND(AVG(fs.total_amount), 2) as avg_transaction_value,
  SUM(fs.quantity) as total_units_sold
FROM olap.fact_sales fs
JOIN olap.dim_geolocation g ON fs.geo_id = g.geo_id
WHERE g.city IS NOT NULL
GROUP BY g.city, g.country, g.latitude, g.longitude
ORDER BY total_revenue DESC
LIMIT 10;
