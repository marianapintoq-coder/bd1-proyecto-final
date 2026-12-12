-- =====================================================================
-- 07_pruebas.sql – Pruebas automáticas y matriz de resultados
-- Motor: MySQL 8.4 · Base: tramites_bo
-- Ejecutar DESPUÉS de 01 a 06, con el cliente mysql:
--   mysql -u root -p tramites_bo < scripts/07_pruebas.sql
--
-- Cada prueba se ejecuta con sp_probar, que captura el error (si lo hay)
-- para que el script NO se detenga, y guarda en la tabla prueba_resultado:
--   ID, objetivo, entrada, resultado esperado, resultado obtenido y estado.
-- Todos los datos que se insertan son SINTÉTICOS (ids 990001+) y se
-- eliminan al final.
-- =====================================================================
USE tramites_bo;

DROP TABLE IF EXISTS prueba_resultado;
CREATE TABLE prueba_resultado (
  prueba_id VARCHAR(10)  NOT NULL PRIMARY KEY,
  objetivo  VARCHAR(200) NOT NULL,
  entrada   TEXT         NOT NULL,
  esperado  VARCHAR(10)  NOT NULL,
  obtenido  VARCHAR(400) NULL,
  estado    VARCHAR(10)  NULL,
  fecha     DATETIME     NOT NULL DEFAULT CURRENT_TIMESTAMP
);

DROP PROCEDURE IF EXISTS sp_probar;
DROP PROCEDURE IF EXISTS sp_verificar;

DELIMITER $$

-- Ejecuta una sentencia y compara el resultado con lo esperado ('OK' o 'ERROR').
-- Si la sentencia es un CALL que devuelve @msg, se usa ese mensaje.
CREATE PROCEDURE sp_probar(IN p_id VARCHAR(10), IN p_objetivo VARCHAR(200),
                           IN p_sql TEXT, IN p_esperado VARCHAR(10))
BEGIN
  DECLARE v_error   BOOLEAN DEFAULT FALSE;
  DECLARE v_mensaje VARCHAR(400);
  DECLARE v_obtenido VARCHAR(400);
  DECLARE CONTINUE HANDLER FOR SQLEXCEPTION
  BEGIN
    GET DIAGNOSTICS CONDITION 1 v_mensaje = MESSAGE_TEXT;
    SET v_error = TRUE;
  END;

  SET @msg = NULL;
  SET @sentencia = p_sql;
  PREPARE st FROM @sentencia;
  IF NOT v_error THEN
    EXECUTE st;
    DEALLOCATE PREPARE st;
  END IF;

  SET v_obtenido = CASE WHEN v_error THEN CONCAT('ERROR: ', v_mensaje)
                        WHEN @msg IS NOT NULL THEN @msg
                        ELSE 'OK' END;

  REPLACE INTO prueba_resultado (prueba_id, objetivo, entrada, esperado, obtenido, estado)
  VALUES (p_id, p_objetivo, p_sql, p_esperado, v_obtenido,
          IF(v_obtenido LIKE CONCAT(p_esperado, '%'), 'PASA', 'FALLA'));
END$$

-- Evalúa una condición (consulta que devuelve verdadero/falso).
CREATE PROCEDURE sp_verificar(IN p_id VARCHAR(10), IN p_objetivo VARCHAR(200), IN p_condicion TEXT)
BEGIN
  SET @resultado = NULL;
  SET @sentencia = CONCAT('SELECT (', p_condicion, ') INTO @resultado');
  PREPARE st FROM @sentencia;
  EXECUTE st;
  DEALLOCATE PREPARE st;

  REPLACE INTO prueba_resultado (prueba_id, objetivo, entrada, esperado, obtenido, estado)
  VALUES (p_id, p_objetivo, p_condicion, 'VERDADERO',
          IF(@resultado, 'VERDADERO', 'FALSO'), IF(@resultado, 'PASA', 'FALLA'));
END$$

DELIMITER ;

-- ---------------------------------------------------------------------
-- A. Integridad de la carga
-- ---------------------------------------------------------------------
CALL sp_verificar('A-01', 'Se cargaron los 1315 trámites de la fuente',
  '(SELECT COUNT(*) FROM tramite) = 1315');
CALL sp_verificar('A-02', 'Reconstrucción sin pérdida: el JOIN trámite-institución-categoría conserva todas las filas',
  '(SELECT COUNT(*) FROM tramite t JOIN institucion i ON i.institucion_id = t.institucion_id JOIN categoria c ON c.categoria_id = t.categoria_id) = (SELECT COUNT(*) FROM tramite)');
CALL sp_verificar('A-03', 'No hay requisitos asignados a trámites inexistentes',
  '(SELECT COUNT(*) FROM tramite_requisito tr LEFT JOIN tramite t ON t.tramite_id = tr.tramite_id WHERE t.tramite_id IS NULL) = 0');
CALL sp_verificar('A-04', 'Todo costo con monto tiene moneda (y viceversa)',
  '(SELECT COUNT(*) FROM costo WHERE (monto IS NULL) <> (moneda_id IS NULL)) = 0');

-- ---------------------------------------------------------------------
-- B. Restricciones (operaciones válidas e inválidas)
-- ---------------------------------------------------------------------
CALL sp_probar('B-01', 'Insertar un trámite válido (SINTÉTICO)',
  'INSERT INTO tramite (tramite_id, titulo, es_presencial, es_en_linea, duracion_cantidad, unidad_tiempo_id, institucion_id, categoria_id) VALUES (990001, ''Prueba sintética 1'', 1, 0, 3, 3, 1, 1)', 'OK');
CALL sp_probar('B-02', 'PK: no se puede repetir el id de trámite',
  'INSERT INTO tramite (tramite_id, titulo, es_presencial, es_en_linea, institucion_id, categoria_id) VALUES (990001, ''Otro título'', 1, 0, 1, 1)', 'ERROR');
CALL sp_probar('B-03', 'UNIQUE: la misma institución no puede repetir un título',
  'INSERT INTO tramite (tramite_id, titulo, es_presencial, es_en_linea, institucion_id, categoria_id) VALUES (990002, ''PRUEBA SINTÉTICA 1'', 1, 0, 1, 1)', 'ERROR');
CALL sp_probar('B-04', 'CHECK: la calificación debe estar entre 0 y 5',
  'INSERT INTO tramite (tramite_id, titulo, es_presencial, es_en_linea, calificacion, institucion_id, categoria_id) VALUES (990003, ''Prueba calif'', 1, 0, 7, 1, 1)', 'ERROR');
CALL sp_probar('B-05', 'CHECK: el trámite debe ser presencial o en línea',
  'INSERT INTO tramite (tramite_id, titulo, es_presencial, es_en_linea, institucion_id, categoria_id) VALUES (990004, ''Prueba modalidad'', 0, 0, 1, 1)', 'ERROR');
CALL sp_probar('B-06', 'CHECK: si hay duración, debe tener unidad',
  'INSERT INTO tramite (tramite_id, titulo, es_presencial, es_en_linea, duracion_cantidad, institucion_id, categoria_id) VALUES (990005, ''Prueba duración'', 1, 0, 5, 1, 1)', 'ERROR');
CALL sp_probar('B-07', 'FK: la institución debe existir',
  'INSERT INTO tramite (tramite_id, titulo, es_presencial, es_en_linea, institucion_id, categoria_id) VALUES (990006, ''Prueba FK'', 1, 0, 9999, 1)', 'ERROR');
CALL sp_probar('B-08', 'CHECK: la hora de fin debe ser mayor a la de inicio',
  'INSERT INTO horario (oficina_id, hora_inicio, hora_fin) VALUES (1, ''23:00:00'', ''08:00:00'')', 'ERROR');
CALL sp_probar('B-09', 'CHECK: el monto de un costo no puede ser negativo',
  'INSERT INTO costo (tramite_id, concepto, monto, moneda_id, forma_pago_id) VALUES (990001, ''Prueba'', -5, 1, 1)', 'ERROR');
CALL sp_probar('B-10', 'RESTRICT: no se puede borrar una institución que tiene trámites',
  'DELETE FROM institucion WHERE institucion_id = 1', 'ERROR');
CALL sp_probar('B-11', 'UNIQUE sin tildes/mayúsculas: no se puede crear la categoría "salud" (ya existe "Salud")',
  'INSERT INTO categoria (nombre) VALUES (''salud'')', 'ERROR');

-- ---------------------------------------------------------------------
-- C. Triggers
-- ---------------------------------------------------------------------
CALL sp_probar('C-01', 'T1: depósito CON cuenta bancaria se acepta',
  'INSERT INTO costo (tramite_id, concepto, monto, moneda_id, forma_pago_id, cuenta_id) VALUES (990001, ''  Arancel sintético  '', 50, 1, (SELECT forma_pago_id FROM forma_pago WHERE nombre = ''DEPOSITO''), 1)', 'OK');
SET @c1 = (SELECT MAX(costo_id) FROM costo WHERE tramite_id = 990001);
CALL sp_verificar('C-02', 'T1: el trigger quitó los espacios del concepto',
  '(SELECT concepto FROM costo WHERE costo_id = @c1) = ''Arancel sintético''');
CALL sp_probar('C-03', 'T1: depósito SIN cuenta bancaria se rechaza',
  'INSERT INTO costo (tramite_id, concepto, monto, moneda_id, forma_pago_id, cuenta_id) VALUES (990001, ''Arancel'', 50, 1, (SELECT forma_pago_id FROM forma_pago WHERE nombre = ''DEPOSITO''), NULL)', 'ERROR');
CALL sp_probar('C-04', 'T1: pago en efectivo CON cuenta se rechaza',
  'INSERT INTO costo (tramite_id, concepto, monto, moneda_id, forma_pago_id, cuenta_id) VALUES (990001, ''Arancel'', 50, 1, (SELECT forma_pago_id FROM forma_pago WHERE nombre = ''EFECTIVO''), 1)', 'ERROR');
SET @aud = (SELECT COUNT(*) FROM auditoria_costo);
CALL sp_probar('C-05', 'T2: actualizar el monto de un costo',
  'UPDATE costo SET monto = 60 WHERE costo_id = @c1', 'OK');
CALL sp_verificar('C-06', 'T2: la auditoría guardó el monto anterior (50) y el nuevo (60)',
  '(SELECT COUNT(*) FROM auditoria_costo WHERE costo_id = @c1 AND operacion = ''UPDATE'' AND monto_anterior = 50 AND monto_nuevo = 60) = 1');
CALL sp_probar('C-07', 'T3: eliminar un costo',
  'DELETE FROM costo WHERE costo_id = @c1', 'OK');
CALL sp_verificar('C-08', 'T3: la auditoría registró la eliminación',
  '(SELECT COUNT(*) FROM auditoria_costo WHERE costo_id = @c1 AND operacion = ''DELETE'') = 1');
CALL sp_probar('C-09', 'T4: modificar la descripción de un trámite',
  'UPDATE tramite SET descripcion = ''Descripción sintética'' WHERE tramite_id = 990001', 'OK');
CALL sp_verificar('C-10', 'T4: la fecha de actualización se puso sola en la fecha actual',
  '(SELECT fecha_actualizacion FROM tramite WHERE tramite_id = 990001) >= NOW() - INTERVAL 1 MINUTE');

CALL sp_probar('C-11', 'T5: no se puede quitar la cuenta a un depósito con UPDATE',
  'UPDATE costo SET cuenta_id = NULL WHERE cuenta_id IS NOT NULL AND forma_pago_id = (SELECT forma_pago_id FROM forma_pago WHERE nombre = ''DEPOSITO'') LIMIT 1', 'ERROR');
INSERT INTO costo (tramite_id, concepto, monto, moneda_id, forma_pago_id)
VALUES (990001, 'Costo en cascada (SINTÉTICO)', 25, 1, (SELECT forma_pago_id FROM forma_pago WHERE nombre = 'CPT'));
SET @c3 = LAST_INSERT_ID();
CALL sp_probar('C-12', 'T6: borrar un trámite que tiene costos',
  'DELETE FROM tramite WHERE tramite_id = 990001', 'OK');
CALL sp_verificar('C-13', 'T6: el costo borrado en cascada quedó en la auditoría',
  '(SELECT COUNT(*) FROM auditoria_costo WHERE costo_id = @c3 AND operacion = ''DELETE'') = 1');

-- ---------------------------------------------------------------------
-- D. Procedimientos almacenados
-- ---------------------------------------------------------------------
CALL sp_probar('D-01', 'P1: registrar un trámite válido',
  'CALL sp_registrar_tramite(990010, ''Trámite sintético SEGIP'', ''SEGIP'', ''Identificación'', 1, 1, 2, ''día'', @msg)', 'OK');
CALL sp_probar('D-02', 'P1: rechaza una sigla de institución inexistente',
  'CALL sp_registrar_tramite(990011, ''X'', ''NOEXISTE'', ''Salud'', 1, 0, NULL, NULL, @msg)', 'ERROR');
CALL sp_probar('D-03', 'P1: rechaza un id de trámite repetido',
  'CALL sp_registrar_tramite(990010, ''Otro'', ''SEGIP'', ''Salud'', 1, 0, NULL, NULL, @msg)', 'ERROR');
CALL sp_probar('D-04', 'P1: rechaza un trámite sin modalidad',
  'CALL sp_registrar_tramite(990012, ''Sin modalidad'', ''SEGIP'', ''Salud'', 0, 0, NULL, NULL, @msg)', 'ERROR');
CALL sp_probar('D-05', 'P2: agregar un requisito nuevo a un trámite',
  'CALL sp_agregar_requisito(990010, ''Requisito sintético de prueba'', @msg)', 'OK');
CALL sp_probar('D-06', 'P2: no permite repetir el mismo requisito en el trámite',
  'CALL sp_agregar_requisito(990010, ''Requisito sintético de prueba'', @msg)', 'ERROR');
CALL sp_probar('D-07', 'P2: rechaza un trámite inexistente',
  'CALL sp_agregar_requisito(999999, ''Algo'', @msg)', 'ERROR');
INSERT INTO costo (tramite_id, concepto, monto, moneda_id, forma_pago_id)
VALUES (990010, 'Costo sintético', 20, 1, (SELECT forma_pago_id FROM forma_pago WHERE nombre = 'CPT'));
SET @c2 = LAST_INSERT_ID();
CALL sp_probar('D-08', 'P3: actualizar el monto de un costo',
  'CALL sp_actualizar_costo(@c2, 35.50, ''BS'', @msg)', 'OK');
CALL sp_probar('D-09', 'P3: rechaza un monto negativo',
  'CALL sp_actualizar_costo(@c2, -1, ''BS'', @msg)', 'ERROR');
CALL sp_probar('D-10', 'P3: rechaza una moneda inexistente',
  'CALL sp_actualizar_costo(@c2, 10, ''EUR'', @msg)', 'ERROR');

CALL sp_probar('D-11', 'P1: un error del motor (duración sin unidad) devuelve su mensaje',
  'CALL sp_registrar_tramite(990013, ''Sin unidad'', ''SEGIP'', ''Salud'', 1, 0, 5, NULL, @msg)', 'ERROR');

-- ---------------------------------------------------------------------
-- E. Funciones y vistas
-- ---------------------------------------------------------------------
CALL sp_verificar('E-01', 'F1: costo total en Bs del trámite sintético = 35.50',
  'fn_costo_total(990010, ''BS'') = 35.50');
CALL sp_verificar('E-02', 'F1: un trámite inexistente devuelve NULL',
  'fn_costo_total(999999, ''BS'') IS NULL');
CALL sp_verificar('E-03', 'F2: 2 días = 48 horas',
  'fn_duracion_en_horas(990010) = 48');
CALL sp_verificar('E-04', 'F3: el trámite sintético tiene 1 requisito',
  'fn_cantidad_requisitos(990010) = 1');
CALL sp_verificar('E-05', 'Vista v_tramite_ficha muestra un registro por trámite',
  '(SELECT COUNT(*) FROM v_tramite_ficha) = (SELECT COUNT(*) FROM tramite)');
CALL sp_verificar('E-06', 'Vista v_oficina_atencion muestra las 397 oficinas',
  '(SELECT COUNT(*) FROM v_oficina_atencion) = (SELECT COUNT(*) FROM oficina)');

-- ---------------------------------------------------------------------
-- F. Eliminación en cascada y limpieza de datos sintéticos
-- ---------------------------------------------------------------------
CALL sp_probar('F-01', 'CASCADE: borrar un trámite borra sus requisitos y costos',
  'DELETE FROM tramite WHERE tramite_id = 990010', 'OK');
CALL sp_verificar('F-02', 'CASCADE: no quedan requisitos ni costos del trámite borrado',
  '(SELECT COUNT(*) FROM tramite_requisito WHERE tramite_id = 990010) + (SELECT COUNT(*) FROM costo WHERE tramite_id = 990010) = 0');

DELETE FROM tramite WHERE tramite_id BETWEEN 990000 AND 999999;
DELETE FROM requisito WHERE descripcion = 'Requisito sintético de prueba';
DELETE FROM auditoria_costo WHERE tramite_id BETWEEN 990000 AND 999999;

-- ---------------------------------------------------------------------
-- MATRIZ DE PRUEBAS (evidencia para el informe)
-- ---------------------------------------------------------------------
SELECT prueba_id AS ID, objetivo, esperado, obtenido, estado
  FROM prueba_resultado
 ORDER BY prueba_id;

SELECT estado, COUNT(*) AS cantidad FROM prueba_resultado GROUP BY estado;
