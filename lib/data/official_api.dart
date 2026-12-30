import 'dart:convert';

import 'package:http/http.dart' as http;

import '../models.dart';
import 'rates_api.dart' show parseBanxico;
import 'sdmx.dart';
import 'source_http.dart';

/// Inflación leída directamente de la entidad oficial (sin clave).
class OfficialSeries {
  final List<Observation> yoy;
  final List<Observation> mom;
  final String agency;

  /// true si la fuente redondea más que el BIS: solo aporta los meses nuevos.
  final bool onlyNew;
  const OfficialSeries({
    required this.yoy,
    required this.mom,
    required this.agency,
    this.onlyNew = false,
  });
}

/// APIs públicas de las entidades que publican la inflación:
///  - EE. UU.: BLS (api.bls.gov), índice CPI-U sin ajuste estacional.
///  - Brasil: Banco Central do Brasil, SGS 433 (IPCA mensual) y 13522
///    (IPCA acumulado 12 meses).
///  - Perú: BCRP, serie PN01271PM (IPC Lima, variación mensual).
///  - México: Banxico, SP30578 (anual) y SP1 (índice), con datos del INEGI.
///  - Zona euro: BCE, conjunto HICP, con datos de Eurostat.
/// Estas fuentes traen el dato el mismo día en que se publica.
class OfficialApi {
  final http.Client _client;
  final Duration retryWait;
  OfficialApi([
    http.Client? client,
    this.retryWait = const Duration(seconds: 1),
  ]) : _client = client ?? http.Client();

  /// Devuelve null si el país no tiene fuente directa. Lanza
  /// [SourceException] si la fuente falla o contesta sin datos.
  Future<OfficialSeries?> fetch(String cc, {DateTime? now}) async {
    try {
      final s = await switch (cc) {
        'US' => bls(),
        'BR' => bcb(),
        'PE' => bcrp(now ?? DateTime.now()),
        'MX' => banxico(),
        'XM' => ecb(),
        _ => Future<OfficialSeries?>.value(null),
      };
      if (s != null && s.yoy.isEmpty && s.mom.isEmpty) {
        throw SourceException('La fuente oficial de $cc no trajo datos');
      }
      return s;
    } on SourceException {
      rethrow;
    } catch (e) {
      throw SourceException('Respuesta inesperada de la fuente de $cc: $e');
    }
  }

  Future<String> _get(String url) =>
      sourceText(_client, Uri.parse(url), retryWait: retryWait);

  Future<OfficialSeries> banxico() async {
    String url(String s) =>
        'https://www.banxico.org.mx/SieInternet/consultaSerieGrafica.do'
        '?s=$s,CP151,1&versionSerie=LA-MAS-RECIENTE&l=es';
    // Future.wait conserva el error original de la fuente.
    final [yoy, index] = await Future.wait([
      _get(url('SP30578')),
      _get(url('SP1')),
    ]);
    return OfficialSeries(
      yoy: _last(parseBanxico(yoy), 36),
      mom: monthOverMonth(_last(parseBanxico(index), 37)),
      agency: 'INEGI',
      onlyNew: true,
    );
  }

  Future<OfficialSeries> ecb() async {
    String url(String s) =>
        'https://data-api.ecb.europa.eu/service/data/HICP/M.U2.N.000000.4D0.$s'
        '?lastNObservations=37&format=csvdata&detail=dataonly';
    final [yoy, index] = await Future.wait([
      _get(url('ANR')),
      _get(url('INX')),
    ]);
    return OfficialSeries(
      yoy: parseSdmxCsv(yoy),
      mom: monthOverMonth(parseSdmxCsv(index)),
      agency: 'Eurostat',
      onlyNew: true,
    );
  }

  static List<Observation> _last(List<Observation> l, int n) =>
      l.length > n ? l.sublist(l.length - n) : l;

  Future<OfficialSeries> bls() async {
    final body = await _get(
      'https://api.bls.gov/publicAPI/v1/timeseries/data/CUUR0000SA0',
    );
    return parseBls(body);
  }

  /// El BCB no entrega más de 20 valores en esta consulta.
  Future<OfficialSeries> bcb() async {
    final mom = await _get(
      'https://api.bcb.gov.br/dados/serie/bcdata.sgs.433/dados/ultimos/20?formato=json',
    );
    final yoy = await _get(
      'https://api.bcb.gov.br/dados/serie/bcdata.sgs.13522/dados/ultimos/20?formato=json',
    );
    return OfficialSeries(
      mom: parseBcb(mom),
      yoy: parseBcb(yoy),
      agency: 'IBGE',
    );
  }

  Future<OfficialSeries> bcrp(DateTime now) async {
    final from = DateTime(now.year - 3, now.month);
    final body = await _get(
      'https://estadisticas.bcrp.gob.pe/estadisticas/series/api/PN01271PM/json/'
      '${from.year}-${from.month}/${now.year}-${now.month}',
    );
    final mom = parseBcrp(body);
    return OfficialSeries(mom: mom, yoy: compound12(mom), agency: 'INEI');
  }
}

/// BLS: {"Results":{"series":[{"data":[{"year":"2026","period":"M11","value":"336.040"}]}]}}
OfficialSeries parseBls(String body) {
  final j = jsonDecode(body) as Map<String, dynamic>;
  final series = (j['Results']?['series'] as List?) ?? const [];
  final index = <DateTime, double>{};
  for (final s in series) {
    for (final o in (s['data'] as List? ?? const [])) {
      final period = o['period'] as String? ?? '';
      if (!period.startsWith('M') || period == 'M13') continue;
      final y = int.tryParse('${o['year']}');
      final m = int.tryParse(period.substring(1));
      final v = double.tryParse('${o['value']}');
      if (y == null || m == null || v == null || !v.isFinite) continue;
      index[DateTime(y, m)] = v;
    }
  }
  final months = index.keys.toList()..sort();
  final mom = <Observation>[];
  final yoy = <Observation>[];
  for (final d in months) {
    final prev = index[DateTime(d.year, d.month - 1)];
    final lastYear = index[DateTime(d.year - 1, d.month)];
    if (prev != null && prev != 0) {
      mom.add(Observation(d, _r2((index[d]! / prev - 1) * 100)));
    }
    if (lastYear != null && lastYear != 0) {
      yoy.add(Observation(d, _r2((index[d]! / lastYear - 1) * 100)));
    }
  }
  return OfficialSeries(yoy: yoy, mom: mom, agency: 'BLS');
}

/// BCB SGS: [{"data":"01/08/2026","valor":"-0.32"}]
List<Observation> parseBcb(String body) {
  final out = <Observation>[];
  for (final o in jsonDecode(body) as List) {
    final parts = '${o['data']}'.split('/');
    if (parts.length != 3) continue;
    final y = int.tryParse(parts[2]);
    final m = int.tryParse(parts[1]);
    final v = double.tryParse('${o['valor']}'.replaceAll(',', '.'));
    if (y == null || m == null || v == null || !v.isFinite) continue;
    out.add(Observation(DateTime(y, m), v));
  }
  out.sort((a, b) => a.date.compareTo(b.date));
  return out;
}

const _bcrpMonths = {
  'Ene': 1,
  'Feb': 2,
  'Mar': 3,
  'Abr': 4,
  'May': 5,
  'Jun': 6,
  'Jul': 7,
  'Ago': 8,
  'Sep': 9,
  'Set': 9,
  'Oct': 10,
  'Nov': 11,
  'Dic': 12,
};

/// BCRP: {"periods":[{"name":"Nov.2026","values":["1.08"]}]}
List<Observation> parseBcrp(String body) {
  final j = jsonDecode(body) as Map<String, dynamic>;
  final out = <Observation>[];
  for (final p in (j['periods'] as List? ?? const [])) {
    final name = '${p['name']}'.split('.');
    if (name.length != 2) continue;
    final m = _bcrpMonths[name[0]];
    final y = int.tryParse(name[1]);
    final values = p['values'] as List? ?? const [];
    final v = values.isEmpty ? null : double.tryParse('${values.first}');
    if (m == null || y == null || v == null || !v.isFinite) continue;
    out.add(Observation(DateTime(y, m), _r2(v)));
  }
  out.sort((a, b) => a.date.compareTo(b.date));
  return out;
}

/// Variación de 12 meses a partir de las variaciones mensuales.
List<Observation> compound12(List<Observation> mom) {
  final byMonth = {for (final o in mom) DateTime(o.date.year, o.date.month): o};
  final out = <Observation>[];
  for (final o in mom) {
    var f = 1.0;
    var ok = true;
    for (var k = 0; k < 12; k++) {
      final x = byMonth[DateTime(o.date.year, o.date.month - k)];
      if (x == null) {
        ok = false;
        break;
      }
      f *= 1 + x.value / 100;
    }
    if (ok) out.add(Observation(o.date, _r2((f - 1) * 100)));
  }
  return out;
}

double _r2(double v) => (v * 100).roundToDouble() / 100;
