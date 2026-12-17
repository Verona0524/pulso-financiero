import 'dart:ui' as ui;

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart' show SizedBox;
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:pulso_financiero/app_state.dart';
import 'package:pulso_financiero/data/bis_api.dart';
import 'package:pulso_financiero/data/countries.dart';
import 'package:pulso_financiero/data/repository.dart';
import 'package:pulso_financiero/data/market_api.dart';
import 'package:pulso_financiero/data/official_api.dart';
import 'package:pulso_financiero/data/periods.dart';
import 'package:pulso_financiero/models.dart';
import 'package:pulso_financiero/screens/calculators_screen.dart';
import 'package:pulso_financiero/main.dart';
import 'package:pulso_financiero/market_state.dart';
import 'package:pulso_financiero/newsletter/newsletter_state.dart';

/// Respuesta CSV de prueba con la forma del formato SDMX-CSV del BIS.
String csv(List<String> periods, List<double> values) {
  final b = StringBuffer('DATAFLOW,FREQ,REF_AREA,TIME_PERIOD,OBS_VALUE\n');
  for (var i = 0; i < periods.length; i++) {
    b.writeln('BIS:WS_X(1.0),M,CO,${periods[i]},${values[i]}');
  }
  return b.toString();
}

http.Client offline() => MockClient((_) async => http.Response('', 503));

http.Client fakeBis() => MockClient((req) async {
  final p = req.url.path;
  if (p.contains('WS_CBPOL/D.')) {
    return http.Response(csv(['2026-12-05'], [9.25]), 200);
  }
  if (p.contains('WS_CBPOL/M.')) {
    return http.Response(
      csv(['2026-09', '2026-10', '2026-11'], [9.75, 9.5, 9.25]),
      200,
    );
  }
  if (p.contains('.771')) {
    return http.Response(
      csv(['2026-09', '2026-10', '2026-11'], [5.2, 5.1, 5.0]),
      200,
    );
  }
  if (p.contains('.628')) {
    return http.Response(
      csv(['2026-09', '2026-10', '2026-11'], [100, 100.5, 101]),
      200,
    );
  }
  return http.Response('', 404);
});

http.Client fakeMarkets() => MockClient((req) async {
  final u = req.url.toString();
  if (u.contains('BTC-USD/spot')) {
    return http.Response(
      '{"data":{"amount":"95000.50","base":"BTC","currency":"USD"}}',
      200,
    );
  }
  if (u.contains('exchange-rates')) {
    return http.Response(
      '{"data":{"currency":"USD","rates":{"COP":"3900.25","EUR":"0.9","JPY":"150.1"}}}',
      200,
    );
  }
  if (u.contains('datos.gov.co')) {
    return http.Response(
      '[{"valor":"3910.10","vigenciadesde":"2026-12-10T00:00:00.000"}]',
      200,
    );
  }
  if (req.url.path == '/v8/finance/chart/AAPL') {
    return http.Response(
      '{"chart":{"result":[{"meta":{"regularMarketPrice":200.5,'
      '"chartPreviousClose":199,"regularMarketTime":1765400000},'
      '"indicators":{"quote":[{"close":[195,199,null,200.5]}]}}]}}',
      200,
    );
  }
  if (req.url.path == '/v1/finance/search') {
    return http.Response(
      '{"quotes":[{"symbol":"AAPL","longname":"Apple Inc.","quoteType":"EQUITY"},'
      '{"symbol":"AAPL.BA","shortname":"Apple BA","quoteType":"EQUITY"},'
      '{"symbol":"APLE","shortname":"Apple Hospitality","quoteType":"EQUITY"},'
      '{"symbol":"AAPL250117C","shortname":"x","quoteType":"OPTION"}]}',
      200,
    );
  }
  return http.Response('', 404);
});

void main() {
  test('mercados: BTC, USD/COP, TRM, forex y acciones', () async {
    // Las acciones funcionan sin que el usuario escriba ninguna clave.
    SharedPreferences.setMockInitialValues({
      'stocks': ['AAPL'],
    });
    final m = MarketState(api: MarketApi(fakeMarkets()));
    await m.init();
    await m.tick();
    expect(m.quotes['BTC-USD']!.price, 95000.50);
    expect(m.quotes['USD-COP']!.price, 3900.25);
    expect(m.quotes['TRM']!.price, 3910.10);
    expect(m.quotes['AAPL']!.price, 200.5);
    expect(m.quotes['AAPL']!.prevClose, 199);
    // La mini-gráfica es el día completo, sin los huecos (null).
    expect(m.history['AAPL'], [195, 199, 200.5, 200.5]);
    expect(m.quotes['AAPL']!.changePct, closeTo(0.7538, 1e-4));
    final found = await m.api.searchStocks('apple');
    expect(found.map((r) => r.symbol), ['AAPL', 'APLE']);
    expect(found.first.name, 'Apple Inc.');
    expect(fxPairs.first.priceFrom(m.fxRates), closeTo(1 / 0.9, 1e-9));
    expect(m.errors, isEmpty);
  });

  test('lee CSV SDMX con comillas y ordena por fecha', () {
    const body =
        'DATAFLOW,TIME_PERIOD,OBS_VALUE,TITLE\n'
        'X,2026-11,5.1,"Inflación, anual"\n'
        'X,2026-10,5.3,"Inflación, anual"\n';
    final obs = parseSdmxCsv(body);
    expect(obs.length, 2);
    expect(obs.first.date, DateTime(2026, 10));
    expect(obs.last.value, 5.1);
  });

  test('ignora valores NaN del BIS', () {
    const body =
        '<DataSet><Obs TIME_PERIOD="2026-09" OBS_VALUE="NaN"/>'
        '<Obs TIME_PERIOD="2026-10" OBS_VALUE="6.3"/></DataSet>';
    final obs = parseSdmx(body);
    expect(obs.single.value, 6.3);
  });

  test('calcula inflación mensual desde el índice', () {
    final mom = monthOverMonth(
      parseSdmxCsv(csv(['2026-10', '2026-11'], [100, 101])),
    );
    expect(mom.single.value, closeTo(1.0, 1e-9));
  });

  testWidgets('la app muestra datos de Colombia', (tester) async {
    SharedPreferences.setMockInitialValues({});
    final state = AppState(
      DataRepository(BisApi(fakeBis()), OfficialApi(offline())),
    );
    final market = MarketState(api: MarketApi(fakeMarkets()));
    await tester.runAsync(() async {
      await state.init();
      await market.init();
    });
    // Pantalla alta: Inicio ahora abre con la tarjeta grande del dólar.
    tester.view.physicalSize = const ui.Size(800, 2400);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      PulsoApp(
        state: state,
        market: market,
        news: NewsletterState(),
        askLanguage: false,
      ),
    );
    await tester.runAsync(() => market.tick());
    await tester.pump();
    // Los números cuentan hasta su valor al aparecer.
    await tester.pump(const Duration(seconds: 2));
    expect(find.textContaining('Colombia'), findsWidgets);
    // Noviembre llega del comunicado del DANE (6,62%), no del BIS.
    expect(find.text('6,62%'), findsWidgets);
    expect(find.text('9,25%'), findsWidgets);
    expect(find.textContaining('3.900,25'), findsOneWidget);
    await tester.tap(find.text('Mercados').first);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));
    expect(find.text('Bitcoin'), findsOneWidget);
    expect(find.textContaining('95.000,50'), findsOneWidget);
    await tester.tap(find.text('Forex'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));
    expect(find.text('EUR/USD'), findsOneWidget);
    await tester.tap(find.text('Acciones'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));
    expect(find.text('Buscar cualquier acción de EE. UU.'), findsOneWidget);
    expect(find.textContaining('Clave'), findsNothing);
    market.stop();
    await tester.pumpWidget(const SizedBox());
  });

  test('lee el CPI del BLS y calcula variaciones', () {
    const body =
        '{"Results":{"series":[{"data":['
        '{"year":"2026","period":"M11","value":"336.040"},'
        '{"year":"2026","period":"M10","value":"337.511"},'
        '{"year":"2025","period":"M11","value":"324.122"},'
        '{"year":"2025","period":"M10","value":"-"}]}]}}';
    final s = parseBls(body);
    expect(s.mom.single.date, DateTime(2026, 11));
    expect(s.mom.single.value, closeTo(-0.44, 0.01));
    expect(s.yoy.single.value, closeTo(3.68, 0.01));
  });

  test('lee el IPCA del Banco Central do Brasil', () {
    final l = parseBcb('[{"data":"01/08/2026","valor":"-0.32"}]');
    expect(l.single.date, DateTime(2026, 8));
    expect(l.single.value, -0.32);
  });

  test('lee la inflación de Lima del BCRP', () {
    final l = parseBcrp(
      '{"periods":[{"name":"Oct.2026","values":["0.57"]},'
      '{"name":"Nov.2026","values":["1.08"]},'
      '{"name":"Dic.2026","values":["n.d."]}]}',
    );
    expect(l.length, 2);
    expect(l.last.date, DateTime(2026, 11));
    expect(l.last.value, 1.08);
  });

  test('acumulado del año y cambios de tasa', () {
    final mom = [
      for (var m = 1; m <= 3; m++) Observation(DateTime(2026, m), 1.0),
    ];
    expect(yearToDate(mom, 2026, 3), closeTo(3.0301, 1e-4));
    expect(yearToDate(mom, 2026, 4), isNull);
    final daily = [
      Observation(DateTime(2026, 1, 1), 9.5),
      Observation(DateTime(2026, 1, 2), 9.5),
      Observation(DateTime(2026, 3, 28), 9.25),
      Observation(DateTime(2026, 3, 29), double.nan),
      Observation(DateTime(2026, 10, 31), 9.75),
    ];
    final ch = rateChangesFrom(daily);
    expect(ch.length, 3);
    final moves = movesIn(ch, 2026);
    expect(moves.map((m) => m.delta), [-0.25, 0.5]);
    expect(rateAtMonthEnd(const [], ch, 2026, 9), 9.25);
    expect(rateAtMonthEnd(const [], ch, 2026, 10), 9.75);
  });

  test('el último comunicado oficial se suma a los datos del BIS', () async {
    final repo = DataRepository(BisApi(fakeBis()), OfficialApi(offline()));
    final s = await repo.fetchCountry(countryByCode('CO'));
    expect(s.lastYoY!.date, DateTime(2026, 11));
    expect(s.lastYoY!.value, 6.62);
    expect(s.lastMoM!.value, 0.37);
    expect(s.inflationSource, 'DANE');
  });

  test('fórmulas de las calculadoras', () {
    // 12% E.A. equivale a ~0,9489% mensual.
    expect(monthlyFromEa(12) * 100, closeTo(0.9489, 1e-4));
    // Crédito de 10 millones al 0% en 10 meses: 1 millón por mes.
    expect(loanPayment(10000000, 0, 10), closeTo(1000000, 1e-6));
    // 1 millón al 10% E.A. por 12 meses = 1,1 millones.
    expect(futureValue(1000000, 0, 10, 12), closeTo(1100000, 1e-3));
    // La meta calculada se cumple con el aporte que da la fórmula.
    final pm = monthlyForGoal(20000000, 2000000, 9, 24);
    expect(futureValue(2000000, pm, 9, 24), closeTo(20000000, 1e-3));
    expect(parseMoney('1.234.567,5'), 1234567.5);
    expect(parseRate('9,5'), 9.5);
  });

  test('trae el precio por hora de Bitcoin y del dólar', () async {
    final now = DateTime(2026, 12, 15, 10).millisecondsSinceEpoch ~/ 1000;
    final api = MarketApi(
      MockClient((req) async {
        if (req.url.host == 'api.exchange.coinbase.com') {
          expect(req.url.queryParameters['granularity'], '3600');
          return http.Response(
            '[[$now, 1, 2, 3, 95000, 9], [${now - 3600}, 1, 2, 3, 94000, 9],'
            ' [${now - 30 * 3600}, 1, 2, 3, 90000, 9]]',
            200,
          );
        }
        if (req.url.path.endsWith('COP=X')) {
          return http.Response(
            '{"chart":{"result":[{"timestamp":[${now - 7200},${now - 3600},$now],'
            '"indicators":{"quote":[{"close":[3900.5,null,3910.25]}]}}]}}',
            200,
          );
        }
        return http.Response('', 404);
      }),
    );
    final btc = await api.hourly('BTC-USD');
    // Más viejo primero y sin lo de hace más de 24 h.
    expect(btc.map((p) => p.price), [94000, 95000]);
    final cop = await api.hourly('USD-COP');
    expect(cop.map((p) => p.price), [3900.5, 3910.25]);
  });

  test('gráfica de una acción por día, semana, mes y año', () async {
    final asked = <String>[];
    final api = MarketApi(
      MockClient((req) async {
        asked.add(
          '${req.url.queryParameters['range']}/${req.url.queryParameters['interval']}',
        );
        return http.Response(
          '{"chart":{"result":[{"timestamp":[1765900000,1765800000],'
          '"indicators":{"quote":[{"close":[11,10]}]}}]}}',
          200,
        );
      }),
    );
    for (final r in ChartRange.values) {
      final pts = await api.stockChart('AAPL', r);
      expect(pts.map((p) => p.price), [10, 11]); // del más viejo al más nuevo
    }
    expect(asked, [
      '1d/5m',
      '5d/1d',
      '1mo/1d',
      '6mo/1d',
      '1y/1mo',
      '5y/1wk',
      'max/1mo',
    ]);
  });
}
