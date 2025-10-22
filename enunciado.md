# Challenge: E-commerce Analytics Platform

## Contexto

FakeStore está migrando de una arquitectura monolítica a una plataforma de datos moderna. Necesitan construir un data warehouse que permita al equipo de BI analizar el comportamiento de compra, performance de productos y métricas de negocio.

### Datos de Prueba Proporcionados

```
api:
  base_url: "https://fakestoreapi.com"
  endpoints:
    products: "/products"
    carts: "/carts"
    users: "/users"
```

---

## PARTE 1 - Diseño Dimensional

### Objetivo

Diseño de un modelo dimensional para soportar análisis de:
- Ventas y revenue por producto/categoría/tiempo
- Comportamiento de usuarios (frecuencia de compra, etc.)
- Performance de productos (ratings, popularidad)
- Análisis geográfico de ventas

### Entregables

- Diagrama DER con el modelo dimensional
- DDL Scripts para PostgreSQL con:
  - Tabla de hechos
  - Dimensiones
  - Índices y constraints apropiados
  - Propón un modelo transaccional y otro orientado Warehousing

*Nota: Si bien el contexto indica warehousing, nos gustaría ver cómo cambiarías el enfoque para manejar una lógica transaccional.*

---

## PARTE 2: Pipeline ETL

### Objetivo

Construir un pipeline ETL en Python que:

1. **Extract**: Consumir los 3 endpoints de la API
2. **Transform**:
   - Normalizar categorías
   - Calcular métricas derivadas (total_amount, avg_rating)
   - Aplanar estructuras anidadas (address, rating)
   - Generar dimensión de tiempo desde las fechas
3. **Load**: Cargar a PostgreSQL
4. **Data Quality**: Implementar validaciones

### Requisitos Técnicos

- Usar requests para consumir APIs
- Implementar retry logic y manejo de errores
- Validaciones de calidad de datos:
  - Completitud (nulls críticos)
  - Integridad referencial (productos en órdenes existen)
  - Rangos válidos (precios > 0)
- Logging apropiado
- Configuración externalizada (config.yaml o .env)

---

## PARTE 3: Análisis y Optimización SQL

### Query Problemático

```sql
SELECT
  p.title,
  p.category,
  COUNT(DISTINCT c.user_id) as unique_buyers,
  SUM(ci.quantity * p.price) as revenue,
  AVG(p.rating_rate) as avg_rating
FROM products p
JOIN cart_items ci ON ci.product_id = p.id
JOIN carts c ON c.id = ci.cart_id
GROUP BY p.title, p.category
ORDER BY revenue DESC;
```

### Tareas

1. Identificar problemas de performance
2. Proponer índices y/o vistas materializadas
3. Reescribir el query optimizado
4. Documentar mejoras esperadas