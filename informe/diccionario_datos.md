# Diccionario de datos – Trámites gob.bo

Motor: **MySQL 8.0**, InnoDB, `utf8mb4`.
Convenciones: `snake_case` en español. PK = clave primaria, FK = clave foránea, UQ = único, AI = AUTO_INCREMENT.

**Claves naturales vs. sustitutas**
- Base de datos: `tramites_bo`, collation `utf8mb4_0900_ai_ci` (no distingue tildes ni mayúsculas en UNIQUE).
- **Natural:** `tramite.tramite_id`, que es el número del trámite en el portal (`/tramite/851` → 851). Es estable, único y permite reconstruir la URL.
- **Sustitutas (AI):** el resto. Los nombres, direcciones y textos de requisitos son largos y pueden corregirse; usarlos como PK haría pesadas las FK.
- `requisito` y `norma` tienen textos de hasta 1.709 y 752 caracteres. MySQL no permite UNIQUE directo sobre textos tan largos, así que se usa una **columna generada** con su hash SHA-256 y se le pone UNIQUE.

---

## departamento
| Columna | Descripción | Tipo | Nulo | Clave | Restricciones |
|---|---|---|---|---|---|
| departamento_id | Identificador | TINYINT UNSIGNED | No | PK | AI |
| nombre | Departamento de Bolivia (Chuquisaca, La Paz, Cochabamba, Oruro, Potosí, Tarija, Santa Cruz, Beni, Pando) | VARCHAR(30) | No | UQ | — |

## categoria
| Columna | Descripción | Tipo | Nulo | Clave | Restricciones |
|---|---|---|---|---|---|
| categoria_id | Identificador | TINYINT UNSIGNED | No | PK | AI |
| nombre | Categoría del trámite (Educación, Salud, Justicia…; 11 valores) | VARCHAR(40) | No | UQ | — |

## institucion
| Columna | Descripción | Tipo | Nulo | Clave | Restricciones |
|---|---|---|---|---|---|
| institucion_id | Identificador | SMALLINT UNSIGNED | No | PK | AI |
| nombre | Nombre de la institución sin la sigla | VARCHAR(120) | No | UQ | — |
| sigla | Sigla (SIN, SEGIP, UMSS…) | VARCHAR(30) | Sí | — | 24 instituciones no tienen sigla |
| correo | Correo de contacto institucional | VARCHAR(120) | Sí | — | CHECK (correo IS NULL OR correo LIKE '%_@_%._%'); 24 filas "Sin correo electrónico" → NULL |
| sitio_web | Página web | VARCHAR(200) | Sí | — | — |

## unidad_tiempo
| Columna | Descripción | Tipo | Nulo | Clave | Restricciones |
|---|---|---|---|---|---|
| unidad_tiempo_id | Identificador | TINYINT UNSIGNED | No | PK | AI |
| nombre | minuto, hora, día, mes | VARCHAR(10) | No | UQ | — |
| equivalente_minutos | Minutos que equivale una unidad (1, 60, 1440, 43200) | INT UNSIGNED | No | — | CHECK (equivalente_minutos > 0) |

## tramite
| Columna | Descripción | Tipo | Nulo | Clave | Restricciones |
|---|---|---|---|---|---|
| tramite_id | Número del trámite en gob.bo | INT UNSIGNED | No | PK | — |
| titulo | Nombre del trámite | VARCHAR(255) | No | — | UQ(institucion_id, titulo): el mismo título existe en distintas instituciones |
| descripcion | Para qué sirve | TEXT | Sí | — | 63 nulos en la fuente |
| procedimiento | Pasos a seguir | TEXT | Sí | — | — |
| observaciones | Notas adicionales | TEXT | Sí | — | — |
| es_presencial | Se hace en oficina | BOOLEAN | No | — | DEFAULT 0 |
| es_en_linea | Se hace por internet | BOOLEAN | No | — | DEFAULT 0; CHECK (es_presencial = 1 OR es_en_linea = 1) |
| duracion_cantidad | Tiempo estimado (número) | SMALLINT UNSIGNED | Sí | — | CHECK (duracion_cantidad > 0) |
| unidad_tiempo_id | Unidad de la duración | TINYINT UNSIGNED | Sí | FK → unidad_tiempo | CHECK ((duracion_cantidad IS NULL) = (unidad_tiempo_id IS NULL)) |
| calificacion | Calificación promedio de usuarios (0 = sin calificar) | TINYINT UNSIGNED | No | — | DEFAULT 0, CHECK (calificacion BETWEEN 0 AND 5) |
| fecha_actualizacion | Última actualización en el portal | DATETIME | Sí | — | Fuente: `DD-MM-AAAA hh:mm` → `STR_TO_DATE(x, '%d-%m-%Y %H:%i')` |
| institucion_id | Institución responsable | SMALLINT UNSIGNED | No | FK → institucion | ON DELETE RESTRICT |
| categoria_id | Categoría | TINYINT UNSIGNED | No | FK → categoria | ON DELETE RESTRICT |

> Una FK que tiene acción `CASCADE` o `SET NULL` no puede usarse dentro de un CHECK en MySQL. Por eso `unidad_tiempo_id` usa `ON DELETE RESTRICT`.

## requisito
| Columna | Descripción | Tipo | Nulo | Clave | Restricciones |
|---|---|---|---|---|---|
| requisito_id | Identificador | INT UNSIGNED | No | PK | AI |
| descripcion | Texto limpio del requisito (sin numeración ni puntuación final) | TEXT | No | — | — |
| descripcion_hash | Hash para evitar requisitos duplicados | CHAR(64) | No | UQ | `GENERATED ALWAYS AS (SHA2(descripcion, 256)) STORED` |

## tramite_requisito (asociativa N:M)
| Columna | Descripción | Tipo | Nulo | Clave | Restricciones |
|---|---|---|---|---|---|
| tramite_id | Trámite | INT UNSIGNED | No | PK, FK → tramite | ON DELETE CASCADE |
| requisito_id | Requisito | INT UNSIGNED | No | PK, FK → requisito | ON DELETE RESTRICT |
| orden | Posición del requisito en la lista | SMALLINT UNSIGNED | No | — | CHECK (orden > 0) |

> Si un mismo requisito aparece dos veces en un trámite, se carga una sola vez (se documenta).

## oficina
| Columna | Descripción | Tipo | Nulo | Clave | Restricciones |
|---|---|---|---|---|---|
| oficina_id | Identificador | INT UNSIGNED | No | PK | AI |
| institucion_id | Institución dueña de la oficina | SMALLINT UNSIGNED | No | FK → institucion | ON DELETE RESTRICT |
| departamento_id | Departamento donde está la oficina (si la fuente lo indica) | TINYINT UNSIGNED | Sí | FK → departamento | ON DELETE RESTRICT |
| direccion | Dirección física | VARCHAR(400) | No | — | UQ(institucion_id, direccion) |
| telefono | Teléfono(s) de la oficina | VARCHAR(100) | Sí | — | — |

## horario
| Columna | Descripción | Tipo | Nulo | Clave | Restricciones |
|---|---|---|---|---|---|
| horario_id | Identificador | INT UNSIGNED | No | PK | AI |
| oficina_id | Oficina | INT UNSIGNED | No | FK → oficina | ON DELETE CASCADE |
| hora_inicio | Inicio del turno | TIME | No | — | UQ(oficina_id, hora_inicio) |
| hora_fin | Fin del turno | TIME | No | — | CHECK (hora_fin > hora_inicio) |

## tramite_oficina (asociativa N:M)
| Columna | Descripción | Tipo | Nulo | Clave | Restricciones |
|---|---|---|---|---|---|
| tramite_id | Trámite | INT UNSIGNED | No | PK, FK → tramite | ON DELETE CASCADE |
| oficina_id | Oficina donde se atiende | INT UNSIGNED | No | PK, FK → oficina | ON DELETE CASCADE |

## forma_pago
| Columna | Descripción | Tipo | Nulo | Clave | Restricciones |
|---|---|---|---|---|---|
| forma_pago_id | Identificador | TINYINT UNSIGNED | No | PK | AI |
| nombre | EFECTIVO, DEPOSITO, CPT (Comprobante de Pago de Trámite) | VARCHAR(20) | No | UQ | — |

## moneda
| Columna | Descripción | Tipo | Nulo | Clave | Restricciones |
|---|---|---|---|---|---|
| moneda_id | Identificador | TINYINT UNSIGNED | No | PK | AI |
| codigo | BS, UFV, SUS | VARCHAR(5) | No | UQ | — |
| nombre | Bolivianos, Unidades de Fomento de Vivienda, Dólares | VARCHAR(50) | No | — | — |

## banco
| Columna | Descripción | Tipo | Nulo | Clave | Restricciones |
|---|---|---|---|---|---|
| banco_id | Identificador | TINYINT UNSIGNED | No | PK | AI |
| nombre | Nombre del banco (en la fuente: Banco Unión) | VARCHAR(60) | No | UQ | — |

## cuenta_bancaria
| Columna | Descripción | Tipo | Nulo | Clave | Restricciones |
|---|---|---|---|---|---|
| cuenta_id | Identificador | SMALLINT UNSIGNED | No | PK | AI |
| numero | Número de cuenta limpio (sin espacios ni texto) | VARCHAR(20) | No | UQ | CHECK (numero REGEXP '^[0-9][0-9-]*[0-9]$') |
| banco_id | Banco | TINYINT UNSIGNED | No | FK → banco | ON DELETE RESTRICT |

> Son cuentas **institucionales** publicadas en el portal, no datos personales.

## costo
| Columna | Descripción | Tipo | Nulo | Clave | Restricciones |
|---|---|---|---|---|---|
| costo_id | Identificador | INT UNSIGNED | No | PK | AI |
| tramite_id | Trámite al que corresponde | INT UNSIGNED | No | FK → tramite | ON DELETE CASCADE |
| concepto | Concepto de pago (arancel, legalización…) | VARCHAR(400) | No | — | Si la fuente no lo trae: "Sin concepto especificado" |
| monto | Importe | DECIMAL(12,2) | Sí | — | CHECK (monto >= 0); 251 costos sin monto en la fuente |
| moneda_id | Moneda del monto | TINYINT UNSIGNED | Sí | FK → moneda | ON DELETE RESTRICT; CHECK ((monto IS NULL) = (moneda_id IS NULL)) |
| forma_pago_id | Forma de pago | TINYINT UNSIGNED | No | FK → forma_pago | ON DELETE RESTRICT |
| cuenta_id | Cuenta de depósito (si aplica) | SMALLINT UNSIGNED | Sí | FK → cuenta_bancaria | ON DELETE RESTRICT |

## norma
| Columna | Descripción | Tipo | Nulo | Clave | Restricciones |
|---|---|---|---|---|---|
| norma_id | Identificador | INT UNSIGNED | No | PK | AI |
| descripcion | Ley, decreto o resolución que respalda el trámite | TEXT | No | — | — |
| descripcion_hash | Hash para evitar duplicados | CHAR(64) | No | UQ | `GENERATED ALWAYS AS (SHA2(descripcion, 256)) STORED` |

## tramite_norma (asociativa N:M)
| Columna | Descripción | Tipo | Nulo | Clave | Restricciones |
|---|---|---|---|---|---|
| tramite_id | Trámite | INT UNSIGNED | No | PK, FK → tramite | ON DELETE CASCADE |
| norma_id | Norma | INT UNSIGNED | No | PK, FK → norma | ON DELETE RESTRICT |

---

## Orden de creación y carga

1. `departamento`, `categoria`, `institucion`, `unidad_tiempo`, `forma_pago`, `moneda`, `banco`, `requisito`, `norma`
2. `tramite`, `oficina`, `cuenta_bancaria`
3. `horario`, `tramite_requisito`, `tramite_oficina`, `tramite_norma`, `costo`

## Uso de ON DELETE

- **CASCADE** en las tablas que dependen de un trámite (requisitos, oficinas, normas y costos del trámite) y en `horario`: si se borra el trámite o la oficina, esas filas ya no tienen sentido.
- **RESTRICT** en los catálogos e instituciones: no se puede borrar una institución, categoría o cuenta que esté en uso.
