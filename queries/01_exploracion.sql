-- ============================================================
-- 01. EXPLORACIÓN DEL DATASET
-- Objetivo: Entender qué tenemos, calidad, volumen, distribución
-- Técnicas: COUNT, DISTINCT, agregaciones básicas, NULLs
-- ============================================================

-- Ruta relativa al CSV (ajustar si es necesario)
-- Ejecutar desde la carpeta portafolio/analisis-inmobiliario/

-- ---------------------------------------------------------
-- 1.1 Vista rápida: primeras filas y estructura
-- ---------------------------------------------------------
SELECT *
FROM read_csv_auto('data/realtor-data.zip.csv')
LIMIT 10;

-- ---------------------------------------------------------
-- 1.2 Conteo total de registros
-- ---------------------------------------------------------
SELECT COUNT(*) AS total_registros
FROM read_csv_auto('data/realtor-data.zip.csv');

-- ---------------------------------------------------------
-- 1.3 Columnas y tipos inferidos
-- ---------------------------------------------------------
DESCRIBE SELECT *
FROM read_csv_auto('data/realtor-data.zip.csv');

-- ---------------------------------------------------------
-- 1.4 Valores nulos por columna
-- Pregunta: ¿Qué tan completo está el dataset?
-- ---------------------------------------------------------
SELECT
    COUNT(*) AS total,
    COUNT(*) - COUNT(price) AS nulls_price,
    COUNT(*) - COUNT(bed) AS nulls_bed,
    COUNT(*) - COUNT(bath) AS nulls_bath,
    COUNT(*) - COUNT(acre_lot) AS nulls_acre_lot,
    COUNT(*) - COUNT(city) AS nulls_city,
    COUNT(*) - COUNT(state) AS nulls_state,
    COUNT(*) - COUNT(zip_code) AS nulls_zip,
    COUNT(*) - COUNT(house_size) AS nulls_house_size,
    COUNT(*) - COUNT(prev_sold_date) AS nulls_prev_sold_date,
    -- Porcentaje de completitud
    ROUND(COUNT(price) * 100.0 / COUNT(*), 1) AS pct_price,
    ROUND(COUNT(house_size) * 100.0 / COUNT(*), 1) AS pct_house_size,
    ROUND(COUNT(prev_sold_date) * 100.0 / COUNT(*), 1) AS pct_prev_sold_date
FROM read_csv_auto('data/realtor-data.zip.csv');

-- ---------------------------------------------------------
-- 1.5 Distribución por estado (top 15)
-- Pregunta: ¿Qué estados tienen más propiedades listadas?
-- ---------------------------------------------------------
SELECT
    state,
    COUNT(*) AS propiedades,
    ROUND(COUNT(*) * 100.0 / SUM(COUNT(*)) OVER(), 1) AS pct_total
FROM read_csv_auto('data/realtor-data.zip.csv')
GROUP BY state
ORDER BY propiedades DESC
LIMIT 15;

-- ---------------------------------------------------------
-- 1.6 Distribución por status (for_sale, etc.)
-- ---------------------------------------------------------
SELECT
    status,
    COUNT(*) AS registros,
    ROUND(AVG(price), 0) AS precio_promedio
FROM read_csv_auto('data/realtor-data.zip.csv')
GROUP BY status
ORDER BY registros DESC;

-- ---------------------------------------------------------
-- 1.7 Estadísticas descriptivas de precio
-- Pregunta: ¿Cuál es el rango de precios? ¿Hay outliers?
-- ---------------------------------------------------------
SELECT
    COUNT(price) AS registros_con_precio,
    ROUND(MIN(price), 0) AS precio_min,
    ROUND(PERCENTILE_CONT(0.25) WITHIN GROUP (ORDER BY price), 0) AS q1,
    ROUND(MEDIAN(price), 0) AS mediana,
    ROUND(PERCENTILE_CONT(0.75) WITHIN GROUP (ORDER BY price), 0) AS q3,
    ROUND(MAX(price), 0) AS precio_max,
    ROUND(AVG(price), 0) AS promedio,
    ROUND(STDDEV(price), 0) AS desviacion_std
FROM read_csv_auto('data/realtor-data.zip.csv')
WHERE price IS NOT NULL AND price > 0;

-- ---------------------------------------------------------
-- 1.8 Distribución de dormitorios y baños
-- ---------------------------------------------------------
SELECT
    bed AS dormitorios,
    COUNT(*) AS propiedades,
    ROUND(MEDIAN(price), 0) AS precio_mediano
FROM read_csv_auto('data/realtor-data.zip.csv')
WHERE bed IS NOT NULL AND bed BETWEEN 1 AND 10
GROUP BY bed
ORDER BY bed;

-- ---------------------------------------------------------
-- 1.9 Rango de fechas (prev_sold_date)
-- Pregunta: ¿Qué período cubre el dataset?
-- ---------------------------------------------------------
SELECT
    MIN(prev_sold_date) AS fecha_mas_antigua,
    MAX(prev_sold_date) AS fecha_mas_reciente,
    COUNT(prev_sold_date) AS registros_con_fecha
FROM read_csv_auto('data/realtor-data.zip.csv')
WHERE prev_sold_date IS NOT NULL;
