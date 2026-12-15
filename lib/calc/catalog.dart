import 'catalog_credito.dart';
import 'catalog_inversion.dart';
import 'catalog_paises.dart';
import 'catalog_personal.dart';
import 'engine.dart';

export 'engine.dart';

/// Todas las calculadoras del motor genérico.
final List<Calc> allCalcs = [
  ...creditoCalcs,
  ...inversionCalcs,
  ...personalCalcs,
  ...paisesCalcs,
];

/// Código de la moneda de cada país.
const currencyCode = {
  'CO': 'COP',
  'US': 'USD',
  'XM': 'EUR',
  'MX': 'MXN',
  'BR': 'BRL',
  'CL': 'CLP',
  'PE': 'PEN',
};

/// Moneda por país del catálogo.
const currencySymbol = {
  'CO': '\$',
  'US': 'US\$',
  'XM': '€',
  'MX': '\$',
  'BR': 'R\$',
  'CL': '\$',
  'PE': 'S/ ',
};

/// Los valores iniciales de las calculadoras generales están pensados en
/// dólares; se multiplican por este factor para que tengan sentido en cada
/// moneda (10.000 → \$10.000.000 en Colombia).
const currencyScale = {
  'CO': 1000.0,
  'US': 1.0,
  'XM': 1.0,
  'MX': 20.0,
  'BR': 5.0,
  'CL': 1000.0,
  'PE': 4.0,
};

/// Busca calculadoras por texto, país y categoría. Con texto, ordena por
/// relevancia: primero las que lo tienen en el título.
List<Calc> searchCalcs(String query, {String? country, Cat? cat}) {
  final words = fold(query)
      .split(RegExp(r'\s+'))
      .where((w) => w.isNotEmpty)
      .toList();
  final found = [
    for (final c in allCalcs)
      if ((cat == null || c.cat == cat) &&
          (country == null ||
              c.countries.isEmpty ||
              c.countries.contains(country)) &&
          words.every(c.haystack.contains))
        c,
  ];
  if (words.isEmpty) return found;
  double score(Calc c) {
    final title = fold(c.title), sub = fold(c.subtitle);
    var s = 0.0;
    for (final w in words) {
      if (RegExp('(^|[^a-z])${RegExp.escape(w)}([^a-z]|\$)').hasMatch(title)) {
        s += 4;
      } else if (RegExp('(^|[^a-z])${RegExp.escape(w)}').hasMatch(title)) {
        s += 3;
      } else if (title.contains(w)) {
        s += 2;
      } else if (sub.contains(w)) {
        s += 1;
      }
    }
    return s;
  }

  final scores = {for (final c in found) c: score(c)};
  return found..sort((a, b) => scores[b]!.compareTo(scores[a]!));
}
