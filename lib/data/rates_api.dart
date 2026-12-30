import 'dart:convert';

import 'package:http/http.dart' as http;

import '../models.dart';
import 'sdmx.dart';
import 'source_http.dart';

/// Tasas de política monetaria leídas de cada banco central, sin clave.
///
/// Reemplaza a la API del BIS, que reúne estos mismos datos: los valores y las
/// fechas de cada cambio coinciden con los del BIS.
///
/// - Estados Unidos: Reserva Federal de Nueva York, punto medio del rango.
/// - Zona euro: BCE, facilidad de depósito.
/// - México: Banxico, tasa objetivo (serie SF61745).
/// - Brasil: BCB, meta Selic (serie 432).
/// - Perú: BCRP, tasa de referencia (serie PD12301MD).
/// - Chile: Banco Central de Chile, página de indicadores diarios.
/// - Colombia: Banco de la República, servicio SDMX.
class RatesApi {
  final http.Client _client;
  final Duration retryWait;
  RatesApi([http.Client? client, this.retryWait = const Duration(seconds: 1)])
    : _client = client ?? http.Client();

  /// Tasa diaria de [cc] desde [from] hasta [today]. Lanza [SourceException]
  /// si la fuente falla o no trae ningún dato.
  Future<List<Observation>> daily(
    String cc,
    DateTime from,
    DateTime today,
  ) async {
    try {
      final all = await switch (cc) {
        'US' => _us(from, today),
        'XM' => _ecb(from),
        'MX' => _banxico(),
        'BR' => _bcb(from, today),
        'PE' => _bcrp(from, today),
        'CL' => _chile(),
        'CO' => _banrep(from),
        _ => throw SourceException('Sin fuente de tasas para $cc'),
      };
      // Brasil publica la tasa con fechas futuras, hasta la próxima reunión.
      final out = [
        for (final o in all)
          if (o.value.isFinite &&
              !o.date.isBefore(from) &&
              !o.date.isAfter(today))
            o,
      ]..sort((a, b) => a.date.compareTo(b.date));
      if (out.isEmpty) throw SourceException('Sin datos recientes para $cc');
      return out;
    } on SourceException {
      rethrow;
    } catch (e) {
      throw SourceException('Respuesta inesperada de la fuente de $cc: $e');
    }
  }

  Future<String> _get(String url, {Map<String, String>? headers}) => sourceText(
    _client,
    Uri.parse(url),
    headers: headers,
    retryWait: retryWait,
  );

  static String _iso(DateTime d) => d.toIso8601String().substring(0, 10);

  Future<List<Observation>> _us(DateTime from, DateTime to) async => parseNyFed(
    await _get(
      'https://markets.newyorkfed.org/api/rates/unsecured/effr/search.json'
      '?startDate=${_iso(from)}&endDate=${_iso(to)}',
    ),
  );

  Future<List<Observation>> _ecb(DateTime from) async => parseSdmxCsv(
    await _get(
      'https://data-api.ecb.europa.eu/service/data/FM/D.U2.EUR.4F.KR.DFR.LEV'
      '?startPeriod=${_iso(from)}&format=csvdata&detail=dataonly',
    ),
  );

  Future<List<Observation>> _banxico() async => parseBanxico(
    await _get(
      'https://www.banxico.org.mx/SieInternet/consultaSerieGrafica.do'
      '?s=SF61745,CF101,2&versionSerie=LA-MAS-RECIENTE&l=es',
    ),
  );

  Future<List<Observation>> _bcb(DateTime from, DateTime to) async {
    String br(DateTime d) => _iso(d).split('-').reversed.join('/');
    return parseBcbDaily(
      await _get(
        'https://api.bcb.gov.br/dados/serie/bcdata.sgs.432/dados'
        '?formato=json&dataInicial=${br(from)}&dataFinal=${br(to)}',
      ),
    );
  }

  Future<List<Observation>> _bcrp(DateTime from, DateTime to) async {
    String pe(DateTime d) => '${d.year}-${d.month}-${d.day}';
    return parseBcrpDaily(
      await _get(
        'https://estadisticas.bcrp.gob.pe/estadisticas/series/api/PD12301MD'
        '/json/${pe(from)}/${pe(to)}',
      ),
    );
  }

  /// La página de indicadores enlaza la serie con una dirección que cambia,
  /// por eso son dos consultas.
  Future<List<Observation>> _chile() async {
    const base = 'https://si3.bcentral.cl/indicadoresSiete/secure/';
    final page = await _get('${base}indicadoresdiarios.aspx');
    final link = RegExp(r'href="(Serie\.aspx\?gcode=TPM&(?:amp;)?param=[^"]+)"')
        .firstMatch(page)?[1];
    if (link == null) throw const SourceException('Chile: sin enlace a la TPM');
    return parseChileDaily(await _get('$base${link.replaceAll('&amp;', '&')}'));
  }

  /// El servicio del Banco de la República tarda unos 7 segundos en contestar,
  /// así que tiene más margen que los demás.
  Future<List<Observation>> _banrep(DateTime from) async => parseSdmxCsv(
    await sourceText(
      _client,
      Uri.parse(
        'https://totoro.banrep.gov.co/sdmx/rest/data/BANREP.CIE,DF_TPM'
        '/COL.D.......?startPeriod=${_iso(from)}&detail=dataonly',
      ),
      headers: const {'Accept': 'text/csv'},
      timeout: const Duration(seconds: 20),
      retryWait: retryWait,
    ),
  );
}

/// Fed de Nueva York: {"refRates":[{"effectiveDate":"2026-12-28",
/// "targetRateFrom":4.00,"targetRateTo":4.25}]}
List<Observation> parseNyFed(String body) => [
  for (final o in (jsonDecode(body)['refRates'] as List))
    if ((o['targetRateFrom'], o['targetRateTo']) case (
      final num a,
      final num b,
    ))
      Observation(DateTime.parse(o['effectiveDate'] as String), (a + b) / 2),
];

/// Banxico: {"valores":[["2026-12-30",6.25]]}. Un hueco viene como -989898.
List<Observation> parseBanxico(String body) => [
  for (final o in (jsonDecode(body)['valores'] as List))
    if (o[1] case final num v when v > -9000)
      Observation(DateTime.parse(o[0] as String), v.toDouble()),
];

/// BCB: [{"data":"30/12/2026","valor":"13.75"}]
List<Observation> parseBcbDaily(String body) {
  final out = <Observation>[];
  for (final o in jsonDecode(body) as List) {
    final d = DateTime.tryParse('${o['data']}'.split('/').reversed.join('-'));
    final v = double.tryParse('${o['valor']}');
    if (d != null && v != null) out.add(Observation(d, v));
  }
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

/// BCRP diario: {"periods":[{"name":"01.Dic.26","values":["4.5"]}]}.
/// Los días sin dato vienen como "n.d.".
List<Observation> parseBcrpDaily(String body) {
  final out = <Observation>[];
  for (final o in jsonDecode(body)['periods'] as List) {
    final p = '${o['name']}'.split('.');
    if (p.length != 3) continue;
    final day = int.tryParse(p[0]);
    final month = _bcrpMonths[p[1]];
    final year = int.tryParse(p[2]);
    final v = double.tryParse('${(o['values'] as List).firstOrNull}');
    if (day == null || month == null || year == null || v == null) continue;
    out.add(Observation(DateTime(2000 + year % 100, month, day), v));
  }
  return out;
}

const _chileMonths = [
  'Enero',
  'Febrero',
  'Marzo',
  'Abril',
  'Mayo',
  'Junio',
  'Julio',
  'Agosto',
  'Septiembre',
  'Octubre',
  'Noviembre',
  'Diciembre',
];

/// Chile: una tabla de días por meses del año elegido, con celdas como
/// `<td align="center">16</td>…<span id="gr_ctl17_Diciembre">4,75</span>`.
List<Observation> parseChileDaily(String html) {
  final year = int.tryParse(
    RegExp(r'<option selected="selected" value="(\d{4})"')
            .firstMatch(html)?[1] ??
        '',
  );
  if (year == null) throw const FormatException('Chile: página sin año');
  final out = <Observation>[];
  for (final row in RegExp(
    r'<td align="center">(\d{1,2})</td>(.*?)</tr>',
    dotAll: true,
  ).allMatches(html)) {
    final day = int.parse(row[1]!);
    for (final c in RegExp(
      r'<span id="gr_ctl\d+_(\w+)"[^>]*>([\d,]+)</span>',
    ).allMatches(row[2]!)) {
      final month = _chileMonths.indexOf(c[1]!) + 1;
      final v = double.tryParse(c[2]!.replaceAll(',', '.'));
      if (month == 0 || v == null) continue;
      out.add(Observation(DateTime(year, month, day), v));
    }
  }
  return out..sort((a, b) => a.date.compareTo(b.date));
}
