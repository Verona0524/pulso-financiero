import '../models.dart';

/// Fechas oficiales de anuncios: decisiones de tasas de los bancos centrales y
/// publicación del dato de inflación de cada país.
/// Revisadas el 10-dic-2026. Actualizar cuando las entidades publiquen cambios.
///
/// Fuentes de las decisiones de tasas:
///  - Fed: federalreserve.gov (calendario FOMC 2027)
///  - BCE: ecb.europa.eu/press/calendars/mgcgc
///  - Banco de la República: banrep.gov.co, calendario de la Junta Directiva
///  - Banxico: calendario oficial de anuncios de política monetaria 2027
///  - Copom: bcb.gov.br (calendario 2027 publicado en junio de 2026)
///  - Banco Central de Chile: bcentral.cl, calendario de política monetaria
///  - BCRP: el Directorio se reúne cada mes (normalmente el segundo jueves);
///    las fechas de 2027 son probables hasta que el BCRP las confirme.
///
/// Fuentes de la publicación de inflación:
///  - BLS: bls.gov/schedule/news_release/cpi.htm (calendario 2027)
///  - Eurostat: calendario de la estimación rápida del IPCA (ecb.europa.eu)
///  - DANE, INEGI, IBGE: calendarios oficiales (próxima publicación)
///  - INE Chile (día 8) e INEI Perú (día 1): fechas probables según su
///    calendario habitual.
final List<EconomicEvent> officialEvents = [
  // ───────────── Decisiones de tasas ─────────────
  // Reserva Federal (día del anuncio)
  for (final d in [
    DateTime(2027, 1, 27),
    DateTime(2027, 3, 17),
    DateTime(2027, 4, 28),
    DateTime(2027, 6, 9),
    DateTime(2027, 7, 28),
    DateTime(2027, 9, 15),
    DateTime(2027, 11, 17),
  ])
    _rate(
      'US',
      d,
      'Decisión de tasas de la Fed (FOMC)',
      'Fed rate decision (FOMC)',
      'federalreserve.gov',
      time: '2:00 p. m. (Washington)',
    ),
  // BCE
  for (final d in [
    DateTime(2026, 12, 17),
    DateTime(2027, 2, 4),
    DateTime(2027, 3, 18),
    DateTime(2027, 4, 29),
    DateTime(2027, 6, 10),
    DateTime(2027, 7, 22),
    DateTime(2027, 9, 9),
    DateTime(2027, 10, 28),
    DateTime(2027, 12, 16),
  ])
    _rate(
      'XM',
      d,
      'Decisión de política monetaria del BCE',
      'ECB monetary policy decision',
      'ecb.europa.eu',
      time: '2:15 p. m. (Fráncfort)',
    ),
  // Banco de la República (Colombia)
  for (final d in [
    DateTime(2026, 12, 18),
    DateTime(2027, 1, 29),
    DateTime(2027, 3, 31),
    DateTime(2027, 4, 30),
    DateTime(2027, 7, 30),
    DateTime(2027, 10, 29),
  ])
    _rate(
      'CO',
      d,
      'Decisión de tasa del Banco de la República',
      'Banco de la República rate decision',
      'banrep.gov.co',
    ),
  // Banco de México
  for (final d in [
    DateTime(2026, 12, 17),
    DateTime(2027, 2, 11),
    DateTime(2027, 3, 18),
    DateTime(2027, 5, 6),
    DateTime(2027, 6, 24),
    DateTime(2027, 8, 12),
    DateTime(2027, 9, 23),
    DateTime(2027, 11, 4),
    DateTime(2027, 12, 16),
  ])
    _rate(
      'MX',
      d,
      'Decisión de tasa de Banxico',
      'Banxico rate decision',
      'banxico.org.mx',
      time: '1:00 p. m. (Ciudad de México)',
    ),
  // Copom (Brasil)
  for (final d in [
    DateTime(2027, 1, 27),
    DateTime(2027, 3, 17),
    DateTime(2027, 4, 28),
    DateTime(2027, 6, 16),
    DateTime(2027, 8, 4),
    DateTime(2027, 9, 22),
    DateTime(2027, 10, 27),
    DateTime(2027, 12, 8),
  ])
    _rate(
      'BR',
      d,
      'Decisión de la tasa Selic (Copom)',
      'Selic rate decision (Copom)',
      'bcb.gov.br',
      time: 'después de 6:30 p. m. (Brasilia)',
    ),
  // Banco Central de Chile (último día de la reunión)
  for (final d in [
    DateTime(2026, 12, 15),
    DateTime(2027, 1, 26),
    DateTime(2027, 3, 30),
    DateTime(2027, 4, 27),
    DateTime(2027, 6, 15),
    DateTime(2027, 7, 27),
    DateTime(2027, 8, 31),
    DateTime(2027, 10, 26),
    DateTime(2027, 12, 14),
  ])
    _rate(
      'CL',
      d,
      'Decisión de tasa del Banco Central de Chile',
      'Central Bank of Chile rate decision',
      'bcentral.cl',
      time: '6:00 p. m. (Santiago)',
    ),
  // BCRP (Perú): 10-dic-2026 confirmado; 2027 probable (segundo jueves)
  _rate(
    'PE',
    DateTime(2026, 12, 10),
    'Decisión de tasa del BCRP',
    'BCRP rate decision',
    'bcrp.gob.pe',
    time: '7:00 p. m. (Lima)',
  ),
  for (var m = 1; m <= 12; m++)
    _rate(
      'PE',
      secondThursday(2027, m),
      'Decisión de tasa del BCRP',
      'BCRP rate decision',
      'bcrp.gob.pe',
      time: '7:00 p. m. (Lima)',
      estimated: true,
    ),

  // ───────────── Publicación del dato de inflación ─────────────
  // Estados Unidos (BLS): fecha → mes del dato
  for (final e in {
    DateTime(2026, 12, 10): DateTime(2026, 11),
    DateTime(2027, 1, 13): DateTime(2026, 12),
    DateTime(2027, 2, 11): DateTime(2027, 1),
    DateTime(2027, 3, 10): DateTime(2027, 2),
    DateTime(2027, 4, 13): DateTime(2027, 3),
    DateTime(2027, 5, 12): DateTime(2027, 4),
    DateTime(2027, 6, 10): DateTime(2027, 5),
    DateTime(2027, 7, 14): DateTime(2027, 6),
    DateTime(2027, 8, 11): DateTime(2027, 7),
    DateTime(2027, 9, 14): DateTime(2027, 8),
    DateTime(2027, 10, 14): DateTime(2027, 9),
    DateTime(2027, 11, 10): DateTime(2027, 10),
    DateTime(2027, 12, 10): DateTime(2027, 11),
  }.entries)
    _cpi(
      'US',
      e.key,
      e.value,
      'BLS',
      'bls.gov',
      time: '8:30 a. m. (Washington)',
    ),
  // Zona euro (Eurostat): estimación rápida + dato final de noviembre
  _cpi(
    'XM',
    DateTime(2026, 12, 17),
    DateTime(2026, 11),
    'Eurostat',
    'ec.europa.eu/eurostat',
    prefix: 'Inflación final de',
    prefixEn: 'Final inflation for',
  ),
  for (final e in {
    DateTime(2027, 1, 6): DateTime(2026, 12),
    DateTime(2027, 2, 2): DateTime(2027, 1),
    DateTime(2027, 3, 2): DateTime(2027, 2),
    DateTime(2027, 4, 1): DateTime(2027, 3),
    DateTime(2027, 5, 3): DateTime(2027, 4),
    DateTime(2027, 6, 1): DateTime(2027, 5),
    DateTime(2027, 7, 1): DateTime(2027, 6),
    DateTime(2027, 8, 3): DateTime(2027, 7),
    DateTime(2027, 9, 1): DateTime(2027, 8),
    DateTime(2027, 10, 1): DateTime(2027, 9),
    DateTime(2027, 11, 4): DateTime(2027, 10),
    DateTime(2027, 12, 1): DateTime(2027, 11),
  }.entries)
    _cpi(
      'XM',
      e.key,
      e.value,
      'Eurostat',
      'ec.europa.eu/eurostat',
      prefix: 'Inflación (estimación rápida) de',
      prefixEn: 'Inflation (flash estimate) for',
      time: '11:00 a. m. (Bruselas)',
    ),
  // Colombia (DANE)
  _cpi(
    'CO',
    DateTime(2027, 1, 8),
    DateTime(2026, 12),
    'DANE',
    'dane.gov.co',
    time: '6:00 p. m.',
  ),
  // México (INEGI)
  _cpi(
    'MX',
    DateTime(2027, 1, 7),
    DateTime(2026, 12),
    'INEGI',
    'inegi.org.mx',
    time: '6:00 a. m. (Ciudad de México)',
  ),
  // Brasil (IBGE)
  _cpi(
    'BR',
    DateTime(2026, 12, 11),
    DateTime(2026, 11),
    'IBGE',
    'ibge.gov.br',
    time: '9:00 a. m. (Brasilia)',
  ),
  _cpi(
    'BR',
    DateTime(2027, 1, 12),
    DateTime(2026, 12),
    'IBGE',
    'ibge.gov.br',
    time: '9:00 a. m. (Brasilia)',
  ),
  // Chile (INE): día 8 de cada mes (probable)
  for (var m = 1; m <= 12; m++)
    _cpi(
      'CL',
      DateTime(2027, m, 8),
      DateTime(2027, m - 1),
      'INE',
      'ine.gob.cl',
      time: '8:00 a. m. (Santiago)',
      estimated: true,
    ),
  // Perú (INEI): primer día de cada mes (probable)
  for (var m = 1; m <= 12; m++)
    _cpi(
      'PE',
      DateTime(2027, m, 1),
      DateTime(2027, m - 1),
      'INEI',
      'inei.gob.pe',
      estimated: true,
    ),
];

EconomicEvent _rate(
  String cc,
  DateTime d,
  String title,
  String titleEn,
  String source, {
  String time = '',
  bool estimated = false,
}) => EconomicEvent(
  countryCode: cc,
  date: d,
  type: EventType.rateDecision,
  title: title,
  titleEn: titleEn,
  source: source,
  time: time,
  estimated: estimated,
);

/// [month] es el mes al que corresponde el dato (DateTime(2027, 0) = dic 2026).
EconomicEvent _cpi(
  String cc,
  DateTime d,
  DateTime month,
  String agency,
  String source, {
  String prefix = 'Dato de inflación de',
  String prefixEn = 'Inflation data for',
  String time = '',
  bool estimated = false,
}) => EconomicEvent(
  countryCode: cc,
  date: d,
  type: EventType.inflationRelease,
  title: '$prefix ${_monthNames[month.month - 1]} ${month.year} ($agency)',
  titleEn:
      '$prefixEn ${_monthNamesEn[month.month - 1]} ${month.year} ($agency)',
  source: source,
  time: time,
  estimated: estimated,
);

/// Segundo jueves del mes (día habitual del Directorio del BCRP).
DateTime secondThursday(int year, int month) {
  var d = DateTime(year, month, 1);
  while (d.weekday != DateTime.thursday) {
    d = d.add(const Duration(days: 1));
  }
  return d.add(const Duration(days: 7));
}

const _monthNamesEn = [
  'January',
  'February',
  'March',
  'April',
  'May',
  'June',
  'July',
  'August',
  'September',
  'October',
  'November',
  'December',
];

const _monthNames = [
  'enero',
  'febrero',
  'marzo',
  'abril',
  'mayo',
  'junio',
  'julio',
  'agosto',
  'septiembre',
  'octubre',
  'noviembre',
  'diciembre',
];

/// Próximo evento de un país y tipo a partir de hoy.
EconomicEvent? nextEvent(String cc, EventType type, DateTime now) {
  final today = DateTime(now.year, now.month, now.day);
  final l =
      officialEvents
          .where(
            (e) =>
                e.countryCode == cc &&
                e.type == type &&
                !e.date.isBefore(today),
          )
          .toList()
        ..sort((a, b) => a.date.compareTo(b.date));
  return l.isEmpty ? null : l.first;
}
