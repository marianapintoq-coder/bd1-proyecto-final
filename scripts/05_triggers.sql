-- =====================================================================
-- 05_triggers.sql – Triggers (mínimo 3) + tabla de auditoría
-- Motor: MySQL 8.4 · Base: tramites_bo
-- Ejecutar con el cliente mysql (soporta DELIMITER):
--   mysql -u root -p tramites_bo < scripts/05_triggers.sql
-- =====================================================================
USE tramites_bo;

-- Tabla de apoyo: historial de cambios en los costos de los trámites.
CREATE TABLE IF NOT EXISTS auditoria_costo (
  auditoria_id    INT UNSIGNED  NOT NULL AUTO_INCREMENT,
  costo_id        INT UNSIGNED  NOT NULL,
  tramite_id      INT UNSIGNED  NOT NULL,
  operacion       ENUM('UPDATE', 'DELETE') NOT NULL,
  monto_anterior  DECIMAL(12,2) NULL,
  monto_nuevo     DECIMAL(12,2) NULL,
  usuario         VARCHAR(100)  NOT NULL,
  fecha           DATETIME      NOT NULL DEFAULT CURRENT_TIMESTAMP,
  CONSTRAINT pk_auditoria_costo PRIMARY KEY (auditoria_id)
) ENGINE = InnoDB COMMENT = 'Historial de cambios de costos (lo llenan los triggers)';

DROP TRIGGER IF EXISTS trg_costo_bi_validar_pago;
DROP TRIGGER IF EXISTS trg_costo_au_auditoria;
DROP TRIGGER IF EXISTS trg_costo_ad_auditoria;
DROP TRIGGER IF EXISTS trg_tramite_bu_fecha;
DROP TRIGGER IF EXISTS trg_costo_bu_validar_pago;
DROP TRIGGER IF EXISTS trg_tramite_bd_auditoria;

DELIMITER $$

-- ---------------------------------------------------------------------
-- T1. trg_costo_bi_validar_pago   (BEFORE INSERT ON costo)
-- Regla de negocio: si un costo nuevo se paga por DEPÓSITO, debe tener
-- una cuenta bancaria; si se paga en EFECTIVO no debe tener cuenta.
-- Además limpia espacios del concepto.
-- (Los 45 depósitos históricos sin cuenta de la fuente no se tocan: la
--  regla aplica a los registros nuevos.)
-- ---------------------------------------------------------------------
CREATE TRIGGER trg_costo_bi_validar_pago
BEFORE INSERT ON costo
FOR EACH ROW
BEGIN
  DECLARE v_forma VARCHAR(20);

  SELECT nombre INTO v_forma FROM forma_pago WHERE forma_pago_id = NEW.forma_pago_id;

  IF v_forma = 'DEPOSITO' AND NEW.cuenta_id IS NULL THEN
    SIGNAL SQLSTATE '45000'
      SET MESSAGE_TEXT = 'Un pago por DEPOSITO debe indicar la cuenta bancaria';
  END IF;

  IF v_forma = 'EFECTIVO' AND NEW.cuenta_id IS NOT NULL THEN
    SIGNAL SQLSTATE '45000'
      SET MESSAGE_TEXT = 'Un pago en EFECTIVO no lleva cuenta bancaria';
  END IF;

  SET NEW.concepto = TRIM(NEW.concepto);
END$$

-- ---------------------------------------------------------------------
-- T2. trg_costo_au_auditoria   (AFTER UPDATE ON costo)
-- Auditoría: cada vez que cambia el monto de un costo, guarda el valor
-- anterior, el nuevo, quién lo cambió y cuándo.
-- ---------------------------------------------------------------------
CREATE TRIGGER trg_costo_au_auditoria
AFTER UPDATE ON costo
FOR EACH ROW
BEGIN
  IF NOT (OLD.monto <=> NEW.monto) THEN
    INSERT INTO auditoria_costo (costo_id, tramite_id, operacion, monto_anterior, monto_nuevo, usuario)
    VALUES (OLD.costo_id, OLD.tramite_id, 'UPDATE', OLD.monto, NEW.monto, USER());
  END IF;
END$$

-- ---------------------------------------------------------------------
-- T3. trg_costo_ad_auditoria   (AFTER DELETE ON costo)
-- Auditoría: si se elimina un costo, queda registrado qué monto tenía.
-- ---------------------------------------------------------------------
CREATE TRIGGER trg_costo_ad_auditoria
AFTER DELETE ON costo
FOR EACH ROW
BEGIN
  INSERT INTO auditoria_costo (costo_id, tramite_id, operacion, monto_anterior, monto_nuevo, usuario)
  VALUES (OLD.costo_id, OLD.tramite_id, 'DELETE', OLD.monto, NULL, USER());
END$$

-- ---------------------------------------------------------------------
-- T4. trg_tramite_bu_fecha   (BEFORE UPDATE ON tramite)
-- Regla de negocio: cuando se modifica la información de un trámite,
-- la fecha de última actualización se pone sola en la fecha y hora actual.
-- ---------------------------------------------------------------------
CREATE TRIGGER trg_tramite_bu_fecha
BEFORE UPDATE ON tramite
FOR EACH ROW
BEGIN
  IF NOT (OLD.titulo <=> NEW.titulo AND OLD.descripcion <=> NEW.descripcion
          AND OLD.procedimiento <=> NEW.procedimiento AND OLD.observaciones <=> NEW.observaciones
          AND OLD.duracion_cantidad <=> NEW.duracion_cantidad
          AND OLD.unidad_tiempo_id <=> NEW.unidad_tiempo_id
          AND OLD.es_presencial <=> NEW.es_presencial AND OLD.es_en_linea <=> NEW.es_en_linea) THEN
    SET NEW.fecha_actualizacion = NOW();
  END IF;
END$$

-- ---------------------------------------------------------------------
-- T5. trg_costo_bu_validar_pago   (BEFORE UPDATE ON costo)
-- La regla de T1 también al modificar, para que no se salte con UPDATE.
-- Solo revisa si cambia la forma de pago o la cuenta: así a los depósitos
-- históricos sin cuenta todavía se les puede corregir el monto.
-- ---------------------------------------------------------------------
CREATE TRIGGER trg_costo_bu_validar_pago
BEFORE UPDATE ON costo
FOR EACH ROW
BEGIN
  DECLARE v_forma VARCHAR(20);

  IF NOT (OLD.forma_pago_id <=> NEW.forma_pago_id AND OLD.cuenta_id <=> NEW.cuenta_id) THEN
    SELECT nombre INTO v_forma FROM forma_pago WHERE forma_pago_id = NEW.forma_pago_id;

    IF v_forma = 'DEPOSITO' AND NEW.cuenta_id IS NULL THEN
      SIGNAL SQLSTATE '45000'
        SET MESSAGE_TEXT = 'Un pago por DEPOSITO debe indicar la cuenta bancaria';
    END IF;

    IF v_forma = 'EFECTIVO' AND NEW.cuenta_id IS NOT NULL THEN
      SIGNAL SQLSTATE '45000'
        SET MESSAGE_TEXT = 'Un pago en EFECTIVO no lleva cuenta bancaria';
    END IF;
  END IF;
END$$

-- ---------------------------------------------------------------------
-- T6. trg_tramite_bd_auditoria   (BEFORE DELETE ON tramite)
-- MySQL NO activa triggers en los borrados en CASCADA: al borrar un
-- trámite, T3 no se ejecuta. Aquí se auditan sus costos antes de que
-- desaparezcan.
-- ---------------------------------------------------------------------
CREATE TRIGGER trg_tramite_bd_auditoria
BEFORE DELETE ON tramite
FOR EACH ROW
BEGIN
  INSERT INTO auditoria_costo (costo_id, tramite_id, operacion, monto_anterior, monto_nuevo, usuario)
  SELECT costo_id, tramite_id, 'DELETE', monto, NULL, USER()
    FROM costo WHERE tramite_id = OLD.tramite_id;
END$$

DELIMITER ;

-- =====================================================================
-- Demostración: ESTADO ANTES y DESPUÉS (se deshace con ROLLBACK)
-- =====================================================================

-- T2: auditoría al cambiar un monto ---------------------------------
START TRANSACTION;
SELECT 'ANTES' AS momento, costo_id, tramite_id, monto FROM costo WHERE costo_id = 1;
SELECT COUNT(*) AS registros_auditoria_antes FROM auditoria_costo;
UPDATE costo SET monto = monto + 10 WHERE costo_id = 1;
SELECT 'DESPUES' AS momento, costo_id, tramite_id, monto FROM costo WHERE costo_id = 1;
SELECT * FROM auditoria_costo ORDER BY auditoria_id DESC LIMIT 1;
ROLLBACK;

-- T4: la fecha de actualización cambia sola ---------------------------
START TRANSACTION;
SELECT 'ANTES' AS momento, tramite_id, duracion_cantidad, fecha_actualizacion FROM tramite WHERE tramite_id = 851;
UPDATE tramite SET duracion_cantidad = COALESCE(duracion_cantidad, 0) + 1,
                   unidad_tiempo_id  = COALESCE(unidad_tiempo_id, 3)
 WHERE tramite_id = 851;
SELECT 'DESPUES' AS momento, tramite_id, duracion_cantidad, fecha_actualizacion FROM tramite WHERE tramite_id = 851;
ROLLBACK;

-- T1: inserción válida (depósito con cuenta) – se acepta ---------------
START TRANSACTION;
INSERT INTO costo (tramite_id, concepto, monto, moneda_id, forma_pago_id, cuenta_id)
VALUES (851, '   Arancel de prueba (SINTÉTICO)   ', 50.00, 1,
        (SELECT forma_pago_id FROM forma_pago WHERE nombre = 'DEPOSITO'), 1);
SELECT 'DESPUES' AS momento, costo_id, concepto, monto FROM costo ORDER BY costo_id DESC LIMIT 1;
ROLLBACK;

-- T1: inserción inválida (depósito sin cuenta) – debe dar ERROR 1644:
-- 'Un pago por DEPOSITO debe indicar la cuenta bancaria'.
-- Se prueba en 07_pruebas.sql (caso P-T1b) para que este script no se detenga.
