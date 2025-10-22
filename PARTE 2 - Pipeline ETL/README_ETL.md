# ETL Pipeline - E-commerce Analytics Platform

Pipeline ETL unificado que extrae datos de FakeStore API y los carga en esquemas OLTP (transaccional) y OLAP (analítico) de PostgreSQL.

---

## 🏗️ Arquitectura

```
┌─────────────────────────────────────────────────────────┐
│                   ETLOrchestrator                       │
│                      (Facade)                           │
└─────────────────────────────────────────────────────────┘
                          │
                          ▼
        ┌─────────────────────────────────────┐
        │         1. EXTRACT                  │
        │    APIExtractor (Singleton)         │
        │  ┌─────────────────────────────┐   │
        │  │ /products, /users, /carts   │   │
        │  └─────────────────────────────┘   │
        └─────────────────────────────────────┘
                          │
                          ▼
        ┌─────────────────────────────────────┐
        │         2. TRANSFORM                │
        │       DataTransformer               │
        │  ┌─────────────────────────────┐   │
        │  │ Normalizar, Validar, Aplanar│   │
        │  └─────────────────────────────┘   │
        └─────────────────────────────────────┘
                          │
                ┌─────────┴─────────┐
                ▼                   ▼
    ┌───────────────────┐   ┌───────────────────┐
    │   3a. LOAD OLTP   │   │   3b. LOAD OLAP   │
    │   OLTPLoader      │   │   OLAPLoader      │
    │   (Strategy)      │   │   (Strategy)      │
    └───────────────────┘   └───────────────────┘
            │                       │
            ▼                       ▼
    ┌───────────────┐       ┌───────────────┐
    │ oltp.products │       │ olap.dim_*    │
    │ oltp.users    │       │ olap.fact_*   │
    │ oltp.carts    │       │ + Refresh MVs │
    └───────────────┘       └───────────────┘
```

---

## 📦 Componentes

### 1. **APIExtractor** (Singleton)
Extrae datos de la API de FakeStore con retry logic y manejo de errores.

**Responsabilidades:**
- Realizar requests HTTP con reintentos automáticos
- Manejar timeouts y errores de red
- Mantener una única sesión HTTP (Singleton)

**Métodos principales:**
- `extract_all()`: Extrae productos, usuarios y carritos

### 2. **DataTransformer**
Transforma y valida datos crudos de la API.

**Responsabilidades:**
- Normalizar categorías y nombres
- Aplanar estructuras JSON anidadas (rating, address, name)
- Validar integridad de datos
- Generar dimensión de tiempo
- Calcular métricas derivadas

**Transformaciones:**
- `transform_products()`: Productos con ratings aplanados
- `transform_users()`: Usuarios con direcciones y geolocalización
- `transform_carts()`: Carritos para OLTP y fact_sales para OLAP

### 3. **DataLoader** (Strategy Pattern)
Clase base abstracta que define la interfaz para cargar datos.

**Implementaciones:**

#### **OLTPLoader**
Carga datos en esquema transaccional (oltp.*).

**Tablas:**
- `oltp.products`
- `oltp.users`
- `oltp.user_addresses`
- `oltp.carts`
- `oltp.cart_items`

#### **OLAPLoader**
Carga datos en esquema analítico (olap.*).

**Tablas:**
- `olap.dim_product`
- `olap.dim_user`
- `olap.dim_user_address`
- `olap.dim_geolocation`
- `olap.dim_date`
- `olap.fact_sales`

**Funcionalidad adicional:**
- Refresca vistas materializadas automáticamente

### 4. **ETLOrchestrator** (Facade)
Orquesta el proceso ETL completo.

**Responsabilidades:**
- Coordinar extracción, transformación y carga
- Manejar conexiones a base de datos
- Generar logs y métricas de ejecución
- Permitir carga selectiva (OLTP, OLAP o ambos)

---

## 🎨 Patrones de Diseño

### Singleton Pattern
**Clase:** `APIExtractor`

**Propósito:** Garantizar una única instancia del extractor para reutilizar la sesión HTTP.

```python
class APIExtractor:
    _instance = None
    
    def __new__(cls, *args, **kwargs):
        if cls._instance is None:
            cls._instance = super().__new__(cls)
        return cls._instance
```

**Beneficio:** Evita crear múltiples sesiones HTTP innecesarias.

### Strategy Pattern
**Clases:** `DataLoader`, `OLTPLoader`, `OLAPLoader`

**Propósito:** Permitir diferentes estrategias de carga (OLTP vs OLAP) con la misma interfaz.

```python
class DataLoader(ABC):
    @abstractmethod
    def load_products(self, products): pass

class OLTPLoader(DataLoader):
    def load_products(self, products):
        # Carga en oltp.products

class OLAPLoader(DataLoader):
    def load_products(self, products):
        # Carga en olap.dim_product
```

**Beneficio:** Fácil agregar nuevos esquemas sin modificar código existente.

### Template Method Pattern
**Método:** `DataLoader._execute_batch()`

**Propósito:** Encapsular lógica común de ejecución de queries con manejo de errores.

```python
def _execute_batch(self, query, data, table_name):
    try:
        execute_batch(self.cursor, query, data, page_size=100)
        self.conn.commit()
        logger.info(f"Cargados {len(data)} registros en {table_name}")
    except Exception as e:
        self.conn.rollback()
        logger.error(f"Error cargando {table_name}: {str(e)}")
        raise
```

**Beneficio:** Elimina código duplicado y centraliza manejo de errores.

### Facade Pattern
**Clase:** `ETLOrchestrator`

**Propósito:** Proveer una interfaz simple para un proceso complejo.

```python
orchestrator = ETLOrchestrator(load_oltp=True, load_olap=True)
orchestrator.run()  # Ejecuta todo el pipeline
```

**Beneficio:** Oculta la complejidad de coordinar múltiples componentes.

---

## 🚀 Uso

### Requisitos Previos

```bash
# Instalar dependencias
pip install -r requirements.txt

# Configurar variables de entorno
cp .env.example .env
# Editar .env con tus credenciales

# Levantar PostgreSQL
docker-compose up -d
```

### Ejecución

#### Cargar Ambos Esquemas (OLTP + OLAP)

```bash
python etl_unified.py
```

#### Cargar Solo Esquema OLTP

```bash
python etl_unified.py --oltp-only
```

#### Cargar Solo Esquema OLAP

```bash
python etl_unified.py --olap-only
```

### Salida Esperada

```
=== Iniciando ETL Pipeline Unificado ===
--- Fase de Extracción ---
Extrayendo /products (intento 1/3)
Extraídos 20 registros
Extrayendo /users (intento 1/3)
Extraídos 10 registros
Extrayendo /carts (intento 1/3)
Extraídos 7 registros

--- Fase de Transformación ---
Transformados 20 productos
Transformados 10 usuarios
Transformados 7 carritos, 25 items, 25 ventas

--- Cargando Esquema OLTP ---
Cargados 20 registros en oltp.products
Cargados 10 registros en oltp.users
Cargados 10 registros en oltp.user_addresses
Cargados 7 registros en oltp.carts
Cargados 25 registros en oltp.cart_items
✓ Esquema OLTP cargado

--- Cargando Esquema OLAP ---
Cargados 20 registros en olap.dim_product
Cargados 10 registros en olap.dim_user
Cargados 10 registros en olap.dim_geolocation
Cargados 10 registros en olap.dim_user_address
Cargados 5 registros en olap.dim_date
Cargados 25 registros en olap.fact_sales

--- Refrescando Vistas Materializadas ---
Refrescando olap.mv_sales_by_product_date
Refrescando olap.mv_sales_by_geography
Refrescando olap.mv_customer_metrics
✓ Esquema OLAP cargado

=== ETL Pipeline Completado ===
Tiempo total: 3.45 segundos
Productos: 20
Usuarios: 10
Carritos: 7
Cart Items: 25
Fact Sales: 25
Esquemas cargados: OLTP OLAP
```

---

## ⚙️ Configuración

### Variables de Entorno (.env)

```env
POSTGRES_HOST=localhost
POSTGRES_PORT=5432
POSTGRES_DB=ecommerce
POSTGRES_USER=postgres
POSTGRES_PASSWORD=postgres
```

### Configuración Avanzada

Editar constantes en `etl_unified.py`:

```python
API_BASE_URL = "https://fakestoreapi.com"
MAX_RETRIES = 3      # Número de reintentos para requests
RETRY_DELAY = 2      # Segundos entre reintentos
```

---

## 📊 Flujo de Datos

### Extracción
```
FakeStore API
├── GET /products  → 20 productos
├── GET /users     → 10 usuarios
└── GET /carts     → 7 carritos
```

### Transformación
```
Productos (20)
├── Normalizar categorías
├── Aplanar ratings
└── Validar precios > 0

Usuarios (10)
├── Aplanar nombres
├── Aplanar direcciones
├── Extraer geolocalización
└── Validar emails

Carritos (7)
├── Parsear fechas
├── Generar dimensión tiempo
├── Crear cart_items (25)
└── Crear fact_sales (25)
```

### Carga
```
OLTP (Transaccional)
├── products (20)
├── users (10)
├── user_addresses (10)
├── carts (7)
└── cart_items (25)

OLAP (Analítico)
├── dim_product (20)
├── dim_user (10)
├── dim_user_address (10)
├── dim_geolocation (10)
├── dim_date (5)
├── fact_sales (25)
└── Refresh MVs (3)
```

---

## 🧪 Testing

### Test Manual

```bash
# 1. Ejecutar ETL
python etl_unified.py

# 2. Verificar datos en OLTP
docker exec -it ecommerce_postgres psql -U postgres -d ecommerce \
  -c "SELECT COUNT(*) FROM oltp.products;"

# 3. Verificar datos en OLAP
docker exec -it ecommerce_postgres psql -U postgres -d ecommerce \
  -c "SELECT COUNT(*) FROM olap.fact_sales;"
```

---

## 🔧 Troubleshooting

### Error: "Connection refused"
**Causa:** PostgreSQL no está corriendo.
**Solución:**
```bash
docker-compose up -d
```

### Error: "Table does not exist"
**Causa:** No se ejecutó el script de inicialización.
**Solución:**
```bash
docker-compose down -v
docker-compose up -d
```

### Error: "API request failed"
**Causa:** Problemas de red o API caída.
**Solución:** El ETL reintentará automáticamente 3 veces.

### Warning: "Product validation failed"
**Causa:** Datos inválidos de la API (precio negativo, rating fuera de rango).
**Solución:** El ETL omite registros inválidos y continúa.

---

## 📚 Principios SOLID

### Single Responsibility Principle
Cada clase tiene una única responsabilidad:
- `APIExtractor`: Extracción
- `DataTransformer`: Transformación
- `DataLoader`: Carga
- `ETLOrchestrator`: Orquestación

### Open/Closed Principle
Abierto para extensión, cerrado para modificación:
- Nuevos loaders heredan de `DataLoader`
- No se modifica código existente

### Liskov Substitution Principle
`OLTPLoader` y `OLAPLoader` son intercambiables:
```python
loader: DataLoader = OLTPLoader(config)  # o OLAPLoader(config)
loader.load_products(products)  # Funciona con ambos
```

### Interface Segregation Principle
`DataLoader` define solo métodos necesarios:
- No obliga a implementar métodos no usados

### Dependency Inversion Principle
`ETLOrchestrator` depende de abstracciones:
```python
self.oltp_loader: DataLoader  # Abstracción, no implementación concreta
```

---

## 🎯 Extensibilidad

### Agregar Nuevo Esquema

```python
class OLAPv2Loader(DataLoader):
    """Loader para esquema OLAP versión 2"""
    
    def load_products(self, products):
        # Implementación específica
        pass

# Usar
orchestrator = ETLOrchestrator()
orchestrator.olapv2_loader = OLAPv2Loader(DB_CONFIG)
```

### Agregar Nueva Fuente de Datos

```python
class ShopifyExtractor(APIExtractor):
    """Extractor para Shopify API"""
    
    def extract_all(self):
        # Implementación específica
        return {
            'products': self._make_request("/admin/products.json"),
            'users': self._make_request("/admin/customers.json"),
            'carts': self._make_request("/admin/orders.json")
        }
```

---

## 📝 Dependencias

```txt
requests==2.31.0
psycopg2-binary==2.9.9
python-dotenv==1.0.0
```

---

## 🎓 Conclusión

Este ETL implementa un diseño robusto y escalable usando patrones de diseño profesionales y principios SOLID, resultando en código mantenible, testeable y extensible para cargar datos en esquemas OLTP y OLAP simultáneamente.
