"""
ETL Pipeline Unificado para FakeStore E-commerce
Carga datos en esquemas OLTP y OLAP usando patrones de diseño
"""

import requests
import psycopg2
from psycopg2.extras import execute_batch
import logging
from datetime import datetime
from typing import Dict, List, Any, Optional
from abc import ABC, abstractmethod
import time
import os
from dotenv import load_dotenv

# Configuración de logging
logging.basicConfig(
    level=logging.INFO,
    format='%(asctime)s - %(name)s - %(levelname)s - %(message)s'
)
logger = logging.getLogger(__name__)

# Cargar variables de entorno
load_dotenv()

# Configuración
API_BASE_URL = "https://fakestoreapi.com"
MAX_RETRIES = 3
RETRY_DELAY = 2

DB_CONFIG = {
    'host': os.getenv('POSTGRES_HOST', 'localhost'),
    'port': os.getenv('POSTGRES_PORT', '5432'),
    'database': os.getenv('POSTGRES_DB', 'ecommerce'),
    'user': os.getenv('POSTGRES_USER', 'postgres'),
    'password': os.getenv('POSTGRES_PASSWORD', 'postgres')
}


# ============================================================================
# EXTRACTOR (Singleton Pattern)
# ============================================================================

class APIExtractor:
    """Extrae datos de la API de FakeStore con retry logic"""
    
    _instance = None
    
    def __new__(cls, *args, **kwargs):
        if cls._instance is None:
            cls._instance = super().__new__(cls)
        return cls._instance
    
    def __init__(self, base_url: str = API_BASE_URL, max_retries: int = MAX_RETRIES):
        if not hasattr(self, 'initialized'):
            self.base_url = base_url
            self.max_retries = max_retries
            self.session = requests.Session()
            self.initialized = True
    
    def _make_request(self, endpoint: str) -> Optional[List[Dict]]:
        """Realiza request con retry logic"""
        url = f"{self.base_url}{endpoint}"
        
        for attempt in range(self.max_retries):
            try:
                logger.info(f"Extrayendo {endpoint} (intento {attempt + 1}/{self.max_retries})")
                response = self.session.get(url, timeout=10)
                response.raise_for_status()
                
                data = response.json()
                logger.info(f"Extraídos {len(data) if isinstance(data, list) else 1} registros")
                return data
                
            except requests.exceptions.RequestException as e:
                logger.warning(f"Error en intento {attempt + 1}: {str(e)}")
                if attempt < self.max_retries - 1:
                    time.sleep(RETRY_DELAY * (attempt + 1))
                else:
                    logger.error(f"Falló extracción de {endpoint}")
                    raise
        return None
    
    def extract_all(self) -> Dict[str, List[Dict]]:
        """Extrae todos los datos necesarios"""
        return {
            'products': self._make_request("/products"),
            'users': self._make_request("/users"),
            'carts': self._make_request("/carts")
        }


# ============================================================================
# TRANSFORMER (Strategy Pattern)
# ============================================================================

class DataTransformer:
    """Transforma y valida datos extraídos"""
    
    @staticmethod
    def normalize_category(category: str) -> str:
        if not category:
            return "uncategorized"
        return category.lower().strip().replace("'", "")
    
    @staticmethod
    def flatten_rating(product: Dict) -> Dict:
        rating = product.get('rating', {})
        return {
            'rating_rate': rating.get('rate', 0.0),
            'rating_count': rating.get('count', 0)
        }
    
    @staticmethod
    def flatten_address(user: Dict) -> Dict:
        address = user.get('address', {})
        geolocation = address.get('geolocation', {})
        return {
            'street_number': address.get('number', 0),
            'street_name': address.get('street', ''),
            'city': address.get('city', ''),
            'zip_code': address.get('zipcode', ''),
            'latitude': float(geolocation.get('lat', '0')),
            'longitude': float(geolocation.get('long', '0'))
        }
    
    @staticmethod
    def flatten_name(user: Dict) -> Dict:
        name = user.get('name', {})
        return {
            'first_name': name.get('firstname', ''),
            'last_name': name.get('lastname', '')
        }
    
    @staticmethod
    def parse_date(date_str: str) -> datetime:
        try:
            return datetime.fromisoformat(date_str.replace('Z', '+00:00'))
        except:
            return datetime.now()
    
    @staticmethod
    def generate_date_dimension(date: datetime) -> Dict:
        month_names = ['January', 'February', 'March', 'April', 'May', 'June',
                      'July', 'August', 'September', 'October', 'November', 'December']
        day_names = ['Monday', 'Tuesday', 'Wednesday', 'Thursday', 'Friday', 'Saturday', 'Sunday']
        
        return {
            'date_id': int(date.strftime('%Y%m%d')),
            'date': date.date(),
            'year': date.year,
            'month': date.month,
            'month_name': month_names[date.month - 1],
            'quarter': (date.month - 1) // 3 + 1,
            'week_iso': date.isocalendar()[1],
            'day_of_week': date.weekday() + 1,
            'day_of_week_name': day_names[date.weekday()],
            'day_of_month': date.day,
            'is_weekend': date.weekday() >= 5
        }
    
    def transform_products(self, products: List[Dict]) -> List[Dict]:
        """Transforma productos (común para OLTP y OLAP)"""
        transformed = []
        for product in products:
            try:
                rating_data = self.flatten_rating(product)
                transformed_product = {
                    'id': product['id'],
                    'title': product.get('title', ''),
                    'description': product.get('description', ''),
                    'category': self.normalize_category(product.get('category', '')),
                    'price': float(product.get('price', 0)),
                    'image_url': product.get('image', ''),
                    'rating_rate': float(rating_data['rating_rate']),
                    'rating_count': int(rating_data['rating_count']),
                    'is_active': True
                }
                
                if self._validate_product(transformed_product):
                    transformed.append(transformed_product)
            except Exception as e:
                logger.error(f"Error transformando producto {product.get('id')}: {str(e)}")
        
        logger.info(f"Transformados {len(transformed)} productos")
        return transformed
    
    def transform_users(self, users: List[Dict]) -> tuple:
        """Transforma usuarios (común para OLTP y OLAP)"""
        transformed_users = []
        transformed_addresses = []
        geo_locations = []
        
        for user in users:
            try:
                address_data = self.flatten_address(user)
                name_data = self.flatten_name(user)
                
                transformed_user = {
                    'id': user['id'],
                    'username': user.get('username', ''),
                    'email': user.get('email', ''),
                    'password': user.get('password', 'hashed_password'),
                    'first_name': name_data['first_name'],
                    'last_name': name_data['last_name'],
                    'full_name': f"{name_data['first_name']} {name_data['last_name']}".strip(),
                    'phone': user.get('phone', ''),
                    'is_active': True
                }
                
                transformed_address = {
                    'address_id': user['id'],
                    'user_id': user['id'],
                    **address_data,
                    'country': 'USA',
                    'geo_id': user['id'],
                    'is_primary': True
                }
                
                geo_location = {
                    'geo_id': user['id'],
                    'latitude': address_data['latitude'],
                    'longitude': address_data['longitude'],
                    'city': address_data['city'],
                    'country': 'USA',
                    'zip_code': address_data['zip_code']
                }
                
                if self._validate_user(transformed_user):
                    transformed_users.append(transformed_user)
                    transformed_addresses.append(transformed_address)
                    geo_locations.append(geo_location)
            except Exception as e:
                logger.error(f"Error transformando usuario {user.get('id')}: {str(e)}")
        
        logger.info(f"Transformados {len(transformed_users)} usuarios")
        return transformed_users, transformed_addresses, geo_locations
    
    def transform_carts(self, carts: List[Dict], products_dict: Dict) -> tuple:
        """Transforma carritos para OLTP y OLAP"""
        transformed_carts = []
        cart_items = []
        fact_sales = []
        date_dimensions = {}
        
        for cart in carts:
            try:
                cart_date = self.parse_date(cart.get('date', ''))
                date_dim = self.generate_date_dimension(cart_date)
                date_dimensions[date_dim['date_id']] = date_dim
                
                transformed_cart = {
                    'id': cart['id'],
                    'user_id': cart.get('userId'),
                    'status': 'completed',
                    'created_at': cart_date,
                    'updated_at': cart_date
                }
                
                if self._validate_cart(transformed_cart):
                    transformed_carts.append(transformed_cart)
                    
                    for item in cart.get('products', []):
                        product_id = item.get('productId')
                        quantity = item.get('quantity', 0)
                        
                        # Para OLTP
                        cart_item = {
                            'cart_id': cart['id'],
                            'product_id': product_id,
                            'quantity': quantity,
                            'added_at': cart_date
                        }
                        
                        if self._validate_cart_item(cart_item, products_dict):
                            cart_items.append(cart_item)
                            
                            # Para OLAP (fact_sales)
                            if product_id in products_dict:
                                product = products_dict[product_id]
                                unit_price = product.get('price', 0)
                                total_amount = unit_price * quantity
                                
                                fact_record = {
                                    'cart_id': cart['id'],
                                    'user_id': cart.get('userId'),
                                    'product_id': product_id,
                                    'date_id': date_dim['date_id'],
                                    'geo_id': cart.get('userId'),
                                    'quantity': quantity,
                                    'unit_price': unit_price,
                                    'total_amount': round(total_amount, 2),
                                    'purchase_date': cart_date
                                }
                                fact_sales.append(fact_record)
            except Exception as e:
                logger.error(f"Error transformando carrito {cart.get('id')}: {str(e)}")
        
        date_dims_list = list(date_dimensions.values())
        logger.info(f"Transformados {len(transformed_carts)} carritos, {len(cart_items)} items, {len(fact_sales)} ventas")
        return transformed_carts, cart_items, fact_sales, date_dims_list
    
    @staticmethod
    def _validate_product(product: Dict) -> bool:
        if not product.get('id') or not product.get('title'):
            return False
        if product.get('price', 0) <= 0:
            return False
        if not (0 <= product.get('rating_rate', 0) <= 5):
            return False
        return True
    
    @staticmethod
    def _validate_user(user: Dict) -> bool:
        if not user.get('id') or not user.get('email'):
            return False
        if '@' not in user.get('email', ''):
            return False
        return True
    
    @staticmethod
    def _validate_cart(cart: Dict) -> bool:
        return bool(cart.get('id') and cart.get('user_id'))
    
    @staticmethod
    def _validate_cart_item(item: Dict, products_dict: Dict) -> bool:
        product_id = item.get('product_id')
        if product_id not in products_dict:
            return False
        if item.get('quantity', 0) <= 0:
            return False
        return True


# ============================================================================
# LOADER (Strategy Pattern + Template Method)
# ============================================================================

class DataLoader(ABC):
    """Clase base abstracta para loaders"""
    
    def __init__(self, db_config: Dict):
        self.db_config = db_config
        self.conn = None
        self.cursor = None
    
    def connect(self):
        try:
            self.conn = psycopg2.connect(**self.db_config)
            self.cursor = self.conn.cursor()
            logger.info("Conexión a PostgreSQL establecida")
        except Exception as e:
            logger.error(f"Error conectando: {str(e)}")
            raise
    
    def disconnect(self):
        if self.cursor:
            self.cursor.close()
        if self.conn:
            self.conn.close()
        logger.info("Conexión cerrada")
    
    def _execute_batch(self, query: str, data: List[Dict], table_name: str):
        try:
            execute_batch(self.cursor, query, data, page_size=100)
            self.conn.commit()
            logger.info(f"Cargados {len(data)} registros en {table_name}")
        except Exception as e:
            self.conn.rollback()
            logger.error(f"Error cargando {table_name}: {str(e)}")
            raise
    
    @abstractmethod
    def load_products(self, products: List[Dict]):
        pass
    
    @abstractmethod
    def load_users(self, users: List[Dict]):
        pass
    
    @abstractmethod
    def load_addresses(self, addresses: List[Dict]):
        pass
    
    @abstractmethod
    def load_carts(self, carts: List[Dict]):
        pass


class OLTPLoader(DataLoader):
    """Loader para esquema OLTP"""
    
    def load_products(self, products: List[Dict]):
        query = """
            INSERT INTO oltp.products 
            (id, title, description, category, price, image_url, rating_rate, rating_count, is_active)
            VALUES (%(id)s, %(title)s, %(description)s, %(category)s, %(price)s, 
                    %(image_url)s, %(rating_rate)s, %(rating_count)s, %(is_active)s)
            ON CONFLICT (id) DO UPDATE SET
                title = EXCLUDED.title, description = EXCLUDED.description,
                category = EXCLUDED.category, price = EXCLUDED.price,
                image_url = EXCLUDED.image_url, rating_rate = EXCLUDED.rating_rate,
                rating_count = EXCLUDED.rating_count, is_active = EXCLUDED.is_active,
                updated_at = CURRENT_TIMESTAMP
        """
        self._execute_batch(query, products, "oltp.products")
    
    def load_users(self, users: List[Dict]):
        query = """
            INSERT INTO oltp.users 
            (id, username, email, password, first_name, last_name, phone, is_active)
            VALUES (%(id)s, %(username)s, %(email)s, %(password)s, 
                    %(first_name)s, %(last_name)s, %(phone)s, %(is_active)s)
            ON CONFLICT (id) DO UPDATE SET
                username = EXCLUDED.username, email = EXCLUDED.email,
                first_name = EXCLUDED.first_name, last_name = EXCLUDED.last_name,
                phone = EXCLUDED.phone, is_active = EXCLUDED.is_active,
                updated_at = CURRENT_TIMESTAMP
        """
        self._execute_batch(query, users, "oltp.users")
    
    def load_addresses(self, addresses: List[Dict]):
        query = """
            INSERT INTO oltp.user_addresses 
            (user_id, street_number, street_name, city, zip_code, country, latitude, longitude, is_primary)
            VALUES (%(user_id)s, %(street_number)s, %(street_name)s, %(city)s, %(zip_code)s, 
                    %(country)s, %(latitude)s, %(longitude)s, %(is_primary)s)
            ON CONFLICT (id) DO UPDATE SET
                street_number = EXCLUDED.street_number, street_name = EXCLUDED.street_name,
                city = EXCLUDED.city, zip_code = EXCLUDED.zip_code, country = EXCLUDED.country,
                latitude = EXCLUDED.latitude, longitude = EXCLUDED.longitude,
                is_primary = EXCLUDED.is_primary, updated_at = CURRENT_TIMESTAMP
        """
        self._execute_batch(query, addresses, "oltp.user_addresses")
    
    def load_carts(self, carts: List[Dict]):
        query = """
            INSERT INTO oltp.carts 
            (id, user_id, status, created_at, updated_at)
            VALUES (%(id)s, %(user_id)s, %(status)s, %(created_at)s, %(updated_at)s)
            ON CONFLICT (id) DO UPDATE SET
                status = EXCLUDED.status, updated_at = EXCLUDED.updated_at
        """
        self._execute_batch(query, carts, "oltp.carts")
    
    def load_cart_items(self, cart_items: List[Dict]):
        query = """
            INSERT INTO oltp.cart_items 
            (cart_id, product_id, quantity, added_at)
            VALUES (%(cart_id)s, %(product_id)s, %(quantity)s, %(added_at)s)
            ON CONFLICT DO NOTHING
        """
        self._execute_batch(query, cart_items, "oltp.cart_items")


class OLAPLoader(DataLoader):
    """Loader para esquema OLAP"""
    
    def load_products(self, products: List[Dict]):
        # Mapear campos OLTP a OLAP
        olap_products = [{
            'product_id': p['id'],
            'title': p['title'],
            'description': p['description'],
            'category': p['category'],
            'price_usd': p['price'],
            'image_url': p['image_url'],
            'avg_rating': p['rating_rate'],
            'rating_count': p['rating_count'],
            'is_active': p['is_active']
        } for p in products]
        
        query = """
            INSERT INTO olap.dim_product 
            (product_id, title, description, category, price_usd, image_url, avg_rating, rating_count, is_active)
            VALUES (%(product_id)s, %(title)s, %(description)s, %(category)s, %(price_usd)s, 
                    %(image_url)s, %(avg_rating)s, %(rating_count)s, %(is_active)s)
            ON CONFLICT (product_id) DO UPDATE SET
                title = EXCLUDED.title, description = EXCLUDED.description,
                category = EXCLUDED.category, price_usd = EXCLUDED.price_usd,
                image_url = EXCLUDED.image_url, avg_rating = EXCLUDED.avg_rating,
                rating_count = EXCLUDED.rating_count, is_active = EXCLUDED.is_active,
                update_date = CURRENT_TIMESTAMP
        """
        self._execute_batch(query, olap_products, "olap.dim_product")
    
    def load_users(self, users: List[Dict]):
        olap_users = [{
            'user_id': u['id'],
            'username': u['username'],
            'email': u['email'],
            'full_name': u['full_name'],
            'first_name': u['first_name'],
            'last_name': u['last_name'],
            'phone': u['phone'],
            'is_active': u['is_active']
        } for u in users]
        
        query = """
            INSERT INTO olap.dim_user 
            (user_id, username, email, full_name, first_name, last_name, phone, is_active)
            VALUES (%(user_id)s, %(username)s, %(email)s, %(full_name)s, 
                    %(first_name)s, %(last_name)s, %(phone)s, %(is_active)s)
            ON CONFLICT (user_id) DO UPDATE SET
                username = EXCLUDED.username, email = EXCLUDED.email,
                full_name = EXCLUDED.full_name, first_name = EXCLUDED.first_name,
                last_name = EXCLUDED.last_name, phone = EXCLUDED.phone,
                is_active = EXCLUDED.is_active, update_date = CURRENT_TIMESTAMP
        """
        self._execute_batch(query, olap_users, "olap.dim_user")
    
    def load_addresses(self, addresses: List[Dict]):
        query = """
            INSERT INTO olap.dim_user_address 
            (address_id, user_id, street_number, street_name, city, zip_code, country, geo_id, is_primary)
            VALUES (%(address_id)s, %(user_id)s, %(street_number)s, %(street_name)s, 
                    %(city)s, %(zip_code)s, %(country)s, %(geo_id)s, %(is_primary)s)
            ON CONFLICT (address_id) DO UPDATE SET
                street_number = EXCLUDED.street_number, street_name = EXCLUDED.street_name,
                city = EXCLUDED.city, zip_code = EXCLUDED.zip_code, country = EXCLUDED.country,
                geo_id = EXCLUDED.geo_id, is_primary = EXCLUDED.is_primary
        """
        self._execute_batch(query, addresses, "olap.dim_user_address")
    
    def load_carts(self, carts: List[Dict]):
        pass  # OLAP no necesita tabla de carts
    
    def load_geolocations(self, geolocations: List[Dict]):
        query = """
            INSERT INTO olap.dim_geolocation 
            (geo_id, latitude, longitude, city, country, zip_code)
            VALUES (%(geo_id)s, %(latitude)s, %(longitude)s, %(city)s, %(country)s, %(zip_code)s)
            ON CONFLICT (geo_id) DO UPDATE SET
                latitude = EXCLUDED.latitude, longitude = EXCLUDED.longitude,
                city = EXCLUDED.city, country = EXCLUDED.country, zip_code = EXCLUDED.zip_code
        """
        self._execute_batch(query, geolocations, "olap.dim_geolocation")
    
    def load_dates(self, dates: List[Dict]):
        query = """
            INSERT INTO olap.dim_date 
            (date_id, date, year, month, month_name, quarter, week_iso, 
             day_of_week, day_of_week_name, day_of_month, is_weekend)
            VALUES (%(date_id)s, %(date)s, %(year)s, %(month)s, %(month_name)s, 
                    %(quarter)s, %(week_iso)s, %(day_of_week)s, %(day_of_week_name)s, 
                    %(day_of_month)s, %(is_weekend)s)
            ON CONFLICT (date_id) DO NOTHING
        """
        self._execute_batch(query, dates, "olap.dim_date")
    
    def load_fact_sales(self, sales: List[Dict]):
        query = """
            INSERT INTO olap.fact_sales 
            (cart_id, user_id, product_id, date_id, geo_id, quantity, unit_price, total_amount, purchase_date)
            VALUES (%(cart_id)s, %(user_id)s, %(product_id)s, %(date_id)s, %(geo_id)s, 
                    %(quantity)s, %(unit_price)s, %(total_amount)s, %(purchase_date)s)
        """
        self._execute_batch(query, sales, "olap.fact_sales")
    
    def refresh_materialized_views(self):
        """Método deshabilitado - Las vistas se refrescan manualmente si es necesario"""
        pass


# ============================================================================
# ETL ORCHESTRATOR (Facade Pattern)
# ============================================================================

class ETLOrchestrator:
    """Orquesta el proceso ETL completo para ambos esquemas"""
    
    def __init__(self, load_oltp: bool = True, load_olap: bool = True):
        self.load_oltp = load_oltp
        self.load_olap = load_olap
        self.extractor = APIExtractor()
        self.transformer = DataTransformer()
        self.oltp_loader = OLTPLoader(DB_CONFIG) if load_oltp else None
        self.olap_loader = OLAPLoader(DB_CONFIG) if load_olap else None
    
    def run(self):
        """Ejecuta el pipeline ETL completo"""
        logger.info("=== Iniciando ETL Pipeline Unificado ===")
        start_time = time.time()
        
        try:
            # EXTRACT
            logger.info("--- Fase de Extracción ---")
            raw_data = self.extractor.extract_all()
            
            # TRANSFORM
            logger.info("--- Fase de Transformación ---")
            products = self.transformer.transform_products(raw_data['products'])
            users, addresses, geolocations = self.transformer.transform_users(raw_data['users'])
            
            products_dict = {p['id']: p for p in products}
            carts, cart_items, fact_sales, date_dims = self.transformer.transform_carts(
                raw_data['carts'], products_dict
            )
            
            # LOAD OLTP
            if self.load_oltp:
                logger.info("--- Cargando Esquema OLTP ---")
                self.oltp_loader.connect()
                self.oltp_loader.load_products(products)
                self.oltp_loader.load_users(users)
                self.oltp_loader.load_addresses(addresses)
                self.oltp_loader.load_carts(carts)
                self.oltp_loader.load_cart_items(cart_items)
                self.oltp_loader.disconnect()
                logger.info("✓ Esquema OLTP cargado")
            
            # LOAD OLAP
            if self.load_olap:
                logger.info("--- Cargando Esquema OLAP ---")
                self.olap_loader.connect()
                self.olap_loader.load_products(products)
                self.olap_loader.load_users(users)
                self.olap_loader.load_geolocations(geolocations)
                self.olap_loader.load_addresses(addresses)
                self.olap_loader.load_dates(date_dims)
                self.olap_loader.load_fact_sales(fact_sales)
                
                self.olap_loader.disconnect()
                logger.info("✓ Esquema OLAP cargado")
            
            # RESUMEN
            elapsed_time = time.time() - start_time
            logger.info("=== ETL Pipeline Completado ===")
            logger.info(f"Tiempo total: {elapsed_time:.2f} segundos")
            logger.info(f"Productos: {len(products)}")
            logger.info(f"Usuarios: {len(users)}")
            logger.info(f"Carritos: {len(carts)}")
            logger.info(f"Cart Items: {len(cart_items)}")
            logger.info(f"Fact Sales: {len(fact_sales)}")
            logger.info(f"Esquemas cargados: {'OLTP' if self.load_oltp else ''} {'OLAP' if self.load_olap else ''}")
            
        except Exception as e:
            logger.error(f"Error en ETL Pipeline: {str(e)}")
            raise


# ============================================================================
# MAIN
# ============================================================================

def main():
    """Punto de entrada principal"""
    import argparse
    
    parser = argparse.ArgumentParser(description='ETL Pipeline Unificado')
    parser.add_argument('--oltp-only', action='store_true', help='Cargar solo esquema OLTP')
    parser.add_argument('--olap-only', action='store_true', help='Cargar solo esquema OLAP')
    args = parser.parse_args()
    
    load_oltp = not args.olap_only
    load_olap = not args.oltp_only
    
    orchestrator = ETLOrchestrator(load_oltp=load_oltp, load_olap=load_olap)
    orchestrator.run()


if __name__ == "__main__":
    main()
