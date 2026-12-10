import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'data/market_api.dart';

/// Acciones por defecto (suposición, editable en la app).
const defaultStocks = ['AAPL', 'MSFT', 'NVDA', 'AMZN', 'TSLA', 'EC'];

/// Nombres legibles de algunas acciones conocidas.
const stockNames = {
  'AAPL': 'Apple',
  'MSFT': 'Microsoft',
  'NVDA': 'Nvidia',
  'AMZN': 'Amazon',
  'TSLA': 'Tesla',
  'GOOGL': 'Alphabet (Google)',
  'META': 'Meta',
  'EC': 'Ecopetrol (ADR)',
  'CIB': 'Bancolombia (ADR)',
  'AVAL': 'Grupo Aval (ADR)',
};

/// Con el plan gratuito de Finnhub (60 llamadas/min) y una consulta por
/// acción cada 10 s, caben 8 acciones en la lista y 1 abierta en detalle.
const maxStocks = 8;

class MarketState extends ChangeNotifier {
  final MarketApi api;
  final Duration interval;
  MarketState({MarketApi? api, this.interval = const Duration(seconds: 10)})
    : api = api ?? MarketApi();

  String apiKey = '';
  List<String> symbols = List.of(defaultStocks);
  final Map<String, Quote> quotes = {};
  final Map<String, List<double>> history = {}; // Últimos ticks (gráfico)
  final Map<String, double> sessionStart = {}; // Precio al abrir la app
  final Map<String, String> errors = {};
  Map<String, double> fxRates = {};
  Map<String, double> fxStart = {};
  String? detailSymbol; // Acción abierta en detalle (fuera de la lista)
  DateTime? lastUpdate;
  Timer? _timer;
  bool _busy = false;
  DateTime? _trmFetched;

  Future<void> init() async {
    final prefs = await SharedPreferences.getInstance();
    apiKey = prefs.getString('finnhubKey') ?? '';
    symbols = prefs.getStringList('stocks') ?? symbols;
    notifyListeners();
  }

  bool get running => _timer != null;

  /// Empieza a actualizar cada [interval]. Se detiene con [stop] (por
  /// ejemplo cuando la app pasa a segundo plano) para no gastar datos.
  void start() {
    if (_timer != null) return;
    tick();
    _timer = Timer.periodic(interval, (_) => tick());
    notifyListeners();
  }

  void stop() {
    _timer?.cancel();
    _timer = null;
    notifyListeners();
  }

  Future<void> tick() async {
    if (_busy) return;
    _busy = true;
    final jobs = <String, Future<Quote> Function()>{
      'BTC-USD': api.bitcoinUsd,
      'FX': () async {
        final r = await api.forexRates();
        fxRates = r;
        if (fxStart.isEmpty) fxStart = Map.of(r);
        return Quote('USD-COP', r['COP'] ?? 0, DateTime.now());
      },
      if (apiKey.isNotEmpty)
        for (final s in {...symbols, ?detailSymbol})
          s: () => api.stock(s, apiKey),
    };
    // La TRM oficial cambia una vez al día: basta con pedirla cada 10 min.
    final now = DateTime.now();
    if (_trmFetched == null || now.difference(_trmFetched!).inMinutes >= 10) {
      _trmFetched = now;
      jobs['TRM'] = api.trmOficial;
    }
    await Future.wait(
      jobs.entries.map((e) async {
        try {
          final q = await e.value();
          final key = e.key == 'FX' ? 'USD-COP' : e.key;
          if (e.key == 'FX') errors.remove('FX');
          quotes[key] = q;
          sessionStart.putIfAbsent(key, () => q.price);
          final h = history.putIfAbsent(key, () => []);
          h.add(q.price);
          if (h.length > 60) h.removeAt(0); // ~10 minutos de historia
          errors.remove(e.key);
        } catch (err) {
          errors[e.key] = err.toString();
        }
      }),
    );
    lastUpdate = DateTime.now();
    _busy = false;
    notifyListeners();
  }

  /// Variación de un par forex desde que se abrió la app.
  double? fxChangePct(FxPair p) {
    final now = p.priceFrom(fxRates);
    final start = p.priceFrom(fxStart);
    if (now == null || start == null || start == 0) return null;
    return (now / start - 1) * 100;
  }

  /// Abre/cierra el detalle de una acción para seguirla en vivo.
  void openDetail(String? symbol) {
    detailSymbol = symbol;
    if (symbol != null) tick();
  }

  /// Variación desde que se abrió la app (para BTC y USD/COP).
  double? sessionChangePct(String key) {
    final q = quotes[key];
    final s = sessionStart[key];
    if (q == null || s == null || s == 0) return null;
    return (q.price / s - 1) * 100;
  }

  Future<void> setApiKey(String key) async {
    apiKey = key.trim();
    (await SharedPreferences.getInstance()).setString('finnhubKey', apiKey);
    notifyListeners();
    tick();
  }

  Future<String?> addSymbol(String raw) async {
    final s = raw.trim().toUpperCase();
    if (s.isEmpty) return null;
    if (symbols.contains(s)) return '$s ya está en la lista';
    if (symbols.length >= maxStocks) {
      return 'Máximo $maxStocks acciones con el plan gratuito';
    }
    symbols.add(s);
    await _saveSymbols();
    tick();
    return null;
  }

  Future<void> removeSymbol(String s) async {
    symbols.remove(s);
    quotes.remove(s);
    history.remove(s);
    errors.remove(s);
    await _saveSymbols();
    notifyListeners();
  }

  Future<void> _saveSymbols() async {
    (await SharedPreferences.getInstance()).setStringList('stocks', symbols);
    notifyListeners();
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }
}
