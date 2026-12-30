import 'dart:math' as math;

import 'package:fl_chart/fl_chart.dart';
import 'package:material_ui/material_ui.dart';

import '../newsletter/legal.dart';
import '../newsletter/models.dart';
import '../newsletter/newsletter_state.dart';
import '../newsletter/widgets.dart';
import '../ui/format.dart';
import '../ui/kit.dart';
import '../ui/theme.dart';

/// Análisis completo de una empresa de la newsletter.
class NewsletterCompanyScreen extends StatelessWidget {
  final Edicion edicion;
  final Empresa empresa;
  final AparicionAnterior? anterior;
  const NewsletterCompanyScreen({
    super.key,
    required this.edicion,
    required this.empresa,
    this.anterior,
  });

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    final p = context.pal;
    final e = empresa;
    Widget pad(Widget w, [double top = 0]) =>
        Padding(padding: EdgeInsets.fromLTRB(16, top, 16, 0), child: w);
    Widget section(String title, Widget child) => Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [SectionHeader(title), pad(child)],
    );

    final escenarios = [
      for (final n in ['pesim', 'base', 'optim']) ?e.escenario(n),
    ];

    final utilidades = [
      ?_evolucion('Utilidad operativa', e.historia, (y) => y.utilidadOperativa),
      ?_evolucion('Utilidad neta', e.historia, (y) => y.utilidadNeta),
    ];

    return Scaffold(
      appBar: AppBar(title: Text(e.ticker)),
      body: ContentWidth(
        max: 820,
        child: ListView(
          padding: const EdgeInsets.only(bottom: 32),
          children: [
            // Encabezado
            pad(
              Row(
                children: [
                  SymbolBadge(
                    e.ticker,
                    color: etiquetaColor(context, e.etiqueta),
                    size: 52,
                  ),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(e.nombre, style: t.headlineSmall),
                        const SizedBox(height: 2),
                        Text(
                          [e.ticker, ?e.mercado].join(' · '),
                          style: t.bodySmall,
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              8,
            ),
            pad(
              Wrap(
                spacing: 10,
                runSpacing: 8,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  Text(
                    fmtMoney(e.precio, e.moneda),
                    style: t.displaySmall?.copyWith(fontFeatures: tabular),
                  ),
                  ChangePill(e.cambioPct),
                  EtiquetaChip(e.etiqueta, large: true),
                ],
              ),
              16,
            ),
            pad(
              Text(
                'Datos de la edición del ${fechaEdicion(edicion.fecha)}',
                style: t.bodySmall?.copyWith(color: p.faint),
              ),
              6,
            ),

            // La última vez
            if (anterior case final a?)
              pad(
                Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: p.info.withValues(alpha: 0.10),
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(color: p.info.withValues(alpha: 0.3)),
                  ),
                  child: Row(
                    children: [
                      Icon(Icons.history_rounded, color: p.info, size: 20),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Text(
                          'La última vez (${fechaEdicion(a.edicion.fecha)}) '
                          'estaba en ${fmtMoney(a.empresa.precio, a.empresa.moneda)} '
                          'y era ${(a.empresa.etiqueta?.label ?? 'sin etiqueta').toLowerCase()}.',
                          style: t.bodySmall?.copyWith(color: p.text),
                        ),
                      ),
                    ],
                  ),
                ),
                14,
              ),

            // Gráfica de 52 semanas
            if (e.precios52s.length >= 2)
              section(
                'Precio en 52 semanas',
                PCard(
                  padding: const EdgeInsets.fromLTRB(8, 16, 16, 8),
                  child: SizedBox(height: 200, child: _PriceChart(e)),
                ),
              ),

            // Tabla de datos
            section(
              'Datos clave',
              PCard(
                padding: const EdgeInsets.fromLTRB(16, 6, 16, 6),
                child: KeyValueTable([
                  ('Precio', fmtMoney(e.precio, e.moneda)),
                  ('Cambio en la semana', fmtPctN(e.cambioPct)),
                  ('Caída desde el máximo', fmtPctN(e.caidaDesdeMaximoPct)),
                  ('PER futuro', fmtX(e.perFuturo)),
                  ('EV/EBITDA', fmtX(e.evEbitda)),
                  ('Margen bruto', fmtPctN(e.margenBrutoPct)),
                  ('Margen operativo', fmtPctN(e.margenOperativoPct)),
                  ('Margen neto', fmtPctN(e.margenNetoPct)),
                  (
                    'Rango 52 semanas',
                    '${fmtMoney(e.min52s, e.moneda)} – ${fmtMoney(e.max52s, e.moneda)}',
                  ),
                ]),
              ),
            ),

            if (e.queHace.isNotEmpty)
              section('Qué hace', BoldText(e.queHace, style: t.bodyLarge)),
            if (e.quePaso.isNotEmpty)
              section('Qué pasó', BoldText(e.quePaso, style: t.bodyLarge)),
            if (e.rotoORuido.isNotEmpty)
              section(
                '¿Está roto o es ruido?',
                BoldText(e.rotoORuido, style: t.bodyLarge),
              ),
            if (e.loBueno.isNotEmpty)
              section(
                'Lo bueno',
                Bullets(
                  e.loBueno,
                  color: p.up,
                  icon: Icons.add_circle_outline_rounded,
                ),
              ),
            if (e.loQuePreocupa.isNotEmpty)
              section(
                'Lo que preocupa',
                Bullets(
                  e.loQuePreocupa,
                  color: p.down,
                  icon: Icons.remove_circle_outline_rounded,
                ),
              ),

            // Historia financiera
            if (e.historia.length >= 2)
              section(
                'Ingresos y caja libre',
                PCard(
                  padding: const EdgeInsets.fromLTRB(8, 16, 16, 10),
                  child: Column(
                    children: [
                      SizedBox(height: 200, child: _HistoryChart(e.historia)),
                      const SizedBox(height: 8),
                      Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          _Legend(p.info, 'Ingresos'),
                          const SizedBox(width: 16),
                          _Legend(p.accent, 'Caja libre'),
                        ],
                      ),
                      const SizedBox(height: 4),
                      Text(
                        'Millones de ${e.moneda}',
                        style: t.bodySmall?.copyWith(color: p.faint),
                      ),
                    ],
                  ),
                ),
              ),

            if (utilidades.isNotEmpty)
              section(
                'Utilidades',
                PCard(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      KeyValueTable(utilidades),
                      const SizedBox(height: 8),
                      Text(
                        'Millones de ${e.moneda}. La operativa es lo que deja '
                        'el negocio; la neta, lo que queda después de '
                        'intereses e impuestos.',
                        style: t.bodySmall?.copyWith(color: p.faint),
                      ),
                    ],
                  ),
                ),
              ),

            // Cuánto vale
            if (escenarios.isNotEmpty)
              section(
                'Cuánto vale',
                PCard(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      SizedBox(
                        height: 190,
                        child: _ScenarioChart(escenarios, e.precio),
                      ),
                      if (e.precio != null) ...[
                        const SizedBox(height: 6),
                        Row(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Container(width: 16, height: 2, color: p.warn),
                            const SizedBox(width: 6),
                            Text(
                              'Precio hoy: ${fmtMoney(e.precio, e.moneda)}',
                              style: t.bodySmall?.copyWith(color: p.warn),
                            ),
                          ],
                        ),
                      ],
                      const SizedBox(height: 12),
                      for (final s in escenarios)
                        Padding(
                          padding: const EdgeInsets.only(bottom: 10),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                children: [
                                  Expanded(
                                    child: Text(
                                      cap(s.nombre),
                                      style: t.titleSmall,
                                    ),
                                  ),
                                  Text(
                                    fmtMoney(s.valor, e.moneda),
                                    style: t.titleSmall?.copyWith(
                                      fontFeatures: tabular,
                                    ),
                                  ),
                                ],
                              ),
                              if (s.supuestos != null)
                                Text(s.supuestos!, style: t.bodySmall),
                            ],
                          ),
                        ),
                      if (e.tasaDescuentoPct != null)
                        Text(
                          'Tasa de descuento: ${fmtPctN(e.tasaDescuentoPct)}',
                          style: t.bodySmall?.copyWith(color: p.faint),
                        ),
                    ],
                  ),
                ),
              ),

            if (e.numerosLimpios.isNotEmpty)
              section('Números limpios', Bullets(e.numerosLimpios)),

            // Dato curioso: el cálculo al revés
            if (e.calculoAlReves.isNotEmpty)
              section(
                'Dato curioso: el cálculo al revés',
                PCard(
                  color: p.surface2,
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Icon(Icons.lightbulb_outline_rounded, color: p.warn),
                      const SizedBox(width: 10),
                      Expanded(
                        child: BoldText(e.calculoAlReves, style: t.bodyMedium),
                      ),
                    ],
                  ),
                ),
              ),

            if (e.riesgos.isNotEmpty)
              section(
                'Riesgos',
                Bullets(
                  e.riesgos,
                  color: p.warn,
                  icon: Icons.warning_amber_rounded,
                ),
              ),
            if (e.cifrasAVigilar.isNotEmpty)
              section(
                'Cifras a vigilar',
                Bullets(
                  e.cifrasAVigilar,
                  color: p.info,
                  icon: Icons.visibility_outlined,
                ),
              ),

            pad(
              Text(
                recordatorioLegal,
                style: t.bodySmall?.copyWith(color: p.faint),
              ),
              24,
            ),
          ],
        ),
      ),
    );
  }
}

class _Legend extends StatelessWidget {
  final Color color;
  final String text;
  const _Legend(this.color, this.text);
  @override
  Widget build(BuildContext context) => Row(
    mainAxisSize: MainAxisSize.min,
    children: [
      Container(
        width: 10,
        height: 10,
        decoration: BoxDecoration(
          color: color,
          borderRadius: BorderRadius.circular(3),
        ),
      ),
      const SizedBox(width: 6),
      Text(text, style: Theme.of(context).textTheme.bodySmall),
    ],
  );
}

double _niceStep(double range, int ticks) {
  if (range <= 0) return 1;
  final raw = range / ticks;
  final mag = math.pow(10, (math.log(raw) / math.ln10).floor()).toDouble();
  final n = raw / mag;
  final m = n < 1.5 ? 1 : (n < 3 ? 2 : (n < 7 ? 5 : 10));
  return m * mag;
}

String _compact(double v) {
  final a = v.abs();
  if (a >= 1000) return '${fmtNum(v / 1000, dec: a >= 10000 ? 0 : 1)} mil';
  return fmtNum(v, dec: a < 10 ? 1 : 0);
}

class _PriceChart extends StatelessWidget {
  final Empresa e;
  const _PriceChart(this.e);

  @override
  Widget build(BuildContext context) {
    final p = context.pal;
    final pts = e.precios52s;
    final ys = pts.map((x) => x.cierre).toList();
    final lo = ys.reduce(math.min), hi = ys.reduce(math.max);
    final step = _niceStep(hi - lo, 4);
    final minY = (lo / step).floor() * step;
    final maxY = (hi / step).ceil() * step;
    final c = p.change(ys.last - ys.first);
    final labelStyle = TextStyle(
      fontFamily: 'Inter',
      fontSize: 10,
      color: p.faint,
    );
    return LineChart(
      LineChartData(
        minY: minY,
        maxY: maxY,
        gridData: FlGridData(
          drawVerticalLine: false,
          horizontalInterval: step,
          getDrawingHorizontalLine: (_) =>
              FlLine(color: p.border, strokeWidth: 1),
        ),
        borderData: FlBorderData(show: false),
        titlesData: FlTitlesData(
          topTitles: const AxisTitles(),
          rightTitles: const AxisTitles(),
          leftTitles: AxisTitles(
            sideTitles: SideTitles(
              showTitles: true,
              reservedSize: 44,
              interval: step,
              getTitlesWidget: (v, m) => v == m.min || v == m.max
                  ? const SizedBox.shrink()
                  : Text('\$${_compact(v)}', style: labelStyle),
            ),
          ),
          bottomTitles: AxisTitles(
            sideTitles: SideTitles(
              showTitles: true,
              reservedSize: 22,
              interval: (pts.length / 4).ceilToDouble(),
              getTitlesWidget: (v, _) {
                final i = v.toInt();
                if (i < 0 || i >= pts.length) return const SizedBox.shrink();
                final d = pts[i].fecha;
                return Padding(
                  padding: const EdgeInsets.only(top: 6),
                  child: Text(
                    '${monthShort(d)} ${d.year % 100}',
                    style: labelStyle,
                  ),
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
                  '${shortDateEs(pts[s.x.toInt()].fecha)}\n${fmtMoney(s.y, e.moneda)}',
                  TextStyle(
                    fontFamily: 'Inter',
                    fontSize: 12,
                    color: p.text,
                    fontWeight: FontWeight.w600,
                  ),
                ),
            ],
          ),
        ),
        lineBarsData: [
          LineChartBarData(
            spots: [
              for (var i = 0; i < pts.length; i++)
                FlSpot(i.toDouble(), pts[i].cierre),
            ],
            isCurved: true,
            curveSmoothness: 0.2,
            preventCurveOverShooting: true,
            color: c,
            barWidth: 2,
            dotData: const FlDotData(show: false),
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
    );
  }
}

String shortDateEs(DateTime d) => '${d.day} ${monthShort(d)} ${d.year}';

/// Fila con el primer y el último año que traen el dato, o `null` si hay
/// menos de dos: ("Utilidad neta · 2019 a 2025", "de 53 a 174").
(String, String)? _evolucion(
  String nombre,
  List<AnioFinanciero> h,
  double? Function(AnioFinanciero) valor,
) {
  final con = [
    for (final y in h)
      if (valor(y) != null) y,
  ];
  if (con.length < 2) return null;
  String f(AnioFinanciero y) => fmtNum(valor(y)!, dec: 0);
  return (
    '$nombre · ${con.first.anio} a ${con.last.anio}',
    'de ${f(con.first)} a ${f(con.last)}',
  );
}

class _HistoryChart extends StatelessWidget {
  final List<AnioFinanciero> h;
  const _HistoryChart(this.h);

  @override
  Widget build(BuildContext context) {
    final p = context.pal;
    final vals = [
      for (final y in h) ...[y.ingresos ?? 0, y.cajaLibre ?? 0],
    ];
    final hi = vals.reduce(math.max);
    final lo = math.min(0.0, vals.reduce(math.min));
    final step = _niceStep(hi - lo, 4);
    final labelStyle = TextStyle(
      fontFamily: 'Inter',
      fontSize: 10,
      color: p.faint,
    );
    return BarChart(
      BarChartData(
        minY: lo < 0 ? (lo / step).floor() * step : 0,
        maxY: (hi / step).ceil() * step,
        gridData: FlGridData(
          drawVerticalLine: false,
          horizontalInterval: step,
          getDrawingHorizontalLine: (_) =>
              FlLine(color: p.border, strokeWidth: 1),
        ),
        borderData: FlBorderData(show: false),
        titlesData: FlTitlesData(
          topTitles: const AxisTitles(),
          rightTitles: const AxisTitles(),
          leftTitles: AxisTitles(
            sideTitles: SideTitles(
              showTitles: true,
              reservedSize: 44,
              interval: step,
              getTitlesWidget: (v, m) => v == m.max
                  ? const SizedBox.shrink()
                  : Text(_compact(v), style: labelStyle),
            ),
          ),
          bottomTitles: AxisTitles(
            sideTitles: SideTitles(
              showTitles: true,
              reservedSize: 22,
              getTitlesWidget: (v, _) => Padding(
                padding: const EdgeInsets.only(top: 6),
                child: Text("'${h[v.toInt()].anio % 100}", style: labelStyle),
              ),
            ),
          ),
        ),
        barTouchData: BarTouchData(
          touchTooltipData: BarTouchTooltipData(
            getTooltipColor: (_) => p.surface2,
            getTooltipItem: (g, _, rod, ri) => BarTooltipItem(
              '${ri == 0 ? 'Ingresos' : 'Caja libre'} ${h[g.x].anio}\n${fmtNum(rod.toY, dec: 0)}',
              TextStyle(
                fontFamily: 'Inter',
                fontSize: 12,
                color: p.text,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
        ),
        barGroups: [
          for (var i = 0; i < h.length; i++)
            BarChartGroupData(
              x: i,
              barsSpace: 3,
              barRods: [
                BarChartRodData(
                  toY: h[i].ingresos ?? 0,
                  color: p.info,
                  width: 9,
                  borderRadius: BorderRadius.circular(3),
                ),
                BarChartRodData(
                  toY: h[i].cajaLibre ?? 0,
                  color: (h[i].cajaLibre ?? 0) < 0 ? p.down : p.accent,
                  width: 9,
                  borderRadius: BorderRadius.circular(3),
                ),
              ],
            ),
        ],
      ),
    );
  }
}

/// Los 3 escenarios como barras, con una línea en el precio actual.
class _ScenarioChart extends StatelessWidget {
  final List<Escenario> s;
  final double? precio;
  const _ScenarioChart(this.s, this.precio);

  @override
  Widget build(BuildContext context) {
    final p = context.pal;
    final vals = [for (final x in s) x.valor ?? 0, ?precio];
    final hi = vals.reduce(math.max);
    final step = _niceStep(hi, 4);
    final maxY = (hi * 1.12 / step).ceil() * step;
    final labelStyle = TextStyle(
      fontFamily: 'Inter',
      fontSize: 11,
      color: p.muted,
    );
    Color colorFor(String n) => n.startsWith('pesim')
        ? p.down
        : (n.startsWith('optim') ? p.up : p.info);
    return BarChart(
      BarChartData(
        maxY: maxY,
        minY: 0,
        gridData: const FlGridData(show: false),
        borderData: FlBorderData(show: false),
        barTouchData: BarTouchData(
          touchTooltipData: BarTouchTooltipData(
            getTooltipColor: (_) => p.surface2,
            getTooltipItem: (g, _, rod, _) => BarTooltipItem(
              fmtMoney(rod.toY),
              TextStyle(
                fontFamily: 'Inter',
                fontSize: 12,
                color: p.text,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
        ),
        extraLinesData: ExtraLinesData(
          horizontalLines: [
            if (precio != null)
              HorizontalLine(
                y: precio!,
                color: p.warn,
                strokeWidth: 2,
                dashArray: [6, 4],
              ),
          ],
        ),
        titlesData: FlTitlesData(
          topTitles: const AxisTitles(),
          rightTitles: const AxisTitles(),
          leftTitles: const AxisTitles(),
          bottomTitles: AxisTitles(
            sideTitles: SideTitles(
              showTitles: true,
              reservedSize: 24,
              getTitlesWidget: (v, _) => Padding(
                padding: const EdgeInsets.only(top: 6),
                child: Text(cap(s[v.toInt()].nombre), style: labelStyle),
              ),
            ),
          ),
        ),
        barGroups: [
          for (var i = 0; i < s.length; i++)
            BarChartGroupData(
              x: i,
              barRods: [
                BarChartRodData(
                  toY: s[i].valor ?? 0,
                  width: 38,
                  color: colorFor(s[i].nombre.toLowerCase())
                      .withValues(alpha: 0.75),
                  borderRadius: BorderRadius.circular(6),
                ),
              ],
            ),
        ],
      ),
    );
  }
}
