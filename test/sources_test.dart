import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:pulso_financiero/data/bis_prices.dart';
import 'package:pulso_financiero/data/countries.dart';
import 'package:pulso_financiero/data/rates_api.dart';
import 'package:pulso_financiero/data/source_http.dart';

/// ZIP de un solo archivo, como el que publica el BIS.
Uint8List zipOf(String text) {
  final body = ZLibEncoder(raw: true).convert(utf8.encode(text));
  final name = utf8.encode('datos.csv');
  final b = BytesBuilder();
  void u16(int v) => b.add([v & 255, v >> 8 & 255]);
  void u32(int v) => b.add([for (var s = 0; s < 32; s += 8) v >> s & 255]);
  u32(0x04034b50);
  for (final v in [20, 0, 8, 0, 0]) {
    u16(v);
  }
  for (final v in [0, body.length, 0]) {
    u32(v);
  }
  u16(name.length);
  u16(0);
  b.add(name);
  b.add(body);
  final dir = b.length;
  u32(0x02014b50);
  for (final v in [20, 20, 0, 8, 0, 0]) {
    u16(v);
  }
  for (final v in [0, body.length, 0]) {
    u32(v);
  }
  for (final v in [name.length, 0, 0, 0, 0]) {
    u16(v);
  }
  u32(0);
  u32(0);
  b.add(name);
  final end = b.length;
  u32(0x06054b50);
  for (final v in [0, 0, 1, 1]) {
    u16(v);
  }
  u32(end - dir);
  u32(dir);
  u16(0);
  return b.toBytes();
}

/// Mismas columnas y comillas que el archivo real.
String pricesCsv() {
  final b = StringBuffer(
    'STRUCTURE,STRUCTURE_ID,ACTION,FREQ:Frequency,REF_AREA:Reference area,'
    'UNIT_MEASURE:Unit of measure,TIME_PERIOD:Time period or range,'
    'OBS_VALUE:Observation Value\n',
  );
  void row(String f, String cc, String unit, String t, String v) => b.writeln(
    'dataflow,BIS:WS_LONG_CPI(1.0): Consumer prices statistics,I,$f,$cc: País,'
    '"$unit, algo",$t,$v',
  );
  for (final c in [...countries.map((c) => c.code), 'DZ']) {
    row('M: Monthly', c, '771: Year-on-year changes', '2026-10', '5.1');
    row('M: Monthly', c, '771: Year-on-year changes', '2026-11', '5');
    row('M: Monthly', c, '628: Index', '2026-10', '100');
    row('M: Monthly', c, '628: Index', '2026-11', '101');
    row('M: Monthly', c, '628: Index', '2026-12', 'NaN');
    row('A: Annual', c, '771: Year-on-year changes', '2025', '99');
  }
  return b.toString();
}

const chilePage =
    '<select><option value="2025">2025</option>'
    '<option selected="selected" value="2026">2026</option></select>'
    '<table id="gr"><tr><th scope="col">Día</th></tr>'
    '<tr class="GridNormal"><td align="center">15</td><td align="center">'
    '<span id="gr_ctl16_Noviembre" class="obs"></span></td><td align="center">'
    '<span id="gr_ctl16_Diciembre" class="obs">4,50</span></td></tr>'
    '<tr class="GridNormal"><td align="center">16</td><td align="center">'
    '<span id="gr_ctl17_Noviembre" class="obs">4,50</span></td>'
    '<td align="center"><span id="gr_ctl17_Diciembre" class="obs">4,75</span>'
    '</td></tr></table>';

/// Respuestas con la forma de las reales (30-dic-2026), recortadas.
http.Client liveSources() => MockClient(liveAnswer);

Future<http.Response> liveAnswer(http.Request r) async {
  final u = r.url.toString();
  http.Response ok(String s) => http.Response.bytes(utf8.encode(s), 200);
  switch (r.url.host) {
    case 'markets.newyorkfed.org':
      return ok(
        '{"refRates":[{"effectiveDate":"2026-12-28","percentRate":4.14,'
        '"targetRateFrom":4.00,"targetRateTo":4.25}]}',
      );
    case 'data-api.ecb.europa.eu':
      if (u.contains('/HICP/')) {
        return ok(
          'KEY,TIME_PERIOD,OBS_VALUE\nX,2026-10,104.8\nX,2026-11,104.12\n',
        );
      }
      return ok(
        'KEY,TIME_PERIOD,OBS_VALUE\nX,2026-12-22,2.5\nX,2026-12-23,2.75\n'
        'X,2026-12-30,2.75\n',
      );
    case 'www.banxico.org.mx':
      return ok(
        u.contains('SF61745')
            ? '{"valores":[["2008-01-21",7.5],["2026-12-29",-989898],'
                  '["2026-12-30",6.25]]}'
            : '{"valores":[["2026-10-01",147.026],["2026-11-01",148.176]]}',
      );
    case 'api.bcb.gov.br':
      return ok(
        u.contains('.432/')
            ? '[{"data":"30/12/2026","valor":"13.75"},'
                  '{"data":"27/01/2027","valor":"13.75"}]'
            : '[{"data":"01/11/2026","valor":"0.36"}]',
      );
    case 'estadisticas.bcrp.gob.pe':
      return ok(
        u.contains('PD12301MD')
            ? '{"periods":[{"name":"29.Dic.26","values":["4.5"]},'
                  '{"name":"30.Dic.26","values":["n.d."]}]}'
            : '{"periods":[{"name":"Nov.2026","values":["1.08"]}]}',
      );
    case 'si3.bcentral.cl':
      return ok(
        u.contains('Serie.aspx')
            ? (u.contains('param=ABC%3D%3D') || u.contains('param=ABC==')
                  ? chilePage
                  : '')
            : '<a href="Serie.aspx?gcode=IPC&amp;param=NO">'
                  '<a href="Serie.aspx?gcode=TPM&amp;param=ABC==">',
      );
    case 'totoro.banrep.gov.co':
      expect(r.headers['Accept'], 'text/csv');
      return ok(
        'DATAFLOW,REF_AREA,FREQ,TIME_PERIOD,OBS_VALUE\n'
        'X,COL,D,2026-12-28,12.5\nX,COL,D,2026-12-29,12.5\n',
      );
    case 'data.bis.org':
      const h = {'last-modified': 'Tue, 22 Dec 2026 16:13:02 GMT'};
      return r.method == 'HEAD'
          ? http.Response('', 200, headers: h)
          : http.Response.bytes(zipOf(pricesCsv()), 200, headers: h);
    case 'api.bls.gov':
      return ok('{"status":"REQUEST_NOT_PROCESSED","Results":{}}');
  }
  return http.Response('', 404);
}

void main() {
  final from = DateTime(2026, 12, 11), today = DateTime(2026, 12, 30);

  test('cada banco central: último valor y sin fechas futuras', () async {
    final api = RatesApi(liveSources(), Duration.zero);
    const want = {
      'CO': 12.5,
      'US': 4.125, // Punto medio de 4,00–4,25
      'XM': 2.75,
      'MX': 6.25,
      'BR': 13.75,
      'CL': 4.75,
      'PE': 4.5,
    };
    for (final c in countries) {
      final l = await api.daily(c.code, from, today);
      expect(l.last.value, want[c.code], reason: c.code);
      expect(l.last.date.isAfter(today), isFalse, reason: c.code);
      expect(l.first.date.isBefore(from), isFalse, reason: c.code);
    }
    final cl = await api.daily('CL', from, today);
    expect(cl.last.date, DateTime(2026, 12, 16));
  });

  test('una página de mantenimiento con código 200 cuenta como fallo', () {
    final api = RatesApi(
      MockClient((_) async => http.Response('<html>Mantenimiento</html>', 200)),
      Duration.zero,
    );
    for (final c in countries) {
      expect(
        api.daily(c.code, from, today),
        throwsA(
          isA<SourceException>().having((e) => e.noResponse, 'red', isFalse),
        ),
        reason: c.code,
      );
    }
  });

  test('un fallo pasajero se reintenta una vez', () async {
    var n = 0;
    final res = await sourceGet(
      MockClient((_) async => http.Response('ok', ++n < 2 ? 503 : 200)),
      Uri.parse('https://x.test'),
      retryWait: Duration.zero,
    );
    expect((res.body, n), ('ok', 2));
  });

  test(
    'archivo de precios del BIS: lee el ZIP y no lo baja dos veces',
    () async {
      var gets = 0;
      final prices = BisPrices(
        MockClient((r) async {
          if (r.method == 'GET') gets++;
          return liveAnswer(r);
        }),
        Duration.zero,
      );
      final f = (await prices.fetch())!;
      expect(f.data.keys.toSet(), {for (final c in countries) c.code});
      expect(f.data['CO']!.yoy.map((o) => o.value), [5.1, 5]);
      expect(f.data['CO']!.index.last.value, 101); // Sin el NaN
      expect(await prices.fetch(known: f.version), isNull);
      expect(gets, 1);
    },
  );
}
