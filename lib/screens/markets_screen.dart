import 'dart:async';

import 'package:fl_chart/fl_chart.dart';
import 'package:material_ui/material_ui.dart';

import '../data/market_api.dart';
import '../market_state.dart';

String fmtNum(double v, {int dec = 2}) {
  final s = v.toStringAsFixed(dec);
  final parts = s.split('.');
  final intPart = parts[0].replaceAllMapped(
    RegExp(r'(\d)(?=(\d{3})+$)'),
    (m) => '${m[1]}.',
  );
  return parts.length > 1 ? '$intPart,${parts[1]}' : intPart;
}

String fmtChange(double? v) => v == null
    ? ''
    : '${v >= 0 ? '+' : ''}${v.toStringAsFixed(2).replaceAll('.', ',')}%';

Color changeColor(BuildContext c, double? v) => v == null || v == 0
    ? Theme.of(c).colorScheme.onSurfaceVariant
    : v > 0
    ? Colors.green.shade600
    : Colors.red.shade600;

class MarketsScreen extends StatefulWidget {
  final MarketState market;
  const MarketsScreen({super.key, required this.market});
  @override
  State<MarketsScreen> createState() => _MarketsScreenState();
}

class _MarketsScreenState extends State<MarketsScreen> {
  @override
  Widget build(BuildContext context) {
    return DefaultTabController(
      length: 3,
      child: ListenableBuilder(
        listenable: widget.market,
        builder: (context, _) {
          final m = widget.market;
          final upd = m.lastUpdate;
          return Scaffold(
            appBar: AppBar(
              title: const Text('Mercados'),
              actions: [
                if (upd != null)
                  Padding(
                    padding: const EdgeInsets.only(right: 16),
                    child: Row(
                      children: [
                        Icon(
                          Icons.circle,
                          size: 8,
                          color: m.running ? Colors.green : Colors.grey,
                        ),
                        const SizedBox(width: 6),
                        Text(
                          '${upd.hour.toString().padLeft(2, '0')}:'
                          '${upd.minute.toString().padLeft(2, '0')}:'
                          '${upd.second.toString().padLeft(2, '0')}',
                          style: Theme.of(context).textTheme.bodySmall,
                        ),
                      ],
                    ),
                  ),
              ],
              bottom: const TabBar(
                tabs: [
                  Tab(text: 'Resumen'),
                  Tab(text: 'Acciones EE. UU.'),
                  Tab(text: 'Forex'),
                ],
              ),
            ),
            body: TabBarView(children: [_Summary(m), _Stocks(m), _Forex(m)]),
          );
        },
      ),
    );
  }
}

class _Summary extends StatelessWidget {
  final MarketState m;
  const _Summary(this.m);
  @override
  Widget build(BuildContext context) {
    final btc = m.quotes['BTC-USD'];
    final cop = m.quotes['USD-COP'];
    final trm = m.quotes['TRM'];
    return ListView(
      padding: const EdgeInsets.all(12),
      children: [
        _BigCard(
          title: 'Bitcoin',
          subtitle: 'BTC/USD · Coinbase',
          value: btc == null ? '—' : 'US\$ ${fmtNum(btc.price)}',
          change: m.sessionChangePct('BTC-USD'),
          changeLabel: 'desde que abriste la app',
          history: m.history['BTC-USD'],
          error: m.errors['BTC-USD'],
        ),
        _BigCard(
          title: 'Dólar en Colombia',
          subtitle: 'USD/COP · tasa de mercado (Coinbase)',
          value: cop == null ? '—' : '\$ ${fmtNum(cop.price)}',
          change: m.sessionChangePct('USD-COP'),
          changeLabel: 'desde que abriste la app',
          history: m.history['USD-COP'],
          error: m.errors['FX'],
          extra: trm == null
              ? null
              : 'TRM oficial vigente: \$ ${fmtNum(trm.price)} '
                    '(desde ${trm.time.day}/${trm.time.month}/${trm.time.year})',
        ),
        if (btc != null && cop != null)
          Card(
            child: ListTile(
              title: const Text('Bitcoin en pesos'),
              subtitle: const Text('Calculado: BTC/USD × USD/COP'),
              trailing: Text(
                '\$ ${fmtNum(btc.price * cop.price, dec: 0)}',
                style: Theme.of(context).textTheme.titleMedium,
              ),
            ),
          ),
        Padding(
          padding: const EdgeInsets.all(12),
          child: Text(
            'Se actualiza cada 10 segundos mientras la app está abierta. '
            'Precios de referencia; pueden diferir de los de tu banco o casa de cambio.',
            style: Theme.of(context).textTheme.bodySmall,
            textAlign: TextAlign.center,
          ),
        ),
      ],
    );
  }
}

class _BigCard extends StatelessWidget {
  final String title, subtitle, value, changeLabel;
  final double? change;
  final List<double>? history;
  final String? error, extra;
  const _BigCard({
    required this.title,
    required this.subtitle,
    required this.value,
    required this.change,
    required this.changeLabel,
    this.history,
    this.error,
    this.extra,
  });

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(title, style: t.titleMedium),
            Text(subtitle, style: t.bodySmall),
            const SizedBox(height: 8),
            Wrap(
              spacing: 12,
              crossAxisAlignment: WrapCrossAlignment.end,
              children: [
                Text(value, style: t.headlineMedium),
                if (change != null)
                  Text(
                    '${fmtChange(change)} $changeLabel',
                    style: t.bodySmall?.copyWith(
                      color: changeColor(context, change),
                    ),
                  ),
              ],
            ),
            if (history != null && history!.length >= 2)
              SizedBox(height: 60, child: Sparkline(history!)),
            if (extra != null)
              Padding(
                padding: const EdgeInsets.only(top: 8),
                child: Text(extra!, style: t.bodyMedium),
              ),
            if (error != null)
              Padding(
                padding: const EdgeInsets.only(top: 8),
                child: Text(
                  'No se pudo actualizar: $error',
                  style: t.bodySmall?.copyWith(
                    color: Theme.of(context).colorScheme.error,
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

class Sparkline extends StatelessWidget {
  final List<double> values;
  const Sparkline(this.values, {super.key});
  @override
  Widget build(BuildContext context) {
    final color = values.last >= values.first
        ? Colors.green.shade600
        : Colors.red.shade600;
    return LineChart(
      LineChartData(
        gridData: const FlGridData(show: false),
        titlesData: const FlTitlesData(show: false),
        borderData: FlBorderData(show: false),
        lineTouchData: const LineTouchData(enabled: false),
        lineBarsData: [
          LineChartBarData(
            spots: [
              for (var i = 0; i < values.length; i++)
                FlSpot(i.toDouble(), values[i]),
            ],
            color: color,
            barWidth: 2,
            dotData: const FlDotData(show: false),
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
    if (m.apiKey.isEmpty) return _KeyPrompt(m);
    return ListView(
      children: [
        Padding(
          padding: const EdgeInsets.all(12),
          child: FilledButton.tonalIcon(
            onPressed: () =>
                showSearch(context: context, delegate: StockSearchDelegate(m)),
            icon: const Icon(Icons.search),
            label: const Text('Buscar cualquier acción de EE. UU.'),
          ),
        ),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16),
          child: Text(
            'Mi lista (${m.symbols.length}/$maxStocks, en vivo)',
            style: Theme.of(context).textTheme.titleSmall,
          ),
        ),
        for (final s in m.symbols)
          Dismissible(
            key: ValueKey(s),
            direction: DismissDirection.endToStart,
            background: Container(
              color: Colors.red,
              alignment: Alignment.centerRight,
              padding: const EdgeInsets.only(right: 16),
              child: const Icon(Icons.delete, color: Colors.white),
            ),
            onDismissed: (_) => m.removeSymbol(s),
            child: _StockTile(m, s),
          ),
        Padding(
          padding: const EdgeInsets.all(16),
          child: Text(
            'Desliza a la izquierda para quitar una acción. Datos de Finnhub '
            '(plan gratuito). Toca una acción para ver el detalle.',
            style: Theme.of(context).textTheme.bodySmall,
            textAlign: TextAlign.center,
          ),
        ),
      ],
    );
  }
}

class _StockTile extends StatelessWidget {
  final MarketState m;
  final String symbol;
  const _StockTile(this.m, this.symbol);
  @override
  Widget build(BuildContext context) {
    final q = m.quotes[symbol];
    final err = m.errors[symbol];
    return ListTile(
      title: Text(symbol),
      subtitle: Text(stockNames[symbol] ?? (err ?? '')),
      trailing: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        crossAxisAlignment: CrossAxisAlignment.end,
        children: [
          Text(
            q == null ? '—' : 'US\$ ${fmtNum(q.price)}',
            style: Theme.of(context).textTheme.titleMedium,
          ),
          Text(
            fmtChange(q?.changePct),
            style: TextStyle(color: changeColor(context, q?.changePct)),
          ),
        ],
      ),
      onTap: () => openStock(context, m, symbol),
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
        final inList = m.symbols.contains(symbol);
        return Scaffold(
          appBar: AppBar(
            title: Text(symbol),
            actions: [
              IconButton(
                tooltip: inList ? 'Quitar de mi lista' : 'Agregar a mi lista',
                icon: Icon(inList ? Icons.star : Icons.star_border),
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
              ),
            ],
          ),
          body: ListView(
            padding: const EdgeInsets.all(16),
            children: [
              Text(name ?? stockNames[symbol] ?? symbol, style: t.titleMedium),
              const SizedBox(height: 8),
              Text(
                q == null ? 'Cargando…' : 'US\$ ${fmtNum(q.price)}',
                style: t.displaySmall,
              ),
              if (q?.changePct != null)
                Text(
                  '${fmtChange(q!.changePct)} hoy',
                  style: t.titleMedium?.copyWith(
                    color: changeColor(context, q.changePct),
                  ),
                ),
              if (q?.prevClose != null)
                Text('Cierre anterior: US\$ ${fmtNum(q!.prevClose!)}'),
              if (m.errors[symbol] != null)
                Text(
                  m.errors[symbol]!,
                  style: TextStyle(color: Theme.of(context).colorScheme.error),
                ),
              const SizedBox(height: 16),
              if ((m.history[symbol]?.length ?? 0) >= 2)
                SizedBox(height: 160, child: Sparkline(m.history[symbol]!)),
              const SizedBox(height: 8),
              Text(
                'Se actualiza cada 10 segundos mientras esta pantalla está abierta.',
                style: t.bodySmall,
              ),
            ],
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
  List<Widget> buildActions(BuildContext context) => [
    IconButton(onPressed: () => query = '', icon: const Icon(Icons.clear)),
  ];

  @override
  Widget buildLeading(BuildContext context) => IconButton(
    onPressed: () => close(context, null),
    icon: const Icon(Icons.arrow_back),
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
        if (list.isEmpty) return const Center(child: Text('Sin resultados'));
        return ListView(
          children: [
            for (final r in list)
              ListTile(
                title: Text(r.symbol),
                subtitle: Text(r.name),
                trailing: Text(
                  r.type,
                  style: Theme.of(context).textTheme.bodySmall,
                ),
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
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        const Icon(Icons.key, size: 40),
        const SizedBox(height: 12),
        const Text(
          'Para ver acciones de EE. UU. en vivo necesitas una clave gratuita de '
          'Finnhub. Créala en finnhub.io (botón "Get free API key") y pégala aquí. '
          'Se guarda solo en este dispositivo.',
          textAlign: TextAlign.center,
        ),
        const SizedBox(height: 16),
        TextField(
          controller: _ctrl,
          decoration: const InputDecoration(
            labelText: 'Clave de Finnhub',
            border: OutlineInputBorder(),
          ),
        ),
        const SizedBox(height: 12),
        FilledButton(
          onPressed: () => widget.m.setApiKey(_ctrl.text),
          child: const Text('Guardar'),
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
    if (m.fxRates.isEmpty) {
      return Center(
        child: m.errors['FX'] != null
            ? Text('No se pudo cargar: ${m.errors['FX']}')
            : const CircularProgressIndicator(),
      );
    }
    final cop = const FxPair('COP', 'Peso colombiano');
    return ListView(
      children: [
        for (final p in [cop, ...fxPairs])
          Builder(
            builder: (context) {
              final price = p.priceFrom(m.fxRates);
              final ch = m.fxChangePct(p);
              final dec = price == null ? 2 : (price >= 100 ? 2 : 4);
              return ListTile(
                title: Text(p.label),
                subtitle: Text(p.name),
                trailing: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    Text(
                      price == null ? '—' : fmtNum(price, dec: dec),
                      style: Theme.of(context).textTheme.titleMedium,
                    ),
                    Text(
                      fmtChange(ch),
                      style: TextStyle(color: changeColor(context, ch)),
                    ),
                  ],
                ),
              );
            },
          ),
        Padding(
          padding: const EdgeInsets.all(16),
          child: Text(
            'Tasas de referencia de Coinbase, actualizadas cada 10 segundos. '
            'La variación es desde que abriste la app.',
            style: Theme.of(context).textTheme.bodySmall,
            textAlign: TextAlign.center,
          ),
        ),
      ],
    );
  }
}
