-- =====================================================================
-- 04_funciones.sql – Funciones (mínimo 3)
-- Motor: MySQL 8.4 · Base: tramites_bo
-- Ejecutar con el cliente mysql (soporta DELIMITER):
--   mysql -u root -p tramites_bo < scripts/04_funciones.sql
-- Nota: MySQL exige declarar DETERMINISTIC / READS SQL DATA cuando el
-- registro binario está activo (lo está por defecto en 8.4).
-- =====================================================================
USE tramites_bo;

DROP FUNCTION IF EXISTS fn_costo_total;
DROP FUNCTION IF EXISTS fn_duracion_en_horas;
DROP FUNCTION IF EXISTS fn_cantidad_requisitos;
DROP FUNCTION IF EXISTS fn_atiende_en_departamento;

DELIMITER $$

-- ---------------------------------------------------------------------
-- F1. fn_costo_total(p_tramite_id, p_moneda)
-- Propósito : cuánto debe pagar en total un ciudadano por un trámite,
--             en una moneda dada ('BS', 'UFV' o 'SUS').
-- Parámetros: p_tramite_id INT  – trámite
--             p_moneda     VARCHAR(5) – código de moneda
-- Retorna   : DECIMAL(12,2) – suma de los montos (0 si no tiene costos
--             en esa moneda); NULL si el trámite no existe.
-- ---------------------------------------------------------------------
CREATE FUNCTION fn_costo_total(p_tramite_id INT UNSIGNED, p_moneda VARCHAR(5))
RETURNS DECIMAL(12,2)
READS SQL DATA
BEGIN
  DECLARE v_total DECIMAL(12,2);

  IF NOT EXISTS (SELECT 1 FROM tramite WHERE tramite_id = p_tramite_id) THEN
    RETURN NULL;
  END IF;

  SELECT COALESCE(SUM(c.monto), 0) INTO v_total
    FROM costo c
    JOIN moneda m ON m.moneda_id = c.moneda_id
   WHERE c.tramite_id = p_tramite_id
     AND m.codigo = UPPER(p_moneda);

  RETURN v_total;
END$$

-- ---------------------------------------------------------------------
-- F2. fn_duracion_en_horas(p_tramite_id)
-- Propósito : convertir la duración estimada (minutos, horas, días o
--             meses) a horas para poder comparar trámites entre sí.
-- Parámetros: p_tramite_id INT
-- Retorna   : DECIMAL(10,2) – horas; NULL si no tiene duración registrada.
-- Ejemplo   : 5 días → 120.00 ; 30 minutos → 0.50
-- ---------------------------------------------------------------------
CREATE FUNCTION fn_duracion_en_horas(p_tramite_id INT UNSIGNED)
RETURNS DECIMAL(10,2)
READS SQL DATA
BEGIN
  DECLARE v_horas DECIMAL(10,2) DEFAULT NULL;

  SELECT t.duracion_cantidad * u.equivalente_minutos / 60 INTO v_horas
    FROM tramite t
    JOIN unidad_tiempo u ON u.unidad_tiempo_id = t.unidad_tiempo_id
   WHERE t.tramite_id = p_tramite_id;

  RETURN v_horas;
END$$

-- ---------------------------------------------------------------------
-- F3. fn_cantidad_requisitos(p_tramite_id)
-- Propósito : saber cuántos requisitos pide un trámite (indicador de
--             complejidad / burocracia).
-- Parámetros: p_tramite_id INT
-- Retorna   : INT – cantidad de requisitos (0 si no tiene).
-- ---------------------------------------------------------------------
CREATE FUNCTION fn_cantidad_requisitos(p_tramite_id INT UNSIGNED)
RETURNS INT
READS SQL DATA
BEGIN
  DECLARE v_cantidad INT DEFAULT 0;

  SELECT COUNT(*) INTO v_cantidad
    FROM tramite_requisito
   WHERE tramite_id = p_tramite_id;

  RETURN v_cantidad;
END$$

-- ---------------------------------------------------------------------
-- F4 (extra). fn_atiende_en_departamento(p_tramite_id, p_departamento)
-- Propósito : saber si un trámite se puede hacer en un departamento
--             (tiene al menos una oficina ahí) o si es en línea.
-- Retorna   : VARCHAR(30) – 'Sí', 'En línea', o 'No'.
-- ---------------------------------------------------------------------
CREATE FUNCTION fn_atiende_en_departamento(p_tramite_id INT UNSIGNED, p_departamento VARCHAR(30))
RETURNS VARCHAR(30)
READS SQL DATA
BEGIN
  IF EXISTS (SELECT 1
               FROM tramite_oficina tof
               JOIN oficina o       ON o.oficina_id = tof.oficina_id
               JOIN departamento d  ON d.departamento_id = o.departamento_id
              WHERE tof.tramite_id = p_tramite_id
                AND d.nombre = p_departamento) THEN
    RETURN 'Sí';
  ELSEIF EXISTS (SELECT 1 FROM tramite WHERE tramite_id = p_tramite_id AND es_en_linea) THEN
    RETURN 'En línea';
  END IF;
  RETURN 'No';
END$$

DELIMITER ;

-- ---------------------------------------------------------------------
-- Ejemplos de ejecución (evidencia)
-- ---------------------------------------------------------------------
-- Trámites con mayor costo total en Bs
SELECT tramite_id, titulo, fn_costo_total(tramite_id, 'BS') AS total_bs
  FROM tramite
 ORDER BY total_bs DESC
 LIMIT 5;

-- Duración en horas y cantidad de requisitos de algunos trámites
SELECT tramite_id, titulo,
       fn_duracion_en_horas(tramite_id)   AS horas,
       fn_cantidad_requisitos(tramite_id) AS requisitos
  FROM tramite
 WHERE duracion_cantidad IS NOT NULL
 ORDER BY requisitos DESC
 LIMIT 5;

-- Casos borde: trámite inexistente y moneda en minúsculas
SELECT fn_costo_total(999999, 'BS') AS inexistente_es_null,
       fn_costo_total(851, 'bs')    AS acepta_minusculas;

-- ¿Se puede hacer en Cochabamba?
SELECT tramite_id, titulo, fn_atiende_en_departamento(tramite_id, 'Cochabamba') AS en_cochabamba
  FROM tramite
 LIMIT 5;
