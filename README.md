# Proyecto Final – Base de Datos I (UCB Cochabamba, Gestión 2-2026)

**Proyecto integrador:** de datos no normalizados a una base de datos relacional.
**Defensa:** martes 15 de diciembre de 2026.

## Integrantes y responsabilidades

| # | Integrante | Rol | Carpetas / archivos a su cargo |
|---|---|---|---|
| 1 | _(nombre)_ | Datos: fuente, limpieza y carga | `datos/`, `scripts/transformacion/`, `scripts/02_carga_datos.sql` |
| 2 | _(nombre)_ | Modelado y normalización | `diagramas/`, `informe/normalizacion.md`, `informe/diccionario_datos.md` |
| 3 | _(nombre)_ | DDL, vistas y funciones | `scripts/01_creacion_esquema.sql`, `03_vistas.sql`, `04_funciones.sql`, este README |
| 4 | _(nombre)_ | Triggers, procedimientos y pruebas | `scripts/05_triggers.sql`, `06_procedimientos.sql`, `07_pruebas.sql`, `informe/` final |

## Estructura

```
datos/
  original/        -> copia SIN modificar del dataset
  transformados/   -> datos limpios listos para cargar
diagramas/         -> DER conceptual, Barker, esquema relacional
scripts/
  transformacion/  -> scripts de limpieza (Python/SQL)
  01_creacion_esquema.sql
  02_carga_datos.sql
  03_vistas.sql
  04_funciones.sql
  05_triggers.sql
  06_procedimientos.sql
  07_pruebas.sql
informe/           -> secciones del informe y PDF final
evidencias/        -> capturas y resultados de ejecución
CONTRIBUCIONES.md  -> registro de aportes de cada integrante
```

## Requisitos

- SGBD principal: **MySQL 8.0** (los scripts deben correr ahí; PostgreSQL como alternativa)
- Otros: _(Python 3.x + pandas, si se usa para la limpieza)_

## Reconstruir la base desde cero

**Opcional – volver a generar los datos limpios** (necesita Python 3, sin librerías extra):

```
python scripts/transformacion/transformar.py
```

Esto lee `datos/original/gobbo_tramites_pre.csv` y vuelve a crear `datos/transformados/*.csv`, `datos/transformados/reporte_limpieza.md` y `scripts/02_carga_datos.sql`.

**En MySQL 8** (Workbench: *File → Open SQL Script* y ejecutar con el rayo ⚡; o en terminal: `mysql -u root -p < archivo.sql`), en este orden:

1. `scripts/01_creacion_esquema.sql` → crea la base `tramites_bo` y las 17 tablas
2. `scripts/02_carga_datos.sql` → carga los datos; al final muestra una tabla de verificación (todo debe decir **OK**)
3. `scripts/03_vistas.sql`
4. `scripts/04_funciones.sql`
5. `scripts/05_triggers.sql`
6. `scripts/06_procedimientos.sql`
7. `scripts/07_pruebas.sql` (verificación)

## Fuente de datos

- Nombre: **Trámites del portal único de trámites de Bolivia (gob.bo)**. 1.315 trámites de 125 instituciones, 26 columnas (archivo `gobbo_tramites_pre.csv`)
- Enlace: https://huggingface.co/datasets/strymsg/gob.bo (datos originales del portal https://www.gob.bo)
- Fecha de consulta: 12/12/2026
- Licencia: Creative Commons Attribution 4.0 (CC BY 4.0)

## Reglas del equipo

- Cada uno trabaja en sus archivos y hace commits con mensajes claros (`git pull` antes de empezar).
- **El esquema se congela el sábado 12 al mediodía.** Si alguien necesita cambiar una tabla, debe avisar en el grupo.
- Todos deben entender el proyecto completo: la defensa (40 %) es individual.
