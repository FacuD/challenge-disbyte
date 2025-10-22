-- ============================================================================
-- SCHEMA 1: OLTP (Online Transaction Processing)
-- E-commerce Transaction Database
-- ============================================================================

-- Create OLTP schema
CREATE SCHEMA IF NOT EXISTS oltp;

-- ============================================================================
-- OLTP Tables
-- ============================================================================

-- Table: oltp.users
CREATE TABLE oltp.users (
  id SERIAL PRIMARY KEY,
  username VARCHAR(100) UNIQUE NOT NULL,
  email VARCHAR(100) UNIQUE NOT NULL,
  password VARCHAR(255) NOT NULL,
  first_name VARCHAR(100),
  last_name VARCHAR(100),
  phone VARCHAR(20),
  is_active BOOLEAN DEFAULT TRUE,
  created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
  updated_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP
);

-- Table: oltp.user_addresses
CREATE TABLE oltp.user_addresses (
  id SERIAL PRIMARY KEY,
  user_id INTEGER NOT NULL REFERENCES oltp.users(id) ON DELETE CASCADE,
  street_number INTEGER,
  street_name VARCHAR(200),
  city VARCHAR(100),
  zip_code VARCHAR(20),
  country VARCHAR(100),
  latitude DECIMAL(10,8),
  longitude DECIMAL(11,8),
  is_primary BOOLEAN DEFAULT FALSE,
  created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
  updated_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP
);

-- Table: oltp.products
CREATE TABLE oltp.products (
  id SERIAL PRIMARY KEY,
  title VARCHAR(500) NOT NULL,
  description TEXT,
  category VARCHAR(100) NOT NULL,
  price DECIMAL(10,2) NOT NULL CHECK (price > 0),
  image_url VARCHAR(500),
  rating_rate DECIMAL(3,2),
  rating_count INTEGER DEFAULT 0,
  is_active BOOLEAN DEFAULT TRUE,
  created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
  updated_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP
);

-- Table: oltp.carts
CREATE TABLE oltp.carts (
  id SERIAL PRIMARY KEY,
  user_id INTEGER NOT NULL REFERENCES oltp.users(id) ON DELETE CASCADE,
  status VARCHAR(50) DEFAULT 'active',
  created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
  updated_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP
);

-- Table: oltp.cart_items
CREATE TABLE oltp.cart_items (
  id SERIAL PRIMARY KEY,
  cart_id INTEGER NOT NULL REFERENCES oltp.carts(id) ON DELETE CASCADE,
  product_id INTEGER NOT NULL REFERENCES oltp.products(id) ON DELETE RESTRICT,
  quantity INTEGER NOT NULL CHECK (quantity > 0),
  added_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP
);

-- ============================================================================
-- OLTP Indexes
-- ============================================================================

CREATE INDEX idx_users_email ON oltp.users(email);
CREATE INDEX idx_users_username ON oltp.users(username);
CREATE INDEX idx_user_addresses_user_id ON oltp.user_addresses(user_id);
CREATE INDEX idx_user_addresses_city ON oltp.user_addresses(city);
CREATE INDEX idx_products_category ON oltp.products(category);
CREATE INDEX idx_products_is_active ON oltp.products(is_active);
CREATE INDEX idx_carts_user_id ON oltp.carts(user_id);
CREATE INDEX idx_carts_status ON oltp.carts(status);
CREATE INDEX idx_cart_items_cart_id ON oltp.cart_items(cart_id);
CREATE INDEX idx_cart_items_product_id ON oltp.cart_items(product_id);
CREATE INDEX idx_cart_items_cart_product ON oltp.cart_items(cart_id, product_id);

-- ============================================================================
-- OLTP Constraints
-- ============================================================================

ALTER TABLE oltp.users ADD CONSTRAINT chk_email_format CHECK (email LIKE '%@%.%');
ALTER TABLE oltp.user_addresses ADD CONSTRAINT chk_coordinates 
  CHECK ((latitude IS NULL AND longitude IS NULL) OR (latitude IS NOT NULL AND longitude IS NOT NULL));
ALTER TABLE oltp.products ADD CONSTRAINT chk_rating_range CHECK (rating_rate >= 0 AND rating_rate <= 5);
ALTER TABLE oltp.carts ADD CONSTRAINT chk_cart_status CHECK (status IN ('active', 'completed', 'abandoned', 'pending'));


-- ============================================================================
-- SCHEMA 2: OLAP (Online Analytical Processing)
-- Data Warehouse - Analytical Database
-- ============================================================================

-- Create OLAP schema
CREATE SCHEMA IF NOT EXISTS olap;

-- ============================================================================
-- OLAP Dimension Tables
-- ============================================================================

-- Table: olap.dim_date
CREATE TABLE olap.dim_date (
  date_id INTEGER PRIMARY KEY,
  date DATE NOT NULL UNIQUE,
  year INTEGER NOT NULL,
  month INTEGER NOT NULL CHECK (month >= 1 AND month <= 12),
  month_name VARCHAR(20) NOT NULL,
  quarter INTEGER NOT NULL CHECK (quarter >= 1 AND quarter <= 4),
  week_iso INTEGER NOT NULL CHECK (week_iso >= 1 AND week_iso <= 53),
  day_of_week INTEGER NOT NULL CHECK (day_of_week >= 1 AND day_of_week <= 7),
  day_of_week_name VARCHAR(20) NOT NULL,
  day_of_month INTEGER NOT NULL CHECK (day_of_month >= 1 AND day_of_month <= 31),
  is_weekend BOOLEAN NOT NULL,
  is_holiday BOOLEAN DEFAULT FALSE,
  holiday_name VARCHAR(100),
  load_date TIMESTAMP DEFAULT CURRENT_TIMESTAMP
);

-- Table: olap.dim_product
CREATE TABLE olap.dim_product (
  product_id INTEGER PRIMARY KEY,
  title VARCHAR(500) NOT NULL,
  description TEXT,
  category VARCHAR(100) NOT NULL,
  price_usd DECIMAL(10,2) NOT NULL CHECK (price_usd > 0),
  image_url VARCHAR(500),
  avg_rating DECIMAL(3,2) CHECK (avg_rating >= 0 AND avg_rating <= 5),
  rating_count INTEGER DEFAULT 0,
  is_active BOOLEAN DEFAULT TRUE,
  first_sale_date DATE,
  load_date TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
  update_date TIMESTAMP DEFAULT CURRENT_TIMESTAMP
);

-- Table: olap.dim_user
CREATE TABLE olap.dim_user (
  user_id INTEGER PRIMARY KEY,
  username VARCHAR(100) UNIQUE NOT NULL,
  email VARCHAR(100) UNIQUE NOT NULL,
  full_name VARCHAR(200),
  first_name VARCHAR(100),
  last_name VARCHAR(100),
  phone VARCHAR(20),
  is_active BOOLEAN DEFAULT TRUE,
  first_purchase_date DATE,
  registration_date TIMESTAMP,
  load_date TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
  update_date TIMESTAMP DEFAULT CURRENT_TIMESTAMP
);

-- Table: olap.dim_user_address
CREATE TABLE olap.dim_user_address (
  address_id INTEGER PRIMARY KEY,
  user_id INTEGER NOT NULL REFERENCES olap.dim_user(user_id) ON DELETE CASCADE,
  street_number INTEGER,
  street_name VARCHAR(200),
  city VARCHAR(100),
  zip_code VARCHAR(20),
  country VARCHAR(100),
  geo_id INTEGER,
  is_primary BOOLEAN DEFAULT FALSE,
  load_date TIMESTAMP DEFAULT CURRENT_TIMESTAMP
);

-- Table: olap.dim_geolocation
CREATE TABLE olap.dim_geolocation (
  geo_id INTEGER PRIMARY KEY,
  latitude DECIMAL(10,8) NOT NULL,
  longitude DECIMAL(11,8) NOT NULL,
  city VARCHAR(100),
  state_province VARCHAR(100),
  country VARCHAR(100),
  zip_code VARCHAR(20),
  cluster_1km_radius VARCHAR(50),
  cluster_10km_radius VARCHAR(50),
  geographic_zone VARCHAR(100),
  load_date TIMESTAMP DEFAULT CURRENT_TIMESTAMP
);

-- ============================================================================
-- OLAP Fact Table
-- ============================================================================

-- Table: olap.fact_sales
CREATE TABLE olap.fact_sales (
  sales_id BIGSERIAL PRIMARY KEY,
  cart_id INTEGER NOT NULL,
  user_id INTEGER NOT NULL REFERENCES olap.dim_user(user_id) ON DELETE RESTRICT,
  product_id INTEGER NOT NULL REFERENCES olap.dim_product(product_id) ON DELETE RESTRICT,
  date_id INTEGER NOT NULL REFERENCES olap.dim_date(date_id) ON DELETE RESTRICT,
  geo_id INTEGER REFERENCES olap.dim_geolocation(geo_id) ON DELETE SET NULL,
  quantity INTEGER NOT NULL CHECK (quantity > 0),
  unit_price DECIMAL(10,2) NOT NULL CHECK (unit_price > 0),
  total_amount DECIMAL(12,2) NOT NULL CHECK (total_amount > 0),
  purchase_date TIMESTAMP NOT NULL,
  etl_load_date TIMESTAMP DEFAULT CURRENT_TIMESTAMP
);

-- ============================================================================
-- OLAP Indexes on Fact Table
-- ============================================================================

CREATE INDEX idx_fact_sales_user_id ON olap.fact_sales(user_id);
CREATE INDEX idx_fact_sales_product_id ON olap.fact_sales(product_id);
CREATE INDEX idx_fact_sales_date_id ON olap.fact_sales(date_id);
CREATE INDEX idx_fact_sales_geo_id ON olap.fact_sales(geo_id);
CREATE INDEX idx_fact_sales_cart_id ON olap.fact_sales(cart_id);

-- ============================================================================
-- OLAP Composite Indexes (for common queries)
-- ============================================================================

CREATE INDEX idx_fact_sales_product_date ON olap.fact_sales(product_id, date_id);
CREATE INDEX idx_fact_sales_user_date ON olap.fact_sales(user_id, date_id);
CREATE INDEX idx_fact_sales_category_date ON olap.fact_sales(product_id, date_id, user_id);

-- ============================================================================
-- OLAP Dimension Indexes
-- ============================================================================

CREATE INDEX idx_dim_product_category ON olap.dim_product(category);
CREATE INDEX idx_dim_product_is_active ON olap.dim_product(is_active);
CREATE INDEX idx_dim_user_address_city ON olap.dim_user_address(city);
CREATE INDEX idx_dim_user_address_country ON olap.dim_user_address(country);
CREATE INDEX idx_dim_user_address_user_id ON olap.dim_user_address(user_id);
CREATE INDEX idx_dim_geolocation_city ON olap.dim_geolocation(city);
CREATE INDEX idx_dim_geolocation_country ON olap.dim_geolocation(country);
CREATE INDEX idx_dim_geolocation_coordinates ON olap.dim_geolocation(latitude, longitude);
CREATE INDEX idx_dim_date_year_month ON olap.dim_date(year, month);
CREATE INDEX idx_dim_date_quarter ON olap.dim_date(quarter);


-- ============================================================================
-- Data Warehouse Constraints
-- ============================================================================

ALTER TABLE olap.dim_product ADD CONSTRAINT chk_dim_product_price CHECK (price_usd > 0);
ALTER TABLE olap.dim_product ADD CONSTRAINT chk_dim_product_rating CHECK (avg_rating IS NULL OR (avg_rating >= 0 AND avg_rating <= 5));
ALTER TABLE olap.fact_sales ADD CONSTRAINT chk_fact_sales_amounts CHECK (unit_price > 0 AND total_amount > 0 AND quantity > 0);

-- ============================================================================
-- Grant Permissions (Optional - Adjust as needed)
-- ============================================================================

-- GRANT USAGE ON SCHEMA oltp TO app_user;
-- GRANT USAGE ON SCHEMA olap TO analytics_user;
-- GRANT SELECT, INSERT, UPDATE, DELETE ON ALL TABLES IN SCHEMA oltp TO app_user;
-- GRANT SELECT ON ALL TABLES IN SCHEMA olap TO analytics_user;

-- ============================================================================
-- Schema Documentation Comments
-- ============================================================================

COMMENT ON SCHEMA oltp IS 'Online Transaction Processing schema for real-time operations';
COMMENT ON SCHEMA olap IS 'Online Analytical Processing schema for business intelligence and reporting';

COMMENT ON TABLE oltp.users IS 'User account information for OLTP';
COMMENT ON TABLE oltp.carts IS 'Shopping carts in transaction system';
COMMENT ON TABLE oltp.cart_items IS 'Individual items in shopping carts';
COMMENT ON TABLE oltp.products IS 'Product catalog for transactions';
COMMENT ON TABLE oltp.user_addresses IS 'User shipping/billing addresses';

COMMENT ON TABLE olap.fact_sales IS 'Central fact table containing all sales transactions';
COMMENT ON TABLE olap.dim_user IS 'User dimension for analytics';
COMMENT ON TABLE olap.dim_product IS 'Product dimension for analytics';
COMMENT ON TABLE olap.dim_date IS 'Time dimension for temporal analysis';
COMMENT ON TABLE olap.dim_geolocation IS 'Geographic dimension for location-based analysis';
COMMENT ON TABLE olap.dim_user_address IS 'User address dimension for geographic analysis';