-- =====================================================================
-- 01b_staging_tramites_raw.sql
-- Tabla de PASO (staging) con el CSV tal cual, SIN normalizar.
-- Sirve para: (1) tener el dato original dentro de MySQL como evidencia,
--             (2) hacer el diagnóstico de calidad con SQL (consultas al final).
-- NO forma parte del esquema final de 16 tablas (se puede borrar al terminar).
-- Todas las columnas son TEXT a propósito: no queremos que MySQL rechace ni
-- "arregle" nada al cargar; la limpieza se hace en 02_carga_datos.sql (con las funciones de 01c).
-- =====================================================================
DROP TABLE IF EXISTS tramites_raw;

CREATE TABLE tramites_raw (
    fila_id               INT AUTO_INCREMENT PRIMARY KEY,   -- número de fila (solo para referencia)
    titulo                TEXT,
    institucion           TEXT,
    descripcion           TEXT,
    contacto              TEXT,
    web                   TEXT,
    es_presencial         TEXT,
    es_en_linea           TEXT,
    requisitos            TEXT,
    procedimiento         TEXT,
    num_ubicaciones       TEXT,
    ubicaciones           TEXT,
    info_adicional        TEXT,
    ultima_actualizacion  TEXT,
    observaciones         TEXT,
    costo_descripcion     TEXT,
    costo_montos          TEXT,
    costo_formas          TEXT,
    costo_conceptos       TEXT,
    costo_ctas_bancarias  TEXT,
    costo_bancos          TEXT,
    calificacion          TEXT,
    url                   TEXT,
    categoria             TEXT,
    duracion              TEXT,
    marco_legal           TEXT,
    horarios_atencion     TEXT
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4;

-- ---------------------------------------------------------------------
-- CARGA DEL CSV
-- Antes: confirmar que el orden de columnas coincide con la cabecera del CSV
--        (PowerShell/terminal:  head -1 datos/original/gobbo_tramites_pre.csv)
--        y que el servidor permite LOCAL INFILE:
--        SET GLOBAL local_infile = 1;   y conectar con:  mysql --local-infile=1 -u root -p
-- Si el CSV usa saltos de línea de Windows, cambiar '\n' por '\r\n'.
-- Alternativa sin comandos: MySQL Workbench > clic derecho en la tabla >
--        "Table Data Import Wizard" > elegir el CSV.
-- ---------------------------------------------------------------------
LOAD DATA LOCAL INFILE 'datos/original/gobbo_tramites_pre.csv'
INTO TABLE tramites_raw
CHARACTER SET utf8mb4
FIELDS TERMINATED BY ',' OPTIONALLY ENCLOSED BY '"' ESCAPED BY ''
LINES TERMINATED BY '\n'
IGNORE 1 LINES
(titulo, institucion, descripcion, contacto, web, es_presencial, es_en_linea, requisitos,
 procedimiento, num_ubicaciones, ubicaciones, info_adicional, ultima_actualizacion,
 observaciones, costo_descripcion, costo_montos, costo_formas, costo_conceptos,
 costo_ctas_bancarias, costo_bancos, calificacion, url, categoria, duracion,
 marco_legal, horarios_atencion);

-- =====================================================================
-- DIAGNÓSTICO RÁPIDO (el diagnóstico completo está en 01d_diagnostico_calidad.sql)
-- =====================================================================

-- D1. Total de filas (esperado 1315), instituciones y categorías distintas (125 y 11)
SELECT COUNT(*) AS filas,
       COUNT(DISTINCT institucion) AS instituciones,
       COUNT(DISTINCT categoria)   AS categorias
FROM tramites_raw;

-- D2. Títulos repetidos (tramite.titulo es UNIQUE: habrá que desambiguar)
SELECT titulo, COUNT(*) AS veces
FROM tramites_raw GROUP BY titulo HAVING COUNT(*) > 1 ORDER BY veces DESC;

-- D3. marco_legal que en realidad es "Última actualización..." (esperado 306) -> NULL
SELECT COUNT(*) AS marco_ultima_actualizacion
FROM tramites_raw WHERE marco_legal LIKE 'Última actualización%';

-- D4. marco_legal que en realidad es "Observaciones:..." (esperado 153) -> mover a observaciones
SELECT COUNT(*) AS marco_observaciones
FROM tramites_raw WHERE marco_legal LIKE 'Observaciones:%';

-- D5. Trámites sin ningún costo registrado
SELECT COUNT(*) AS sin_costo FROM tramites_raw WHERE costo_descripcion IS NULL OR TRIM(costo_descripcion) = '';

-- D6. Cantidad de bloques de costo (cada "Concepto de pago:" es un costo)
SELECT SUM( (LENGTH(costo_descripcion) - LENGTH(REPLACE(costo_descripcion, 'Concepto de pago:', '')))
            / LENGTH('Concepto de pago:') ) AS bloques_de_costo
FROM tramites_raw;

-- D7. Cantidad de oficinas (cada "Dirección:" es una ubicación)
SELECT SUM( (LENGTH(ubicaciones) - LENGTH(REPLACE(ubicaciones, 'Dirección:', '')))
            / LENGTH('Dirección:') ) AS bloques_de_ubicacion
FROM tramites_raw;

-- D8. Formatos de duración (para ver qué unidades existen)
SELECT duracion, COUNT(*) AS veces FROM tramites_raw GROUP BY duracion ORDER BY veces DESC LIMIT 30;

-- D9. Calificación: distribución
SELECT calificacion, COUNT(*) AS veces FROM tramites_raw GROUP BY calificacion ORDER BY calificacion;
