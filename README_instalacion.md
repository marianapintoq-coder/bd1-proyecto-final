Instalación de la base tramites_bo (MySQL 8.0)

Requisitos 
MySQL 8.0 (InnoDB). Probado en 8.0.46.
Cliente mysql o MySQL Workbench.
Un usuario con permisos para crear bases de datos, tablas, vistas y funciones (por ejemplo root).
Orden de ejecución

Cada script depende del anterior, así que el orden importa.

#	Script	Qué hace
   
1	scripts/01_creacion_esquema.sql	Borra y crea la base tramites_bo con las 17 tablas. Al final muestra tablas_creadas = 17.

2	scripts/02_carga_datos.sql	Carga los datos limpios y muestra una tabla de verificación (todo debe decir OK).

3	scripts/03_vistas.sql	Crea 4 vistas.

4	scripts/04_funciones.sql	Crea 3 funciones.

5	scripts/05_triggers.sql	Crea los triggers.

6	scripts/06_procedimientos.sql	Crea los procedimientos.

7	scripts/07_pruebas.sql	Ejecuta las pruebas.

Desde la terminal

Usar siempre --default-character-set=utf8mb4, para que las tildes y la ñ se guarden bien.

bash
mysql -u root -p --default-character-set=utf8mb4 < scripts/01_creacion_esquema.sql

mysql -u root -p --default-character-set=utf8mb4 < scripts/02_carga_datos.sql

mysql -u root -p --default-character-set=utf8mb4 < scripts/03_vistas.sql

mysql -u root -p --default-character-set=utf8mb4 < scripts/04_funciones.sql

mysql -u root -p --default-character-set=utf8mb4 < scripts/05_triggers.sql

mysql -u root -p --default-character-set=utf8mb4 < scripts/06_procedimientos.sql

mysql -u root -p --default-character-set=utf8mb4 < scripts/07_pruebas.sql


Desde MySQL Workbench


File → Open SQL Script y elegir el archivo.

Ejecutar todo el script con el rayo (⚡), no solo la línea actual.

Repetir en el orden de la tabla.

Verificación rápida

sql

USE tramites_bo;

USE tramites_bo;

SHOW FULL TABLES;                                        -- 17 tablas + 4 vistas

SHOW FUNCTION STATUS WHERE Db = 'tramites_bo';           -- 3 funciones

SELECT COUNT(*) FROM tramite;                            -- 1315

SELECT * FROM vw_tramite_detalle LIMIT 5;

SELECT fn_duracion_en_minutos(851), fn_costo_total_tramite(851, 'BS');


Problemas frecuentes

Síntoma	Causa	Solución

ERROR 1418 ... DETERMINISTIC, NO SQL, or READS SQL DATA	Función creada sin esa declaración con el log binario activo	Las funciones de este proyecto ya declaran READS SQL DATA. Si aparece en otra, agregar esa línea.

Tildes raras (CÃ©dula)	Cliente con otra codificación	Usar --default-character-set=utf8mb4. En Workbench, revisar que la conexión use utf8mb4.

ERROR 1451 al borrar	La fila está referenciada (ON DELETE RESTRICT)	Es el comportamiento esperado. Borrar primero lo que depende de ella.

ERROR 3819 Check constraint ... violated	El dato rompe un CHECK	Revisar la restricción del diccionario de datos.

Un procedimiento o función se corta a la mitad	No se cambió el delimitador	Los scripts usan DELIMITER $$ y vuelven a ; al final. Ejecutar el archivo completo.

ERROR 3948 Loading local data is disabled	LOAD DATA LOCAL INFILE desactivado	Iniciar el cliente con --local-infile=1 (solo si 02_carga_datos.sql lo usa).

