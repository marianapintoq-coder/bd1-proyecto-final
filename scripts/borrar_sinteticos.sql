-- =====================================================================
-- 02c_borrar_sinteticos.sql  -  Elimina TODOS los datos sintéticos (02b)
-- Los datos reales (ids de trámite < 900000) no se tocan.
-- Los hijos de tramite (requisitos, oficinas, normas, costos) caen por ON DELETE CASCADE;
-- horario cae por ON DELETE CASCADE de oficina.
-- =====================================================================
START TRANSACTION;
DELETE FROM tramite          WHERE tramite_id >= 900000;
DELETE FROM oficina          WHERE oficina_id >= 900000;
DELETE FROM cuenta_bancaria  WHERE cuenta_id  >= 9000;
DELETE FROM requisito        WHERE requisito_id >= 900000;
DELETE FROM norma            WHERE norma_id >= 900000;
DELETE FROM institucion      WHERE institucion_id >= 9000;
DELETE FROM banco            WHERE banco_id >= 100;
DELETE FROM categoria        WHERE categoria_id >= 100;
COMMIT;
