# Normalización – Trámites del Estado boliviano (gob.bo)

Responsable: Mariana Pinto (Integrante de modelado)
Fuente: *Trámites del portal único de trámites de Bolivia (gob.bo)*, publicado en Hugging Face (`strymsg/gob.bo`), archivo `gobbo_tramites_pre.csv`, licencia **CC BY 4.0**.
Volumen analizado: **1.315 trámites**, **26 columnas**, **125 nombres de institución** (124 instituciones reales), **11 categorías**, oficinas en los **9 departamentos**.
Motor objetivo: **MySQL 8**.

> Todas las cifras de este documento se obtuvieron analizando el archivo original con `scripts/transformacion/transformar.py`, que también genera `datos/transformados/reporte_limpieza.md`.

---

## 0. Estado inicial

### 0.1 Relación original

Cada fila es **un trámite**, y dentro de varias celdas hay **listas** de requisitos, oficinas, horarios, costos y normas.

```
TRAMITES_RAW( titulo, institucion, descripcion, contacto, web,
              es_presencial, es_en_linea, requisitos, procedimiento,
              num_ubicaciones, ubicaciones, info_adicional,
              ultima_actualizacion, observaciones,
              costo_descripcion, costo_montos, costo_formas, costo_conceptos,
              costo_ctas_bancarias, costo_bancos,
              calificacion, url, categoria, duracion, marco_legal,
              horarios_atencion )
```

### 0.2 Claves candidatas

| Clave | Comprobación |
|---|---|
| `{url}` | 1.315 valores distintos en 1.315 filas. Termina en un número (`https://www.gob.bo/tramite/851`) que es el **identificador del trámite** en el portal. |
| `{titulo}` | **No es clave.** Hay 3 títulos que se repiten en instituciones distintas si se ignoran tildes y mayúsculas (p. ej. "DIPLOMA ACADEMICO" de la UMSS y "DIPLOMA ACADÉMICO" de la UATF). |
| `{institucion, titulo}` | Sin repeticiones: es **clave candidata**. Se declara como `UNIQUE(institucion_id, titulo)`. |

Se elige como clave el **identificador numérico extraído de la URL** (`tramite_id`).

### 0.3 Dependencias funcionales

| # | Dependencia | Verificación con los datos |
|---|---|---|
| DF1 | `tramite_id → titulo, descripcion, institucion, categoria, es_presencial, es_en_linea, procedimiento, duracion, calificacion, ultima_actualizacion, observaciones` | Clave de la tabla. |
| DF2 | `institucion → contacto, web` | ✔ 0 instituciones con más de un correo o sitio web. 24 filas dicen "Sin correo electrónico". |
| DF3 | `(institucion, direccion_oficina) → telefono, departamento` | ✔ 0 violaciones en 397 oficinas distintas. |
| DF4 | `(direccion_oficina, hora_inicio) → hora_fin` | Horarios propios de cada oficina. |
| DF5 | `cuenta_bancaria → banco` | ✔ Todas las cuentas son del Banco Unión. |
| DF6 | `unidad_tiempo → equivalente_en_minutos` | 1 hora = 60, 1 día = 1.440, etc. |
| DF7 | `tramite_id → url`, `tramite_id → num_ubicaciones`, `tramite_id → info_adicional` | Columnas **derivadas**: se pueden calcular a partir de otros datos (ver 0.5). |

**Dependencias multivaluadas** (un trámite tiene **varios** valores):
`tramite_id ↠ requisito`, `tramite_id ↠ oficina`, `tramite_id ↠ costo`, `tramite_id ↠ norma`.

### 0.4 Problemas de la tabla original

**Grupos repetitivos y valores no atómicos**

| Columna | Problema | Datos |
|---|---|---|
| `requisitos` | Lista separada por saltos de línea, con numeración ("2.- …") y comas sobrantes. | 10.517 requisitos; hasta 94 en un solo trámite. |
| `ubicaciones` | Varias oficinas en una celda, cada una con departamento (a veces), dirección, teléfono y horario. | 3.500 menciones de oficinas, pero solo **397 oficinas distintas**; 175 indican el departamento. |
| `costo_descripcion` | Varios costos en una celda, cada uno con concepto, forma de pago, cuenta y monto. | 1.384 costos. |
| `costo_montos`, `costo_formas`, `costo_conceptos`, `costo_ctas_bancarias`, `costo_bancos` | **Listas paralelas** que repiten lo que ya está en `costo_descripcion`. | Ej.: "Banco Unión" se repite hasta 38 veces en una celda. |
| `horarios_atencion` | Lista de horarios que repite lo que ya está en `ubicaciones`. | — |
| `marco_legal` | Varias normas en un solo texto ("R.M. N° 928/2015 R.M. N° 710/2016 …"). | — |
| `costo_montos` | Monto y moneda juntos ("78 BS", "450 UFV"). | Monedas: BS, UFV, SUS. |
| `duracion` | Cantidad y unidad juntas ("5 dias", "24 horas"). | 61 valores distintos; unidades: minutos, horas, días, meses. |
| `institucion` | Nombre y sigla juntos ("Servicio de Impuestos Nacionales - SIN"). | 24 instituciones sin sigla. |

**Anomalías**

| Tipo | Ejemplo real |
|---|---|
| **Inserción** | No se puede registrar una institución, una oficina o una cuenta bancaria si no tiene ningún trámite publicado. |
| **Actualización** | El Ministerio de Educación tiene 170 trámites: si cambia su correo, hay que modificar 170 filas. Una oficina aparece en muchos trámites: si cambia su teléfono, hay que corregirlo en cada celda `ubicaciones`. |
| **Eliminación** | Si se elimina el único trámite de una institución, se pierden su correo, su sitio web y sus oficinas. |
| **Inconsistencia** | `num_ubicaciones` no coincide con las oficinas listadas en 4 trámites. El "Ministerio de Desarrollo Rural y Tierras" aparece con dos siglas distintas (MDRyT y MINDRT). |

### 0.5 Problemas de calidad (insumo para la limpieza)

| Problema | Cantidad | Regla de limpieza propuesta |
|---|---|---|
| `marco_legal` contiene "Última actualización de la Información: …" (dato de otro campo, mal extraído). | 304 | Mover a `NULL`; la fecha ya está en `ultima_actualizacion`. |
| `marco_legal` contiene "Observaciones: …". | 153 | Mover el texto a `observaciones` si está vacío; si no, `NULL`. |
| Costos sin monto. | 251 | Conservar con `monto = NULL` y `moneda = NULL`; no se eliminan. |
| Costos sin concepto. | 328 | Concepto = "Sin concepto especificado". |
| Contacto "Sin correo electrónico". | 24 filas | `correo = NULL`. |
| Institución escrita con dos siglas (MDRyT / MINDRT). | 1 | Se unifica en una sola institución. |
| Requisito repetido dentro del mismo trámite. | 650 | Se carga una sola vez por trámite. |
| Costos totalmente vacíos (sin concepto, forma ni monto). | 70 | No se cargan; se documentan en el informe. |
| Montos con punto ambiguo ("6.112 BS" vs. "38.50 BS"). | 12 con formato `9.999` | `9.999` = separador de miles; `999.99` = decimales. |
| Cuentas con espacios o texto ("1- 3400897", "1-4668220 (Banco Union)", "-"). | — | Quitar espacios y texto; "-" o vacío = sin cuenta (`NULL`). |
| Requisitos con numeración y comas sobrantes ("3.- fotocopia de carnet de identidad.,"). | — | Quitar numeración y puntuación final, y unificar espacios. |
| `num_ubicaciones` inconsistente. | 4 | **No se guarda**: se calcula con `COUNT(*)` en `tramite_oficina`. |
| Valores nulos: `descripcion` 63, `requisitos` 82, `procedimiento` 194, `duracion` 472, `ultima_actualizacion` 71. | — | Se permiten `NULL` en esas columnas. |

### 0.6 Columnas derivadas o redundantes que se eliminan

| Columna | Por qué no se guarda |
|---|---|
| `url` | Es `'https://www.gob.bo/tramite/' + tramite_id`; se reconstruye en una vista. |
| `num_ubicaciones` | Es un conteo de oficinas y además es inconsistente. |
| `info_adicional` | Concatena duración, marco legal y observaciones, que ya tienen su propia columna. |
| `costo_montos`, `costo_formas`, `costo_conceptos`, `costo_ctas_bancarias`, `costo_bancos` | Repiten lo que ya está en `costo_descripcion`. |
| `horarios_atencion` | Repite los horarios que ya están en `ubicaciones`. |

---

## 1. Primera forma normal (1FN)

**Condición:** valores atómicos y sin grupos repetitivos.

1. **Valores atómicos:**
   - `institucion` → `nombre_institucion` + `sigla`
   - `duracion` → `duracion_cantidad` + `unidad_tiempo`
   - monto → `monto` (número) + `moneda`
   - horario "08:30 - 16:30" → `hora_inicio` + `hora_fin`
   - `url` → `tramite_id` (número)
2. **Grupos repetitivos:** cada lista se convierte en filas de una relación nueva, con su propia clave:

```
TRAMITE( tramite_id, titulo, descripcion, procedimiento, observaciones,
         es_presencial, es_en_linea, duracion_cantidad, unidad_tiempo,
         calificacion, fecha_actualizacion,
         nombre_institucion, sigla, contacto, web, categoria )
PK = tramite_id

TRAMITE_REQUISITO( tramite_id, orden, requisito )
PK = (tramite_id, orden)

TRAMITE_OFICINA_1FN( tramite_id, direccion, nombre_institucion, departamento, telefono, hora_inicio, hora_fin )
PK = (tramite_id, direccion, hora_inicio)

TRAMITE_COSTO( tramite_id, nro_costo, concepto, monto, moneda, forma_pago, cuenta, banco )
PK = (tramite_id, nro_costo)

TRAMITE_NORMA( tramite_id, norma )
PK = (tramite_id, norma)
```

**¿Qué resuelve?** Ya se pueden consultar, contar y filtrar requisitos, oficinas, costos y normas uno por uno (por ejemplo, "trámites que cuestan más de 100 Bs"). Las anomalías de 0.4 **siguen** existiendo.

---

## 2. Segunda forma normal (2FN)

**Condición:** 1FN y sin dependencias parciales respecto de una clave compuesta.

| Relación | Clave | ¿Dependencia parcial? |
|---|---|---|
| TRAMITE | `tramite_id` (simple) | No puede haber: la clave es de un solo atributo. |
| TRAMITE_REQUISITO | `(tramite_id, orden)` | No: el requisito depende de ambos. |
| **TRAMITE_OFICINA_1FN** | `(tramite_id, direccion, hora_inicio)` | **Sí:** `direccion → nombre_institucion, departamento, telefono` (DF3) y `(direccion, hora_inicio) → hora_fin` (DF4). **Ninguno** depende del trámite. |
| TRAMITE_COSTO | `(tramite_id, nro_costo)` | No: todos los atributos dependen del costo completo. |
| TRAMITE_NORMA | `(tramite_id, norma)` | No tiene atributos no primos. |

**Descomposición de TRAMITE_OFICINA_1FN:**

```
OFICINA( direccion, nombre_institucion, departamento, telefono )   PK = direccion*
HORARIO( direccion, hora_inicio, hora_fin )          PK = (direccion, hora_inicio)
TRAMITE_OFICINA( tramite_id, direccion )             PK = (tramite_id, direccion)
```

\* En el esquema físico la oficina recibe una clave sustituta (`oficina_id`), porque la dirección es un texto largo.

**¿Qué resuelve?** Las 3.500 menciones de oficinas pasan a ser **397 oficinas** guardadas una sola vez. Cambiar el teléfono o el horario de una oficina es **una sola fila**. Se resuelve la relación **N:M entre trámite y oficina** con la entidad asociativa `TRAMITE_OFICINA`.

---

## 3. Tercera forma normal (3FN)

**Condición:** 2FN y sin dependencias transitivas.

| Relación | Transitiva | Solución |
|---|---|---|
| TRAMITE | `tramite_id → nombre_institucion → sigla, contacto, web` (DF2) | Nueva tabla **INSTITUCION**. |
| TRAMITE | `tramite_id → categoria` (texto repetido 11 valores) | Catálogo **CATEGORIA**. |
| OFICINA | `departamento` (texto repetido, 9 valores) | Catálogo **DEPARTAMENTO**. |
| TRAMITE | `tramite_id → unidad_tiempo → equivalente_minutos` (DF6) | Catálogo **UNIDAD_TIEMPO**. |
| TRAMITE_COSTO | `(tramite_id, nro_costo) → cuenta → banco` (DF5) | Nueva tabla **CUENTA_BANCARIA** y catálogo **BANCO**. |
| TRAMITE_COSTO | `forma_pago`, `moneda` (dominios cerrados repetidos) | Catálogos **FORMA_PAGO** y **MONEDA**. |
| TRAMITE_REQUISITO | El mismo texto de requisito se repite en muchos trámites (p. ej. "Fotocopia de carnet de identidad" en más de 100). | Catálogo **REQUISITO**; `TRAMITE_REQUISITO` guarda solo la referencia y el orden. |
| TRAMITE_NORMA | La misma norma ("Ley No 370 de Migración…") se repite en muchos trámites. | Catálogo **NORMA**. |

**Esquema en 3FN:**

```
DEPARTAMENTO(departamento_id, nombre)
CATEGORIA(categoria_id, nombre)
INSTITUCION(institucion_id, nombre, sigla, correo, sitio_web)
UNIDAD_TIEMPO(unidad_tiempo_id, nombre, equivalente_minutos)
TRAMITE(tramite_id, titulo, descripcion, procedimiento, observaciones, es_presencial,
        es_en_linea, duracion_cantidad, unidad_tiempo_id, calificacion,
        fecha_actualizacion, institucion_id, categoria_id)
REQUISITO(requisito_id, descripcion)
TRAMITE_REQUISITO(tramite_id, requisito_id, orden)
OFICINA(oficina_id, institucion_id, departamento_id, direccion, telefono)
HORARIO(horario_id, oficina_id, hora_inicio, hora_fin)
TRAMITE_OFICINA(tramite_id, oficina_id)
FORMA_PAGO(forma_pago_id, nombre)
MONEDA(moneda_id, codigo, nombre)
BANCO(banco_id, nombre)
CUENTA_BANCARIA(cuenta_id, numero, banco_id)
COSTO(costo_id, tramite_id, concepto, monto, moneda_id, forma_pago_id, cuenta_id)
NORMA(norma_id, descripcion)
TRAMITE_NORMA(tramite_id, norma_id)
```

**Justificación de 3FN:** en cada tabla, los atributos no clave dependen **solo** de la clave. Por ejemplo, en TRAMITE el correo de la institución ya no está, porque depende de la institución y no del trámite; en COSTO el banco ya no está, porque depende de la cuenta y no del costo.

**¿Qué resuelve?** Se puede registrar una institución, cuenta o norma sin trámites (inserción). Cambiar el correo del Ministerio de Educación es 1 fila en vez de 170 (actualización). Eliminar un trámite ya no borra la institución, sus oficinas ni sus cuentas (eliminación).

---

## 4. Forma normal de Boyce-Codd (BCNF)

**Condición:** todo determinante de una DF no trivial es superclave.

| Tabla | Determinantes | ¿Superclave? |
|---|---|---|
| departamento, categoria, forma_pago, banco | `id`, `nombre` | Sí (PK y UNIQUE) |
| moneda | `moneda_id`, `codigo` | Sí |
| unidad_tiempo | `unidad_tiempo_id`, `nombre` | Sí |
| institucion | `institucion_id`, `nombre` | Sí |
| tramite | `tramite_id`, `(institucion_id, titulo)` | Sí (ambos son claves candidatas: PK y UNIQUE) |
| requisito, norma | `id`, `descripcion` | Sí (UNIQUE por hash, ver diccionario) |
| tramite_requisito | `(tramite_id, requisito_id)` | Sí |
| oficina | `oficina_id`, `(institucion_id, direccion)` | Sí |
| horario | `horario_id`, `(oficina_id, hora_inicio)` | Sí |
| cuenta_bancaria | `cuenta_id`, `numero` | Sí |
| costo | `costo_id` | Sí |
| tramite_oficina, tramite_norma | clave completa | Sí (sin atributos no primos) |

**Conclusión: todas las tablas están en BCNF.**

**Por qué la oficina se identifica con `(institucion_id, direccion)` y no solo con la dirección:** en los datos hay **4 direcciones compartidas por más de una institución** (edificios donde funcionan varias entidades). Por lo tanto `direccion → institucion` **no** se cumple, y la dirección sola no puede ser clave. La clave alternativa correcta es `(institucion_id, direccion)`, declarada como UNIQUE, y la tabla queda en BCNF.

**Nota sobre cuentas compartidas:** 2 cuentas bancarias aparecen en trámites de **más de una institución**. Por eso `cuenta_bancaria` **no** tiene `institucion_id`: si lo tuviera, `numero → institucion_id` no se cumpliría.

---

## 5. Descomposición sin pérdida y preservación de dependencias

**Sin pérdida (teorema de Heath):** cada división se hizo sobre un atributo que es **clave** en una de las tablas resultantes (`tramite_id`, `institucion`, `direccion`/`oficina_id`, `cuenta`, `requisito`, `norma`). Por eso el JOIN reconstruye la información original.

Comprobación práctica (Anexo A):
- `SELECT COUNT(*) FROM tramite` debe dar el número de trámites cargados (1.315 si no se descarta ninguno).
- La cantidad de requisitos por trámite reconstruida con `tramite_requisito` debe coincidir con la cantidad de líneas de `requisitos` en el original.
- Lo mismo para costos y oficinas.

**Preservación de dependencias:**

| DF | Tabla donde se controla |
|---|---|
| DF1 | `tramite` |
| DF2 | `institucion` |
| DF3 | `oficina` (incluye el departamento) |
| DF4 | `horario` |
| DF5 | `cuenta_bancaria` |
| DF6 | `unidad_tiempo` |
| DF7 | Ya no existen: las columnas derivadas se calculan en vistas. |

Todas las dependencias se preservan.

---

## 6. Esquema relacional final (17 tablas)

```
departamento(departamento_id PK, nombre UQ)
categoria(categoria_id PK, nombre UQ)
institucion(institucion_id PK, nombre UQ, sigla, correo, sitio_web)
unidad_tiempo(unidad_tiempo_id PK, nombre UQ, equivalente_minutos)
tramite(tramite_id PK, titulo, descripcion, procedimiento, observaciones,
        es_presencial, es_en_linea, duracion_cantidad, unidad_tiempo_id FK,
        calificacion, fecha_actualizacion, institucion_id FK, categoria_id FK,
        UQ(institucion_id, titulo))
requisito(requisito_id PK, descripcion, descripcion_hash UQ)
tramite_requisito(tramite_id FK, requisito_id FK, orden)  PK(tramite_id, requisito_id)
oficina(oficina_id PK, institucion_id FK, departamento_id FK, direccion, telefono, UQ(institucion_id, direccion))
horario(horario_id PK, oficina_id FK, hora_inicio, hora_fin, UQ(oficina_id, hora_inicio))
tramite_oficina(tramite_id FK, oficina_id FK)  PK(tramite_id, oficina_id)
forma_pago(forma_pago_id PK, nombre UQ)
moneda(moneda_id PK, codigo UQ, nombre)
banco(banco_id PK, nombre UQ)
cuenta_bancaria(cuenta_id PK, numero UQ, banco_id FK)
costo(costo_id PK, tramite_id FK, concepto, monto, moneda_id FK, forma_pago_id FK, cuenta_id FK)
norma(norma_id PK, descripcion, descripcion_hash UQ)
tramite_norma(tramite_id FK, norma_id FK)  PK(tramite_id, norma_id)
```

Tipos y restricciones: ver `diccionario_datos.md`.

---

## Anexo A – Comprobación de la transformación

1. `python scripts/transformacion/transformar.py` vuelve a generar las tablas desde el CSV original y escribe todas las cifras en `datos/transformados/reporte_limpieza.md`.
2. Al final de `scripts/02_carga_datos.sql` hay una consulta que compara las filas cargadas en MySQL con las esperadas. Todas deben decir **OK**.

Filas resultantes: departamento 9 · categoria 11 · institucion 124 · unidad_tiempo 4 · forma_pago 3 · moneda 3 · banco 1 · requisito 6.944 · norma 382 · **tramite 1.315** · oficina 397 · cuenta_bancaria 50 · horario 605 · tramite_requisito 9.863 · tramite_oficina 3.500 · tramite_norma 1.134 · costo 1.314.

Reconstrucción sin pérdida (debe devolver 1.315):

```sql
SELECT COUNT(*) FROM tramite t
JOIN institucion i ON i.institucion_id = t.institucion_id
JOIN categoria c   ON c.categoria_id   = t.categoria_id;
```
