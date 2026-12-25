import 'dart:math' as math;

import 'package:fl_chart/fl_chart.dart';
import 'package:material_ui/material_ui.dart';

import '../data/market_api.dart';
import '../instruments.dart';
import '../market_state.dart';
import '../ui/dollar_source.dart';
import '../ui/format.dart';
import '../ui/hourly_chart.dart';
import '../ui/kit.dart';
import '../ui/theme.dart';
import '../i18n.dart';
import 'stock_profile_sections.dart';

/// Detalle de una acción, moneda, índice o cripto: nombre y precio grandes, gráfica limpia de borde a
/// borde y el selector de periodo debajo (1D, 1S, 1M, 6M, 1A, 5A, Máx).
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
  late final _inst = Instrument(widget.symbol);
  ChartRange range = ChartRange.dia;
  final Map<ChartRange, Future<List<PricePoint>>> _charts = {};

  Future<List<PricePoint>> _chart(ChartRange r) => _charts.putIfAbsent(
    r,
    () => _load(r),
  );

  /// Periodos cuya gráfica falló: se vuelven a pedir solos.
  final Set<ChartRange> _failed = {};

  Future<List<PricePoint>> _load(ChartRange r) async {
    try {
      return await widget.m.api.stockChart(_inst.chartSymbol, r);
    } catch (_) {
      _failed.add(r);
      rethrow;
    }
  }

  void _reload() {
    // Con llaves: setState no acepta una función que devuelva un Future.
    setState(() {
      _failed.remove(range);
      _charts.remove(range);
    });
  }

  /// Con cada actualización de precios (10 s) reintenta la gráfica que falló.
  void _onMarketUpdate() {
    if (mounted && _failed.contains(range)) _reload();
  }

  @override
  void initState() {
    super.initState();
    widget.m.addListener(_onMarketUpdate);
  }

  @override
  void dispose() {
    widget.m.removeListener(_onMarketUpdate);
    super.dispose();
  }

  String _tooltip(DateTime d) => switch (range) {
    ChartRange.dia => HourlyChart.hhmm(d),
    ChartRange.semana ||
    ChartRange.mes ||
    ChartRange.seisMeses => '${weekdayShort(d)} ${d.day} ${monthShort(d)}',
    _ => '${cap(monthShort(d))} ${d.year}',
  };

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
        final name = widget.name ?? _inst.name ?? m.nameOf(symbol);
        String money(double v) => _inst.format(v, currency: q?.currency);
        String plain(double v) => fmtNum(v, dec: _inst.isFx ? 4 : 2);
        final source = symbol == 'BTC-USD'
            ? tr('Coinbase y Yahoo Finance', 'Coinbase and Yahoo Finance')
            : 'Yahoo Finance';
        return Scaffold(
          appBar: AppBar(),
          body: ContentWidth(
            max: 720,
            child: FutureBuilder<List<PricePoint>>(
              future: _chart(range),
              builder: (context, snap) {
                // Dólar y Bitcoin: las mismas 24 horas que se ven en Inicio.
                final live = range == ChartRange.dia && _inst.alwaysLive
                    ? m.dayChart(symbol)
                    : const <PricePoint>[];
                final pts = live.length >= 2
                    ? live
                    : snap.data ?? const <PricePoint>[];
                // Un precio del dólar de respaldo (Coinbase o TRM) no se
                // compara con la gráfica, que es de Yahoo.
                final backup =
                    _inst.isDollar && q != null && q.source != MarketApi.yahoo;
                final first = pts.firstOrNull?.price;
                // Referencia: cierre anterior en 1D; inicio del periodo en
                // los demás.
                final ref = backup
                    ? null
                    : range == ChartRange.dia
                    ? q?.prevClose ?? (_inst.isDollar ? null : first)
                    : first;
                final last = q?.price ?? pts.lastOrNull?.price;
                final diff = (last != null && ref != null) ? last - ref : null;
                final pct = (diff != null && ref != 0)
                    ? diff / ref! * 100
                    : null;
                final c = p.change(diff);
                return ListView(
                  padding: const EdgeInsets.only(bottom: 32),
                  children: [
                    // Nombre grande y círculo con el ticker
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 24),
                      child: Row(
                        children: [
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  name ?? symbol,
                                  style: t.displaySmall,
                                  maxLines: 2,
                                  overflow: TextOverflow.ellipsis,
                                ),
                                const SizedBox(height: 4),
                                Text(
                                  name == null || !_inst.isStock
                                      ? _inst.kind
                                      : '$symbol • $name',
                                  style: t.titleMedium?.copyWith(
                                    color: p.muted,
                                    fontWeight: FontWeight.w400,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(width: 12),
                          _TickerCircle(_inst.badge),
                        ],
                      ),
                    ),
                    const SizedBox(height: 24),

                    // Precio y variación
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 24),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          last == null
                              ? const Skeleton(height: 44, width: 200)
                              : FittedBox(
                                  fit: BoxFit.scaleDown,
                                  alignment: Alignment.centerLeft,
                                  child: Text(
                                    money(last),
                                    style: t.displayMedium?.copyWith(
                                      fontFeatures: tabular,
                                      letterSpacing: -1.2,
                                    ),
                                  ),
                                ),
                          const SizedBox(height: 6),
                          if (diff != null && pct != null)
                            Text.rich(
                              TextSpan(
                                style: t.titleMedium?.copyWith(
                                  fontWeight: FontWeight.w400,
                                  fontFeatures: tabular,
                                ),
                                children: [
                                  TextSpan(
                                    text:
                                        '${diff < 0 ? '−' : '+'} ${money(diff.abs())}  ',
                                  ),
                                  TextSpan(
                                    text:
                                        '${diff < 0 ? '↓' : '↑'} ${fmtNum(pct.abs())}%',
                                    style: TextStyle(color: c),
                                  ),
                                  TextSpan(
                                    text: '  · ${cap(range.changeLabel)}',
                                    style: TextStyle(color: p.muted),
                                  ),
                                ],
                              ),
                            ),
                          if (_inst.isDollar) ...[
                            const SizedBox(height: 4),
                            DollarSource(m),
                          ],
                          // El horario de la bolsa solo aplica a acciones e
                          // índices.
                          if (_inst.isStock || _inst.isIndex) ...[
                            const SizedBox(height: 4),
                            Text(
                              stockMarketStatus(q, m.api.clock()),
                              style: t.bodySmall,
                            ),
                          ],
                        ],
                      ),
                    ),
                    const SizedBox(height: 20),

                    // Gráfica de borde a borde
                    SizedBox(
                      height: 280,
                      child: pts.length >= 2
                          ? _CleanChart(
                              pts,
                              reference: ref,
                              color: c,
                              format: plain,
                              tooltip: (d, v) => '${_tooltip(d)}\n${money(v)}',
                            )
                          : Center(
                              // Mientras carga se ve el indicador, aunque el
                              // intento anterior haya fallado.
                              child: snap.connectionState != ConnectionState.done
                                  ? const CircularProgressIndicator()
                                  : snap.hasError
                                  ? TextButton(
                                      onPressed: _reload,
                                      child: Text(
                                        tr(
                                          'No se pudo cargar la gráfica. Reintentar',
                                          'Couldn\'t load the chart. Retry',
                                        ),
                                      ),
                                    )
                                  : Text(
                                      tr(
                                        'Sin datos para este periodo',
                                        'No data for this period',
                                      ),
                                      style: t.bodySmall,
                                    ),
                            ),
                    ),
                    const SizedBox(height: 12),

                    // Selector de periodo debajo de la gráfica
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 12),
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          for (final r in ChartRange.values)
                            _PeriodButton(
                              r.label,
                              selected: r == range,
                              onTap: () => setState(() => range = r),
                            ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 28),

                    // Datos
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 24),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(tr('Datos', 'Data'), style: t.headlineSmall),
                          const SizedBox(height: 8),
                          if (symbol != 'BTC-USD')
                            _DataRow(
                              tr('Cierre anterior', 'Previous close'),
                              q?.prevClose == null ? '—' : money(q!.prevClose!),
                            ),
                          if (pts.length >= 2) ...[
                            _DataRow(
                              tr('Máximo del periodo', 'Period high'),
                              money(pts.map((e) => e.price).reduce(math.max)),
                            ),
                            _DataRow(
                              tr('Mínimo del periodo', 'Period low'),
                              money(pts.map((e) => e.price).reduce(math.min)),
                            ),
                          ],
                          if (q?.dayLow != null && q?.dayHigh != null)
                            _DataRow(
                              tr('Rango de hoy', 'Day range'),
                              '${money(q!.dayLow!)} – ${plain(q.dayHigh!)}',
                            ),
                          if (q?.yearLow != null && q?.yearHigh != null)
                            _DataRow(
                              tr('Rango de 52 semanas', '52-week range'),
                              '${money(q!.yearLow!)} – ${plain(q.yearHigh!)}',
                            ),
                          if ((q?.volume ?? 0) > 0)
                            _DataRow(
                              tr('Volumen', 'Volume'),
                              fmtNum(q!.volume!, dec: 0),
                            ),
                          if (_inst.isStock && q?.exchange != null)
                            _DataRow(tr('Bolsa', 'Exchange'), q!.exchange!),
                          _DataRow(
                            tr('Actualizado', 'Updated'),
                            hhmmss(m.lastUpdate ?? DateTime.now()),
                          ),
                          const SizedBox(height: 10),
                          Text(
                            tr(
                              'Datos de $source; pueden tener unos minutos '
                                  'de retraso. Solo informativo: no es una '
                                  'recomendación de inversión.',
                              'Data from $source; may be delayed a few '
                                  'minutes. For information only: not an '
                                  'investment recommendation.',
                            ),
                            style: t.bodySmall?.copyWith(color: p.faint),
                          ),
                          if (m.errors[symbol] != null)
                            Padding(
                              padding: const EdgeInsets.only(top: 8),
                              child: Text(
                                m.errors[symbol]!,
                                style: t.bodySmall?.copyWith(color: p.down),
                              ),
                            ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 24),

                    // Botón ancho: "Mi lista" es solo de acciones.
                    if (_inst.isStock)
                      Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 24),
                        child: SizedBox(
                          height: 60,
                          child: FilledButton.icon(
                            style: FilledButton.styleFrom(
                              shape: const StadiumBorder(),
                              backgroundColor: inList ? p.surface2 : p.accent,
                              foregroundColor: inList ? p.text : null,
                            ),
                            onPressed: () async {
                              if (inList) {
                                await m.removeSymbol(symbol);
                              } else {
                                final msg = await m.addSymbol(
                                  symbol,
                                  name: name,
                                );
                                if (msg != null && context.mounted) {
                                  ScaffoldMessenger.of(
                                    context,
                                  ).showSnackBar(SnackBar(content: Text(msg)));
                                }
                              }
                            },
                            icon: Icon(
                              inList ? Icons.check_rounded : Icons.add_rounded,
                            ),
                            label: Text(
                              inList
                                  ? tr('En mi lista', 'In my list')
                                  : tr('Añadir a mi lista', 'Add to my list'),
                            ),
                          ),
                        ),
                      ),

                    // Empresa, dividendos y noticias
                    if (_inst.isStock)
                      Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 24),
                        child: StockProfileSections(
                          api: m.api,
                          symbol: symbol,
                          quote: q,
                        ),
                      ),
                  ],
                );
              },
            ),
          ),
        );
      },
    );
  }
}

/// Estado del mercado de una acción. Fuera de Nueva York usa la sesión de hoy
/// que da la fuente, sin prometer cuándo vuelve a abrir.
String stockMarketStatus(Quote? q, DateTime now) {
  if (q == null || q.newYork) return marketStatus(now);
  final where = q.exchange == null ? '' : ' · ${q.exchange}';
  final a = q.opens, b = q.closes;
  if (a == null || b == null) return q.exchange ?? '';
  final open = !now.isBefore(a) && now.isBefore(b);
  return open
      ? tr('Mercado abierto$where', 'Market open$where')
      : tr('Mercado cerrado$where', 'Market closed$where');
}

/// "Mercado abierto" o "Mercado cerrado. Abre …" (bolsa de Nueva York,
/// lunes a viernes de 9:30 a. m. a 4:00 p. m.; no tiene en cuenta festivos).
String marketStatus([DateTime? now]) {
  final u = (now ?? DateTime.now()).toUtc();
  // Horario de verano de EE. UU.: del segundo domingo de marzo al primer
  // domingo de noviembre.
  DateTime nthSunday(int year, int month, int n) {
    var d = DateTime.utc(year, month, 1);
    while (d.weekday != DateTime.sunday) {
      d = d.add(const Duration(days: 1));
    }
    return d.add(Duration(days: 7 * (n - 1)));
  }

  final dst =
      !u.isBefore(nthSunday(u.year, 3, 2).add(const Duration(hours: 7))) &&
      u.isBefore(nthSunday(u.year, 11, 1).add(const Duration(hours: 6)));
  final ny = u.subtract(Duration(hours: dst ? 4 : 5));
  final mins = ny.hour * 60 + ny.minute;
  final weekday = ny.weekday <= 5;
  if (weekday && mins >= 570 && mins < 960) {
    return tr(
      'Mercado abierto · cierra a las 4:00 p. m. (Nueva York)',
      'Market open · closes at 4:00 p.m. (New York)',
    );
  }
  final String day;
  if (weekday && mins < 570) {
    day = tr('hoy', 'today');
  } else if (ny.weekday == DateTime.friday || ny.weekday == DateTime.saturday) {
    day = tr('el lunes', 'on Monday');
  } else {
    day = tr('mañana', 'tomorrow');
  }
  return tr(
    'Mercado cerrado. Abre $day, 9:30 a. m. (Nueva York)',
    'Market closed. Opens $day, 9:30 a.m. (New York)',
  );
}

class _TickerCircle extends StatelessWidget {
  final String symbol;
  const _TickerCircle(this.symbol);
  @override
  Widget build(BuildContext context) {
    final p = context.pal;
    final label = symbol.length > 4 ? symbol.substring(0, 4) : symbol;
    return Container(
      width: 64,
      height: 64,
      alignment: Alignment.center,
      decoration: BoxDecoration(color: p.surface2, shape: BoxShape.circle),
      child: Text(
        label,
        style: TextStyle(
          fontFamily: 'Inter',
          fontSize: label.length > 3 ? 15 : 18,
          fontWeight: FontWeight.w700,
          color: p.text,
        ),
      ),
    );
  }
}

class _PeriodButton extends StatelessWidget {
  final String label;
  final bool selected;
  final VoidCallback onTap;
  const _PeriodButton(
    this.label, {
    required this.selected,
    required this.onTap,
  });
  @override
  Widget build(BuildContext context) {
    final p = context.pal;
    return InkWell(
      onTap: onTap,
      customBorder: const StadiumBorder(),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 160),
        constraints: const BoxConstraints(minWidth: 44, minHeight: 44),
        padding: const EdgeInsets.symmetric(horizontal: 8),
        alignment: Alignment.center,
        decoration: ShapeDecoration(
          color: selected ? p.surface2 : Colors.transparent,
          shape: const StadiumBorder(),
        ),
        child: Text(
          label,
          style: TextStyle(
            fontFamily: 'Inter',
            fontSize: 15,
            fontWeight: selected ? FontWeight.w600 : FontWeight.w500,
            color: selected ? p.text : p.muted,
          ),
        ),
      ),
    );
  }
}

class _DataRow extends StatelessWidget {
  final String label, value;
  const _DataRow(this.label, this.value);
  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    final p = context.pal;
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 12),
      decoration: BoxDecoration(
        border: Border(bottom: BorderSide(color: p.border)),
      ),
      child: Row(
        children: [
          Expanded(
            child: Text(label, style: t.bodyMedium?.copyWith(color: p.muted)),
          ),
          Text(value, style: t.titleSmall?.copyWith(fontFeatures: tabular)),
        ],
      ),
    );
  }
}

/// Línea sola (sin área, ejes ni grilla), con una línea punteada en la
/// referencia y etiquetas en pastilla para el máximo, la referencia y el
/// último precio.
class _CleanChart extends StatelessWidget {
  final List<PricePoint> pts;
  final double? reference;
  final Color color;
  final String Function(double) format;
  final String Function(DateTime, double) tooltip;
  const _CleanChart(
    this.pts, {
    required this.reference,
    required this.color,
    required this.format,
    required this.tooltip,
  });

  @override
  Widget build(BuildContext context) {
    final p = context.pal;
    final ys = pts.map((e) => e.price).toList();
    var lo = ys.reduce(math.min), hi = ys.reduce(math.max);
    if (reference != null) {
      lo = math.min(lo, reference!);
      hi = math.max(hi, reference!);
    }
    final span = hi == lo ? 1.0 : hi - lo;
    // Espacio arriba y abajo para las etiquetas.
    final minY = lo - span * 0.14, maxY = hi + span * 0.16;
    final maxV = ys.reduce(math.max);
    final maxI = ys.indexOf(maxV);
    final n = pts.length;
    return LayoutBuilder(
      builder: (context, box) {
        final h = box.maxHeight, w = box.maxWidth;
        double y(double v) => h * (maxY - v) / (maxY - minY);
        Widget pill(String text) => Container(
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
          decoration: ShapeDecoration(
            color: p.surface2,
            shape: const StadiumBorder(),
          ),
          child: Text(
            text,
            style: TextStyle(
              fontFamily: 'Inter',
              fontSize: 12,
              fontWeight: FontWeight.w600,
              color: p.text,
              fontFeatures: tabular,
            ),
          ),
        );
        double clampTop(double v) => v.clamp(0, h - 24);
        final maxX = w * maxI / (n - 1);
        return Stack(
          children: [
            Positioned.fill(
              child: LineChart(
                LineChartData(
                  minX: 0,
                  maxX: (n - 1).toDouble(),
                  minY: minY,
                  maxY: maxY,
                  gridData: const FlGridData(show: false),
                  borderData: FlBorderData(show: false),
                  titlesData: const FlTitlesData(show: false),
                  extraLinesData: ExtraLinesData(
                    horizontalLines: [
                      if (reference != null)
                        HorizontalLine(
                          y: reference!,
                          color: p.faint.withValues(alpha: 0.6),
                          strokeWidth: 1,
                          dashArray: [2, 4],
                        ),
                    ],
                  ),
                  lineTouchData: LineTouchData(
                    touchTooltipData: LineTouchTooltipData(
                      getTooltipColor: (_) => p.surface2,
                      getTooltipItems: (spots) => [
                        for (final s in spots)
                          LineTooltipItem(
                            tooltip(pts[s.spotIndex].time, s.y),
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
                        for (var i = 0; i < n; i++)
                          FlSpot(i.toDouble(), pts[i].price),
                      ],
                      isCurved: n < 60,
                      curveSmoothness: 0.15,
                      preventCurveOverShooting: true,
                      color: color,
                      barWidth: 2.5,
                      isStrokeCapRound: true,
                      isStrokeJoinRound: true,
                      dotData: const FlDotData(show: false),
                    ),
                  ],
                ),
                duration: Duration.zero,
              ),
            ),
            // Máximo (arriba, sobre su punto), si no choca con el último.
            if (maxI < n * 0.85 || (y(ys.last) - y(maxV)).abs() > 40)
              Positioned(
                top: clampTop(y(maxV) - 28),
                left: (maxX - 30).clamp(8, math.max(8, w - 90)).toDouble(),
                child: IgnorePointer(child: pill(format(maxV))),
              ),
            // Referencia (izquierda, bajo la línea punteada)
            if (reference != null)
              Positioned(
                top: clampTop(y(reference!) + 6),
                left: 8,
                child: IgnorePointer(child: pill(format(reference!))),
              ),
            // Último precio (derecha, junto al final de la línea)
            Positioned(
              top: clampTop(y(ys.last) + 8),
              right: 8,
              child: IgnorePointer(child: pill(format(ys.last))),
            ),
          ],
        );
      },
    );
  }
}
