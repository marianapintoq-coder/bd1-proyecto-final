-- =====================================================================
-- 02b_datos_sinteticos.sql  -  DATOS INVENTADOS (SINTÉTICOS) PARA PRUEBAS
-- Ejecutar DESPUÉS de 02_carga_datos.sql.
--
-- Cómo se reconocen (el esquema no tiene una columna "es_sintetico", y está congelado):
--   * tramite.tramite_id >= 900001   y el título empieza con "[SINTÉTICO]"
--   * institucion_id >= 9001, categoria_id >= 100, banco_id >= 100, cuenta_id >= 9001,
--     requisito_id / norma_id / oficina_id >= 900001
-- Sirven para que 05_triggers, 06_procedimientos y 07_pruebas tengan casos controlados
-- (incluye casos límite: costo gratis, sin monto, sin oficina, trámite solo en línea, etc.)
-- Para borrarlos: 02c_borrar_sinteticos.sql
-- =====================================================================
SET NAMES utf8mb4;
START TRANSACTION;

INSERT INTO categoria (categoria_id, nombre) VALUES (100, 'SINTÉTICO - Pruebas');
INSERT INTO institucion (institucion_id, nombre, sigla, correo, sitio_web) VALUES
 (9001, '[SINTÉTICO] Institución de Prueba A', 'SINT-A', 'prueba.a@sintetico.test', 'https://sintetico.test/a'),
 (9002, '[SINTÉTICO] Institución de Prueba B', 'SINT-B', 'prueba.b@sintetico.test', NULL);
INSERT INTO banco (banco_id, nombre) VALUES (100, '[SINTÉTICO] Banco de Prueba');
INSERT INTO cuenta_bancaria (cuenta_id, numero, banco_id) VALUES (9001, '99999000001', 100);

INSERT INTO requisito (requisito_id, descripcion) VALUES
 (900001, '[SINTÉTICO] Cédula de identidad original'),
 (900002, '[SINTÉTICO] Fotocopia de cédula de identidad'),
 (900003, '[SINTÉTICO] Formulario de solicitud llenado');
INSERT INTO norma (norma_id, descripcion) VALUES
 (900001, '[SINTÉTICO] Ley de prueba Nº 0000');

INSERT INTO oficina (oficina_id, institucion_id, direccion, telefono) VALUES
 (900001, 9001, '[SINTÉTICO] Av. Prueba 123, Cochabamba', '4000000'),
 (900002, 9001, '[SINTÉTICO] Calle Ejemplo 45, La Paz', NULL),
 (900003, 9002, '[SINTÉTICO] Plaza Falsa s/n, Santa Cruz', '3000000');
INSERT INTO horario (horario_id, oficina_id, hora_inicio, hora_fin) VALUES
 (900001, 900001, '08:00:00', '12:00:00'),
 (900002, 900001, '14:00:00', '18:00:00'),
 (900003, 900003, '09:00:00', '15:00:00');

-- unidad_tiempo / forma_pago / moneda se obtienen por nombre (no dependen de los ids)
INSERT INTO tramite (tramite_id, titulo, descripcion, procedimiento, observaciones, es_presencial, es_en_linea,
                     duracion_cantidad, unidad_tiempo_id, calificacion, fecha_actualizacion, institucion_id, categoria_id)
VALUES
 (900001, '[SINTÉTICO] Trámite presencial con costo en efectivo', 'Caso base: 2 oficinas, 3 requisitos, 1 costo.', 'Ir a la oficina con los requisitos.', NULL,
   1, 0, 5, (SELECT unidad_tiempo_id FROM unidad_tiempo WHERE nombre='día'), 4, '2026-12-01 10:00:00', 9001, 100),
 (900002, '[SINTÉTICO] Trámite en línea con depósito bancario', 'Caso: pago por depósito con cuenta bancaria.', NULL, 'Solo en línea.',
   0, 1, 2, (SELECT unidad_tiempo_id FROM unidad_tiempo WHERE nombre='hora'), 0, '2026-12-02 09:30:00', 9001, 100),
 (900003, '[SINTÉTICO] Trámite gratuito sin oficinas', 'Caso límite: costo 0 y sin oficinas ni requisitos.', NULL, NULL,
   0, 1, NULL, NULL, 5, NULL, 9002, 100),
 (900004, '[SINTÉTICO] Trámite con costo sin monto', 'Caso límite: monto NULL.', NULL, NULL,
   1, 1, 1, (SELECT unidad_tiempo_id FROM unidad_tiempo WHERE nombre='mes'), 3, '2026-11-15 16:45:00', 9002, 100);

INSERT INTO tramite_requisito (tramite_id, requisito_id, orden) VALUES
 (900001, 900001, 1), (900001, 900002, 2), (900001, 900003, 3),
 (900002, 900001, 1), (900004, 900003, 1);
INSERT INTO tramite_oficina (tramite_id, oficina_id) VALUES
 (900001, 900001), (900001, 900002), (900004, 900003);
INSERT INTO tramite_norma (tramite_id, norma_id) VALUES (900001, 900001), (900002, 900001);

INSERT INTO costo (costo_id, tramite_id, concepto, monto, moneda_id, forma_pago_id, cuenta_id) VALUES
 (900001, 900001, '[SINTÉTICO] Arancel de prueba', 50.00,
   (SELECT moneda_id FROM moneda WHERE codigo='BS'), (SELECT forma_pago_id FROM forma_pago WHERE nombre='EFECTIVO'), NULL),
 (900002, 900002, '[SINTÉTICO] Tasa por depósito', 120.50,
   (SELECT moneda_id FROM moneda WHERE codigo='BS'), (SELECT forma_pago_id FROM forma_pago WHERE nombre='DEPOSITO'), 9001),
 (900003, 900002, '[SINTÉTICO] Valor en dólares', 15.00,
   (SELECT moneda_id FROM moneda WHERE codigo='SUS'), (SELECT forma_pago_id FROM forma_pago WHERE nombre='DEPOSITO'), 9001),
 (900004, 900003, '[SINTÉTICO] Gratuito', 0.00,
   (SELECT moneda_id FROM moneda WHERE codigo='BS'), (SELECT forma_pago_id FROM forma_pago WHERE nombre='EFECTIVO'), NULL),
 (900005, 900004, '[SINTÉTICO] Costo sin monto definido', NULL, NULL,
   (SELECT forma_pago_id FROM forma_pago WHERE nombre='CPT'), NULL);

COMMIT;
