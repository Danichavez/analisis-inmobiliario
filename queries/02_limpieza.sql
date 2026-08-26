-- ============================================================
-- 02. LIMPIEZA Y PREPARACIÓN
-- Objetivo: Filtrar registros inválidos, crear vista limpia
-- Técnicas: CASE, COALESCE, WHERE compuesto, CREATE VIEW
-- ============================================================

-- ---------------------------------------------------------
-- 2.1 Identificar outliers de precio
-- Pregunta: ¿Qué registros tienen precios que no hacen sentido?
-- ---------------------------------------------------------
SELECT
    'precio_cero_o_null' AS problema,
    COUNT(*) AS registros
FROM read_csv_auto('data/realtor-data.zip.csv')
WHERE price IS NULL OR price <= 0

UNION ALL

SELECT
    'precio_extremo_bajo (<10K)' AS problema,
    COUNT(*) AS registros
FROM read_csv_auto('data/realtor-data.zip.csv')
WHERE price > 0 AND price < 10000

UNION ALL

SELECT
    'precio_extremo_alto (>50M)' AS problema,
    COUNT(*) AS registros
FROM read_csv_auto('data/realtor-data.zip.csv')
WHERE price > 50000000

UNION ALL

SELECT
    'house_size_cero_o_null' AS problema,
    COUNT(*) AS registros
FROM read_csv_auto('data/realtor-data.zip.csv')
WHERE house_size IS NULL OR house_size <= 0

UNION ALL

SELECT
    'bed_invalido (0 o >15)' AS problema,
    COUNT(*) AS registros
FROM read_csv_auto('data/realtor-data.zip.csv')
WHERE bed IS NULL OR bed <= 0 OR bed > 15;

-- ---------------------------------------------------------
-- 2.2 Crear vista limpia (excluir basura)
-- Criterios de exclusión:
--   - Sin precio o precio <= 0
--   - Precio > $50M (probablemente terrenos comerciales o errores)
--   - Sin estado o ciudad
--   - Dormitorios > 15 (datos basura)
-- ---------------------------------------------------------
CREATE OR REPLACE VIEW propiedades_limpias AS
SELECT
    status,
    price,
    bed,
    bath,
    acre_lot,
    city,
    state,
    zip_code,
    house_size,
    TRY_CAST(prev_sold_date AS DATE) AS prev_sold_date,
    -- Columnas calculadas
    CASE
        WHEN house_size > 0 THEN ROUND(price / house_size, 2)
        ELSE NULL
    END AS precio_por_sqft,
    CASE
        WHEN price < 100000 THEN 'Económico (<100K)'
        WHEN price < 300000 THEN 'Medio (100K-300K)'
        WHEN price < 600000 THEN 'Medio-Alto (300K-600K)'
        WHEN price < 1000000 THEN 'Alto (600K-1M)'
        ELSE 'Lujo (>1M)'
    END AS segmento_precio,
    CASE
        WHEN bed <= 2 THEN 'Pequeña (1-2 bed)'
        WHEN bed <= 4 THEN 'Mediana (3-4 bed)'
        ELSE 'Grande (5+ bed)'
    END AS tamano_propiedad
FROM read_csv_auto('data/realtor-data.zip.csv')
WHERE price IS NOT NULL
  AND price > 10000
  AND price < 50000000
  AND state IS NOT NULL
  AND city IS NOT NULL
  AND (bed IS NULL OR bed <= 15);

-- ---------------------------------------------------------
-- 2.3 Verificar la vista limpia
-- ---------------------------------------------------------
SELECT
    COUNT(*) AS total_limpio,
    (SELECT COUNT(*) FROM read_csv_auto('data/realtor-data.zip.csv')) AS total_original,
    ROUND(COUNT(*) * 100.0 / (SELECT COUNT(*) FROM read_csv_auto('data/realtor-data.zip.csv')), 1) AS pct_retenido
FROM propiedades_limpias;

-- ---------------------------------------------------------
-- 2.4 Distribución por segmento de precio (verificación)
-- ---------------------------------------------------------
SELECT
    segmento_precio,
    COUNT(*) AS propiedades,
    ROUND(COUNT(*) * 100.0 / SUM(COUNT(*)) OVER(), 1) AS pct,
    ROUND(AVG(precio_por_sqft), 0) AS avg_precio_sqft
FROM propiedades_limpias
GROUP BY segmento_precio
ORDER BY MIN(price);
