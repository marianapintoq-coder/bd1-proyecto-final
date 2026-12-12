# Reporte de limpieza y transformación (generado automáticamente)

## Filas por tabla

| Tabla | Filas |
|---|---|
| departamento | 9 |
| categoria | 11 |
| institucion | 124 |
| unidad_tiempo | 4 |
| forma_pago | 3 |
| moneda | 3 |
| banco | 1 |
| requisito | 6944 |
| norma | 382 |
| tramite | 1315 |
| oficina | 397 |
| cuenta_bancaria | 50 |
| horario | 605 |
| tramite_requisito | 9863 |
| tramite_oficina | 3500 |
| tramite_norma | 1134 |
| costo | 1314 |

## Contadores de limpieza

| Indicador | Cantidad |
|---|---|
| correo_sin_dato_a_null | 24 |
| costo_sin_concepto | 328 |
| costo_sin_monto | 251 |
| costo_vacio_descartado | 70 |
| costos | 1314 |
| filas_originales | 1315 |
| horario_invalido_o_repetido | 1 |
| institucion_duplicada_unificada | 1 |
| institucion_sin_sigla | 24 |
| marco_legal_era_fecha | 304 |
| marco_legal_era_observacion | 153 |
| menciones_oficina | 3500 |
| monto_con_separador_miles | 12 |
| requisito_repetido_en_tramite | 650 |
| oficinas_con_departamento | 175 |

## Casos documentados

- Institución escrita de dos formas: "Ministerio de Desarrollo Rural y Tierras - MINDRT" se unifica con "Ministerio de Desarrollo Rural y Tierras - MDRyT"
- Cuenta no válida: "CAJADELADDE-TARIJA" → NULL
- Cuenta no válida: "SECANCELAENCAJADELADDE-TARIJA" → NULL
- Cuenta no válida: "ENCAJADELADDETARIJA" → NULL
- Cuenta no válida: "CuentaEGPP" → NULL
- Cuenta no válida: "CAJADELADDE-TARIJA" → NULL
- Cuenta no válida: "Indicarqueesparaeltrámitesolicitado" → NULL
- Cuenta no válida: "Indicarqueesparaeltrámitesolicitado" → NULL
- Cuenta no válida: "SECANCELAENCAJADELADDE-TARIJA" → NULL
- Cuenta no válida: "SECANCELAENCAJADELADDE-TARIJA" → NULL
- Cuenta no válida: "SEDEPOSITAENCAJADELADDETARIJA" → NULL
- Cuenta no válida: "SECANCELAENCAJADELADDE-TARIJA" → NULL
- Cuenta no válida: "SECANCELAENCAJADELADDE-TARIJA" → NULL
- Cuenta no válida: "SEPAGAENCAJADELADDETARIJA" → NULL
- Cuenta no válida: "SECANCELAENCAJADELADDETARIJA" → NULL
- Cuenta no válida: "Indicarqueesparaeltrámitesolicitado" → NULL
- Cuenta no válida: "1000004669343-BOLIVIANOS" → NULL
- Cuenta no válida: "1000004669343-BOLIVIANOS" → NULL
- Cuenta no válida: "IndicaralcajerodelBancoqueesparaCOMIBOL" → NULL
- Cuenta no válida: "IndicaralcajerodelBancoqueesparaCOMIBOL" → NULL
- Cuenta no válida: "IndicaralcajerodelBancoqueesparaCOMIBOL" → NULL
- Cuenta no válida: "IndicaralcajerodelBancoqueesparaCOMIBOL" → NULL
- Cuenta no válida: "IndicaralcajeroqueesparaelSEGIP" → NULL
- Cuenta no válida: "IndicaralcajeroqueesparaelSEGIP" → NULL
- Cuenta no válida: "IndicaralcajeroqueesparaelSEGIP" → NULL
- Cuenta no válida: "ServicioPPTEBancoUnión" → NULL
- Cuenta no válida: "Efectivo" → NULL
- Cuenta no válida: "Sincosto" → NULL
- Cuenta no válida: "IndicaralcajerodelbancoqueesparaLicencia" → NULL
- Cuenta no válida: "IndicaralcajerodelbancoqueesparaLicencia" → NULL
- Cuenta no válida: "Nohaynúmerodecuenta" → NULL
- Cuenta no válida: "Nohaynúmerodecuenta" → NULL
- Cuenta no válida: "IndicaralcajerodelbancoqueesparaLicencia" → NULL
- Cuenta no válida: "IndicaralcajerodelbancoqueesparaLicencia" → NULL
- Cuenta no válida: "IndicaralcajerodelbancoqueesparaLicencia" → NULL
- Cuenta no válida: "IndicaralcajerodelbancoqueesparaLicencia" → NULL
- Cuenta no válida: "IndicaralcajerodelBcoqueesparalicencia" → NULL
- Cuenta no válida: "IndicaralcajerodelBcoqueesparalicencia" → NULL
