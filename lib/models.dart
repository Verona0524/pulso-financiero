/// Modelos de datos de la app.
class Country {
  final String code; // Código ISO/BIS (CO, US, XM...)
  final String name;
  final String flag;
  final String centralBank;
  final String rateName;
  final String cpiAgency; // Quién publica la inflación
  final String cpiSchedule; // Cuándo la publica, en palabras
  final String rateSchedule; // Cuándo anuncia el banco central

  const Country({
    required this.code,
    required this.name,
    required this.flag,
    required this.centralBank,
    required this.rateName,
    this.cpiAgency = '',
    this.cpiSchedule = '',
    this.rateSchedule = '',
  });
}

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
  final String title;
  final String source;

  /// true si la entidad aún no confirmó el día y es una fecha probable.
  final bool estimated;

  /// Hora del anuncio en texto (hora local de la entidad), si se conoce.
  final String time;

  const EconomicEvent({
    required this.countryCode,
    required this.date,
    required this.type,
    required this.title,
    required this.source,
    this.estimated = false,
    this.time = '',
  });
}
