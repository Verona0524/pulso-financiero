// Plantillas de ahorro: el usuario elige una meta, un plazo y cada cuánto
// aporta; la app arma el calendario de cuotas y lo va "llenando" a medida que
// marca los aportes como hechos.

import '../i18n.dart';

/// Monedas en las que se puede llevar una plantilla.
enum Currency {
  cop(
    'COP',
    r'$',
    'Peso colombiano',
    'Colombian peso',
    100,
    1000,
    10000,
    [1000000, 2000000, 3000000, 4000000, 5000000, 10000000, 20000000],
    [1000000, 2000000, 3500000, 5000000, 7000000, 10000000],
  ),
  usd(
    'USD',
    r'US$',
    'Dólar',
    'US dollar',
    1,
    1,
    10,
    [500, 1000, 2000, 3000, 5000, 10000, 20000],
    [500, 1000, 2500, 5000, 10000, 20000],
  ),
  eur(
    'EUR',
    '€',
    'Euro',
    'Euro',
    1,
    1,
    10,
    [500, 1000, 2000, 3000, 5000, 10000, 20000],
    [500, 1000, 2500, 5000, 10000, 20000],
  ),
  gbp(
    'GBP',
    '£',
    'Libra esterlina',
    'British pound',
    1,
    1,
    10,
    [500, 1000, 2000, 3000, 5000, 10000, 20000],
    [500, 1000, 2500, 5000, 10000, 20000],
  ),
  mxn(
    'MXN',
    r'MX$',
    'Peso mexicano',
    'Mexican peso',
    1,
    10,
    100,
    [5000, 10000, 20000, 30000, 50000, 100000, 200000],
    [5000, 10000, 25000, 50000, 100000, 200000],
  ),
  clp(
    'CLP',
    r'CLP$',
    'Peso chileno',
    'Chilean peso',
    100,
    1000,
    10000,
    [500000, 1000000, 2000000, 3000000, 5000000, 10000000, 20000000],
    [500000, 1000000, 2500000, 5000000, 10000000, 20000000],
  );

  final String code, symbol, _es, _en;

  /// Las cuotas se redondean a múltiplos de [unit] (100 pesos, 1 dólar).
  final int unit;
  final int minInstallment, minGoal;

  /// Metas de las plantillas listas y sugerencias rápidas.
  final List<int> goals, quick;
  const Currency(
    this.code,
    this.symbol,
    this._es,
    this._en,
    this.unit,
    this.minInstallment,
    this.minGoal,
    this.goals,
    this.quick,
  );

  String get name => tr(_es, _en);
  int get maxGoal => 2000000000;
}

/// Metas que ofrece la pestaña, en pesos colombianos.
const savingsGoals = [
  1000000,
  2000000,
  3000000,
  4000000,
  5000000,
  10000000,
  20000000,
];

/// Plazos disponibles, en meses: de 1 a 12 meses y luego 2 años (máximo).
const savingsTerms = [1, 2, 3, 4, 5, 6, 7, 8, 9, 10, 11, 12, 24];

String termLabel(int months) => months == 24
    ? tr('2 años', '2 years')
    : months == 12
    ? tr('1 año', '1 year')
    : months == 1
    ? tr('1 mes', '1 month')
    : tr('$months meses', '$months months');

/// Cada cuánto se hace un aporte.
enum Frequency {
  daily('Diario', 'cada día', 'diarias', 'Daily', 'every day', 'daily'),
  every2(
    'Cada 2 días',
    'cada 2 días',
    'cada 2 días',
    'Every 2 days',
    'every 2 days',
    'every 2 days',
  ),
  every3(
    'Cada 3 días',
    'cada 3 días',
    'cada 3 días',
    'Every 3 days',
    'every 3 days',
    'every 3 days',
  ),
  weekly('Semanal', 'cada semana', 'semanales', 'Weekly', 'every week', 'weekly'),
  biweekly(
    'Quincenal',
    'cada 15 días',
    'quincenales',
    'Biweekly',
    'every 15 days',
    'biweekly',
  ),
  monthly('Mensual', 'cada mes', 'mensuales', 'Monthly', 'every month', 'monthly');

  final String _label, _every, _plural, _labelEn, _everyEn, _pluralEn;
  String get label => tr(_label, _labelEn);
  String get every => tr(_every, _everyEn);

  /// Para "30 cuotas diarias", "4 cuotas semanales"...
  String get plural => tr(_plural, _pluralEn);
  const Frequency(
    this._label,
    this._every,
    this._plural,
    this._labelEn,
    this._everyEn,
    this._pluralEn,
  );

  /// Días entre aportes, salvo el mensual, que va por meses del calendario.
  int? get stepDays => switch (this) {
    daily => 1,
    every2 => 2,
    every3 => 3,
    weekly => 7,
    biweekly => 15,
    monthly => null,
  };
}

/// Una cuota del calendario.
class Installment {
  final int index;
  final DateTime date;
  final int amount;
  final Currency currency;
  const Installment(
    this.index,
    this.date,
    this.amount, [
    this.currency = Currency.cop,
  ]);
}

DateTime _day(DateTime d) => DateTime(d.year, d.month, d.day);

/// Suma meses respetando el fin de mes (31 de enero + 1 mes = 28/29 de feb).
DateTime addMonths(DateTime d, int months) {
  final y = d.year + (d.month - 1 + months) ~/ 12;
  final m = (d.month - 1 + months) % 12 + 1;
  final last = DateTime(y, m + 1, 0).day;
  return DateTime(y, m, d.day > last ? last : d.day);
}

/// Fechas de los aportes desde [start] (incluida) hasta antes de cumplir el
/// plazo de [months] meses.
List<DateTime> scheduleDates(DateTime start, int months, Frequency f) {
  final s = _day(start);
  final end = addMonths(s, months);
  final out = <DateTime>[];
  final step = f.stepDays;
  for (var i = 0; ; i++) {
    final d = step == null
        ? addMonths(s, i)
        : DateTime(s.year, s.month, s.day + step * i);
    if (!d.isBefore(end)) break;
    out.add(d);
  }
  return out;
}

/// Cómo se reparten las cuotas.
enum SplitMode {
  /// Todas iguales (las primeras pueden llevar 100 pesos más).
  equal(
    'Cuotas iguales',
    'Siempre la misma cuota',
    'Equal installments',
    'Always the same amount',
  ),

  /// Patrón alta, baja, intermedia que se repite.
  balanced(
    'Modo balanceado',
    'Una alta, una baja y una intermedia',
    'Balanced mode',
    'One high, one low and one in between',
  );

  final String _label, _hint, _labelEn, _hintEn;
  String get label => tr(_label, _labelEn);
  String get hint => tr(_hint, _hintEn);
  const SplitMode(this._label, this._hint, this._labelEn, this._hintEn);
}

/// Pesos del modo balanceado: alta, baja, intermedia.
const balancedWeights = [1.3, 0.7, 1.0];

/// Mínimo de una cuota para que la plantilla tenga sentido.
const minInstallment = 1000;

/// Meta mínima y máxima que se puede escribir.
const minGoal = 10000;
const maxGoal = 2000000000;

/// Reparte [goal] en [n] cuotas en múltiplos de 100 pesos que suman la meta
/// exacta (si la meta no es múltiplo de 100, la diferencia va en la primera).
/// En [SplitMode.equal] ninguna cuota difiere de otra en más de 100 pesos; en
/// [SplitMode.balanced] siguen el patrón alta, baja, intermedia.
List<int> splitAmounts(
  int goal,
  int n, [
  SplitMode mode = SplitMode.equal,
  int unit = 100,
]) {
  if (n <= 0) return const [];
  final units = goal ~/ unit;
  final rest = goal - units * unit;
  final weights = [
    for (var i = 0; i < n; i++)
      mode == SplitMode.equal ? 1.0 : balancedWeights[i % 3],
  ];
  final total = weights.fold(0.0, (a, b) => a + b);
  final exact = [for (final w in weights) units * w / total];
  final out = [for (final e in exact) e.floor()];
  var left = units - out.fold(0, (a, b) => a + b);
  // Las unidades sobrantes van a las cuotas con mayor parte decimal (en
  // empate, a las primeras).
  final order = List.generate(n, (i) => i)
    ..sort((a, b) {
      final c = (exact[b] - out[b]).compareTo(exact[a] - out[a]);
      return c != 0 ? c : a.compareTo(b);
    });
  for (var k = 0; left > 0; k = (k + 1) % n, left--) {
    out[order[k]]++;
  }
  final amounts = [for (final u in out) u * unit];
  amounts[0] += rest;
  return amounts;
}

/// Recordatorio a las [hour]:[minute] del día de cada cuota.
class SavingsPlan {
  final int id;
  final int goal;
  final int months;
  final Frequency frequency;
  final SplitMode mode;
  final Currency currency;
  final DateTime start;
  final DateTime createdAt;
  bool remindersOn;
  int hour;
  int minute;

  /// Índices de las cuotas marcadas como hechas.
  final Set<int> paid;

  SavingsPlan({
    required this.id,
    required this.goal,
    required this.months,
    required this.frequency,
    this.mode = SplitMode.equal,
    this.currency = Currency.cop,
    required DateTime start,
    DateTime? createdAt,
    this.remindersOn = true,
    this.hour = 8,
    this.minute = 0,
    Set<int>? paid,
  }) : start = _day(start),
       createdAt = createdAt ?? DateTime.now(),
       paid = paid ?? {};

  late final List<Installment> installments = () {
    final dates = scheduleDates(start, months, frequency);
    final amounts = splitAmounts(goal, dates.length, mode, currency.unit);
    return [
      for (var i = 0; i < dates.length; i++)
        Installment(i, dates[i], amounts[i], currency),
    ];
  }();

  int get count => installments.length;

  /// Cuota típica (la más frecuente; las primeras pueden tener 100 más).
  int get amount => installments.isEmpty ? 0 : installments.last.amount;

  int get minAmount => installments.isEmpty
      ? 0
      : installments.map((i) => i.amount).reduce((a, b) => a < b ? a : b);
  int get maxAmount => installments.isEmpty
      ? 0
      : installments.map((i) => i.amount).reduce((a, b) => a > b ? a : b);

  DateTime get endDate => installments.isEmpty ? start : installments.last.date;

  int get saved => [
    for (final i in installments)
      if (paid.contains(i.index)) i.amount,
  ].fold(0, (a, b) => a + b);

  double get progress => goal == 0 ? 0 : saved / goal;
  bool get done => paid.length >= count && count > 0;

  /// Primera cuota sin marcar (la que toca o la que está atrasada).
  Installment? get next =>
      installments.where((i) => !paid.contains(i.index)).firstOrNull;

  /// Cuotas sin marcar cuya fecha ya pasó (sin contar hoy).
  List<Installment> overdue(DateTime now) => [
    for (final i in installments)
      if (!paid.contains(i.index) && i.date.isBefore(_day(now))) i,
  ];

  /// Cuánto debería llevar ahorrado a la fecha según el calendario.
  int expectedBy(DateTime now) => [
    for (final i in installments)
      if (!i.date.isAfter(_day(now))) i.amount,
  ].fold(0, (a, b) => a + b);

  String get title => tr('Meta de ', 'Goal of ') + goalLabel(goal, currency);

  Map<String, dynamic> toJson() => {
    'id': id,
    'goal': goal,
    'months': months,
    'frequency': frequency.name,
    'mode': mode.name,
    'currency': currency.name,
    'start': start.toIso8601String(),
    'createdAt': createdAt.toIso8601String(),
    'remindersOn': remindersOn,
    'hour': hour,
    'minute': minute,
    'paid': paid.toList()..sort(),
  };

  factory SavingsPlan.fromJson(Map<String, dynamic> j) => SavingsPlan(
    id: j['id'] as int,
    goal: j['goal'] as int,
    months: j['months'] as int,
    frequency: Frequency.values.byName(j['frequency'] as String),
    mode:
        SplitMode.values.where((m) => m.name == j['mode']).firstOrNull ??
        SplitMode.equal,
    currency:
        Currency.values.where((c) => c.name == j['currency']).firstOrNull ??
        Currency.cop,
    start: DateTime.parse(j['start'] as String),
    createdAt: DateTime.tryParse('${j['createdAt']}'),
    remindersOn: j['remindersOn'] as bool? ?? true,
    hour: j['hour'] as int? ?? 8,
    minute: j['minute'] as int? ?? 0,
    paid: {for (final x in (j['paid'] as List? ?? const [])) x as int},
  );
}

/// Cifra entera con separador de miles: "1.000.000" (o "1,000,000" en
/// inglés).
String groupDigits(num v) {
  final sep = isEn ? ',' : '.';
  return v.round().abs().toString().replaceAllMapped(
    RegExp(r'(\d)(?=(\d{3})+$)'),
    (m) => '${m[1]}$sep',
  );
}

/// "$1.000.000", "US$500", "€2.000".
String money(num v, [Currency c = Currency.cop]) =>
    '${v < 0 ? '-' : ''}${c.symbol}${groupDigits(v)}';

/// Compatibilidad: pesos colombianos.
String cop(num v) => money(v);

/// Cifra corta: de un millón en adelante con M ("$3M", "$3,5M");
/// lo demás completo ("$200.000").
String moneyShort(num v, [Currency c = Currency.cop]) {
  if (v.abs() < 1000000) return money(v, c);
  final m = v.abs() / 1000000;
  var txt = m.toStringAsFixed(m >= 100 || m == m.roundToDouble() ? 0 : 2);
  if (txt.contains('.')) txt = txt.replaceAll(RegExp(r'0+$'), '');
  if (!isEn) txt = txt.replaceAll('.', ',');
  return '${v < 0 ? '-' : ''}${c.symbol}${txt}M';
}

/// Cifra compacta para celdas pequeñas: "$3M", "$250 mil" ("$250K").
String moneyCompact(num v, [Currency c = Currency.cop]) {
  if (v.abs() >= 1000000) return moneyShort(v, c);
  if (v.abs() >= 10000) {
    final k = (v.abs() / 1000).round();
    return '${v < 0 ? '-' : ''}${c.symbol}$k${tr(' mil', 'K')}';
  }
  return money(v, c);
}

/// Nombre corto de una meta: "$3M", "US$5.000".
String goalLabel(int goal, [Currency c = Currency.cop]) => moneyShort(goal, c);

/// Lee una cifra escrita por el usuario: "3.500.000", "3500000", "\$6.000.000".
int? parseGoal(String text) {
  final digits = text.replaceAll(RegExp(r'[^0-9]'), '');
  if (digits.isEmpty || digits.length > 12) return null;
  return int.parse(digits);
}
