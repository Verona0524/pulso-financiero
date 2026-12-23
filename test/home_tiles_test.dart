// Inicio: el usuario elige qué muestran las 2 tarjetas y tocar un dato abre
// su detalle.
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:pulso_financiero/home_tiles.dart';
import 'package:pulso_financiero/instruments.dart';
import 'package:pulso_financiero/main.dart';
import 'package:pulso_financiero/market_state.dart';
import 'package:pulso_financiero/newsletter/newsletter_state.dart';
import 'package:pulso_financiero/screens/country_detail_screen.dart';
import 'package:pulso_financiero/screens/home_screen.dart';
import 'package:pulso_financiero/screens/stock_detail_screen.dart';

import 'screens/screenshots_test.dart' as shots show setup;

void main() {
  test('claves de las tarjetas', () {
    expect(HomeTile.parse('cpi:US')!.metric, CountryMetric.cpi);
    expect(HomeTile.parse('cpi:US')!.country, 'US');
    expect(HomeTile.parse('cpi:*')!.country, isNull);
    expect(HomeTile.parse('AAPL')!.symbol, 'AAPL');
    expect(HomeTile.parse('cpi:ZZ'), isNull);
    expect(HomeTile.parse('otro:CO'), isNull);
    expect(HomeTile.parse(''), isNull);
    expect(HomeTile.resolve('cpi:*', 'MX'), 'cpi:MX');
  });

  test('formato según el tipo de instrumento', () {
    expect(const Instrument('^IXIC').format(100), '100,00');
    expect(const Instrument('EURUSD=X').format(1.0951), '1,0951');
    expect(const Instrument('USD-COP').format(3402.5), '\$3.402,50');
    expect(const Instrument('AAPL').isStock, isTrue);
    expect(const Instrument('GC=F').isStock, isFalse);
  });

  test('una selección guardada que ya no vale no rompe Inicio', () async {
    SharedPreferences.setMockInitialValues({
      'homeTiles': ['cpi:ZZ', 'AAPL'],
    });
    final m = MarketState();
    await m.init();
    expect(m.homeTiles, defaultHomeTiles);
  });

  Future<MarketState> open(WidgetTester t) async {
    final (state, market) = await shots.setup(t);
    t.view.physicalSize = const Size(390, 2400);
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.reset);
    await t.pumpWidget(
      PulsoApp(
        state: state,
        market: market,
        news: NewsletterState(),
        askLanguage: false,
      ),
    );
    market.stop();
    await t.pump(const Duration(seconds: 2));
    return market;
  }

  Future<void> settle(WidgetTester t) async {
    for (var i = 0; i < 4; i++) {
      await t.runAsync(() => Future.delayed(const Duration(milliseconds: 20)));
      await t.pump(const Duration(milliseconds: 500));
    }
  }

  testWidgets('elegir la tasa de México y luego el Nasdaq', (t) async {
    final market = await open(t);
    expect(find.text('Inflación Colombia'), findsOneWidget);
    await t.tap(find.byKey(const ValueKey('home-tile-1')));
    await settle(t);
    await t.tap(find.byKey(const ValueKey('tile-country-MX')));
    await settle(t);
    await t.tap(find.byKey(const ValueKey('tile-rate:MX')));
    await settle(t);
    expect(find.text('Tasa de interés México'), findsOneWidget);
    expect(find.text('Inflación Colombia'), findsNothing);
    final prefs = await SharedPreferences.getInstance();
    expect(prefs.getStringList('homeTiles'), ['BTC-USD', 'rate:MX']);

    // Elegir en la otra tarjeta lo que ya muestra esta las intercambia.
    await t.runAsync(() => market.setHomeTile(0, 'rate:MX', 'CO'));
    expect(market.homeTiles, ['rate:MX', 'BTC-USD']);

    await t.runAsync(() => market.setHomeTile(1, '^IXIC', 'CO'));
    await t.runAsync(market.tick);
    await settle(t);
    expect(find.text('Nasdaq'), findsOneWidget);
    expect(market.quotes['^IXIC'], isNotNull);

    // Lo elegido sigue ahí al volver a abrir la app.
    final again = MarketState(api: market.api);
    await again.init();
    expect(again.homeTiles, ['rate:MX', '^IXIC']);

    await t.tap(find.text('Tasa de interés México'));
    await settle(t);
    expect(find.byType(CountryDetailScreen), findsOneWidget);
    await t.pumpWidget(const SizedBox());
  });

  for (final (what, tap, title) in [
    ('el euro', 'EUR/USD', 'Euro / dólar'),
    ('una acción', 'AAPL', 'Apple'),
    ('Bitcoin', 'Bitcoin', 'Bitcoin'),
    ('el dólar', 'Dólar hoy', 'Dólar en Colombia'),
  ]) {
    testWidgets('tocar $what abre su detalle y vuelve a Inicio', (t) async {
      final market = await open(t);
      await t.tap(find.text(tap).first);
      await settle(t);
      expect(find.byType(StockDetailScreen), findsOneWidget);
      expect(
        find.descendant(
          of: find.byType(StockDetailScreen),
          matching: find.text(title),
        ),
        findsOneWidget,
      );
      expect(
        find.text('Añadir a mi lista').evaluate().length +
            find.text('En mi lista').evaluate().length,
        what == 'una acción' ? 1 : 0,
      );
      await t.tap(find.byType(BackButton));
      await settle(t);
      expect(find.byType(StockDetailScreen), findsNothing);
      expect(find.byType(HomeScreen), findsOneWidget);
      expect(find.text('Dólar hoy').hitTestable(), findsOneWidget);
      expect(market.detailSymbol, isNull);
      await t.pumpWidget(const SizedBox());
    });
  }
}
