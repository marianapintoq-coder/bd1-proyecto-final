-- =====================================================================
-- 01_creacion_esquema.sql
-- Proyecto: Trámites del Estado boliviano (gob.bo) – Base de Datos I, UCB
-- Motor   : MySQL 8.0 (InnoDB, utf8mb4)
-- Crea la base de datos y las 17 tablas con sus restricciones.
-- Se puede ejecutar varias veces: borra y vuelve a crear todo.
-- =====================================================================

DROP DATABASE IF EXISTS tramites_bo;
CREATE DATABASE tramites_bo
  CHARACTER SET utf8mb4
  COLLATE utf8mb4_0900_ai_ci;
USE tramites_bo;

-- ---------------------------------------------------------------------
-- 1. Catálogos (no dependen de otras tablas)
-- ---------------------------------------------------------------------

CREATE TABLE departamento (
  departamento_id TINYINT UNSIGNED NOT NULL AUTO_INCREMENT,
  nombre          VARCHAR(30)      NOT NULL,
  CONSTRAINT pk_departamento PRIMARY KEY (departamento_id),
  CONSTRAINT uq_departamento_nombre UNIQUE (nombre)
) ENGINE = InnoDB COMMENT = 'Los 9 departamentos de Bolivia';

CREATE TABLE categoria (
  categoria_id TINYINT UNSIGNED NOT NULL AUTO_INCREMENT,
  nombre       VARCHAR(40)      NOT NULL,
  CONSTRAINT pk_categoria PRIMARY KEY (categoria_id),
  CONSTRAINT uq_categoria_nombre UNIQUE (nombre)
) ENGINE = InnoDB COMMENT = 'Categoría del trámite (Educación, Salud, Justicia...)';

CREATE TABLE institucion (
  institucion_id SMALLINT UNSIGNED NOT NULL AUTO_INCREMENT,
  nombre         VARCHAR(120)      NOT NULL,
  sigla          VARCHAR(30)       NULL,
  correo         VARCHAR(120)      NULL,
  sitio_web      VARCHAR(200)      NULL,
  CONSTRAINT pk_institucion PRIMARY KEY (institucion_id),
  CONSTRAINT uq_institucion_nombre UNIQUE (nombre),
  CONSTRAINT ck_institucion_correo CHECK (correo IS NULL OR correo LIKE '%_@_%._%')
) ENGINE = InnoDB COMMENT = 'Entidad pública que ofrece trámites';

CREATE TABLE unidad_tiempo (
  unidad_tiempo_id    TINYINT UNSIGNED NOT NULL AUTO_INCREMENT,
  nombre              VARCHAR(10)      NOT NULL,
  equivalente_minutos INT UNSIGNED     NOT NULL,
  CONSTRAINT pk_unidad_tiempo PRIMARY KEY (unidad_tiempo_id),
  CONSTRAINT uq_unidad_tiempo_nombre UNIQUE (nombre),
  CONSTRAINT ck_unidad_tiempo_minutos CHECK (equivalente_minutos > 0)
) ENGINE = InnoDB COMMENT = 'minuto, hora, día, mes';

CREATE TABLE forma_pago (
  forma_pago_id TINYINT UNSIGNED NOT NULL AUTO_INCREMENT,
  nombre        VARCHAR(20)      NOT NULL,
  CONSTRAINT pk_forma_pago PRIMARY KEY (forma_pago_id),
  CONSTRAINT uq_forma_pago_nombre UNIQUE (nombre)
) ENGINE = InnoDB COMMENT = 'EFECTIVO, DEPOSITO, CPT';

CREATE TABLE moneda (
  moneda_id TINYINT UNSIGNED NOT NULL AUTO_INCREMENT,
  codigo    VARCHAR(5)       NOT NULL,
  nombre    VARCHAR(50)      NOT NULL,
  CONSTRAINT pk_moneda PRIMARY KEY (moneda_id),
  CONSTRAINT uq_moneda_codigo UNIQUE (codigo)
) ENGINE = InnoDB COMMENT = 'BS, UFV, SUS';

CREATE TABLE banco (
  banco_id TINYINT UNSIGNED NOT NULL AUTO_INCREMENT,
  nombre   VARCHAR(60)      NOT NULL,
  CONSTRAINT pk_banco PRIMARY KEY (banco_id),
  CONSTRAINT uq_banco_nombre UNIQUE (nombre)
) ENGINE = InnoDB;

CREATE TABLE requisito (
  requisito_id     INT UNSIGNED NOT NULL AUTO_INCREMENT,
  descripcion      TEXT         NOT NULL,
  descripcion_hash CHAR(64) GENERATED ALWAYS AS (SHA2(descripcion, 256)) STORED,
  CONSTRAINT pk_requisito PRIMARY KEY (requisito_id),
  CONSTRAINT uq_requisito_hash UNIQUE (descripcion_hash)
) ENGINE = InnoDB COMMENT = 'Catálogo de requisitos; el hash evita duplicados en textos largos';

CREATE TABLE norma (
  norma_id         INT UNSIGNED NOT NULL AUTO_INCREMENT,
  descripcion      TEXT         NOT NULL,
  descripcion_hash CHAR(64) GENERATED ALWAYS AS (SHA2(descripcion, 256)) STORED,
  CONSTRAINT pk_norma PRIMARY KEY (norma_id),
  CONSTRAINT uq_norma_hash UNIQUE (descripcion_hash)
) ENGINE = InnoDB COMMENT = 'Leyes, decretos y resoluciones que respaldan los trámites';

-- ---------------------------------------------------------------------
-- 2. Entidades principales
-- ---------------------------------------------------------------------

CREATE TABLE tramite (
  tramite_id          INT UNSIGNED      NOT NULL COMMENT 'Número del trámite en https://www.gob.bo/tramite/<id>',
  titulo              VARCHAR(255)      NOT NULL,
  descripcion         TEXT              NULL,
  procedimiento       TEXT              NULL,
  observaciones       TEXT              NULL,
  es_presencial       BOOLEAN           NOT NULL DEFAULT FALSE,
  es_en_linea         BOOLEAN           NOT NULL DEFAULT FALSE,
  duracion_cantidad   SMALLINT UNSIGNED NULL,
  unidad_tiempo_id    TINYINT UNSIGNED  NULL,
  calificacion        TINYINT UNSIGNED  NOT NULL DEFAULT 0,
  fecha_actualizacion DATETIME          NULL,
  institucion_id      SMALLINT UNSIGNED NOT NULL,
  categoria_id        TINYINT UNSIGNED  NOT NULL,
  CONSTRAINT pk_tramite PRIMARY KEY (tramite_id),
  CONSTRAINT uq_tramite_institucion_titulo UNIQUE (institucion_id, titulo),
  CONSTRAINT fk_tramite_institucion FOREIGN KEY (institucion_id)
    REFERENCES institucion (institucion_id) ON UPDATE CASCADE ON DELETE RESTRICT,
  CONSTRAINT fk_tramite_categoria FOREIGN KEY (categoria_id)
    REFERENCES categoria (categoria_id) ON UPDATE CASCADE ON DELETE RESTRICT,
  CONSTRAINT fk_tramite_unidad_tiempo FOREIGN KEY (unidad_tiempo_id)
    REFERENCES unidad_tiempo (unidad_tiempo_id) ON UPDATE RESTRICT ON DELETE RESTRICT,
  CONSTRAINT ck_tramite_modalidad CHECK (es_presencial = TRUE OR es_en_linea = TRUE),
  CONSTRAINT ck_tramite_calificacion CHECK (calificacion BETWEEN 0 AND 5),
  CONSTRAINT ck_tramite_duracion_positiva CHECK (duracion_cantidad IS NULL OR duracion_cantidad > 0),
  CONSTRAINT ck_tramite_duracion_completa CHECK ((duracion_cantidad IS NULL) = (unidad_tiempo_id IS NULL))
) ENGINE = InnoDB COMMENT = 'Trámite publicado en el portal gob.bo';

CREATE TABLE oficina (
  oficina_id      INT UNSIGNED      NOT NULL AUTO_INCREMENT,
  institucion_id  SMALLINT UNSIGNED NOT NULL,
  departamento_id TINYINT UNSIGNED  NULL,
  direccion       VARCHAR(400)      NOT NULL,
  telefono        VARCHAR(100)      NULL,
  CONSTRAINT pk_oficina PRIMARY KEY (oficina_id),
  CONSTRAINT uq_oficina_institucion_direccion UNIQUE (institucion_id, direccion),
  CONSTRAINT fk_oficina_institucion FOREIGN KEY (institucion_id)
    REFERENCES institucion (institucion_id) ON UPDATE CASCADE ON DELETE RESTRICT,
  CONSTRAINT fk_oficina_departamento FOREIGN KEY (departamento_id)
    REFERENCES departamento (departamento_id) ON UPDATE CASCADE ON DELETE RESTRICT
) ENGINE = InnoDB COMMENT = 'Oficina física de atención de una institución';

CREATE TABLE cuenta_bancaria (
  cuenta_id SMALLINT UNSIGNED NOT NULL AUTO_INCREMENT,
  numero    VARCHAR(20)       NOT NULL,
  banco_id  TINYINT UNSIGNED  NOT NULL,
  CONSTRAINT pk_cuenta_bancaria PRIMARY KEY (cuenta_id),
  CONSTRAINT uq_cuenta_numero UNIQUE (numero),
  CONSTRAINT fk_cuenta_banco FOREIGN KEY (banco_id)
    REFERENCES banco (banco_id) ON UPDATE CASCADE ON DELETE RESTRICT,
  CONSTRAINT ck_cuenta_numero CHECK (numero REGEXP '^[0-9][0-9-]*[0-9]$')
) ENGINE = InnoDB COMMENT = 'Cuenta institucional donde se depositan los pagos';

-- ---------------------------------------------------------------------
-- 3. Tablas dependientes y asociativas (N:M)
-- ---------------------------------------------------------------------

CREATE TABLE horario (
  horario_id  INT UNSIGNED NOT NULL AUTO_INCREMENT,
  oficina_id  INT UNSIGNED NOT NULL,
  hora_inicio TIME         NOT NULL,
  hora_fin    TIME         NOT NULL,
  CONSTRAINT pk_horario PRIMARY KEY (horario_id),
  CONSTRAINT uq_horario_oficina_inicio UNIQUE (oficina_id, hora_inicio),
  CONSTRAINT fk_horario_oficina FOREIGN KEY (oficina_id)
    REFERENCES oficina (oficina_id) ON UPDATE CASCADE ON DELETE CASCADE,
  CONSTRAINT ck_horario_rango CHECK (hora_fin > hora_inicio)
) ENGINE = InnoDB COMMENT = 'Turnos de atención de cada oficina';

CREATE TABLE tramite_requisito (
  tramite_id   INT UNSIGNED      NOT NULL,
  requisito_id INT UNSIGNED      NOT NULL,
  orden        SMALLINT UNSIGNED NOT NULL,
  CONSTRAINT pk_tramite_requisito PRIMARY KEY (tramite_id, requisito_id),
  CONSTRAINT fk_tr_tramite FOREIGN KEY (tramite_id)
    REFERENCES tramite (tramite_id) ON UPDATE CASCADE ON DELETE CASCADE,
  CONSTRAINT fk_tr_requisito FOREIGN KEY (requisito_id)
    REFERENCES requisito (requisito_id) ON UPDATE CASCADE ON DELETE RESTRICT,
  CONSTRAINT ck_tr_orden CHECK (orden > 0)
) ENGINE = InnoDB COMMENT = 'N:M trámite – requisito (con el orden en que se listan)';

CREATE TABLE tramite_oficina (
  tramite_id INT UNSIGNED NOT NULL,
  oficina_id INT UNSIGNED NOT NULL,
  CONSTRAINT pk_tramite_oficina PRIMARY KEY (tramite_id, oficina_id),
  CONSTRAINT fk_to_tramite FOREIGN KEY (tramite_id)
    REFERENCES tramite (tramite_id) ON UPDATE CASCADE ON DELETE CASCADE,
  CONSTRAINT fk_to_oficina FOREIGN KEY (oficina_id)
    REFERENCES oficina (oficina_id) ON UPDATE CASCADE ON DELETE CASCADE
) ENGINE = InnoDB COMMENT = 'N:M trámite – oficina donde se atiende';

CREATE TABLE tramite_norma (
  tramite_id INT UNSIGNED NOT NULL,
  norma_id   INT UNSIGNED NOT NULL,
  CONSTRAINT pk_tramite_norma PRIMARY KEY (tramite_id, norma_id),
  CONSTRAINT fk_tn_tramite FOREIGN KEY (tramite_id)
    REFERENCES tramite (tramite_id) ON UPDATE CASCADE ON DELETE CASCADE,
  CONSTRAINT fk_tn_norma FOREIGN KEY (norma_id)
    REFERENCES norma (norma_id) ON UPDATE CASCADE ON DELETE RESTRICT
) ENGINE = InnoDB COMMENT = 'N:M trámite – norma que lo respalda';

CREATE TABLE costo (
  costo_id      INT UNSIGNED      NOT NULL AUTO_INCREMENT,
  tramite_id    INT UNSIGNED      NOT NULL,
  concepto      VARCHAR(400)      NOT NULL,
  monto         DECIMAL(12,2)     NULL,
  moneda_id     TINYINT UNSIGNED  NULL,
  forma_pago_id TINYINT UNSIGNED  NOT NULL,
  cuenta_id     SMALLINT UNSIGNED NULL,
  CONSTRAINT pk_costo PRIMARY KEY (costo_id),
  CONSTRAINT fk_costo_tramite FOREIGN KEY (tramite_id)
    REFERENCES tramite (tramite_id) ON UPDATE CASCADE ON DELETE CASCADE,
  CONSTRAINT fk_costo_moneda FOREIGN KEY (moneda_id)
    REFERENCES moneda (moneda_id) ON UPDATE RESTRICT ON DELETE RESTRICT,
  CONSTRAINT fk_costo_forma_pago FOREIGN KEY (forma_pago_id)
    REFERENCES forma_pago (forma_pago_id) ON UPDATE CASCADE ON DELETE RESTRICT,
  CONSTRAINT fk_costo_cuenta FOREIGN KEY (cuenta_id)
    REFERENCES cuenta_bancaria (cuenta_id) ON UPDATE CASCADE ON DELETE RESTRICT,
  CONSTRAINT ck_costo_monto CHECK (monto IS NULL OR monto >= 0),
  CONSTRAINT ck_costo_monto_moneda CHECK ((monto IS NULL) = (moneda_id IS NULL))
) ENGINE = InnoDB COMMENT = 'Conceptos de pago de cada trámite';

-- Comprobación
SHOW TABLES;
