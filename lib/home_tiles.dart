import 'data/countries.dart';
import 'i18n.dart';
import 'models.dart';

/// Dato de un país que se puede poner en una tarjeta de Inicio.
enum CountryMetric {
  cpi('Inflación anual', 'Annual inflation'),
  mom('Inflación mensual', 'Monthly inflation'),
  rate('Tasa de interés', 'Interest rate');

  final String _es, _en;
  const CountryMetric(this._es, this._en);
  String get label => tr(_es, _en);

  double? valueFrom(CountrySnapshot? s) => switch (this) {
    cpi => s?.lastYoY?.value,
    mom => s?.lastMoM?.value,
    rate => s?.currentRate?.value,
  };
}

/// Lo que muestra una tarjeta de Inicio: un dato de un país ("cpi:CO") o un
/// precio del mercado (su símbolo, "BTC-USD", "^IXIC", "AAPL").
class HomeTile {
  final CountryMetric? metric;

  /// Código del país, o null para seguir al país favorito.
  final String? country;
  final String? symbol;
  const HomeTile._({this.metric, this.country, this.symbol});

  static String keyFor(CountryMetric m, String country) => '${m.name}:$country';

  /// Entiende una clave guardada; null si ya no es válida.
  static HomeTile? parse(String key) {
    final i = key.indexOf(':');
    if (i < 0) return key.isEmpty ? null : HomeTile._(symbol: key);
    final m = CountryMetric.values.asNameMap()[key.substring(0, i)];
    final code = key.substring(i + 1);
    if (m == null) return null;
    if (code == '*') return HomeTile._(metric: m);
    if (!countries.any((c) => c.code == code)) return null;
    return HomeTile._(metric: m, country: code);
  }

  /// Clave con el país ya resuelto, para comparar dos tarjetas.
  static String resolve(String key, String favorite) =>
      key.endsWith(':*') ? '${key.substring(0, key.length - 1)}$favorite' : key;
}

/// Al instalar: Bitcoin y la inflación del país favorito.
const defaultHomeTiles = ['BTC-USD', 'cpi:*'];
