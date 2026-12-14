-- 01_creacion_esquema.sql

DROP DATABASE IF EXISTS tramites_bo;
CREATE DATABASE tramites_bo
    CHARACTER SET utf8mb4
    COLLATE utf8mb4_0900_ai_ci;   -- ai_ci: ignora tildes y mayúsculas en comparaciones y UNIQUE
USE tramites_bo;


-- 1) CATÁLOGOS


CREATE TABLE departamento (
    departamento_id TINYINT UNSIGNED NOT NULL AUTO_INCREMENT,
    nombre          VARCHAR(30)      NOT NULL,
    CONSTRAINT pk_departamento        PRIMARY KEY (departamento_id),
    CONSTRAINT uq_departamento_nombre UNIQUE (nombre)
) ENGINE=InnoDB;

CREATE TABLE categoria (
    categoria_id TINYINT UNSIGNED NOT NULL AUTO_INCREMENT,
    nombre       VARCHAR(40)      NOT NULL,
    CONSTRAINT pk_categoria        PRIMARY KEY (categoria_id),
    CONSTRAINT uq_categoria_nombre UNIQUE (nombre)
) ENGINE=InnoDB;

CREATE TABLE institucion (
    institucion_id SMALLINT UNSIGNED NOT NULL AUTO_INCREMENT,
    nombre         VARCHAR(120)      NOT NULL,
    sigla          VARCHAR(30)       NULL,
    correo         VARCHAR(120)      NULL,
    sitio_web      VARCHAR(200)      NULL,
    CONSTRAINT pk_institucion        PRIMARY KEY (institucion_id),
    CONSTRAINT uq_institucion_nombre UNIQUE (nombre),
    CONSTRAINT chk_institucion_correo
        CHECK (correo IS NULL OR correo LIKE '%_@_%._%')
) ENGINE=InnoDB;

CREATE TABLE unidad_tiempo (
    unidad_tiempo_id    TINYINT UNSIGNED NOT NULL AUTO_INCREMENT,
    nombre              VARCHAR(10)      NOT NULL,   -- minuto, hora, día, mes
    equivalente_minutos INT UNSIGNED     NOT NULL,   -- 1, 60, 1440, 43200
    CONSTRAINT pk_unidad_tiempo        PRIMARY KEY (unidad_tiempo_id),
    CONSTRAINT uq_unidad_tiempo_nombre UNIQUE (nombre),
    CONSTRAINT chk_unidad_equivalente  CHECK (equivalente_minutos > 0)
) ENGINE=InnoDB;

CREATE TABLE forma_pago (
    forma_pago_id TINYINT UNSIGNED NOT NULL AUTO_INCREMENT,
    nombre        VARCHAR(20)      NOT NULL,         -- EFECTIVO, DEPOSITO, CPT
    CONSTRAINT pk_forma_pago        PRIMARY KEY (forma_pago_id),
    CONSTRAINT uq_forma_pago_nombre UNIQUE (nombre)
) ENGINE=InnoDB;

CREATE TABLE moneda (
    moneda_id TINYINT UNSIGNED NOT NULL AUTO_INCREMENT,
    codigo    VARCHAR(5)       NOT NULL,             -- BS, UFV, SUS
    nombre    VARCHAR(50)      NOT NULL,
    CONSTRAINT pk_moneda        PRIMARY KEY (moneda_id),
    CONSTRAINT uq_moneda_codigo UNIQUE (codigo)
) ENGINE=InnoDB;

CREATE TABLE banco (
    banco_id TINYINT UNSIGNED NOT NULL AUTO_INCREMENT,
    nombre   VARCHAR(60)      NOT NULL,
    CONSTRAINT pk_banco        PRIMARY KEY (banco_id),
    CONSTRAINT uq_banco_nombre UNIQUE (nombre)
) ENGINE=InnoDB;

-- requisito y norma: el texto es muy largo para un UNIQUE directo,
-- por eso se usa una columna GENERADA con el hash SHA-256 del texto.
CREATE TABLE requisito (
    requisito_id     INT UNSIGNED NOT NULL AUTO_INCREMENT,
    descripcion      TEXT         NOT NULL,
    descripcion_hash CHAR(64) GENERATED ALWAYS AS (SHA2(descripcion, 256)) STORED NOT NULL,
    CONSTRAINT pk_requisito      PRIMARY KEY (requisito_id),
    CONSTRAINT uq_requisito_hash UNIQUE (descripcion_hash)
) ENGINE=InnoDB;

CREATE TABLE norma (
    norma_id         INT UNSIGNED NOT NULL AUTO_INCREMENT,
    descripcion      TEXT         NOT NULL,
    descripcion_hash CHAR(64) GENERATED ALWAYS AS (SHA2(descripcion, 256)) STORED NOT NULL,
    CONSTRAINT pk_norma      PRIMARY KEY (norma_id),
    CONSTRAINT uq_norma_hash UNIQUE (descripcion_hash)
) ENGINE=InnoDB;


-- 2) TABLAS QUE DEPENDEN DE CATÁLOGOS


CREATE TABLE tramite (
    tramite_id          INT UNSIGNED      NOT NULL,            -- natural: número de la URL gob.bo/tramite/851
    titulo              VARCHAR(255)      NOT NULL,
    descripcion         TEXT              NULL,
    procedimiento       TEXT              NULL,
    observaciones       TEXT              NULL,
    es_presencial       BOOLEAN           NOT NULL DEFAULT 0,
    es_en_linea         BOOLEAN           NOT NULL DEFAULT 0,
    duracion_cantidad   SMALLINT UNSIGNED NULL,
    unidad_tiempo_id    TINYINT UNSIGNED  NULL,
    calificacion        TINYINT UNSIGNED  NOT NULL DEFAULT 0,  -- 0 = sin calificar
    fecha_actualizacion DATETIME          NULL,
    institucion_id      SMALLINT UNSIGNED NOT NULL,
    categoria_id        TINYINT UNSIGNED  NOT NULL,
    CONSTRAINT pk_tramite PRIMARY KEY (tramite_id),
    CONSTRAINT uq_tramite_institucion_titulo UNIQUE (institucion_id, titulo),
    CONSTRAINT fk_tramite_unidad_tiempo FOREIGN KEY (unidad_tiempo_id)
        REFERENCES unidad_tiempo (unidad_tiempo_id) ON DELETE RESTRICT,
    CONSTRAINT fk_tramite_institucion FOREIGN KEY (institucion_id)
        REFERENCES institucion (institucion_id) ON DELETE RESTRICT,
    CONSTRAINT fk_tramite_categoria FOREIGN KEY (categoria_id)
        REFERENCES categoria (categoria_id) ON DELETE RESTRICT,
    CONSTRAINT chk_tramite_modalidad     CHECK (es_presencial = 1 OR es_en_linea = 1),
    CONSTRAINT chk_tramite_duracion      CHECK (duracion_cantidad > 0),
    CONSTRAINT chk_tramite_duracion_par  CHECK ((duracion_cantidad IS NULL) = (unidad_tiempo_id IS NULL)),
    CONSTRAINT chk_tramite_calificacion  CHECK (calificacion BETWEEN 0 AND 5)
) ENGINE=InnoDB;

CREATE TABLE oficina (
    oficina_id      INT UNSIGNED      NOT NULL AUTO_INCREMENT,
    institucion_id  SMALLINT UNSIGNED NOT NULL,
    departamento_id TINYINT UNSIGNED  NULL,       -- solo 175 de 397 oficinas lo indican
    direccion       VARCHAR(400)      NOT NULL,
    telefono        VARCHAR(100)      NULL,
    CONSTRAINT pk_oficina PRIMARY KEY (oficina_id),
    CONSTRAINT uq_oficina_institucion_direccion UNIQUE (institucion_id, direccion),
    CONSTRAINT fk_oficina_institucion FOREIGN KEY (institucion_id)
        REFERENCES institucion (institucion_id) ON DELETE RESTRICT,
    CONSTRAINT fk_oficina_departamento FOREIGN KEY (departamento_id)
        REFERENCES departamento (departamento_id) ON DELETE RESTRICT
) ENGINE=InnoDB;

CREATE TABLE cuenta_bancaria (
    cuenta_id SMALLINT UNSIGNED NOT NULL AUTO_INCREMENT,
    numero    VARCHAR(20)       NOT NULL,
    banco_id  TINYINT UNSIGNED  NOT NULL,
    CONSTRAINT pk_cuenta_bancaria PRIMARY KEY (cuenta_id),
    CONSTRAINT uq_cuenta_numero   UNIQUE (numero),
    CONSTRAINT fk_cuenta_banco FOREIGN KEY (banco_id)
        REFERENCES banco (banco_id) ON DELETE RESTRICT,
    CONSTRAINT chk_cuenta_numero CHECK (numero REGEXP '^[0-9][0-9-]*[0-9]$')
) ENGINE=InnoDB;


-- 3) TABLAS QUE DEPENDEN DE TRÁMITE / OFICINA


CREATE TABLE horario (
    horario_id  INT UNSIGNED NOT NULL AUTO_INCREMENT,
    oficina_id  INT UNSIGNED NOT NULL,
    hora_inicio TIME         NOT NULL,
    hora_fin    TIME         NOT NULL,
    CONSTRAINT pk_horario PRIMARY KEY (horario_id),
    CONSTRAINT uq_horario_oficina_inicio UNIQUE (oficina_id, hora_inicio),
    CONSTRAINT fk_horario_oficina FOREIGN KEY (oficina_id)
        REFERENCES oficina (oficina_id) ON DELETE CASCADE,
    CONSTRAINT chk_horario_rango CHECK (hora_fin > hora_inicio)
) ENGINE=InnoDB;

CREATE TABLE tramite_requisito (
    tramite_id   INT UNSIGNED      NOT NULL,
    requisito_id INT UNSIGNED      NOT NULL,
    orden        SMALLINT UNSIGNED NOT NULL,
    CONSTRAINT pk_tramite_requisito PRIMARY KEY (tramite_id, requisito_id),
    CONSTRAINT fk_tr_tramite FOREIGN KEY (tramite_id)
        REFERENCES tramite (tramite_id) ON DELETE CASCADE,
    CONSTRAINT fk_tr_requisito FOREIGN KEY (requisito_id)
        REFERENCES requisito (requisito_id) ON DELETE RESTRICT,
    CONSTRAINT chk_tr_orden CHECK (orden > 0)
) ENGINE=InnoDB;

CREATE TABLE tramite_oficina (
    tramite_id INT UNSIGNED NOT NULL,
    oficina_id INT UNSIGNED NOT NULL,
    CONSTRAINT pk_tramite_oficina PRIMARY KEY (tramite_id, oficina_id),
    CONSTRAINT fk_to_tramite FOREIGN KEY (tramite_id)
        REFERENCES tramite (tramite_id) ON DELETE CASCADE,
    CONSTRAINT fk_to_oficina FOREIGN KEY (oficina_id)
        REFERENCES oficina (oficina_id) ON DELETE CASCADE
) ENGINE=InnoDB;

CREATE TABLE tramite_norma (
    tramite_id INT UNSIGNED NOT NULL,
    norma_id   INT UNSIGNED NOT NULL,
    CONSTRAINT pk_tramite_norma PRIMARY KEY (tramite_id, norma_id),
    CONSTRAINT fk_tn_tramite FOREIGN KEY (tramite_id)
        REFERENCES tramite (tramite_id) ON DELETE CASCADE,
    CONSTRAINT fk_tn_norma FOREIGN KEY (norma_id)
        REFERENCES norma (norma_id) ON DELETE RESTRICT
) ENGINE=InnoDB;

CREATE TABLE costo (
    costo_id      INT UNSIGNED      NOT NULL AUTO_INCREMENT,
    tramite_id    INT UNSIGNED      NOT NULL,
    concepto      VARCHAR(400)      NOT NULL,   -- si la fuente no lo trae: 'Sin concepto especificado'
    monto         DECIMAL(12,2)     NULL,
    moneda_id     TINYINT UNSIGNED  NULL,
    forma_pago_id TINYINT UNSIGNED  NOT NULL,
    cuenta_id     SMALLINT UNSIGNED NULL,
    CONSTRAINT pk_costo PRIMARY KEY (costo_id),
    CONSTRAINT fk_costo_tramite FOREIGN KEY (tramite_id)
        REFERENCES tramite (tramite_id) ON DELETE CASCADE,
    CONSTRAINT fk_costo_moneda FOREIGN KEY (moneda_id)
        REFERENCES moneda (moneda_id) ON DELETE RESTRICT,
    CONSTRAINT fk_costo_forma_pago FOREIGN KEY (forma_pago_id)
        REFERENCES forma_pago (forma_pago_id) ON DELETE RESTRICT,
    CONSTRAINT fk_costo_cuenta FOREIGN KEY (cuenta_id)
        REFERENCES cuenta_bancaria (cuenta_id) ON DELETE RESTRICT,
    CONSTRAINT chk_costo_monto        CHECK (monto >= 0),
    CONSTRAINT chk_costo_monto_moneda CHECK ((monto IS NULL) = (moneda_id IS NULL))
) ENGINE=InnoDB;

-- Verificación rápida: deben aparecer 17 tablas
SELECT COUNT(*) AS tablas_creadas
FROM information_schema.tables
WHERE table_schema = 'tramites_bo' AND table_type = 'BASE TABLE';
