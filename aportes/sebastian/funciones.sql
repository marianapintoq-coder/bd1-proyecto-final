USE tramites_bo:
DELIMITER $$

-- funcion 1 
DROP FUNCTION IF EXISTS fn_duracion_en_minutos$$
CREATE FUNCTION fn_duracion_en_minutos(p_tramite_id INT UNSIGNED)
RETURNS BIGINT UNSIGNED
READS SQL DATA
BEGIN
    DECLARE v_minutos BIGINT UNSIGNED;

    SELECT t.duracion_cantidad * u.equivalente_minutos
      INTO v_minutos
      FROM tramite t
      JOIN unidad_tiempo u ON u.unidad_tiempo_id = t.unidad_tiempo_id
     WHERE t.tramite_id = p_tramite_id;

    RETURN v_minutos;   -- si el SELECT no encuentra fila, queda NULL
END$$

-- funcion 2 
DROP FUNCTION IF EXISTS fn_costo_total_tramite$$
CREATE FUNCTION fn_costo_total_tramite(p_tramite_id INT UNSIGNED, p_moneda VARCHAR(5))
RETURNS DECIMAL(12,2)
READS SQL DATA
BEGIN
    DECLARE v_total DECIMAL(12,2);

    SELECT SUM(co.monto)
      INTO v_total
      FROM costo co
      JOIN moneda m ON m.moneda_id = co.moneda_id
     WHERE co.tramite_id = p_tramite_id
       AND m.codigo = UPPER(p_moneda);

    RETURN COALESCE(v_total, 0.00);   -- SUM sin filas da NULL; lo pasamos a 0
END$$

--funcion 3
DROP FUNCTION IF EXISTS fn_oficina_abierta$$
CREATE FUNCTION fn_oficina_abierta(p_oficina_id INT UNSIGNED, p_hora TIME)
RETURNS TINYINT(1)
READS SQL DATA
BEGIN
    DECLARE v_turnos INT;
    DECLARE v_abierta INT;

    SELECT COUNT(*) INTO v_turnos
      FROM horario WHERE oficina_id = p_oficina_id;

    IF v_turnos = 0 THEN
        RETURN NULL;
    END IF;

    SELECT COUNT(*) INTO v_abierta
      FROM horario
     WHERE oficina_id = p_oficina_id
       AND p_hora >= hora_inicio
       AND p_hora <  hora_fin;

    RETURN IF(v_abierta > 0, 1, 0);
END$$

DELIMITER ;

