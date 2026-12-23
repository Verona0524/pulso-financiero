import 'dart:math' as math;
// Genera capturas de las pantallas con datos de ejemplo.
// Ejecutar: flutter test test/screens --update-goldens
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter/services.dart' show FontLoader;

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:pulso_financiero/app_state.dart';
import 'package:pulso_financiero/i18n.dart';
import 'package:pulso_financiero/data/bis_api.dart';
import 'package:pulso_financiero/data/official_api.dart';
import 'package:pulso_financiero/data/market_api.dart';
import 'package:pulso_financiero/data/repository.dart';
import 'package:pulso_financiero/main.dart';
import 'package:pulso_financiero/market_state.dart';
import 'package:pulso_financiero/newsletter/newsletter_state.dart';

import 'dart:convert';

Future<void> loadFonts() async {
  Future<void> load(String family, List<String> files) async {
    final l = FontLoader(family);
    for (final f in files) {
      l.addFont(File(f).readAsBytes().then((b) => ByteData.view(b.buffer)));
    }
    await l.load();
  }

  await load('Inter', [
    'assets/fonts/Inter-Light.ttf',
    'assets/fonts/Inter-Regular.ttf',
    'assets/fonts/Inter-Medium.ttf',
    'assets/fonts/Inter-SemiBold.ttf',
    'assets/fonts/Inter-Bold.ttf',
  ]);
  final flutterRoot = Platform.environment['FLUTTER_ROOT']!;
  await load('MaterialIcons', [
    '$flutterRoot/bin/cache/artifacts/material_fonts/MaterialIcons-Regular.otf',
  ]);
}

String xml(List<String> periods, List<double> values) {
  final b = StringBuffer('<message:StructureSpecificData><DataSet><Series>');
  for (var i = 0; i < periods.length; i++) {
    b.write('<Obs TIME_PERIOD="${periods[i]}" OBS_VALUE="${values[i]}"/>');
  }
  return '$b</Series></DataSet></message:StructureSpecificData>';
}

List<String> months(int n) {
  final out = <String>[];
  var d = DateTime(2026, 10);
  for (var i = 0; i < n; i++) {
    out.insert(0, '${d.year}-${d.month.toString().padLeft(2, '0')}');
    d = DateTime(d.year, d.month - 1);
  }
  return out;
}

/// Datos de ejemplo plausibles por país (inflación y tasa).
const sample = {
  'CO': (6.3, 9.25, 13.0),
  'US': (2.9, 3.75, 5.5),
  'XM': (2.1, 2.0, 4.0),
  'MX': (3.8, 7.0, 11.25),
  'BR': (4.6, 14.25, 10.5),
  'CL': (3.9, 4.75, 11.25),
  'PE': (2.0, 4.25, 7.75),
};

http.Client fakeBis() => MockClient((req) async {
  final path = req.url.path;
  final cc = RegExp(r'/[DM]\.([A-Z]{2})').firstMatch(path)![1]!;
  final (infl, rate, rateStart) = sample[cc]!;
  final ms = months(120);
  if (path.contains('WS_CBPOL/D.')) {
    // Algunas decisiones a lo largo de 2025-2026.
    final steps = [
      rateStart,
      rateStart - 0.5,
      rateStart - 1.0,
      rate + 0.25,
      rate,
    ];
    final days = [
      '2025-01-02',
      '2025-03-31',
      '2025-10-31',
      '2026-04-30',
      '2026-10-30',
    ];
    final ds = <String>[];
    final vs = <double>[];
    for (var i = 0; i < days.length; i++) {
      ds.add(days[i]);
      vs.add(steps[i]);
    }
    ds.add('2026-12-05');
    vs.add(rate);
    return http.Response(xml(ds, vs), 200);
  }
  if (path.contains('WS_CBPOL/M.')) {
    final ms2 = [...ms, '2026-11'];
    return http.Response(
      xml(ms2, [
        for (var i = 0; i < ms2.length; i++)
          ((rateStart + (rate - rateStart) * i / (ms2.length - 1)) * 4)
                  .roundToDouble() /
              4,
      ]),
      200,
    );
  }
  if (path.contains('.771')) {
    return http.Response(
      xml(ms, [
        for (var i = 0; i < ms.length; i++)
          infl + 4 * (1 - i / ms.length) + 0.4 * ((i % 5) - 2) / 2,
      ]),
      200,
    );
  }
  final ms2 = months(121);
  var idx = 100.0;
  return http.Response(
    xml(ms2, [
      for (var i = 0; i < ms2.length; i++)
        idx = idx * (1 + (0.2 + 0.25 * ((i * 7) % 5) / 4) / 100),
    ]),
    200,
  );
});

int _tick = 0;
http.Client fakeMarkets() => MockClient((req) async {
  final u = req.url.toString();
  final w = [0, 3, 1, 4, 2, 5, 3, 6, 4, 7, 5, 8][_tick % 12];
  // Históricos por hora (24 h) con una forma plausible.
  final now = DateTime.utc(2026, 12, 15, 15).millisecondsSinceEpoch ~/ 1000;
  if (u.contains('/candles')) {
    return http.Response(
      jsonEncode([
        for (var i = 0; i < 30; i++)
          [
            now - i * 3600,
            0,
            0,
            0,
            94600 - i * 35 + 420 * ((i * 5) % 7) / 6,
            1,
          ],
      ]),
      200,
    );
  }
  if (u.contains('COP%3DX') || u.contains('COP=X')) {
    final ts = [for (var i = 47; i >= 0; i--) now - i * 3600];
    return http.Response(
      jsonEncode({
        'chart': {
          'result': [
            {
              'meta': {
                'regularMarketPrice': 3498.03,
                'previousClose': 3515.4,
                'regularMarketTime': now + 600,
              },
              'timestamp': ts,
              'indicators': {
                'quote': [
                  {
                    'close': [
                      for (var i = 0; i < ts.length; i++)
                        3512 - i * 0.3 + 6 * ((i * 3) % 5) / 4,
                    ],
                  },
                ],
              },
            },
          ],
        },
      }),
      200,
    );
  }
  if (u.contains('BTC-USD/spot')) {
    return http.Response(
      '{"data":{"amount":"${(94210.5 + w * 38.2).toStringAsFixed(2)}"}}',
      200,
    );
  }
  if (u.contains('exchange-rates')) {
    return http.Response(
      '{"data":{"currency":"USD","rates":{"COP":"${(3529.4 + w * 1.7).toStringAsFixed(2)}","EUR":"0.9132","GBP":"0.7841","JPY":"151.37","CHF":"0.8823","CAD":"1.3794","AUD":"1.5312","CNY":"7.1288","MXN":"17.4521","BRL":"5.4103","CLP":"938.2","PEN":"3.7312","ARS":"1094.5"}}}',
      200,
    );
  }
  if (u.contains('datos.gov.co')) {
    return http.Response(
      '[{"valor":"3492.17","vigenciadesde":"2026-12-10T00:00:00.000"}]',
      200,
    );
  }
  // Gráfica por periodo del detalle de una acción (mes: días hábiles).
  if (req.url.path.startsWith('/v8/finance/chart/') &&
      req.url.queryParameters['range'] == '1mo') {
    final days = [
      for (
        var d = DateTime.utc(2026, 11, 16);
        d.isBefore(DateTime.utc(2026, 12, 16));
        d = d.add(const Duration(days: 1))
      )
        if (d.weekday <= 5) d.add(const Duration(hours: 14, minutes: 30)),
    ];
    return http.Response(
      jsonEncode({
        'chart': {
          'result': [
            {
              'timestamp': [
                for (final d in days) d.millisecondsSinceEpoch ~/ 1000,
              ],
              'indicators': {
                'quote': [
                  {
                    'close': [
                      for (var i = 0; i < days.length; i++)
                        236 + i * 0.6 + 3 * ((i * 5) % 7) / 6,
                    ],
                  },
                ],
              },
            },
          ],
        },
      }),
      200,
    );
  }
  if (req.url.path.startsWith('/v8/finance/chart/') &&
      req.url.queryParameters['interval'] == '5m') {
    final s = req.url.pathSegments.last;
    final base =
        {
          'AAPL': (248.3, 1.12),
          'MSFT': (512.4, -0.42),
          'NVDA': (186.9, 2.35),
          'AMZN': (231.7, 0.58),
          'TSLA': (402.1, -1.87),
          'EC': (11.42, 0.71),
          'EURUSD=X': (1.0951, 0.24),
        }[s] ??
        (100.0, 0.0);
    final pc = base.$1 / (1 + base.$2 / 100);
    return http.Response(
      jsonEncode({
        'chart': {
          'result': [
            {
              'meta': {
                'regularMarketPrice':
                    base.$1 * (s.endsWith('=X') ? 1 + w * 0.0001 : 1) +
                    (s.endsWith('=X') ? 0 : w * 0.08),
                'previousClose': pc,
                'currency': 'USD',
              },
              'timestamp': [
                for (var i = 0; i < 78; i++)
                  DateTime.utc(
                        2026,
                        12,
                        15,
                        14,
                        30,
                      ).add(Duration(minutes: 5 * i)).millisecondsSinceEpoch ~/
                      1000,
              ],
              'indicators': {
                'quote': [
                  {
                    'close': [
                      for (var i = 0; i < 78; i++)
                        pc +
                            (base.$1 - pc) * i / 77 +
                            base.$1 * 0.004 * math.sin(i / 6 + base.$2),
                    ],
                  },
                ],
              },
            },
          ],
        },
      }),
      200,
    );
  }
  if (u.contains('fundamentals-timeseries')) {
    Map<String, Object> fig(String type, Map<String, num> v) => {
      type: [
        for (final e in v.entries)
          {
            'asOfDate': e.key,
            'currencyCode': 'USD',
            'reportedValue': {'raw': e.value},
          },
      ],
    };
    return http.Response(
      jsonEncode({
        'timeseries': {
          'result': [
            fig('trailingOperatingRevenue', {'2026-09-30': 478834e6}),
            fig('trailingNetIncome', {'2026-09-30': 132175e6}),
            fig('quarterlyNetIncome', {
              '2025-09-30': 27466e6,
              '2026-09-30': 30711e6,
            }),
            fig('quarterlyPeRatio', {'2026-09-30': 38.19}),
            fig('quarterlyPbRatio', {'2026-09-30': 32}),
            fig('quarterlyStockholdersEquity', {'2026-09-30': 112093e6}),
            fig('quarterlyOrdinarySharesNumber', {'2026-09-30': 14532259e3}),
          ],
        },
      }),
      200,
    );
  }
  if (req.url.queryParameters['events'] == 'div') {
    return http.Response(
      jsonEncode({
        'chart': {
          'result': [
            {
              'events': {
                'dividends': {
                  for (final (m, a) in [
                    (2, .26),
                    (5, .27),
                    (8, .27),
                    (11, .27),
                  ])
                    '$m': {
                      'date':
                          DateTime.utc(2026, m, 10).millisecondsSinceEpoch ~/
                          1000,
                      'amount': a,
                    },
                },
              },
            },
          ],
        },
      }),
      200,
    );
  }
  if (u.contains('/v1/finance/search') && u.contains('q=AAPL')) {
    Map<String, Object> story(String t, int day) => {
      'title': t,
      'publisher': 'Agencia de ejemplo',
      'link': 'https://example.com/$day',
      'providerPublishTime':
          DateTime.utc(2026, 12, day, 15).millisecondsSinceEpoch ~/ 1000,
      'relatedTickers': ['AAPL'],
    };
    return http.Response(
      jsonEncode({
        'news': [
          story('Titular de ejemplo sobre la empresa y sus resultados', 14),
          story('Otro titular de ejemplo', 11),
        ],
      }),
      200,
    );
  }
  if (u.contains('/v1/finance/search')) {
    Map<String, String> r(String s, String n, String e) => {
      'symbol': s,
      'longname': n,
      'exchDisp': e,
      'quoteType': 'EQUITY',
    };
    return http.Response(
      jsonEncode({
        'quotes': [
          r('EC', 'Ecopetrol S.A.', 'NYSE'),
          r('ECOPETROL.CL', 'Ecopetrol S.A.', 'Colombia'),
        ],
      }),
      200,
    );
  }
  return http.Response('', 404);
});

/// Newsletter con la edición de ejemplo y una anterior (para el archivo).
Future<NewsletterState> newsletter() async {
  final s = NewsletterState(
    client: MockClient((_) async => http.Response('', 404)),
  );
  await s.init();
  final text = File('assets/newsletter/ejemplo.json').readAsStringSync();
  final old = jsonDecode(text) as Map<String, dynamic>;
  old['fecha'] = '2026-11-20';
  old['titulo'] = 'EJEMPLO: semana de bancos centrales';
  ((old['empresas'] as List).first as Map)['precio'] = 47.1;
  ((old['empresas'] as List).first as Map)['etiqueta'] = 'PRECIO_JUSTO';
  await s.publicar(await s.importar(jsonEncode(old)));
  await s.publicar(await s.importar(text));
  return s;
}

Future<(AppState, MarketState)> setup(WidgetTester tester) async {
  SharedPreferences.setMockInitialValues({});
  final state = AppState(
    DataRepository(
      BisApi(fakeBis()),
      OfficialApi(MockClient((_) async => http.Response('', 503))),
    ),
  );
  final market = MarketState(
    api: MarketApi(fakeMarkets(), () => DateTime.utc(2026, 12, 15, 15, 20)),
  );
  await tester.runAsync(() async {
    await loadFonts();
    await state.init();
    await market.init();
    for (var i = 0; i < 12; i++) {
      _tick = i;
      await market.tick();
    }
  });
  return (state, market);
}

Future<void> shot(
  WidgetTester tester,
  String name,
  Size size, {
  int tab = 0,
  ThemeMode mode = ThemeMode.light,
  Future<void> Function()? then,
  AppLang lang = AppLang.es,
}) async {
  final (state, market) = await setup(tester);
  await state.setLang(lang);
  addTearDown(() => appLang = AppLang.es);
  final news = (await tester.runAsync(newsletter))!;
  tester.view.physicalSize = size * 2;
  tester.view.devicePixelRatio = 2;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(
    PulsoApp(
      state: state,
      market: market,
      news: news,
      themeMode: mode,
      askLanguage: false,
    ),
  );
  market.stop();
  await tester.pump(const Duration(milliseconds: 300));
  if (tab > 0) {
    // Cada pestaña lleva una clave con su posición (teléfono y Mac).
    // tab: 0 Inicio … 4 Calculadoras, 5 Newsletter, 6 Alertas, 7 Ahorro.
    const order = [0, 1, 2, 3, 4, 6, 7, 5];
    await tester.tap(find.byKey(ValueKey('nav-${order[tab]}')));
    await tester.pump(const Duration(milliseconds: 400));
  }
  if (then != null) await then();
  await tester.pump(const Duration(milliseconds: 600));
  // Deja terminar las entradas animadas (tarjetas, números y gráficas).
  await tester.pump(const Duration(milliseconds: 1500));
  await expectLater(
    find.byType(PulsoApp),
    matchesGoldenFile('shots/$name.png'),
  );
  await tester.pumpWidget(const SizedBox());
}

void main() {
  const phone = Size(390, 844);
  const mac = Size(1280, 820);
  testWidgets('inicio', (t) => shot(t, '01_inicio', phone));
  // Tarjetas de Inicio: hoja para elegir y el resultado.
  testWidgets(
    'inicio elegir dato',
    (t) => shot(
      t,
      '73_inicio_elegir_dato',
      phone,
      then: () async {
        await t.tap(find.byKey(const ValueKey('home-tile-1')));
        await t.pump();
        await t.pump(const Duration(milliseconds: 600));
      },
    ),
  );
  testWidgets(
    'inicio datos elegidos',
    (t) => shot(
      t,
      '74_inicio_datos_elegidos',
      phone,
      then: () async {
        for (final (slot, country, key) in [
          (0, 'US', 'mom:US'),
          (1, 'MX', 'rate:MX'),
        ]) {
          await t.tap(find.byKey(ValueKey('home-tile-$slot')));
          await t.pump();
          await t.pump(const Duration(milliseconds: 600));
          await t.tap(find.byKey(ValueKey('tile-country-$country')));
          await t.pump(const Duration(milliseconds: 300));
          await t.tap(find.byKey(ValueKey('tile-$key')));
          await t.pump();
          await t.pump(const Duration(milliseconds: 600));
        }
      },
    ),
  );
  testWidgets(
    'inicio detalle euro',
    (t) => shot(
      t,
      '75_inicio_detalle_euro',
      const Size(390, 1000),
      then: () async {
        await t.tap(find.text('EUR/USD').first);
        for (var i = 0; i < 3; i++) {
          await t.pump(const Duration(milliseconds: 400));
          await t.runAsync(
            () => Future.delayed(const Duration(milliseconds: 40)),
          );
        }
      },
    ),
  );
  testWidgets('mercados', (t) => shot(t, '02_mercados', phone, tab: 1));
  testWidgets(
    'acciones',
    (t) => shot(
      t,
      '03_acciones',
      phone,
      tab: 1,
      then: () async {
        await t.tap(find.text('Acciones'));
        await t.pump(const Duration(milliseconds: 300));
      },
    ),
  );
  testWidgets(
    'escoger acciones',
    (t) => shot(
      t,
      '33_escoger_acciones',
      phone,
      tab: 1,
      then: () async {
        await t.tap(find.text('Acciones'));
        await t.pump(const Duration(milliseconds: 300));
        await t.tap(find.byKey(const ValueKey('add-stock')));
        await t.pump();
        await t.pump(const Duration(milliseconds: 500));
      },
    ),
  );
  testWidgets(
    'buscar acciones',
    (t) => shot(
      t,
      '34_buscar_acciones',
      phone,
      tab: 1,
      then: () async {
        await t.tap(find.text('Acciones'));
        await t.pump(const Duration(milliseconds: 300));
        await t.tap(find.byKey(const ValueKey('add-stock')));
        await t.pump();
        await t.pump(const Duration(milliseconds: 500));
        await t.enterText(find.byType(TextField), 'ecopetrol');
        await t.pump(const Duration(milliseconds: 500));
        await t.pump();
      },
    ),
  );
  testWidgets(
    'accion dia',
    (t) => shot(
      t,
      '25_accion_dia',
      const Size(390, 1400),
      tab: 1,
      then: () async {
        await t.tap(find.text('Acciones'));
        await t.pump(const Duration(milliseconds: 300));
        await t.tap(find.text('AAPL').last);
        await t.pump(const Duration(milliseconds: 500));
        await t.pump(const Duration(milliseconds: 500));
        await t.runAsync(
          () => Future.delayed(const Duration(milliseconds: 50)),
        );
        await t.pump(const Duration(milliseconds: 500));
      },
    ),
  );
  testWidgets(
    'accion empresa',
    (t) => shot(
      t,
      '35_accion_empresa',
      const Size(390, 2350),
      tab: 1,
      then: () async {
        await t.tap(find.text('Acciones'));
        await t.pump(const Duration(milliseconds: 300));
        await t.tap(find.text('AAPL').last);
        await t.pump(const Duration(milliseconds: 500));
        await t.runAsync(
          () => Future.delayed(const Duration(milliseconds: 50)),
        );
        await t.pump(const Duration(milliseconds: 500));
      },
    ),
  );
  testWidgets(
    'accion por mes',
    (t) => shot(
      t,
      '26_accion_mes',
      const Size(390, 1400),
      tab: 1,
      then: () async {
        await t.tap(find.text('Acciones'));
        await t.pump(const Duration(milliseconds: 300));
        await t.tap(find.text('AAPL').last);
        await t.pump(const Duration(milliseconds: 500));
        await t.pump(const Duration(milliseconds: 500));
        await t.tap(find.text('1M'));
        await t.runAsync(
          () => Future.delayed(const Duration(milliseconds: 50)),
        );
        await t.pump(const Duration(milliseconds: 500));
      },
    ),
  );
  testWidgets(
    'forex',
    (t) => shot(
      t,
      '04_forex',
      phone,
      tab: 1,
      then: () async {
        await t.tap(find.text('Forex'));
        await t.pump(const Duration(milliseconds: 300));
      },
    ),
  );
  testWidgets('paises', (t) => shot(t, '05_paises', phone, tab: 2));
  testWidgets(
    'detalle',
    (t) => shot(
      t,
      '06_detalle_pais',
      phone,
      tab: 2,
      then: () async {
        await t.tap(find.text('Banco de la República').first);
        await t.pump(const Duration(milliseconds: 500));
        await t.pump(const Duration(milliseconds: 500));
      },
    ),
  );
  // Detalle completo (pantalla alta) con el resumen del año.
  testWidgets(
    'detalle año',
    (t) => shot(
      t,
      '11_detalle_anio',
      const Size(390, 2300),
      tab: 2,
      then: () async {
        await t.tap(find.text('Colombia').last);
        await t.pump(const Duration(milliseconds: 500));
        await t.pump(const Duration(milliseconds: 500));
        await t.tap(find.text('Año completo'));
        await t.pump(const Duration(milliseconds: 300));
      },
    ),
  );
  testWidgets(
    'detalle mes',
    (t) => shot(
      t,
      '12_detalle_mes_y_rango',
      const Size(390, 1500),
      tab: 2,
      then: () async {
        await t.tap(find.text('Colombia').last);
        await t.pump(const Duration(milliseconds: 500));
        await t.pump(const Duration(milliseconds: 500));
        await t.tap(find.text('10A'));
        await t.pump(const Duration(milliseconds: 300));
        await t.tap(find.text('Mensual'));
        await t.pump(const Duration(milliseconds: 300));
        await t.tap(find.text('Oct'));
        await t.pump(const Duration(milliseconds: 300));
      },
    ),
  );
  testWidgets('calendario', (t) => shot(t, '07_calendario', phone, tab: 3));
  testWidgets('alertas', (t) => shot(t, '08_alertas', phone, tab: 6));
  testWidgets(
    'newsletter',
    (t) => shot(t, '20_newsletter', const Size(390, 2600), tab: 5),
  );
  testWidgets(
    'newsletter empresa',
    (t) => shot(
      t,
      '21_newsletter_empresa',
      const Size(390, 2900),
      tab: 5,
      then: () async {
        await t.tap(find.text('ANDC').first);
        await t.pump(const Duration(milliseconds: 500));
        await t.pump(const Duration(milliseconds: 500));
      },
    ),
  );
  testWidgets(
    'newsletter archivo',
    (t) => shot(
      t,
      '22_newsletter_archivo',
      phone,
      tab: 5,
      then: () async {
        await t.tap(find.text('Archivo'));
        await t.pump(const Duration(milliseconds: 300));
      },
    ),
  );
  testWidgets(
    'newsletter suscripcion',
    (t) => shot(
      t,
      '23_newsletter_suscripcion',
      const Size(390, 1000),
      tab: 5,
      then: () async {
        await t.tap(find.byTooltip('Más opciones'));
        await t.pump();
        await t.pump(const Duration(milliseconds: 600));
        await t.pump(const Duration(milliseconds: 600));
        await t.tap(find.text('Suscribirme por correo'));
        await t.pump(const Duration(milliseconds: 500));
        await t.pump(const Duration(milliseconds: 500));
      },
    ),
  );
  testWidgets(
    'newsletter mac',
    (t) => shot(t, '24_newsletter_mac', mac, tab: 5),
  );
  testWidgets('calculadoras', (t) => shot(t, '13_calculadoras', phone, tab: 4));
  for (final (i, name, title) in [
    (14, 'cdt', 'CDT e interés compuesto'),
    (15, 'credito', 'Crédito y cuota'),
    (16, 'divisas', 'Conversor de divisas'),
    (17, 'inflacion', 'Inflación y poder adquisitivo'),
    (18, 'tasas', 'Conversor de tasas'),
    (19, 'meta', 'Meta de ahorro'),
  ]) {
    testWidgets(
      'calc $name',
      (t) => shot(
        t,
        '${i}_calc_$name',
        const Size(390, 1100),
        tab: 4,
        then: () async {
          await t.tap(find.text(title));
          await t.pump(const Duration(milliseconds: 400));
          await t.pump(const Duration(milliseconds: 400));
        },
      ),
    );
  }
  Future<void> buscar(WidgetTester t, String q) async {
    await t.enterText(find.byType(TextField).first, q);
    await t.pump(const Duration(milliseconds: 300));
  }

  Future<void> abrir(WidgetTester t, String q, String title) async {
    await buscar(t, q);
    await t.tap(find.textContaining(title).first);
    await t.pump(const Duration(milliseconds: 400));
    await t.pump(const Duration(milliseconds: 400));
  }

  testWidgets(
    'calc buscar',
    (t) => shot(
      t,
      '27_calc_buscar',
      phone,
      tab: 4,
      then: () => buscar(t, 'renta'),
    ),
  );
  testWidgets(
    'calc salario neto',
    (t) => shot(
      t,
      '29_calc_salario_neto_co',
      const Size(390, 1250),
      tab: 4,
      then: () => abrir(t, 'salario neto', 'Salario neto en Colombia'),
    ),
  );
  testWidgets(
    'calc hipoteca',
    (t) => shot(
      t,
      '30_calc_hipoteca',
      const Size(390, 1250),
      tab: 4,
      then: () => abrir(t, 'hipotecario', 'Crédito hipotecario'),
    ),
  );
  testWidgets('calc mac', (t) => shot(t, '31_calc_mac', mac, tab: 4));
  testWidgets(
    'calc mac detalle',
    (t) => shot(
      t,
      '32_calc_mac_vpn',
      mac,
      tab: 4,
      then: () => abrir(t, 'vpn', 'Valor presente neto'),
    ),
  );
  testWidgets(
    'inicio claro',
    (t) => shot(t, '09_inicio_oscuro', phone, mode: ThemeMode.dark),
  );
  testWidgets('mac', (t) => shot(t, '10_mac_inicio', mac));
  testWidgets('ahorro', (t) => shot(t, '51_ahorro_en_app', phone, tab: 7));
  // Versión en inglés.
  testWidgets(
    'mac ingles',
    (t) => shot(t, '60_mac_inicio_en', mac, lang: AppLang.en),
  );
  testWidgets(
    'mercados ingles',
    (t) => shot(t, '61_mac_mercados_en', mac, tab: 1, lang: AppLang.en),
  );
  testWidgets(
    'ahorro ingles',
    (t) => shot(t, '62_mac_ahorro_en', mac, tab: 7, lang: AppLang.en),
  );
  testWidgets('ahorro mac', (t) => shot(t, '63_mac_ahorro', mac, tab: 7));
  testWidgets('elegir idioma', (tester) async {
    final (state, market) = await setup(tester);
    final news = (await tester.runAsync(newsletter))!;
    tester.view.physicalSize = mac * 2;
    tester.view.devicePixelRatio = 2;
    addTearDown(tester.view.reset);
    addTearDown(() => appLang = AppLang.es);
    await tester.pumpWidget(PulsoApp(state: state, market: market, news: news));
    market.stop();
    await tester.pump(const Duration(seconds: 2));
    await expectLater(
      find.byType(PulsoApp),
      matchesGoldenFile('shots/64_elegir_idioma.png'),
    );
    await tester.tap(find.byKey(const ValueKey('lang-en')));
    await tester.pump(const Duration(seconds: 2));
    expect(state.lang, AppLang.en);
    expect(find.text('Markets'), findsWidgets);
    await tester.pumpWidget(const SizedBox());
  });
}
