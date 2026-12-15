-- =====================================================================
-- 01d_diagnostico_calidad.sql  -  DIAGNÓSTICO DE CALIDAD (solo lectura, no cambia nada)
-- Ejecutar después de 01b (tramites_raw cargada) y 01c (funciones fn_*).
-- Guardar los resultados (captura o copia) como evidencia en informe/diagnostico_calidad.md
-- Los números entre paréntesis son los que da el enunciado: si no coinciden, REVISAR.
-- =====================================================================

-- 1. COMPLETITUD: cuántas celdas vacías tiene cada columna
SELECT 'titulo' AS columna, SUM(titulo IS NULL OR TRIM(titulo) = '') AS vacias, ROUND(100 * SUM(titulo IS NULL OR TRIM(titulo) = '') / COUNT(*), 1) AS pct_vacias FROM tramites_raw
UNION ALL
SELECT 'institucion' AS columna, SUM(institucion IS NULL OR TRIM(institucion) = '') AS vacias, ROUND(100 * SUM(institucion IS NULL OR TRIM(institucion) = '') / COUNT(*), 1) AS pct_vacias FROM tramites_raw
UNION ALL
SELECT 'descripcion' AS columna, SUM(descripcion IS NULL OR TRIM(descripcion) = '') AS vacias, ROUND(100 * SUM(descripcion IS NULL OR TRIM(descripcion) = '') / COUNT(*), 1) AS pct_vacias FROM tramites_raw
UNION ALL
SELECT 'contacto' AS columna, SUM(contacto IS NULL OR TRIM(contacto) = '') AS vacias, ROUND(100 * SUM(contacto IS NULL OR TRIM(contacto) = '') / COUNT(*), 1) AS pct_vacias FROM tramites_raw
UNION ALL
SELECT 'web' AS columna, SUM(web IS NULL OR TRIM(web) = '') AS vacias, ROUND(100 * SUM(web IS NULL OR TRIM(web) = '') / COUNT(*), 1) AS pct_vacias FROM tramites_raw
UNION ALL
SELECT 'es_presencial' AS columna, SUM(es_presencial IS NULL OR TRIM(es_presencial) = '') AS vacias, ROUND(100 * SUM(es_presencial IS NULL OR TRIM(es_presencial) = '') / COUNT(*), 1) AS pct_vacias FROM tramites_raw
UNION ALL
SELECT 'es_en_linea' AS columna, SUM(es_en_linea IS NULL OR TRIM(es_en_linea) = '') AS vacias, ROUND(100 * SUM(es_en_linea IS NULL OR TRIM(es_en_linea) = '') / COUNT(*), 1) AS pct_vacias FROM tramites_raw
UNION ALL
SELECT 'requisitos' AS columna, SUM(requisitos IS NULL OR TRIM(requisitos) = '') AS vacias, ROUND(100 * SUM(requisitos IS NULL OR TRIM(requisitos) = '') / COUNT(*), 1) AS pct_vacias FROM tramites_raw
UNION ALL
SELECT 'procedimiento' AS columna, SUM(procedimiento IS NULL OR TRIM(procedimiento) = '') AS vacias, ROUND(100 * SUM(procedimiento IS NULL OR TRIM(procedimiento) = '') / COUNT(*), 1) AS pct_vacias FROM tramites_raw
UNION ALL
SELECT 'num_ubicaciones' AS columna, SUM(num_ubicaciones IS NULL OR TRIM(num_ubicaciones) = '') AS vacias, ROUND(100 * SUM(num_ubicaciones IS NULL OR TRIM(num_ubicaciones) = '') / COUNT(*), 1) AS pct_vacias FROM tramites_raw
UNION ALL
SELECT 'ubicaciones' AS columna, SUM(ubicaciones IS NULL OR TRIM(ubicaciones) = '') AS vacias, ROUND(100 * SUM(ubicaciones IS NULL OR TRIM(ubicaciones) = '') / COUNT(*), 1) AS pct_vacias FROM tramites_raw
UNION ALL
SELECT 'info_adicional' AS columna, SUM(info_adicional IS NULL OR TRIM(info_adicional) = '') AS vacias, ROUND(100 * SUM(info_adicional IS NULL OR TRIM(info_adicional) = '') / COUNT(*), 1) AS pct_vacias FROM tramites_raw
UNION ALL
SELECT 'ultima_actualizacion' AS columna, SUM(ultima_actualizacion IS NULL OR TRIM(ultima_actualizacion) = '') AS vacias, ROUND(100 * SUM(ultima_actualizacion IS NULL OR TRIM(ultima_actualizacion) = '') / COUNT(*), 1) AS pct_vacias FROM tramites_raw
UNION ALL
SELECT 'observaciones' AS columna, SUM(observaciones IS NULL OR TRIM(observaciones) = '') AS vacias, ROUND(100 * SUM(observaciones IS NULL OR TRIM(observaciones) = '') / COUNT(*), 1) AS pct_vacias FROM tramites_raw
UNION ALL
SELECT 'costo_descripcion' AS columna, SUM(costo_descripcion IS NULL OR TRIM(costo_descripcion) = '') AS vacias, ROUND(100 * SUM(costo_descripcion IS NULL OR TRIM(costo_descripcion) = '') / COUNT(*), 1) AS pct_vacias FROM tramites_raw
UNION ALL
SELECT 'costo_montos' AS columna, SUM(costo_montos IS NULL OR TRIM(costo_montos) = '') AS vacias, ROUND(100 * SUM(costo_montos IS NULL OR TRIM(costo_montos) = '') / COUNT(*), 1) AS pct_vacias FROM tramites_raw
UNION ALL
SELECT 'costo_formas' AS columna, SUM(costo_formas IS NULL OR TRIM(costo_formas) = '') AS vacias, ROUND(100 * SUM(costo_formas IS NULL OR TRIM(costo_formas) = '') / COUNT(*), 1) AS pct_vacias FROM tramites_raw
UNION ALL
SELECT 'costo_conceptos' AS columna, SUM(costo_conceptos IS NULL OR TRIM(costo_conceptos) = '') AS vacias, ROUND(100 * SUM(costo_conceptos IS NULL OR TRIM(costo_conceptos) = '') / COUNT(*), 1) AS pct_vacias FROM tramites_raw
UNION ALL
SELECT 'costo_ctas_bancarias' AS columna, SUM(costo_ctas_bancarias IS NULL OR TRIM(costo_ctas_bancarias) = '') AS vacias, ROUND(100 * SUM(costo_ctas_bancarias IS NULL OR TRIM(costo_ctas_bancarias) = '') / COUNT(*), 1) AS pct_vacias FROM tramites_raw
UNION ALL
SELECT 'costo_bancos' AS columna, SUM(costo_bancos IS NULL OR TRIM(costo_bancos) = '') AS vacias, ROUND(100 * SUM(costo_bancos IS NULL OR TRIM(costo_bancos) = '') / COUNT(*), 1) AS pct_vacias FROM tramites_raw
UNION ALL
SELECT 'calificacion' AS columna, SUM(calificacion IS NULL OR TRIM(calificacion) = '') AS vacias, ROUND(100 * SUM(calificacion IS NULL OR TRIM(calificacion) = '') / COUNT(*), 1) AS pct_vacias FROM tramites_raw
UNION ALL
SELECT 'url' AS columna, SUM(url IS NULL OR TRIM(url) = '') AS vacias, ROUND(100 * SUM(url IS NULL OR TRIM(url) = '') / COUNT(*), 1) AS pct_vacias FROM tramites_raw
UNION ALL
SELECT 'categoria' AS columna, SUM(categoria IS NULL OR TRIM(categoria) = '') AS vacias, ROUND(100 * SUM(categoria IS NULL OR TRIM(categoria) = '') / COUNT(*), 1) AS pct_vacias FROM tramites_raw
UNION ALL
SELECT 'duracion' AS columna, SUM(duracion IS NULL OR TRIM(duracion) = '') AS vacias, ROUND(100 * SUM(duracion IS NULL OR TRIM(duracion) = '') / COUNT(*), 1) AS pct_vacias FROM tramites_raw
UNION ALL
SELECT 'marco_legal' AS columna, SUM(marco_legal IS NULL OR TRIM(marco_legal) = '') AS vacias, ROUND(100 * SUM(marco_legal IS NULL OR TRIM(marco_legal) = '') / COUNT(*), 1) AS pct_vacias FROM tramites_raw
UNION ALL
SELECT 'horarios_atencion' AS columna, SUM(horarios_atencion IS NULL OR TRIM(horarios_atencion) = '') AS vacias, ROUND(100 * SUM(horarios_atencion IS NULL OR TRIM(horarios_atencion) = '') / COUNT(*), 1) AS pct_vacias FROM tramites_raw
ORDER BY vacias DESC;

-- 2. TAMAÑO DEL CSV (1315 trámites, 125 instituciones, 11 categorías)
SELECT COUNT(*) AS filas,
       COUNT(DISTINCT institucion) AS instituciones_distintas,
       COUNT(DISTINCT categoria)   AS categorias_distintas
FROM tramites_raw;

-- 3. IDENTIFICADORES: id sacado de la url (debe haber tantos ids distintos como filas)
SELECT COUNT(*) AS filas,
       COUNT(DISTINCT REGEXP_SUBSTR(url, '[0-9]+(?=[^0-9]*$)')) AS ids_distintos,
       SUM(REGEXP_SUBSTR(url, '[0-9]+(?=[^0-9]*$)') IS NULL OR REGEXP_SUBSTR(url, '[0-9]+(?=[^0-9]*$)') = '') AS urls_sin_id
FROM tramites_raw;

-- 4. TÍTULOS REPETIDOS (tramite.titulo es UNIQUE; la comparación de MySQL ignora mayúsculas y tildes)
SELECT fn_limpiar(titulo) AS titulo, COUNT(*) AS veces
FROM tramites_raw GROUP BY fn_limpiar(titulo) HAVING COUNT(*) > 1 ORDER BY veces DESC;

-- 5. REGLAS DE marco_legal (306 y 153)
SELECT SUM(fn_limpiar(marco_legal) LIKE 'Ultima actualizacion%') AS ultima_actualizacion_a_NULL,
       SUM(fn_limpiar(marco_legal) LIKE 'Observaciones%')        AS observaciones_a_mover,
       SUM(fn_limpiar(marco_legal) IS NULL)                      AS marco_vacio
FROM tramites_raw;

-- 6. COSTOS: bloques "Concepto de pago:" que hay en total (cada uno será una fila de costo)
SELECT SUM((CHAR_LENGTH(costo_descripcion) - CHAR_LENGTH(REPLACE(costo_descripcion, 'Concepto de pago:', '')))
           DIV CHAR_LENGTH('Concepto de pago:')) AS bloques_de_costo,
       SUM(costo_descripcion IS NULL OR TRIM(costo_descripcion) = '') AS tramites_sin_costo
FROM tramites_raw;
-- (los costos sin monto = 116 y totalmente vacíos = 70 se miden en el REPORTE de 02_carga_datos.sql)

-- 7. UBICACIONES: bloques "Dirección:" que hay en total (cada uno será una oficina de un trámite)
SELECT SUM((CHAR_LENGTH(ubicaciones) - CHAR_LENGTH(REPLACE(ubicaciones, 'Dirección:', '')))
           DIV CHAR_LENGTH('Dirección:')) AS bloques_de_ubicacion,
       SUM(ubicaciones IS NULL OR TRIM(ubicaciones) = '') AS tramites_sin_ubicacion
FROM tramites_raw;

-- 8. DURACIÓN: cuántas se pueden interpretar y cuáles NO (hay que mirar estas últimas)
SELECT SUM(fn_duracion(duracion) IS NOT NULL) AS interpretables,
       SUM(fn_limpiar(duracion) IS NOT NULL AND fn_duracion(duracion) IS NULL) AS no_interpretables,
       SUM(fn_limpiar(duracion) IS NULL) AS vacias
FROM tramites_raw;
SELECT duracion, COUNT(*) AS veces FROM tramites_raw
WHERE fn_limpiar(duracion) IS NOT NULL AND fn_duracion(duracion) IS NULL
GROUP BY duracion ORDER BY veces DESC LIMIT 20;

-- 9. FORMATOS DE FECHA, CALIFICACIÓN Y BOOLEANOS
SELECT SUM(fn_limpiar(ultima_actualizacion) IS NOT NULL AND fn_fecha(ultima_actualizacion) IS NULL) AS fechas_invalidas,
       SUM(fn_limpiar(calificacion) IS NULL) AS calificacion_vacia,
       SUM(fn_limpiar(calificacion) IS NOT NULL AND fn_limpiar(calificacion) NOT REGEXP '^[0-9]+$') AS calificacion_no_entera,
       SUM(fn_bool(es_presencial) IS NULL) AS presencial_no_interpretable,
       SUM(fn_bool(es_en_linea) IS NULL)   AS en_linea_no_interpretable,
       SUM(fn_bool(es_presencial) = 0 AND fn_bool(es_en_linea) = 0) AS ni_presencial_ni_en_linea
FROM tramites_raw;

-- 10. LONGITUDES MÁXIMAS contra los límites del esquema (titulo 255, institucion 120, categoria 40)
SELECT MAX(CHAR_LENGTH(titulo)) AS max_titulo, MAX(CHAR_LENGTH(institucion)) AS max_institucion,
       MAX(CHAR_LENGTH(categoria)) AS max_categoria
FROM tramites_raw;

-- 11. INSTITUCIONES SIN CORREO en ningún trámite (quedarán como 'no-registrado')
SELECT institucion, COUNT(*) AS tramites
FROM tramites_raw
GROUP BY institucion
HAVING SUM(REGEXP_SUBSTR(contacto, '[A-Za-z0-9._%+-]+@[A-Za-z0-9-]+') IS NOT NULL
           AND REGEXP_SUBSTR(contacto, '[A-Za-z0-9._%+-]+@[A-Za-z0-9-]+') <> '') = 0
ORDER BY tramites DESC;
