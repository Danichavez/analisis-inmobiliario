# Análisis de Mercado Inmobiliario USA — SQL con DuckDB

## Objetivo

Analizar tendencias de precios y comportamiento geográfico del mercado inmobiliario
de Estados Unidos usando SQL avanzado (CTEs, subconsultas, window functions).

## Dataset

- **Fuente:** [USA Real Estate Dataset — Kaggle](https://www.kaggle.com/datasets/ahmedshahriarsakib/usa-real-estate-dataset)
- **Registros:** ~200K+ propiedades en venta
- **Columnas:** status, price, bed, bath, acre_lot, city, state, zip_code, house_size, prev_sold_date

## Stack

- **Motor:** DuckDB (analítico, local, sin servidor)
- **Lenguaje:** SQL puro (CTEs, window functions, subconsultas correlacionadas)

## Setup

### 1. Instalar DuckDB CLI

```powershell
# Opción A: con pip
pip install duckdb

# Opción B: descargar CLI directo
# https://duckdb.org/docs/installation/ → Windows → CLI
```

### 2. Ejecutar queries

```powershell
# Abrir DuckDB en modo interactivo
duckdb

# O ejecutar un archivo .sql
duckdb < queries/01_exploracion.sql
```

### 3. Desde Python (alternativa)

```python
import duckdb
con = duckdb.connect()
result = con.sql(open('queries/01_exploracion.sql').read())
result.show()
```

## Estructura de queries

| # | Archivo | Técnica | Pregunta |
|---|---------|---------|----------|
| 01 | exploracion.sql | COUNT, DISTINCT, NULLs | ¿Qué tenemos? ¿Calidad? |
| 02 | limpieza.sql | CASE, COALESCE, VIEW | ¿Qué descartamos? |
| 03 | tendencias_precio.sql | CTEs, Window Functions | ¿Cómo se mueven los precios? |
| 04 | analisis_geografico.sql | Subconsultas, HAVING | ¿Dónde está el valor? |
| 05 | segmentacion_avanzada.sql | CTEs anidados, NTILE | ¿Qué segmento rinde más? |

## Autor

Daniela Chávez — Data Architect | [arqdata.cl](https://arqdata.cl)
