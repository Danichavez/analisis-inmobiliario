-- ============================================================
-- 04. ANÁLISIS GEOGRÁFICO
-- Objetivo: Identificar patrones de valor por ubicación,
--           mercados calientes y oportunidades
-- Técnicas: Subconsultas correlacionadas, HAVING, EXISTS
-- ============================================================

-- Prerequisito: ejecutar 02_limpieza.sql primero

-- ---------------------------------------------------------
-- 4.1 Subconsulta: Ciudades más caras que el promedio nacional
-- Pregunta: ¿Qué ciudades tienen precio mediano sobre el nacional?
-- ---------------------------------------------------------
SELECT
    city,
    state,
    COUNT(*) AS propiedades,
    ROUND(MEDIAN(price), 0) AS precio_mediano,
    ROUND(MEDIAN(precio_por_sqft), 0) AS precio_sqft_mediano
FROM propiedades_limpias
GROUP BY city, state
HAVING COUNT(*) >= 50
   AND MEDIAN(price) > (
       SELECT MEDIAN(price)
       FROM propiedades_limpias
   )
ORDER BY precio_mediano DESC
LIMIT 25;

-- ---------------------------------------------------------
-- 4.2 Subconsulta correlacionada: Propiedades "ganga" por estado
-- Pregunta: ¿Qué propiedades cuestan <50% de la mediana de su estado?
-- ---------------------------------------------------------
SELECT
    p.state,
    p.city,
    p.price,
    p.bed,
    p.bath,
    p.house_size,
    p.precio_por_sqft,
    sub.mediana_estado,
    ROUND(p.price * 100.0 / sub.mediana_estado, 1) AS pct_de_mediana
FROM propiedades_limpias p
INNER JOIN (
    SELECT state, MEDIAN(price) AS mediana_estado
    FROM propiedades_limpias
    GROUP BY state
) sub ON p.state = sub.state
WHERE p.price < sub.mediana_estado * 0.5
  AND p.house_size > 800  -- no micro-propiedades
  AND p.bed >= 2
ORDER BY pct_de_mediana ASC
LIMIT 30;

-- ---------------------------------------------------------
-- 4.3 Densidad de mercado: propiedades por zip code
-- Pregunta: ¿Dónde hay más oferta? (mercados saturados vs. escasos)
-- ---------------------------------------------------------
WITH zip_stats AS (
    SELECT
        zip_code,
        city,
        state,
        COUNT(*) AS propiedades,
        ROUND(MEDIAN(price), 0) AS precio_mediano,
        ROUND(AVG(precio_por_sqft), 0) AS avg_precio_sqft,
        ROUND(STDDEV(price), 0) AS volatilidad_precio
    FROM propiedades_limpias
    WHERE zip_code IS NOT NULL
    GROUP BY zip_code, city, state
    HAVING COUNT(*) >= 20
)
SELECT
    zip_code,
    city,
    state,
    propiedades,
    precio_mediano,
    avg_precio_sqft,
    volatilidad_precio,
    ROUND(volatilidad_precio * 100.0 / precio_mediano, 1) AS coef_variacion_pct,
    CASE
        WHEN propiedades > 200 THEN 'Saturado'
        WHEN propiedades > 100 THEN 'Activo'
        WHEN propiedades > 50 THEN 'Moderado'
        ELSE 'Bajo movimiento'
    END AS nivel_actividad
FROM zip_stats
ORDER BY propiedades DESC
LIMIT 30;

-- ---------------------------------------------------------
-- 4.4 Mercados de alto valor con baja volatilidad (estables)
-- Pregunta: ¿Dónde hay precios altos Y consistentes? (inversión segura)
-- ---------------------------------------------------------
WITH metricas_ciudad AS (
    SELECT
        city,
        state,
        COUNT(*) AS n,
        ROUND(MEDIAN(price), 0) AS mediana_precio,
        ROUND(AVG(precio_por_sqft), 0) AS avg_sqft_price,
        ROUND(STDDEV(price) / AVG(price) * 100, 1) AS coef_variacion
    FROM propiedades_limpias
    WHERE precio_por_sqft IS NOT NULL
    GROUP BY city, state
    HAVING COUNT(*) >= 30
)
SELECT
    city,
    state,
    n AS propiedades,
    mediana_precio,
    avg_sqft_price,
    coef_variacion,
    'Estable + Caro' AS perfil
FROM metricas_ciudad
WHERE mediana_precio > (SELECT MEDIAN(price) FROM propiedades_limpias)
  AND coef_variacion < 80  -- baja dispersión relativa
ORDER BY mediana_precio DESC
LIMIT 20;

-- ---------------------------------------------------------
-- 4.5 Comparativa entre estados: precio/sqft normalizado
-- Pregunta: ¿Dónde rinde más cada dólar invertido?
-- ---------------------------------------------------------
WITH estado_metricas AS (
    SELECT
        state,
        COUNT(*) AS propiedades,
        ROUND(MEDIAN(price), 0) AS mediana_precio,
        ROUND(MEDIAN(house_size), 0) AS mediana_sqft,
        ROUND(MEDIAN(precio_por_sqft), 0) AS mediana_precio_sqft,
        ROUND(MEDIAN(acre_lot), 2) AS mediana_terreno_acres
    FROM propiedades_limpias
    WHERE house_size > 0 AND precio_por_sqft IS NOT NULL
    GROUP BY state
    HAVING COUNT(*) >= 100
)
SELECT
    state,
    propiedades,
    mediana_precio,
    mediana_sqft,
    mediana_precio_sqft,
    mediana_terreno_acres,
    -- Índice de valor: sqft que compras por cada $100K
    ROUND(100000.0 / mediana_precio_sqft, 0) AS sqft_por_100k,
    RANK() OVER (ORDER BY mediana_precio_sqft ASC) AS rank_mas_barato
FROM estado_metricas
ORDER BY mediana_precio_sqft ASC;

-- ---------------------------------------------------------
-- 4.6 Estados con mayor spread de precios (oportunidad)
-- Pregunta: ¿Dónde hay más diferencia entre lo barato y lo caro?
--           (mercados con segmentación fuerte)
-- ---------------------------------------------------------
SELECT
    state,
    COUNT(*) AS propiedades,
    ROUND(PERCENTILE_CONT(0.10) WITHIN GROUP (ORDER BY price), 0) AS p10,
    ROUND(PERCENTILE_CONT(0.50) WITHIN GROUP (ORDER BY price), 0) AS p50,
    ROUND(PERCENTILE_CONT(0.90) WITHIN GROUP (ORDER BY price), 0) AS p90,
    ROUND(
        (PERCENTILE_CONT(0.90) WITHIN GROUP (ORDER BY price) -
         PERCENTILE_CONT(0.10) WITHIN GROUP (ORDER BY price)) /
        PERCENTILE_CONT(0.50) WITHIN GROUP (ORDER BY price) * 100, 0
    ) AS spread_pct
FROM propiedades_limpias
GROUP BY state
HAVING COUNT(*) >= 200
ORDER BY spread_pct DESC
LIMIT 15;
