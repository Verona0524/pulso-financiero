import 'dart:convert';

import 'package:http/http.dart' as http;

/// Una cotización en un momento dado.
class Quote {
  final String symbol;
  final double price;
  final double? changePct; // Variación % del día (si la fuente la da)
  final double? prevClose;
  final DateTime time;
  const Quote(
    this.symbol,
    this.price,
    this.time, {
    this.changePct,
    this.prevClose,
  });
}

class MarketException implements Exception {
  final String message;
  MarketException(this.message);
  @override
  String toString() => message;
}

/// Fuentes de precios en vivo.
///  - Coinbase (sin clave): Bitcoin en USD y tasa USD/COP de referencia.
///    https://docs.cdp.coinbase.com/coinbase-app/track-apis/prices
///  - Finnhub (clave gratuita, 60 llamadas por minuto): acciones de EE. UU.
///    https://finnhub.io/docs/api/quote
///  - datos.gov.co (sin clave): TRM oficial del día (Superfinanciera).
class MarketApi {
  final http.Client _client;
  MarketApi([http.Client? client]) : _client = client ?? http.Client();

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
    return Quote('BTC-USD', amount, DateTime.now());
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

  Future<Quote> stock(String symbol, String apiKey) async {
    final j = await _getJson(
      Uri.https('finnhub.io', '/api/v1/quote', {
        'symbol': symbol,
        'token': apiKey,
      }),
    );
    final c = (j['c'] as num?)?.toDouble() ?? 0;
    if (c == 0) throw MarketException('Sin cotización para $symbol');
    final t = (j['t'] as num?)?.toInt();
    return Quote(
      symbol,
      c,
      t == null || t == 0
          ? DateTime.now()
          : DateTime.fromMillisecondsSinceEpoch(t * 1000),
      changePct: (j['dp'] as num?)?.toDouble(),
      prevClose: (j['pc'] as num?)?.toDouble(),
    );
  }

  /// Busca acciones de EE. UU. por nombre o símbolo.
  Future<List<StockMatch>> searchStocks(String query, String apiKey) async {
    final j = await _getJson(
      Uri.https('finnhub.io', '/api/v1/search', {
        'q': query,
        'exchange': 'US',
        'token': apiKey,
      }),
    );
    final list = (j['result'] as List?) ?? const [];
    return [
      for (final r in list.cast<Map<String, dynamic>>())
        if ((r['symbol'] as String? ?? '').isNotEmpty &&
            !(r['symbol'] as String).contains('.'))
          StockMatch(
            r['symbol'] as String,
            (r['description'] as String? ?? '').trim(),
            r['type'] as String? ?? '',
          ),
    ];
  }
}

class StockMatch {
  final String symbol, name, type;
  const StockMatch(this.symbol, this.name, this.type);
}

/// Un par de divisas expresado con el dólar.
/// Si [usdBase] es true el par es USD/XXX; si no, XXX/USD.
class FxPair {
  final String code;
  final String name;
  final bool usdBase;
  const FxPair(this.code, this.name, {this.usdBase = true});
  String get label => usdBase ? 'USD/$code' : '$code/USD';
  double? priceFrom(Map<String, double> rates) {
    final r = rates[code];
    if (r == null || r == 0) return null;
    return usdBase ? r : 1 / r;
  }
}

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
