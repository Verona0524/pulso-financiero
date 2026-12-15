import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../data/market_api.dart';
import '../market_state.dart';
import '../ui/format.dart';
import '../ui/hourly_chart.dart';
import '../ui/kit.dart';
import '../ui/theme.dart';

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
                          child: Text('Mercados', style: t.headlineLarge),
                        ),
                        LiveDot(active: m.running),
                        const SizedBox(width: 6),
                        Text(
                          upd == null
                              ? 'Conectando…'
                              : m.running
                              ? 'En vivo · ${hhmmss(upd)}'
                              : 'Pausado',
                          style: t.labelMedium?.copyWith(fontFeatures: tabular),
                        ),
                      ],
                    ),
                  ),
                  Padding(
                    padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
                    child: Segmented(
                      labels: const ['Resumen', 'Acciones', 'Forex'],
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
  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    final p = context.pal;
    final btc = m.quotes['BTC-USD'];
    final cop = m.quotes['USD-COP'];
    final trm = m.quotes['TRM'];
    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 32),
      children: [
        _HeroQuote(
          badge: const SymbolBadge('USD', color: Color(0xFF3DDC97)),
          title: 'Dólar en Colombia',
          subtitle: 'USD/COP · mercado',
          value: cop == null ? null : '\$${fmtNum(cop.price)}',
          change: m.dayChangePct('USD-COP'),
          history: m.history['USD-COP'],
          hourly: m.dayChart('USD-COP'),
          format: fmtCop,
          error: m.errors['FX'],
          footer: trm == null
              ? null
              : Row(
                  children: [
                    Icon(Icons.verified_outlined, size: 16, color: p.info),
                    const SizedBox(width: 6),
                    Expanded(
                      child: Text(
                        'TRM oficial: \$${fmtNum(trm.price)} · vigente desde ${trm.time.day} ${monthShort(trm.time)}',
                        style: t.bodySmall?.copyWith(fontFeatures: tabular),
                      ),
                    ),
                  ],
                ),
        ),
        const SizedBox(height: 12),
        _HeroQuote(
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
                  'En pesos: \$${fmtNum(btc.price * cop.price, dec: 0)}',
                  style: t.bodySmall?.copyWith(fontFeatures: tabular),
                ),
        ),
        const SizedBox(height: 16),
        Text(
          'Gráficas por hora de las últimas 24 horas; el último punto es el '
          'precio en vivo, que se actualiza cada 10 segundos con la app '
          'abierta. La variación es de 24 horas. Precios de referencia; tu '
          'banco o casa de cambio pueden usar otros.',
          style: t.bodySmall?.copyWith(color: p.faint),
          textAlign: TextAlign.center,
        ),
      ],
    );
  }
}

class _HeroQuote extends StatelessWidget {
  final Widget badge;
  final String title, subtitle;
  final String? value;
  final double? change;
  final List<double>? history;
  final List<PricePoint> hourly;
  final String Function(double) format;
  final String? error;
  final Widget? footer;
  const _HeroQuote({
    required this.badge,
    required this.title,
    required this.subtitle,
    required this.value,
    required this.format,
    this.change,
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
                  if (hourly.length >= 2) ...[
                    const SizedBox(height: 2),
                    Text('24 h', style: t.labelSmall),
                  ],
                ],
              ),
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
          const SizedBox(height: 12),
          if (hourly.length >= 2) ...[
            Row(
              children: [
                Text('Últimas 24 horas, por hora', style: t.labelMedium),
                const Spacer(),
                Text(
                  dayRange(hourly, format),
                  style: t.labelMedium?.copyWith(fontFeatures: tabular),
                ),
              ],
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
                        'Recolectando datos en vivo…',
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
                'No se pudo actualizar: $error',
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

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    final p = context.pal;
    if (m.apiKey.isEmpty) return _KeyPrompt(m);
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
                  'Buscar cualquier acción de EE. UU.',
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
              Expanded(child: Text('Mi lista', style: t.titleMedium)),
              Text(
                '${m.symbols.length} de $maxStocks en vivo',
                style: t.labelMedium,
              ),
            ],
          ),
        ),
        PCard(
          padding: const EdgeInsets.symmetric(vertical: 4),
          child: Column(
            children: [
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
                        stockNames[m.symbols[i]] ??
                        (m.errors[m.symbols[i]] ?? 'Acción de EE. UU.'),
                    price: m.quotes[m.symbols[i]] == null
                        ? null
                        : 'US\$${fmtNum(m.quotes[m.symbols[i]]!.price)}',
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
          'Desliza a la izquierda para quitar una acción. Variación del día frente '
          'al cierre anterior. Datos de Finnhub.',
          style: t.bodySmall?.copyWith(color: p.faint),
          textAlign: TextAlign.center,
        ),
      ],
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
                      : Text(
                          price!,
                          style: t.titleSmall?.copyWith(fontFeatures: tabular),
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

void openStock(
  BuildContext context,
  MarketState m,
  String symbol, {
  String? name,
}) {
  if (!m.symbols.contains(symbol)) m.openDetail(symbol);
  Navigator.of(context)
      .push(
        MaterialPageRoute(
          builder: (_) => StockDetailScreen(m: m, symbol: symbol, name: name),
        ),
      )
      .then((_) => m.openDetail(null));
}

class StockDetailScreen extends StatelessWidget {
  final MarketState m;
  final String symbol;
  final String? name;
  const StockDetailScreen({
    super.key,
    required this.m,
    required this.symbol,
    this.name,
  });

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: m,
      builder: (context, _) {
        final q = m.quotes[symbol];
        final t = Theme.of(context).textTheme;
        final p = context.pal;
        final inList = m.symbols.contains(symbol);
        return Scaffold(
          appBar: AppBar(
            actions: [
              TextButton.icon(
                onPressed: () async {
                  if (inList) {
                    await m.removeSymbol(symbol);
                  } else {
                    final msg = await m.addSymbol(symbol);
                    if (msg != null && context.mounted) {
                      ScaffoldMessenger.of(context)
                          .showSnackBar(SnackBar(content: Text(msg)));
                    }
                  }
                },
                icon: Icon(inList ? Icons.check_rounded : Icons.add_rounded),
                label: Text(inList ? 'En mi lista' : 'Agregar a mi lista'),
              ),
              const SizedBox(width: 8),
            ],
          ),
          body: ContentWidth(
            max: 720,
            child: ListView(
              padding: const EdgeInsets.fromLTRB(20, 0, 20, 32),
              children: [
                Row(
                  children: [
                    SymbolBadge(symbol, size: 52),
                    const SizedBox(width: 14),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(symbol, style: t.headlineMedium),
                          Text(
                            name ?? stockNames[symbol] ?? 'Acción de EE. UU.',
                            style: t.bodySmall,
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 24),
                q == null
                    ? const Skeleton(height: 44, width: 200)
                    : Text(
                        'US\$${fmtNum(q.price)}',
                        style: t.displayMedium?.copyWith(fontFeatures: tabular),
                      ),
                const SizedBox(height: 8),
                Row(
                  children: [
                    ChangePill(q?.changePct),
                    const SizedBox(width: 8),
                    if (q?.changePct != null) Text('hoy', style: t.bodySmall),
                  ],
                ),
                const SizedBox(height: 20),
                SizedBox(
                  height: 180,
                  child: (m.history[symbol]?.length ?? 0) >= 2
                      ? Sparkline(m.history[symbol]!)
                      : Center(
                          child: Text(
                            'Recolectando datos en vivo…',
                            style: t.bodySmall?.copyWith(color: p.faint),
                          ),
                        ),
                ),
                const SizedBox(height: 16),
                if (q?.prevClose != null)
                  PCard(
                    child: Row(
                      children: [
                        Expanded(
                          child: Stat(
                            label: 'Cierre anterior',
                            value: 'US\$${fmtNum(q!.prevClose!)}',
                            valueStyle: t.titleLarge,
                          ),
                        ),
                        Expanded(
                          child: Stat(
                            label: 'Actualizado',
                            value: hhmmss(m.lastUpdate ?? DateTime.now()),
                            valueStyle: t.titleLarge,
                          ),
                        ),
                      ],
                    ),
                  ),
                if (m.errors[symbol] != null)
                  Padding(
                    padding: const EdgeInsets.only(top: 12),
                    child: Text(
                      m.errors[symbol]!,
                      style: t.bodySmall?.copyWith(color: p.down),
                    ),
                  ),
              ],
            ),
          ),
        );
      },
    );
  }
}

class StockSearchDelegate extends SearchDelegate<String?> {
  final MarketState m;
  Timer? _debounce;
  StockSearchDelegate(this.m)
    : super(searchFieldLabel: 'Ej: Apple, NVDA, Coca-Cola');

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
  Widget buildSuggestions(BuildContext context) =>
      query.trim().isEmpty ? const SizedBox.shrink() : _results(context);

  Widget _results(BuildContext context) {
    _debounce?.cancel();
    final completer = Completer<List<StockMatch>>();
    final q = query.trim();
    _debounce = Timer(const Duration(milliseconds: 400), () {
      m.api
          .searchStocks(q, m.apiKey)
          .then(completer.complete, onError: completer.completeError);
    });
    final t = Theme.of(context).textTheme;
    return FutureBuilder<List<StockMatch>>(
      future: completer.future,
      builder: (context, snap) {
        if (snap.hasError) {
          return Center(child: Text('Error al buscar: ${snap.error}'));
        }
        if (!snap.hasData) {
          return const Center(child: CircularProgressIndicator());
        }
        final list = snap.data!;
        if (list.isEmpty) {
          return Center(child: Text('Sin resultados', style: t.bodyMedium));
        }
        return ListView(
          children: [
            for (final r in list)
              ListTile(
                leading: SymbolBadge(r.symbol),
                title: Text(r.symbol, style: t.titleSmall),
                subtitle: Text(r.name, style: t.bodySmall),
                trailing: Text(r.type, style: t.labelSmall),
                onTap: () => openStock(context, m, r.symbol, name: r.name),
              ),
          ],
        );
      },
    );
  }
}

class _KeyPrompt extends StatefulWidget {
  final MarketState m;
  const _KeyPrompt(this.m);
  @override
  State<_KeyPrompt> createState() => _KeyPromptState();
}

class _KeyPromptState extends State<_KeyPrompt> {
  final _ctrl = TextEditingController();
  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    final p = context.pal;
    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 32),
      children: [
        PCard(
          padding: const EdgeInsets.all(24),
          child: Column(
            children: [
              Container(
                width: 56,
                height: 56,
                decoration: BoxDecoration(
                  color: p.accent.withValues(alpha: 0.14),
                  borderRadius: BorderRadius.circular(18),
                ),
                child: Icon(Icons.key_rounded, color: p.accent),
              ),
              const SizedBox(height: 16),
              Text('Activa las acciones en vivo', style: t.titleLarge),
              const SizedBox(height: 8),
              Text(
                'Crea una clave gratuita en finnhub.io ("Get free API key") y '
                'pégala aquí. Se guarda solo en este dispositivo.',
                style: t.bodyMedium?.copyWith(color: p.muted),
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 20),
              TextField(
                controller: _ctrl,
                decoration: const InputDecoration(hintText: 'Clave de Finnhub'),
              ),
              const SizedBox(height: 12),
              SizedBox(
                width: double.infinity,
                child: FilledButton(
                  onPressed: () => widget.m.setApiKey(_ctrl.text),
                  child: const Text('Guardar'),
                ),
              ),
            ],
          ),
        ),
      ],
    );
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
            ? Text('No se pudo cargar: ${m.errors['FX']}')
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
          'Tasas de referencia de Coinbase, cada 10 segundos. La variación es '
          'desde que abriste la app.',
          style: t.bodySmall?.copyWith(color: p.faint),
          textAlign: TextAlign.center,
        ),
      ],
    );
  }
}
