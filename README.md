# E-commerce Analytics Platform

Plataforma de análisis de datos para e-commerce que consume datos de FakeStore API y los almacena en esquemas OLTP (transaccional) y OLAP (analítico) en PostgreSQL.

## 📋 Tabla de Contenidos

- [Descripción](#-descripción)
- [Arquitectura](#-arquitectura)
- [Estructura del Proyecto](#-estructura-del-proyecto)
- [Requisitos](#-requisitos)
- [Instalación](#-instalación)
- [Uso](#-uso)
- [Partes del Challenge](#-partes-del-challenge)
- [Tecnologías](#-tecnologías)

---

## 🎯 Descripción

Este challenge implementa una solución completa de Data Warehouse para análisis de e-commerce, incluyendo:

- **Modelo Dimensional**: Esquemas OLTP y OLAP optimizados para diferentes casos de uso
- **Pipeline ETL**: Extracción, transformación y carga de datos desde FakeStore API
- **Optimización SQL**: Análisis de performance y optimización de queries
- **Queries Analíticos**: Consultas pre-construidas para análisis de negocio

---

## 🏗️ Arquitectura

```
┌─────────────────────────────────────────────────────────┐
│                  FakeStore API                          │
│         /products  /users  /carts                       │
└─────────────────────────────────────────────────────────┘
                          │
                          ▼
┌─────────────────────────────────────────────────────────┐
│                  ETL Pipeline                           │
│         Extract → Transform → Load                      │
└─────────────────────────────────────────────────────────┘
                          │
                ┌─────────┴─────────┐
                ▼                   ▼
    ┌───────────────────┐   ┌───────────────────┐
    │   OLTP Schema     │   │   OLAP Schema     │
    │  (Transaccional)  │   │   (Analítico)     │
    │                   │   │                   │
    │ • products        │   │ • dim_product     │
    │ • users           │   │ • dim_user        │
    │ • carts           │   │ • dim_date        │
    │ • cart_items      │   │ • dim_geolocation │
    │ • user_addresses  │   │ • fact_sales      │
    │                   │   │ • Materialized    │
    │                   │   │   Views           │
    └───────────────────┘   └───────────────────┘
```

---

## 📁 Estructura del Proyecto

```
challenge/
├── PARTE_1-Disenio_Dimensional/
│   ├── init.sql                          # DDL para esquemas OLTP y OLAP
│   ├── DER_OLAP_OLTP.pdf                 # Diagrama Entidad-Relación
│   └── queries_analiticos_olap.sql       # Queries de análisis de negocio
│
├── PARTE 2 - Pipeline ETL/
│   ├── etl_unified.py                    # Pipeline ETL unificado
│   └── README_ETL.md                     # Documentación técnica del ETL
│
├── PARTE 3 - Analisis y Optimizacion SQL/
│   ├── parte3_optimizacion_sql.md        # Análisis de optimización
│   ├── query_original.sql                # Query sin optimizar
│   ├── query_indices.sql                 # Índices propuestos
│   └── query_mv.sql                      # Vista materializada
│
├── api_sample/
│   ├── products_sample.json              # Datos de ejemplo de productos de la API
│   ├── users_sample.json                 # Datos de ejemplo de usuarios de la API
│   └── carts_sample.json                 # Datos de ejemplo del carrito de la API
│
├── docker-compose.yml                    # Configuración de PostgreSQL
├── requirements.txt                      # Dependencias Python
├── .env.example                          # Variables de entorno
├── enunciado.md                          # Enunciado del challenge
└── README.md                             # Este archivo
```

---

## 🔧 Requisitos

- **Docker** >= 20.10
- **Docker Compose** >= 2.0
- **Python** >= 3.8
- **pip** (gestor de paquetes Python)

---

## 🚀 Instalación

### 1. Clonar el repositorio

```bash
git clone https://github.com/FacuD/challenge-disbyte.git
cd challenge
```

### 2. Configurar variables de entorno

```bash
cp .env.example .env
```

Editar `.env` si es necesario (valores por defecto funcionan):

```env
POSTGRES_HOST=localhost
POSTGRES_PORT=5432
POSTGRES_DB=ecommerce
POSTGRES_USER=postgres
POSTGRES_PASSWORD=postgres
```

### 3. Instalar dependencias Python

```bash
pip install -r requirements.txt
```

### 4. Levantar PostgreSQL con Docker

```bash
docker-compose up -d
```

Esto creará:
- Contenedor PostgreSQL con esquemas OLTP y OLAP
- Tablas, índices y constraints
- Vistas materializadas
- Volumen persistente para datos

### 5. Verificar que la base de datos está corriendo

```bash
docker exec -it ecommerce_postgres psql -U postgres -d ecommerce -c "\dt oltp.*"
docker exec -it ecommerce_postgres psql -U postgres -d ecommerce -c "\dt olap.*"
```

---

## 💻 Uso

### Ejecutar ETL Completo (OLTP + OLAP)

```bash
python "PARTE 2 - Pipeline ETL/etl_unified.py"
```

### Ejecutar ETL Solo OLTP

```bash
python "PARTE 2 - Pipeline ETL/etl_unified.py" --oltp-only
```

### Ejecutar ETL Solo OLAP

```bash
python "PARTE 2 - Pipeline ETL/etl_unified.py" --olap-only
```

### Conectarse a la Base de Datos

```bash
# Usando psql
docker exec -it ecommerce_postgres psql -U postgres -d ecommerce

# Usando DBeaver, pgAdmin, etc.
Host: localhost
Port: 5432
Database: ecommerce
User: postgres
Password: postgres
```

### Ejecutar Queries Analíticos

```bash
# Desde psql
docker exec -it ecommerce_postgres psql -U postgres -d ecommerce -f "PARTE_1-Disenio_Dimensional/queries_analiticos_olap.sql"

# O copiar queries individuales desde el archivo
```

### Detener y Limpiar

```bash
# Detener contenedor (mantiene datos)
docker-compose down

# Detener y eliminar datos
docker-compose down -v
```

---

## 📚 Partes del Challenge

### PARTE 1: Diseño Dimensional

**Ubicación:** `PARTE_1-Disenio_Dimensional/`

**Contenido:**
- ✅ Modelo dimensional (Star Schema)
- ✅ Esquema OLTP (transaccional)
- ✅ Esquema OLAP (analítico)
- ✅ Diagrama DER
- ✅ DDL completo con índices y constraints

**Archivos:**
- `init.sql` - Script de inicialización de base de datos
- `DER_OLAP_OLTP.pdf` - Diagrama visual de ambos esquemas
- `queries_analiticos_olap.sql` - Queries de análisis de negocio

**Esquemas:**

**OLTP (Transaccional):**
- `oltp.products` - Catálogo de productos
- `oltp.users` - Usuarios registrados
- `oltp.user_addresses` - Direcciones de usuarios
- `oltp.carts` - Carritos de compra
- `oltp.cart_items` - Items en carritos

**OLAP (Analítico):**
- `olap.dim_product` - Dimensión de productos
- `olap.dim_user` - Dimensión de usuarios
- `olap.dim_date` - Dimensión temporal
- `olap.dim_geolocation` - Dimensión geográfica
- `olap.dim_user_address` - Dimensión de direcciones
- `olap.fact_sales` - Tabla de hechos de ventas
- `olap.mv_*` - Vistas materializadas

---

### PARTE 2: Pipeline ETL

**Ubicación:** `PARTE 2 - Pipeline ETL/`

**Contenido:**
- ✅ Pipeline ETL unificado
- ✅ Extracción desde FakeStore API
- ✅ Transformación y validación de datos
- ✅ Carga en esquemas OLTP y OLAP
- ✅ Retry logic y manejo de errores
- ✅ Logging detallado
- ✅ Patrones de diseño (Singleton, Strategy, Facade, Template Method)

**Archivos:**
- `etl_unified.py` - Pipeline ETL completo
- `README_ETL.md` - Documentación técnica

**Características:**
- Extrae datos de 3 endpoints: `/products`, `/users`, `/carts`
- Normaliza categorías y aplana estructuras JSON
- Valida integridad referencial y rangos de datos
- Carga en ambos esquemas simultáneamente
- Ejecución en ~2-4 segundos

**Uso:**
```bash
# Cargar ambos esquemas
python "PARTE 2 - Pipeline ETL/etl_unified.py"

# Solo OLTP
python "PARTE 2 - Pipeline ETL/etl_unified.py" --oltp-only

# Solo OLAP
python "PARTE 2 - Pipeline ETL/etl_unified.py" --olap-only
```

---

### PARTE 3: Análisis y Optimización SQL

**Ubicación:** `PARTE 3 - Analisis y Optimizacion SQL/`

**Contenido:**
- ✅ Análisis de query problemático
- ✅ Identificación de 6 problemas de performance
- ✅ Propuesta de índices
- ✅ Query optimizado
- ✅ Vista materializada
- ✅ Comparación de performance (9x más rápido)

**Archivos:**
- `parte3_optimizacion_sql.md` - Análisis completo
- `query_original.sql` - Query sin optimizar
- `query_indices.sql` - Índices propuestos
- `query_mv.sql` - Vista materializada

---

## 🛠️ Tecnologías

### Backend
- **Python 3.8+** - Lenguaje de programación
- **requests** - Cliente HTTP para API
- **psycopg2** - Driver PostgreSQL
- **python-dotenv** - Gestión de variables de entorno

### Base de Datos
- **PostgreSQL 18** - Base de datos relacional
- **Docker** y **Docker Compose** - Containerización

### API
- **FakeStore API** - Fuente de datos de prueba

---

## 📊 Queries Analíticos Disponibles

El archivo `queries_analiticos_olap.sql` incluye queries para:

### 1. Ventas y Revenue
### 2. Comportamiento de Usuarios
### 3. Performance de Productos
### 4. Análisis Geográfico

---

## 🧪 Testing

### Verificar Datos Cargados

```bash
# Contar registros en OLTP
docker exec -it ecommerce_postgres psql -U postgres -d ecommerce -c "
SELECT 
  'products' as table, COUNT(*) FROM oltp.products
UNION ALL
SELECT 'users', COUNT(*) FROM oltp.users
UNION ALL
SELECT 'carts', COUNT(*) FROM oltp.carts
UNION ALL
SELECT 'cart_items', COUNT(*) FROM oltp.cart_items;
"

# Contar registros en OLAP
docker exec -it ecommerce_postgres psql -U postgres -d ecommerce -c "
SELECT 
  'dim_product' as table, COUNT(*) FROM olap.dim_product
UNION ALL
SELECT 'dim_user', COUNT(*) FROM olap.dim_user
UNION ALL
SELECT 'fact_sales', COUNT(*) FROM olap.fact_sales;
"
```

### Ejecutar Query de Prueba

```bash
docker exec -it ecommerce_postgres psql -U postgres -d ecommerce -c "
SELECT 
  p.category,
  COUNT(*) as products,
  SUM(fs.total_amount) as revenue
FROM olap.fact_sales fs
JOIN olap.dim_product p ON fs.product_id = p.product_id
GROUP BY p.category
ORDER BY revenue DESC;
"
```

---

## 📈 Performance

### Métricas del ETL
- Extracción: ~1-2 segundos
- Transformación: ~0.5 segundos
- Carga OLTP: ~0.5 segundos
- Carga OLAP: ~0.5 segundos
- **Total: ~2-4 segundos**

### Datos Procesados
- 20 productos
- 10 usuarios
- 7 carritos
- 14 cart items
- 14 registros de ventas

---

## 🎓 Patrones de Diseño Implementados

- **Singleton**: APIExtractor (única instancia)
- **Strategy**: DataLoader (OLTP/OLAP intercambiables)
- **Template Method**: Ejecución de queries con manejo de errores
- **Facade**: ETLOrchestrator (interfaz simplificada)

---

## 📝 Principios SOLID

- **S**ingle Responsibility: Cada clase tiene una responsabilidad
- **O**pen/Closed: Abierto para extensión, cerrado para modificación
- **L**iskov Substitution: Loaders son intercambiables
- **I**nterface Segregation: Interfaces mínimas y específicas
- **D**ependency Inversion: Dependencia de abstracciones

---

## 📄 Licencia

Este proyecto es parte de un challenge técnico para demostración de habilidades en:
- Diseño de Data Warehouse
- Desarrollo de pipelines ETL
- Optimización de bases de datos
- Análisis de datos

---

## 👤 Autor

Facundo Docampo

---

## 🙏 Agradecimientos

- **Disbyte** por darme la posibilidad de validar mi conocimiento con este challenge
- **Camila Castellani** por contactarme con **Disbyte**
- **FakeStore API** por proveer datos de prueba
- **PostgreSQL** por la excelente base de datos
- **Docker** por simplificar el deployment

---

## 📞 Soporte

Para preguntas o issues:
. Revisar la documentación en cada carpeta
