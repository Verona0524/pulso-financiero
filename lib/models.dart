// ignore_for_file: prefer_initializing_formals
import 'i18n.dart';

/// Modelos de datos de la app.
class Country {
  final String code; // Código ISO/BIS (CO, US, XM...)
  final String flag;
  final String cpiAgency; // Quién publica la inflación
  final String _name, _centralBank, _rateName, _cpiSchedule, _rateSchedule;

  // Los parámetros con nombre no pueden ser privados.
  const Country({
    required this.code,
    required String name,
    required this.flag,
    required String centralBank,
    required String rateName,
    this.cpiAgency = '',
    String cpiSchedule = '',
    String rateSchedule = '',
  }) : _name = name,
       _centralBank = centralBank,
       _rateName = rateName,
       _cpiSchedule = cpiSchedule,
       _rateSchedule = rateSchedule;

  _CountryEn? get _en => isEn ? _countryEn[code] : null;
  String get name => _en?.name ?? _name;
  String get centralBank => _en?.bank ?? _centralBank;
  String get rateName => _en?.rate ?? _rateName;

  /// Cuándo publica la inflación, en palabras.
  String get cpiSchedule => _en?.cpi ?? _cpiSchedule;

  /// Cuándo anuncia el banco central.
  String get rateSchedule => _en?.rates ?? _rateSchedule;
}

typedef _CountryEn = ({
  String name,
  String bank,
  String rate,
  String cpi,
  String rates,
});

/// Textos de cada país en inglés.
const Map<String, _CountryEn> _countryEn = {
  'CO': (
    name: 'Colombia',
    bank: 'Banco de la República',
    rate: 'Policy rate',
    cpi:
        'DANE publishes the previous month\'s CPI in the first business days '
        'of each month (usually between the 5th and 10th), at 6:00 p.m.',
    rates:
        'The Board sets the rate at 8 meetings a year (Jan, Mar, Apr, Jun, '
        'Jul, Sep, Oct and Dec) and announces it at the end of the meeting.',
  ),
  'US': (
    name: 'United States',
    bank: 'Federal Reserve (Fed)',
    rate: 'Federal funds rate',
    cpi:
        'The Bureau of Labor Statistics (BLS) publishes CPI around the middle '
        'of each month, at 8:30 a.m. Washington time.',
    rates:
        'The FOMC meets 8 times a year and announces on the second day of '
        'the meeting at 2:00 p.m. Washington time.',
  ),
  'XM': (
    name: 'Euro area',
    bank: 'European Central Bank (ECB)',
    rate: 'Deposit facility rate',
    cpi:
        'Eurostat publishes a flash estimate on the first business day of the '
        'next month and the final figure around the middle of that month.',
    rates:
        'The ECB sets its rate every 6 weeks (8 times a year) and announces '
        'it at 2:15 p.m. Frankfurt time.',
  ),
  'MX': (
    name: 'Mexico',
    bank: 'Banco de México',
    rate: 'Target rate',
    cpi:
        'INEGI publishes monthly inflation around the 9th of each month and '
        'the first-half-of-month figure around the 24th.',
    rates:
        'Banxico announces 8 decisions a year, on Thursdays at 1:00 p.m. '
        'Mexico City time.',
  ),
  'BR': (
    name: 'Brazil',
    bank: 'Banco Central do Brasil',
    rate: 'Selic rate',
    cpi:
        'IBGE publishes the IPCA around the 10th of each month, at 9:00 a.m. '
        'Brasília time.',
    rates:
        'Copom meets 8 times a year and announces the Selic on Wednesday, '
        'after 6:30 p.m. Brasília time.',
  ),
  'CL': (
    name: 'Chile',
    bank: 'Banco Central de Chile',
    rate: 'Monetary policy rate',
    cpi:
        'INE publishes the CPI on the 8th of each month (or the nearest '
        'business day), at 8:00 a.m.',
    rates:
        'The Central Bank of Chile\'s Board holds 8 meetings a year and '
        'announces the rate at 6:00 p.m. on the last day of the meeting.',
  ),
  'PE': (
    name: 'Peru',
    bank: 'Banco Central de Reserva del Perú',
    rate: 'Reference rate',
    cpi:
        'INEI publishes Metropolitan Lima\'s inflation on the first day of '
        'each month.',
    rates:
        'The BCRP Board sets the rate once a month, usually on the second '
        'Thursday, and announces it at 7:00 p.m. Lima time.',
  ),
};

/// Una observación de una serie de tiempo (mes o día).
class Observation {
  final DateTime date;
  final double value;
  const Observation(this.date, this.value);

  Map<String, dynamic> toJson() => {'d': date.toIso8601String(), 'v': value};
  factory Observation.fromJson(Map<String, dynamic> j) =>
      Observation(DateTime.parse(j['d'] as String), (j['v'] as num).toDouble());
}

/// Indicadores de un país ya procesados.
class CountrySnapshot {
  final Country country;
  final List<Observation> policyRate; // Tasa de política (mensual)
  final Observation? latestPolicyRate; // Último dato diario
  final List<Observation> inflationYoY; // Inflación anual %
  final List<Observation> inflationMoM; // Inflación mensual %
  /// Cada cambio de la tasa (fecha en que empezó a regir y nuevo valor).
  final List<Observation> rateChanges;

  /// De dónde salió el último dato de inflación (ej. "DANE").
  final String inflationSource;
  final DateTime fetchedAt;

  const CountrySnapshot({
    required this.country,
    required this.policyRate,
    required this.latestPolicyRate,
    required this.inflationYoY,
    required this.inflationMoM,
    this.rateChanges = const [],
    this.inflationSource = '',
    required this.fetchedAt,
  });

  Observation? get lastYoY => inflationYoY.isEmpty ? null : inflationYoY.last;
  Observation? get prevYoY =>
      inflationYoY.length < 2 ? null : inflationYoY[inflationYoY.length - 2];
  Observation? get lastMoM => inflationMoM.isEmpty ? null : inflationMoM.last;
  Observation? get currentRate =>
      latestPolicyRate ?? (policyRate.isEmpty ? null : policyRate.last);

  /// Tasa vigente hace ~1 mes, para saber si subió o bajó.
  Observation? get previousRate {
    final cur = currentRate;
    if (cur == null) return null;
    for (final o in policyRate.reversed) {
      if (o.value != cur.value) return o;
    }
    return null;
  }

  Map<String, dynamic> toJson() => {
    'country': country.code,
    'policyRate': _finite(policyRate),
    'latestPolicyRate': latestPolicyRate?.value.isFinite == true
        ? latestPolicyRate!.toJson()
        : null,
    'inflationYoY': _finite(inflationYoY),
    'inflationMoM': _finite(inflationMoM),
    'rateChanges': _finite(rateChanges),
    'inflationSource': inflationSource,
    'fetchedAt': fetchedAt.toIso8601String(),
  };

  static List<Map<String, dynamic>> _finite(List<Observation> l) => [
    for (final o in l)
      if (o.value.isFinite) o.toJson(),
  ];

  static CountrySnapshot fromJson(Map<String, dynamic> j, Country c) {
    List<Observation> list(String k) => ((j[k] as List?) ?? const [])
        .map((e) => Observation.fromJson(e as Map<String, dynamic>))
        .toList();
    return CountrySnapshot(
      country: c,
      policyRate: list('policyRate'),
      latestPolicyRate: j['latestPolicyRate'] == null
          ? null
          : Observation.fromJson(j['latestPolicyRate'] as Map<String, dynamic>),
      inflationYoY: list('inflationYoY'),
      inflationMoM: list('inflationMoM'),
      rateChanges: list('rateChanges'),
      inflationSource: (j['inflationSource'] as String?) ?? '',
      fetchedAt: DateTime.parse(j['fetchedAt'] as String),
    );
  }
}

enum EventType { rateDecision, inflationRelease }

/// Evento del calendario económico.
class EconomicEvent {
  final String countryCode;
  final DateTime date;
  final EventType type;
  final String _title, _titleEn;
  final String source;

  /// true si la entidad aún no confirmó el día y es una fecha probable.
  final bool estimated;
  final String _time;

  // Los parámetros con nombre no pueden ser privados.
  const EconomicEvent({
    required this.countryCode,
    required this.date,
    required this.type,
    required String title,
    String titleEn = '',
    required this.source,
    this.estimated = false,
    String time = '',
  }) : _title = title,
       _titleEn = titleEn,
       _time = time;

  String get title => isEn && _titleEn.isNotEmpty ? _titleEn : _title;

  /// Hora del anuncio en texto (hora local de la entidad), si se conoce.
  String get time {
    if (!isEn) return _time;
    var t = _time
        .replaceAll('p. m.', 'p.m.')
        .replaceAll('a. m.', 'a.m.')
        .replaceAll('después de', 'after');
    for (final (a, b) in const [
      ('Fráncfort', 'Frankfurt'),
      ('Ciudad de México', 'Mexico City'),
      ('Bruselas', 'Brussels'),
      ('Brasilia', 'Brasília'),
    ]) {
      t = t.replaceAll(a, b);
    }
    return t;
  }
}
