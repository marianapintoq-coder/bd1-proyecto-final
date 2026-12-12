"""
Transformación del dataset de trámites gob.bo al modelo relacional (17 tablas).

Uso (desde la carpeta raíz del repo):
    python scripts/transformacion/transformar.py

Entrada : datos/original/gobbo_tramites_pre.csv  (NO se modifica)
Salidas : datos/transformados/<tabla>.csv        (una por tabla)
          datos/transformados/reporte_limpieza.md (cifras y reglas aplicadas)
          scripts/02_carga_datos.sql             (INSERTs para MySQL 8)

Solo usa la biblioteca estándar de Python 3 (no necesita pandas).
"""
import csv, os, re, sys, unicodedata
from collections import Counter, OrderedDict

RAIZ = os.path.abspath(os.path.join(os.path.dirname(__file__), '..', '..'))
ENTRADA = os.path.join(RAIZ, 'datos', 'original', 'gobbo_tramites_pre.csv')
SALIDA = os.path.join(RAIZ, 'datos', 'transformados')
SQL = os.path.join(RAIZ, 'scripts', '02_carga_datos.sql')

csv.field_size_limit(10**8)
rep = Counter()            # contadores para el reporte
avisos = []                # casos documentados


def limpio(s):
    """Quita espacios duros, espacios repetidos y bordes."""
    if s is None:
        return None
    s = s.replace('\xa0', ' ')
    s = re.sub(r'[ \t]+', ' ', s).strip()
    return s or None


def clave_ci(s):
    """Clave de comparación como la collation utf8mb4_0900_ai_ci (sin tildes ni mayúsculas)."""
    s = unicodedata.normalize('NFKD', s)
    return ''.join(c for c in s if not unicodedata.combining(c)).casefold().strip()


class Catalogo:
    """Asigna ids consecutivos a valores únicos."""
    def __init__(self, clave=lambda x: x):
        self.ids, self.filas, self.clave = {}, [], clave

    def id(self, valor, *extra):
        k = self.clave(valor)
        if k not in self.ids:
            self.ids[k] = len(self.filas) + 1
            self.filas.append((self.ids[k], valor) + extra)
        return self.ids[k]


# ---------------------------------------------------------------- catálogos fijos
UNIDADES = [(1, 'minuto', 1), (2, 'hora', 60), (3, 'día', 1440), (4, 'mes', 43200)]
UNIDAD_ID = {'minuto': 1, 'hora': 2, 'dia': 3, 'día': 3, 'mes': 4}
MONEDAS = [(1, 'BS', 'Bolivianos'), (2, 'UFV', 'Unidades de Fomento de Vivienda'), (3, 'SUS', 'Dólares estadounidenses')]
MONEDA_ID = {m[1]: m[0] for m in MONEDAS}
DEPARTAMENTOS = ['Chuquisaca', 'La Paz', 'Cochabamba', 'Oruro', 'Potosí', 'Tarija', 'Santa Cruz', 'Beni', 'Pando']
DEPTO_ID = {clave_ci(d): i + 1 for i, d in enumerate(DEPARTAMENTOS)}

categorias = Catalogo(clave_ci)
instituciones = Catalogo(clave_ci)       # (id, nombre, sigla, correo, sitio_web)
formas = Catalogo(clave_ci)
bancos = Catalogo(clave_ci)
cuentas = Catalogo()                     # (id, numero, banco_id)
requisitos = Catalogo()                  # texto exacto (UNIQUE por hash binario)
normas = Catalogo()
oficinas = Catalogo(lambda k: (k[0], clave_ci(k[1])))   # clave (institucion_id, direccion)
oficina_filas = {}                       # oficina_id -> (institucion_id, departamento_id, direccion, telefono)
horarios = []                            # (horario_id, oficina_id, inicio, fin)
oficina_con_horario = {}

tramites, t_req, t_ofi, t_norma, costos = [], [], [], [], []


# ---------------------------------------------------------------- reglas de parseo
def separar_institucion(s):
    s = limpio(s)
    m = re.match(r'^(.*\S)\s+[-–]\s+(\S+)$', s)
    if m:
        return m.group(1), m.group(2)
    rep['institucion_sin_sigla'] += 1
    return s, None


def duracion(s):
    s = limpio(s)
    if not s:
        return None, None
    m = re.match(r'^(\d+)\s*(minutos?|horas?|d[ií]as?|mes(?:es)?)$', s, re.I)
    if not m:
        rep['duracion_no_reconocida'] += 1
        avisos.append(f'Duración no reconocida: "{s}" → NULL')
        return None, None
    u = m.group(2).lower()
    u = 'minuto' if u.startswith('min') else 'hora' if u.startswith('hora') else 'mes' if u.startswith('mes') else 'dia'
    return int(m.group(1)), UNIDAD_ID[u]


def fecha(s):
    s = limpio(s)
    if not s:
        return None
    d, mth, y, hh, mm = re.match(r'^(\d\d)-(\d\d)-(\d{4}) (\d\d):(\d\d)$', s).groups()
    return f'{y}-{mth}-{d} {hh}:{mm}:00'


def lista_requisitos(s):
    if not limpio(s):
        return []
    out, vistos = [], set()
    for linea in s.split('\n'):
        t = limpio(linea)
        if not t or t.upper() == 'REQUISITOS':
            continue
        t = re.sub(r'^[-•*·]+\s*', '', t)                    # viñetas
        t = re.sub(r'^\d{1,3}\s*[.)\-–]+\s*-?\s*', '', t)     # numeración "2.- " "3) "
        t = re.sub(r'[\s,;.]+$', '', t).strip()               # puntuación final
        if not t:
            continue
        if t in vistos:
            rep['requisito_repetido_en_tramite'] += 1
            continue
        vistos.add(t)
        out.append(t)
    return out


def normas_de(marco, obs):
    """Devuelve (lista_normas, observaciones_corregidas)."""
    m = limpio(marco)
    if not m:
        return [], obs
    if m.startswith('Última actualización'):
        rep['marco_legal_era_fecha'] += 1
        return [], obs
    if m.startswith('Observaciones'):
        rep['marco_legal_era_observacion'] += 1
        texto = limpio(re.sub(r'^Observaciones:\s*', '', m))
        if not limpio(obs) and texto:
            rep['observacion_recuperada'] += 1
            return [], texto
        return [], obs
    partes = re.split(r'\n|;|\s+(?=R\.M\.\s*N)', m)
    out = []
    for p in partes:
        p = limpio(p.strip('"“” '))
        p = re.sub(r'[\s\-.]+$', '', p or '').strip() if p else None
        if p and len(p) > 2 and p not in out:
            out.append(p)
    return out, obs


def monto(s):
    """'78 BS' -> (78.00, 'BS'); '6.112 BS' -> (6112.00, 'BS'); '38.50 BS' -> (38.50, 'BS')."""
    s = limpio(s)
    if not s:
        return None, None
    s = s.rstrip(',').strip()
    m = re.match(r'^([\d.,]+)\s*(BS|UFV|SUS)$', s, re.I)
    if not m:
        rep['monto_no_reconocido'] += 1
        avisos.append(f'Monto no reconocido: "{s}" → NULL')
        return None, None
    num, mon = m.group(1), m.group(2).upper()
    if re.match(r'^\d{1,3}(\.\d{3})+$', num):          # separador de miles
        rep['monto_con_separador_miles'] += 1
        num = num.replace('.', '')
    num = num.replace(',', '.')
    return round(float(num), 2), mon


def cuenta_limpia(s):
    s = limpio(s)
    if not s:
        return None
    s = re.sub(r'\(.*?\)', '', s)                      # "(Banco Union)"
    s = re.sub(r'\s+', '', s).strip(',')
    if re.match(r'^[0-9][0-9-]*[0-9]$', s) and len(re.sub(r'\D', '', s)) >= 5:
        return s
    if s not in ('', '-', '--', '---', '----'):
        avisos.append(f'Cuenta no válida: "{s}" → NULL')
    return None


def lista_costos(s):
    if not limpio(s):
        return []
    out = []
    for p in re.split(r',+(?=Concepto de pago:)', s.strip().rstrip(',')):
        g = lambda pat: (re.search(pat, p).group(1) if re.search(pat, p) else None)
        c = dict(concepto=limpio(g(r'Concepto de pago:[ \t]*([^\n]*)')),
                 forma=limpio(g(r'Forma de pago:\s*([A-Za-z]+)')),
                 banco=limpio(g(r'N° Cuenta Bancaria \(([^)]*)\)')),
                 cuenta=g(r'N° Cuenta Bancaria \([^)]*\):[ \t]*([^\n]*)'),
                 monto=g(r'Monto:[ \t]*([^\n]*)'))
        if not c['concepto'] and not c['forma'] and not limpio(c['monto']):
            rep['costo_vacio_descartado'] += 1
            continue
        out.append(c)
    return out


def lista_oficinas(s):
    if not limpio(s):
        return []
    out = []
    for p in re.split(r',\s*(?=(?:Departamento:|Dirección:))', s.replace('\xa0', ' ')):
        dep = re.search(r'Departamento:\s*(.*?)\s+Dirección:', p, re.S)
        dire = re.search(r'Dirección:\s*(.*?)\s*\n', p + '\n', re.S)
        tel = re.search(r'Teléfono:[ \t]*([^\n]*)', p)
        hs = re.findall(r'Hora Inicio:\s*(\d{1,2}:\d\d).*?Hora Fin:\s*(\d{1,2}:\d\d)', p, re.S)
        d = limpio(dire.group(1)) if dire else None
        if not d:
            rep['oficina_sin_direccion'] += 1
            continue
        out.append(dict(dep=limpio(dep.group(1)) if dep else None, dir=d.rstrip(','),
                        tel=limpio(tel.group(1)) if tel else None, horas=hs))
    return out


# ---------------------------------------------------------------- proceso principal
with open(ENTRADA, encoding='utf-8', newline='') as f:
    filas = list(csv.DictReader(f))
rep['filas_originales'] = len(filas)

for r in filas:
    tid = int(re.search(r'/tramite/(\d+)', r['url']).group(1))
    nom, sigla = separar_institucion(r['institucion'])
    correo = limpio(r['contacto'])
    if correo and '@' not in correo:          # 'Sin correo electrónico'
        rep['correo_sin_dato_a_null'] += 1
        correo = None
    iid = instituciones.id(nom, sigla, correo, limpio(r['web']))
    if instituciones.filas[iid - 1][2] != sigla:
        rep['institucion_duplicada_unificada'] += 1
        avisos.append(f'Institución escrita de dos formas: "{nom} - {sigla}" se unifica con '
                      f'"{instituciones.filas[iid - 1][1]} - {instituciones.filas[iid - 1][2]}"')
    cid = categorias.id(limpio(r['categoria']))
    cant, uid = duracion(r['duracion'])
    obs = limpio(re.sub(r'^Observaciones:\s*', '', r['observaciones'] or ''))
    lista_n, obs = normas_de(r['marco_legal'], obs)
    pres, linea = int(r['es_presencial']), int(r['es_en_linea'])
    tramites.append((tid, limpio(r['titulo']), limpio(r['descripcion']),
                     limpio(re.sub(r'^PROCEDIMIENTO\s*', '', r['procedimiento'] or '')), obs,
                     pres, linea, cant, uid, int(r['calificacion']), fecha(r['ultima_actualizacion']), iid, cid))

    for orden, t in enumerate(lista_requisitos(r['requisitos']), 1):
        t_req.append((tid, requisitos.id(t), orden))

    for t in lista_n:
        t_norma.append((tid, normas.id(t)))

    vistos = set()
    for o in lista_oficinas(r['ubicaciones']):
        rep['menciones_oficina'] += 1
        oid = oficinas.id((iid, o['dir']))
        if oid not in oficina_filas:
            dep_id = DEPTO_ID.get(clave_ci(o['dep'])) if o['dep'] else None
            oficina_filas[oid] = (iid, dep_id, o['dir'][:400], (o['tel'] or None) and o['tel'][:100])
        if o['horas'] and oid not in oficina_con_horario:
            inicios = set()
            for ini, fin in o['horas']:
                ini, fin = ini.zfill(5), fin.zfill(5)
                if ini in inicios or fin <= ini:
                    rep['horario_invalido_o_repetido'] += 1
                    continue
                inicios.add(ini)
                horarios.append((len(horarios) + 1, oid, ini + ':00', fin + ':00'))
            oficina_con_horario[oid] = tuple(o['horas'])
        elif o['horas'] and oficina_con_horario[oid] != tuple(o['horas']):
            rep['horario_distinto_misma_oficina'] += 1
        if oid not in vistos:
            vistos.add(oid)
            t_ofi.append((tid, oid))

    for c in lista_costos(r['costo_descripcion']):
        rep['costos'] += 1
        val, mon = monto(c['monto'])
        if val is None:
            rep['costo_sin_monto'] += 1
        forma = (c['forma'] or '').upper()
        if forma not in ('EFECTIVO', 'DEPOSITO', 'CPT'):
            rep['costo_sin_forma'] += 1
            avisos.append(f'Trámite {tid}: costo sin forma de pago reconocida → se omite')
            continue
        fid = formas.id(forma)
        cta = cuenta_limpia(c['cuenta'])
        cta_id = None
        if cta:
            bid = bancos.id('Banco Unión' if clave_ci(c['banco'] or 'Banco Unión').startswith('banco union') else c['banco'])
            cta_id = cuentas.id(cta, bid)
        concepto = c['concepto'] or 'Sin concepto especificado'
        if not c['concepto']:
            rep['costo_sin_concepto'] += 1
        costos.append((len(costos) + 1, tid, concepto[:400], val, MONEDA_ID.get(mon) if mon else None, fid, cta_id))

# ---------------------------------------------------------------- validaciones (mismas reglas que el DDL)
def unico(nombre, valores):
    c = Counter(valores)
    rep_ = [k for k, v in c.items() if v > 1]
    assert not rep_, f'Duplicados en {nombre}: {rep_[:3]}'

unico('tramite.tramite_id', [t[0] for t in tramites])
unico('tramite(institucion_id, titulo)', [(t[11], clave_ci(t[1])) for t in tramites])
unico('institucion.nombre', [clave_ci(i[1]) for i in instituciones.filas])
assert all(t[5] or t[6] for t in tramites), 'Trámite sin modalidad'
assert all(0 <= t[9] <= 5 for t in tramites)
assert all((t[7] is None) == (t[8] is None) for t in tramites)
assert all(i[3] is None or re.match(r'^[^@\s]+@[^@\s]+\.[^@\s]+$', i[3]) for i in instituciones.filas), 'correo inválido'
assert all((c[3] is None) == (c[4] is None) for c in costos)
assert all(c[3] is None or c[3] >= 0 for c in costos)
assert all(len(t[1]) <= 255 for t in tramites)
assert all(len(i[1]) <= 120 for i in instituciones.filas)

# ---------------------------------------------------------------- tablas finales
TABLAS = OrderedDict([
    ('departamento', (['departamento_id', 'nombre'], [(i + 1, d) for i, d in enumerate(DEPARTAMENTOS)])),
    ('categoria', (['categoria_id', 'nombre'], categorias.filas)),
    ('institucion', (['institucion_id', 'nombre', 'sigla', 'correo', 'sitio_web'], instituciones.filas)),
    ('unidad_tiempo', (['unidad_tiempo_id', 'nombre', 'equivalente_minutos'], UNIDADES)),
    ('forma_pago', (['forma_pago_id', 'nombre'], formas.filas)),
    ('moneda', (['moneda_id', 'codigo', 'nombre'], MONEDAS)),
    ('banco', (['banco_id', 'nombre'], bancos.filas)),
    ('requisito', (['requisito_id', 'descripcion'], requisitos.filas)),
    ('norma', (['norma_id', 'descripcion'], normas.filas)),
    ('tramite', (['tramite_id', 'titulo', 'descripcion', 'procedimiento', 'observaciones', 'es_presencial',
                  'es_en_linea', 'duracion_cantidad', 'unidad_tiempo_id', 'calificacion', 'fecha_actualizacion',
                  'institucion_id', 'categoria_id'], tramites)),
    ('oficina', (['oficina_id', 'institucion_id', 'departamento_id', 'direccion', 'telefono'],
                 [(k,) + v for k, v in sorted(oficina_filas.items())])),
    ('cuenta_bancaria', (['cuenta_id', 'numero', 'banco_id'], cuentas.filas)),
    ('horario', (['horario_id', 'oficina_id', 'hora_inicio', 'hora_fin'], horarios)),
    ('tramite_requisito', (['tramite_id', 'requisito_id', 'orden'], t_req)),
    ('tramite_oficina', (['tramite_id', 'oficina_id'], t_ofi)),
    ('tramite_norma', (['tramite_id', 'norma_id'], t_norma)),
    ('costo', (['costo_id', 'tramite_id', 'concepto', 'monto', 'moneda_id', 'forma_pago_id', 'cuenta_id'], costos)),
])

os.makedirs(SALIDA, exist_ok=True)
for tabla, (cols, rows) in TABLAS.items():
    with open(os.path.join(SALIDA, tabla + '.csv'), 'w', encoding='utf-8', newline='') as f:
        w = csv.writer(f)
        w.writerow(cols)
        w.writerows(rows)


def sql_val(v):
    if v is None:
        return 'NULL'
    if isinstance(v, (int, float)):
        return repr(v)
    return "'" + str(v).replace('\\', '\\\\').replace("'", "''") + "'"


with open(SQL, 'w', encoding='utf-8', newline='\n') as f:
    f.write('-- 02_carga_datos.sql – Carga de datos transformados (GENERADO por scripts/transformacion/transformar.py)\n')
    f.write('-- Motor: MySQL 8.0. Ejecutar DESPUÉS de 01_creacion_esquema.sql.\n')
    f.write('-- No editar a mano: si cambian las reglas de limpieza, volver a ejecutar transformar.py.\n\n')
    f.write("SET NAMES utf8mb4;\nUSE tramites_bo;\nSET FOREIGN_KEY_CHECKS = 1;\nSTART TRANSACTION;\n\n")
    for tabla, (cols, rows) in TABLAS.items():
        f.write(f'-- {tabla}: {len(rows)} filas\n')
        for i in range(0, len(rows), 200):
            lote = rows[i:i + 200]
            f.write(f'INSERT INTO {tabla} ({", ".join(cols)}) VALUES\n')
            f.write(',\n'.join('(' + ', '.join(sql_val(v) for v in r) + ')' for r in lote) + ';\n')
        f.write('\n')
    f.write('COMMIT;\n\n-- Verificación de conteos (deben coincidir con datos/transformados/reporte_limpieza.md)\n')
    f.write('SELECT tabla, filas, esperado, IF(filas = esperado, \'OK\', \'REVISAR\') AS estado FROM (\n'
            + '\nUNION ALL '.join(f"SELECT '{t}' AS tabla, (SELECT COUNT(*) FROM {t}) AS filas, {len(r)} AS esperado"
                                   for t, (c, r) in TABLAS.items()) + '\n) x;\n')

# ---------------------------------------------------------------- reporte
deps_usados = Counter(v[1] for v in oficina_filas.values())
with open(os.path.join(SALIDA, 'reporte_limpieza.md'), 'w', encoding='utf-8') as f:
    f.write('# Reporte de limpieza y transformación (generado automáticamente)\n\n')
    f.write('## Filas por tabla\n\n| Tabla | Filas |\n|---|---|\n')
    for t, (c, r) in TABLAS.items():
        f.write(f'| {t} | {len(r)} |\n')
    f.write('\n## Contadores de limpieza\n\n| Indicador | Cantidad |\n|---|---|\n')
    for k, v in sorted(rep.items()):
        f.write(f'| {k} | {v} |\n')
    f.write(f'| oficinas_con_departamento | {sum(v for k, v in deps_usados.items() if k)} |\n')
    f.write('\n## Casos documentados\n\n' + ('\n'.join(f'- {a}' for a in avisos) or '- Ninguno') + '\n')

print('Listo.')
for t, (c, r) in TABLAS.items():
    print(f'  {t:18s} {len(r):6d}')
print(dict(rep))
