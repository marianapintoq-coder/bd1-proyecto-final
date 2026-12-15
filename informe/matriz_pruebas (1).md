# Matriz de pruebas

Generada ejecutando `scripts/07_pruebas.sql`: **47 de 47 pruebas en PASA**. Para reproducir: ejecutar los scripts 01 a 07 y luego `SELECT * FROM prueba_resultado;`.

| ID | Objetivo | Entrada | Esperado | Obtenido | Estado |
|---|---|---|---|---|---|
| A-01 | Se cargaron los 1315 trámites de la fuente | (SELECT COUNT(*) FROM tramite) = 1315 | VERDADERO | VERDADERO | PASA |
| A-02 | Reconstrucción sin pérdida: el JOIN trámite-institución-categoría conserva todas las filas | (SELECT COUNT(*) FROM tramite t JOIN institucion i ON i.institucion_id = t.institucion_id JOIN categoria c ON c.categoria_id = t.categoria_id) = (SELECT COUNT(*) FROM tramite) | VERDADERO | VERDADERO | PASA |
| A-03 | No hay requisitos asignados a trámites inexistentes | (SELECT COUNT(*) FROM tramite_requisito tr LEFT JOIN tramite t ON t.tramite_id = tr.tramite_id WHERE t.tramite_id IS NULL) = 0 | VERDADERO | VERDADERO | PASA |
| A-04 | Todo costo con monto tiene moneda (y viceversa) | (SELECT COUNT(*) FROM costo WHERE (monto IS NULL) <> (moneda_id IS NULL)) = 0 | VERDADERO | VERDADERO | PASA |
| B-01 | Insertar un trámite válido (SINTÉTICO) | INSERT INTO tramite (tramite_id, titulo, es_presencial, es_en_linea, duracion_cantidad, unidad_tiempo_id, institucion_id, categoria_id) VALUES (990001, 'Prueba sintética 1', 1, 0, 3, 3, 1, 1) | OK | OK | PASA |
| B-02 | PK: no se puede repetir el id de trámite | INSERT INTO tramite (tramite_id, titulo, es_presencial, es_en_linea, institucion_id, categoria_id) VALUES (990001, 'Otro título', 1, 0, 1, 1) | ERROR | ERROR: Duplicate entry '990001' for key 'tramite.PRIMARY' | PASA |
| B-03 | UNIQUE: la misma institución no puede repetir un título | INSERT INTO tramite (tramite_id, titulo, es_presencial, es_en_linea, institucion_id, categoria_id) VALUES (990002, 'PRUEBA SINTÉTICA 1', 1, 0, 1, 1) | ERROR | ERROR: Duplicate entry '1-PRUEBA SINTÉTICA 1' for key 'tramite.uq_tramite_institucion_titulo' | PASA |
| B-04 | CHECK: la calificación debe estar entre 0 y 5 | INSERT INTO tramite (tramite_id, titulo, es_presencial, es_en_linea, calificacion, institucion_id, categoria_id) VALUES (990003, 'Prueba calif', 1, 0, 7, 1, 1) | ERROR | ERROR: Check constraint 'ck_tramite_calificacion' is violated. | PASA |
| B-05 | CHECK: el trámite debe ser presencial o en línea | INSERT INTO tramite (tramite_id, titulo, es_presencial, es_en_linea, institucion_id, categoria_id) VALUES (990004, 'Prueba modalidad', 0, 0, 1, 1) | ERROR | ERROR: Check constraint 'ck_tramite_modalidad' is violated. | PASA |
| B-06 | CHECK: si hay duración, debe tener unidad | INSERT INTO tramite (tramite_id, titulo, es_presencial, es_en_linea, duracion_cantidad, institucion_id, categoria_id) VALUES (990005, 'Prueba duración', 1, 0, 5, 1, 1) | ERROR | ERROR: Check constraint 'ck_tramite_duracion_completa' is violated. | PASA |
| B-07 | FK: la institución debe existir | INSERT INTO tramite (tramite_id, titulo, es_presencial, es_en_linea, institucion_id, categoria_id) VALUES (990006, 'Prueba FK', 1, 0, 9999, 1) | ERROR | ERROR: Cannot add or update a child row: a foreign key constraint fails (`tramites_bo`.`tramite`, CONSTRAINT `fk_tramite_institucion` FOREIGN KEY (`institucion_id`) REFERENCES `institucion` (`institucion_id`) ON DELETE RESTRICT ON UPDATE CASCADE) | PASA |
| B-08 | CHECK: la hora de fin debe ser mayor a la de inicio | INSERT INTO horario (oficina_id, hora_inicio, hora_fin) VALUES (1, '23:00:00', '08:00:00') | ERROR | ERROR: Check constraint 'ck_horario_rango' is violated. | PASA |
| B-09 | CHECK: el monto de un costo no puede ser negativo | INSERT INTO costo (tramite_id, concepto, monto, moneda_id, forma_pago_id) VALUES (990001, 'Prueba', -5, 1, 1) | ERROR | ERROR: Check constraint 'ck_costo_monto' is violated. | PASA |
| B-10 | RESTRICT: no se puede borrar una institución que tiene trámites | DELETE FROM institucion WHERE institucion_id = 1 | ERROR | ERROR: Cannot delete or update a parent row: a foreign key constraint fails (`tramites_bo`.`oficina`, CONSTRAINT `fk_oficina_institucion` FOREIGN KEY (`institucion_id`) REFERENCES `institucion` (`institucion_id`) ON DELETE RESTRICT ON UPDATE CASCADE) | PASA |
| B-11 | UNIQUE sin tildes/mayúsculas: no se puede crear la categoría "salud" (ya existe "Salud") | INSERT INTO categoria (nombre) VALUES ('salud') | ERROR | ERROR: Duplicate entry 'salud' for key 'categoria.uq_categoria_nombre' | PASA |
| C-01 | T1: depósito CON cuenta bancaria se acepta | INSERT INTO costo (tramite_id, concepto, monto, moneda_id, forma_pago_id, cuenta_id) VALUES (990001, ' Arancel sintético ', 50, 1, (SELECT forma_pago_id FROM forma_pago WHERE nombre = 'DEPOSITO'), 1) | OK | OK | PASA |
| C-02 | T1: el trigger quitó los espacios del concepto | (SELECT concepto FROM costo WHERE costo_id = @c1) = 'Arancel sintético' | VERDADERO | VERDADERO | PASA |
| C-03 | T1: depósito SIN cuenta bancaria se rechaza | INSERT INTO costo (tramite_id, concepto, monto, moneda_id, forma_pago_id, cuenta_id) VALUES (990001, 'Arancel', 50, 1, (SELECT forma_pago_id FROM forma_pago WHERE nombre = 'DEPOSITO'), NULL) | ERROR | ERROR: Un pago por DEPOSITO debe indicar la cuenta bancaria | PASA |
| C-04 | T1: pago en efectivo CON cuenta se rechaza | INSERT INTO costo (tramite_id, concepto, monto, moneda_id, forma_pago_id, cuenta_id) VALUES (990001, 'Arancel', 50, 1, (SELECT forma_pago_id FROM forma_pago WHERE nombre = 'EFECTIVO'), 1) | ERROR | ERROR: Un pago en EFECTIVO no lleva cuenta bancaria | PASA |
| C-05 | T2: actualizar el monto de un costo | UPDATE costo SET monto = 60 WHERE costo_id = @c1 | OK | OK | PASA |
| C-06 | T2: la auditoría guardó el monto anterior (50) y el nuevo (60) | (SELECT COUNT(*) FROM auditoria_costo WHERE costo_id = @c1 AND operacion = 'UPDATE' AND monto_anterior = 50 AND monto_nuevo = 60) = 1 | VERDADERO | VERDADERO | PASA |
| C-07 | T3: eliminar un costo | DELETE FROM costo WHERE costo_id = @c1 | OK | OK | PASA |
| C-08 | T3: la auditoría registró la eliminación | (SELECT COUNT(*) FROM auditoria_costo WHERE costo_id = @c1 AND operacion = 'DELETE') = 1 | VERDADERO | VERDADERO | PASA |
| C-09 | T4: modificar la descripción de un trámite | UPDATE tramite SET descripcion = 'Descripción sintética' WHERE tramite_id = 990001 | OK | OK | PASA |
| C-10 | T4: la fecha de actualización se puso sola en la fecha actual | (SELECT fecha_actualizacion FROM tramite WHERE tramite_id = 990001) >= NOW() - INTERVAL 1 MINUTE | VERDADERO | VERDADERO | PASA |
| C-11 | T5: no se puede quitar la cuenta a un depósito con UPDATE | UPDATE costo SET cuenta_id = NULL WHERE cuenta_id IS NOT NULL AND forma_pago_id = (SELECT forma_pago_id FROM forma_pago WHERE nombre = 'DEPOSITO') LIMIT 1 | ERROR | ERROR: Un pago por DEPOSITO debe indicar la cuenta bancaria | PASA |
| C-12 | T6: borrar un trámite que tiene costos | DELETE FROM tramite WHERE tramite_id = 990001 | OK | OK | PASA |
| C-13 | T6: el costo borrado en cascada quedó en la auditoría | (SELECT COUNT(*) FROM auditoria_costo WHERE costo_id = @c3 AND operacion = 'DELETE') = 1 | VERDADERO | VERDADERO | PASA |
| D-01 | P1: registrar un trámite válido | CALL sp_registrar_tramite(990010, 'Trámite sintético SEGIP', 'SEGIP', 'Identificación', 1, 1, 2, 'día', @msg) | OK | OK: trámite 990010 registrado | PASA |
| D-02 | P1: rechaza una sigla de institución inexistente | CALL sp_registrar_tramite(990011, 'X', 'NOEXISTE', 'Salud', 1, 0, NULL, NULL, @msg) | ERROR | ERROR: no existe una institución con sigla NOEXISTE | PASA |
| D-03 | P1: rechaza un id de trámite repetido | CALL sp_registrar_tramite(990010, 'Otro', 'SEGIP', 'Salud', 1, 0, NULL, NULL, @msg) | ERROR | ERROR: ya existe el trámite 990010 | PASA |
| D-04 | P1: rechaza un trámite sin modalidad | CALL sp_registrar_tramite(990012, 'Sin modalidad', 'SEGIP', 'Salud', 0, 0, NULL, NULL, @msg) | ERROR | ERROR: el trámite debe ser presencial, en línea o ambos | PASA |
| D-05 | P2: agregar un requisito nuevo a un trámite | CALL sp_agregar_requisito(990010, 'Requisito sintético de prueba', @msg) | OK | OK: requisito 6945 agregado en la posición 1 | PASA |
| D-06 | P2: no permite repetir el mismo requisito en el trámite | CALL sp_agregar_requisito(990010, 'Requisito sintético de prueba', @msg) | ERROR | ERROR: el trámite ya tiene ese requisito | PASA |
| D-07 | P2: rechaza un trámite inexistente | CALL sp_agregar_requisito(999999, 'Algo', @msg) | ERROR | ERROR: no existe el trámite 999999 | PASA |
| D-08 | P3: actualizar el monto de un costo | CALL sp_actualizar_costo(@c2, 35.50, 'BS', @msg) | OK | OK: costo 1319 cambió de 20.00 a 35.50 BS | PASA |
| D-09 | P3: rechaza un monto negativo | CALL sp_actualizar_costo(@c2, -1, 'BS', @msg) | ERROR | ERROR: el monto debe ser mayor o igual a 0 | PASA |
| D-10 | P3: rechaza una moneda inexistente | CALL sp_actualizar_costo(@c2, 10, 'EUR', @msg) | ERROR | ERROR: moneda no válida: EUR | PASA |
| D-11 | P1: un error del motor (duración sin unidad) devuelve su mensaje | CALL sp_registrar_tramite(990013, 'Sin unidad', 'SEGIP', 'Salud', 1, 0, 5, NULL, @msg) | ERROR | ERROR: Check constraint 'ck_tramite_duracion_completa' is violated. | PASA |
| E-01 | F1: costo total en Bs del trámite sintético = 35.50 | fn_costo_total(990010, 'BS') = 35.50 | VERDADERO | VERDADERO | PASA |
| E-02 | F1: un trámite inexistente devuelve NULL | fn_costo_total(999999, 'BS') IS NULL | VERDADERO | VERDADERO | PASA |
| E-03 | F2: 2 días = 48 horas | fn_duracion_en_horas(990010) = 48 | VERDADERO | VERDADERO | PASA |
| E-04 | F3: el trámite sintético tiene 1 requisito | fn_cantidad_requisitos(990010) = 1 | VERDADERO | VERDADERO | PASA |
| E-05 | Vista v_tramite_ficha muestra un registro por trámite | (SELECT COUNT(*) FROM v_tramite_ficha) = (SELECT COUNT(*) FROM tramite) | VERDADERO | VERDADERO | PASA |
| E-06 | Vista v_oficina_atencion muestra las 397 oficinas | (SELECT COUNT(*) FROM v_oficina_atencion) = (SELECT COUNT(*) FROM oficina) | VERDADERO | VERDADERO | PASA |
| F-01 | CASCADE: borrar un trámite borra sus requisitos y costos | DELETE FROM tramite WHERE tramite_id = 990010 | OK | OK | PASA |
| F-02 | CASCADE: no quedan requisitos ni costos del trámite borrado | (SELECT COUNT(*) FROM tramite_requisito WHERE tramite_id = 990010) + (SELECT COUNT(*) FROM costo WHERE tramite_id = 990010) = 0 | VERDADERO | VERDADERO | PASA |
