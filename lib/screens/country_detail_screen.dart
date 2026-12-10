import 'package:fl_chart/fl_chart.dart';
import 'package:material_ui/material_ui.dart';

import '../app_state.dart';
import '../data/calendar_data.dart';
import '../models.dart';
import '../ui/format.dart';
import '../ui/kit.dart';
import '../ui/theme.dart';

class CountryDetailScreen extends StatefulWidget {
  final AppState state;
  final Country country;
  const CountryDetailScreen({
    super.key,
    required this.state,
    required this.country,
  });

  @override
  State<CountryDetailScreen> createState() => _CountryDetailScreenState();
}

class _CountryDetailScreenState extends State<CountryDetailScreen> {
  int chart = 0; // 0 inflación anual, 1 inflación mensual, 2 tasa

  @override
  Widget build(BuildContext context) {
    final state = widget.state;
    final country = widget.country;
    return ListenableBuilder(
      listenable: state,
      builder: (context, _) {
        final s = state.data[country.code];
        final t = Theme.of(context).textTheme;
        final p = context.pal;
        final now = DateTime.now();
        final next =
            officialEvents
                .where(
                  (e) =>
                      e.countryCode == country.code &&
                      !e.date.isBefore(DateTime(now.year, now.month, now.day)),
                )
                .toList()
              ..sort((a, b) => a.date.compareTo(b.date));
        final isFav = state.favorite == country.code;

        return Scaffold(
          appBar: AppBar(
            actions: [
              IconButton(
                tooltip: isFav ? 'Es tu país favorito' : 'Marcar como favorito',
                onPressed: () => state.setFavorite(country.code),
                icon: Icon(
                  isFav ? Icons.star_rounded : Icons.star_border_rounded,
                  color: isFav ? p.warn : null,
                ),
              ),
            ],
          ),
          body: s == null
              ? Center(
                  child: state.loading
                      ? const CircularProgressIndicator()
                      : Text(
                          'Sin datos para este país todavía.',
                          style: t.bodyMedium,
                        ),
                )
              : ContentWidth(
                  max: 820,
                  child: ListView(
                    padding: const EdgeInsets.fromLTRB(20, 0, 20, 40),
                    children: [
                      Row(
                        children: [
                          CountryBadge(country.code, size: 52),
                          const SizedBox(width: 16),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(country.name, style: t.headlineLarge),
                                Text(country.centralBank, style: t.bodySmall),
                              ],
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 20),
                      Row(
                        children: [
                          Expanded(
                            child: _MiniStat(
                              label: 'Anual',
                              value: s.lastYoY == null
                                  ? '—'
                                  : fmtPct(s.lastYoY!.value),
                              sub: s.lastYoY == null
                                  ? ''
                                  : monthName(s.lastYoY!.date),
                              change: s.lastYoY != null && s.prevYoY != null
                                  ? s.lastYoY!.value - s.prevYoY!.value
                                  : null,
                            ),
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: _MiniStat(
                              label: 'Mensual',
                              value: s.lastMoM == null
                                  ? '—'
                                  : fmtPct(s.lastMoM!.value),
                              sub: s.lastMoM == null
                                  ? ''
                                  : monthName(s.lastMoM!.date),
                            ),
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: _MiniStat(
                              label: 'Tasa',
                              value: s.currentRate == null
                                  ? '—'
                                  : fmtPct(s.currentRate!.value),
                              sub: country.rateName,
                              change:
                                  s.currentRate != null &&
                                      s.previousRate != null
                                  ? s.currentRate!.value - s.previousRate!.value
                                  : null,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 16),
                      PCard(
                        padding: const EdgeInsets.fromLTRB(16, 16, 16, 12),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Segmented(
                              labels: const [
                                'Inflación anual',
                                'Mensual',
                                'Tasa',
                              ],
                              index: chart,
                              onChanged: (i) => setState(() => chart = i),
                            ),
                            const SizedBox(height: 16),
                            SizedBox(
                              height: 220,
                              child: _HistoryChart(
                                data: [
                                  s.inflationYoY,
                                  s.inflationMoM,
                                  s.policyRate,
                                ][chart],
                                step: chart == 2,
                                bars: chart == 1,
                              ),
                            ),
                            const SizedBox(height: 4),
                            Text('Últimos 3 años', style: t.bodySmall),
                          ],
                        ),
                      ),
                      if (next.isNotEmpty) ...[
                        const SizedBox(height: 16),
                        PCard(
                          child: Row(
                            children: [
                              Container(
                                width: 44,
                                height: 44,
                                decoration: BoxDecoration(
                                  color: p.info.withValues(alpha: 0.14),
                                  borderRadius: BorderRadius.circular(14),
                                ),
                                child: Icon(Icons.gavel_rounded, color: p.info),
                              ),
                              const SizedBox(width: 14),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      'Próxima decisión de tasas',
                                      style: t.titleSmall,
                                    ),
                                    Text(
                                      cap(longDate(next.first.date)),
                                      style: t.bodySmall,
                                    ),
                                  ],
                                ),
                              ),
                              const SizedBox(width: 12),
                              Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 10,
                                  vertical: 4,
                                ),
                                decoration: BoxDecoration(
                                  color: p.warn.withValues(alpha: 0.12),
                                  borderRadius: BorderRadius.circular(99),
                                ),
                                child: Text(
                                  relativeDays(next.first.date),
                                  style: t.labelMedium?.copyWith(
                                    color: p.warn,
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                      const SizedBox(height: 20),
                      Text(
                        'Fuente: Banco de Pagos Internacionales (BIS). Puede haber '
                        'unos días de retraso frente al anuncio oficial.',
                        style: t.bodySmall?.copyWith(color: p.faint),
                        textAlign: TextAlign.center,
                      ),
                    ],
                  ),
                ),
        );
      },
    );
  }
}

class _MiniStat extends StatelessWidget {
  final String label, value, sub;
  final double? change;
  const _MiniStat({
    required this.label,
    required this.value,
    required this.sub,
    this.change,
  });
  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    return PCard(
      padding: const EdgeInsets.all(14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            label.toUpperCase(),
            style: t.labelSmall,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
          const SizedBox(height: 8),
          FittedBox(
            fit: BoxFit.scaleDown,
            alignment: Alignment.centerLeft,
            child: Text(
              value,
              style: t.headlineMedium?.copyWith(fontFeatures: tabular),
            ),
          ),
          const SizedBox(height: 6),
          if (change != null)
            ChangePill(change, suffix: ' pp', neutral: true, compact: true)
          else
            Text(
              sub,
              style: t.bodySmall,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
        ],
      ),
    );
  }
}

class _HistoryChart extends StatelessWidget {
  final List<Observation> data;
  final bool step;
  final bool bars;
  const _HistoryChart({
    required this.data,
    this.step = false,
    this.bars = false,
  });

  @override
  Widget build(BuildContext context) {
    final p = context.pal;
    final t = Theme.of(context).textTheme;
    if (data.length < 2) {
      return Center(child: Text('Sin suficientes datos.', style: t.bodySmall));
    }
    final titles = FlTitlesData(
      topTitles: const AxisTitles(),
      rightTitles: const AxisTitles(),
      leftTitles: AxisTitles(
        sideTitles: SideTitles(
          showTitles: true,
          reservedSize: 44,
          minIncluded: false,
          maxIncluded: false,
          getTitlesWidget: (v, m) => Text(
            '${v.toStringAsFixed(1).replaceAll('.', ',')}%',
            style: t.labelSmall?.copyWith(fontFeatures: tabular),
          ),
        ),
      ),
      bottomTitles: AxisTitles(
        sideTitles: SideTitles(
          showTitles: true,
          reservedSize: 24,
          interval: 6,
          getTitlesWidget: (v, m) {
            final i = v.toInt();
            if (i < 0 || i >= data.length - 3 || v != i.toDouble()) {
              return const SizedBox.shrink();
            }
            final d = data[i].date;
            return Padding(
              padding: const EdgeInsets.only(top: 6),
              child: Text(
                '${monthShort(d)} ${d.year % 100}',
                style: t.labelSmall,
              ),
            );
          },
        ),
      ),
    );
    final grid = FlGridData(
      drawVerticalLine: false,
      getDrawingHorizontalLine: (_) =>
          FlLine(color: p.border, strokeWidth: 1, dashArray: [4, 4]),
    );
    if (bars) {
      return BarChart(
        BarChartData(
          gridData: grid,
          titlesData: titles,
          borderData: FlBorderData(show: false),
          barTouchData: BarTouchData(
            touchTooltipData: BarTouchTooltipData(
              getTooltipColor: (_) => p.surface2,
              getTooltipItem: (g, _, r, _) => BarTooltipItem(
                '${monthName(data[g.x].date)}\n${fmtPct(r.toY)}',
                t.labelMedium!.copyWith(color: p.text),
              ),
            ),
          ),
          barGroups: [
            for (var i = 0; i < data.length; i++)
              BarChartGroupData(
                x: i,
                barRods: [
                  BarChartRodData(
                    toY: data[i].value,
                    width: 5,
                    color: p.change(data[i].value).withValues(alpha: 0.85),
                    borderRadius: BorderRadius.circular(2),
                  ),
                ],
              ),
          ],
        ),
      );
    }
    return LineChart(
      LineChartData(
        gridData: grid,
        titlesData: titles,
        borderData: FlBorderData(show: false),
        lineTouchData: LineTouchData(
          touchTooltipData: LineTouchTooltipData(
            getTooltipColor: (_) => p.surface2,
            getTooltipItems: (spots) => [
              for (final s in spots)
                LineTooltipItem(
                  '${monthName(data[s.x.toInt()].date)}\n${fmtPct(s.y)}',
                  t.labelMedium!.copyWith(color: p.text),
                ),
            ],
          ),
        ),
        lineBarsData: [
          LineChartBarData(
            spots: [
              for (var i = 0; i < data.length; i++)
                FlSpot(i.toDouble(), data[i].value),
            ],
            isStepLineChart: step,
            isCurved: !step,
            preventCurveOverShooting: true,
            color: p.accent,
            barWidth: 2.5,
            isStrokeCapRound: true,
            dotData: FlDotData(
              show: true,
              checkToShowDot: (s, _) => s.x == data.length - 1,
              getDotPainter: (_, _, _, _) => FlDotCirclePainter(
                radius: 4,
                color: p.accent,
                strokeWidth: 3,
                strokeColor: p.surface,
              ),
            ),
            belowBarData: BarAreaData(
              show: true,
              gradient: LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: [
                  p.accent.withValues(alpha: 0.25),
                  p.accent.withValues(alpha: 0),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}
