/// Formato de números y fechas en español (Colombia).
String fmtNum(double v, {int dec = 2}) {
  final neg = v < 0;
  final s = v.abs().toStringAsFixed(dec);
  final parts = s.split('.');
  final intPart = parts[0].replaceAllMapped(
    RegExp(r'(\d)(?=(\d{3})+$)'),
    (m) => '${m[1]}.',
  );
  return '${neg ? '-' : ''}$intPart${parts.length > 1 ? ',${parts[1]}' : ''}';
}

/// Decimales razonables según el tamaño del precio.
String fmtPrice(double v) => fmtNum(v, dec: v >= 1000 ? 2 : (v >= 10 ? 2 : 4));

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

String weekdayShort(DateTime d) => _wd[d.weekday - 1];
String monthShort(DateTime d) => _mo[d.month - 1];
String longDate(DateTime d) =>
    '${_wdLong[d.weekday - 1]} ${d.day} de ${_moLong[d.month - 1]}';
String monthYear(DateTime d) => '${_moLong[d.month - 1]} ${d.year}';
String cap(String s) => s.isEmpty ? s : s[0].toUpperCase() + s.substring(1);

/// "Hoy", "Mañana", "En 5 días", "En 3 semanas"...
String relativeDays(DateTime d, [DateTime? now]) {
  final n = now ?? DateTime.now();
  final days = DateTime(
    d.year,
    d.month,
    d.day,
  ).difference(DateTime(n.year, n.month, n.day)).inDays;
  if (days == 0) return 'Hoy';
  if (days == 1) return 'Mañana';
  if (days < 14) return 'En $days días';
  if (days < 60) return 'En ${(days / 7).round()} semanas';
  return 'En ${(days / 30).round()} meses';
}

String hhmmss(DateTime d) =>
    '${d.hour.toString().padLeft(2, '0')}:${d.minute.toString().padLeft(2, '0')}:${d.second.toString().padLeft(2, '0')}';

String greeting([DateTime? now]) {
  final h = (now ?? DateTime.now()).hour;
  if (h < 12) return 'Buenos días';
  if (h < 19) return 'Buenas tardes';
  return 'Buenas noches';
}
