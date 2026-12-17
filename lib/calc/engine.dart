import 'dart:math' as math;

import '../i18n.dart';
import '../ui/format.dart';

/// Motor declarativo de calculadoras.
///
/// Cada calculadora se describe con sus entradas ([In]) y una función que
/// recibe los valores ([V]) y devuelve un [Out]. La pantalla genérica
/// (`calc_page.dart`) dibuja el formulario y el resultado, así que agregar una
/// calculadora nueva es solo agregar una definición al catálogo.

/// Categorías del catálogo, en el orden en que se muestran.
enum Cat {
  credito('Créditos y préstamos', 'Loans'),
  vivienda('Vivienda e hipoteca', 'Housing and mortgage'),
  auto('Vehículo', 'Vehicle'),
  ahorro('Ahorro e intereses', 'Savings and interest'),
  inversion('Inversión y bolsa', 'Investing and stocks'),
  bonos('Bonos y renta fija', 'Bonds and fixed income'),
  retiro('Jubilación y pensión', 'Retirement and pension'),
  personal('Finanzas personales', 'Personal finance'),
  deudas('Tarjetas y deudas', 'Cards and debt'),
  laboral('Salario y nómina', 'Salary and payroll'),
  impuestos('Impuestos', 'Taxes'),
  negocio('Negocio y ventas', 'Business and sales'),
  empresa('Empresas y proyectos', 'Companies and projects'),
  conversion('Tasas y conversiones', 'Rates and conversions'),
  economia('Inflación y economía', 'Inflation and economy'),
  cripto('Cripto y divisas', 'Crypto and currencies');

  final String _es, _en;
  String get label => tr(_es, _en);
  const Cat(this._es, this._en);
}

enum Kind { money, percent, number, integer, choice }

/// Una entrada del formulario.
class In {
  final String id;
  final String label;
  final Kind kind;
  final double value; // Valor inicial (índice para `choice`)
  final String? suffix;
  final List<String> options;
  final String? help;
  const In(
    this.id,
    this.label,
    this.kind,
    this.value, {
    this.suffix,
    this.options = const [],
    this.help,
  });
}

// Atajos para declarar entradas.
In money(String id, String label, double v, {String? help}) =>
    In(id, label, Kind.money, v, help: help);
In pct(String id, String label, double v, {String? help, String? suffix}) =>
    In(id, label, Kind.percent, v, suffix: suffix ?? '%', help: help);
In number(String id, String label, double v, {String? suffix, String? help}) =>
    In(id, label, Kind.number, v, suffix: suffix, help: help);
In int_(String id, String label, double v, {String? suffix, String? help}) =>
    In(id, label, Kind.integer, v, suffix: suffix, help: help);
In months(String id, String label, double v) =>
    In(id, label, Kind.integer, v, suffix: 'meses');
In years(String id, String label, double v) =>
    In(id, label, Kind.number, v, suffix: 'años');
In choice(String id, String label, List<String> options, {int initial = 0}) =>
    In(id, label, Kind.choice, initial.toDouble(), options: options);

/// Tipo de tasa, compartido por las calculadoras de crédito.
In rateType([int initial = 0]) => choice('tipo', 'Tipo de tasa', const [
  'E.A.',
  'Nominal anual',
], initial: initial);

/// Resultado de una calculadora.
class Out {
  final String label;
  final String value;
  final List<(String, String)> rows;
  final String? note;
  const Out(this.label, this.value, {this.rows = const [], this.note});
}

/// Valores escritos por el usuario, con ayudas de formato.
class V {
  final Map<String, double> _v;
  final String sym; // Símbolo de moneda ($, US$, €, R$...)
  const V(this._v, {this.sym = '\$'});

  double operator [](String id) => _v[id] ?? 0;
  int i(String id) => (_v[id] ?? 0).round();
  double r(String id) => (_v[id] ?? 0) / 100; // porcentaje como fracción

  /// Tasa mensual desde el campo de tasa anual [id], según el campo `tipo`.
  double monthly(String id, [String typeId = 'tipo']) =>
      i(typeId) == 0 ? eaToPeriodic(r(id), 12) : r(id) / 12;

  String m(double x) => _ok(x) ? fmtMoney(x, sym) : '—';
  String p(double frac, {int dec = 2}) =>
      _ok(frac) ? '${fmtNum(frac * 100, dec: dec)} %' : '—';
  String n(double x, {int dec = 2}) => _ok(x) ? fmtNum(x, dec: dec) : '—';
  String t(double months) => _ok(months) ? fmtTerm(months) : '—';
}

bool _ok(double x) => x.isFinite && !x.isNaN;

String fmtMoney(double x, String sym) =>
    '${x < 0 ? '-' : ''}$sym${fmtNum(x.abs(), dec: x.abs() >= 100 || x == 0 ? 0 : 2)}';

/// "3 años y 4 meses".
String fmtTerm(double months) {
  final m = months.ceil();
  final y = m ~/ 12, r = m % 12;
  if (y == 0) return '$r ${r == 1 ? 'mes' : 'meses'}';
  final ys = '$y ${y == 1 ? 'año' : 'años'}';
  return r == 0 ? ys : '$ys y $r ${r == 1 ? 'mes' : 'meses'}';
}

/// Fuente oficial de una cifra que depende del país.
class Source {
  final String name; // "DIAN, Resolución 000238 de 2025"
  final String date; // Fecha de la norma o de la consulta
  final String url;
  const Source(this.name, this.date, this.url);
}

/// Definición de una calculadora.
class Calc {
  final String id;
  final String title;
  final String subtitle;
  final Cat cat;
  final List<In> inputs;
  final Out Function(V v) compute;

  /// Países a los que aplica (vacío = todos).
  final Set<String> countries;
  final String keywords;
  final List<Source> sources;
  final String? note;

  const Calc(
    this.id,
    this.title,
    this.subtitle,
    this.cat,
    this.inputs,
    this.compute, {
    this.countries = const {},
    this.keywords = '',
    this.sources = const [],
    this.note,
  });

  Map<String, double> get defaults => {for (final f in inputs) f.id: f.value};

  /// Texto en el que se busca (sin tildes, en minúsculas).
  String get haystack => fold('$title $subtitle $keywords ${cat.label}');
}

/// Quita tildes y pasa a minúsculas para buscar.
String fold(String s) {
  const from = 'áéíóúüñàèìòùâêîôûãõç';
  const to = 'aeiouunaeiouaeiouaoc';
  final b = StringBuffer();
  for (final ch in s.toLowerCase().split('')) {
    final k = from.indexOf(ch);
    b.write(k >= 0 ? to[k] : ch);
  }
  return b.toString();
}

// ───────────────────────── Matemática financiera ─────────────────────────

double pw(num a, num b) => math.pow(a, b).toDouble();

/// Tasa efectiva anual → tasa por periodo (n periodos al año).
double eaToPeriodic(double ea, num n) => pw(1 + ea, 1 / n) - 1;

/// Tasa por periodo → efectiva anual.
double periodicToEa(double i, num n) => pw(1 + i, n) - 1;

/// Cuota fija (sistema francés). [i] tasa por periodo, [n] periodos.
double pmt(double i, num n, double pv, [double fv = 0]) {
  if (n <= 0) return 0;
  if (i == 0) return (pv + fv) / n;
  final g = pw(1 + i, n);
  return (pv * g + fv) * i / (g - 1);
}

/// Valor futuro de un capital y aportes iguales al final de cada periodo.
double fv(double i, num n, double payment, [double pv = 0]) {
  final g = pw(1 + i, n);
  final ann = i == 0 ? payment * n : payment * (g - 1) / i;
  return pv * g + ann;
}

/// Valor presente de una renta de [n] pagos iguales.
double pvAnnuity(double i, num n, double payment) =>
    i == 0 ? payment * n : payment * (1 - pw(1 + i, -n)) / i;

/// Número de periodos para pagar [pv] con cuota [payment]. Infinito si no
/// alcanza a cubrir los intereses.
double nper(double i, double payment, double pv) {
  if (payment <= 0) return double.infinity;
  if (i == 0) return pv / payment;
  if (payment <= pv * i) return double.infinity;
  return -math.log(1 - pv * i / payment) / math.log(1 + i);
}

/// Periodos para que [pv] con aportes [payment] llegue a [target].
double nperSave(double i, double payment, double pv, double target) {
  if (target <= pv) return 0;
  if (i == 0) return payment <= 0 ? double.infinity : (target - pv) / payment;
  final a = target * i + payment, b = pv * i + payment;
  if (b <= 0) return double.infinity;
  return math.log(a / b) / math.log(1 + i);
}

/// Tasa por periodo de una cuota (bisección). Devuelve NaN si no converge.
double rate(num n, double payment, double pv, [double fvTarget = 0]) {
  double f(double i) => fv(i, n, -payment, pv) - fvTarget;
  return _bisect(f, -0.99, 10);
}

/// Tasa interna de retorno por periodo de una serie de flujos.
double irr(List<double> flows) => _bisect((r) => npv(r, flows), -0.99, 10);

/// Valor presente neto; flows[0] ocurre hoy.
double npv(double r, List<double> flows) {
  var s = 0.0;
  for (var t = 0; t < flows.length; t++) {
    s += flows[t] / pw(1 + r, t);
  }
  return s;
}

double _bisect(double Function(double) f, double lo, double hi) {
  var flo = f(lo), fhi = f(hi);
  if (!flo.isFinite || !fhi.isFinite || flo * fhi > 0) {
    // Busca un tramo con cambio de signo.
    const grid = [-0.9, -0.5, -0.2, 0.0, 0.0001, 0.01, 0.05, 0.1, 0.3, 1, 3];
    var found = false;
    for (var k = 0; k < grid.length - 1; k++) {
      final a = grid[k].toDouble(), b = grid[k + 1].toDouble();
      final fa = f(a), fb = f(b);
      if (fa.isFinite && fb.isFinite && fa * fb <= 0) {
        lo = a;
        hi = b;
        flo = fa;
        found = true;
        break;
      }
    }
    if (!found) return double.nan;
  }
  for (var k = 0; k < 200; k++) {
    final mid = (lo + hi) / 2;
    final fm = f(mid);
    if (fm.abs() < 1e-10) return mid;
    if ((flo < 0) == (fm < 0)) {
      lo = mid;
      flo = fm;
    } else {
      hi = mid;
    }
  }
  return (lo + hi) / 2;
}

/// Impuesto con una tabla progresiva: lista de (desde, tasa marginal).
double progressive(double base, List<(double, double)> brackets) {
  var tax = 0.0;
  for (var k = 0; k < brackets.length; k++) {
    final (from, r) = brackets[k];
    final to = k + 1 < brackets.length ? brackets[k + 1].$1 : double.infinity;
    if (base <= from) break;
    tax += (math.min(base, to) - from) * r;
  }
  return tax;
}

/// Tasa marginal que aplica a [base] en una tabla progresiva.
double marginal(double base, List<(double, double)> brackets) {
  var r = 0.0;
  for (final (from, rate) in brackets) {
    if (base > from) r = rate;
  }
  return r;
}

/// Saldo pendiente después de [k] cuotas.
double balanceAfter(double i, num n, double pv, num k) {
  final c = pmt(i, n, pv);
  return pv * pw(1 + i, k) - (i == 0 ? c * k : c * (pw(1 + i, k) - 1) / i);
}

/// Distribución normal acumulada (para Black-Scholes).
double normCdf(double x) {
  // Abramowitz y Stegun 7.1.26.
  final t = 1 / (1 + 0.2316419 * x.abs());
  final d = 0.3989423 * math.exp(-x * x / 2);
  final p =
      d *
      t *
      (0.3193815 +
          t * (-0.3565638 + t * (1.781478 + t * (-1.821256 + t * 1.330274))));
  return x >= 0 ? 1 - p : p;
}

/// 0.255 → "25,5"; 0.19 → "19".
String pctLabel(double frac) {
  final x = (frac * 1000).round() / 10;
  return x == x.roundToDouble() ? '${x.round()}' : fmtNum(x, dec: 1);
}
