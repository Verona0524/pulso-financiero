// Plantillas de ahorro: el usuario elige una meta, un plazo y cada cuánto
// aporta; la app arma el calendario de cuotas y lo va "llenando" a medida que
// marca los aportes como hechos.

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
    ? '2 años'
    : months == 12
    ? '1 año'
    : months == 1
    ? '1 mes'
    : '$months meses';

/// Cada cuánto se hace un aporte.
enum Frequency {
  daily('Diario', 'cada día', 'diarias'),
  every2('Cada 2 días', 'cada 2 días', 'cada 2 días'),
  every3('Cada 3 días', 'cada 3 días', 'cada 3 días'),
  weekly('Semanal', 'cada semana', 'semanales'),
  biweekly('Quincenal', 'cada 15 días', 'quincenales'),
  monthly('Mensual', 'cada mes', 'mensuales');

  final String label;
  final String every;

  /// Para "30 cuotas diarias", "4 cuotas semanales"...
  final String plural;
  const Frequency(this.label, this.every, this.plural);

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
  const Installment(this.index, this.date, this.amount);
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

/// Reparte [goal] en [n] cuotas redondeadas a múltiplos de 100 pesos. Las
/// primeras cuotas absorben la diferencia para que la suma sea exacta y
/// ninguna cuota difiera de otra en más de 100 pesos.
List<int> splitAmounts(int goal, int n) {
  if (n <= 0) return const [];
  final units = (goal / 100).round(); // en múltiplos de 100
  final base = units ~/ n;
  final extra = units - base * n;
  return [for (var i = 0; i < n; i++) (base + (i < extra ? 1 : 0)) * 100];
}

/// Recordatorio a las [hour]:[minute] del día de cada cuota.
class SavingsPlan {
  final int id;
  final int goal;
  final int months;
  final Frequency frequency;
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
    final amounts = splitAmounts(goal, dates.length);
    return [
      for (var i = 0; i < dates.length; i++)
        Installment(i, dates[i], amounts[i]),
    ];
  }();

  int get count => installments.length;

  /// Cuota típica (la más frecuente; las primeras pueden tener 100 más).
  int get amount => installments.isEmpty ? 0 : installments.last.amount;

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

  String get title => 'Meta de ${goalLabel(goal)}';

  Map<String, dynamic> toJson() => {
    'id': id,
    'goal': goal,
    'months': months,
    'frequency': frequency.name,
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
    start: DateTime.parse(j['start'] as String),
    createdAt: DateTime.tryParse('${j['createdAt']}'),
    remindersOn: j['remindersOn'] as bool? ?? true,
    hour: j['hour'] as int? ?? 8,
    minute: j['minute'] as int? ?? 0,
    paid: {for (final x in (j['paid'] as List? ?? const [])) x as int},
  );
}

/// "$1.000.000"
String cop(num v) {
  final s = v.round().abs().toString().replaceAllMapped(
    RegExp(r'(\d)(?=(\d{3})+$)'),
    (m) => '${m[1]}.',
  );
  return '${v < 0 ? '-' : ''}\$$s';
}

/// "1 millón", "20 millones"
String goalLabel(int goal) {
  if (goal % 1000000 == 0) {
    final m = goal ~/ 1000000;
    return m == 1 ? '1 millón' : '$m millones';
  }
  return cop(goal);
}
