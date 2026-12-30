import '../models.dart';

/// Utilidades para consultar las series por mes, por año y por rango.

DateTime monthKey(DateTime d) => DateTime(d.year, d.month);

/// Une dos series mensuales. Si un mes está en las dos, gana [extra].
List<Observation> mergeMonthly(
  List<Observation> base,
  List<Observation> extra,
) {
  final m = <DateTime, Observation>{
    for (final o in base)
      monthKey(o.date): Observation(monthKey(o.date), o.value),
  };
  for (final o in extra) {
    if (o.value.isFinite) {
      m[monthKey(o.date)] = Observation(monthKey(o.date), o.value);
    }
  }
  final out = m.values.toList()..sort((a, b) => a.date.compareTo(b.date));
  return out;
}

/// De una serie diaria de tasas saca solo los días en que la tasa cambió
/// (el primer dato se incluye como punto de partida).
List<Observation> rateChangesFrom(List<Observation> daily) {
  final out = <Observation>[];
  for (final o in daily) {
    if (!o.value.isFinite) continue;
    if (out.isEmpty || (o.value - out.last.value).abs() > 1e-9) out.add(o);
  }
  return out;
}

/// Suma a las tasas de [prev] los datos diarios nuevos de [daily].
///
/// La serie mensual guarda el valor al cierre de cada mes terminado.
({List<Observation> monthly, Observation? latest, List<Observation> changes})
mergeRates(CountrySnapshot? prev, List<Observation> daily, DateTime today) {
  final last = prev?.latestPolicyRate;
  final fresh = last == null
      ? daily
      : [
          for (final o in daily)
            if (o.date.isAfter(last.date)) o,
        ];
  final changes = [...?prev?.rateChanges];
  var value = last?.value;
  for (final o in fresh) {
    if (value == null || (o.value - value).abs() > 1e-9) changes.add(o);
    value = o.value;
  }
  final closed = <DateTime, Observation>{
    for (final o in fresh)
      if (monthKey(o.date).isBefore(monthKey(today)))
        monthKey(o.date): Observation(monthKey(o.date), o.value),
  };
  // Un mes que cerró entre las dos consultas queda con la última tasa vista.
  if (last != null && monthKey(last.date).isBefore(monthKey(today))) {
    closed.putIfAbsent(
      monthKey(last.date),
      () => Observation(monthKey(last.date), last.value),
    );
  }
  return (
    monthly: mergeMonthly(prev?.policyRate ?? const [], [...closed.values]),
    latest: fresh.isEmpty ? last : fresh.last,
    changes: changes,
  );
}

/// Últimos [months] meses de una serie (0 = todo).
List<Observation> lastMonths(List<Observation> data, int months) {
  if (months <= 0 || data.isEmpty) return data;
  final end = data.last.date;
  final from = DateTime(end.year, end.month - months + 1);
  return data.where((o) => !o.date.isBefore(from)).toList();
}

Observation? valueAt(List<Observation> data, int year, int month) {
  for (final o in data) {
    if (o.date.year == year && o.date.month == month) return o;
  }
  return null;
}

/// Inflación acumulada en el año hasta [uptoMonth] (incluido), componiendo las
/// variaciones mensuales. Devuelve null si falta algún mes, salvo que [covered]
/// diga que la variación del mes siguiente ya lo incluye.
double? yearToDate(
  List<Observation> mom,
  int year,
  int uptoMonth, {
  bool Function(int month)? covered,
}) {
  var f = 1.0;
  for (var m = 1; m <= uptoMonth; m++) {
    final o = valueAt(mom, year, m);
    if (o == null) {
      if (m < uptoMonth && (covered?.call(m) ?? false)) continue;
      return null;
    }
    f *= 1 + o.value / 100;
  }
  return (f - 1) * 100;
}

/// Último mes con dato mensual en ese año (0 si no hay).
int lastMonthWithData(List<Observation> data, int year) {
  var last = 0;
  for (final o in data) {
    if (o.date.year == year && o.date.month > last) last = o.date.month;
  }
  return last;
}

/// Años que tienen algún dato, del más reciente al más antiguo.
List<int> yearsIn(List<List<Observation>> series) {
  final s = <int>{
    for (final l in series)
      for (final o in l) o.date.year,
  };
  return s.toList()..sort((a, b) => b.compareTo(a));
}

/// Un cambio de tasa con el valor anterior.
class RateMove {
  final DateTime date;
  final double from;
  final double to;
  const RateMove(this.date, this.from, this.to);
  double get delta => to - from;
}

/// Cambios de tasa dentro de un año (y mes, si se da).
List<RateMove> movesIn(List<Observation> changes, int year, [int? month]) {
  final out = <RateMove>[];
  for (var i = 1; i < changes.length; i++) {
    final d = changes[i].date;
    if (d.year != year) continue;
    if (month != null && d.month != month) continue;
    out.add(RateMove(d, changes[i - 1].value, changes[i].value));
  }
  return out;
}

/// Tasa vigente al cierre del mes indicado.
double? rateAtMonthEnd(
  List<Observation> monthly,
  List<Observation> changes,
  int year,
  int month,
) {
  final end = DateTime(year, month + 1);
  if (changes.isNotEmpty && changes.first.date.isBefore(end)) {
    double? v;
    for (final c in changes) {
      if (c.date.isBefore(end)) v = c.value;
    }
    return v;
  }
  return valueAt(monthly, year, month)?.value;
}

/// Tasa vigente al cierre del año anterior (para comparar el año).
double? rateAtYearStart(
  List<Observation> monthly,
  List<Observation> changes,
  int year,
) => rateAtMonthEnd(monthly, changes, year - 1, 12);
