03_vistas.sql  |  Autor: Sebastián (SQL A)

USE tramites_bo;


-- VISTA 1: vw_tramite_detalle

CREATE OR REPLACE VIEW vw_tramite_detalle AS
SELECT
    t.tramite_id,
    t.titulo,
    c.nombre  AS categoria,
    i.nombre  AS institucion,
    i.sigla,
    CASE
        WHEN t.es_presencial = 1 AND t.es_en_linea = 1 THEN 'Mixto'
        WHEN t.es_presencial = 1                       THEN 'Presencial'
        ELSE 'En línea'
    END AS modalidad,
    CASE
        WHEN t.duracion_cantidad IS NULL THEN 'No especificada'
        WHEN t.duracion_cantidad = 1     THEN CONCAT(t.duracion_cantidad, ' ', u.nombre)
        WHEN u.nombre = 'mes'            THEN CONCAT(t.duracion_cantidad, ' meses')
        ELSE CONCAT(t.duracion_cantidad, ' ', u.nombre, 's')
    END AS duracion,
    t.duracion_cantidad * u.equivalente_minutos AS duracion_minutos,
    t.calificacion,
    t.fecha_actualizacion,
    (SELECT COUNT(*) FROM tramite_requisito tr WHERE tr.tramite_id = t.tramite_id) AS cantidad_requisitos,
    (SELECT COUNT(*) FROM tramite_oficina  tof WHERE tof.tramite_id = t.tramite_id) AS cantidad_oficinas,
    (SELECT COUNT(*) FROM costo            co  WHERE co.tramite_id  = t.tramite_id) AS cantidad_costos
FROM tramite t
JOIN institucion i       ON i.institucion_id = t.institucion_id
JOIN categoria  c        ON c.categoria_id   = t.categoria_id
LEFT JOIN unidad_tiempo u ON u.unidad_tiempo_id = t.unidad_tiempo_id;


-- VISTA 2: vw_costo_tramite

CREATE OR REPLACE VIEW vw_costo_tramite AS
SELECT
    co.costo_id,
    t.tramite_id,
    t.titulo,
    i.nombre AS institucion,
    i.sigla,
    co.concepto,
    co.monto,
    m.codigo AS moneda,
    fp.nombre AS forma_pago,
    b.nombre  AS banco,
    cb.numero AS numero_cuenta
FROM costo co
JOIN tramite     t  ON t.tramite_id      = co.tramite_id
JOIN institucion i  ON i.institucion_id  = t.institucion_id
JOIN forma_pago  fp ON fp.forma_pago_id  = co.forma_pago_id
LEFT JOIN moneda          m  ON m.moneda_id  = co.moneda_id
LEFT JOIN cuenta_bancaria cb ON cb.cuenta_id = co.cuenta_id
LEFT JOIN banco           b  ON b.banco_id   = cb.banco_id;


-- VISTA 3: vw_requisitos_tramite

CREATE OR REPLACE VIEW vw_requisitos_tramite AS
SELECT
    t.tramite_id,
    t.titulo,
    i.nombre AS institucion,
    tr.orden,
    r.requisito_id,
    r.descripcion AS requisito
FROM tramite_requisito tr
JOIN tramite     t ON t.tramite_id     = tr.tramite_id
JOIN requisito   r ON r.requisito_id   = tr.requisito_id
JOIN institucion i ON i.institucion_id = t.institucion_id;


-- VISTA 4: vw_oficina_horario

CREATE OR REPLACE VIEW vw_oficina_horario AS
SELECT
    o.oficina_id,
    i.nombre AS institucion,
    i.sigla,
    COALESCE(d.nombre, 'No indicado') AS departamento,
    o.direccion,
    o.telefono,
    h.hora_inicio,
    h.hora_fin,
    (SELECT COUNT(*) FROM tramite_oficina tof WHERE tof.oficina_id = o.oficina_id) AS cantidad_tramites
FROM oficina o
JOIN institucion i          ON i.institucion_id  = o.institucion_id
LEFT JOIN departamento d    ON d.departamento_id = o.departamento_id
LEFT JOIN horario h         ON h.oficina_id      = o.oficina_id;

-- Ejemplo:
--   SELECT * FROM vw_oficina_horario WHERE departamento = 'Cochabamba' ORDER BY institucion, hora_inicio;
