import '../i18n.dart';

/// Formato de números y fechas en español (Colombia).
String fmtNum(double v, {int dec = 2}) {
  final neg = v < 0;
  final s = v.abs().toStringAsFixed(dec);
  final parts = s.split('.');
  // Español: 1.234,56 · inglés: 1,234.56
  final (th, dp) = isEn ? (',', '.') : ('.', ',');
  final intPart = parts[0].replaceAllMapped(
    RegExp(r'(\d)(?=(\d{3})+$)'),
    (m) => '${m[1]}$th',
  );
  return '${neg ? '-' : ''}$intPart${parts.length > 1 ? '$dp${parts[1]}' : ''}';
}

/// Decimales razonables según el tamaño del precio.
String fmtPrice(double v) => fmtNum(v, dec: v >= 1000 ? 2 : (v >= 10 ? 2 : 4));

/// Precio con la moneda en la que cotiza: "US$11,42", "€98,10",
/// "COP 2.150,00". Yahoo da Londres en peniques ("GBp") y se deja así.
String stockMoney(double v, [String? currency]) {
  final sym = switch (currency ?? 'USD') {
    'USD' => r'US$',
    'EUR' => '€',
    'GBP' => '£',
    final c => '$c ',
  };
  return '$sym${fmtNum(v)}';
}

/// Cifras grandes: "US$132.175 millones", "COP 86,76 billones" (en español un
/// billón es un millón de millones; en inglés, "trillion").
String bigMoney(double v, [String? currency]) {
  final a = v.abs();
  final (n, dec, unit) = switch (a) {
    >= 1e12 => (a / 1e12, 2, tr(' billones', 'T')),
    >= 1e9 when isEn => (a / 1e9, 2, 'B'),
    >= 1e6 => (a / 1e6, 0, tr(' millones', 'M')),
    _ => (a, 0, ''),
  };
  final sym = stockMoney(0, currency).replaceFirst(RegExp(r'0[.,]00$'), '');
  return '${v < 0 ? '−' : ''}$sym${fmtNum(n, dec: dec)}$unit';
}

const _wd = ['lun', 'mar', 'mié', 'jue', 'vie', 'sáb', 'dom'];
const _wdLong = [
  'lunes',
  'martes',
  'miércoles',
  'jueves',
  'viernes',
  'sábado',
  'domingo',
];
const _mo = [
  'ene',
  'feb',
  'mar',
  'abr',
  'may',
  'jun',
  'jul',
  'ago',
  'sep',
  'oct',
  'nov',
  'dic',
];
const _moLong = [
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

const _wdEn = ['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun'];
const _wdLongEn = [
  'Monday',
  'Tuesday',
  'Wednesday',
  'Thursday',
  'Friday',
  'Saturday',
  'Sunday',
];
const _moEn = [
  'Jan',
  'Feb',
  'Mar',
  'Apr',
  'May',
  'Jun',
  'Jul',
  'Aug',
  'Sep',
  'Oct',
  'Nov',
  'Dec',
];
const _moLongEn = [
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

String weekdayShort(DateTime d) => (isEn ? _wdEn : _wd)[d.weekday - 1];
String weekdayLong(DateTime d) => (isEn ? _wdLongEn : _wdLong)[d.weekday - 1];
String monthShort(DateTime d) => (isEn ? _moEn : _mo)[d.month - 1];
String monthLong(DateTime d) => (isEn ? _moLongEn : _moLong)[d.month - 1];
String longDate(DateTime d) => isEn
    ? '${_wdLongEn[d.weekday - 1]}, ${_moLongEn[d.month - 1]} ${d.day}'
    : '${_wdLong[d.weekday - 1]} ${d.day} de ${_moLong[d.month - 1]}';
String monthYear(DateTime d) => '${monthLong(d)} ${d.year}';
String cap(String s) => s.isEmpty ? s : s[0].toUpperCase() + s.substring(1);

/// "Hoy", "Mañana", "En 5 días", "En 3 semanas"...
String relativeDays(DateTime d, [DateTime? now]) {
  final n = now ?? DateTime.now();
  final days = DateTime(
    d.year,
    d.month,
    d.day,
  ).difference(DateTime(n.year, n.month, n.day)).inDays;
  if (days == 0) return tr('Hoy', 'Today');
  if (days == 1) return tr('Mañana', 'Tomorrow');
  if (days < 14) return tr('En $days días', 'In $days days');
  if (days < 60) {
    return tr(
      'En ${(days / 7).round()} semanas',
      'In ${(days / 7).round()} weeks',
    );
  }
  return tr(
    'En ${(days / 30).round()} meses',
    'In ${(days / 30).round()} months',
  );
}

String hhmmss(DateTime d) =>
    '${d.hour.toString().padLeft(2, '0')}:${d.minute.toString().padLeft(2, '0')}:${d.second.toString().padLeft(2, '0')}';

String greeting([DateTime? now]) {
  final h = (now ?? DateTime.now()).hour;
  if (h < 12) return tr('Buenos días', 'Good morning');
  if (h < 19) return tr('Buenas tardes', 'Good afternoon');
  return tr('Buenas noches', 'Good evening');
}
