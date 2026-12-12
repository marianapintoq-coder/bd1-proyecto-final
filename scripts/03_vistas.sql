-- =====================================================================
-- 03_vistas.sql – Vistas (mínimo 3)
-- Motor: MySQL 8.4 · Base: tramites_bo
-- Las vistas solo usan tablas y funciones nativas de MySQL.
-- =====================================================================
USE tramites_bo;

-- ---------------------------------------------------------------------
-- V1. v_tramite_ficha
-- Propósito: "ficha" completa de cada trámite tal como la vería un
-- ciudadano: institución, categoría, modalidad, duración, cantidad de
-- requisitos y oficinas, costo total en Bs y el enlace al portal
-- (la URL se reconstruye; no se guarda porque es un dato derivado).
-- Integra: tramite, institucion, categoria, unidad_tiempo,
--          tramite_requisito, tramite_oficina, costo, moneda.
-- ---------------------------------------------------------------------
CREATE OR REPLACE VIEW v_tramite_ficha AS
SELECT
  t.tramite_id,
  t.titulo,
  i.nombre                                   AS institucion,
  i.sigla,
  c.nombre                                   AS categoria,
  CASE
    WHEN t.es_presencial AND t.es_en_linea THEN 'Presencial y en línea'
    WHEN t.es_en_linea                     THEN 'En línea'
    ELSE 'Presencial'
  END                                        AS modalidad,
  CASE WHEN t.duracion_cantidad IS NULL THEN 'No especificada'
       ELSE CONCAT(t.duracion_cantidad, ' ', u.nombre,
                   IF(t.duracion_cantidad > 1, IF(u.nombre = 'mes', 'es', 's'), ''))
  END                                        AS duracion,
  (SELECT COUNT(*) FROM tramite_requisito tr WHERE tr.tramite_id = t.tramite_id) AS nro_requisitos,
  (SELECT COUNT(*) FROM tramite_oficina  tof WHERE tof.tramite_id = t.tramite_id) AS nro_oficinas,
  (SELECT COALESCE(SUM(co.monto), 0)
     FROM costo co JOIN moneda m ON m.moneda_id = co.moneda_id
    WHERE co.tramite_id = t.tramite_id AND m.codigo = 'BS')                       AS costo_total_bs,
  t.calificacion,
  CONCAT('https://www.gob.bo/tramite/', t.tramite_id)                             AS url
FROM tramite t
JOIN institucion   i ON i.institucion_id = t.institucion_id
JOIN categoria     c ON c.categoria_id   = t.categoria_id
LEFT JOIN unidad_tiempo u ON u.unidad_tiempo_id = t.unidad_tiempo_id;

-- Ejemplo:
-- SELECT * FROM v_tramite_ficha WHERE sigla = 'UMSS' ORDER BY costo_total_bs DESC LIMIT 10;


-- ---------------------------------------------------------------------
-- V2. v_institucion_resumen
-- Propósito: reporte por institución para comparar cuántos trámites
-- ofrece, cuántos son en línea, cuántos cobran algo y el costo promedio,
-- mínimo y máximo en bolivianos. Usa agregación (GROUP BY).
-- ---------------------------------------------------------------------
CREATE OR REPLACE VIEW v_institucion_resumen AS
SELECT
  i.institucion_id,
  i.nombre                                              AS institucion,
  i.sigla,
  COUNT(DISTINCT t.tramite_id)                          AS total_tramites,
  COUNT(DISTINCT CASE WHEN t.es_en_linea THEN t.tramite_id END) AS tramites_en_linea,
  COUNT(DISTINCT CASE WHEN m.codigo = 'BS' THEN t.tramite_id END) AS tramites_con_costo_bs,
  ROUND(AVG(CASE WHEN m.codigo = 'BS' THEN co.monto END), 2) AS costo_promedio_bs,
  MIN(CASE WHEN m.codigo = 'BS' THEN co.monto END)      AS costo_minimo_bs,
  MAX(CASE WHEN m.codigo = 'BS' THEN co.monto END)      AS costo_maximo_bs
FROM institucion i
LEFT JOIN tramite t ON t.institucion_id = i.institucion_id
LEFT JOIN costo  co ON co.tramite_id    = t.tramite_id
LEFT JOIN moneda  m ON m.moneda_id      = co.moneda_id
GROUP BY i.institucion_id, i.nombre, i.sigla;

-- Ejemplo:
-- SELECT * FROM v_institucion_resumen ORDER BY total_tramites DESC LIMIT 10;


-- ---------------------------------------------------------------------
-- V3. v_oficina_atencion
-- Propósito: directorio de oficinas para el ciudadano: dónde queda, en
-- qué departamento, teléfono, horarios de atención y cuántos trámites
-- se atienden ahí. Usa GROUP_CONCAT para juntar los turnos.
-- ---------------------------------------------------------------------
CREATE OR REPLACE VIEW v_oficina_atencion AS
SELECT
  o.oficina_id,
  i.nombre                                   AS institucion,
  i.sigla,
  COALESCE(d.nombre, 'No especificado')      AS departamento,
  o.direccion,
  o.telefono,
  (SELECT GROUP_CONCAT(CONCAT(TIME_FORMAT(h.hora_inicio, '%H:%i'), '-', TIME_FORMAT(h.hora_fin, '%H:%i'))
                       ORDER BY h.hora_inicio SEPARATOR ' y ')
     FROM horario h WHERE h.oficina_id = o.oficina_id)                   AS horario_atencion,
  (SELECT COUNT(*) FROM tramite_oficina tof WHERE tof.oficina_id = o.oficina_id) AS tramites_que_atiende
FROM oficina o
JOIN institucion       i ON i.institucion_id  = o.institucion_id
LEFT JOIN departamento d ON d.departamento_id = o.departamento_id;

-- Ejemplo:
-- SELECT * FROM v_oficina_atencion WHERE departamento = 'Cochabamba';


-- ---------------------------------------------------------------------
-- V4 (extra). v_categoria_estadistica
-- Propósito: panorama por categoría (Educación, Salud...): cantidad de
-- trámites, % en línea, promedio de requisitos y calificación promedio.
-- ---------------------------------------------------------------------
CREATE OR REPLACE VIEW v_categoria_estadistica AS
SELECT
  c.nombre                                             AS categoria,
  COUNT(*)                                             AS total_tramites,
  ROUND(100 * SUM(t.es_en_linea) / COUNT(*), 1)        AS porcentaje_en_linea,
  ROUND(AVG(r.nro), 1)                                 AS promedio_requisitos,
  ROUND(AVG(NULLIF(t.calificacion, 0)), 2)             AS calificacion_promedio
FROM tramite t
JOIN categoria c ON c.categoria_id = t.categoria_id
LEFT JOIN (SELECT tramite_id, COUNT(*) AS nro FROM tramite_requisito GROUP BY tramite_id) r
       ON r.tramite_id = t.tramite_id
GROUP BY c.nombre;

-- Ejemplo:
-- SELECT * FROM v_categoria_estadistica ORDER BY total_tramites DESC;

SELECT 'Vistas creadas: v_tramite_ficha, v_institucion_resumen, v_oficina_atencion, v_categoria_estadistica' AS resultado;
