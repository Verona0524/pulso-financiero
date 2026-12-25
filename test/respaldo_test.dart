import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:pulso_financiero/app_state.dart';
import 'package:pulso_financiero/data/bis_api.dart';
import 'package:pulso_financiero/data/countries.dart';
import 'package:pulso_financiero/data/official_api.dart';
import 'package:pulso_financiero/data/repository.dart';
import 'package:pulso_financiero/models.dart';
import 'package:shared_preferences/shared_preferences.dart';

const sinEspera = [Duration.zero, Duration.zero];
const csvOk = 'TIME_PERIOD,OBS_VALUE\n2026-10,100\n2026-11,101\n';

OfficialApi sinOficial() =>
    OfficialApi(MockClient((_) async => http.Response('', 503)));

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUp(() => SharedPreferences.setMockInitialValues({}));

  test(
    'primera vez con el BIS caído: muestra el respaldo con su fecha',
    () async {
      var n = 0;
      final s = AppState(
        DataRepository(
          BisApi(
            MockClient((_) async {
              n++;
              return http.Response('<html>', 503);
            }),
            sinEspera,
          ),
          sinOficial(),
        ),
      );
      await s.init();
      expect(s.data.length, countries.length);
      for (final c in countries) {
        final d = s.data[c.code]!;
        expect(d.lastYoY, isNotNull, reason: c.code);
        expect(d.lastMoM, isNotNull, reason: c.code);
        expect(d.currentRate, isNotNull, reason: c.code);
        expect(d.rateChanges, isNotEmpty, reason: c.code);
      }
      expect(s.data['CO']!.lastYoY!.value, 6.62); // Comunicado del DANE
      expect(s.dataDate!.year, 2026);
      expect(s.errors, isNotEmpty);
      expect(s.errorNote, isNot(contains('503')));
      expect(s.errorNote, isNot(contains('BIS')));
      expect(n, lessThanOrEqualTo(12)); // Da por caído el BIS y no insiste
    },
  );

  test('Inicio solo avisa si faltan datos o están viejos', () async {
    final s = AppState();
    CountrySnapshot snap(Country c, int days) => CountrySnapshot(
      country: c,
      policyRate: const [],
      latestPolicyRate: null,
      inflationYoY: const [],
      inflationMoM: const [],
      rateChanges: const [],
      inflationSource: 'BIS',
      fetchedAt: DateTime.now().subtract(Duration(days: days)),
    );
    s.errors = ['BIS respondió 503'];
    expect(s.homeNotice, isTrue); // Sin ningún dato
    s.data = {for (final c in countries) c.code: snap(c, 3)};
    expect(s.homeNotice, isFalse);
    s.data['MX'] = snap(countryByCode('MX'), 8);
    expect(s.homeNotice, isTrue);
    s.data.remove('MX');
    expect(s.homeNotice, isTrue); // Falta un país
    s.data['MX'] = snap(countryByCode('MX'), 0);
    s.errors = [];
    expect(s.homeNotice, isFalse);
  });

  test('una descarga que falló se vuelve a intentar sin insistir', () async {
    var n = 0;
    final s = AppState(
      DataRepository(
        BisApi(
          MockClient((_) async {
            n++;
            return http.Response('', 503);
          }),
          sinEspera,
        ),
        sinOficial(),
      ),
    );
    await s.refreshIfNeeded(); // Sin datos: los pide
    expect(n, greaterThan(0));
    final antes = n;
    await s.refreshIfNeeded(); // Falló hace un momento: espera
    expect(n, antes);
  });

  test('un fallo pasajero se resuelve reintentando', () async {
    var n = 0;
    final api = BisApi(
      MockClient(
        (_) async =>
            ++n < 3 ? http.Response('', 503) : http.Response(csvOk, 200),
      ),
      sinEspera,
    );
    expect((await api.inflationYoY('MX')).length, 2);
    expect(n, 3);
  });

  test('nunca hay más consultas a la vez que el máximo', () async {
    var now = 0, top = 0;
    final api = BisApi(
      MockClient((_) async {
        if (++now > top) top = now;
        await Future<void>.delayed(const Duration(milliseconds: 5));
        now--;
        return http.Response(csvOk, 200);
      }),
      sinEspera,
    );
    await Future.wait([for (var i = 0; i < 20; i++) api.cpiIndex('MX')]);
    expect(top, BisApi.maxParallel);
  });

  test('si falla una sola serie, conserva la anterior y su fecha', () async {
    final repo = DataRepository(
      BisApi(
        MockClient(
          (r) async => r.url.path.contains('M.MX.628')
              ? http.Response('', 503)
              : http.Response(csvOk, 200),
        ),
        sinEspera,
      ),
      sinOficial(),
    );
    final antes = await repo.loadCached();
    final (data, errors) = await repo.refreshAll(antes);
    expect(errors.length, 1);
    expect(data['MX']!.fetchedAt, antes['MX']!.fetchedAt);
    expect(data['MX']!.inflationMoM.length, antes['MX']!.inflationMoM.length);
    expect(data['CL']!.fetchedAt.isAfter(antes['CL']!.fetchedAt), isTrue);
  });
}
