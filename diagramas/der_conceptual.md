# DER y notación Barker – Trámites gob.bo

## 1. DER (GitHub lo muestra como diagrama)

```mermaid
erDiagram
    CATEGORIA ||--o{ TRAMITE : "clasifica"
    INSTITUCION ||--o{ TRAMITE : "ofrece"
    UNIDAD_TIEMPO |o--o{ TRAMITE : "mide la duración de"
    INSTITUCION ||--o{ OFICINA : "tiene"
    DEPARTAMENTO |o--o{ OFICINA : "ubica"
    OFICINA ||--o{ HORARIO : "atiende en"
    TRAMITE ||--o{ TRAMITE_OFICINA : "se atiende en"
    OFICINA ||--o{ TRAMITE_OFICINA : "atiende"
    TRAMITE ||--o{ TRAMITE_REQUISITO : "exige"
    REQUISITO ||--o{ TRAMITE_REQUISITO : "es exigido en"
    TRAMITE ||--o{ TRAMITE_NORMA : "se respalda en"
    NORMA ||--o{ TRAMITE_NORMA : "respalda"
    TRAMITE ||--o{ COSTO : "tiene"
    FORMA_PAGO ||--o{ COSTO : "se paga con"
    MONEDA |o--o{ COSTO : "expresa"
    CUENTA_BANCARIA |o--o{ COSTO : "recibe"
    BANCO ||--o{ CUENTA_BANCARIA : "administra"

    DEPARTAMENTO {
        tinyint departamento_id PK
        varchar nombre UK
    }
    CATEGORIA {
        tinyint categoria_id PK
        varchar nombre UK
    }
    INSTITUCION {
        smallint institucion_id PK
        varchar nombre UK
        varchar sigla
        varchar correo
        varchar sitio_web
    }
    UNIDAD_TIEMPO {
        tinyint unidad_tiempo_id PK
        varchar nombre UK
        int equivalente_minutos
    }
    TRAMITE {
        int tramite_id PK
        varchar titulo
        text descripcion
        text procedimiento
        text observaciones
        boolean es_presencial
        boolean es_en_linea
        smallint duracion_cantidad
        tinyint unidad_tiempo_id FK
        tinyint calificacion
        datetime fecha_actualizacion
        smallint institucion_id FK
        tinyint categoria_id FK
    }
    REQUISITO {
        int requisito_id PK
        text descripcion
        char descripcion_hash UK
    }
    TRAMITE_REQUISITO {
        int tramite_id PK, FK
        int requisito_id PK, FK
        smallint orden
    }
    OFICINA {
        int oficina_id PK
        smallint institucion_id FK
        tinyint departamento_id FK
        varchar direccion
        varchar telefono
    }
    HORARIO {
        int horario_id PK
        int oficina_id FK
        time hora_inicio
        time hora_fin
    }
    TRAMITE_OFICINA {
        int tramite_id PK, FK
        int oficina_id PK, FK
    }
    FORMA_PAGO {
        tinyint forma_pago_id PK
        varchar nombre UK
    }
    MONEDA {
        tinyint moneda_id PK
        varchar codigo UK
        varchar nombre
    }
    BANCO {
        tinyint banco_id PK
        varchar nombre UK
    }
    CUENTA_BANCARIA {
        smallint cuenta_id PK
        varchar numero UK
        tinyint banco_id FK
    }
    COSTO {
        int costo_id PK
        int tramite_id FK
        varchar concepto
        decimal monto
        tinyint moneda_id FK
        tinyint forma_pago_id FK
        smallint cuenta_id FK
    }
    NORMA {
        int norma_id PK
        text descripcion
        char descripcion_hash UK
    }
    TRAMITE_NORMA {
        int tramite_id PK, FK
        int norma_id PK, FK
    }
```

## 2. Relaciones, cardinalidad y participación

| Relación | Cardinalidad | Participación | Regla de negocio |
|---|---|---|---|
| Categoría – Trámite | 1 : N | Trámite **obligatorio** en una categoría; categoría puede no tener trámites | Cada trámite pertenece a una sola categoría (Educación, Salud…). |
| Institución – Trámite | 1 : N | Trámite obligatorio en una institución; institución puede no tener trámites | Cada trámite lo ofrece una sola institución. |
| Unidad de tiempo – Trámite | 1 : N | **Opcional** en ambos lados (472 trámites no tienen duración) | La duración se expresa en minutos, horas, días o meses. |
| Institución – Oficina | 1 : N | Oficina obligatoria en una institución | Una institución puede tener varias oficinas (p. ej. en cada departamento). |
| Departamento – Oficina | 1 : N | Opcional en ambos lados (solo 175 de 397 oficinas indican departamento) | Cada oficina está en un departamento de Bolivia. |
| Oficina – Horario | 1 : N | Horario obligatorio en una oficina; oficina puede no tener horario registrado | Una oficina puede tener turno mañana y turno tarde. |
| **Trámite – Oficina** | **N : M** | Opcional en ambos lados (los trámites en línea pueden no tener oficina) | Entidad asociativa **TRAMITE_OFICINA**. |
| **Trámite – Requisito** | **N : M** | Opcional para el trámite; requisito con al menos un trámite | Entidad asociativa **TRAMITE_REQUISITO** (guarda el orden). |
| **Trámite – Norma** | **N : M** | Opcional para el trámite; norma con al menos un trámite | Entidad asociativa **TRAMITE_NORMA**. |
| Trámite – Costo | 1 : N | Costo obligatorio en un trámite; trámite puede ser gratuito (sin costos) | Un trámite puede tener varios conceptos de pago. |
| Forma de pago – Costo | 1 : N | Costo obligatorio con una forma de pago | Efectivo, depósito o CPT. |
| Moneda – Costo | 1 : N | Opcional (costo sin monto) | Bs, UFV o $us. |
| Cuenta bancaria – Costo | 1 : N | Opcional (pago en efectivo o CPT no usa cuenta) | Una cuenta puede recibir pagos de varios trámites e incluso de varias instituciones. |
| Banco – Cuenta bancaria | 1 : N | Cuenta obligatoria en un banco | — |

## 3. Cómo dibujar el diagrama Barker

Herramienta: **Oracle SQL Developer Data Modeler** (Barker nativo, gratis) o **draw.io** (https://app.diagrams.net).

Reglas de la notación:
1. **Entidades:** caja con esquinas redondeadas, nombre en **singular y MAYÚSCULAS**.
2. **Atributos** dentro de la caja: `#` identificador único, `*` obligatorio, `o` opcional.
   Ejemplo TRAMITE: `# tramite_id`, `* titulo`, `o descripcion`, `* es_presencial`, `o duracion_cantidad`, `* calificacion`.
3. **Relaciones:**
   - Pata de gallo en el lado **"muchos"**.
   - Línea **continua** en el lado obligatorio ("debe") y **punteada** en el opcional ("puede").
4. **N:M:** en Barker se dibujan con la entidad de intersección. TRAMITE_REQUISITO, TRAMITE_OFICINA y TRAMITE_NORMA tienen **relaciones identificadoras** (barra que cruza la línea) hacia sus dos entidades, porque su UID está formado por las dos FK.
5. **COSTO** tiene su propio UID (`# costo_id`); su relación con TRAMITE es obligatoria, pero no identificadora.

Lecturas de cada relación (para el informe y la defensa):

| Relación | Lectura |
|---|---|
| CATEGORIA – TRAMITE | Cada CATEGORIA puede clasificar uno o más TRAMITES. Cada TRAMITE debe pertenecer a una sola CATEGORIA. |
| INSTITUCION – TRAMITE | Cada INSTITUCION puede ofrecer uno o más TRAMITES. Cada TRAMITE debe ser ofrecido por una sola INSTITUCION. |
| UNIDAD_TIEMPO – TRAMITE | Cada UNIDAD_TIEMPO puede medir la duración de uno o más TRAMITES. Cada TRAMITE puede tener su duración en una sola UNIDAD_TIEMPO. |
| INSTITUCION – OFICINA | Cada INSTITUCION puede tener una o más OFICINAS. Cada OFICINA debe pertenecer a una sola INSTITUCION. |
| DEPARTAMENTO – OFICINA | Cada DEPARTAMENTO puede ubicar una o más OFICINAS. Cada OFICINA puede estar ubicada en un solo DEPARTAMENTO. |
| OFICINA – HORARIO | Cada OFICINA puede tener uno o más HORARIOS. Cada HORARIO debe pertenecer a una sola OFICINA. |
| TRAMITE – TRAMITE_OFICINA | Cada TRAMITE puede atenderse en una o más OFICINAS (vía TRAMITE_OFICINA). Cada registro de TRAMITE_OFICINA debe referirse a un solo TRAMITE y a una sola OFICINA. |
| TRAMITE – TRAMITE_REQUISITO | Cada TRAMITE puede exigir uno o más REQUISITOS. Cada REQUISITO debe ser exigido en uno o más TRAMITES. |
| TRAMITE – TRAMITE_NORMA | Cada TRAMITE puede respaldarse en una o más NORMAS. Cada NORMA debe respaldar uno o más TRAMITES. |
| TRAMITE – COSTO | Cada TRAMITE puede tener uno o más COSTOS. Cada COSTO debe pertenecer a un solo TRAMITE. |
| FORMA_PAGO – COSTO | Cada FORMA_PAGO puede usarse en uno o más COSTOS. Cada COSTO debe pagarse con una sola FORMA_PAGO. |
| MONEDA – COSTO | Cada MONEDA puede expresar uno o más COSTOS. Cada COSTO puede estar expresado en una sola MONEDA. |
| CUENTA_BANCARIA – COSTO | Cada CUENTA_BANCARIA puede recibir uno o más COSTOS. Cada COSTO puede depositarse en una sola CUENTA_BANCARIA. |
| BANCO – CUENTA_BANCARIA | Cada BANCO puede administrar una o más CUENTAS. Cada CUENTA_BANCARIA debe pertenecer a un solo BANCO. |
