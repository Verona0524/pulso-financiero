import 'dart:convert';

import 'package:http/http.dart' as http;

import '../i18n.dart';

/// Una cotización en un momento dado.
class Quote {
  final String symbol;
  final double price;
  final double? changePct; // Variación % del día (si la fuente la da)
  final double? prevClose;
  final DateTime time;

  /// Precios del día (cada 5 minutos) para la mini-gráfica, si la fuente
  /// los da.
  final List<double> intraday;

  /// Solo acciones: nombre, moneda y bolsa donde cotiza, y datos del día.
  final String? name, currency, exchange;
  final double? dayHigh, dayLow, yearHigh, yearLow, volume;

  /// Sesión de hoy en su bolsa. null si la fuente no la da.
  final DateTime? opens, closes;

  /// Cotiza en Nueva York (horario conocido por [marketStatus]).
  final bool newYork;

  /// De dónde salió el precio (ej. "Yahoo Finance"), si hace falta decirlo.
  final String source;
  const Quote(
    this.symbol,
    this.price,
    this.time, {
    this.changePct,
    this.prevClose,
    this.intraday = const [],
    this.name,
    this.currency,
    this.exchange,
    this.dayHigh,
    this.dayLow,
    this.yearHigh,
    this.yearLow,
    this.volume,
    this.opens,
    this.closes,
    this.newYork = true,
    this.source = '',
  });
}

/// Un precio de cierre en una hora dada (gráficas por hora).
class PricePoint {
  final DateTime time;
  final double price;
  const PricePoint(this.time, this.price);
}

class MarketException implements Exception {
  final String message;
  MarketException(this.message);
  @override
  String toString() => message;
}

/// Fuentes de precios en vivo.
///  - Coinbase (sin clave): Bitcoin en USD, forex y USD/COP de respaldo.
///    https://docs.cdp.coinbase.com/coinbase-app/track-apis/prices
///  - Yahoo Finance (sin clave): USD/COP, acciones de cualquier bolsa y buscador. No es una
///    API oficial: puede limitar consultas o cambiar sin aviso.
///  - datos.gov.co (sin clave): TRM oficial del día (Superfinanciera).
///  - Históricos por hora (sin clave): velas de 1 hora de Coinbase Exchange
///    para Bitcoin y el gráfico de Yahoo Finance para USD/COP.
class MarketApi {
  final http.Client _client;

  /// Reloj para la hora de las cotizaciones (fijo en las pruebas).
  final DateTime Function() clock;
  MarketApi([http.Client? client, DateTime Function()? clock])
    : _client = client ?? http.Client(),
      clock = clock ?? DateTime.now;

  Future<Map<String, dynamic>> _getJson(Uri uri) async {
    final res = await _client.get(uri).timeout(const Duration(seconds: 8));
    if (res.statusCode == 401 || res.statusCode == 403) {
      throw MarketException('Clave no válida o sin permiso (${uri.host})');
    }
    if (res.statusCode == 429) {
      throw MarketException('Límite de consultas alcanzado (${uri.host})');
    }
    if (res.statusCode != 200) {
      throw MarketException('${uri.host} respondió ${res.statusCode}');
    }
    final body = jsonDecode(res.body);
    if (body is Map<String, dynamic>) return body;
    if (body is List && body.isNotEmpty && body.first is Map<String, dynamic>) {
      return body.first as Map<String, dynamic>;
    }
    throw MarketException('Respuesta inesperada de ${uri.host}');
  }

  Future<Quote> bitcoinUsd() async {
    final j = await _getJson(
      Uri.parse('https://api.coinbase.com/v2/prices/BTC-USD/spot'),
    );
    final amount = double.parse((j['data'] as Map)['amount'] as String);
    return Quote('BTC-USD', amount, clock());
  }

  /// Todas las monedas frente al dólar en una sola llamada:
  /// rates['COP'] = pesos colombianos por 1 USD.
  Future<Map<String, double>> forexRates() async {
    final j = await _getJson(
      Uri.parse('https://api.coinbase.com/v2/exchange-rates?currency=USD'),
    );
    final rates = (j['data'] as Map)['rates'] as Map;
    return {
      for (final e in rates.entries)
        if (double.tryParse(e.value.toString()) != null)
          e.key.toString(): double.parse(e.value.toString()),
    };
  }

  /// TRM oficial vigente (cambia una vez al día hábil).
  Future<Quote> trmOficial() async {
    final j = await _getJson(
      Uri.parse(
        r'https://www.datos.gov.co/resource/32sa-8pi3.json?$order=vigenciadesde%20DESC&$limit=1',
      ),
    );
    final valor = double.parse(j['valor'].toString());
    final desde =
        DateTime.tryParse(j['vigenciadesde'].toString()) ?? DateTime.now();
    return Quote('TRM', valor, desde);
  }

  /// Dólar en pesos según Yahoo Finance (COP=X), con el cierre anterior y la
  /// hora del precio.
  Future<Quote> usdCop() async {
    final q = await stock('COP=X');
    return Quote(
      'USD-COP',
      q.price,
      q.time,
      changePct: q.changePct,
      prevClose: q.prevClose,
      intraday: q.intraday,
      source: yahoo,
    );
  }

  static const yahoo = 'Yahoo Finance';
  static const coinbase = 'Coinbase';

  /// Yahoo atiende lo mismo en dos servidores: si uno falla o limita las
  /// consultas, se prueba el otro.
  static const _yahooHosts = [
    'query1.finance.yahoo.com',
    'query2.finance.yahoo.com',
  ];

  /// Pide [path] a Yahoo Finance. Un fallo pasajero (sin respuesta, 429 o 5xx)
  /// se repite enseguida en el otro servidor.
  Future<http.Response> _yahooGet(
    String path,
    Map<String, String> params,
  ) async {
    Future<http.Response> ask(String host) => _client
        .get(
          Uri.https(host, path, params),
          headers: {'User-Agent': 'Mozilla/5.0'},
        )
        .timeout(const Duration(seconds: 8));
    try {
      final res = await ask(_yahooHosts.first);
      if (res.statusCode != 429 && res.statusCode < 500) return res;
    } catch (_) {
      // Sin respuesta: se prueba el otro servidor.
    }
    return ask(_yahooHosts.last);
  }

  /// Consulta sin clave a Yahoo Finance.
  Future<Map<String, dynamic>> yahooJson(
    String path,
    Map<String, String> params,
  ) async {
    final res = await _yahooGet(path, params);
    if (res.statusCode != 200) {
      throw MarketException('Yahoo Finance respondió ${res.statusCode}');
    }
    return jsonDecode(utf8.decode(res.bodyBytes)) as Map<String, dynamic>;
  }

  /// Cotización de una acción, sin clave (Yahoo Finance).
  /// Precio actual, cierre anterior y variación del día.
  Future<Quote> stock(String symbol) async {
    final res = await _yahooGet('/v8/finance/chart/$symbol', {
      'interval': '5m',
      'range': '1d',
    });
    if (res.statusCode == 404) {
      throw MarketException('No existe la acción $symbol');
    }
    if (res.statusCode == 429) {
      throw MarketException('Demasiadas consultas; reintentando');
    }
    if (res.statusCode != 200) {
      throw MarketException('Yahoo Finance respondió ${res.statusCode}');
    }
    final j = jsonDecode(res.body) as Map<String, dynamic>;
    final result = (j['chart'] as Map)['result'] as List?;
    if (result == null || result.isEmpty) {
      throw MarketException('Sin cotización para $symbol');
    }
    final meta = (result.first as Map)['meta'] as Map;
    final c = (meta['regularMarketPrice'] as num?)?.toDouble() ?? 0;
    if (c == 0) throw MarketException('Sin cotización para $symbol');
    // Precios del día cada 5 minutos (mini-gráfica).
    final closes =
        ((((result.first as Map)['indicators'] as Map?)?['quote'] as List?)
                    ?.firstOrNull
                as Map?)?['close']
            as List?;
    final valid = [
      for (final x in closes ?? const [])
        if (x is num) x.toDouble(),
    ];
    // Con range=1d, chartPreviousClose es el cierre del día hábil anterior.
    final pc =
        (meta['previousClose'] as num?)?.toDouble() ??
        (meta['chartPreviousClose'] as num?)?.toDouble();
    final t = (meta['regularMarketTime'] as num?)?.toInt();
    double? n(String k) => (meta[k] as num?)?.toDouble();
    final session = (meta['currentTradingPeriod'] as Map?)?['regular'] as Map?;
    DateTime? at(String k) {
      final s = (session?[k] as num?)?.toInt();
      return s == null ? null : DateTime.fromMillisecondsSinceEpoch(s * 1000);
    }

    return Quote(
      symbol,
      c,
      t == null ? clock() : DateTime.fromMillisecondsSinceEpoch(t * 1000),
      changePct: pc == null || pc == 0 ? null : (c / pc - 1) * 100,
      prevClose: pc,
      intraday: valid,
      name: (meta['longName'] ?? meta['shortName']) as String?,
      currency: meta['currency'] as String?,
      exchange: (meta['fullExchangeName'] ?? meta['exchangeName']) as String?,
      dayHigh: n('regularMarketDayHigh'),
      dayLow: n('regularMarketDayLow'),
      yearHigh: n('fiftyTwoWeekHigh'),
      yearLow: n('fiftyTwoWeekLow'),
      volume: n('regularMarketVolume'),
      opens: at('start'),
      closes: at('end'),
      // La zona horaria no sirve: la bolsa de Colombia también viene como
      // America/New_York. Fuera de EE. UU. el símbolo lleva la bolsa.
      newYork: !symbol.contains('.'),
    );
  }

  /// Precio de cada hora en las últimas [hours] horas, del más viejo al más
  /// nuevo. [key] es 'BTC-USD' o 'USD-COP'.
  Future<List<PricePoint>> hourly(String key, {int hours = 24}) async {
    final List<PricePoint> pts;
    if (key == 'BTC-USD') {
      try {
        pts = await _coinbaseCandles('BTC-USD');
      } catch (_) {
        return _keepLast(await _yahooHourly('BTC-USD'), hours);
      }
    } else if (key == 'USD-COP') {
      pts = await _yahooHourly('COP=X');
    } else {
      throw MarketException('Sin histórico por hora para $key');
    }
    return _keepLast(pts, hours);
  }

  List<PricePoint> _keepLast(List<PricePoint> pts, int hours) {
    pts.sort((a, b) => a.time.compareTo(b.time));
    if (pts.isEmpty) return pts;
    final from = pts.last.time.subtract(Duration(hours: hours));
    return pts.where((p) => p.time.isAfter(from)).toList();
  }

  /// https://docs.cdp.coinbase.com/exchange/reference/exchangerestapi_getproductcandles
  /// Cada vela: [tiempo, mínimo, máximo, apertura, cierre, volumen].
  Future<List<PricePoint>> _coinbaseCandles(String product) async {
    final res = await _client
        .get(
          Uri.https('api.exchange.coinbase.com', '/products/$product/candles', {
            'granularity': '3600',
          }),
          headers: {'User-Agent': 'PulsoFinanciero/1.0'},
        )
        .timeout(const Duration(seconds: 10));
    if (res.statusCode != 200) {
      throw MarketException('Coinbase respondió ${res.statusCode}');
    }
    final list = jsonDecode(res.body) as List;
    return [
      for (final c in list)
        if (c is List && c.length >= 5)
          PricePoint(
            DateTime.fromMillisecondsSinceEpoch((c[0] as num).toInt() * 1000),
            (c[4] as num).toDouble(),
          ),
    ];
  }

  /// Gráfico de Yahoo Finance con velas de 1 hora de los últimos 2 días.
  Future<List<PricePoint>> _yahooHourly(String symbol) =>
      _yahooChart(symbol, interval: '60m', range: '2d');

  /// Gráfica de una acción para el periodo elegido en el detalle:
  /// día = por horas, semana = por días, mes = días del mes, año = por meses.
  Future<List<PricePoint>> stockChart(String symbol, ChartRange r) async {
    final pts = await _yahooChart(symbol, interval: r.interval, range: r.range);
    pts.sort((a, b) => a.time.compareTo(b.time));
    return pts;
  }

  Future<List<PricePoint>> _yahooChart(
    String symbol, {
    required String interval,
    required String range,
  }) async {
    final res = await _yahooGet('/v8/finance/chart/$symbol', {
      'interval': interval,
      'range': range,
    });
    if (res.statusCode != 200) {
      throw MarketException('Yahoo Finance respondió ${res.statusCode}');
    }
    final j = jsonDecode(res.body) as Map<String, dynamic>;
    final r = ((j['chart'] as Map)['result'] as List).first as Map;
    final ts = (r['timestamp'] as List?) ?? const [];
    final close =
        (((r['indicators'] as Map)['quote'] as List).first as Map)['close']
            as List;
    return [
      for (var i = 0; i < ts.length && i < close.length; i++)
        if (close[i] is num)
          PricePoint(
            DateTime.fromMillisecondsSinceEpoch((ts[i] as num).toInt() * 1000),
            (close[i] as num).toDouble(),
          ),
    ];
  }

  /// Busca acciones y ETF de cualquier bolsa por nombre o símbolo, sin clave.
  /// Fuera de EE. UU. el símbolo lleva la bolsa: ECOPETROL.CL, PETR4.SA.
  Future<List<StockMatch>> searchStocks(String query) async {
    final res = await _yahooGet('/v1/finance/search', {
      'q': query,
      'quotesCount': '25',
      'newsCount': '0',
    });
    if (res.statusCode != 200) {
      throw MarketException('Yahoo Finance respondió ${res.statusCode}');
    }
    final j = jsonDecode(res.body) as Map<String, dynamic>;
    final list = (j['quotes'] as List?) ?? const [];
    const types = {'EQUITY': 'Acción', 'ETF': 'ETF'};
    return [
      for (final r in list.whereType<Map>())
        if ((r['symbol'] as String? ?? '').isNotEmpty &&
            types.containsKey(r['quoteType']))
          StockMatch(
            r['symbol'] as String,
            ((r['longname'] ?? r['shortname'] ?? '') as String).trim(),
            types[r['quoteType']]!,
            exchange: r['exchDisp'] as String?,
          ),
    ];
  }
}

/// Periodos de la gráfica del detalle de una acción.
/// 1D = el día (cada 5 minutos, se ve hora a hora), 1S = días de la semana,
/// 1M = días del mes, 6M = días, 1A = meses, 5A = semanas, Máx = meses.
enum ChartRange {
  dia('1D', '1D', '1d', '5m', 'hoy', 'today'),
  semana('1S', '1W', '5d', '1d', 'en la semana', 'this week'),
  mes('1M', '1M', '1mo', '1d', 'en el mes', 'this month'),
  seisMeses('6M', '6M', '6mo', '1d', 'en 6 meses', 'in 6 months'),
  anio('1A', '1Y', '1y', '1mo', 'en el año', 'this year'),
  cincoAnios('5A', '5Y', '5y', '1wk', 'en 5 años', 'in 5 years'),
  max('Máx', 'Max', 'max', '1mo', 'desde que cotiza', 'since listing');

  final String _label, _labelEn, range, interval, _change, _changeEn;
  const ChartRange(
    this._label,
    this._labelEn,
    this.range,
    this.interval,
    this._change,
    this._changeEn,
  );
  String get label => tr(_label, _labelEn);
  String get changeLabel => tr(_change, _changeEn);
}

class StockMatch {
  final String symbol, name, type;
  final String? exchange;
  const StockMatch(this.symbol, this.name, this.type, {this.exchange});
}

/// Un par de divisas expresado con el dólar.
/// Si [usdBase] es true el par es USD/XXX; si no, XXX/USD.
class FxPair {
  final String code;
  final String _name;
  final bool usdBase;
  const FxPair(this.code, this._name, {this.usdBase = true});

  String get name => tr(_name, _fxEn[code] ?? _name);
  String get label => usdBase ? 'USD/$code' : '$code/USD';
  double? priceFrom(Map<String, double> rates) {
    final r = rates[code];
    if (r == null || r == 0) return null;
    return usdBase ? r : 1 / r;
  }
}

const _fxEn = {
  'COP': 'Colombian peso',
  'EUR': 'Euro',
  'GBP': 'British pound',
  'JPY': 'Japanese yen',
  'CHF': 'Swiss franc',
  'CAD': 'Canadian dollar',
  'AUD': 'Australian dollar',
  'CNY': 'Chinese yuan',
  'MXN': 'Mexican peso',
  'BRL': 'Brazilian real',
  'CLP': 'Chilean peso',
  'PEN': 'Peruvian sol',
  'ARS': 'Argentine peso',
};

/// Pares forex que se muestran (principales y de América Latina).
const fxPairs = <FxPair>[
  FxPair('EUR', 'Euro', usdBase: false),
  FxPair('GBP', 'Libra esterlina', usdBase: false),
  FxPair('JPY', 'Yen japonés'),
  FxPair('CHF', 'Franco suizo'),
  FxPair('CAD', 'Dólar canadiense'),
  FxPair('AUD', 'Dólar australiano', usdBase: false),
  FxPair('CNY', 'Yuan chino'),
  FxPair('MXN', 'Peso mexicano'),
  FxPair('BRL', 'Real brasileño'),
  FxPair('CLP', 'Peso chileno'),
  FxPair('PEN', 'Sol peruano'),
  FxPair('ARS', 'Peso argentino'),
];
