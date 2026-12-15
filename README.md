# Proyecto Final – Base de Datos I (UCB Cochabamba, Gestión 2-2026)

**Proyecto:** de datos no normalizados a una base de datos relacional – Trámites del Estado boliviano (portal gob.bo).
**Docente:** Mauricio Quezada · **Defensa:** martes 15 de diciembre de 2026.

## Integrantes

| Integrante | Rol | Evidencia principal |
|---|---|---|
| Mariana Pinto | Modelado, normalización y coordinación | `informe/`, `diagramas/`, `scripts/01`–`07`, `scripts/transformacion/` |
| Diego Padilla | Datos: diagnóstico de calidad y limpieza en SQL | `aportes/diego/` |
| Sebastian Florero | SQL A: DDL, vistas, funciones, guía de instalación | `aportes/sebastian/` |
| Cristian Valdez | SQL B: triggers, procedimientos y pruebas | cambios en `scripts/05`–`07`, `informe/matriz_pruebas.md` |

Detalle: `CONTRIBUCIONES.md` y el historial de commits.

## Estructura

```
datos/
  original/gobbo_tramites_pre.csv   -> dataset original SIN modificar (CC BY 4.0)
  transformados/                    -> 17 CSV limpios (uno por tabla) + reporte_limpieza.md
diagramas/                          -> der.png, barker.png, barker.drawio, der_conceptual.md
scripts/
  transformacion/transformar.py     -> limpieza y transformación reproducible (Python 3)
  01_creacion_esquema.sql           -> base tramites_bo y 17 tablas
  02_carga_datos.sql                -> carga de datos + verificación de conteos
  03_vistas.sql                     -> 4 vistas
  04_funciones.sql                  -> 4 funciones
  05_triggers.sql                   -> tabla auditoria_costo + 6 triggers
  06_procedimientos.sql             -> 4 procedimientos almacenados
  07_pruebas.sql                    -> 47 pruebas automáticas y matriz de resultados
informe/                            -> normalización, diccionario de datos, matriz de pruebas
evidencias/                         -> capturas y salidas de ejecución
respaldo/tramites_bo_respaldo.sql   -> exportación completa (mysqldump) de la base
aportes/                            -> versiones alternativas hechas por integrantes
                                       (no forman parte de la instalación)
CONTRIBUCIONES.md                   -> registro de aportes individuales
```

## Requisitos

| Componente | Versión |
|---|---|
| MySQL Community Server | **8.4.13 LTS** (InnoDB, utf8mb4) |
| Cliente `mysql` | incluido con el servidor |
| Python 3 | solo para regenerar los datos limpios (sin librerías extra) |

## Reconstruir la base desde cero

**Opcional – regenerar los datos limpios:**

```
python scripts/transformacion/transformar.py
```

**Crear, cargar y probar** (PowerShell, en la carpeta del proyecto):

```powershell
& "C:\Program Files\MySQL\MySQL Server 8.4\bin\mysql.exe" -u root -p --default-character-set=utf8mb4 --table -e "source scripts/01_creacion_esquema.sql; source scripts/02_carga_datos.sql; source scripts/03_vistas.sql; source scripts/04_funciones.sql; source scripts/05_triggers.sql; source scripts/06_procedimientos.sql; source scripts/07_pruebas.sql"
```

Los scripts 04–07 usan `DELIMITER`, por eso se ejecutan con el cliente `mysql` (algunas versiones de Workbench no lo interpretan).

**Alternativa – restaurar el respaldo:**

```powershell
& "C:\Program Files\MySQL\MySQL Server 8.4\bin\mysql.exe" -u root -p --default-character-set=utf8mb4 -e "CREATE DATABASE IF NOT EXISTS tramites_bo; USE tramites_bo; source respaldo/tramites_bo_respaldo.sql"
```

## Verificación

- Al final de `02`: las tablas de la verificación dicen **OK** (1.315 trámites).
- Al final de `07`: **47 PASA**, 0 FALLA.

## Fuente de datos

- **Trámites del portal único de trámites de Bolivia (gob.bo)** – 1.315 trámites, 26 columnas.
- https://huggingface.co/datasets/strymsg/gob.bo (datos del portal https://www.gob.bo)
- Licencia: Creative Commons Attribution 4.0 (CC BY 4.0) · Consultado: 12/12/2026

