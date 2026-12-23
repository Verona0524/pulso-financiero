import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:material_ui/material_ui.dart';

import 'package:pulso_financiero/data/market_api.dart';
import 'package:pulso_financiero/data/stock_profile.dart';
import 'package:pulso_financiero/i18n.dart';
import 'package:pulso_financiero/screens/stock_profile_sections.dart';
import 'package:pulso_financiero/ui/format.dart';
import 'package:pulso_financiero/ui/theme.dart';

Map<String, dynamic> series(
  String type,
  Map<String, num> values, [
  String cur = 'COP',
]) => {
  'meta': {
    'type': [type],
  },
  type: [
    null,
    for (final e in values.entries)
      {
        'asOfDate': e.key,
        'currencyCode': cur,
        'reportedValue': {'raw': e.value},
      },
  ],
};

Map<String, dynamic> company({num shares = 1e9, String cur = 'COP'}) => {
  'timeseries': {
    'result': [
      series('trailingNetIncome', {'2025-06-30': 1}, cur),
      series('annualNetIncome', {'2025-12-31': 4e12}, cur),
      series('quarterlyNetIncome', {
        '2025-09-30': 1e12,
        '2026-06-30': 9e11,
        '2026-09-30': 1.5e12,
      }, cur),
      series('quarterlyPbRatio', {'2026-09-30': 2}, cur),
      series('quarterlyPeRatio', {'2026-09-30': 8.5}, cur),
      series('quarterlyStockholdersEquity', {'2026-09-30': 1e12}, cur),
      series('quarterlyOrdinarySharesNumber', {'2026-09-30': shares}, cur),
    ],
  },
};

http.Client yahoo() => MockClient((req) async {
  http.Response ok(Object o) =>
      http.Response.bytes(utf8.encode(jsonEncode(o)), 200);
  final q = req.url.queryParameters;
  if (req.url.path.contains('fundamentals')) return ok(company());
  if (q['events'] == 'div') {
    int at(int y, int m) =>
        DateTime.utc(y, m, 15).millisecondsSinceEpoch ~/ 1000;
    return ok({
      'chart': {
        'result': [
          {
            'events': {
              'dividends': {
                'a': {'date': at(2025, 4), 'amount': 100},
                'b': {'date': at(2026, 4), 'amount': 120},
              },
            },
          },
        ],
      },
    });
  }
  // Con el símbolo de Colombia no hay noticias; con el nombre, sí.
  if (q['q'] == 'Ecopetrol S.A.' && q['lang'] == 'es-US') {
    Map<String, Object> story(String t, String s, String link) => {
      'title': t,
      'publisher': 'Agencia',
      'link': link,
      'providerPublishTime': 1797955440,
      'relatedTickers': [s],
    };
    return ok({
      'quotes': [
        {'symbol': 'EC', 'longname': 'Ecopetrol S.A.'},
        {'symbol': 'PBR', 'longname': 'Petrobras'},
      ],
      'news': [
        story('Ecopetrol compra gas', 'EC', 'https://a.co/1'),
        story('Otra empresa', 'PBR', 'https://a.co/2'),
        story('Enlace raro', 'EC', 'javascript:alert(1)'),
      ],
    });
  }
  return ok({'quotes': [], 'news': []});
});

MarketApi api() => MarketApi(yahoo(), () => DateTime.utc(2026, 12, 23));

void main() {
  test('estados financieros: cifra más reciente y cambio en un año', () {
    final f = Fundamentals.parse(company());
    expect(f.netIncome!.value, 4e12); // El anual es más nuevo que el de 12 m.
    expect(f.quarterGrowth, closeTo(50, 1e-9));
    expect(Fundamentals.parse({'timeseries': {}}).isEmpty, isTrue);
  });

  test('valor de la empresa solo cuando las acciones corresponden', () {
    expect(Fundamentals.parse(company()).marketCap(2200, 'COP'), 2.2e12);
    // ADR: informa en pesos y cotiza en dólares.
    expect(Fundamentals.parse(company()).marketCap(12, 'USD'), isNull);
    // Acciones de otra clase (Berkshire B).
    final other = Fundamentals.parse(company(shares: 1e6));
    expect(other.marketCap(2200, 'COP'), isNull);
  });

  test('cifras grandes en español e inglés', () {
    addTearDown(() => appLang = AppLang.es);
    expect(bigMoney(8.676e13, 'COP'), 'COP 86,76 billones');
    expect(bigMoney(-6.015e9, 'EUR'), '−€6.015 millones');
    appLang = AppLang.en;
    expect(bigMoney(4.98e12, 'USD'), 'US\$4.98T');
    expect(bigMoney(1.32e11), 'US\$132.00B');
  });

  test('noticias: busca por el nombre y descarta las de otras', () async {
    final n = await api().news('ECOPETROL.CL', name: 'Ecopetrol S.A.');
    expect(n.map((e) => e.title), ['Ecopetrol compra gas']);
  });

  testWidgets('el detalle muestra empresa, dividendos y noticias', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(390, 1600);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      MaterialApp(
        theme: buildTheme(Brightness.light),
        home: Scaffold(
          body: SingleChildScrollView(
            child: StockProfileSections(
              api: api(),
              symbol: 'ECOPETROL.CL',
              quote: Quote(
                'ECOPETROL.CL',
                2400,
                DateTime.utc(2026, 12, 23),
                currency: 'COP',
                name: 'Ecopetrol S.A.',
              ),
            ),
          ),
        ),
      ),
    );
    for (var i = 0; i < 5; i++) {
      await tester.pump(const Duration(milliseconds: 50));
    }
    expect(find.text('COP 2,40 billones'), findsOneWidget);
    expect(find.text('5,00% del precio actual'), findsOneWidget);
    expect(find.text('Ecopetrol compra gas'), findsOneWidget);
    expect(find.textContaining('+50,0% frente a un año antes'), findsOneWidget);
  });
}
