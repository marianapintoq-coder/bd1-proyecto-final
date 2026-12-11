# Normalización – Superstore (Integrante 2: Mariana Pinto)

Fuente: *Superstore Dataset* (Kaggle, `vivek468/superstore-dataset-final`), 9.994 filas y 21 columnas, ventas de una tienda de EE. UU. (2014–2017).
Motor objetivo: **MySQL 8** (compatible con PostgreSQL con cambios mínimos).

> ⚠️ Las dependencias marcadas con **[verificar]** deben comprobarse con las consultas del **Anexo A** una vez cargado el CSV en la tabla de staging `superstore_raw`. Si alguna no se cumple, se documenta como anomalía de la fuente y se aplica la regla de limpieza indicada.

---

## 0. Estado inicial

### 0.1 Relación original (una sola tabla plana)

```
SUPERSTORE( row_id, order_id, order_date, ship_date, ship_mode,
            customer_id, customer_name, segment,
            country, city, state, postal_code, region,
            product_id, category, sub_category, product_name,
            sales, quantity, discount, profit )
```

Cada fila representa **una línea de un pedido** (un producto dentro de un pedido). Los datos del pedido, del cliente, de la ubicación y del producto se **repiten** en cada línea.

### 0.2 Claves candidatas

| Clave | Comentario |
|---|---|
| `{row_id}` | Identificador artificial de la fuente (número de fila). Único, pero no tiene significado de negocio. |
| `{order_id, product_id}` | Clave natural: un producto aparece una vez por pedido. **[verificar – Q1]** |

Para el análisis de normalización se usa la clave natural **`{order_id, product_id}`**, porque es la que revela las dependencias parciales.

### 0.3 Dependencias funcionales (DF)

| # | Dependencia | Significado |
|---|---|---|
| DF1 | `order_id → order_date, ship_date, ship_mode, customer_id, postal_code` | Un pedido tiene una fecha, un envío, un cliente y una dirección de entrega. **[verificar – Q2]** |
| DF2 | `customer_id → customer_name, segment` | Datos propios del cliente. **[verificar – Q3]** |
| DF3 | `product_id → product_name, sub_category` | Datos propios del producto. **[verificar – Q4]** |
| DF4 | `sub_category → category` | Cada subcategoría pertenece a una sola categoría. |
| DF5 | `postal_code → city, state` | Un código postal está en una ciudad. **[verificar – Q5]** |
| DF6 | `state → region, country` | Cada estado pertenece a una región; el país es siempre *United States*. **[verificar – Q6]** |
| DF7 | `order_id, product_id → sales, quantity, discount, profit` | Valores propios de la línea del pedido. |

> Nota: `city` **no** determina `state`, porque hay ciudades con el mismo nombre en distintos estados (p. ej. *Springfield*, *Burlington*). Por eso la ciudad se identifica con `(nombre, estado)`.

### 0.4 Anomalías de la tabla original

| Tipo | Ejemplo |
|---|---|
| **Inserción** | No se puede registrar un producto nuevo ni un cliente nuevo hasta que exista una venta (falta `order_id`, que es parte de la clave). |
| **Actualización** | Si un cliente cambia de nombre o de segmento, hay que modificar **todas** sus filas; si se olvida alguna, quedan datos inconsistentes. Lo mismo ocurre con el nombre de un producto o con la región de un estado. |
| **Eliminación** | Si se borra el único pedido de un cliente, se pierde también la información del cliente (nombre, segmento). Si se borra la única venta de un producto, se pierde el producto. |
| **Redundancia** | `category`, `region` y `country` se repiten miles de veces; `customer_name` se repite en cada línea de cada pedido. |

### 0.5 Problemas de calidad detectados (para el Integrante 1)

- `postal_code` se lee como número y **pierde los ceros a la izquierda** (`05401` → `5401`). Regla: `LPAD(postal_code, 5, '0')`.
- Algunas versiones del archivo traen `postal_code` vacío para *Burlington, Vermont*. Regla: completar con el código conocido de esa ciudad y documentarlo.
- `order_date` y `ship_date` vienen como texto (`m/d/Y`). Regla: `STR_TO_DATE(fecha, '%m/%d/%Y')`.
- `order_id` y `product_id` son códigos compuestos (`CA-2016-152156`, `FUR-BO-10001798`) que repiten información (país, año, categoría). Se conservan como códigos, pero **no se usan para deducir datos**.
- Posibles códigos de producto con más de un nombre (ver Q4).

---

## 1. Primera forma normal (1FN)

**Condición:** todos los atributos tienen valores atómicos y no hay grupos repetitivos.

- Los 21 campos ya son atómicos (un solo valor por celda). `customer_name` podría separarse en nombre y apellido, pero el negocio no lo necesita, así que se mantiene como un solo atributo.
- **Grupo repetitivo:** un pedido contiene varios productos. En el archivo ya viene "aplanado" (una fila por producto), por lo que se cumple 1FN, **a costa de repetir los datos del pedido**.
- Se descarta `row_id` como clave de negocio y se define la clave primaria `{order_id, product_id}`.

```
R1FN( order_id, product_id,
      order_date, ship_date, ship_mode,
      customer_id, customer_name, segment,
      country, city, state, postal_code, region,
      category, sub_category, product_name,
      sales, quantity, discount, profit )
PK = (order_id, product_id)
```

**¿Qué resuelve?** Garantiza que se pueda consultar cada valor por separado y que cada fila se identifique por una clave. **Todavía** existen las anomalías de 0.4.

---

## 2. Segunda forma normal (2FN)

**Condición:** 1FN y ningún atributo no primo depende de **solo una parte** de una clave candidata compuesta.

Con la clave `(order_id, product_id)`:

| Dependencia parcial | Atributos que dependen solo de una parte |
|---|---|
| `order_id → …` (DF1 + transitivas) | `order_date, ship_date, ship_mode, customer_id, customer_name, segment, postal_code, city, state, region, country` |
| `product_id → …` (DF3 + transitivas) | `product_name, sub_category, category` |

Solo `sales, quantity, discount, profit` dependen de la clave **completa** (DF7).

**Descomposición:**

```
PEDIDO_2FN( order_id, order_date, ship_date, ship_mode,
            customer_id, customer_name, segment,
            postal_code, city, state, region, country )
PK = order_id

PRODUCTO_2FN( product_id, product_name, sub_category, category )
PK = product_id

DETALLE_PEDIDO( order_id, product_id, sales, quantity, discount, profit )
PK = (order_id, product_id)
FK  order_id   → PEDIDO_2FN
FK  product_id → PRODUCTO_2FN
```

**¿Qué resuelve?**
- Se puede registrar un producto sin ventas (inserción).
- El nombre del producto y los datos del pedido se guardan **una sola vez** (actualización).
- Se resuelve la relación **muchos a muchos** entre Pedido y Producto con la entidad asociativa `DETALLE_PEDIDO`.

**Todavía quedan** dependencias transitivas dentro de `PEDIDO_2FN` y `PRODUCTO_2FN`.

---

## 3. Tercera forma normal (3FN)

**Condición:** 2FN y ningún atributo no primo depende transitivamente de la clave (A → B → C, con B que no es clave).

### 3.1 Dependencias transitivas encontradas

| Tabla | Transitiva | Problema |
|---|---|---|
| PEDIDO_2FN | `order_id → customer_id → customer_name, segment` | Datos del cliente repetidos en cada pedido. |
| PEDIDO_2FN | `order_id → postal_code → city, state` | Ciudad y estado repetidos en cada pedido. |
| PEDIDO_2FN | `postal_code → state → region, country` | Región repetida en cada código postal. |
| PRODUCTO_2FN | `product_id → sub_category → category` | Categoría repetida en cada producto. |

### 3.2 Descomposición

```
CLIENTE( customer_id, customer_name, segment )          PK customer_id
PEDIDO( order_id, order_date, ship_date, ship_mode,
        customer_id, postal_code )                      PK order_id
CODIGO_POSTAL( postal_code, city, state )               PK postal_code
ESTADO( state, region, country )                        PK state
SUBCATEGORIA( sub_category, category )                  PK sub_category
PRODUCTO( product_id, product_name, sub_category )      PK product_id
DETALLE_PEDIDO( order_id, product_id, sales, quantity,
                discount, profit )                      PK (order_id, product_id)
```

### 3.3 Decisiones adicionales de diseño (catálogos)

Para evitar errores de escritura (`"Second Class"` vs `"Second class"`) y poder agregar restricciones, los valores repetidos de dominio pequeño se llevan a tablas catálogo con **clave sustituta**:

| Atributo | Nueva tabla | Motivo |
|---|---|---|
| `segment` (3 valores) | `segmento` | Dominio cerrado; se referencia por FK. |
| `ship_mode` (4 valores) | `modo_envio` | Dominio cerrado; permite agregar datos del envío (p. ej. días estimados). |
| `category` (3 valores) | `categoria` | Se separa de `subcategoria`. |
| `region` (4 valores) | `region` | Se separa de `estado`. |
| `country` (1 valor) | `pais` | Permite crecer a otros países sin rediseñar. |
| `city` | `ciudad` | La ciudad se identifica por `(nombre, estado)`, no solo por el nombre. |

Esto **no** es obligatorio para 3FN, pero mejora la integridad y no introduce dependencias nuevas.

### 3.4 Justificación de 3FN

En cada tabla final, todo atributo no clave depende **directamente** de la clave primaria y de nada más:
- `cliente`: nombre y segmento dependen solo del cliente.
- `pedido`: fechas, modo de envío, cliente y código postal dependen solo del pedido.
- `codigo_postal → ciudad`, `ciudad → estado`, `estado → region`, `region`/`pais` en sus tablas.
- `producto → subcategoria → categoria`, cada paso en su tabla.
- `detalle_pedido`: cantidades e importes dependen del par (pedido, producto).

**¿Qué resuelve?** Se eliminan las anomalías de actualización restantes (cambiar el nombre de un cliente o la región de un estado es **una sola fila**) y las de eliminación (borrar un pedido ya no borra al cliente, ni la ciudad, ni la categoría).

---

## 4. Forma normal de Boyce-Codd (BCNF)

**Condición:** para toda DF no trivial `X → Y`, `X` es superclave.

| Tabla | DF no triviales | ¿Determinante es superclave? |
|---|---|---|
| region | `region_id → nombre`, `nombre → region_id` | Sí (ambos son claves: PK y UNIQUE) |
| pais | `pais_id → nombre`, `nombre → pais_id` | Sí |
| estado | `estado_id → nombre, region_id, pais_id`; `nombre → estado_id` | Sí |
| ciudad | `ciudad_id → nombre, estado_id`; `(nombre, estado_id) → ciudad_id` | Sí (UNIQUE compuesta) |
| codigo_postal | `codigo_postal → ciudad_id` | Sí |
| segmento / modo_envio / categoria | `id → nombre`, `nombre → id` | Sí |
| subcategoria | `subcategoria_id → nombre, categoria_id`; `nombre → subcategoria_id` | Sí |
| cliente | `cliente_id → nombre, segmento_id` | Sí |
| producto | `producto_id → codigo, nombre, subcategoria_id` | Sí (ver nota) |
| pedido | `pedido_id → fecha_pedido, fecha_envio, modo_envio_id, cliente_id, codigo_postal` | Sí |
| detalle_pedido | `(pedido_id, producto_id) → cantidad, descuento, venta, ganancia` | Sí |

**Conclusión:** todas las tablas están en **BCNF**.

**Nota sobre `producto`:** si la consulta Q4 muestra códigos de producto (`product_id`) con más de un nombre, entonces `product_id → product_name` **no se cumple en la fuente**. Decisión: usar una clave sustituta `producto_id` y declarar `UNIQUE(codigo, nombre)`; cada combinación código + nombre es un producto distinto. Así la tabla sigue en BCNF y **no se pierden registros**. Se documenta como anomalía de la fuente.

**Excepción razonada – `venta` (sales):** en la fuente, `sales ≈ precio_unitario × quantity × (1 − discount)`, pero el precio unitario **no** viene en el archivo, y `profit` no puede calcularse. Por eso `venta` y `ganancia` se guardan tal como vienen (valores históricos). No es una DF entre columnas almacenadas, así que no viola BCNF.

---

## 5. Descomposición sin pérdida y preservación de dependencias

**Sin pérdida (teorema de Heath):** cada división se hizo sobre un atributo que es **clave** en una de las dos tablas resultantes (`order_id`, `product_id`, `customer_id`, `postal_code`, `state`, `sub_category`). Por eso el JOIN natural de las tablas reconstruye exactamente la tabla original, sin filas de más ni de menos.

Comprobación práctica (Anexo A, Q7): la vista que une todas las tablas debe devolver **9.994 filas**, las mismas que el archivo original.

**Preservación de dependencias:** cada DF de 0.3 queda completa dentro de **una** tabla:

| DF | Tabla donde se controla |
|---|---|
| DF1 | `pedido` |
| DF2 | `cliente` |
| DF3 | `producto` |
| DF4 | `subcategoria` |
| DF5 | `codigo_postal` + `ciudad` |
| DF6 | `estado` |
| DF7 | `detalle_pedido` |

Todas las dependencias se preservan; ninguna requiere un JOIN para verificarse.

---

## 6. Esquema relacional final

```
pais(pais_id PK, nombre UQ)
region(region_id PK, nombre UQ)
estado(estado_id PK, nombre UQ, region_id FK→region, pais_id FK→pais)
ciudad(ciudad_id PK, nombre, estado_id FK→estado, UQ(nombre, estado_id))
codigo_postal(codigo_postal PK, ciudad_id FK→ciudad)
segmento(segmento_id PK, nombre UQ)
cliente(cliente_id PK, nombre, segmento_id FK→segmento)
modo_envio(modo_envio_id PK, nombre UQ)
categoria(categoria_id PK, nombre UQ)
subcategoria(subcategoria_id PK, nombre UQ, categoria_id FK→categoria)
producto(producto_id PK, codigo, nombre, subcategoria_id FK→subcategoria, UQ(codigo, nombre))
pedido(pedido_id PK, fecha_pedido, fecha_envio, modo_envio_id FK→modo_envio,
       cliente_id FK→cliente, codigo_postal FK→codigo_postal)
detalle_pedido(detalle_id PK, pedido_id FK→pedido, producto_id FK→producto,
               cantidad, descuento, venta, ganancia, UQ(pedido_id, producto_id)*)
```

\* `detalle_id` conserva el `row_id` original para poder rastrear cada línea hasta el archivo fuente. La restricción `UNIQUE(pedido_id, producto_id)` se aplica si Q1 devuelve 0 filas; si hay duplicados, se documentan y no se aplica.

**Total: 13 tablas.** El detalle de tipos y restricciones está en `diccionario_datos.md`.

---

## Anexo A – Consultas de verificación (ejecutar sobre `superstore_raw`)

```sql
-- Q1: ¿(order_id, product_id) es único? (esperado: 0 filas)
SELECT order_id, product_id, COUNT(*) AS veces
FROM superstore_raw GROUP BY order_id, product_id HAVING COUNT(*) > 1;

-- Q2: ¿un pedido tiene un solo cliente, fecha, envío y dirección? (esperado: 0 filas)
SELECT order_id FROM superstore_raw GROUP BY order_id
HAVING COUNT(DISTINCT customer_id) > 1 OR COUNT(DISTINCT order_date) > 1
    OR COUNT(DISTINCT ship_date) > 1 OR COUNT(DISTINCT ship_mode) > 1
    OR COUNT(DISTINCT postal_code) > 1;

-- Q3: ¿un cliente tiene un solo nombre y segmento? (esperado: 0 filas)
SELECT customer_id FROM superstore_raw GROUP BY customer_id
HAVING COUNT(DISTINCT customer_name) > 1 OR COUNT(DISTINCT segment) > 1;

-- Q4: ¿un código de producto tiene un solo nombre y subcategoría?
SELECT product_id, COUNT(DISTINCT product_name) AS nombres
FROM superstore_raw GROUP BY product_id
HAVING COUNT(DISTINCT product_name) > 1 OR COUNT(DISTINCT sub_category) > 1;

-- Q5: ¿un código postal está en una sola ciudad y estado? (esperado: 0 filas)
SELECT postal_code FROM superstore_raw GROUP BY postal_code
HAVING COUNT(DISTINCT city, state) > 1;

-- Q6: ¿un estado está en una sola región? (esperado: 0 filas)
SELECT state FROM superstore_raw GROUP BY state
HAVING COUNT(DISTINCT region) > 1;

-- Q7: reconstrucción sin pérdida (esperado: 9994)
SELECT COUNT(*) FROM detalle_pedido d
JOIN pedido p        ON p.pedido_id = d.pedido_id
JOIN cliente c       ON c.cliente_id = p.cliente_id
JOIN producto pr     ON pr.producto_id = d.producto_id
JOIN subcategoria s  ON s.subcategoria_id = pr.subcategoria_id
JOIN codigo_postal cp ON cp.codigo_postal = p.codigo_postal
JOIN ciudad ci       ON ci.ciudad_id = cp.ciudad_id
JOIN estado e        ON e.estado_id = ci.estado_id;
```

Si alguna consulta devuelve filas inesperadas, anotar el resultado en el informe (sección 3, diagnóstico de calidad) junto con la regla de limpieza aplicada.
