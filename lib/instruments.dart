import 'data/market_api.dart';
import 'i18n.dart';
import 'market_state.dart';
import 'ui/format.dart';

/// Qué es un símbolo del mercado y cómo se muestra (nombre, precio, gráfica).
/// Sirve igual para acciones, índices, monedas, materias primas y cripto.
class Instrument {
  final String symbol;
  const Instrument(this.symbol);

  bool get isDollar => symbol == 'USD-COP';
  bool get isIndex => symbol.startsWith('^');
  bool get isFx => symbol.endsWith('=X');
  bool get isFuture => symbol.endsWith('=F');
  bool get isCrypto => symbol.endsWith('-USD');
  bool get isStock => !isDollar && !isIndex && !isFx && !isFuture && !isCrypto;

  /// El dólar y Bitcoin se actualizan siempre; lo demás se pide por símbolo.
  bool get alwaysLive => isDollar || symbol == 'BTC-USD';

  /// Símbolo de Yahoo Finance para las gráficas por periodo.
  String get chartSymbol => isDollar ? 'COP=X' : symbol;

  /// Nombre conocido, o null si solo se sabe el símbolo.
  String? get name {
    final o = summaryOptions[symbol];
    return o != null ? tr(o.$1, o.$2) : stockNames[symbol];
  }

  /// Texto corto para el círculo o la insignia.
  String get badge => summaryOptions[symbol]?.$3 ?? symbol;

  String get kind {
    if (isIndex) return tr('Índice · puntos', 'Index · points');
    if (isDollar) return tr('USD/COP · en pesos', 'USD/COP · in pesos');
    if (isFx) return '${_pair(symbol)} · ${tr('moneda', 'currency')}';
    if (isFuture) return tr('Materia prima', 'Commodity');
    if (isCrypto) return tr('Criptomoneda', 'Cryptocurrency');
    return tr('Acción', 'Stock');
  }

  static String _pair(String s) =>
      s.length == 8 ? '${s.substring(0, 3)}/${s.substring(3, 6)}' : s;

  /// Precio con su unidad: puntos, pesos, tipo de cambio o, en las acciones,
  /// la [currency] en la que cotizan.
  String format(double v, {int? dec, String? currency}) {
    if (isStock) return stockMoney(v, currency);
    if (isIndex) return fmtNum(v, dec: dec ?? 2);
    if (isFx) return fmtNum(v, dec: dec ?? 4);
    if (isDollar) return '\$${fmtNum(v, dec: dec ?? 2)}';
    return 'US\$${fmtNum(v, dec: dec ?? 2)}';
  }
}

/// Símbolo de Yahoo Finance de un par de divisas (EUR/USD → EURUSD=X).
String fxSymbol(FxPair p) => p.usdBase ? '${p.code}=X' : '${p.code}USD=X';
