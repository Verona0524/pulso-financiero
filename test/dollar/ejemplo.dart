/// Lecturas de prueba con el formato de docs/dolar-json.md. Los textos son
/// inventados.
Map<String, dynamic> ejemplo() => {
  'version': 1,
  'generado': '2026-12-18T14:05:00-05:00',
  'periodo': {'tipo': 'semana', 'desde': '2026-12-14', 'hasta': '2026-12-18'},
  'apertura': 3495.69,
  'cierre': 3488.99,
  'maximo': 3541.20,
  'minimo': 3482.10,
  'dia_mayor_movimiento': {'fecha': '2026-12-18', 'cambio': -41.30},
  'referencia_internacional': {'valor': 3486.40, 'hora': 'final del día'},
  'trm': {'fecha': '2026-12-18', 'valor': 3501.15},
  'titular': 'Mi lectura: esperar (confianza media)',
  'senal': 'ESPERAR',
  'confianza': 'media',
  'resumen': [
    'EJEMPLO: el dólar **cerró casi igual** a como abrió, pero con una caída fuerte el viernes.',
    'Durante la semana subió hasta el jueves y devolvió todo el último día.',
  ],
  'claves': [
    'EJEMPLO: precio del petróleo',
    'EJEMPLO: decisión del Banco de la República',
  ],
  'dias': [
    {'fecha': '2026-12-14', 'cierre': 3502.10, 'cambio': 6.41},
    {'fecha': '2026-12-15', 'cierre': 3511.80, 'cambio': 9.70},
    {'fecha': '2026-12-16', 'cierre': 3519.45, 'cambio': 7.65},
    {'fecha': '2026-12-17', 'cierre': 3530.29, 'cambio': 10.84},
    {'fecha': '2026-12-18', 'cierre': 3488.99, 'cambio': -41.30},
  ],
  'fuentes': [
    {'nombre': 'Yahoo Finance', 'url': 'https://finance.yahoo.com'},
    {'nombre': 'datos.gov.co', 'url': 'https://www.datos.gov.co'},
  ],
  'texto_md': '# Semana\n\n- EJEMPLO: **caída** el viernes',
  'aviso': 'Contenido informativo. No es una recomendación de inversión.',
};

Map<String, dynamic> anterior() => ejemplo()
  ..['generado'] = '2026-12-11T14:05:00-05:00'
  ..['periodo'] = {
    'tipo': 'semana',
    'desde': '2026-12-07',
    'hasta': '2026-12-11',
  }
  ..['cierre'] = 3495.10;
