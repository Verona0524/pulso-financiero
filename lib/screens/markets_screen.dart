import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../data/market_api.dart';
import '../instruments.dart';
import '../market_state.dart';
import '../ui/dollar_source.dart';
import '../ui/format.dart';
import '../ui/hourly_chart.dart';
import '../ui/kit.dart';
import '../i18n.dart';
import '../ui/theme.dart';
import 'stock_detail_screen.dart';

class MarketsScreen extends StatefulWidget {
  final MarketState market;
  const MarketsScreen({super.key, required this.market});
  @override
  State<MarketsScreen> createState() => _MarketsScreenState();
}

class _MarketsScreenState extends State<MarketsScreen> {
  int tab = 0;

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    return ListenableBuilder(
      listenable: widget.market,
      builder: (context, _) {
        final m = widget.market;
        final upd = m.lastUpdate;
        return Scaffold(
          body: SafeArea(
            bottom: false,
            child: ContentWidth(
              max: 820,
              child: Column(
                children: [
                  Padding(
                    padding: const EdgeInsets.fromLTRB(20, 16, 20, 4),
                    child: Row(
                      children: [
                        Expanded(
                          child: Text(
                            tr('Mercados', 'Markets'),
                            style: t.headlineLarge,
                          ),
                        ),
                        LiveDot(active: m.running),
                        const SizedBox(width: 6),
                        Text(
                          upd == null
                              ? tr('Conectando…', 'Connecting…')
                              : m.running
                              ? '${tr('En vivo', 'Live')} · ${hhmmss(upd)}'
                              : tr('Pausado', 'Paused'),
                          style: t.labelMedium?.copyWith(fontFeatures: tabular),
                        ),
                      ],
                    ),
                  ),
                  Padding(
                    padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
                    child: Segmented(
                      labels: [
                        tr('Resumen', 'Overview'),
                        tr('Acciones', 'Stocks'),
                        'Forex',
                      ],
                      index: tab,
                      onChanged: (i) => setState(() => tab = i),
                    ),
                  ),
                  Expanded(child: [_Summary(m), _Stocks(m), _Forex(m)][tab]),
                ],
              ),
            ),
          ),
        );
      },
    );
  }
}

class _Summary extends StatelessWidget {
  final MarketState m;
  const _Summary(this.m);

  /// Tarjeta de uno de los 2 favoritos.
  Widget _card(BuildContext context, int slot, String key) {
    final t = Theme.of(context).textTheme;
    final p = context.pal;
    final btc = m.quotes['BTC-USD'];
    final cop = m.quotes['USD-COP'];
    final trm = m.quotes['TRM'];
    void change() => _pickFavorite(context, m, slot);
    if (key == 'USD-COP') {
      return _HeroQuote(
        onChange: change,
        badge: SymbolBadge('USD', color: p.up),
        title: tr('Dólar en Colombia', 'US dollar in Colombia'),
        subtitle: tr('USD/COP · mercado', 'USD/COP · market'),
        value: cop == null ? null : '\$${fmtNum(cop.price)}',
        change: m.dayChangePct('USD-COP'),
        pesos: m.dayChange('USD-COP')?.amount,
        history: m.history['USD-COP'],
        hourly: m.dayChart('USD-COP'),
        format: fmtCop,
        error: m.errors['USD-COP'],
        footer: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            DollarSource(m),
            if (trm != null) ...[
              const SizedBox(height: 6),
              Row(
                children: [
                  Icon(Icons.verified_outlined, size: 16, color: p.info),
                  const SizedBox(width: 6),
                  Expanded(
                    child: Text(
                      tr(
                        'TRM oficial: \$${fmtNum(trm.price)} · vigente desde ${trm.time.day} ${monthShort(trm.time)}',
                        'Official TRM: \$${fmtNum(trm.price)} · since ${monthShort(trm.time)} ${trm.time.day}',
                      ),
                      style: t.bodySmall?.copyWith(fontFeatures: tabular),
                    ),
                  ),
                ],
              ),
            ],
          ],
        ),
      );
    }
    if (key == 'BTC-USD') {
      return _HeroQuote(
        onChange: change,
        badge: const SymbolBadge('BTC', color: Color(0xFFF7931A)),
        title: 'Bitcoin',
        subtitle: 'BTC/USD',
        value: btc == null ? null : 'US\$${fmtNum(btc.price)}',
        change: m.dayChangePct('BTC-USD'),
        history: m.history['BTC-USD'],
        hourly: m.dayChart('BTC-USD'),
        format: fmtUsd,
        error: m.errors['BTC-USD'],
        footer: btc == null || cop == null
            ? null
            : Text(
                '${tr('En pesos', 'In pesos')}: '
                '\$${fmtNum(btc.price * cop.price, dec: 0)}',
                style: t.bodySmall?.copyWith(fontFeatures: tabular),
              ),
      );
    }
    // Índices, materias primas o cualquier acción.
    final q = m.quotes[key];
    final opt = summaryOptions[key];
    final index = key.startsWith('^');
    final fx = key.endsWith('=X');
    String fmt(double v) => index
        ? fmtNum(v)
        : fx
        ? fmtNum(v, dec: 4)
        : stockMoney(v, q?.currency);
    return _HeroQuote(
      onChange: change,
      badge: SymbolBadge(opt?.$3 ?? key, color: p.accent),
      title: opt == null ? (m.nameOf(key) ?? key) : tr(opt.$1, opt.$2),
      subtitle: index
          ? tr('Índice · puntos', 'Index · points')
          : '$key · ${tr('hoy', 'today')}',
      value: q == null ? null : fmt(q.price),
      change: q?.changePct,
      history: m.history[key],
      format: fmt,
      error: m.errors[key],
    );
  }

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    final p = context.pal;
    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 32),
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(4, 4, 4, 10),
          child: Text(
            tr(
              'Tus 2 favoritos. Toca el botón de flechas en cada tarjeta para cambiarlo '
                  '(Nasdaq, S&P 500, oro, una acción…).',
              'Your 2 favorites. Tap the arrows button on a card to change it '
                  '(Nasdaq, S&P 500, gold, a stock…).',
            ),
            style: t.bodySmall,
          ),
        ),
        LayoutBuilder(
          builder: (context, box) {
            final a = _card(context, 0, m.summary[0]);
            final b = _card(context, 1, m.summary[1]);
            if (box.maxWidth >= 900) {
              return Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(child: a),
                  const SizedBox(width: 16),
                  Expanded(child: b),
                ],
              );
            }
            return Column(children: [a, const SizedBox(height: 12), b]);
          },
        ),
        const SizedBox(height: 16),
        Text(
          tr(
            'Dólar y Bitcoin: gráficas por hora de las últimas 24 horas. '
                'Índices y acciones: el día de hoy. Se actualiza cada 10 '
                'segundos con la app abierta. Precios de referencia; tu '
                'banco o casa de cambio pueden usar otros.',
            'Dollar and Bitcoin: hourly charts for the last 24 hours. '
                'Indices and stocks: today. Updates every 10 seconds while '
                'the app is open. Reference prices; your bank or exchange '
                'may use others.',
          ),
          style: t.bodySmall?.copyWith(color: p.faint),
          textAlign: TextAlign.center,
        ),
      ],
    );
  }
}

/// Hoja para elegir uno de los 2 favoritos del Resumen.
Future<void> _pickFavorite(BuildContext context, MarketState m, int slot) =>
    showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      isScrollControlled: true,
      backgroundColor: context.pal.surface,
      builder: (sheet) {
        final t = Theme.of(sheet).textTheme;
        final p = sheet.pal;
        final current = m.summary[slot];
        return SafeArea(
          child: ConstrainedBox(
            constraints: BoxConstraints(
              maxHeight: MediaQuery.sizeOf(sheet).height * 0.8,
            ),
            child: ListView(
              shrinkWrap: true,
              padding: const EdgeInsets.fromLTRB(8, 0, 8, 16),
              children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(12, 0, 12, 8),
                  child: Text(
                    tr(
                      'Elige tu favorito ${slot + 1}',
                      'Choose favorite ${slot + 1}',
                    ),
                    style: t.headlineSmall,
                  ),
                ),
                for (final e in summaryOptions.entries)
                  ListTile(
                    key: ValueKey('fav-${e.key}'),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(16),
                    ),
                    leading: SymbolBadge(
                      e.value.$3,
                      color: e.key == current ? p.accent : null,
                    ),
                    title: Text(
                      tr(e.value.$1, e.value.$2),
                      style: t.titleSmall,
                    ),
                    trailing: e.key == current
                        ? Icon(Icons.check_circle_rounded, color: p.accent)
                        : null,
                    onTap: () {
                      Navigator.of(sheet).pop();
                      m.setSummary(slot, e.key);
                    },
                  ),
                ListTile(
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(16),
                  ),
                  leading: Icon(Icons.search_rounded, color: p.accent),
                  title: Text(
                    tr('Buscar una acción…', 'Search a stock…'),
                    style: t.titleSmall,
                  ),
                  onTap: () async {
                    Navigator.of(sheet).pop();
                    final s = await showSearch(
                      context: context,
                      delegate: StockSearchDelegate(m, mode: SearchMode.pick),
                    );
                    if (s != null) m.setSummary(slot, s);
                  },
                ),
              ],
            ),
          ),
        );
      },
    );

class _HeroQuote extends StatelessWidget {
  final Widget badge;
  final String title, subtitle;
  final String? value;
  final double? change;

  /// Cambio en pesos (solo el dólar), desde el mismo punto que [change]: el
  /// cierre anterior.
  final double? pesos;
  final List<double>? history;
  final List<PricePoint> hourly;
  final String Function(double) format;
  final String? error;
  final Widget? footer;

  /// Botón ⇄ para cambiar este favorito.
  final VoidCallback? onChange;
  const _HeroQuote({
    this.onChange,
    required this.badge,
    required this.title,
    required this.subtitle,
    required this.value,
    required this.format,
    this.change,
    this.pesos,
    this.history,
    this.hourly = const [],
    this.error,
    this.footer,
  });

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    final p = context.pal;
    return PCard(
      padding: const EdgeInsets.all(20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              badge,
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(title, style: t.titleMedium),
                    Text(subtitle, style: t.bodySmall),
                  ],
                ),
              ),
              Column(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  ChangePill(change),
                  if (change != null && hourly.length >= 2) ...[
                    const SizedBox(height: 2),
                    // El dólar se compara con el cierre anterior.
                    Text(
                      pesos == null ? '24 h' : tr('hoy', 'today'),
                      style: t.labelSmall,
                    ),
                  ],
                ],
              ),
              if (onChange != null) ...[
                const SizedBox(width: 6),
                IconButton(
                  tooltip: tr('Cambiar favorito', 'Change favorite'),
                  onPressed: onChange,
                  style: IconButton.styleFrom(
                    backgroundColor: p.surface2,
                    fixedSize: const Size(36, 36),
                  ),
                  icon: const Icon(Icons.swap_horiz_rounded, size: 18),
                ),
              ],
            ],
          ),
          const SizedBox(height: 16),
          value == null
              ? const Skeleton(height: 40, width: 220)
              : FittedBox(
                  fit: BoxFit.scaleDown,
                  alignment: Alignment.centerLeft,
                  child: Text(
                    value!,
                    style: t.displaySmall?.copyWith(fontFeatures: tabular),
                  ),
                ),
          if (pesos != null) ...[const SizedBox(height: 4), PesosChange(pesos)],
          const SizedBox(height: 12),
          if (hourly.length >= 2) ...[
            Text(
              tr('Últimas 24 horas, por hora', 'Last 24 hours, hourly'),
              style: t.labelMedium,
            ),
            const SizedBox(height: 2),
            Text(
              dayRange(hourly, format),
              style: t.labelMedium?.copyWith(
                color: p.text,
                fontFeatures: tabular,
              ),
            ),
            const SizedBox(height: 8),
            SizedBox(height: 150, child: HourlyChart(hourly, format: format)),
          ] else
            SizedBox(
              height: 84,
              child: (history?.length ?? 0) >= 2
                  ? Sparkline(history!)
                  : Center(
                      child: Text(
                        tr(
                          'Recolectando datos en vivo…',
                          'Collecting live data…',
                        ),
                        style: t.bodySmall?.copyWith(color: p.faint),
                      ),
                    ),
            ),
          if (footer != null) ...[
            const SizedBox(height: 12),
            Divider(color: p.border),
            const SizedBox(height: 10),
            footer!,
          ],
          if (error != null)
            Padding(
              padding: const EdgeInsets.only(top: 8),
              child: Text(
                '${tr('No se pudo actualizar', 'Couldn\'t update')}: $error',
                style: t.bodySmall?.copyWith(color: p.down),
              ),
            ),
        ],
      ),
    );
  }
}

class _Stocks extends StatelessWidget {
  final MarketState m;
  const _Stocks(this.m);

  void _add(BuildContext context) => showSearch(
    context: context,
    delegate: StockSearchDelegate(m, mode: SearchMode.add),
  );

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    final p = context.pal;
    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 32),
      children: [
        InkWell(
          borderRadius: BorderRadius.circular(14),
          onTap: () =>
              showSearch(context: context, delegate: StockSearchDelegate(m)),
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 13),
            decoration: BoxDecoration(
              color: p.surface2,
              borderRadius: BorderRadius.circular(14),
            ),
            child: Row(
              children: [
                Icon(Icons.search_rounded, color: p.muted, size: 20),
                const SizedBox(width: 10),
                Text(
                  tr('Buscar cualquier acción', 'Search any stock'),
                  style: t.bodyMedium?.copyWith(color: p.faint),
                ),
              ],
            ),
          ),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(4, 20, 4, 10),
          child: Row(
            children: [
              Expanded(
                child: Text(tr('Mi lista', 'My list'), style: t.titleMedium),
              ),
              Text(
                tr(
                  '${m.symbols.length} de $maxStocks en vivo',
                  '${m.symbols.length} of $maxStocks live',
                ),
                style: t.labelMedium,
              ),
              const SizedBox(width: 12),
              _AddButton(onTap: () => _add(context)),
            ],
          ),
        ),
        PCard(
          padding: const EdgeInsets.symmetric(vertical: 4),
          child: Column(
            children: [
              if (m.symbols.isEmpty)
                Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 24,
                    vertical: 28,
                  ),
                  child: Text(
                    tr(
                      'Tu lista está vacía. Toca el + para escoger hasta '
                          '$maxStocks acciones.',
                      'Your list is empty. Tap + to choose up to '
                          '$maxStocks stocks.',
                    ),
                    style: t.bodyMedium?.copyWith(color: p.muted),
                    textAlign: TextAlign.center,
                  ),
                ),
              for (var i = 0; i < m.symbols.length; i++) ...[
                if (i > 0) Divider(indent: 68, color: p.border),
                Dismissible(
                  key: ValueKey(m.symbols[i]),
                  direction: DismissDirection.endToStart,
                  background: Container(
                    color: p.down.withValues(alpha: 0.2),
                    alignment: Alignment.centerRight,
                    padding: const EdgeInsets.only(right: 20),
                    child: Icon(Icons.delete_outline_rounded, color: p.down),
                  ),
                  onDismissed: (_) => m.removeSymbol(m.symbols[i]),
                  child: _QuoteRow(
                    badge: SymbolBadge(m.symbols[i]),
                    title: m.symbols[i],
                    subtitle:
                        m.nameOf(m.symbols[i]) ??
                        (m.errors[m.symbols[i]] ?? tr('Acción', 'Stock')),
                    price: m.quotes[m.symbols[i]] == null
                        ? null
                        : stockMoney(
                            m.quotes[m.symbols[i]]!.price,
                            m.quotes[m.symbols[i]]!.currency,
                          ),
                    change: m.quotes[m.symbols[i]]?.changePct,
                    history: m.history[m.symbols[i]],
                    onTap: () => openStock(context, m, m.symbols[i]),
                  ),
                ),
              ],
            ],
          ),
        ),
        const SizedBox(height: 14),
        Text(
          tr(
            'Desliza a la izquierda para quitar una acción. Variación del día frente '
                'al cierre anterior. Datos de Yahoo Finance; pueden tener unos minutos de retraso.',
            'Swipe left to remove a stock. Daily change vs. the previous '
                'close. Data from Yahoo Finance; may be delayed a few minutes.',
          ),
          style: t.bodySmall?.copyWith(color: p.faint),
          textAlign: TextAlign.center,
        ),
      ],
    );
  }
}

/// Cuadrito con un "+" para escoger las acciones de Mi lista.
class _AddButton extends StatelessWidget {
  final VoidCallback onTap;
  const _AddButton({required this.onTap});
  @override
  Widget build(BuildContext context) {
    final p = context.pal;
    return Tooltip(
      message: tr('Agregar acciones', 'Add stocks'),
      child: Material(
        color: p.accent,
        borderRadius: BorderRadius.circular(14),
        child: InkWell(
          key: const ValueKey('add-stock'),
          borderRadius: BorderRadius.circular(14),
          onTap: onTap,
          child: const SizedBox.square(
            dimension: 44,
            child: Icon(Icons.add_rounded, color: Colors.white, size: 26),
          ),
        ),
      ),
    );
  }
}

/// Fila de cotización: insignia, nombre, mini gráfico, precio y variación.
class _QuoteRow extends StatelessWidget {
  final Widget badge;
  final String title, subtitle;
  final String? price;
  final double? change;
  final List<double>? history;
  final VoidCallback? onTap;
  const _QuoteRow({
    required this.badge,
    required this.title,
    required this.subtitle,
    required this.price,
    this.change,
    this.history,
    this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    return InkWell(
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
        child: Row(
          children: [
            badge,
            const SizedBox(width: 12),
            Expanded(
              flex: 5,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(title, style: t.titleSmall),
                  Text(
                    subtitle,
                    style: t.bodySmall,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ],
              ),
            ),
            Expanded(
              flex: 3,
              child: SizedBox(
                height: 30,
                child: (history?.length ?? 0) >= 2
                    ? Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 8),
                        child: Sparkline(
                          history!,
                          strokeWidth: 1.5,
                          fill: false,
                        ),
                      )
                    : null,
              ),
            ),
            SizedBox(
              width: 104,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  price == null
                      ? const Skeleton(height: 14, width: 70)
                      : FittedBox(
                          fit: BoxFit.scaleDown,
                          child: Text(
                            price!,
                            style: t.titleSmall?.copyWith(
                              fontFeatures: tabular,
                            ),
                          ),
                        ),
                  const SizedBox(height: 4),
                  ChangePill(change, compact: true),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Abre el detalle de una acción, moneda, índice, materia prima o cripto.
void openStock(
  BuildContext context,
  MarketState m,
  String symbol, {
  String? name,
}) {
  if (!m.symbols.contains(symbol) && !Instrument(symbol).alwaysLive) {
    m.openDetail(symbol);
  }
  Navigator.of(context)
      .push(
        MaterialPageRoute(
          builder: (_) => StockDetailScreen(m: m, symbol: symbol, name: name),
        ),
      )
      .then((_) => m.openDetail(null));
}

/// Qué pasa al tocar un resultado del buscador de acciones.
enum SearchMode {
  /// Abre el detalle.
  open,

  /// Devuelve el símbolo (para elegir un favorito).
  pick,

  /// Agrega o quita la acción de Mi lista sin cerrar el buscador.
  add,
}

class StockSearchDelegate extends SearchDelegate<String?> {
  final MarketState m;
  final SearchMode mode;
  Timer? _debounce;
  StockSearchDelegate(this.m, {this.mode = SearchMode.open})
    : super(
        searchFieldLabel: tr(
          'Ej: Apple, NVDA, Coca-Cola',
          'E.g. Apple, NVDA, Coca-Cola',
        ),
      );

  @override
  ThemeData appBarTheme(BuildContext context) {
    final th = Theme.of(context);
    return th.copyWith(
      inputDecorationTheme: const InputDecorationTheme(
        border: InputBorder.none,
        filled: false,
      ),
    );
  }

  @override
  List<Widget> buildActions(BuildContext context) => [
    IconButton(
      onPressed: () => query = '',
      icon: const Icon(Icons.close_rounded),
    ),
  ];

  @override
  Widget buildLeading(BuildContext context) => IconButton(
    onPressed: () => close(context, null),
    icon: const Icon(Icons.arrow_back_rounded),
  );

  @override
  Widget buildResults(BuildContext context) => _results(context);

  @override
  Widget buildSuggestions(BuildContext context) {
    if (query.trim().isNotEmpty) return _results(context);
    if (mode != SearchMode.add) return const SizedBox.shrink();
    // Sin escribir nada: lo que ya está en la lista y algunas conocidas.
    return _matches(context, [
      for (final s in {...m.symbols, ...stockNames.keys})
        StockMatch(
          s,
          m.nameOf(s) ?? '',
          '',
          exchange: s.endsWith('.CL') ? 'BVC' : null,
        ),
    ]);
  }

  // La búsqueda en curso se conserva mientras no cambie el texto, para no
  // repetirla cada vez que se redibuja la pantalla.
  String? _lastQuery;
  Future<List<StockMatch>>? _search;

  Future<List<StockMatch>> _searchFor(String q) {
    if (q == _lastQuery && _search != null) return _search!;
    _lastQuery = q;
    _debounce?.cancel();
    final completer = Completer<List<StockMatch>>();
    _debounce = Timer(const Duration(milliseconds: 400), () {
      m.api
          .searchStocks(q)
          .then(
            completer.complete,
            onError: (Object e) {
              if (_lastQuery == q) _lastQuery = null; // permite reintentar
              completer.completeError(e);
            },
          );
    });
    return _search = completer.future;
  }

  Widget _results(BuildContext context) {
    final t = Theme.of(context).textTheme;
    return FutureBuilder<List<StockMatch>>(
      future: _searchFor(query.trim()),
      builder: (context, snap) {
        if (snap.connectionState != ConnectionState.done) {
          return const Center(child: CircularProgressIndicator());
        }
        if (snap.hasError) {
          return Center(
            child: Text(
              '${tr('Error al buscar', 'Search error')}: ${snap.error}',
            ),
          );
        }
        // Los de Yahoo primero; luego los conocidos que Yahoo no encontró.
        final found = {for (final r in snap.data!) r.symbol};
        final list = [
          ...snap.data!,
          for (final r in knownStocks(query))
            if (!found.contains(r.symbol)) r,
        ];
        if (list.isEmpty) {
          return Center(
            child: Text(
              tr('Sin resultados', 'No results'),
              style: t.bodyMedium,
            ),
          );
        }
        return _matches(context, list);
      },
    );
  }

  Widget _matches(BuildContext context, List<StockMatch> list) {
    final t = Theme.of(context).textTheme;
    final p = context.pal;
    if (mode != SearchMode.add) {
      return ListView(
        children: [
          for (final r in list)
            _tile(
              context,
              r,
              trailing: Text(r.type, style: t.labelSmall),
              onTap: () => mode == SearchMode.pick
                  ? close(context, r.symbol)
                  : openStock(context, m, r.symbol, name: r.name),
            ),
        ],
      );
    }
    return ListenableBuilder(
      listenable: m,
      builder: (context, _) => Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 4),
            child: Text(
              m.listFull
                  ? tr(
                      'Tu lista está completa: ${m.symbols.length} de '
                          '$maxStocks. Quita una para agregar otra.',
                      'Your list is full: ${m.symbols.length} of '
                          '$maxStocks. Remove one to add another.',
                    )
                  : tr(
                      'Toca las acciones que quieras seguir · '
                          '${m.symbols.length} de $maxStocks',
                      'Tap the stocks you want to follow · '
                          '${m.symbols.length} of $maxStocks',
                    ),
              style: t.bodySmall?.copyWith(
                color: m.listFull ? p.accent : p.muted,
              ),
            ),
          ),
          Expanded(
            child: ListView(
              children: [
                for (final r in list)
                  _tile(
                    context,
                    r,
                    trailing: m.symbols.contains(r.symbol)
                        ? Icon(Icons.check_box_rounded, color: p.accent)
                        : Icon(
                            Icons.add_box_outlined,
                            color: m.listFull ? p.faint : p.text,
                          ),
                    onTap: () => _toggle(context, r),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _tile(
    BuildContext context,
    StockMatch r, {
    required Widget trailing,
    required VoidCallback onTap,
  }) {
    final t = Theme.of(context).textTheme;
    final ex = r.exchange;
    return ListTile(
      key: ValueKey('match-${r.symbol}'),
      leading: SymbolBadge(r.symbol),
      title: Text(r.symbol, style: t.titleSmall),
      subtitle: Text(
        ex == null || ex.isEmpty ? r.name : '${r.name} · $ex',
        style: t.bodySmall,
      ),
      trailing: trailing,
      onTap: onTap,
    );
  }

  Future<void> _toggle(BuildContext context, StockMatch r) async {
    if (m.symbols.contains(r.symbol)) return m.removeSymbol(r.symbol);
    final messenger = ScaffoldMessenger.of(context);
    final msg = await m.addSymbol(r.symbol, name: r.name);
    if (msg == null) return;
    messenger
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(msg)));
  }
}

class _Forex extends StatelessWidget {
  final MarketState m;
  const _Forex(this.m);
  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    final p = context.pal;
    if (m.fxRates.isEmpty) {
      return Center(
        child: m.errors['FX'] != null
            ? Text(
                '${tr('No se pudo cargar', 'Couldn\'t load')}: ${m.errors['FX']}',
              )
            : const CircularProgressIndicator(),
      );
    }
    const cop = FxPair('COP', 'Peso colombiano');
    final pairs = [cop, ...fxPairs];
    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 32),
      children: [
        PCard(
          padding: const EdgeInsets.symmetric(vertical: 4),
          child: Column(
            children: [
              for (var i = 0; i < pairs.length; i++) ...[
                if (i > 0) Divider(indent: 68, color: p.border),
                _QuoteRow(
                  badge: SymbolBadge(pairs[i].code),
                  title: pairs[i].label,
                  subtitle: pairs[i].name,
                  price: pairs[i].priceFrom(m.fxRates) == null
                      ? null
                      : fmtPrice(pairs[i].priceFrom(m.fxRates)!),
                  change: m.fxChangePct(pairs[i]),
                ),
              ],
            ],
          ),
        ),
        const SizedBox(height: 14),
        Text(
          tr(
            'Tasas de referencia de Coinbase, cada 10 segundos; el peso '
                'colombiano, de Yahoo Finance. La variación es desde que '
                'abriste la app.',
            'Coinbase reference rates, every 10 seconds; the Colombian peso '
                'comes from Yahoo Finance. The change is since you opened the '
                'app.',
          ),
          style: t.bodySmall?.copyWith(color: p.faint),
          textAlign: TextAlign.center,
        ),
      ],
    );
  }
}
