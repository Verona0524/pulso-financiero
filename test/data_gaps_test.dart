import 'package:flutter/services.dart' show FontLoader, rootBundle;
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:material_ui/material_ui.dart';
import 'package:pulso_financiero/app_state.dart';
import 'package:pulso_financiero/data/bis_api.dart';
import 'package:pulso_financiero/data/countries.dart';
import 'package:pulso_financiero/data/data_gaps.dart';
import 'package:pulso_financiero/data/official_api.dart';
import 'package:pulso_financiero/data/periods.dart';
import 'package:pulso_financiero/data/repository.dart';
import 'package:pulso_financiero/models.dart';
import 'package:pulso_financiero/screens/country_detail_screen.dart';
import 'package:pulso_financiero/ui/theme.dart';
import 'package:shared_preferences/shared_preferences.dart';

DataRepository sinRed() => DataRepository(
  BisApi(MockClient((_) async => http.Response('', 503)), const []),
  OfficialApi(MockClient((_) async => http.Response('', 503))),
);

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  // Con la fuente de prueba, más ancha, las filas no caben.
  setUpAll(() async {
    final inter = FontLoader('Inter');
    for (final w in ['Light', 'Regular', 'Medium', 'SemiBold', 'Bold']) {
      inter.addFont(rootBundle.load('assets/fonts/Inter-$w.ttf'));
    }
    await inter.load();
  });
  setUp(() => SharedPreferences.setMockInitialValues({}));

  test('los únicos meses que faltan son los que no se publicaron', () async {
    final data = await sinRed().loadCached();
    for (final c in countries) {
      final s = data[c.code]!;
      void check(List<Observation> l, bool Function(String, int, int) known) {
        for (
          var d = l.first.date;
          d.isBefore(l.last.date);
          d = DateTime(d.year, d.month + 1)
        ) {
          expect(
            valueAt(l, d.year, d.month) == null,
            known(c.code, d.year, d.month),
            reason: '${c.code} $d',
          );
        }
      }

      check(s.inflationYoY, lacksAnnual);
      check(s.inflationMoM, isUnpublished);
    }
  });

  test('BLS sin octubre de 2025: no inventa ese mes ni su anual', () {
    final o = parseBls(
      '{"Results":{"series":[{"data":['
      '{"year":"2026","period":"M11","value":"103"},'
      '{"year":"2026","period":"M10","value":"102"},'
      '{"year":"2026","period":"M09","value":"101"},'
      '{"year":"2025","period":"M11","value":"100"},'
      '{"year":"2025","period":"M10","value":"-"},'
      '{"year":"2025","period":"M09","value":"99"}]}]}}',
    );
    expect(valueAt(o.mom, 2025, 10), isNull);
    expect(valueAt(o.mom, 2025, 11), isNull);
    expect(valueAt(o.yoy, 2026, 10), isNull);
    expect(valueAt(o.mom, 2026, 10)!.value, 0.99);
    expect(valueAt(o.yoy, 2026, 11)!.value, 3);
  });

  test('el acumulado incluye el hueco solo si el mes siguiente lo cubre', () {
    final mom = [
      for (var m = 1; m <= 11; m++)
        if (m != 10) Observation(DateTime(2025, m), 1),
    ];
    bool covered(int m) => isUnpublished('US', 2025, m);
    expect(yearToDate(mom, 2025, 11), isNull);
    expect(yearToDate(mom, 2025, 10, covered: covered), isNull);
    expect(yearToDate(mom, 2025, 11, covered: covered), closeTo(10.46, 0.01));
  });

  testWidgets('el detalle de EE. UU. explica octubre de 2026 y de 2025', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(390, 2600);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.runAsync(
      () => rootBundle.loadString('assets/respaldo/paises.json'),
    );
    final state = AppState(sinRed());
    await tester.runAsync(state.init);
    await tester.pumpWidget(
      MaterialApp(
        theme: buildTheme(Brightness.light),
        home: CountryDetailScreen(state: state, country: countryByCode('US')),
      ),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.text('2026'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Oct').last);
    await tester.pumpAndSettle();
    expect(
      find.textContaining('No hay inflación anual de octubre 2026'),
      findsWidgets,
    );

    await tester.tap(find.text('2025'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Oct').last);
    await tester.pumpAndSettle();
    expect(
      find.textContaining('no publicó la inflación de octubre 2025'),
      findsWidgets,
    );

    await tester.tap(find.text('Año completo'));
    await tester.pumpAndSettle();
    expect(find.text('No publicado'), findsNWidgets(2));
  });
}
