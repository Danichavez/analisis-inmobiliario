"""
Extrae datos clave del dataset para el dashboard HTML.
Ejecutar desde portafolio/analisis-inmobiliario/
"""
import duckdb
import json

con = duckdb.connect()

# Leer el CSV
csv = "data/realtor-data.zip.csv"

# 1. Total registros
total = con.sql(f"SELECT COUNT(*) FROM read_csv_auto('{csv}')").fetchone()[0]
print(f"Total registros: {total:,}")

# 2. Precio mediano nacional
mediana = con.sql(f"SELECT ROUND(MEDIAN(price),0) FROM read_csv_auto('{csv}') WHERE price > 10000 AND price < 50000000").fetchone()[0]
print(f"Precio mediano: ${mediana:,.0f}")

# 3. Top 10 estados por precio mediano
print("\n--- Top 10 estados más caros ---")
top_estados = con.sql(f"""
    SELECT state, 
           COUNT(*) as n,
           ROUND(MEDIAN(price),0) as mediana,
           ROUND(AVG(price),0) as promedio
    FROM read_csv_auto('{csv}')
    WHERE price > 10000 AND price < 50000000 AND state IS NOT NULL
    GROUP BY state HAVING COUNT(*) >= 100
    ORDER BY mediana DESC LIMIT 10
""").fetchall()
for row in top_estados:
    print(f"  {row[0]}: ${row[2]:,.0f} (n={row[1]:,})")

# 4. Top 10 estados más baratos
print("\n--- Top 10 estados más baratos ---")
bottom_estados = con.sql(f"""
    SELECT state, 
           COUNT(*) as n,
           ROUND(MEDIAN(price),0) as mediana
    FROM read_csv_auto('{csv}')
    WHERE price > 10000 AND price < 50000000 AND state IS NOT NULL
    GROUP BY state HAVING COUNT(*) >= 100
    ORDER BY mediana ASC LIMIT 10
""").fetchall()
for row in bottom_estados:
    print(f"  {row[0]}: ${row[2]:,.0f} (n={row[1]:,})")

# 5. Distribución por segmento de precio
print("\n--- Segmentos de precio ---")
segmentos = con.sql(f"""
    SELECT 
        CASE
            WHEN price < 100000 THEN '< $100K'
            WHEN price < 300000 THEN '$100K - $300K'
            WHEN price < 600000 THEN '$300K - $600K'
            WHEN price < 1000000 THEN '$600K - $1M'
            ELSE '> $1M'
        END as segmento,
        COUNT(*) as n,
        ROUND(COUNT(*) * 100.0 / SUM(COUNT(*)) OVER(), 1) as pct
    FROM read_csv_auto('{csv}')
    WHERE price > 10000 AND price < 50000000
    GROUP BY segmento
    ORDER BY MIN(price)
""").fetchall()
for row in segmentos:
    print(f"  {row[0]}: {row[1]:,} ({row[2]}%)")

# 6. Precio por sqft por estado (top 10)
print("\n--- Precio/sqft top 10 ---")
sqft = con.sql(f"""
    SELECT state,
           ROUND(MEDIAN(price / house_size), 0) as mediana_sqft,
           ROUND(MEDIAN(house_size), 0) as mediana_tamano
    FROM read_csv_auto('{csv}')
    WHERE price > 10000 AND price < 50000000 
      AND house_size > 0 AND state IS NOT NULL
    GROUP BY state HAVING COUNT(*) >= 100
    ORDER BY mediana_sqft DESC LIMIT 10
""").fetchall()
for row in sqft:
    print(f"  {row[0]}: ${row[1]:,.0f}/sqft (mediana {row[2]:,.0f} sqft)")

# 7. Estadísticas generales
stats = con.sql(f"""
    SELECT
        COUNT(*) as total,
        COUNT(DISTINCT state) as estados,
        COUNT(DISTINCT city) as ciudades,
        ROUND(AVG(price), 0) as avg_price,
        ROUND(MEDIAN(price), 0) as median_price,
        ROUND(AVG(bed), 1) as avg_bed,
        ROUND(AVG(bath), 1) as avg_bath,
        ROUND(AVG(house_size), 0) as avg_size
    FROM read_csv_auto('{csv}')
    WHERE price > 10000 AND price < 50000000
""").fetchone()
print(f"\n--- Resumen ---")
print(f"  Propiedades válidas: {stats[0]:,}")
print(f"  Estados: {stats[1]}")
print(f"  Ciudades: {stats[2]:,}")
print(f"  Precio promedio: ${stats[3]:,.0f}")
print(f"  Precio mediano: ${stats[4]:,.0f}")
print(f"  Dormitorios promedio: {stats[5]}")
print(f"  Baños promedio: {stats[6]}")
print(f"  Tamaño promedio: {stats[7]:,.0f} sqft")

print("\n✓ Datos extraídos. Usa estos valores para el dashboard.")
