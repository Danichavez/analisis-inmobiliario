-- ============================================================
-- 05. SEGMENTACIÓN AVANZADA
-- Objetivo: Identificar patrones cruzados, clusters de valor,
--           y oportunidades de inversión
-- Técnicas: CTEs anidados, NTILE, CASE avanzado, subconsultas
--           múltiples, window functions combinadas
-- ============================================================

-- Prerequisito: ejecutar 02_limpieza.sql primero

-- ---------------------------------------------------------
-- 5.1 CTE anidado: Score de valor (precio bajo + buen tamaño)
-- Pregunta: ¿Qué propiedades tienen mejor relación valor/espacio?
-- ---------------------------------------------------------
WITH metricas_base AS (
    -- Paso 1: calcular percentiles por estado
    SELECT
        state,
        city,
        price,
        house_size,
        bed,
        bath,
        precio_por_sqft,
        NTILE(10) OVER (PARTITION BY state ORDER BY precio_por_sqft) AS decil_precio_sqft,
        NTILE(10) OVER (PARTITION BY state ORDER BY house_size DESC) AS decil_tamano
    FROM propiedades_limpias
    WHERE precio_por_sqft IS NOT NULL
      AND house_size > 0
),
scoring AS (
    -- Paso 2: propiedades en decil bajo de precio Y alto de tamaño
    SELECT
        *,
        (11 - decil_precio_sqft) + decil_tamano AS score_valor
        -- Score máximo = 20 (precio más bajo + tamaño más grande del estado)
    FROM metricas_base
)
SELECT
    state,
    city,
    price,
    house_size,
    bed,
    bath,
    precio_por_sqft,
    score_valor,
    RANK() OVER (PARTITION BY state ORDER BY score_valor DESC) AS rank_en_estado
FROM scoring
WHERE score_valor >= 16  -- top value: barato y grande
ORDER BY state, score_valor DESC
LIMIT 50;

-- ---------------------------------------------------------
-- 5.2 Análisis de clusters: tipo de mercado por ciudad
-- Pregunta: ¿Qué perfil tiene cada ciudad?
-- ---------------------------------------------------------
WITH ciudad_perfil AS (
    SELECT
        city,
        state,
        COUNT(*) AS n,
        ROUND(MEDIAN(price), 0) AS mediana_precio,
        ROUND(MEDIAN(precio_por_sqft), 0) AS mediana_sqft,
        ROUND(MEDIAN(house_size), 0) AS mediana_tamano,
        ROUND(MEDIAN(bed), 0) AS mediana_bed,
        ROUND(MEDIAN(acre_lot), 2) AS mediana_terreno
    FROM propiedades_limpias
    WHERE precio_por_sqft IS NOT NULL
    GROUP BY city, state
    HAVING COUNT(*) >= 30
),
clasificacion AS (
    SELECT
        *,
        CASE
            WHEN mediana_precio > 800000 AND mediana_sqft > 400
                THEN 'Lujo urbano'
            WHEN mediana_precio > 500000 AND mediana_terreno > 0.5
                THEN 'Suburbano premium'
            WHEN mediana_precio BETWEEN 200000 AND 500000 AND mediana_tamano > 1500
                THEN 'Familiar clase media'
            WHEN mediana_precio < 200000 AND mediana_tamano > 1200
                THEN 'Valor por dinero'
            WHEN mediana_precio < 150000
                THEN 'Económico'
            ELSE 'Mixto'
        END AS cluster_mercado
    FROM ciudad_perfil
)
SELECT
    cluster_mercado,
    COUNT(*) AS ciudades,
    ROUND(AVG(mediana_precio), 0) AS avg_precio,
    ROUND(AVG(mediana_sqft), 0) AS avg_precio_sqft,
    ROUND(AVG(mediana_tamano), 0) AS avg_tamano,
    STRING_AGG(DISTINCT state, ', ' ORDER BY state) AS estados_representados
FROM clasificacion
GROUP BY cluster_mercado
ORDER BY avg_precio DESC;

-- ---------------------------------------------------------
-- 5.3 Oportunidad: ciudades emergentes (bajo precio, alta oferta)
-- Pregunta: ¿Dónde hay mucha oferta barata? (señal de mercado emergente)
-- ---------------------------------------------------------
WITH nacional AS (
    SELECT
        MEDIAN(price) AS mediana_nacional,
        MEDIAN(precio_por_sqft) AS sqft_nacional
    FROM propiedades_limpias
    WHERE precio_por_sqft IS NOT NULL
)
SELECT
    p.city,
    p.state,
    COUNT(*) AS propiedades,
    ROUND(MEDIAN(p.price), 0) AS mediana_precio,
    ROUND(MEDIAN(p.precio_por_sqft), 0) AS mediana_sqft,
    ROUND(MEDIAN(p.house_size), 0) AS tamano_mediano,
    ROUND(MEDIAN(p.price) * 100.0 / n.mediana_nacional, 1) AS pct_vs_nacional,
    ROUND(MEDIAN(p.precio_por_sqft) * 100.0 / n.sqft_nacional, 1) AS pct_sqft_vs_nacional
FROM propiedades_limpias p
CROSS JOIN nacional n
WHERE p.precio_por_sqft IS NOT NULL
GROUP BY p.city, p.state, n.mediana_nacional, n.sqft_nacional
HAVING COUNT(*) >= 50
   AND MEDIAN(p.price) < n.mediana_nacional * 0.6     -- 40%+ más barato que nacional
   AND MEDIAN(p.house_size) > 1200                     -- propiedades de buen tamaño
ORDER BY propiedades DESC
LIMIT 20;

-- ---------------------------------------------------------
-- 5.4 Premium analysis: ¿Qué hace cara una propiedad?
-- Pregunta: En el top 10% de precio, ¿qué las diferencia?
-- ---------------------------------------------------------
WITH propiedades_ranked AS (
    SELECT
        *,
        NTILE(10) OVER (ORDER BY price) AS decil_precio
    FROM propiedades_limpias
    WHERE house_size > 0 AND precio_por_sqft IS NOT NULL
)
SELECT
    CASE
        WHEN decil_precio = 10 THEN 'Top 10% (más caro)'
        WHEN decil_precio = 1 THEN 'Bottom 10% (más barato)'
        WHEN decil_precio BETWEEN 4 AND 6 THEN 'Medio (40-60%)'
        ELSE NULL
    END AS segmento,
    COUNT(*) AS propiedades,
    ROUND(AVG(price), 0) AS avg_precio,
    ROUND(AVG(house_size), 0) AS avg_sqft,
    ROUND(AVG(bed), 1) AS avg_bed,
    ROUND(AVG(bath), 1) AS avg_bath,
    ROUND(AVG(acre_lot), 2) AS avg_terreno,
    ROUND(AVG(precio_por_sqft), 0) AS avg_precio_sqft
FROM propiedades_ranked
WHERE decil_precio IN (1, 4, 5, 6, 10)
GROUP BY CASE
        WHEN decil_precio = 10 THEN 'Top 10% (más caro)'
        WHEN decil_precio = 1 THEN 'Bottom 10% (más barato)'
        WHEN decil_precio BETWEEN 4 AND 6 THEN 'Medio (40-60%)'
        ELSE NULL
    END
ORDER BY avg_precio DESC;

-- ---------------------------------------------------------
-- 5.5 Comparativa final: estados para invertir
-- Score compuesto: precio accesible + buen tamaño + mercado activo
-- ---------------------------------------------------------
WITH estado_score AS (
    SELECT
        state,
        COUNT(*) AS oferta,
        ROUND(MEDIAN(price), 0) AS mediana_precio,
        ROUND(MEDIAN(precio_por_sqft), 0) AS mediana_precio_sqft,
        ROUND(MEDIAN(house_size), 0) AS mediana_tamano,
        ROUND(MEDIAN(acre_lot), 2) AS mediana_terreno,
        -- Normalizar cada métrica a score 1-10
        NTILE(10) OVER (ORDER BY MEDIAN(precio_por_sqft) ASC) AS score_precio,     -- menor = mejor
        NTILE(10) OVER (ORDER BY MEDIAN(house_size) DESC) AS score_tamano,          -- mayor = mejor
        NTILE(10) OVER (ORDER BY COUNT(*) DESC) AS score_oferta                     -- más oferta = mejor
    FROM propiedades_limpias
    WHERE precio_por_sqft IS NOT NULL AND house_size > 0
    GROUP BY state
    HAVING COUNT(*) >= 100
)
SELECT
    state,
    oferta,
    mediana_precio,
    mediana_precio_sqft,
    mediana_tamano,
    mediana_terreno,
    score_precio,
    score_tamano,
    score_oferta,
    (score_precio + score_tamano + score_oferta) AS score_total,
    RANK() OVER (ORDER BY (score_precio + score_tamano + score_oferta) DESC) AS rank_inversion
FROM estado_score
ORDER BY score_total DESC;
