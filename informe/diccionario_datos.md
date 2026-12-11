# Diccionario de datos – Superstore (Integrante 2: Mariana Pinto)

Motor: **MySQL 8.0**, motor de tablas InnoDB, `utf8mb4`.
Convenciones: nombres en `snake_case` y en español; `PK` = clave primaria, `FK` = clave foránea, `UQ` = único, `AI` = AUTO_INCREMENT.

**Claves naturales vs. sustitutas**
- **Naturales**: `cliente.cliente_id` (`CG-12520`), `pedido.pedido_id` (`CA-2016-152156`) y `codigo_postal.codigo_postal`. Son estables, únicas en la fuente y conocidas por el negocio, así que la carga y las consultas de los ejercicios son más simples.
- **Sustitutas (INT AI)**: los catálogos y `producto`. En los catálogos, el nombre puede cambiar de escritura. En `producto`, el código de la fuente puede repetirse con nombres distintos (ver normalización, sección 4).
- `detalle_pedido.detalle_id` reutiliza el `row_id` original para mantener la trazabilidad con la fuente.

---

## pais
| Columna | Descripción | Tipo | Nulo | Clave | Restricciones |
|---|---|---|---|---|---|
| pais_id | Identificador del país | TINYINT UNSIGNED | No | PK | AI |
| nombre | Nombre del país | VARCHAR(60) | No | UQ | — |

## region
| Columna | Descripción | Tipo | Nulo | Clave | Restricciones |
|---|---|---|---|---|---|
| region_id | Identificador de la región | TINYINT UNSIGNED | No | PK | AI |
| nombre | Región comercial (East, West, Central, South) | VARCHAR(30) | No | UQ | — |

## estado
| Columna | Descripción | Tipo | Nulo | Clave | Restricciones |
|---|---|---|---|---|---|
| estado_id | Identificador del estado | SMALLINT UNSIGNED | No | PK | AI |
| nombre | Nombre del estado (p. ej. Texas) | VARCHAR(60) | No | UQ | — |
| region_id | Región a la que pertenece | TINYINT UNSIGNED | No | FK → region | ON UPDATE CASCADE, ON DELETE RESTRICT |
| pais_id | País al que pertenece | TINYINT UNSIGNED | No | FK → pais | ON DELETE RESTRICT |

## ciudad
| Columna | Descripción | Tipo | Nulo | Clave | Restricciones |
|---|---|---|---|---|---|
| ciudad_id | Identificador de la ciudad | INT UNSIGNED | No | PK | AI |
| nombre | Nombre de la ciudad | VARCHAR(80) | No | — | UQ(nombre, estado_id) |
| estado_id | Estado al que pertenece | SMALLINT UNSIGNED | No | FK → estado | ON DELETE RESTRICT |

## codigo_postal
| Columna | Descripción | Tipo | Nulo | Clave | Restricciones |
|---|---|---|---|---|---|
| codigo_postal | Código postal de 5 dígitos, con ceros a la izquierda | CHAR(5) | No | PK | CHECK (codigo_postal REGEXP '^[0-9]{5}$') |
| ciudad_id | Ciudad del código postal | INT UNSIGNED | No | FK → ciudad | ON DELETE RESTRICT |

## segmento
| Columna | Descripción | Tipo | Nulo | Clave | Restricciones |
|---|---|---|---|---|---|
| segmento_id | Identificador del segmento | TINYINT UNSIGNED | No | PK | AI |
| nombre | Tipo de cliente (Consumer, Corporate, Home Office) | VARCHAR(30) | No | UQ | — |

## cliente
| Columna | Descripción | Tipo | Nulo | Clave | Restricciones |
|---|---|---|---|---|---|
| cliente_id | Código del cliente en la fuente (p. ej. CG-12520) | VARCHAR(10) | No | PK | — |
| nombre | Nombre completo del cliente | VARCHAR(100) | No | — | — |
| segmento_id | Segmento del cliente | TINYINT UNSIGNED | No | FK → segmento | ON DELETE RESTRICT |

## modo_envio
| Columna | Descripción | Tipo | Nulo | Clave | Restricciones |
|---|---|---|---|---|---|
| modo_envio_id | Identificador del modo de envío | TINYINT UNSIGNED | No | PK | AI |
| nombre | Modo (Same Day, First Class, Second Class, Standard Class) | VARCHAR(30) | No | UQ | — |

## categoria
| Columna | Descripción | Tipo | Nulo | Clave | Restricciones |
|---|---|---|---|---|---|
| categoria_id | Identificador de la categoría | TINYINT UNSIGNED | No | PK | AI |
| nombre | Categoría (Furniture, Office Supplies, Technology) | VARCHAR(40) | No | UQ | — |

## subcategoria
| Columna | Descripción | Tipo | Nulo | Clave | Restricciones |
|---|---|---|---|---|---|
| subcategoria_id | Identificador de la subcategoría | TINYINT UNSIGNED | No | PK | AI |
| nombre | Subcategoría (p. ej. Chairs, Phones) | VARCHAR(40) | No | UQ | — |
| categoria_id | Categoría a la que pertenece | TINYINT UNSIGNED | No | FK → categoria | ON DELETE RESTRICT |

## producto
| Columna | Descripción | Tipo | Nulo | Clave | Restricciones |
|---|---|---|---|---|---|
| producto_id | Identificador interno del producto | INT UNSIGNED | No | PK | AI |
| codigo | Código del producto en la fuente (p. ej. FUR-BO-10001798) | VARCHAR(20) | No | — | UQ(codigo, nombre) |
| nombre | Nombre del producto | VARCHAR(255) | No | — | — |
| subcategoria_id | Subcategoría del producto | TINYINT UNSIGNED | No | FK → subcategoria | ON DELETE RESTRICT |

## pedido
| Columna | Descripción | Tipo | Nulo | Clave | Restricciones |
|---|---|---|---|---|---|
| pedido_id | Código del pedido en la fuente (p. ej. CA-2016-152156) | VARCHAR(20) | No | PK | — |
| fecha_pedido | Fecha en que se hizo el pedido | DATE | No | — | — |
| fecha_envio | Fecha en que se envió | DATE | No | — | CHECK (fecha_envio >= fecha_pedido) |
| modo_envio_id | Modo de envío elegido | TINYINT UNSIGNED | No | FK → modo_envio | ON DELETE RESTRICT |
| cliente_id | Cliente que hizo el pedido | VARCHAR(10) | No | FK → cliente | ON DELETE RESTRICT |
| codigo_postal | Dirección de entrega (código postal) | CHAR(5) | No | FK → codigo_postal | ON DELETE RESTRICT |

## detalle_pedido
| Columna | Descripción | Tipo | Nulo | Clave | Restricciones |
|---|---|---|---|---|---|
| detalle_id | Línea del pedido; conserva el `row_id` de la fuente | INT UNSIGNED | No | PK | — |
| pedido_id | Pedido al que pertenece la línea | VARCHAR(20) | No | FK → pedido | ON DELETE CASCADE |
| producto_id | Producto vendido | INT UNSIGNED | No | FK → producto | ON DELETE RESTRICT |
| cantidad | Unidades vendidas | SMALLINT UNSIGNED | No | — | CHECK (cantidad > 0) |
| descuento | Descuento aplicado (0 = sin descuento, 0.20 = 20 %) | DECIMAL(4,2) | No | — | DEFAULT 0, CHECK (descuento BETWEEN 0 AND 1) |
| venta | Importe de la línea en USD | DECIMAL(12,4) | No | — | CHECK (venta >= 0) |
| ganancia | Ganancia (o pérdida, si es negativa) en USD | DECIMAL(12,4) | No | — | Puede ser negativa |
| — | — | — | — | — | UQ(pedido_id, producto_id) si Q1 = 0 |

> `ON DELETE CASCADE` solo en `detalle_pedido.pedido_id`: si se anula un pedido, sus líneas no tienen sentido sin él. En las demás FK se usa `RESTRICT` para no perder clientes, productos ni ubicaciones por accidente.

---

## Orden de creación y carga (respeta las dependencias)

1. `pais`, `region`, `segmento`, `modo_envio`, `categoria`
2. `estado`, `subcategoria`
3. `ciudad`, `cliente`, `producto`
4. `codigo_postal`
5. `pedido`
6. `detalle_pedido`
