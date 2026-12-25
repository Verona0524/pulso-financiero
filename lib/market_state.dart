import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'analytics/analytics.dart';
import 'data/market_api.dart';
import 'home_tiles.dart';
import 'i18n.dart';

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
  // Bolsa de Colombia (en pesos).
  'ECOPETROL.CL': 'Ecopetrol',
  'CIBEST.CL': 'Bancolombia (Grupo Cibest)',
  'ISA.CL': 'ISA',
  'GEB.CL': 'Grupo Energía Bogotá',
  'GRUPOSURA.CL': 'Grupo Sura',
  'GRUPOARGOS.CL': 'Grupo Argos',
  'CEMARGOS.CL': 'Cementos Argos',
  'PFAVAL.CL': 'Grupo Aval (preferencial)',
  'PFDAVIGRP.CL': 'Davivienda (preferencial)',
  'CELSIA.CL': 'Celsia',
  'EXITO.CL': 'Grupo Éxito',
  'TERPEL.CL': 'Terpel',
};

/// Acciones de [stockNames] cuyo nombre o símbolo contiene todas las palabras
/// de [query]. El buscador de Yahoo no encuentra algunas por el nombre que
/// usa la gente ("Bancolombia", "Grupo Sura").
List<StockMatch> knownStocks(String query) {
  String plain(String s) {
    var r = s.toLowerCase();
    const from = 'áéíóúüñ', to = 'aeiouun';
    for (var i = 0; i < from.length; i++) {
      r = r.replaceAll(from[i], to[i]);
    }
    return r;
  }

  final words = plain(query).split(' ').where((w) => w.isNotEmpty);
  return [
    for (final MapEntry(key: s, value: name) in stockNames.entries)
      if (words.every((w) => plain('$s $name').contains(w)))
        StockMatch(
          s,
          name,
          tr('Acción', 'Stock'),
          exchange: s.endsWith('.CL') ? 'BVC' : null,
        ),
  ];
}

/// Opciones para los 2 favoritos del Resumen de Mercados: dólar, Bitcoin,
/// índices y materias primas (símbolos de Yahoo Finance). También se puede
/// elegir cualquier acción con el buscador.
const summaryOptions = <String, (String es, String en, String badge)>{
  'USD-COP': ('Dólar en Colombia', 'US dollar in Colombia', 'USD'),
  'BTC-USD': ('Bitcoin', 'Bitcoin', 'BTC'),
  '^IXIC': ('Nasdaq', 'Nasdaq', 'NDQ'),
  '^GSPC': ('S&P 500', 'S&P 500', 'SPX'),
  '^DJI': ('Dow Jones', 'Dow Jones', 'DJI'),
  '^RUT': ('Russell 2000', 'Russell 2000', 'RUT'),
  'ETH-USD': ('Ethereum', 'Ethereum', 'ETH'),
  'GC=F': ('Oro', 'Gold', 'ORO'),
  'CL=F': ('Petróleo WTI', 'WTI crude oil', 'WTI'),
  'EURUSD=X': ('Euro / dólar', 'Euro / US dollar', 'EUR'),
};

/// Acciones en la lista en vivo (una consulta por acción cada 10 s). La
/// fuente no pide clave, pero conviene no saturarla.
const maxStocks = 10;

/// Cambio entre dos precios: en dinero y en porcentaje, siempre calculados
/// desde el mismo punto de partida.
class PriceChange {
  final double amount, pct;
  const PriceChange._(this.amount, this.pct);

  static PriceChange? between(double? from, double? to) =>
      from == null || to == null || from == 0
      ? null
      : PriceChange._(to - from, (to / from - 1) * 100);
}

class MarketState extends ChangeNotifier {
  final MarketApi api;
  final Duration interval;
  MarketState({MarketApi? api, this.interval = const Duration(seconds: 10)})
    : api = api ?? MarketApi();

  List<String> symbols = List.of(defaultStocks);

  /// Los 2 favoritos que el usuario ve en Mercados › Resumen.
  List<String> summary = ['USD-COP', 'BTC-USD'];

  /// Cambia uno de los 2 favoritos ([slot] 0 o 1).
  Future<void> setSummary(int slot, String key) async {
    final next = List.of(summary);
    final other = next[1 - slot];
    if (other == key) next[1 - slot] = next[slot]; // intercambia
    next[slot] = key;
    summary = next;
    notifyListeners();
    (await SharedPreferences.getInstance()).setStringList('summary', summary);
    tick();
  }

  /// Las 2 tarjetas de Inicio que el usuario elige (ver [HomeTile]).
  List<String> homeTiles = List.of(defaultHomeTiles);

  /// Cambia una tarjeta de Inicio ([slot] 0 o 1). Si la otra ya muestra lo
  /// mismo, se intercambian. [favorite] es el país favorito actual.
  Future<void> setHomeTile(int slot, String key, String favorite) async {
    final next = List.of(homeTiles);
    if (HomeTile.resolve(next[1 - slot], favorite) == key) {
      next[1 - slot] = next[slot];
    }
    next[slot] = key;
    homeTiles = next;
    notifyListeners();
    (await SharedPreferences.getInstance()).setStringList(
      'homeTiles',
      homeTiles,
    );
    tick();
  }

  Iterable<String> get _homeQuotes => homeTiles
      .map((k) => HomeTile.parse(k)?.symbol)
      .nonNulls
      .where((s) => s != 'USD-COP' && s != 'BTC-USD');

  /// Favoritos que no son el dólar ni Bitcoin: se consultan como acciones.
  Iterable<String> get _summaryQuotes =>
      summary.where((s) => s != 'USD-COP' && s != 'BTC-USD');
  final Map<String, Quote> quotes = {};
  final Map<String, List<double>> history = {}; // Últimos ticks (gráfico)
  final Map<String, double> sessionStart = {}; // Precio al abrir la app
  /// Precio de cada hora de las últimas 24 h (Bitcoin y USD/COP).
  final Map<String, List<PricePoint>> hourly = {};
  DateTime? _hourlyFetched;
  final Map<String, String> errors = {};
  Map<String, double> fxRates = {};
  Map<String, double> fxStart = {};
  String? detailSymbol; // Acción abierta en detalle (fuera de la lista)
  DateTime? lastUpdate;
  Timer? _timer;
  bool _busy = false;

  /// Pidieron actualizar durante otra consulta (ej. al elegir otra tarjeta):
  /// se repite al terminar, sin esperar los 10 segundos.
  bool _again = false;

  /// Nombres que dio el buscador, mientras llega la cotización.
  final Map<String, String> _names = {};

  /// Nombre legible de una acción; null si aún no se conoce.
  String? nameOf(String symbol) =>
      stockNames[symbol] ?? quotes[symbol]?.name ?? _names[symbol];

  bool get listFull => symbols.length >= maxStocks;
  DateTime? _trmFetched;

  Future<void> init() async {
    final prefs = await SharedPreferences.getInstance();
    symbols = prefs.getStringList('stocks') ?? symbols;
    final sm = prefs.getStringList('summary');
    if (sm != null && sm.length == 2) summary = sm;
    final ht = prefs.getStringList('homeTiles');
    if (ht != null &&
        ht.length == 2 &&
        ht.every((k) => HomeTile.parse(k) != null)) {
      homeTiles = ht;
    }
    notifyListeners();
  }

  bool get running => _timer != null;

  /// Empieza a actualizar cada [interval]. Se detiene con [stop] (por
  /// ejemplo cuando la app pasa a segundo plano) para no gastar datos.
  void start() {
    if (_timer != null) return;
    tick();
    _timer = Timer.periodic(interval, (_) {
      if (!_busy) tick();
    });
    notifyListeners();
  }

  void stop() {
    _timer?.cancel();
    _timer = null;
    notifyListeners();
  }

  Future<void> tick() async {
    if (_busy) {
      _again = true;
      return;
    }
    _busy = true;
    final jobs = <String, Future<Quote> Function()>{
      'BTC-USD': api.bitcoinUsd,
      for (final s in {
        ...symbols,
        ..._summaryQuotes,
        ..._homeQuotes,
        ?detailSymbol,
      })
        s: () => api.stock(s),
    };
    // La TRM oficial cambia una vez al día: basta con pedirla cada 10 min.
    final now = DateTime.now();
    if (_trmFetched == null || now.difference(_trmFetched!).inMinutes >= 10) {
      _trmFetched = now;
      jobs['TRM'] = api.trmOficial;
    }
    // El histórico por hora se renueva cada 10 minutos.
    Future<void> hourlyJob = Future.value();
    if (_hourlyFetched == null ||
        now.difference(_hourlyFetched!).inMinutes >= 10) {
      _hourlyFetched = now;
      hourlyJob = Future.wait(
        ['BTC-USD', 'USD-COP'].map((k) async {
          try {
            hourly[k] = await api.hourly(k);
          } catch (_) {
            // Sin histórico: la gráfica usa los datos en vivo y se vuelve a
            // pedir en 1 minuto, no en 10.
            _hourlyFetched = now.subtract(const Duration(minutes: 9));
          }
        }),
      );
    }
    await Future.wait([
      hourlyJob,
      _updateDollarAndForex(),
      ...jobs.entries.map((e) async {
        try {
          final q = await e.value();
          final key = e.key;
          quotes[key] = q;
          sessionStart.putIfAbsent(key, () => q.price);
          if (q.intraday.length >= 2) {
            // Acciones: la gráfica es el día completo (cada 5 minutos).
            history[key] = [...q.intraday, q.price];
          } else {
            final h = history.putIfAbsent(key, () => []);
            h.add(q.price);
            if (h.length > 60) h.removeAt(0); // ~10 minutos de historia
          }
          errors.remove(e.key);
        } catch (err) {
          errors[e.key] = _sourceDown;
          if (e.key == 'TRM') {
            _trmFetched = now.subtract(const Duration(minutes: 9));
          }
          Analytics.sourceError(switch (e.key) {
            'BTC-USD' => 'coinbase',
            'TRM' => 'datos_gov_co',
            _ => 'yahoo_acciones',
          }, err);
        }
      }),
    ]);
    lastUpdate = api.clock();
    _busy = false;
    notifyListeners();
    if (_again) {
      _again = false;
      await tick();
    }
  }

  static String get _sourceDown => tr(
    'La fuente no responde en este momento',
    'The source isn\'t responding right now',
  );

  /// Un corte de Yahoo más corto que esto no cambia de fuente: el precio
  /// saltaría de una a otra.
  static const _dollarGrace = Duration(minutes: 10);
  DateTime? _yahooDollarAt;

  /// El dólar sale de Yahoo Finance: precio, cambio y gráfica de la misma
  /// fuente. Si Yahoo falla se usa Coinbase y, si tampoco responde, la TRM.
  /// Las demás monedas vienen de Coinbase.
  Future<void> _updateDollarAndForex() async {
    Future<T?> attempt<T>(Future<T> f, String source) async {
      try {
        return await f;
      } catch (e) {
        Analytics.sourceError(source, e);
        return null;
      }
    }

    final (yahoo, rates) = await (
      attempt(api.usdCop(), 'yahoo_dolar'),
      attempt(api.forexRates(), 'coinbase'),
    ).wait;

    final old = quotes['USD-COP'];
    final now = api.clock();
    final backup = rates?['COP'];
    if (yahoo != null) {
      _yahooDollarAt = now;
      _setDollar(yahoo);
    } else if (old?.source == MarketApi.yahoo &&
        now.difference(_yahooDollarAt!) < _dollarGrace) {
      // Se queda el último precio de Yahoo, con su hora.
    } else if (backup != null) {
      _setDollar(Quote('USD-COP', backup, now, source: MarketApi.coinbase));
    } else if (old == null) {
      if (quotes['TRM'] case final trm?) {
        _setDollar(Quote('USD-COP', trm.price, trm.time, source: 'TRM'));
      }
    }
    if (quotes['USD-COP'] == null) {
      errors['USD-COP'] = _sourceDown;
    } else {
      errors.remove('USD-COP');
    }

    if (rates == null) {
      errors['FX'] = _sourceDown;
    } else {
      errors.remove('FX');
      fxRates = rates;
      for (final e in rates.entries) {
        fxStart.putIfAbsent(e.key, () => e.value);
      }
    }
    // El peso de Forex y del conversor es el mismo que se ve en Dólar.
    if (quotes['USD-COP'] case final q? when fxRates.isNotEmpty) {
      fxRates = {...fxRates, 'COP': q.price};
      fxStart['COP'] = sessionStart['USD-COP']!;
    }
  }

  void _setDollar(Quote q) {
    const key = 'USD-COP';
    if (quotes[key]?.source != q.source) {
      // Otra fuente: no se mezclan sus precios con los de la anterior.
      history.remove(key);
      sessionStart.remove(key);
    }
    quotes[key] = q;
    sessionStart.putIfAbsent(key, () => q.price);
    if (q.intraday.length >= 2) {
      history[key] = [...q.intraday, q.price];
    } else {
      final h = history.putIfAbsent(key, () => [])..add(q.price);
      if (h.length > 60) h.removeAt(0);
    }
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

  /// Puntos de la gráfica por hora: las últimas 24 h más el precio en vivo.
  List<PricePoint> dayChart(String key) {
    final h = hourly[key] ?? const <PricePoint>[];
    final q = quotes[key];
    if (h.isEmpty) return const [];
    return [
      ...h,
      // La gráfica del dólar es de Yahoo: no se le pega un precio de respaldo.
      if (q != null &&
          q.time.isAfter(h.last.time) &&
          (key != 'USD-COP' || q.source == MarketApi.yahoo))
        PricePoint(q.time, q.price),
    ];
  }

  /// Variación en las últimas 24 horas (o desde que se abrió la app si no
  /// hay histórico por hora). El dólar se compara con el cierre anterior,
  /// igual que en Yahoo Finance, y con un precio de respaldo no da cambio.
  PriceChange? dayChange(String key) {
    if (key == 'USD-COP') {
      final q = quotes[key];
      return PriceChange.between(q?.prevClose, q?.price);
    }
    final pts = dayChart(key);
    if (pts.length < 2 || pts.first.price == 0) {
      return PriceChange.between(sessionStart[key], quotes[key]?.price);
    }
    return PriceChange.between(pts.first.price, pts.last.price);
  }

  double? dayChangePct(String key) => dayChange(key)?.pct;

  Future<String?> addSymbol(String raw, {String? name}) async {
    final s = raw.trim().toUpperCase();
    if (s.isEmpty) return null;
    if (symbols.contains(s)) {
      return tr('$s ya está en tu lista', '$s is already in your list');
    }
    if (listFull) {
      return tr(
        'Tu lista ya tiene $maxStocks acciones. Quita una para agregar otra.',
        'Your list already has $maxStocks stocks. Remove one to add another.',
      );
    }
    if (name != null && name.isNotEmpty) _names[s] = name;
    symbols.add(s);
    await _saveSymbols();
    // Si ya hay una consulta en curso, la nueva se pide al terminar.
    if (_busy) {
      _again = true;
    } else {
      tick();
    }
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
