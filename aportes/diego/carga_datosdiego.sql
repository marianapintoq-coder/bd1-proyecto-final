-- =====================================================================
-- 02_carga_datos.sql  -  Transforma tramites_raw (CSV sin normalizar) y carga las 16 tablas
-- Motor: MySQL 8.0 (InnoDB, utf8mb4)
--
-- ANTES de ejecutar este archivo:
--   1) 01_creacion_esquema.sql   (tablas vacías)
--   2) 01b_staging_tramites_raw.sql  (crea y llena tramites_raw)
--   3) 01c_funciones_limpieza.sql    (funciones fn_*)
--
-- Tiene 3 partes:
--   PARTE A  Preparación: desarma las celdas y deja todo limpio en tablas stg_* (de trabajo).
--            Se puede repetir las veces que haga falta (borra y vuelve a crear las stg_*).
--   PARTE B  Carga a las tablas finales, en el orden de carga del esquema, en UNA transacción.
--   PARTE C  Reporte: cuántas filas se cargaron y cuántas correcciones se hicieron.
-- =====================================================================
SET NAMES utf8mb4;
SET SESSION group_concat_max_len = 10000000;

-- ---------------------------------------------------------------------
-- PARTE A - PREPARACIÓN (tablas de trabajo stg_*)
-- Se usa sql_mode vacío SOLO aquí para que un dato raro no corte la preparación;
-- antes de cargar a las tablas finales se vuelve al modo estricto original.
-- ---------------------------------------------------------------------
SET @modo_original = @@SESSION.sql_mode;
SET SESSION sql_mode = '';

DROP TABLE IF EXISTS stg_costo;
DROP TABLE IF EXISTS stg_costo_bloque;
DROP TABLE IF EXISTS stg_ubic;
DROP TABLE IF EXISTS stg_norma;
DROP TABLE IF EXISTS stg_req;
DROP TABLE IF EXISTS stg_req_linea;
DROP TABLE IF EXISTS stg_inst_correo;
DROP TABLE IF EXISTS stg_inst_web;
DROP TABLE IF EXISTS stg_tramite;
DROP TABLE IF EXISTS aux_numeros;

-- Tabla de números 1..1000: sirve para partir una celda con varias líneas en varias filas
CREATE TABLE aux_numeros (n INT PRIMARY KEY);
INSERT INTO aux_numeros (n)
SELECT a.d + b.d * 10 + c.d * 100 + 1
FROM (SELECT 0 d UNION ALL SELECT 1 UNION ALL SELECT 2 UNION ALL SELECT 3 UNION ALL SELECT 4
      UNION ALL SELECT 5 UNION ALL SELECT 6 UNION ALL SELECT 7 UNION ALL SELECT 8 UNION ALL SELECT 9) a,
     (SELECT 0 d UNION ALL SELECT 1 UNION ALL SELECT 2 UNION ALL SELECT 3 UNION ALL SELECT 4
      UNION ALL SELECT 5 UNION ALL SELECT 6 UNION ALL SELECT 7 UNION ALL SELECT 8 UNION ALL SELECT 9) b,
     (SELECT 0 d UNION ALL SELECT 1 UNION ALL SELECT 2 UNION ALL SELECT 3 UNION ALL SELECT 4
      UNION ALL SELECT 5 UNION ALL SELECT 6 UNION ALL SELECT 7 UNION ALL SELECT 8 UNION ALL SELECT 9) c;

-- A1. Un renglón por trámite, con cada campo ya limpio ---------------------------------
CREATE TABLE stg_tramite (
    tramite_id         INT PRIMARY KEY,                 -- número final de la url
    titulo             VARCHAR(255) NOT NULL,
    descripcion        LONGTEXT NULL,
    procedimiento      LONGTEXT NULL,
    observaciones      LONGTEXT NULL,                   -- ya incluye las observaciones movidas desde marco_legal
    es_presencial      TINYINT NOT NULL,
    es_en_linea        TINYINT NOT NULL,
    duracion_raw       VARCHAR(200) NULL,
    duracion_cantidad  SMALLINT NULL,
    unidad             VARCHAR(10) NULL,
    calificacion       TINYINT NOT NULL,
    fecha              DATETIME NULL,
    institucion        VARCHAR(120) NOT NULL,
    sigla              VARCHAR(30) NULL,
    correo             VARCHAR(120) NULL,
    web                VARCHAR(200) NULL,
    categoria          VARCHAR(40) NOT NULL,
    marco_tipo         CHAR(1) NULL,                    -- U = "Última actualización", O = "Observaciones", N = normas
    marco_texto        LONGTEXT NULL,
    requisitos         LONGTEXT NULL,
    ubicaciones        LONGTEXT NULL,
    costos             LONGTEXT NULL
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4;

INSERT INTO stg_tramite
SELECT q.tramite_id,
       LEFT(q.titulo, 255),
       q.descripcion,
       q.procedimiento,
       CASE WHEN q.marco_tipo = 'O' THEN
                 CASE WHEN q.obs IS NULL THEN q.marco_obs
                      WHEN q.marco_obs IS NULL THEN q.obs
                      ELSE CONCAT(q.obs, CHAR(10), q.marco_obs) END
            ELSE q.obs END,
       COALESCE(q.pres, 0),
       COALESCE(q.linea, 0),
       q.dur_raw,
       CAST(SUBSTRING_INDEX(q.dur, '|', 1) AS UNSIGNED),
       IF(q.dur IS NULL, NULL, SUBSTRING_INDEX(q.dur, '|', -1)),
       q.calif,
       q.fecha,
       LEFT(IF(q.sigla_ok = 1, TRIM(LEFT(q.inst_raw, CHAR_LENGTH(q.inst_raw) - CHAR_LENGTH(q.cand) - 3)), q.inst_raw), 120),
       IF(q.sigla_ok = 1, q.cand, NULL),
       LEFT(q.correo, 120),
       q.web,
       LEFT(q.categoria, 40),
       q.marco_tipo,
       q.marco_texto,
       q.requisitos,
       q.ubicaciones,
       q.costos
FROM (
    SELECT p.*,
           IF(p.cand IS NOT NULL
              AND CHAR_LENGTH(p.cand) <= 30
              AND CHAR_LENGTH(p.cand) - CHAR_LENGTH(REPLACE(p.cand, ' ', '')) <= 2
              AND p.cand COLLATE utf8mb4_bin = UPPER(p.cand)
              AND CHAR_LENGTH(p.inst_raw) - CHAR_LENGTH(p.cand) - 3 > 0, 1, 0) AS sigla_ok
    FROM (
        SELECT CAST(NULLIF(REGEXP_SUBSTR(r.url, '[0-9]+(?=[^0-9]*$)'), '') AS UNSIGNED) AS tramite_id,
               fn_limpiar(r.titulo)        AS titulo,
               fn_limpiar(r.descripcion)   AS descripcion,
               fn_limpiar(r.procedimiento) AS procedimiento,
               fn_limpiar(r.observaciones) AS obs,
               fn_bool(r.es_presencial)    AS pres,
               fn_bool(r.es_en_linea)      AS linea,
               fn_limpiar(r.duracion)      AS dur_raw,
               fn_duracion(r.duracion)     AS dur,
               fn_calificacion(r.calificacion) AS calif,
               fn_fecha(r.ultima_actualizacion) AS fecha,
               fn_limpiar(r.institucion)   AS inst_raw,
               IF(LOCATE(' - ', fn_limpiar(r.institucion)) > 0,
                  SUBSTRING_INDEX(fn_limpiar(r.institucion), ' - ', -1), NULL) AS cand,
               LOWER(NULLIF(REGEXP_SUBSTR(r.contacto, '[A-Za-z0-9._%+-]+@[A-Za-z0-9-]+(\\.[A-Za-z0-9-]+)+'), '')) AS correo,
               LEFT(fn_limpiar(r.web), 200) AS web,
               fn_limpiar(r.categoria)     AS categoria,
               CASE WHEN fn_limpiar(r.marco_legal) IS NULL THEN NULL
                    WHEN fn_limpiar(r.marco_legal) LIKE 'Ultima actualizacion%' THEN 'U'
                    WHEN fn_limpiar(r.marco_legal) LIKE 'Observaciones%' THEN 'O'
                    ELSE 'N' END           AS marco_tipo,
               fn_limpiar(r.marco_legal)   AS marco_texto,
               fn_limpiar(REGEXP_REPLACE(fn_limpiar(r.marco_legal), '^\\s*Observaciones\\s*:?\\s*', '')) AS marco_obs,
               fn_limpiar(r.requisitos)    AS requisitos,
               fn_limpiar(r.ubicaciones)   AS ubicaciones,
               fn_limpiar(r.costo_descripcion) AS costos
        FROM tramites_raw r
    ) p
) q;

-- A2. Correo y sitio web de cada institución: el valor MÁS FRECUENTE entre sus trámites ----
CREATE TABLE stg_inst_correo AS
SELECT nombre, correo FROM (
    SELECT institucion AS nombre, correo,
           ROW_NUMBER() OVER (PARTITION BY institucion ORDER BY COUNT(*) DESC, correo) AS rn
    FROM stg_tramite WHERE correo IS NOT NULL GROUP BY institucion, correo
) x WHERE rn = 1;

CREATE TABLE stg_inst_web AS
SELECT nombre, web FROM (
    SELECT institucion AS nombre, web,
           ROW_NUMBER() OVER (PARTITION BY institucion ORDER BY COUNT(*) DESC, web) AS rn
    FROM stg_tramite WHERE web IS NOT NULL GROUP BY institucion, web
) x WHERE rn = 1;

-- A3. Requisitos: una línea por requisito, sin numeración "3.- " ni punto final ---------------
CREATE TABLE stg_req_linea (
    tramite_id INT NOT NULL,
    pos        INT NOT NULL,
    linea      LONGTEXT NOT NULL,
    es_num     TINYINT NOT NULL,        -- 1 si la línea empieza con numeración (1.- , 2) , 3. )
    PRIMARY KEY (tramite_id, pos)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4;

INSERT INTO stg_req_linea
SELECT x.tramite_id, x.pos, x.linea,
       IF(x.linea REGEXP '^\\s*[0-9]{1,3}\\s*(\\.-\\s*|[.)-]\\s+)', 1, 0)
FROM (
    SELECT t.tramite_id, n.n AS pos,
           fn_recortar(REPLACE(SUBSTRING_INDEX(SUBSTRING_INDEX(t.requisitos, CHAR(10), n.n), CHAR(10), -1), CHAR(1), '')) AS linea
    FROM stg_tramite t
    JOIN aux_numeros n ON n.n <= 1 + CHAR_LENGTH(t.requisitos) - CHAR_LENGTH(REPLACE(t.requisitos, CHAR(10), ''))
    WHERE t.requisitos IS NOT NULL
) x
WHERE x.linea IS NOT NULL;

-- Si el trámite tiene numeración, una línea sin número es la continuación de la anterior (se pega).
-- Si no tiene numeración, cada línea es un requisito.
CREATE TABLE stg_req (
    tramite_id INT NOT NULL,
    orden      INT NOT NULL,
    texto      LONGTEXT CHARACTER SET utf8mb4 COLLATE utf8mb4_bin NOT NULL,   -- bin: distingue mayúsculas/tildes como el SHA-256
    h          CHAR(64) NOT NULL,
    PRIMARY KEY (tramite_id, h)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4;

INSERT INTO stg_req (tramite_id, orden, texto, h)
SELECT z.tramite_id, ROW_NUMBER() OVER (PARTITION BY z.tramite_id ORDER BY z.min_grp), z.texto, z.h
FROM (
    SELECT g.tramite_id, MIN(g.grp) AS min_grp, g.texto, SHA2(g.texto, 256) AS h
    FROM (
        SELECT c.tramite_id, c.grp,
               REGEXP_REPLACE(
                   REGEXP_REPLACE(GROUP_CONCAT(c.linea ORDER BY c.pos SEPARATOR ' '),
                                  '^\\s*[0-9]{1,3}\\s*(\\.-\\s*|[.)-]\\s+)', ''),
                   '[\\s.;,:]+$', '') AS texto
        FROM (
            SELECT l.tramite_id, l.pos, l.linea,
                   IF(MAX(l.es_num) OVER (PARTITION BY l.tramite_id) = 1,
                      SUM(l.es_num) OVER (PARTITION BY l.tramite_id ORDER BY l.pos), l.pos) AS grp
            FROM stg_req_linea l
        ) c
        GROUP BY c.tramite_id, c.grp
    ) g
    WHERE g.texto <> ''
    GROUP BY g.tramite_id, SHA2(g.texto, 256), g.texto
) z;

-- A4. Normas (marco_legal que no era "Última actualización" ni "Observaciones") ------------
CREATE TABLE stg_norma (
    tramite_id INT NOT NULL,
    texto      LONGTEXT CHARACTER SET utf8mb4 COLLATE utf8mb4_bin NOT NULL,
    h          CHAR(64) NOT NULL,
    PRIMARY KEY (tramite_id, h)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4;

INSERT INTO stg_norma (tramite_id, texto, h)
SELECT x.tramite_id, x.texto, SHA2(x.texto, 256)
FROM (
    SELECT t.tramite_id,
           REGEXP_REPLACE(TRIM(SUBSTRING_INDEX(SUBSTRING_INDEX(t.marco_texto, CHAR(10), n.n), CHAR(10), -1)), '[\\s.;,]+$', '') AS texto
    FROM stg_tramite t
    JOIN aux_numeros n ON n.n <= 1 + CHAR_LENGTH(t.marco_texto) - CHAR_LENGTH(REPLACE(t.marco_texto, CHAR(10), ''))
    WHERE t.marco_tipo = 'N'
) x
WHERE x.texto <> ''
GROUP BY x.tramite_id, x.texto;

-- A5. Ubicaciones: una fila por oficina de cada trámite ------------------------------------
CREATE TABLE stg_ubic (
    tramite_id  INT NOT NULL,
    institucion VARCHAR(120) NOT NULL,
    direccion   VARCHAR(400) NULL,
    telefono    VARCHAR(100) NULL,
    hi          TIME NULL,
    hf          TIME NULL
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4;

INSERT INTO stg_ubic
SELECT b.tramite_id, b.institucion,
       LEFT(fn_recortar(SUBSTRING_INDEX(b.bloque, CHAR(1), 1)), 400),
       LEFT(IF(fn_campo(b.bloque, CONCAT(CHAR(1), 'T:')) REGEXP '[0-9]', fn_campo(b.bloque, CONCAT(CHAR(1), 'T:')), NULL), 100),
       fn_hora(fn_campo(b.bloque, CONCAT(CHAR(1), 'I:'))),
       fn_hora(fn_campo(b.bloque, CONCAT(CHAR(1), 'F:')))
FROM (
    SELECT m.tramite_id, m.institucion, n.n,
           SUBSTRING_INDEX(SUBSTRING_INDEX(m.s, CONCAT(CHAR(1), 'D:'), n.n + 1), CONCAT(CHAR(1), 'D:'), -1) AS bloque
    FROM (SELECT tramite_id, institucion, fn_ubic_marcar(ubicaciones) AS s
          FROM stg_tramite WHERE ubicaciones IS NOT NULL) m
    JOIN aux_numeros n
      ON n.n <= (CHAR_LENGTH(m.s) - CHAR_LENGTH(REPLACE(m.s, CONCAT(CHAR(1), 'D:'), ''))) DIV 3
) b;

-- A6. Costos: un bloque por cada "Concepto de pago:" --------------------------------------
CREATE TABLE stg_costo_bloque (
    tramite_id INT NOT NULL,
    pos        INT NOT NULL,
    bloque     LONGTEXT NULL
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4;

INSERT INTO stg_costo_bloque
SELECT m.tramite_id, n.n,
       SUBSTRING_INDEX(SUBSTRING_INDEX(m.s, CONCAT(CHAR(1), 'C:'), n.n), CONCAT(CHAR(1), 'C:'), -1)
FROM (SELECT tramite_id,
             REGEXP_REPLACE(costos, ',?\\s*Concepto\\s+de\\s+pago\\s*:', CONCAT(CHAR(1), 'C:')) AS s
      FROM stg_tramite WHERE costos IS NOT NULL) m
JOIN aux_numeros n
  ON n.n <= 1 + (CHAR_LENGTH(m.s) - CHAR_LENGTH(REPLACE(m.s, CONCAT(CHAR(1), 'C:'), ''))) DIV 3;

-- lo que hay antes del primer "Concepto de pago:" si está vacío no es un costo
DELETE FROM stg_costo_bloque WHERE pos = 1 AND (bloque IS NULL OR bloque REGEXP '^[[:space:]]*$');

CREATE TABLE stg_costo (
    tramite_id INT NOT NULL,
    pos        INT NOT NULL,
    concepto   VARCHAR(400) NULL,
    forma      VARCHAR(10) NULL,       -- NULL = vacía o no reconocida
    cuenta_raw VARCHAR(200) NULL,
    cuenta     VARCHAR(20) NULL,
    banco      VARCHAR(100) NULL,
    monto_raw  VARCHAR(200) NULL,
    monto      DECIMAL(12,2) NULL,
    moneda     VARCHAR(3) NULL,
    vacio      TINYINT NOT NULL        -- 1 = concepto, forma, cuenta y monto vacíos: no se carga
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4;

INSERT INTO stg_costo
SELECT k.tramite_id, k.pos,
       LEFT(IF(fn_vacio(k.concepto) = 1, NULL, k.concepto), 400),
       fn_forma(k.forma_raw),
       LEFT(k.cuenta_raw, 200),
       fn_cuenta(k.cuenta_raw),
       k.banco,
       LEFT(k.monto_raw, 200),
       IF(fn_vacio(k.monto_raw) = 1, NULL, fn_monto(k.monto_raw)),
       IF(fn_vacio(k.monto_raw) = 1 OR fn_monto(k.monto_raw) IS NULL, NULL, fn_moneda(k.monto_raw)),
       IF(fn_vacio(k.concepto) = 1 AND fn_vacio(k.forma_raw) = 1 AND fn_vacio(k.cuenta_raw) = 1 AND fn_vacio(k.monto_raw) = 1, 1, 0)
FROM (
    SELECT b.tramite_id, b.pos,
           fn_recortar(SUBSTRING_INDEX(fn_costo_marcar(b.bloque), CHAR(1), 1)) AS concepto,
           fn_campo(fn_costo_marcar(b.bloque), CONCAT(CHAR(1), 'F:')) AS forma_raw,
           fn_campo(fn_costo_marcar(b.bloque), CONCAT(CHAR(1), 'N:')) AS cuenta_raw,
           fn_campo(fn_costo_marcar(b.bloque), CONCAT(CHAR(1), 'M:')) AS monto_raw,
           fn_banco(b.bloque) AS banco
    FROM stg_costo_bloque b
) k;

-- ---------------------------------------------------------------------
-- PARTE B - CARGA A LAS TABLAS FINALES (orden de carga del esquema congelado)
-- categoria, institucion, unidad_tiempo, forma_pago, moneda, banco, requisito, norma
--   -> tramite, oficina, cuenta_bancaria
--   -> horario, tramite_requisito, tramite_oficina, tramite_norma, costo
-- Si algo falla: ROLLBACK; (las tablas finales quedan vacías y se vuelve a ejecutar desde el inicio)
-- ---------------------------------------------------------------------
SET SESSION sql_mode = @modo_original;
SET autocommit = 0;
START TRANSACTION;

-- B1. Catálogos
INSERT INTO categoria (nombre)
SELECT categoria FROM stg_tramite GROUP BY categoria ORDER BY categoria;

INSERT INTO institucion (nombre, sigla, correo, sitio_web)
SELECT t.institucion, MAX(t.sigla), COALESCE(MAX(c.correo), 'no-registrado'), MAX(w.web)
FROM stg_tramite t
LEFT JOIN stg_inst_correo c ON c.nombre = t.institucion
LEFT JOIN stg_inst_web    w ON w.nombre = t.institucion
GROUP BY t.institucion ORDER BY t.institucion;

INSERT INTO unidad_tiempo (nombre, equivalente_minutos) VALUES
    ('minuto', 1), ('hora', 60), ('día', 1440), ('mes', 43200);          -- mes = 30 días
INSERT INTO forma_pago (nombre) VALUES ('EFECTIVO'), ('DEPOSITO'), ('CPT');
INSERT INTO moneda (codigo, nombre) VALUES
    ('BS', 'Boliviano'), ('UFV', 'Unidad de Fomento a la Vivienda'), ('SUS', 'Dólar estadounidense');

INSERT INTO banco (nombre)
SELECT COALESCE(banco, 'Banco Unión') FROM stg_costo
WHERE vacio = 0 AND cuenta IS NOT NULL
GROUP BY COALESCE(banco, 'Banco Unión') ORDER BY 1;

INSERT INTO requisito (descripcion)
SELECT texto FROM stg_req GROUP BY h, texto ORDER BY MIN(tramite_id), MIN(orden);

INSERT INTO norma (descripcion)
SELECT texto FROM stg_norma GROUP BY h, texto ORDER BY MIN(tramite_id);

-- B2. Trámites (si el título se repite, el de menor id queda igual y los demás llevan " [id]")
INSERT INTO tramite (tramite_id, titulo, descripcion, procedimiento, observaciones, es_presencial, es_en_linea,
                     duracion_cantidad, unidad_tiempo_id, calificacion, fecha_actualizacion, institucion_id, categoria_id)
SELECT s.tramite_id,
       IF(s.rn = 1, s.titulo, CONCAT(LEFT(s.titulo, 230), ' [', s.tramite_id, ']')),
       s.descripcion, s.procedimiento, s.observaciones, s.es_presencial, s.es_en_linea,
       s.duracion_cantidad, u.unidad_tiempo_id, s.calificacion, s.fecha, i.institucion_id, c.categoria_id
FROM (SELECT st.*, ROW_NUMBER() OVER (PARTITION BY st.titulo ORDER BY st.tramite_id) AS rn FROM stg_tramite st) s
JOIN institucion i ON i.nombre = s.institucion
JOIN categoria   c ON c.nombre = s.categoria
LEFT JOIN unidad_tiempo u ON u.nombre = s.unidad
ORDER BY s.tramite_id;

INSERT INTO oficina (institucion_id, direccion, telefono)
SELECT i.institucion_id, u.direccion, MIN(u.telefono)
FROM stg_ubic u JOIN institucion i ON i.nombre = u.institucion
WHERE u.direccion IS NOT NULL
GROUP BY i.institucion_id, u.direccion
ORDER BY i.institucion_id, MIN(u.tramite_id);

INSERT INTO cuenta_bancaria (numero, banco_id)
SELECT c.cuenta, MIN(b.banco_id)
FROM stg_costo c JOIN banco b ON b.nombre = COALESCE(c.banco, 'Banco Unión')
WHERE c.vacio = 0 AND c.cuenta IS NOT NULL
GROUP BY c.cuenta ORDER BY MIN(c.tramite_id);

-- B3. Tablas que dependen de las anteriores
INSERT INTO horario (oficina_id, hora_inicio, hora_fin)
SELECT o.oficina_id, u.hi, MIN(u.hf)
FROM stg_ubic u
JOIN institucion i ON i.nombre = u.institucion
JOIN oficina o ON o.institucion_id = i.institucion_id AND o.direccion = u.direccion
WHERE u.hi IS NOT NULL AND u.hf IS NOT NULL AND u.hf > u.hi
GROUP BY o.oficina_id, u.hi
ORDER BY o.oficina_id, u.hi;

INSERT INTO tramite_requisito (tramite_id, requisito_id, orden)
SELECT s.tramite_id, r.requisito_id, s.orden
FROM stg_req s JOIN requisito r ON r.descripcion_hash = s.h
ORDER BY s.tramite_id, s.orden;

INSERT INTO tramite_oficina (tramite_id, oficina_id)
SELECT DISTINCT u.tramite_id, o.oficina_id
FROM stg_ubic u
JOIN institucion i ON i.nombre = u.institucion
JOIN oficina o ON o.institucion_id = i.institucion_id AND o.direccion = u.direccion
ORDER BY u.tramite_id, o.oficina_id;

INSERT INTO tramite_norma (tramite_id, norma_id)
SELECT s.tramite_id, n.norma_id
FROM stg_norma s JOIN norma n ON n.descripcion_hash = s.h
ORDER BY s.tramite_id, n.norma_id;

INSERT INTO costo (tramite_id, concepto, monto, moneda_id, forma_pago_id, cuenta_id)
SELECT c.tramite_id,
       COALESCE(c.concepto, 'Sin concepto especificado'),
       c.monto, m.moneda_id, f.forma_pago_id, cb.cuenta_id
FROM stg_costo c
JOIN forma_pago f ON f.nombre = COALESCE(c.forma, 'EFECTIVO')
LEFT JOIN moneda m ON m.codigo = c.moneda
LEFT JOIN cuenta_bancaria cb ON cb.numero = c.cuenta
WHERE c.vacio = 0
ORDER BY c.tramite_id, c.pos;

COMMIT;
SET autocommit = 1;

-- ---------------------------------------------------------------------
-- PARTE C - REPORTE (guardar este resultado como evidencia: informe/log_transformacion.md)
-- ---------------------------------------------------------------------
-- C1. Filas cargadas por tabla
SELECT 'categoria' AS tabla, COUNT(*) AS filas FROM categoria
UNION ALL SELECT 'institucion', COUNT(*) FROM institucion
UNION ALL SELECT 'unidad_tiempo', COUNT(*) FROM unidad_tiempo
UNION ALL SELECT 'forma_pago', COUNT(*) FROM forma_pago
UNION ALL SELECT 'moneda', COUNT(*) FROM moneda
UNION ALL SELECT 'banco', COUNT(*) FROM banco
UNION ALL SELECT 'requisito', COUNT(*) FROM requisito
UNION ALL SELECT 'norma', COUNT(*) FROM norma
UNION ALL SELECT 'tramite', COUNT(*) FROM tramite
UNION ALL SELECT 'oficina', COUNT(*) FROM oficina
UNION ALL SELECT 'cuenta_bancaria', COUNT(*) FROM cuenta_bancaria
UNION ALL SELECT 'horario', COUNT(*) FROM horario
UNION ALL SELECT 'tramite_requisito', COUNT(*) FROM tramite_requisito
UNION ALL SELECT 'tramite_oficina', COUNT(*) FROM tramite_oficina
UNION ALL SELECT 'tramite_norma', COUNT(*) FROM tramite_norma
UNION ALL SELECT 'costo', COUNT(*) FROM costo;

-- C2. Reglas de limpieza contra lo esperado del enunciado
SELECT 'trámites cargados' AS regla, (SELECT COUNT(*) FROM tramite) AS obtenido, 1315 AS esperado
UNION ALL SELECT 'instituciones', (SELECT COUNT(*) FROM institucion), 125
UNION ALL SELECT 'categorías', (SELECT COUNT(*) FROM categoria), 11
UNION ALL SELECT 'marco_legal "Última actualización" -> NULL', (SELECT COUNT(*) FROM stg_tramite WHERE marco_tipo = 'U'), 306
UNION ALL SELECT 'marco_legal "Observaciones" -> observaciones', (SELECT COUNT(*) FROM stg_tramite WHERE marco_tipo = 'O'), 153
UNION ALL SELECT 'costos sin monto -> monto NULL', (SELECT COUNT(*) FROM stg_costo WHERE vacio = 0 AND monto IS NULL), 116
UNION ALL SELECT 'costos totalmente vacíos (no se cargan)', (SELECT COUNT(*) FROM stg_costo WHERE vacio = 1), 70;

-- C3. Otras correcciones y supuestos (cada una debe poder explicarse en la defensa)
SELECT 'títulos repetidos renombrados con [id]' AS incidencia, COUNT(*) - COUNT(DISTINCT titulo) AS cantidad FROM stg_tramite
UNION ALL SELECT 'duración no interpretable -> NULL', COUNT(*) FROM stg_tramite WHERE duracion_raw IS NOT NULL AND duracion_cantidad IS NULL
UNION ALL SELECT 'fecha no interpretable -> NULL', COUNT(*) FROM stg_tramite t JOIN tramites_raw r ON r.url LIKE CONCAT('%/', t.tramite_id) WHERE t.fecha IS NULL AND fn_limpiar(r.ultima_actualizacion) IS NOT NULL
UNION ALL SELECT 'instituciones sin correo -> no-registrado', COUNT(*) FROM institucion WHERE correo = 'no-registrado'
UNION ALL SELECT 'costos con forma de pago vacía/desconocida -> EFECTIVO', COUNT(*) FROM stg_costo WHERE vacio = 0 AND forma IS NULL
UNION ALL SELECT 'costos sin concepto -> "Sin concepto especificado"', COUNT(*) FROM stg_costo WHERE vacio = 0 AND concepto IS NULL
UNION ALL SELECT 'cuentas con texto pero sin dígitos válidos -> NULL', COUNT(*) FROM stg_costo WHERE vacio = 0 AND fn_vacio(cuenta_raw) = 0 AND cuenta IS NULL
UNION ALL SELECT 'ubicaciones sin dirección (descartadas)', COUNT(*) FROM stg_ubic WHERE direccion IS NULL
UNION ALL SELECT 'horarios incompletos o con fin <= inicio (no cargados)', COUNT(*) FROM stg_ubic WHERE (hi IS NOT NULL OR hf IS NOT NULL) AND NOT (hi IS NOT NULL AND hf IS NOT NULL AND hf > hi)
UNION ALL SELECT 'trámites sin requisitos', COUNT(*) FROM stg_tramite t WHERE NOT EXISTS (SELECT 1 FROM stg_req s WHERE s.tramite_id = t.tramite_id)
UNION ALL SELECT 'trámites sin oficina', COUNT(*) FROM tramite t WHERE NOT EXISTS (SELECT 1 FROM tramite_oficina o WHERE o.tramite_id = t.tramite_id);
