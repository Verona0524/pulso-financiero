import '../models.dart';

/// Fechas oficiales de decisiones de tasas publicadas por cada banco central.
/// Revisadas el 10-dic-2026. Actualizar cuando los bancos publiquen cambios.
/// Fuentes:
///  - Fed: federalreserve.gov (comunicado del 12-nov-2026, calendario 2027)
///  - BCE: ecb.europa.eu/press/calendars/mgcgc
///  - Banco de la República: banrep.gov.co, calendario de la Junta Directiva
/// Pendiente: Banxico, BCB (Copom), BCCh y BCRP.
final List<EconomicEvent> officialEvents = [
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
    EconomicEvent(
      countryCode: 'US',
      date: d,
      type: EventType.rateDecision,
      title: 'Decisión de tasas de la Fed (FOMC)',
      source: 'federalreserve.gov',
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
    EconomicEvent(
      countryCode: 'XM',
      date: d,
      type: EventType.rateDecision,
      title: 'Decisión de política monetaria del BCE',
      source: 'ecb.europa.eu',
    ),
  // Banco de la República (Colombia)
  for (final d in [
    DateTime(2027, 1, 29),
    DateTime(2027, 7, 30),
    DateTime(2027, 10, 29),
  ])
    EconomicEvent(
      countryCode: 'CO',
      date: d,
      type: EventType.rateDecision,
      title: 'Decisión de tasa del Banco de la República',
      source: 'banrep.gov.co',
    ),
];
