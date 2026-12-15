-- =====================================================================
-- 02e_limpiar_auxiliares.sql  -  OPCIONAL: borra lo que solo sirvió para cargar
-- Ejecutar al final, cuando 02d_verificacion_carga.sql ya dio todo bien.
-- Las 16 tablas del esquema NO se tocan.
-- =====================================================================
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
-- tramites_raw (staging del CSV) se conserva como evidencia; para borrarla: DROP TABLE tramites_raw;
-- Funciones de ayuda de la carga:
DROP FUNCTION IF EXISTS fn_limpiar;
DROP FUNCTION IF EXISTS fn_recortar;
DROP FUNCTION IF EXISTS fn_vacio;
DROP FUNCTION IF EXISTS fn_campo;
DROP FUNCTION IF EXISTS fn_bool;
DROP FUNCTION IF EXISTS fn_calificacion;
DROP FUNCTION IF EXISTS fn_fecha;
DROP FUNCTION IF EXISTS fn_duracion;
DROP FUNCTION IF EXISTS fn_hora;
DROP FUNCTION IF EXISTS fn_ubic_marcar;
DROP FUNCTION IF EXISTS fn_costo_marcar;
DROP FUNCTION IF EXISTS fn_monto;
DROP FUNCTION IF EXISTS fn_moneda;
DROP FUNCTION IF EXISTS fn_cuenta;
DROP FUNCTION IF EXISTS fn_banco;
DROP FUNCTION IF EXISTS fn_forma;
