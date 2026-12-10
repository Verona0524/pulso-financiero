import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart' show SizedBox;
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:pulso_financiero/app_state.dart';
import 'package:pulso_financiero/data/bis_api.dart';
import 'package:pulso_financiero/data/repository.dart';
import 'package:pulso_financiero/data/market_api.dart';
import 'package:pulso_financiero/main.dart';
import 'package:pulso_financiero/market_state.dart';

/// Respuesta CSV de prueba con la forma del formato SDMX-CSV del BIS.
String csv(List<String> periods, List<double> values) {
  final b = StringBuffer('DATAFLOW,FREQ,REF_AREA,TIME_PERIOD,OBS_VALUE\n');
  for (var i = 0; i < periods.length; i++) {
    b.writeln('BIS:WS_X(1.0),M,CO,${periods[i]},${values[i]}');
  }
  return b.toString();
}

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
  if (u.contains('/quote')) {
    return http.Response(
      '{"c":200.5,"d":1.5,"dp":0.75,"pc":199,"t":1765400000}',
      200,
    );
  }
  return http.Response('', 404);
});

void main() {
  test('mercados: BTC, USD/COP, TRM, forex y acciones', () async {
    SharedPreferences.setMockInitialValues({
      'finnhubKey': 'demo',
      'stocks': ['AAPL'],
    });
    final m = MarketState(api: MarketApi(fakeMarkets()));
    await m.init();
    await m.tick();
    expect(m.quotes['BTC-USD']!.price, 95000.50);
    expect(m.quotes['USD-COP']!.price, 3900.25);
    expect(m.quotes['TRM']!.price, 3910.10);
    expect(m.quotes['AAPL']!.changePct, 0.75);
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
    final state = AppState(DataRepository(BisApi(fakeBis())));
    final market = MarketState(api: MarketApi(fakeMarkets()));
    await tester.runAsync(() async {
      await state.init();
      await market.init();
    });
    await tester.pumpWidget(PulsoApp(state: state, market: market));
    await tester.runAsync(() => market.tick());
    await tester.pump();
    expect(find.textContaining('Colombia'), findsWidgets);
    expect(find.text('5,00%'), findsWidgets);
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
    expect(find.text('Activa las acciones en vivo'), findsOneWidget);
    market.stop();
    await tester.pumpWidget(const SizedBox());
  });
}
