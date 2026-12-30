import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:pulso_financiero/data/market_api.dart';
import 'package:pulso_financiero/market_state.dart';
import 'package:pulso_financiero/screens/markets_screen.dart';
import 'package:pulso_financiero/screens/stock_detail_screen.dart';
import 'package:pulso_financiero/ui/format.dart';
import 'package:pulso_financiero/ui/theme.dart';

final _open = DateTime.utc(2026, 12, 22, 14, 30);
final _close = DateTime.utc(2026, 12, 22, 21);

http.Client yahoo() => MockClient((req) async {
  if (req.url.path == '/v1/finance/search') {
    return http.Response.bytes(
      utf8.encode(
        jsonEncode({
          'quotes': [
            {
              'symbol': 'EC',
              'longname': 'Ecopetrol S.A.',
              'exchDisp': 'NYSE',
              'quoteType': 'EQUITY',
            },
            {
              'symbol': 'ECOPETROL.CL',
              'longname': 'Ecopetrol S.A.',
              'exchDisp': 'Colombia',
              'quoteType': 'EQUITY',
            },
            {'symbol': 'ECO=F', 'shortname': 'x', 'quoteType': 'FUTURE'},
          ],
        }),
      ),
      200,
    );
  }
  if (req.url.path == '/v8/finance/chart/ECOPETROL.CL') {
    return http.Response(
      jsonEncode({
        'chart': {
          'result': [
            {
              'meta': {
                'regularMarketPrice': 2150.0,
                'chartPreviousClose': 2100.0,
                'currency': 'COP',
                'longName': 'Ecopetrol S.A.',
                'fullExchangeName': 'Colombia',
                'exchangeTimezoneName': 'America/New_York',
                'regularMarketDayHigh': 2160.0,
                'regularMarketDayLow': 2095.0,
                'regularMarketVolume': 1234567,
                'currentTradingPeriod': {
                  'regular': {
                    'start': _open.millisecondsSinceEpoch ~/ 1000,
                    'end': _close.millisecondsSinceEpoch ~/ 1000,
                  },
                },
              },
              'indicators': {
                'quote': [
                  {
                    'close': [2100, 2150],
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
  return http.Response('', 404);
});

Future<MarketState> market(List<String> stocks) async {
  SharedPreferences.setMockInitialValues({'stocks': stocks});
  final m = MarketState(api: MarketApi(yahoo()));
  await m.init();
  return m;
}

Future<void> openPicker(WidgetTester tester, MarketState m) async {
  await tester.pumpWidget(
    MaterialApp(
      theme: buildTheme(Brightness.light),
      home: MarketsScreen(market: m),
    ),
  );
  await tester.tap(find.text('Acciones'));
  await tester.pump(const Duration(milliseconds: 500));
  await tester.tap(find.byKey(const ValueKey('add-stock')));
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 500));
}

void main() {
  test('cotización de fuera de EE. UU.: moneda, nombre y sesión', () async {
    final q = await MarketApi(yahoo()).stock('ECOPETROL.CL');
    expect(stockMoney(q.price, q.currency), 'COP 2.150,00');
    expect(q.name, 'Ecopetrol S.A.');
    expect(q.volume, 1234567);
    expect(
      stockMarketStatus(q, _open.add(const Duration(hours: 1))),
      'Mercado abierto · Colombia',
    );
    expect(stockMarketStatus(q, _close), 'Mercado cerrado · Colombia');
    expect(stockMoney(11.42), 'US\$11,42');
  });

  test('encuentra por el nombre común lo que Yahoo no encuentra', () {
    expect(knownStocks('bancolombia').map((r) => r.symbol), [
      'CIB',
      'CIBEST.CL',
    ]);
    expect(knownStocks('Grupo Sura').single.symbol, 'GRUPOSURA.CL');
    expect(knownStocks('exito').single.symbol, 'EXITO.CL');
  });

  test('máximo 10 acciones; una lista más larga no se recorta', () async {
    final m = await market([for (var i = 0; i < 9; i++) 'S$i']);
    expect(await m.addSymbol('S9'), isNull);
    expect(await m.addSymbol('S10'), contains('10 acciones'));
    expect(m.symbols.length, 10);

    final old = await market([for (var i = 0; i < 14; i++) 'S$i']);
    expect(old.symbols.length, 14);
    expect(await old.addSymbol('X'), isNotNull);
  });

  test('una acción agregada durante una consulta se pide enseguida', () async {
    final m = await market([]);
    final running = m.tick();
    await m.addSymbol('ECOPETROL.CL');
    await running;
    expect(m.quotes['ECOPETROL.CL']?.price, 2150);
  });

  testWidgets('el + busca, agrega y quita sin cerrar el buscador', (
    tester,
  ) async {
    final m = await market(['AAPL']);
    await openPicker(tester, m);
    expect(find.textContaining('1 de 10'), findsOneWidget);

    await tester.enterText(find.byType(TextField), 'ecopetrol');
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));
    await tester.pump();
    expect(find.text('Ecopetrol S.A. · Colombia'), findsOneWidget);
    expect(find.text('ECO=F'), findsNothing);

    final row = find.byKey(const ValueKey('match-ECOPETROL.CL'));
    await tester.tap(row);
    await tester.pump(const Duration(milliseconds: 100));
    expect(m.symbols, ['AAPL', 'ECOPETROL.CL']);
    expect(find.textContaining('2 de 10'), findsOneWidget);
    // Sigue en el buscador, con los mismos resultados.
    expect(row, findsOneWidget);

    await tester.tap(row);
    await tester.pump(const Duration(milliseconds: 100));
    expect(m.symbols, ['AAPL']);
  });

  testWidgets('con 10 acciones avisa y no agrega más', (tester) async {
    final m = await market([for (var i = 0; i < 10; i++) 'S$i']);
    await openPicker(tester, m);
    expect(find.textContaining('Tu lista está completa'), findsOneWidget);
    await tester.drag(find.byType(ListView).last, const Offset(0, -500));
    await tester.pump(const Duration(milliseconds: 500));
    await tester.tap(find.byKey(const ValueKey('match-AAPL')));
    await tester.pump(const Duration(milliseconds: 500));
    expect(m.symbols.length, 10);
    expect(find.byType(SnackBar), findsOneWidget);
  });
}
