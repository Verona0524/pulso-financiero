import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:pulso_financiero/data/bis_prices.dart';
import 'package:pulso_financiero/data/countries.dart';
import 'package:pulso_financiero/data/official_api.dart';
import 'package:pulso_financiero/data/periods.dart';
import 'package:pulso_financiero/data/rates_api.dart';
import 'package:pulso_financiero/data/repository.dart';
import 'package:pulso_financiero/data/sdmx.dart';
import 'package:pulso_financiero/models.dart';

/// Todas las fuentes atendidas por el mismo cliente, sin esperas.
DataRepository repoWith(http.Client client, {DateTime Function()? clock}) =>
    DataRepository(
      rates: RatesApi(client, Duration.zero),
      official: OfficialApi(client, Duration.zero),
      prices: BisPrices(client, Duration.zero),
      clock: clock ?? DateTime.now,
    );

/// Las fuentes contestan con un error.
http.Client down() => MockClient((_) async => http.Response('<html>', 503));

/// No hay internet: ninguna petición sale.
http.Client noInternet() =>
    MockClient((_) async => throw http.ClientException('Failed host lookup'));

typedef CountrySeries = ({
  List<Observation> monthly,
  List<Observation> daily,
  List<Observation> yoy,
  List<Observation> index,
});

/// Repositorio con datos de ejemplo recién guardados: no consulta nada.
class FakeRepo extends DataRepository {
  final CountrySeries Function(String code) series;
  FakeRepo(this.series);

  @override
  Future<Map<String, CountrySnapshot>> loadCached() async => {
    for (final c in countries)
      c.code: () {
        final s = series(c.code);
        return DataRepository.withReleases(
          CountrySnapshot(
            country: c,
            policyRate: s.monthly,
            latestPolicyRate: s.daily.last,
            inflationYoY: s.yoy,
            inflationMoM: monthOverMonth(s.index),
            rateChanges: rateChangesFrom(s.daily),
            inflationSource: 'BIS',
            fetchedAt: DateTime.now(),
          ),
        );
      }(),
  };
}
