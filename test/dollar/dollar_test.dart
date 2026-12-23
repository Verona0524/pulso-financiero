import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:material_ui/material_ui.dart';
import 'package:pulso_financiero/analytics/analytics.dart';
import 'package:pulso_financiero/app_state.dart';
import 'package:pulso_financiero/data/bis_api.dart';
import 'package:pulso_financiero/data/market_api.dart';
import 'package:pulso_financiero/data/official_api.dart';
import 'package:pulso_financiero/data/repository.dart';
import 'package:pulso_financiero/dollar/dollar_state.dart';
import 'package:pulso_financiero/dollar/models.dart';
import 'package:pulso_financiero/main.dart';
import 'package:pulso_financiero/market_state.dart';
import 'package:pulso_financiero/newsletter/newsletter_state.dart';
import 'package:pulso_financiero/ui/format.dart';
import 'package:pulso_financiero/version.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../screens/screenshots_test.dart' as shots;
import 'ejemplo.dart';

http.Client offline() => MockClient((_) async => http.Response('', 503));

Future<void> abrirApp(
  WidgetTester t, {
  DollarState? dollar,
  Size size = const Size(390, 844),
  MarketState? market,
}) async {
  final m = market ?? MarketState(api: MarketApi(offline()));
  t.view.physicalSize = size * 2;
  t.view.devicePixelRatio = 2;
  addTearDown(t.view.reset);
  await t.pumpWidget(
    PulsoApp(
      state: AppState(
        DataRepository(BisApi(offline()), OfficialApi(offline())),
      ),
      market: m,
      news: NewsletterState(client: offline()),
      dollar: dollar,
      askLanguage: false,
    ),
  );
  m.stop();
  await t.pump(const Duration(seconds: 1));
}

void main() {
  setUp(() => SharedPreferences.setMockInitialValues({}));
  final ahora = DateTime.utc(2026, 12, 20);

  test('por defecto se compila la versión pública', () {
    expect(kPersonal, isFalse);
  });

  testWidgets('la versión pública no tiene el apartado Dólar', (t) async {
    for (final size in const [Size(390, 844), Size(1280, 820)]) {
      await abrirApp(t, size: size);
      expect(find.byKey(const ValueKey('nav-7')), findsOneWidget);
      expect(find.byKey(const ValueKey('nav-8')), findsNothing);
      expect(find.byTooltip('Dólar'), findsNothing);
      expect(find.text('Dólar'), findsNothing);
    }
    await t.pumpWidget(const SizedBox());
  });

  testWidgets('la personal sí, y sin lecturas explica qué falta', (t) async {
    await abrirApp(t, dollar: DollarState(client: offline()));
    await t.tap(find.byKey(const ValueKey('nav-8')));
    await t.pump(const Duration(seconds: 1));
    expect(find.text('Tu agente aún no ha enviado una lectura'), findsOne);
    expect(Analytics.tabNames[8], 'dolar');
    await t.pumpWidget(const SizedBox());
  });

  testWidgets('el dólar muestra el cambio en pesos y en porcentaje', (t) async {
    final market = MarketState(
      api: MarketApi(
        shots.fakeMarkets(),
        () => DateTime.utc(2026, 12, 15, 15, 20),
      ),
    );
    await t.runAsync(market.tick);
    final c = market.dayChange('USD-COP')!;
    // Precio y cierre anterior de Yahoo Finance, no de Coinbase.
    expect(c.amount, closeTo(3498.03 - 3515.4, 0.001));
    expect(c.pct, closeTo(c.amount / 3515.4 * 100, 0.001));
    expect(market.dayChart('USD-COP').last.price, 3498.03);
    expect(market.fxRates['COP'], 3498.03);
    final texto = '−\$${fmtNum(c.amount.abs())} pesos';
    await abrirApp(
      t,
      dollar: DollarState(client: offline()),
      market: market,
    );
    for (final tab in [0, 1, 8]) {
      await t.tap(find.byKey(ValueKey('nav-$tab')));
      await t.pump(const Duration(milliseconds: 500));
      await t.pump(const Duration(seconds: 1));
      expect(find.text(texto), findsOneWidget, reason: 'pestaña $tab');
      expect(find.textContaining('Yahoo Finance · '), findsOneWidget);
    }
    await t.pumpWidget(const SizedBox());
  });

  test('si Yahoo falla usa el respaldo sin mezclar fuentes', () async {
    var yahooOk = true, coinbaseOk = true;
    var now = DateTime.utc(2026, 12, 23, 22);
    final client = MockClient((r) async {
      final u = r.url.toString();
      if (u.contains('exchange-rates') && coinbaseOk) {
        return http.Response(
          '{"data":{"rates":{"COP":"3433.95","EUR":"0.9"}}}',
          200,
        );
      }
      if (r.url.pathSegments.last == 'COP=X' && yahooOk) {
        return http.Response(
          '{"chart":{"result":[{"meta":{"regularMarketPrice":3402.5,'
          '"previousClose":3470.32,"regularMarketTime":1798062900},'
          '"timestamp":[1798059300,1798062900],'
          '"indicators":{"quote":[{"close":[3414,3402.5]}]}}]}}',
          200,
        );
      }
      if (u.contains('datos.gov.co')) {
        return http.Response(
          '[{"valor":"3472.7","vigenciadesde":"2026-12-23T00:00:00.000"}]',
          200,
        );
      }
      return http.Response('', 503);
    });
    final m = MarketState(api: MarketApi(client, () => now));
    await m.tick();
    expect(m.quotes['USD-COP']!.price, 3402.5);
    expect(m.quotes['USD-COP']!.source, MarketApi.yahoo);
    expect(m.dayChange('USD-COP')!.amount, closeTo(-67.82, 0.001));
    expect(m.fxRates['COP'], 3402.5);

    // Un corte breve no cambia de fuente.
    yahooOk = false;
    await m.tick();
    expect(m.quotes['USD-COP']!.price, 3402.5);
    expect(m.fxRates['COP'], 3402.5);

    // Uno largo pasa a Coinbase, sin inventar un cambio ni tocar la gráfica.
    now = now.add(const Duration(minutes: 11));
    await m.tick();
    expect(m.quotes['USD-COP']!.price, 3433.95);
    expect(m.quotes['USD-COP']!.source, MarketApi.coinbase);
    expect(m.dayChange('USD-COP'), isNull);
    expect(m.history['USD-COP'], [3433.95]);
    expect(m.dayChart('USD-COP').last.price, 3402.5);
    expect(m.fxChangePct(const FxPair('COP', '')), 0);

    // Y al volver Yahoo, vuelve con su cambio.
    yahooOk = true;
    await m.tick();
    expect(m.quotes['USD-COP']!.source, MarketApi.yahoo);
    expect(m.dayChange('USD-COP')!.amount, closeTo(-67.82, 0.001));

    // Sin Yahoo ni Coinbase desde el principio: la TRM.
    yahooOk = coinbaseOk = false;
    final solo = MarketState(api: MarketApi(client, () => now));
    await solo.tick();
    await solo.tick();
    expect(solo.quotes['USD-COP']!.price, 3472.7);
    expect(solo.quotes['USD-COP']!.source, 'TRM');
    expect(solo.errors['FX'], isNotNull);
  });

  test('lee todos los campos acordados', () {
    final l = LecturaDolar.fromJson(ejemplo());
    expect(l.semanal, isTrue);
    expect(l.cambio, closeTo(-6.70, 0.001));
    expect(l.senal, Senal.esperar);
    expect(l.dias, hasLength(5));
    expect(l.mayorMovimiento!.cambio, -41.30);
    expect(l.generadoBogota.hour, 14);
    expect(l.fuentes.first.nombre, 'Yahoo Finance');
  });

  test('acepta la lectura del día con campos en null', () {
    final l = LecturaDolar.fromJson({
      'version': 1,
      'generado': '2026-12-18T09:00:00-05:00',
      'periodo': {'tipo': 'dia', 'desde': '2026-12-18', 'hasta': '2026-12-18'},
      'apertura': null,
      'maximo': null,
      'minimo': null,
      'cierre': 3480,
    });
    expect(l.cierre, 3480);
    expect(l.cambio, isNull);
  });

  test('rechaza lo que no trae los campos obligatorios', () {
    for (final k in ['version', 'generado', 'periodo', 'cierre']) {
      expect(
        () => LecturaDolar.fromJson(ejemplo()..remove(k)),
        throwsFormatException,
        reason: k,
      );
    }
  });

  test('avisa cuando la lectura es vieja', () {
    final l = LecturaDolar.fromJson(ejemplo());
    expect(l.vencida(DateTime.utc(2026, 12, 25)), isFalse);
    expect(l.vencida(DateTime.utc(2026, 12, 28)), isTrue);
  });

  test('descarga, no duplica y conserva las lecturas al reabrir', () async {
    final c = MockClient(
      (_) async => http.Response.bytes(utf8.encode(jsonEncode(ejemplo())), 200),
    );
    final s = DollarState(client: c, clock: () => ahora);
    await s.init();
    expect(s.actual, isNull); // sin dirección no descarga nada
    await s.setUrl('https://ejemplo.test/dolar.json');
    await s.refresh();
    expect(s.error, isNull);
    expect(s.lecturas, hasLength(1));

    final s2 = DollarState(client: offline(), clock: () => ahora);
    await s2.init();
    expect(s2.actual!.cierre, 3488.99);
    expect(s2.error, isNotNull);
  });

  test('importa el historial y ordena de nueva a vieja', () async {
    final s = DollarState(client: offline());
    await s.importar(jsonEncode([anterior(), ejemplo()]));
    expect(s.lecturas.map((l) => l.cierre), [3488.99, 3495.10]);
    expect(() => s.importar('hola'), throwsFormatException);
    expect(() => s.setUrl('http://x.co/a.json'), throwsFormatException);
    expect(s.lecturas, hasLength(2));
  });

  for (final (name, size) in const [
    ('70_dolar', Size(390, 2500)),
    ('71_dolar_mac', Size(1280, 820)),
  ]) {
    testWidgets('captura $name', (t) async {
      final market = MarketState(
        api: MarketApi(
          shots.fakeMarkets(),
          () => DateTime.utc(2026, 12, 15, 15, 20),
        ),
      );
      final dollar = DollarState(client: offline(), clock: () => ahora);
      await t.runAsync(() async {
        await shots.loadFonts();
        await market.tick();
        await dollar.importar(jsonEncode([anterior(), ejemplo()]));
      });
      await abrirApp(t, dollar: dollar, size: size, market: market);
      await t.tap(find.byKey(const ValueKey('nav-8')));
      await t.pump(const Duration(milliseconds: 500));
      await t.pump(const Duration(seconds: 2));
      expect(find.textContaining('No es una recomendación'), findsWidgets);
      await expectLater(
        find.byType(PulsoApp),
        matchesGoldenFile('shots/$name.png'),
      );
      await t.pumpWidget(const SizedBox());
    });
  }
}
