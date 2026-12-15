-- =====================================================================
-- 01c_funciones_limpieza.sql
-- Funciones de limpieza (MySQL 8.0). Se ejecuta UNA vez, antes de 02_carga_datos.sql.
-- Cada función hace UNA cosa y recibe texto "sucio" del CSV.
-- Se pueden probar solas:  SELECT fn_monto('9.999 BS');  -> 9999.00
-- Son funciones de ayuda de la carga: no forman parte de las 3 funciones de negocio
-- del proyecto (esas son de Integrante 2, 04_funciones.sql). Todas empiezan con fn_
-- y se borran con 02e_limpiar_auxiliares.sql si el grupo no las quiere en la entrega.
--
-- Marcadores internos: para partir celdas con varios datos, se reemplazan las etiquetas
-- ("Dirección:", "Concepto de pago:"...) por un carácter invisible CHAR(1) + una letra,
-- y después se corta el texto en esos marcadores.
-- =====================================================================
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

DELIMITER $$

-- Texto -> texto limpio (sin \r, espacios raros, espacios repetidos); NULL si queda vacío
CREATE FUNCTION fn_limpiar(t LONGTEXT) RETURNS LONGTEXT DETERMINISTIC
BEGIN
    DECLARE s LONGTEXT;
    IF t IS NULL THEN RETURN NULL; END IF;
    SET s = REPLACE(t, CHAR(13), '');
    SET s = REPLACE(s, CONVERT(UNHEX('C2A0') USING utf8mb4), ' ');   -- espacio de no separación
    SET s = REGEXP_REPLACE(s, '[ \\t]+', ' ');
    SET s = REGEXP_REPLACE(s, ' ?\\n ?', CHAR(10));
    SET s = REGEXP_REPLACE(s, '^\\s+|\\s+$', '');
    IF s = '' OR s IN ('nan', 'none', 'null', 'n/a') THEN RETURN NULL; END IF;
    RETURN s;
END$$

-- Quita espacios, comas y punto y coma de los extremos; NULL si queda vacío
CREATE FUNCTION fn_recortar(t LONGTEXT) RETURNS LONGTEXT DETERMINISTIC
BEGIN
    IF t IS NULL THEN RETURN NULL; END IF;
    RETURN NULLIF(REGEXP_REPLACE(t, '^[\\s,;]+|[\\s,;]+$', ''), '');
END$$

-- 1 si el valor es NULL o solo guiones/puntos/espacios ("-", "--", ".")
CREATE FUNCTION fn_vacio(t LONGTEXT) RETURNS TINYINT DETERMINISTIC
BEGIN
    RETURN IF(t IS NULL OR t REGEXP '^[\\s.–—-]*$', 1, 0);
END$$

-- Valor que viene después de un marcador, hasta el siguiente marcador
CREATE FUNCTION fn_campo(s LONGTEXT, marcador VARCHAR(10)) RETURNS LONGTEXT DETERMINISTIC
BEGIN
    DECLARE pos INT;
    SET pos = LOCATE(marcador, s);
    IF pos = 0 THEN RETURN NULL; END IF;
    RETURN fn_recortar(SUBSTRING_INDEX(SUBSTRING(s, pos + CHAR_LENGTH(marcador)), CHAR(1), 1));
END$$

-- 'True'/'Sí'/'1' -> 1 ; 'False'/'No'/'0' -> 0 ; otro -> NULL
CREATE FUNCTION fn_bool(t LONGTEXT) RETURNS TINYINT DETERMINISTIC
BEGIN
    DECLARE s LONGTEXT;
    SET s = fn_limpiar(t);
    IF s IS NULL THEN RETURN NULL; END IF;
    IF s IN ('true', 't', '1', 'si', 'yes', 'y', 'verdadero', 'x') THEN RETURN 1; END IF;
    IF s IN ('false', 'f', '0', 'no', 'n', 'falso') THEN RETURN 0; END IF;
    RETURN NULL;
END$$

-- Calificación -> entero 0..5 (vacía o inválida -> 0, que es el DEFAULT de la columna)
CREATE FUNCTION fn_calificacion(t LONGTEXT) RETURNS TINYINT DETERMINISTIC
BEGIN
    DECLARE s LONGTEXT;
    DECLARE v DECIMAL(10,0);
    SET s = fn_limpiar(t);
    IF s IS NULL OR s NOT REGEXP '^[0-9]+([.,][0-9]+)?$' THEN RETURN 0; END IF;
    SET v = ROUND(CAST(REPLACE(s, ',', '.') AS DECIMAL(10,2)), 0);
    IF v > 5 THEN RETURN 0; END IF;
    RETURN v;
END$$

-- 'DD-MM-AAAA hh:mm' -> DATETIME (otro formato -> NULL)
CREATE FUNCTION fn_fecha(t LONGTEXT) RETURNS DATETIME DETERMINISTIC
BEGIN
    DECLARE s LONGTEXT;
    SET s = fn_limpiar(t);
    IF s IS NULL THEN RETURN NULL; END IF;
    IF s REGEXP '^[0-9]{1,2}-[0-9]{1,2}-[0-9]{4} [0-9]{1,2}:[0-9]{2}:[0-9]{2}$' THEN
        RETURN STR_TO_DATE(s, '%d-%m-%Y %H:%i:%s');
    ELSEIF s REGEXP '^[0-9]{1,2}-[0-9]{1,2}-[0-9]{4} [0-9]{1,2}:[0-9]{2}$' THEN
        RETURN STR_TO_DATE(s, '%d-%m-%Y %H:%i');
    ELSEIF s REGEXP '^[0-9]{1,2}-[0-9]{1,2}-[0-9]{4}$' THEN
        RETURN STR_TO_DATE(s, '%d-%m-%Y');
    END IF;
    RETURN NULL;
END$$

-- "5 dias" -> '5|día' ; "24 horas" -> '24|hora' ; "5 a 10 días" -> '10|día' (máximo)
-- semana -> días x7 ; año -> meses x12 ; decimales -> unidad menor ; no interpretable -> NULL
CREATE FUNCTION fn_duracion(t LONGTEXT) RETURNS VARCHAR(30) DETERMINISTIC
BEGIN
    DECLARE s LONGTEXT;
    DECLARE frag VARCHAR(120);
    DECLARE n1 VARCHAR(30);
    DECLARE resto VARCHAR(120);
    DECLARE r2 VARCHAR(120);
    DECLARE nn VARCHAR(30);
    DECLARE w VARCHAR(40);
    DECLARE unidad VARCHAR(10);
    DECLARE num DECIMAL(14,4);
    DECLARE cant BIGINT;
    SET s = fn_limpiar(t);
    IF s IS NULL THEN RETURN NULL; END IF;
    SET frag = REGEXP_SUBSTR(s, '[0-9]+([.,][0-9]+)?(\\s*(a|-|al|y|o)\\s*[0-9]+([.,][0-9]+)?)?\\s*[A-Za-zÁÉÍÓÚÑáéíóúñ]+');
    IF frag IS NULL OR frag = '' THEN RETURN NULL; END IF;
    SET n1 = REGEXP_SUBSTR(frag, '^[0-9]+([.,][0-9]+)?');
    SET resto = SUBSTRING(frag, CHAR_LENGTH(n1) + 1);
    SET r2 = REGEXP_SUBSTR(resto, '^\\s*(a|-|al|y|o)\\s*[0-9]+([.,][0-9]+)?');
    SET nn = IF(r2 IS NULL OR r2 = '', n1, REGEXP_SUBSTR(r2, '[0-9]+([.,][0-9]+)?$'));
    SET w = REGEXP_SUBSTR(frag, '[A-Za-zÁÉÍÓÚÑáéíóúñ]+$');
    SET unidad = CASE
        WHEN w LIKE 'min%' THEN 'minuto'
        WHEN w LIKE 'hora%' OR w LIKE 'hr%' THEN 'hora'
        WHEN w LIKE 'dia%' THEN 'día'
        WHEN w LIKE 'semana%' THEN 'semana'
        WHEN w LIKE 'mes%' THEN 'mes'
        WHEN w LIKE 'a_o%' THEN 'año'
        ELSE NULL END;
    IF unidad IS NULL THEN RETURN NULL; END IF;
    SET num = CAST(REPLACE(nn, ',', '.') AS DECIMAL(14,4));
    IF num <> FLOOR(num) THEN                       -- decimal: pasar a la unidad menor
        IF unidad = 'hora' THEN SET num = num * 60, unidad = 'minuto';
        ELSEIF unidad = 'día' THEN SET num = num * 24, unidad = 'hora';
        ELSEIF unidad = 'mes' THEN SET num = num * 30, unidad = 'día';
        ELSEIF unidad = 'semana' THEN SET num = num * 7, unidad = 'día';
        ELSEIF unidad = 'año' THEN SET num = num * 12, unidad = 'mes';
        END IF;
    END IF;
    SET cant = ROUND(num, 0);
    IF unidad = 'semana' THEN SET cant = cant * 7, unidad = 'día';
    ELSEIF unidad = 'año' THEN SET cant = cant * 12, unidad = 'mes';
    END IF;
    IF cant > 32767 THEN RETURN NULL; END IF;       -- no cabe en SMALLINT
    RETURN CONCAT(cant, '|', unidad);
END$$

-- '8:00', '08:00:00', '2:30 PM' -> TIME ; otro -> NULL
CREATE FUNCTION fn_hora(t LONGTEXT) RETURNS TIME DETERMINISTIC
BEGIN
    DECLARE m VARCHAR(10);
    DECLARE h TIME;
    SET m = REGEXP_SUBSTR(t, '[0-9]{1,2}:[0-9]{2}');
    IF m IS NULL OR m = '' THEN RETURN NULL; END IF;
    SET h = CAST(CONCAT(m, ':00') AS TIME);
    IF HOUR(h) > 23 THEN RETURN NULL; END IF;
    IF t REGEXP 'p\\.?\\s*m' AND HOUR(h) < 12 THEN SET h = ADDTIME(h, '12:00:00');
    ELSEIF t REGEXP 'a\\.?\\s*m' AND HOUR(h) = 12 THEN SET h = SUBTIME(h, '12:00:00');
    END IF;
    RETURN h;
END$$

-- Reemplaza las etiquetas de ubicaciones por marcadores: D=Dirección T=Teléfono I=Hora Inicio F=Hora Fin
CREATE FUNCTION fn_ubic_marcar(t LONGTEXT) RETURNS LONGTEXT DETERMINISTIC
BEGIN
    DECLARE s LONGTEXT;
    SET s = REGEXP_REPLACE(t, ',?\\s*Direcci[oó]n\\s*:', CONCAT(CHAR(1), 'D:'));
    SET s = REGEXP_REPLACE(s, ',?\\s*Tel[eé]fonos?\\s*:', CONCAT(CHAR(1), 'T:'));
    SET s = REGEXP_REPLACE(s, ',?\\s*Hora\\s*Inicio\\s*:', CONCAT(CHAR(1), 'I:'));
    SET s = REGEXP_REPLACE(s, ',?\\s*Hora\\s*Fin\\s*:', CONCAT(CHAR(1), 'F:'));
    RETURN s;
END$$

-- Dentro de UN bloque de costo: F=Forma de pago N=N° Cuenta Bancaria M=Monto
CREATE FUNCTION fn_costo_marcar(t LONGTEXT) RETURNS LONGTEXT DETERMINISTIC
BEGIN
    DECLARE s LONGTEXT;
    SET s = REGEXP_REPLACE(t, ',?\\s*Forma\\s+de\\s+pago\\s*:', CONCAT(CHAR(1), 'F:'));
    SET s = REGEXP_REPLACE(s, ',?\\s*N[°º.]*\\s*Cuenta\\s+Bancaria(\\s*\\([^)]*\\))?\\s*:', CONCAT(CHAR(1), 'N:'));
    SET s = REGEXP_REPLACE(s, ',?\\s*Monto\\s*:', CONCAT(CHAR(1), 'M:'));
    RETURN s;
END$$

-- "78 BS" -> 78.00 ; "9.999" -> 9999 (miles) ; "999.99" -> 999.99 (decimales) ; "1.234,50" -> 1234.50
-- Regla: un solo separador con exactamente 3 dígitos detrás = miles; con 1-2 dígitos = decimales.
CREATE FUNCTION fn_monto(t LONGTEXT) RETURNS DECIMAL(12,2) DETERMINISTIC
BEGIN
    DECLARE num VARCHAR(60);
    DECLARE nd INT;
    DECLARE nc INT;
    DECLARE ult_punto INT;
    DECLARE ult_coma INT;
    DECLARE pos INT;
    DECLARE v DECIMAL(30,2);
    SET num = REGEXP_SUBSTR(t, '[0-9][0-9.,]*');
    IF num IS NULL OR num = '' THEN RETURN NULL; END IF;
    SET num = REGEXP_REPLACE(num, '[.,]+$', '');
    SET nd = CHAR_LENGTH(num) - CHAR_LENGTH(REPLACE(num, '.', ''));
    SET nc = CHAR_LENGTH(num) - CHAR_LENGTH(REPLACE(num, ',', ''));
    IF nd > 0 AND nc > 0 THEN                       -- hay punto y coma: el último es el decimal
        SET ult_punto = CHAR_LENGTH(num) - LOCATE('.', REVERSE(num)) + 1;
        SET ult_coma  = CHAR_LENGTH(num) - LOCATE(',', REVERSE(num)) + 1;
        IF ult_punto > ult_coma THEN
            SET num = REPLACE(num, ',', '');
        ELSE
            SET num = REPLACE(REPLACE(num, '.', ''), ',', '.');
        END IF;
    ELSEIF nd + nc > 1 THEN                         -- varios separadores iguales: son miles
        SET num = REPLACE(REPLACE(num, '.', ''), ',', '');
    ELSEIF nd + nc = 1 THEN
        SET pos = LOCATE(IF(nd = 1, '.', ','), num);
        IF CHAR_LENGTH(num) - pos = 3 THEN
            SET num = REPLACE(REPLACE(num, '.', ''), ',', '');
        ELSE
            SET num = REPLACE(num, ',', '.');
        END IF;
    END IF;
    SET v = CAST(num AS DECIMAL(30,2));
    IF v < 0 OR v > 9999999999.99 THEN RETURN NULL; END IF;
    RETURN v;
END$$

-- Moneda del texto del monto: BS (por defecto), UFV o SUS
CREATE FUNCTION fn_moneda(t LONGTEXT) RETURNS VARCHAR(3) DETERMINISTIC
BEGIN
    IF t REGEXP '\\bufv\\b' THEN RETURN 'UFV'; END IF;
    IF t REGEXP '\\$\\s*us|\\bus\\s*\\$|\\busd\\b|\\bsus\\b|d[oó]lar' THEN RETURN 'SUS'; END IF;
    RETURN 'BS';
END$$

-- Cuenta bancaria: solo dígitos ; "-" o vacío -> NULL ; más de 20 dígitos -> NULL
CREATE FUNCTION fn_cuenta(t LONGTEXT) RETURNS VARCHAR(20) DETERMINISTIC
BEGIN
    DECLARE d VARCHAR(500);
    IF fn_vacio(t) = 1 THEN RETURN NULL; END IF;
    SET d = REGEXP_REPLACE(t, '[^0-9]', '');
    IF d = '' OR CHAR_LENGTH(d) > 20 THEN RETURN NULL; END IF;
    RETURN d;
END$$

-- Nombre del banco que está entre paréntesis en la etiqueta "N° Cuenta Bancaria (Banco Unión)"
CREATE FUNCTION fn_banco(t LONGTEXT) RETURNS VARCHAR(100) DETERMINISTIC
BEGIN
    DECLARE m VARCHAR(200);
    SET m = REGEXP_SUBSTR(t, 'Cuenta\\s+Bancaria\\s*\\([^)]*\\)');
    IF m IS NULL OR m = '' THEN RETURN NULL; END IF;
    RETURN fn_recortar(REGEXP_REPLACE(m, '^[^(]*\\(|\\)$', ''));
END$$

-- Forma de pago -> EFECTIVO / DEPOSITO / CPT (no reconocida -> NULL)
CREATE FUNCTION fn_forma(t LONGTEXT) RETURNS VARCHAR(10) DETERMINISTIC
BEGIN
    IF fn_vacio(t) = 1 THEN RETURN NULL; END IF;
    IF t LIKE '%CPT%' THEN RETURN 'CPT'; END IF;
    IF t LIKE '%depos%' OR t LIKE '%banco%' OR t LIKE '%transfer%' THEN RETURN 'DEPOSITO'; END IF;
    IF t LIKE '%efect%' THEN RETURN 'EFECTIVO'; END IF;
    RETURN NULL;
END$$

DELIMITER ;

-- NOTA: REGEXP_SUBSTR devuelve NULL en MySQL pero '' en MariaDB cuando no encuentra nada;
-- por eso las funciones comprueban las dos cosas (así funcionan igual en ambos).

-- Pruebas rápidas (cada línea debe dar lo que dice el comentario)
SELECT fn_monto('78 BS')        AS monto_78,      -- 78.00
       fn_monto('9.999 BS')     AS monto_miles,   -- 9999.00
       fn_monto('999.99 Bs')    AS monto_dec,     -- 999.99
       fn_monto('1.234,50 BS')  AS monto_mixto,   -- 1234.50
       fn_duracion('5 dias')    AS dur_5dias,     -- 5|día
       fn_duracion('24 horas')  AS dur_24h,       -- 24|hora
       fn_duracion('2 semanas') AS dur_2sem,      -- 14|día
       fn_cuenta('10000 123-45') AS cuenta,       -- 1000012345
       fn_forma('Depósito')     AS forma;         -- DEPOSITO
