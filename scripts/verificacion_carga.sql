-- =====================================================================
-- 02d_verificacion_carga.sql  -  Comprobaciones DESPUÉS de cargar (evidencia para el informe)
-- Cada consulta debe dar lo que dice el comentario. Ejecutar solo con datos reales
-- (antes de 02b) para que los conteos coincidan con el CSV.
-- =====================================================================

-- V1. Conteos por tabla
SELECT 'categoria' AS tabla, COUNT(*) AS filas FROM categoria
UNION ALL SELECT 'institucion', COUNT(*) FROM institucion
UNION ALL SELECT 'tramite', COUNT(*) FROM tramite
UNION ALL SELECT 'requisito', COUNT(*) FROM requisito
UNION ALL SELECT 'tramite_requisito', COUNT(*) FROM tramite_requisito
UNION ALL SELECT 'oficina', COUNT(*) FROM oficina
UNION ALL SELECT 'horario', COUNT(*) FROM horario
UNION ALL SELECT 'tramite_oficina', COUNT(*) FROM tramite_oficina
UNION ALL SELECT 'costo', COUNT(*) FROM costo
UNION ALL SELECT 'cuenta_bancaria', COUNT(*) FROM cuenta_bancaria
UNION ALL SELECT 'norma', COUNT(*) FROM norma
UNION ALL SELECT 'tramite_norma', COUNT(*) FROM tramite_norma;
-- esperado: tramite = 1315, institucion = 125, categoria = 11

-- V2. Contra la tabla staging (solo si cargaste 01b): mismos trámites que el CSV (diferencia = 0)
SELECT (SELECT COUNT(*) FROM tramites_raw) - (SELECT COUNT(*) FROM tramite) AS diferencia;

-- V3. Trámites sin institución o categoría válidas (esperado 0 filas)
SELECT t.tramite_id FROM tramite t
LEFT JOIN institucion i ON i.institucion_id = t.institucion_id
LEFT JOIN categoria  c ON c.categoria_id  = t.categoria_id
WHERE i.institucion_id IS NULL OR c.categoria_id IS NULL;

-- V4. Calificación fuera de 0-5 (esperado 0 filas)
SELECT tramite_id, calificacion FROM tramite WHERE calificacion NOT BETWEEN 0 AND 5;

-- V5. Montos negativos (esperado 0) y costos con monto pero sin moneda (esperado 0)
SELECT costo_id FROM costo WHERE monto < 0 OR (monto IS NOT NULL AND moneda_id IS NULL);

-- V6. Costos sin monto (referencia del enunciado: 116 antes de excluir vacíos)
SELECT COUNT(*) AS costos_sin_monto FROM costo WHERE monto IS NULL;

-- V7. Horarios inválidos (esperado 0)
SELECT * FROM horario WHERE hora_fin <= hora_inicio;

-- V8. Requisitos huérfanos: requisito que ningún trámite usa (esperado 0 filas)
-- (los duplicados por texto ya los impide el UNIQUE sobre descripcion_hash)
SELECT r.requisito_id FROM requisito r LEFT JOIN tramite_requisito tr ON tr.requisito_id = r.requisito_id WHERE tr.requisito_id IS NULL;

-- V9. Trámites sin ningún dato de contacto físico ni canal (informativo)
SELECT COUNT(*) AS sin_oficina FROM tramite t
WHERE NOT EXISTS (SELECT 1 FROM tramite_oficina o WHERE o.tramite_id = t.tramite_id);

-- V10. Ejemplo de reconstrucción de un trámite completo (cambiar el id por uno real)
SELECT t.tramite_id, t.titulo, i.nombre AS institucion, c.nombre AS categoria,
       CONCAT(t.duracion_cantidad, ' ', u.nombre) AS duracion
FROM tramite t
JOIN institucion i ON i.institucion_id = t.institucion_id
JOIN categoria  c ON c.categoria_id  = t.categoria_id
LEFT JOIN unidad_tiempo u ON u.unidad_tiempo_id = t.unidad_tiempo_id
LIMIT 5;
