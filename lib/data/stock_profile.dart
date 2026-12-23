import '../i18n.dart';
import 'market_api.dart';

/// Una cifra de los estados financieros, con la fecha de corte.
class Figure {
  final double value;
  final DateTime asOf;
  final String? currency;
  const Figure(this.value, this.asOf, [this.currency]);
}

class Dividend {
  /// Fecha ex-dividendo: quien compra desde ese día ya no recibe el pago.
  final DateTime date;
  final double amount;
  const Dividend(this.date, this.amount);
}

class StockNews {
  final String title, publisher;
  final Uri link;
  final DateTime time;
  const StockNews(this.title, this.publisher, this.link, this.time);
}

/// Ingresos, utilidades y número de acciones de una empresa.
///
/// Yahoo exige una clave de sesión para dar el valor de la empresa ya
/// calculado, así que aquí se calcula con las acciones en circulación.
class Fundamentals {
  /// Últimos 12 meses (o el último año si no hay dato de 12 meses).
  final Figure? revenue, netIncome;

  /// Utilidad neta por trimestre, del más viejo al más nuevo.
  final List<Figure> quarters;
  final Figure? pe, pb, equity, shares;
  const Fundamentals({
    this.revenue,
    this.netIncome,
    this.quarters = const [],
    this.pe,
    this.pb,
    this.equity,
    this.shares,
  });

  bool get isEmpty => revenue == null && netIncome == null && quarters.isEmpty;

  static const _types = [
    'trailingOperatingRevenue',
    'annualOperatingRevenue',
    'trailingNetIncome',
    'annualNetIncome',
    'quarterlyNetIncome',
    'quarterlyPeRatio',
    'quarterlyPbRatio',
    'quarterlyStockholdersEquity',
    'quarterlyOrdinarySharesNumber',
  ];

  factory Fundamentals.parse(Map<String, dynamic> j) {
    final series = <String, List<Figure>>{};
    for (final r
        in (((j['timeseries'] as Map?)?['result'] as List?) ?? const [])
            .whereType<Map>()) {
      for (final type in _types) {
        final rows = r[type];
        if (rows is! List) continue;
        series[type] = [
          for (final x in rows.whereType<Map>())
            if ((x['reportedValue'] as Map?)?['raw'] case final num v)
              if (DateTime.tryParse('${x['asOfDate']}') case final d?)
                Figure(v.toDouble(), d, x['currencyCode'] as String?),
        ]..sort((a, b) => a.asOf.compareTo(b.asOf));
      }
    }
    Figure? last(String t) => series[t]?.lastOrNull;

    /// El de 12 meses, salvo que el anual sea más reciente.
    Figure? recent(String name) {
      final a = last('trailing$name'), b = last('annual$name');
      if (a == null || b == null) return a ?? b;
      return b.asOf.isAfter(a.asOf) ? b : a;
    }

    return Fundamentals(
      revenue: recent('OperatingRevenue'),
      netIncome: recent('NetIncome'),
      quarters: series['quarterlyNetIncome'] ?? const [],
      pe: last('quarterlyPeRatio'),
      pb: last('quarterlyPbRatio'),
      equity: last('quarterlyStockholdersEquity'),
      shares: last('quarterlyOrdinarySharesNumber'),
    );
  }

  /// Los estados están en la misma moneda en que cotiza la acción. No es así
  /// en los ADR (Ecopetrol en Nueva York informa en pesos), donde además una
  /// unidad equivale a varias acciones: ahí no se calculan cifras por acción.
  bool sameCurrency(String? quoted) =>
      quoted != null && shares?.currency == quoted;

  /// Valor de la empresa: acciones en circulación por el precio de ahora.
  ///
  /// null si las acciones no corresponden a las que cotizan (Berkshire B se
  /// informa en acciones A; una división reciente). Se comprueba con el precio
  /// que sale del patrimonio y la relación precio/valor en libros.
  double? marketCap(double price, String? quoted) {
    final (s, b, e) = (shares, pb, equity);
    if (!sameCurrency(quoted) || s == null || b == null || e == null) {
      return null;
    }
    if (s.value <= 0 || b.asOf != e.asOf) return null;
    final implied = b.value * e.value / s.value;
    if (implied < price / 3 || implied > price * 3) return null;
    return s.value * price;
  }

  /// Cambio % de la utilidad del último trimestre frente al mismo de hace un
  /// año. null si falta alguno o si el de hace un año no fue ganancia.
  double? get quarterGrowth {
    final now = quarters.lastOrNull;
    if (now == null) return null;
    for (final q in quarters) {
      final days = now.asOf.difference(q.asOf).inDays;
      if (days >= 350 && days <= 380) {
        return q.value > 0 ? (now.value / q.value - 1) * 100 : null;
      }
    }
    return null;
  }
}

/// Datos de la empresa para el detalle de una acción. Todo sale de Yahoo
/// Finance sin clave.
extension StockProfileApi on MarketApi {
  Future<Fundamentals> fundamentals(String symbol) async {
    final to = clock().millisecondsSinceEpoch ~/ 1000;
    return Fundamentals.parse(
      await yahooJson(
        '/ws/fundamentals-timeseries/v1/finance/timeseries/$symbol',
        {
          'type': Fundamentals._types.join(','),
          'period1': '${to - 800 * 86400}',
          'period2': '$to',
        },
      ),
    );
  }

  /// Dividendos por acción de los últimos 5 años, del más nuevo al más viejo.
  Future<List<Dividend>> dividends(String symbol) async {
    final j = await yahooJson('/v8/finance/chart/$symbol', {
      'interval': '3mo',
      'range': '5y',
      'events': 'div',
    });
    final r = ((j['chart'] as Map)['result'] as List).first as Map;
    final d = (r['events'] as Map?)?['dividends'] as Map? ?? const {};
    return [
      for (final x in d.values.whereType<Map>())
        Dividend(
          DateTime.fromMillisecondsSinceEpoch(
            (x['date'] as num).toInt() * 1000,
          ),
          (x['amount'] as num).toDouble(),
        ),
    ]..sort((a, b) => b.date.compareTo(a.date));
  }

  /// Noticias que Yahoo relaciona con la acción, en el idioma de la app y, si
  /// no hay, en inglés. Si no hay con el símbolo se busca por el nombre: las
  /// de Ecopetrol en Colombia vienen con el símbolo de Nueva York.
  Future<List<StockNews>> news(String symbol, {String? name}) async {
    for (final lang in {isEn ? 'en-US' : 'es-US', 'en-US'}) {
      for (final q in {symbol, ?name}) {
        final j = await yahooJson('/v1/finance/search', {
          'q': q,
          'quotesCount': '8',
          'newsCount': '10',
          'lang': lang,
          'region': 'US',
        });
        // La misma empresa en otras bolsas.
        final same = {
          symbol,
          for (final x in ((j['quotes'] as List?) ?? const []).whereType<Map>())
            if (name != null && x['longname'] == name) x['symbol'],
        };
        final found = [
          for (final x in ((j['news'] as List?) ?? const []).whereType<Map>())
            if (((x['relatedTickers'] as List?) ?? const []).any(same.contains))
              if (Uri.tryParse('${x['link']}') case final link?
                  when link.isScheme('https'))
                StockNews(
                  '${x['title']}',
                  '${x['publisher'] ?? ''}',
                  link,
                  DateTime.fromMillisecondsSinceEpoch(
                    ((x['providerPublishTime'] as num?) ?? 0).toInt() * 1000,
                  ),
                ),
        ]..sort((a, b) => b.time.compareTo(a.time));
        if (found.isNotEmpty) return found.take(5).toList();
      }
    }
    return const [];
  }
}
