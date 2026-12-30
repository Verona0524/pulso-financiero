import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:pulso_financiero/app_state.dart';
import 'package:pulso_financiero/data/countries.dart';
import 'package:pulso_financiero/data/periods.dart';
import 'package:pulso_financiero/models.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'fakes.dart';
import 'sources_test.dart' show liveAnswer;

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUp(() => SharedPreferences.setMockInitialValues({}));
  final hoy = DateTime(2026, 12, 30, 9);
  AppState app(http.Client c) => AppState(repoWith(c, clock: () => hoy));

  test(
    'sin internet: dice que no hay internet y muestra el respaldo',
    () async {
      final s = app(noInternet());
      await s.init();
      for (final c in countries) {
        final d = s.data[c.code]!;
        expect(d.lastYoY, isNotNull, reason: c.code);
        expect(d.lastMoM, isNotNull, reason: c.code);
        expect(d.currentRate, isNotNull, reason: c.code);
        expect(d.rateChanges, isNotEmpty, reason: c.code);
      }
      expect(s.data['CO']!.lastYoY!.value, 6.62); // Comunicado del DANE
      expect(s.offline, isTrue);
      expect(s.errorTitle, 'Sin conexión a internet');
      expect(s.errorNote, contains('de 2026'));
    },
  );

  test('fuentes caídas con internet: nunca habla de conexión', () async {
    final s = app(down());
    await s.init();
    expect(s.offline, isFalse);
    expect(s.errorTitle, 'Algunas fuentes no responden');
    expect(s.errorTitle + s.errorNote, isNot(contains('onexión')));
    expect(s.errorNote, 'Ves los datos guardados del 22 de diciembre de 2026.');
  });

  test('la API vieja del BIS ya no se consulta', () async {
    final hosts = <String>{};
    final s = app(
      MockClient((r) async {
        hosts.add(r.url.host);
        return liveAnswer(r);
      }),
    );
    await s.init();
    expect(hosts, isNot(contains('stats.bis.org')));
    expect(s.errors, isEmpty);
    expect(s.data.values.every((d) => d.fetchedAt == hoy), isTrue);
  });

  test('si cae una sola fuente, la nombra y lo demás se actualiza', () async {
    final s = app(
      MockClient(
        (r) async => r.url.host == 'totoro.banrep.gov.co'
            ? http.Response('', 503)
            : liveAnswer(r),
      ),
    );
    await s.init();
    expect(s.offline, isFalse);
    expect(s.errorTitle, 'Una fuente no responde');
    expect(
      s.errorNote,
      'Banco de la República. Último dato: 21 de diciembre. '
      'Lo demás está al día.',
    );
    expect(s.data['CO']!.currentRate!.value, 12.5);
    expect(s.data['XM']!.currentRate!.value, 2.75);
    expect(s.data['XM']!.fetchedAt, hoy);
  });

  test('las tasas nuevas se suman al historial guardado', () {
    final prev = CountrySnapshot(
      country: countryByCode('XM'),
      policyRate: [Observation(DateTime(2026, 10), 2.5)],
      latestPolicyRate: Observation(DateTime(2026, 11, 28), 2.5),
      inflationYoY: const [],
      inflationMoM: const [],
      rateChanges: [Observation(DateTime(2026, 9, 16), 2.5)],
      fetchedAt: DateTime(2026, 11, 28),
    );
    final daily = [
      Observation(DateTime(2026, 11, 27), 2.5),
      Observation(DateTime(2026, 11, 30), 2.5),
      Observation(DateTime(2026, 12, 22), 2.5),
      Observation(DateTime(2026, 12, 23), 2.75),
      Observation(DateTime(2027, 1, 4), 2.75),
    ];
    final r = mergeRates(prev, daily, DateTime(2027, 1, 4));
    expect(r.latest!.date, DateTime(2027, 1, 4));
    expect(r.changes.length, 2);
    expect(r.changes.last.date, DateTime(2026, 12, 23));
    expect(r.monthly.map((o) => (o.date, o.value)), [
      (DateTime(2026, 10), 2.5),
      (DateTime(2026, 11), 2.5),
      (DateTime(2026, 12), 2.75), // Enero sigue abierto
    ]);
    // Repetir la misma respuesta no agrega nada.
    final again = mergeRates(
      CountrySnapshot(
        country: prev.country,
        policyRate: r.monthly,
        latestPolicyRate: r.latest,
        inflationYoY: const [],
        inflationMoM: const [],
        rateChanges: r.changes,
        fetchedAt: DateTime(2027, 1, 4),
      ),
      daily,
      DateTime(2027, 1, 4),
    );
    expect(again.changes.length, 2);
    expect(again.monthly.length, 3);
  });
}
