import '../models.dart';

/// Lectura de respuestas SDMX (el formato estadístico que usan el BIS, el BCE
/// y otros bancos centrales).

/// Lee una respuesta SDMX en XML o en CSV.
List<Observation> parseSdmx(String body) {
  final t = body.trimLeft();
  return t.startsWith('<') ? parseSdmxXml(t) : parseSdmxCsv(t);
}

/// Lee el XML SDMX "structure specific" (elementos `Obs` con TIME_PERIOD y OBS_VALUE).
List<Observation> parseSdmxXml(String body) {
  final out = <Observation>[];
  final attr = RegExp(r'(\w+)="([^"]*)"');
  for (final m in RegExp(r'<(?:\w+:)?Obs\s([^>]*)>').allMatches(body)) {
    final a = {for (final x in attr.allMatches(m[1]!)) x[1]!: x[2]!};
    final d = parsePeriod(a['TIME_PERIOD'] ?? '');
    final v = double.tryParse(a['OBS_VALUE'] ?? '');
    if (d != null && v != null && v.isFinite) out.add(Observation(d, v));
  }
  out.sort((a, b) => a.date.compareTo(b.date));
  return out;
}

/// Lee un CSV SDMX y devuelve las observaciones ordenadas por fecha.
/// Busca las columnas TIME_PERIOD y OBS_VALUE por nombre.
List<Observation> parseSdmxCsv(String body) {
  final lines = body
      .split(RegExp(r'\r?\n'))
      .where((l) => l.trim().isNotEmpty)
      .toList();
  if (lines.isEmpty) return const [];
  final header = splitCsvLine(lines.first);
  final ti = header.indexOf('TIME_PERIOD');
  final vi = header.indexOf('OBS_VALUE');
  if (ti < 0 || vi < 0) {
    throw FormatException('Formato CSV inesperado: ${lines.first}');
  }
  final out = <Observation>[];
  for (final line in lines.skip(1)) {
    final cols = splitCsvLine(line);
    if (cols.length <= ti || cols.length <= vi) continue;
    final v = double.tryParse(cols[vi]);
    final d = parsePeriod(cols[ti]);
    if (v != null && d != null && v.isFinite) out.add(Observation(d, v));
  }
  out.sort((a, b) => a.date.compareTo(b.date));
  return out;
}

/// Convierte "2026-11", "2026-11-28" o "2026" en fecha.
DateTime? parsePeriod(String p) {
  final parts = p.trim().split('-');
  try {
    final y = int.parse(parts[0]);
    final m = parts.length > 1 ? int.parse(parts[1]) : 1;
    final d = parts.length > 2 ? int.parse(parts[2]) : 1;
    return DateTime(y, m, d);
  } catch (_) {
    return null;
  }
}

List<String> splitCsvLine(String line) {
  final out = <String>[];
  final buf = StringBuffer();
  var quoted = false;
  for (var i = 0; i < line.length; i++) {
    final ch = line[i];
    if (ch == '"') {
      if (quoted && i + 1 < line.length && line[i + 1] == '"') {
        buf.write('"');
        i++;
      } else {
        quoted = !quoted;
      }
    } else if (ch == ',' && !quoted) {
      out.add(buf.toString());
      buf.clear();
    } else {
      buf.write(ch);
    }
  }
  out.add(buf.toString());
  return out;
}

/// Inflación mensual (%) a partir del índice de precios.
List<Observation> monthOverMonth(List<Observation> index) {
  final out = <Observation>[];
  for (var i = 1; i < index.length; i++) {
    final prev = index[i - 1].value;
    if (prev == 0) continue;
    final v = (index[i].value / prev - 1) * 100;
    if (v.isFinite) out.add(Observation(index[i].date, v));
  }
  return out;
}
