# DER y notación Barker – Superstore

## 1. DER (se ve como diagrama directamente en GitHub)

```mermaid
erDiagram
    PAIS ||--o{ ESTADO : "contiene"
    REGION ||--o{ ESTADO : "agrupa"
    ESTADO ||--o{ CIUDAD : "tiene"
    CIUDAD ||--|{ CODIGO_POSTAL : "tiene"
    CODIGO_POSTAL ||--o{ PEDIDO : "es destino de"
    SEGMENTO ||--o{ CLIENTE : "clasifica"
    CLIENTE ||--o{ PEDIDO : "realiza"
    MODO_ENVIO ||--o{ PEDIDO : "se usa en"
    CATEGORIA ||--|{ SUBCATEGORIA : "se divide en"
    SUBCATEGORIA ||--o{ PRODUCTO : "agrupa"
    PEDIDO ||--|{ DETALLE_PEDIDO : "contiene"
    PRODUCTO ||--o{ DETALLE_PEDIDO : "aparece en"

    PAIS {
        tinyint pais_id PK
        varchar nombre UK
    }
    REGION {
        tinyint region_id PK
        varchar nombre UK
    }
    ESTADO {
        smallint estado_id PK
        varchar nombre UK
        tinyint region_id FK
        tinyint pais_id FK
    }
    CIUDAD {
        int ciudad_id PK
        varchar nombre
        smallint estado_id FK
    }
    CODIGO_POSTAL {
        char codigo_postal PK
        int ciudad_id FK
    }
    SEGMENTO {
        tinyint segmento_id PK
        varchar nombre UK
    }
    CLIENTE {
        varchar cliente_id PK
        varchar nombre
        tinyint segmento_id FK
    }
    MODO_ENVIO {
        tinyint modo_envio_id PK
        varchar nombre UK
    }
    CATEGORIA {
        tinyint categoria_id PK
        varchar nombre UK
    }
    SUBCATEGORIA {
        tinyint subcategoria_id PK
        varchar nombre UK
        tinyint categoria_id FK
    }
    PRODUCTO {
        int producto_id PK
        varchar codigo
        varchar nombre
        tinyint subcategoria_id FK
    }
    PEDIDO {
        varchar pedido_id PK
        date fecha_pedido
        date fecha_envio
        tinyint modo_envio_id FK
        varchar cliente_id FK
        char codigo_postal FK
    }
    DETALLE_PEDIDO {
        int detalle_id PK
        varchar pedido_id FK
        int producto_id FK
        smallint cantidad
        decimal descuento
        decimal venta
        decimal ganancia
    }
```

## 2. Relaciones, cardinalidad y participación

| Relación | Cardinalidad | Participación | Regla de negocio |
|---|---|---|---|
| Región – Estado | 1 : N | Estado **obligatorio** en una región; región puede no tener estados aún | Cada estado pertenece a exactamente una región comercial. |
| País – Estado | 1 : N | Estado obligatorio en un país | Todos los estados son de EE. UU. |
| Estado – Ciudad | 1 : N | Ciudad obligatoria en un estado | Una ciudad se identifica por nombre + estado. |
| Ciudad – Código postal | 1 : N | Ciudad tiene al menos un CP; CP obligatorio en una ciudad | Una ciudad grande puede tener varios códigos postales. |
| Código postal – Pedido | 1 : N | Pedido obligatorio con un CP; CP puede no tener pedidos | El pedido se entrega en una dirección. |
| Segmento – Cliente | 1 : N | Cliente obligatorio en un segmento | Consumer, Corporate o Home Office. |
| Cliente – Pedido | 1 : N | Pedido obligatorio con un cliente; cliente puede no tener pedidos (cliente nuevo) | Un cliente hace muchos pedidos. |
| Modo de envío – Pedido | 1 : N | Pedido obligatorio con un modo | Cada pedido se envía con un solo modo. |
| Categoría – Subcategoría | 1 : N | Subcategoría obligatoria en una categoría | 3 categorías, 17 subcategorías. |
| Subcategoría – Producto | 1 : N | Producto obligatorio en una subcategoría | — |
| **Pedido – Producto** | **N : M** | Pedido con al menos un producto; producto puede no venderse | Se resuelve con la entidad asociativa **DETALLE_PEDIDO**, que guarda cantidad, descuento, venta y ganancia. |

## 3. Cómo dibujar el diagrama Barker

Herramienta recomendada: **Oracle SQL Developer Data Modeler** (gratis, tiene Barker nativo) o **draw.io** (app.diagrams.net) con formas de "Entity Relation".

Reglas de la notación Barker para este modelo:

1. **Entidades** = cajas con esquinas redondeadas, nombre en **singular y MAYÚSCULAS** (CLIENTE, PEDIDO…).
2. **Atributos** dentro de la caja, con un símbolo delante:
   - `#` = identificador único (UID): `# cliente_id`, `# pedido_id`.
   - `*` = obligatorio: `* nombre`, `* fecha_pedido`.
   - `o` = opcional (en este modelo no hay atributos opcionales).
3. **Relaciones** = líneas entre entidades:
   - Lado **"muchos"** → pata de gallo (crow's foot).
   - Lado **obligatorio** → línea **continua**; lado **opcional** → línea **punteada**.
   - Se lee en ambos sentidos: *"Cada PEDIDO **debe** ser realizado por **un solo** CLIENTE"* / *"Cada CLIENTE **puede** realizar **uno o más** PEDIDOS"*.
4. **DETALLE_PEDIDO** tiene su propio UID (`# detalle_id`, que es el row_id de la fuente); sus relaciones con PEDIDO y PRODUCTO son obligatorias pero **no identificadoras** (sin barra), coherente con el esquema relacional.
5. **N:M**: en Barker **no** se dibuja directamente; se muestra la entidad asociativa DETALLE_PEDIDO con dos relaciones 1:N.

Frases para cada relación (sirven para el informe y para la defensa):

| Relación | Lectura |
|---|---|
| CLIENTE – PEDIDO | Cada CLIENTE puede realizar uno o más PEDIDOS. Cada PEDIDO debe ser realizado por un solo CLIENTE. |
| PEDIDO – DETALLE_PEDIDO | Cada PEDIDO debe contener una o más líneas de DETALLE. Cada DETALLE debe pertenecer a un solo PEDIDO. |
| PRODUCTO – DETALLE_PEDIDO | Cada PRODUCTO puede aparecer en uno o más DETALLES. Cada DETALLE debe referirse a un solo PRODUCTO. |
| SUBCATEGORIA – PRODUCTO | Cada SUBCATEGORIA puede agrupar uno o más PRODUCTOS. Cada PRODUCTO debe pertenecer a una sola SUBCATEGORIA. |
| CATEGORIA – SUBCATEGORIA | Cada CATEGORIA debe dividirse en una o más SUBCATEGORIAS. Cada SUBCATEGORIA debe pertenecer a una sola CATEGORIA. |
| SEGMENTO – CLIENTE | Cada SEGMENTO puede clasificar a uno o más CLIENTES. Cada CLIENTE debe pertenecer a un solo SEGMENTO. |
| MODO_ENVIO – PEDIDO | Cada MODO_ENVIO puede usarse en uno o más PEDIDOS. Cada PEDIDO debe enviarse por un solo MODO_ENVIO. |
| CODIGO_POSTAL – PEDIDO | Cada CODIGO_POSTAL puede ser destino de uno o más PEDIDOS. Cada PEDIDO debe tener un solo CODIGO_POSTAL. |
| CIUDAD – CODIGO_POSTAL | Cada CIUDAD debe tener uno o más CODIGOS_POSTALES. Cada CODIGO_POSTAL debe estar en una sola CIUDAD. |
| ESTADO – CIUDAD | Cada ESTADO puede tener una o más CIUDADES. Cada CIUDAD debe estar en un solo ESTADO. |
| REGION – ESTADO | Cada REGION puede agrupar uno o más ESTADOS. Cada ESTADO debe pertenecer a una sola REGION. |
| PAIS – ESTADO | Cada PAIS puede contener uno o más ESTADOS. Cada ESTADO debe pertenecer a un solo PAIS. |
