import 'package:material_ui/material_ui.dart';

import '../data/market_api.dart';
import '../market_state.dart';
import '../ui/format.dart';
import '../ui/hourly_chart.dart';
import '../ui/kit.dart';
import '../ui/theme.dart';

/// Detalle de una acción con la gráfica por periodo:
/// Día (por horas), Semana (por días), Mes (días del mes) y Año (por meses).
class StockDetailScreen extends StatefulWidget {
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
  State<StockDetailScreen> createState() => _StockDetailScreenState();
}

class _StockDetailScreenState extends State<StockDetailScreen> {
  ChartRange range = ChartRange.dia;
  final Map<ChartRange, Future<List<PricePoint>>> _charts = {};

  Future<List<PricePoint>> _chart(ChartRange r) =>
      _charts.putIfAbsent(r, () => widget.m.api.stockChart(widget.symbol, r));

  static const _wd = ['lun', 'mar', 'mié', 'jue', 'vie', 'sáb', 'dom'];

  String _label(DateTime d) => switch (range) {
    ChartRange.dia => HourlyChart.hhmm(d),
    ChartRange.semana => '${_wd[d.weekday - 1]} ${d.day}',
    ChartRange.mes => '${d.day} ${monthShort(d)}',
    ChartRange.anio => '${monthShort(d)} ${d.year % 100}',
  };

  String _tooltip(DateTime d) => switch (range) {
    ChartRange.dia => '${d.day} ${monthShort(d)} · ${HourlyChart.hhmm(d)}',
    ChartRange.anio => '${cap(monthShort(d))} ${d.year}',
    _ => '${_wd[d.weekday - 1]} ${d.day} ${monthShort(d)} ${d.year}',
  };

  String _usd(double v) => 'US\$${fmtNum(v)}';

  @override
  Widget build(BuildContext context) {
    final m = widget.m;
    final symbol = widget.symbol;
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
                            widget.name ??
                                stockNames[symbol] ??
                                'Acción de EE. UU.',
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
                        _usd(q.price),
                        style: t.displayMedium?.copyWith(fontFeatures: tabular),
                      ),
                const SizedBox(height: 16),
                Segmented(
                  labels: [for (final r in ChartRange.values) r.label],
                  index: range.index,
                  onChanged: (i) =>
                      setState(() => range = ChartRange.values[i]),
                ),
                const SizedBox(height: 16),
                FutureBuilder<List<PricePoint>>(
                  future: _chart(range),
                  builder: (context, snap) {
                    final pts = snap.data ?? const <PricePoint>[];
                    // Día: frente al cierre anterior. Los demás: desde el
                    // inicio del periodo.
                    final change = range == ChartRange.dia
                        ? q?.changePct
                        : (pts.length >= 2 && pts.first.price != 0
                              ? (pts.last.price / pts.first.price - 1) * 100
                              : null);
                    return Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            ChangePill(change),
                            const SizedBox(width: 8),
                            if (change != null)
                              Text(range.changeLabel, style: t.bodySmall),
                          ],
                        ),
                        if (pts.length >= 2) ...[
                          const SizedBox(height: 6),
                          Text(
                            dayRange(pts, _usd),
                            style: t.labelMedium?.copyWith(
                              fontFeatures: tabular,
                            ),
                          ),
                        ],
                        const SizedBox(height: 12),
                        SizedBox(
                          height: 220,
                          child: pts.length >= 2
                              ? PeriodChart(
                                  pts,
                                  format: _usd,
                                  labelOf: _label,
                                  tooltipOf: _tooltip,
                                )
                              : Center(
                                  child: snap.hasError
                                      ? TextButton(
                                          onPressed: () => setState(
                                            () => _charts.remove(range),
                                          ),
                                          child: const Text(
                                            'No se pudo cargar la gráfica. Reintentar',
                                          ),
                                        )
                                      : snap.connectionState ==
                                            ConnectionState.done
                                      ? Text(
                                          'Sin datos para este periodo',
                                          style: t.bodySmall?.copyWith(
                                            color: p.faint,
                                          ),
                                        )
                                      : const CircularProgressIndicator(),
                                ),
                        ),
                      ],
                    );
                  },
                ),
                const SizedBox(height: 16),
                if (q?.prevClose != null)
                  PCard(
                    child: Row(
                      children: [
                        Expanded(
                          child: Stat(
                            label: 'Cierre anterior',
                            value: _usd(q!.prevClose!),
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
