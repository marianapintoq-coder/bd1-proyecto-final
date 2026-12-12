-- =====================================================================
-- 06_procedimientos.sql – Procedimientos almacenados (mínimo 3)
-- Motor: MySQL 8.4 · Base: tramites_bo
-- Ejecutar con el cliente mysql (soporta DELIMITER):
--   mysql -u root -p tramites_bo < scripts/06_procedimientos.sql
-- =====================================================================
USE tramites_bo;

DROP PROCEDURE IF EXISTS sp_registrar_tramite;
DROP PROCEDURE IF EXISTS sp_agregar_requisito;
DROP PROCEDURE IF EXISTS sp_actualizar_costo;
DROP PROCEDURE IF EXISTS sp_buscar_tramites;

DELIMITER $$

-- ---------------------------------------------------------------------
-- P1. sp_registrar_tramite
-- Propósito : registrar un trámite nuevo validando las reglas de negocio.
-- Nota      : la sigla MINEDU se repite en dos instituciones de la fuente;
--             en ese caso se toma la primera.
-- Parámetros:
--   IN  p_tramite_id     número del trámite en el portal
--   IN  p_titulo         nombre del trámite
--   IN  p_sigla          sigla de la institución (p. ej. 'SEGIP')
--   IN  p_categoria      nombre de la categoría (p. ej. 'Salud')
--   IN  p_presencial     1/0
--   IN  p_en_linea       1/0
--   IN  p_duracion       cantidad (NULL si no se sabe)
--   IN  p_unidad         'minuto' | 'hora' | 'día' | 'mes' (NULL si no se sabe)
--   OUT p_mensaje        resultado de la operación
-- Validaciones: institución y categoría existentes, id no repetido,
--   al menos una modalidad, duración completa. Usa transacción y manejo
--   de errores: si algo falla, deshace todo.
-- ---------------------------------------------------------------------
CREATE PROCEDURE sp_registrar_tramite(
  IN  p_tramite_id INT UNSIGNED,
  IN  p_titulo     VARCHAR(255),
  IN  p_sigla      VARCHAR(30),
  IN  p_categoria  VARCHAR(40),
  IN  p_presencial BOOLEAN,
  IN  p_en_linea   BOOLEAN,
  IN  p_duracion   SMALLINT UNSIGNED,
  IN  p_unidad     VARCHAR(10),
  OUT p_mensaje    VARCHAR(255)
)
proc: BEGIN
  DECLARE v_institucion_id SMALLINT UNSIGNED;
  DECLARE v_categoria_id   TINYINT UNSIGNED;
  DECLARE v_unidad_id      TINYINT UNSIGNED DEFAULT NULL;

  DECLARE EXIT HANDLER FOR SQLEXCEPTION
  BEGIN
    GET DIAGNOSTICS CONDITION 1 p_mensaje = MESSAGE_TEXT;  -- primero leer el error
    ROLLBACK;                                              -- después deshacer
    SET p_mensaje = CONCAT('ERROR: ', p_mensaje);
  END;

  SELECT institucion_id INTO v_institucion_id FROM institucion WHERE sigla = p_sigla LIMIT 1;
  IF v_institucion_id IS NULL THEN
    SET p_mensaje = CONCAT('ERROR: no existe una institución con sigla ', p_sigla);
    LEAVE proc;
  END IF;

  SELECT categoria_id INTO v_categoria_id FROM categoria WHERE nombre = p_categoria;
  IF v_categoria_id IS NULL THEN
    SET p_mensaje = CONCAT('ERROR: no existe la categoría ', p_categoria);
    LEAVE proc;
  END IF;

  IF EXISTS (SELECT 1 FROM tramite WHERE tramite_id = p_tramite_id) THEN
    SET p_mensaje = CONCAT('ERROR: ya existe el trámite ', p_tramite_id);
    LEAVE proc;
  END IF;

  IF NOT (p_presencial OR p_en_linea) THEN
    SET p_mensaje = 'ERROR: el trámite debe ser presencial, en línea o ambos';
    LEAVE proc;
  END IF;

  IF p_unidad IS NOT NULL THEN
    SELECT unidad_tiempo_id INTO v_unidad_id FROM unidad_tiempo WHERE nombre = p_unidad;
    IF v_unidad_id IS NULL THEN
      SET p_mensaje = CONCAT('ERROR: unidad de tiempo no válida: ', p_unidad);
      LEAVE proc;
    END IF;
  END IF;

  START TRANSACTION;
    INSERT INTO tramite (tramite_id, titulo, es_presencial, es_en_linea, duracion_cantidad,
                         unidad_tiempo_id, calificacion, fecha_actualizacion, institucion_id, categoria_id)
    VALUES (p_tramite_id, TRIM(p_titulo), p_presencial, p_en_linea, p_duracion,
            v_unidad_id, 0, NOW(), v_institucion_id, v_categoria_id);
  COMMIT;

  SET p_mensaje = CONCAT('OK: trámite ', p_tramite_id, ' registrado');
END$$

-- ---------------------------------------------------------------------
-- P2. sp_agregar_requisito
-- Propósito : agregar un requisito a un trámite. Si el texto ya existe
--             en el catálogo lo reutiliza; si no, lo crea. Lo coloca al
--             final de la lista (siguiente número de orden).
-- Parámetros: IN p_tramite_id, IN p_descripcion, OUT p_mensaje
-- Usa transacción: el requisito y su asignación se guardan juntos o nada.
-- ---------------------------------------------------------------------
CREATE PROCEDURE sp_agregar_requisito(
  IN  p_tramite_id  INT UNSIGNED,
  IN  p_descripcion TEXT,
  OUT p_mensaje     VARCHAR(255)
)
proc: BEGIN
  DECLARE v_requisito_id INT UNSIGNED;
  DECLARE v_orden        SMALLINT UNSIGNED;
  DECLARE v_texto        TEXT;

  DECLARE EXIT HANDLER FOR SQLEXCEPTION
  BEGIN
    GET DIAGNOSTICS CONDITION 1 p_mensaje = MESSAGE_TEXT;  -- primero leer el error
    ROLLBACK;                                              -- después deshacer
    SET p_mensaje = CONCAT('ERROR: ', p_mensaje);
  END;

  SET v_texto = TRIM(p_descripcion);

  IF v_texto IS NULL OR v_texto = '' THEN
    SET p_mensaje = 'ERROR: la descripción del requisito está vacía';
    LEAVE proc;
  END IF;

  IF NOT EXISTS (SELECT 1 FROM tramite WHERE tramite_id = p_tramite_id) THEN
    SET p_mensaje = CONCAT('ERROR: no existe el trámite ', p_tramite_id);
    LEAVE proc;
  END IF;

  START TRANSACTION;
    SELECT requisito_id INTO v_requisito_id
      FROM requisito WHERE descripcion_hash = SHA2(v_texto, 256);

    IF v_requisito_id IS NULL THEN
      INSERT INTO requisito (descripcion) VALUES (v_texto);
      SET v_requisito_id = LAST_INSERT_ID();
    END IF;

    IF EXISTS (SELECT 1 FROM tramite_requisito
                WHERE tramite_id = p_tramite_id AND requisito_id = v_requisito_id) THEN
      ROLLBACK;
      SET p_mensaje = 'ERROR: el trámite ya tiene ese requisito';
      LEAVE proc;
    END IF;

    SELECT COALESCE(MAX(orden), 0) + 1 INTO v_orden
      FROM tramite_requisito WHERE tramite_id = p_tramite_id;

    INSERT INTO tramite_requisito (tramite_id, requisito_id, orden)
    VALUES (p_tramite_id, v_requisito_id, v_orden);
  COMMIT;

  SET p_mensaje = CONCAT('OK: requisito ', v_requisito_id, ' agregado en la posición ', v_orden);
END$$

-- ---------------------------------------------------------------------
-- P3. sp_actualizar_costo
-- Propósito : cambiar el monto (y la moneda) de un costo. El cambio queda
--             registrado automáticamente por el trigger trg_costo_au_auditoria.
-- Parámetros: IN p_costo_id, IN p_nuevo_monto, IN p_moneda ('BS','UFV','SUS'),
--             OUT p_mensaje
-- ---------------------------------------------------------------------
CREATE PROCEDURE sp_actualizar_costo(
  IN  p_costo_id    INT UNSIGNED,
  IN  p_nuevo_monto DECIMAL(12,2),
  IN  p_moneda      VARCHAR(5),
  OUT p_mensaje     VARCHAR(255)
)
proc: BEGIN
  DECLARE v_moneda_id TINYINT UNSIGNED;
  DECLARE v_anterior  DECIMAL(12,2);

  DECLARE EXIT HANDLER FOR SQLEXCEPTION
  BEGIN
    GET DIAGNOSTICS CONDITION 1 p_mensaje = MESSAGE_TEXT;  -- primero leer el error
    ROLLBACK;                                              -- después deshacer
    SET p_mensaje = CONCAT('ERROR: ', p_mensaje);
  END;

  IF NOT EXISTS (SELECT 1 FROM costo WHERE costo_id = p_costo_id) THEN
    SET p_mensaje = CONCAT('ERROR: no existe el costo ', p_costo_id);
    LEAVE proc;
  END IF;

  IF p_nuevo_monto IS NULL OR p_nuevo_monto < 0 THEN
    SET p_mensaje = 'ERROR: el monto debe ser mayor o igual a 0';
    LEAVE proc;
  END IF;

  SELECT moneda_id INTO v_moneda_id FROM moneda WHERE codigo = UPPER(p_moneda);
  IF v_moneda_id IS NULL THEN
    SET p_mensaje = CONCAT('ERROR: moneda no válida: ', p_moneda);
    LEAVE proc;
  END IF;

  START TRANSACTION;
    SELECT monto INTO v_anterior FROM costo WHERE costo_id = p_costo_id FOR UPDATE;
    UPDATE costo SET monto = p_nuevo_monto, moneda_id = v_moneda_id WHERE costo_id = p_costo_id;
  COMMIT;

  SET p_mensaje = CONCAT('OK: costo ', p_costo_id, ' cambió de ', COALESCE(v_anterior, 'sin monto'),
                         ' a ', p_nuevo_monto, ' ', UPPER(p_moneda));
END$$

-- ---------------------------------------------------------------------
-- P4 (extra). sp_buscar_tramites
-- Propósito : buscador para el ciudadano. Filtros opcionales (NULL = sin
--             filtro): texto en el título, categoría y departamento.
--             Devuelve los trámites ordenados por menor costo.
-- ---------------------------------------------------------------------
CREATE PROCEDURE sp_buscar_tramites(
  IN p_texto        VARCHAR(100),
  IN p_categoria    VARCHAR(40),
  IN p_departamento VARCHAR(30)
)
BEGIN
  SELECT f.tramite_id, f.titulo, f.institucion, f.categoria, f.modalidad,
         f.duracion, f.nro_requisitos, f.costo_total_bs, f.url
    FROM v_tramite_ficha f
   WHERE (p_texto IS NULL OR f.titulo LIKE CONCAT('%', p_texto, '%'))
     AND (p_categoria IS NULL OR f.categoria = p_categoria)
     AND (p_departamento IS NULL OR EXISTS (
            SELECT 1 FROM tramite_oficina tof
            JOIN oficina o      ON o.oficina_id = tof.oficina_id
            JOIN departamento d ON d.departamento_id = o.departamento_id
           WHERE tof.tramite_id = f.tramite_id AND d.nombre = p_departamento))
   ORDER BY f.costo_total_bs, f.titulo
   LIMIT 50;
END$$

DELIMITER ;

-- =====================================================================
-- Ejemplos de ejecución (con datos SINTÉTICOS, se deshacen al final)
-- =====================================================================
CALL sp_registrar_tramite(900001, 'Trámite de prueba (SINTÉTICO)', 'SEGIP', 'Identificación', 1, 0, 3, 'día', @msg);
SELECT @msg AS resultado_registro;

CALL sp_agregar_requisito(900001, 'Fotocopia de carnet de identidad', @msg);
SELECT @msg AS resultado_requisito;

SELECT f.* FROM v_tramite_ficha f WHERE f.tramite_id = 900001;

-- Costo sintético para el trámite de prueba (pago en efectivo, sin cuenta)
INSERT INTO costo (tramite_id, concepto, monto, moneda_id, forma_pago_id, cuenta_id)
VALUES (900001, 'Arancel (SINTÉTICO)', 50.00, 1, (SELECT forma_pago_id FROM forma_pago WHERE nombre = 'EFECTIVO'), NULL);
SET @costo_prueba = LAST_INSERT_ID();

CALL sp_actualizar_costo(@costo_prueba, 75.00, 'BS', @msg);
SELECT @msg AS resultado_costo;
SELECT * FROM auditoria_costo ORDER BY auditoria_id DESC LIMIT 1;

CALL sp_buscar_tramites('certificado', 'Educación', 'Cochabamba');

-- Limpieza de los datos sintéticos de este ejemplo
DELETE FROM tramite WHERE tramite_id = 900001;      -- borra también sus requisitos (CASCADE)
DELETE FROM requisito r WHERE NOT EXISTS (SELECT 1 FROM tramite_requisito tr WHERE tr.requisito_id = r.requisito_id);
DELETE FROM auditoria_costo WHERE tramite_id = 900001;
