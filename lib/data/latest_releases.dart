/// Últimos datos de inflación publicados por las entidades oficiales que el
/// BIS todavía no ha incorporado (el BIS tarda unos días o semanas).
///
/// La app usa estos datos encima de los del BIS: si un mes aparece aquí, este
/// valor manda. Cuando el BIS (o la API oficial) ya trae el mes, los dos
/// coinciden y no pasa nada.
///
/// Actualizado el 10-dic-2026. Para agregar un mes nuevo basta con añadir una
/// línea con el dato del comunicado oficial.
class OfficialRelease {
  final String countryCode;
  final DateTime month; // Mes al que corresponde el dato
  final double? yoy; // Variación anual %
  final double? mom; // Variación mensual %
  final double? ytd; // Acumulado en el año %, si la entidad lo publica
  final DateTime published;
  final String agency;
  final String note;

  const OfficialRelease({
    required this.countryCode,
    required this.month,
    this.yoy,
    this.mom,
    this.ytd,
    required this.published,
    required this.agency,
    this.note = '',
  });
}

final latestReleases = <OfficialRelease>[
  // Colombia: DANE, IPC noviembre 2026 (publicado el 7-dic-2026)
  OfficialRelease(
    countryCode: 'CO',
    month: DateTime(2026, 11),
    yoy: 6.62,
    mom: 0.37,
    ytd: 6.33,
    published: DateTime(2026, 12, 7),
    agency: 'DANE',
  ),
  // México: INEGI, INPC noviembre 2026 (publicado el 9-dic-2026)
  OfficialRelease(
    countryCode: 'MX',
    month: DateTime(2026, 11),
    yoy: 3.88,
    mom: 0.78,
    published: DateTime(2026, 12, 9),
    agency: 'INEGI',
  ),
  // Chile: INE, IPC noviembre 2026 (publicado el 7-dic-2026)
  OfficialRelease(
    countryCode: 'CL',
    month: DateTime(2026, 11),
    yoy: 4.8,
    mom: 0.6,
    ytd: 5.0,
    published: DateTime(2026, 12, 7),
    agency: 'INE',
  ),
  // Perú: INEI, IPC de Lima Metropolitana noviembre 2026 (1-dic-2026)
  OfficialRelease(
    countryCode: 'PE',
    month: DateTime(2026, 11),
    yoy: 6.27,
    mom: 1.08,
    ytd: 6.01,
    published: DateTime(2026, 12, 1),
    agency: 'INEI',
  ),
  // Zona euro: Eurostat, estimación rápida de noviembre 2026 (1-dic-2026)
  OfficialRelease(
    countryCode: 'XM',
    month: DateTime(2026, 11),
    yoy: 3.7,
    published: DateTime(2026, 12, 1),
    agency: 'Eurostat',
    note: 'estimación rápida',
  ),
];

/// Último comunicado oficial guardado para un país.
OfficialRelease? latestReleaseFor(String cc) {
  OfficialRelease? best;
  for (final r in latestReleases) {
    if (r.countryCode != cc) continue;
    if (best == null || r.month.isAfter(best.month)) best = r;
  }
  return best;
}
