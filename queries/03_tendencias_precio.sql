-- ============================================================
-- 03. TENDENCIAS DE PRECIO
-- Objetivo: Identificar cómo se comportan los precios por segmento,
--           tamaño, y evolución temporal
-- Técnicas: CTEs, Window Functions (RANK, LAG, NTILE, OVER)
-- ============================================================

-- Prerequisito: ejecutar 02_limpieza.sql primero (crea la vista)

-- ---------------------------------------------------------
-- 3.1 CTE: Ranking de estados por precio mediano
-- Pregunta: ¿Cuáles son los estados más caros y más baratos?
-- ---------------------------------------------------------
WITH ranking_estados AS (
    SELECT
        state,
        COUNT(*) AS propiedades,
        ROUND(MEDIAN(price), 0) AS precio_mediano,
        ROUND(AVG(price), 0) AS precio_promedio,
        ROUND(MEDIAN(precio_por_sqft), 0) AS mediana_precio_sqft
    FROM propiedades_limpias
    WHERE precio_por_sqft IS NOT NULL
    GROUP BY state
    HAVING COUNT(*) >= 100  -- solo estados con masa crítica
)
SELECT
    state,
    propiedades,
    precio_mediano,
    precio_promedio,
    mediana_precio_sqft,
    RANK() OVER (ORDER BY precio_mediano DESC) AS rank_precio,
    RANK() OVER (ORDER BY mediana_precio_sqft DESC) AS rank_precio_sqft
FROM ranking_estados
ORDER BY precio_mediano DESC;

-- ---------------------------------------------------------
-- 3.2 CTE + Window: Precio relativo al promedio del estado
-- Pregunta: ¿Qué ciudades están por encima/debajo de su estado?
-- ---------------------------------------------------------
WITH promedio_estado AS (
    SELECT
        state,
        ROUND(AVG(price), 0) AS avg_state_price,
        ROUND(MEDIAN(price), 0) AS median_state_price
    FROM propiedades_limpias
    GROUP BY state
),
ciudades AS (
    SELECT
        p.city,
        p.state,
        COUNT(*) AS propiedades,
        ROUND(MEDIAN(p.price), 0) AS precio_mediano_ciudad,
        pe.median_state_price
    FROM propiedades_limpias p
    JOIN promedio_estado pe ON p.state = pe.state
    GROUP BY p.city, p.state, pe.median_state_price
    HAVING COUNT(*) >= 50
)
SELECT
    city,
    state,
    propiedades,
    precio_mediano_ciudad,
    median_state_price,
    ROUND((precio_mediano_ciudad - median_state_price) * 100.0 / median_state_price, 1) AS pct_vs_estado,
    CASE
        WHEN precio_mediano_ciudad > median_state_price * 1.5 THEN 'Premium (+50%)'
        WHEN precio_mediano_ciudad > median_state_price * 1.2 THEN 'Sobre promedio (+20%)'
        WHEN precio_mediano_ciudad < median_state_price * 0.8 THEN 'Bajo promedio (-20%)'
        WHEN precio_mediano_ciudad < median_state_price * 0.5 THEN 'Económico (-50%)'
        ELSE 'En línea con estado'
    END AS clasificacion
FROM ciudades
ORDER BY pct_vs_estado DESC
LIMIT 30;

-- ---------------------------------------------------------
-- 3.3 Window Function: NTILE para cuartiles de precio por estado
-- Pregunta: ¿Cómo se distribuye el precio dentro de cada estado?
-- ---------------------------------------------------------
WITH propiedades_con_cuartil AS (
    SELECT
        state,
        city,
        price,
        house_size,
        precio_por_sqft,
        NTILE(4) OVER (PARTITION BY state ORDER BY price) AS cuartil_precio
    FROM propiedades_limpias
    WHERE state IN ('New York', 'California', 'Texas', 'Florida', 'Massachusetts')
)
SELECT
    state,
    cuartil_precio,
    COUNT(*) AS propiedades,
    ROUND(MIN(price), 0) AS precio_min,
    ROUND(MAX(price), 0) AS precio_max,
    ROUND(AVG(price), 0) AS precio_promedio,
    ROUND(AVG(house_size), 0) AS tamano_promedio_sqft
FROM propiedades_con_cuartil
GROUP BY state, cuartil_precio
ORDER BY state, cuartil_precio;

-- ---------------------------------------------------------
-- 3.4 CTE: Relación precio vs. tamaño (elasticidad)
-- Pregunta: ¿Pagar más = más espacio? ¿O solo mejor ubicación?
-- ---------------------------------------------------------
WITH segmentos AS (
    SELECT
        segmento_precio,
        state,
        ROUND(AVG(house_size), 0) AS avg_sqft,
        ROUND(AVG(price), 0) AS avg_price,
        ROUND(AVG(precio_por_sqft), 0) AS avg_precio_sqft,
        ROUND(AVG(bed), 1) AS avg_bed,
        COUNT(*) AS n
    FROM propiedades_limpias
    WHERE house_size IS NOT NULL AND house_size > 0
    GROUP BY segmento_precio, state
    HAVING COUNT(*) >= 30
)
SELECT
    state,
    segmento_precio,
    n,
    avg_sqft,
    avg_price,
    avg_precio_sqft,
    avg_bed,
    -- ¿El precio/sqft sube con el segmento? (premium por ubicación)
    ROUND(avg_precio_sqft * 1.0 /
        FIRST_VALUE(avg_precio_sqft) OVER (PARTITION BY state ORDER BY avg_price), 2
    ) AS ratio_vs_segmento_barato
FROM segmentos
ORDER BY state, avg_price;

-- ---------------------------------------------------------
-- 3.5 Evolución temporal (si hay datos de prev_sold_date)
-- Pregunta: ¿Los precios subieron respecto a ventas anteriores?
-- ---------------------------------------------------------
WITH ventas_por_anio AS (
    SELECT
        EXTRACT(YEAR FROM prev_sold_date) AS anio,
        COUNT(*) AS ventas,
        ROUND(MEDIAN(price), 0) AS precio_mediano,
        ROUND(AVG(price), 0) AS precio_promedio
    FROM propiedades_limpias
    WHERE prev_sold_date IS NOT NULL
      AND EXTRACT(YEAR FROM prev_sold_date) >= 2010
    GROUP BY EXTRACT(YEAR FROM prev_sold_date)
    HAVING COUNT(*) >= 50
)
SELECT
    anio,
    ventas,
    precio_mediano,
    precio_promedio,
    LAG(precio_mediano) OVER (ORDER BY anio) AS mediana_anio_anterior,
    ROUND(
        (precio_mediano - LAG(precio_mediano) OVER (ORDER BY anio)) * 100.0
        / LAG(precio_mediano) OVER (ORDER BY anio), 1
    ) AS variacion_pct_yoy
FROM ventas_por_anio
ORDER BY anio;
