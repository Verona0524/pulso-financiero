import 'package:fl_chart/fl_chart.dart';
import 'package:material_ui/material_ui.dart';

import '../app_state.dart';
import '../data/calendar_data.dart';
import '../models.dart';
import '../widgets/common.dart';

class CountryDetailScreen extends StatelessWidget {
  final AppState state;
  final Country country;
  const CountryDetailScreen({
    super.key,
    required this.state,
    required this.country,
  });

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: state,
      builder: (context, _) {
        final s = state.data[country.code];
        final t = Theme.of(context).textTheme;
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
        return Scaffold(
          appBar: AppBar(title: Text('${country.flag}  ${country.name}')),
          body: s == null
              ? Center(
                  child: state.loading
                      ? const CircularProgressIndicator()
                      : const Text('Sin datos para este país todavía.'),
                )
              : ListView(
                  padding: const EdgeInsets.all(12),
                  children: [
                    Wrap(
                      spacing: 12,
                      runSpacing: 12,
                      children: [
                        _Tile(
                          'Inflación anual',
                          s.lastYoY == null ? '—' : fmtPct(s.lastYoY!.value),
                          s.lastYoY == null ? '' : monthName(s.lastYoY!.date),
                        ),
                        _Tile(
                          'Inflación mensual',
                          s.lastMoM == null ? '—' : fmtPct(s.lastMoM!.value),
                          s.lastMoM == null ? '' : monthName(s.lastMoM!.date),
                        ),
                        _Tile(
                          country.rateName,
                          s.currentRate == null
                              ? '—'
                              : fmtPct(s.currentRate!.value),
                          s.currentRate == null
                              ? ''
                              : 'al ${shortDate(s.currentRate!.date)}',
                        ),
                      ],
                    ),
                    if (next.isNotEmpty)
                      Card(
                        child: ListTile(
                          leading: const Icon(Icons.event),
                          title: const Text('Próxima decisión de tasas'),
                          subtitle: Text(
                            '${shortDate(next.first.date)} · ${country.centralBank}',
                          ),
                        ),
                      ),
                    const SizedBox(height: 16),
                    Text(
                      'Inflación anual (últimos 3 años)',
                      style: t.titleMedium,
                    ),
                    _Chart(s.inflationYoY),
                    const SizedBox(height: 16),
                    Text(
                      '${country.rateName} (últimos 3 años)',
                      style: t.titleMedium,
                    ),
                    _Chart(s.policyRate, step: true),
                    const SourceNote(),
                  ],
                ),
        );
      },
    );
  }
}

class _Tile extends StatelessWidget {
  final String label, value, sub;
  const _Tile(this.label, this.value, this.sub);
  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    return SizedBox(
      width: 170,
      child: Card(
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(label, style: t.labelMedium),
              Text(value, style: t.headlineSmall),
              Text(sub, style: t.bodySmall),
            ],
          ),
        ),
      ),
    );
  }
}

class _Chart extends StatelessWidget {
  final List<Observation> data;
  final bool step;
  const _Chart(this.data, {this.step = false});

  @override
  Widget build(BuildContext context) {
    if (data.length < 2) {
      return const Padding(
        padding: EdgeInsets.all(16),
        child: Text('Sin suficientes datos.'),
      );
    }
    final color = Theme.of(context).colorScheme.primary;
    final spots = [
      for (var i = 0; i < data.length; i++) FlSpot(i.toDouble(), data[i].value),
    ];
    return SizedBox(
      height: 200,
      child: Padding(
        padding: const EdgeInsets.only(top: 12, right: 12),
        child: LineChart(
          LineChartData(
            gridData: const FlGridData(drawVerticalLine: false),
            borderData: FlBorderData(show: false),
            titlesData: FlTitlesData(
              topTitles: const AxisTitles(),
              rightTitles: const AxisTitles(),
              leftTitles: AxisTitles(
                sideTitles: SideTitles(
                  showTitles: true,
                  reservedSize: 40,
                  getTitlesWidget: (v, m) => Text(
                    '${v.toStringAsFixed(1)}%',
                    style: const TextStyle(fontSize: 10),
                  ),
                ),
              ),
              bottomTitles: AxisTitles(
                sideTitles: SideTitles(
                  showTitles: true,
                  interval: 12,
                  getTitlesWidget: (v, m) {
                    final i = v.toInt();
                    if (i < 0 || i >= data.length) {
                      return const SizedBox.shrink();
                    }
                    final d = data[i].date;
                    return Text(
                      '${d.month}/${d.year % 100}',
                      style: const TextStyle(fontSize: 10),
                    );
                  },
                ),
              ),
            ),
            lineTouchData: LineTouchData(
              touchTooltipData: LineTouchTooltipData(
                getTooltipItems: (spots) => [
                  for (final s in spots)
                    LineTooltipItem(
                      '${monthName(data[s.x.toInt()].date)}\n${fmtPct(s.y)}',
                      const TextStyle(color: Colors.white, fontSize: 12),
                    ),
                ],
              ),
            ),
            lineBarsData: [
              LineChartBarData(
                spots: spots,
                isStepLineChart: step,
                color: color,
                barWidth: 2,
                dotData: const FlDotData(show: false),
                belowBarData: BarAreaData(
                  show: true,
                  color: color.withValues(alpha: 0.12),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
