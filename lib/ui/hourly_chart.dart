import 'dart:math' as math;

import 'package:fl_chart/fl_chart.dart';
import 'package:material_ui/material_ui.dart';

import '../data/market_api.dart';
import 'format.dart';
import 'theme.dart';
import '../i18n.dart';

/// Gráfica del día por hora (últimas 24 h), con las horas abajo y el precio
/// al tocar.
class HourlyChart extends StatelessWidget {
  final List<PricePoint> points;
  final String Function(double) format;
  const HourlyChart(this.points, {super.key, required this.format});

  static String hhmm(DateTime d) =>
      '${d.hour.toString().padLeft(2, '0')}:${d.minute.toString().padLeft(2, '0')}';

  @override
  Widget build(BuildContext context) {
    final p = context.pal;
    if (points.length < 2) return const SizedBox.shrink();
    final t0 = points.first.time;
    double x(DateTime d) => d.difference(t0).inMinutes / 60;
    final ys = points.map((e) => e.price).toList();
    final lo = ys.reduce(math.min), hi = ys.reduce(math.max);
    final pad = hi == lo ? hi * 0.001 + 1 : (hi - lo) * 0.12;
    final c = p.change(ys.last - ys.first);
    final maxX = x(points.last.time);
    final label = TextStyle(fontFamily: 'Inter', fontSize: 10, color: p.faint);
    // Una marca cada 6 horas en punto.
    final firstMark = DateTime(t0.year, t0.month, t0.day, t0.hour + 1);
    return LineChart(
      LineChartData(
        minX: 0,
        maxX: maxX,
        minY: lo - pad,
        maxY: hi + pad,
        gridData: FlGridData(
          drawHorizontalLine: false,
          verticalInterval: 6,
          getDrawingVerticalLine: (_) =>
              FlLine(color: p.border, strokeWidth: 1, dashArray: [3, 4]),
        ),
        borderData: FlBorderData(show: false),
        titlesData: FlTitlesData(
          topTitles: const AxisTitles(),
          rightTitles: const AxisTitles(),
          leftTitles: const AxisTitles(),
          bottomTitles: AxisTitles(
            sideTitles: SideTitles(
              showTitles: true,
              reservedSize: 20,
              interval: 1,
              getTitlesWidget: (v, meta) {
                final d = t0.add(Duration(minutes: (v * 60).round()));
                final rounded = DateTime(d.year, d.month, d.day, d.hour);
                final h = rounded.difference(firstMark).inHours;
                if (v == meta.min || v == meta.max || h % 6 != 0) {
                  return const SizedBox.shrink();
                }
                return Padding(
                  padding: const EdgeInsets.only(top: 4),
                  child: Text(hhmm(rounded), style: label),
                );
              },
            ),
          ),
        ),
        lineTouchData: LineTouchData(
          touchTooltipData: LineTouchTooltipData(
            getTooltipColor: (_) => p.surface2,
            getTooltipItems: (spots) => [
              for (final s in spots)
                LineTooltipItem(
                  '${hhmm(points[s.spotIndex].time)}\n${format(s.y)}',
                  TextStyle(
                    fontFamily: 'Inter',
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                    color: p.text,
                    fontFeatures: tabular,
                  ),
                ),
            ],
          ),
        ),
        lineBarsData: [
          LineChartBarData(
            spots: [for (final e in points) FlSpot(x(e.time), e.price)],
            isCurved: true,
            curveSmoothness: 0.2,
            preventCurveOverShooting: true,
            color: c,
            barWidth: 2,
            dotData: FlDotData(
              checkToShowDot: (s, _) => s.x == maxX,
              getDotPainter: (_, _, _, _) => FlDotCirclePainter(
                radius: 3.5,
                color: c,
                strokeWidth: 2,
                strokeColor: p.surface,
              ),
            ),
            belowBarData: BarAreaData(
              show: true,
              gradient: LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: [c.withValues(alpha: 0.25), c.withValues(alpha: 0)],
              ),
            ),
          ),
        ],
      ),
      duration: const Duration(milliseconds: 250),
    );
  }
}

/// Mínimo y máximo del día en una línea: "Mín. 3.890 · Máx. 3.925".
String dayRange(List<PricePoint> pts, String Function(double) f) {
  if (pts.isEmpty) return '';
  final ys = pts.map((e) => e.price);
  return '${tr('Mín.', 'Low')} ${f(ys.reduce(math.min))} · ${tr('Máx.', 'High')} ${f(ys.reduce(math.max))}';
}

String fmtUsd(double v) => 'US\$${fmtNum(v, dec: 0)}';
String fmtCop(double v) => '\$${fmtNum(v)}';

/// Gráfica de precios por periodo (día, semana, mes o año). Los puntos van
/// uno al lado del otro (sin huecos de noches o fines de semana) y abajo se
/// marcan algunas fechas u horas con [labelOf].
class PeriodChart extends StatelessWidget {
  final List<PricePoint> points;
  final String Function(double) format;
  final String Function(DateTime) labelOf;
  final String Function(DateTime) tooltipOf;
  const PeriodChart(
    this.points, {
    super.key,
    required this.format,
    required this.labelOf,
    required this.tooltipOf,
  });

  @override
  Widget build(BuildContext context) {
    final p = context.pal;
    if (points.length < 2) return const SizedBox.shrink();
    final ys = points.map((e) => e.price).toList();
    final lo = ys.reduce(math.min), hi = ys.reduce(math.max);
    final pad = hi == lo ? hi * 0.001 + 1 : (hi - lo) * 0.12;
    final c = p.change(ys.last - ys.first);
    final n = points.length;
    final every = math.max(1, (n / 4).ceil());
    final label = TextStyle(fontFamily: 'Inter', fontSize: 10, color: p.faint);
    return LineChart(
      LineChartData(
        minX: 0,
        maxX: (n - 1).toDouble(),
        minY: lo - pad,
        maxY: hi + pad,
        gridData: FlGridData(
          drawVerticalLine: false,
          horizontalInterval: (hi - lo + 2 * pad) / 4,
          getDrawingHorizontalLine: (_) =>
              FlLine(color: p.border, strokeWidth: 1, dashArray: [3, 4]),
        ),
        borderData: FlBorderData(show: false),
        titlesData: FlTitlesData(
          topTitles: const AxisTitles(),
          leftTitles: const AxisTitles(),
          rightTitles: AxisTitles(
            sideTitles: SideTitles(
              showTitles: true,
              reservedSize: 56,
              interval: (hi - lo + 2 * pad) / 4,
              getTitlesWidget: (v, meta) => v == meta.min || v == meta.max
                  ? const SizedBox.shrink()
                  : Padding(
                      padding: const EdgeInsets.only(left: 6),
                      child: Text(fmtNum(v), style: label),
                    ),
            ),
          ),
          bottomTitles: AxisTitles(
            sideTitles: SideTitles(
              showTitles: true,
              reservedSize: 22,
              interval: 1,
              getTitlesWidget: (v, meta) {
                final i = v.round();
                if (v != i || i % every != 0 || i >= n) {
                  return const SizedBox.shrink();
                }
                return Padding(
                  padding: const EdgeInsets.only(top: 6),
                  child: Text(labelOf(points[i].time), style: label),
                );
              },
            ),
          ),
        ),
        lineTouchData: LineTouchData(
          touchTooltipData: LineTouchTooltipData(
            getTooltipColor: (_) => p.surface2,
            getTooltipItems: (spots) => [
              for (final s in spots)
                LineTooltipItem(
                  '${tooltipOf(points[s.spotIndex].time)}\n${format(s.y)}',
                  TextStyle(
                    fontFamily: 'Inter',
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                    color: p.text,
                    fontFeatures: tabular,
                  ),
                ),
            ],
          ),
        ),
        lineBarsData: [
          LineChartBarData(
            spots: [
              for (var i = 0; i < n; i++) FlSpot(i.toDouble(), points[i].price),
            ],
            isCurved: true,
            curveSmoothness: 0.2,
            preventCurveOverShooting: true,
            color: c,
            barWidth: 2,
            dotData: FlDotData(show: n <= 31),
            belowBarData: BarAreaData(
              show: true,
              gradient: LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: [c.withValues(alpha: 0.25), c.withValues(alpha: 0)],
              ),
            ),
          ),
        ],
      ),
      duration: const Duration(milliseconds: 250),
    );
  }
}
