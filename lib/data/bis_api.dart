import 'dart:async';

import 'package:http/http.dart' as http;

import '../models.dart';

/// Cliente del API SDMX público del Banco de Pagos Internacionales (BIS).
/// No necesita clave. Documentación: https://stats.bis.org/api-doc/v1/
///
/// Series usadas:
///  - WS_CBPOL: tasas de política monetaria de bancos centrales.
///  - WS_LONG_CPI: índice de precios al consumidor (628 = índice,
///    771 = variación anual %).
class BisApi {
  static const _base = 'https://stats.bis.org/api/v1/data';
  final http.Client _client;

  /// Esperas entre reintentos cuando el BIS está saturado o caído.
  final List<Duration> retryWaits;

  /// Consultas a la vez como máximo, para no saturar al BIS.
  static const maxParallel = 4;
  int _active = 0;
  final _queue = <Completer<void>>[];

  /// Series seguidas que fallaron con todos sus reintentos. Con dos se da por
  /// caído el BIS y no se insiste con las demás hasta la próxima actualización.
  int _failures = 0;

  BisApi([
    http.Client? client,
    this.retryWaits = const [Duration(seconds: 1), Duration(seconds: 3)],
  ]) : _client = client ?? http.Client();

  /// Se llama al empezar cada actualización.
  void reset() => _failures = 0;

  Future<List<Observation>> fetch(
    String flow,
    String key, {
    int lastN = 36,
  }) async {
    final uri = Uri.parse(
      '$_base/$flow/$key/all?lastNObservations=$lastN&detail=dataonly&format=csv',
    );
    final res = await _get(uri, '$flow/$key');
    if (res.statusCode == 404) return const []; // Serie sin datos
    if (res.statusCode != 200) {
      throw BisException('BIS respondió ${res.statusCode} para $flow/$key');
    }
    return parseSdmx(res.body);
  }

  /// Pide [uri] por turnos y reintenta los fallos pasajeros (sin respuesta,
  /// 429 o 5xx).
  Future<http.Response> _get(Uri uri, String serie) async {
    if (_active >= maxParallel) {
      final turn = Completer<void>();
      _queue.add(turn);
      await turn.future; // Quien termina cede su turno
    } else {
      _active++;
    }
    try {
      for (var i = 0; ; i++) {
        if (_failures >= 2) throw BisException('BIS no disponible: $serie');
        final last = i >= retryWaits.length;
        try {
          final res = await _client
              .get(
                uri,
                headers: {
                  'Accept':
                      'application/vnd.sdmx.data+csv;version=1.0.0, text/csv',
                },
              )
              .timeout(const Duration(seconds: 25));
          final passing = res.statusCode == 429 || res.statusCode >= 500;
          if (!passing) {
            _failures = 0;
            return res;
          }
          if (last) {
            _failures++;
            return res;
          }
        } catch (_) {
          if (last) {
            _failures++;
            rethrow;
          }
        }
        await Future<void>.delayed(retryWaits[i]);
      }
    } finally {
      if (_queue.isEmpty) {
        _active--;
      } else {
        _queue.removeAt(0).complete();
      }
    }
  }

  Future<List<Observation>> policyRateMonthly(String cc) =>
      fetch('WS_CBPOL', 'M.$cc', lastN: 132);

  /// Serie diaria (unos 6 años) para saber en qué fecha cambió la tasa.
  Future<List<Observation>> policyRateDaily(String cc) =>
      fetch('WS_CBPOL', 'D.$cc', lastN: 2200);

  Future<Observation?> policyRateLatest(String cc) async {
    final l = await fetch('WS_CBPOL', 'D.$cc', lastN: 1);
    return l.isEmpty ? null : l.last;
  }

  Future<List<Observation>> inflationYoY(String cc) =>
      fetch('WS_LONG_CPI', 'M.$cc.771', lastN: 132);

  Future<List<Observation>> cpiIndex(String cc) =>
      fetch('WS_LONG_CPI', 'M.$cc.628', lastN: 133);
}

class BisException implements Exception {
  final String message;
  BisException(this.message);
  @override
  String toString() => message;
}

/// Lee la respuesta del BIS: XML SDMX (formato por defecto del API) o CSV.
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
  final header = _splitCsvLine(lines.first);
  final ti = header.indexOf('TIME_PERIOD');
  final vi = header.indexOf('OBS_VALUE');
  if (ti < 0 || vi < 0) {
    throw BisException('Formato CSV inesperado: ${lines.first}');
  }
  final out = <Observation>[];
  for (final line in lines.skip(1)) {
    final cols = _splitCsvLine(line);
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

List<String> _splitCsvLine(String line) {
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
