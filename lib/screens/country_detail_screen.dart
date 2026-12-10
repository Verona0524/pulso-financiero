import 'package:fl_chart/fl_chart.dart';
import 'package:material_ui/material_ui.dart';

import '../app_state.dart';
import '../data/calendar_data.dart';
import '../data/latest_releases.dart';
import '../data/periods.dart';
import '../models.dart';
import '../ui/format.dart';
import '../ui/kit.dart';
import '../ui/theme.dart';

/// Rangos de la gráfica: etiqueta y meses (0 = todo lo disponible).
const _ranges = [('6M', 6), ('1A', 12), ('3A', 36), ('5A', 60), ('10A', 120)];
const _rangeNames = [
  'Últimos 6 meses',
  'Último año',
  'Últimos 3 años',
  'Últimos 5 años',
  'Últimos 10 años',
];
const _monthAbbr = [
  'Ene',
  'Feb',
  'Mar',
  'Abr',
  'May',
  'Jun',
  'Jul',
  'Ago',
  'Sep',
  'Oct',
  'Nov',
  'Dic',
];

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
  int range = 2; // índice en _ranges (3 años por defecto)
  int? year; // Año elegido en "Consultar por periodo"
  int? month; // 1-12; 0 = año completo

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
        final nextRate = nextEvent(country.code, EventType.rateDecision, now);
        final nextCpi = nextEvent(
          country.code,
          EventType.inflationRelease,
          now,
        );
        final isFav = state.favorite == country.code;
        final release = latestReleaseFor(country.code);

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
                      if (s.lastYoY != null) ...[
                        const SizedBox(height: 10),
                        _LatestNote(snapshot: s, release: release),
                      ],
                      const SizedBox(height: 16),
                      _chartCard(context, s),
                      const SizedBox(height: 16),
                      _periodCard(context, s),
                      const SizedBox(height: 16),
                      _AnnouncementsCard(
                        country: country,
                        nextCpi: nextCpi,
                        nextRate: nextRate,
                      ),
                      const SizedBox(height: 20),
                      Text(
                        'Fuentes: ${country.cpiAgency.isEmpty ? '' : '${country.cpiAgency} y '}'
                        'Banco de Pagos Internacionales (BIS). El BIS puede '
                        'tardar unos días; por eso el último mes se toma del '
                        'comunicado oficial.',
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

  Widget _chartCard(BuildContext context, CountrySnapshot s) {
    final t = Theme.of(context).textTheme;
    final series = [s.inflationYoY, s.inflationMoM, s.policyRate][chart];
    final data = lastMonths(series, _ranges[range].$2);
    return PCard(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Segmented(
            labels: const ['Inflación anual', 'Mensual', 'Tasa'],
            index: chart,
            onChanged: (i) => setState(() => chart = i),
          ),
          const SizedBox(height: 10),
          Segmented(
            labels: [for (final r in _ranges) r.$1],
            index: range,
            onChanged: (i) => setState(() => range = i),
          ),
          const SizedBox(height: 16),
          SizedBox(
            height: 220,
            child: _HistoryChart(
              key: ValueKey('$chart-$range'),
              data: data,
              step: chart == 2,
              bars: chart == 1,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            data.length < series.length || range < 4
                ? _rangeNames[range]
                : 'Todo el historial disponible',
            style: t.bodySmall,
          ),
        ],
      ),
    );
  }

  Widget _periodCard(BuildContext context, CountrySnapshot s) {
    final t = Theme.of(context).textTheme;
    final p = context.pal;
    // Solo años y meses con datos reales (nada futuro ni vacío).
    final now = DateTime.now();
    List<int> monthsOf(int yy) => [
      for (var i = 1; i <= 12; i++)
        if (!DateTime(yy, i).isAfter(DateTime(now.year, now.month)) &&
            (valueAt(s.inflationYoY, yy, i) != null ||
                valueAt(s.inflationMoM, yy, i) != null))
          i,
    ];
    final years = [
      for (final yy in yearsIn([s.inflationYoY, s.inflationMoM]))
        if (yy <= now.year && monthsOf(yy).isNotEmpty) yy,
    ];
    if (years.isEmpty) return const SizedBox.shrink();
    final y = years.contains(year) ? year! : years.first;
    final avail = monthsOf(y);
    final maxM = avail.last;
    final m = month == 0
        ? 0
        : (month != null && avail.contains(month) ? month! : maxM);

    Widget chip(String label, bool sel, VoidCallback? onTap) => Padding(
      padding: const EdgeInsets.only(right: 6, bottom: 6),
      child: GestureDetector(
        onTap: onTap,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 150),
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
          decoration: BoxDecoration(
            color: sel ? p.text : p.surface2,
            borderRadius: BorderRadius.circular(99),
            border: Border.all(color: sel ? p.text : p.border),
          ),
          child: Text(
            label,
            style: t.labelLarge?.copyWith(
              color: sel ? p.bg : (onTap == null ? p.faint : p.text),
            ),
          ),
        ),
      ),
    );

    return PCard(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('Consultar por mes o por año', style: t.titleMedium),
          const SizedBox(height: 2),
          Text(
            'Elige un mes para ver su dato, o "Año completo" para ver el '
            'acumulado.',
            style: t.bodySmall,
          ),
          const SizedBox(height: 12),
          SizedBox(
            height: 40,
            child: ListView(
              scrollDirection: Axis.horizontal,
              children: [
                for (final yy in years)
                  chip(
                    '$yy',
                    yy == y,
                    () => setState(() {
                      year = yy;
                      month = null;
                    }),
                  ),
              ],
            ),
          ),
          Wrap(
            children: [
              chip('Año completo', m == 0, () => setState(() => month = 0)),
              for (final i in avail)
                chip(
                  _monthAbbr[i - 1],
                  m == i,
                  () => setState(() => month = i),
                ),
            ],
          ),
          const SizedBox(height: 12),
          if (m == 0)
            _YearView(snapshot: s, year: y, lastMonth: maxM, months: avail)
          else
            _MonthView(snapshot: s, year: y, month: m),
        ],
      ),
    );
  }
}

/// "Dato de noviembre 2026 publicado por el DANE el 7 dic."
class _LatestNote extends StatelessWidget {
  final CountrySnapshot snapshot;
  final OfficialRelease? release;
  const _LatestNote({required this.snapshot, required this.release});
  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    final p = context.pal;
    final last = snapshot.lastYoY!.date;
    final r = release;
    final String text;
    if (r != null && sameMonth(r.month, last)) {
      text =
          'Dato de ${monthName(last).toLowerCase()} publicado por ${r.agency}'
          '${r.note.isEmpty ? '' : ' (${r.note})'} el ${shortDate(r.published)}.';
    } else {
      final src = snapshot.inflationSource.isEmpty
          ? 'BIS'
          : snapshot.inflationSource;
      text = 'Último dato: ${monthName(last).toLowerCase()} · fuente $src.';
    }
    return Row(
      children: [
        Icon(Icons.verified_rounded, size: 16, color: p.accent),
        const SizedBox(width: 6),
        Expanded(child: Text(text, style: t.bodySmall)),
      ],
    );
  }
}

/// Dato de un mes: inflación mensual, anual, acumulada y tasa al cierre.
class _MonthView extends StatelessWidget {
  final CountrySnapshot snapshot;
  final int year;
  final int month;
  const _MonthView({
    required this.snapshot,
    required this.year,
    required this.month,
  });

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    final p = context.pal;
    final s = snapshot;
    final label = monthName(DateTime(year, month));
    final mom = valueAt(s.inflationMoM, year, month)?.value;
    final yoy = valueAt(s.inflationYoY, year, month)?.value;
    var ytd = yearToDate(s.inflationMoM, year, month);
    final r = latestReleaseFor(s.country.code);
    if (r != null &&
        r.ytd != null &&
        sameMonth(r.month, DateTime(year, month))) {
      ytd = r.ytd;
    }
    final rate = rateAtMonthEnd(s.policyRate, s.rateChanges, year, month);
    final moves = movesIn(s.rateChanges, year, month);
    final covered =
        s.rateChanges.isNotEmpty &&
        !s.rateChanges.first.date.isAfter(DateTime(year, month));
    final meeting = officialEvents.where(
      (e) =>
          e.countryCode == s.country.code &&
          e.type == EventType.rateDecision &&
          e.date.year == year &&
          e.date.month == month,
    );

    String rateText;
    if (moves.isNotEmpty) {
      rateText = moves
          .map(
            (mv) =>
                '${mv.delta > 0 ? 'Subió' : 'Bajó'} ${fmtNum(mv.delta.abs())} pp '
                'el ${mv.date.day} de ${monthShort(mv.date)}: de ${fmtPct(mv.from)} '
                'a ${fmtPct(mv.to)}.',
          )
          .join('\n');
    } else if (meeting.isNotEmpty &&
        meeting.first.date.isAfter(DateTime.now())) {
      rateText =
          'Reunión programada el ${meeting.first.date.day} de '
          '${monthShort(meeting.first.date)}.';
    } else if (covered) {
      rateText = 'Sin cambios en el mes.';
    } else {
      rateText = 'Tasa al cierre del mes.';
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(cap(label), style: t.titleSmall),
        const SizedBox(height: 10),
        Row(
          children: [
            Expanded(
              child: _Figure(
                'Inflación del mes',
                mom == null ? '—' : fmtPct(mom),
              ),
            ),
            Expanded(child: _Figure('Anual', yoy == null ? '—' : fmtPct(yoy))),
            Expanded(
              child: _Figure('Acumulada año', ytd == null ? '—' : fmtPct(ytd)),
            ),
          ],
        ),
        const SizedBox(height: 12),
        Divider(color: p.border, height: 1),
        const SizedBox(height: 12),
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(
              child: _Figure(
                'Tasa al cierre',
                rate == null ? '—' : fmtPct(rate),
              ),
            ),
            Expanded(
              flex: 2,
              child: Padding(
                padding: const EdgeInsets.only(top: 2),
                child: Text(rateText, style: t.bodySmall),
              ),
            ),
          ],
        ),
      ],
    );
  }
}

/// Resumen de un año: acumulado, tabla por mes y decisiones de tasa.
class _YearView extends StatelessWidget {
  final CountrySnapshot snapshot;
  final int year;
  final int lastMonth;
  final List<int> months; // Meses con datos
  const _YearView({
    required this.snapshot,
    required this.year,
    required this.lastMonth,
    required this.months,
  });

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    final p = context.pal;
    final s = snapshot;
    final full = lastMonth == 12;
    var ytd = yearToDate(s.inflationMoM, year, lastMonth);
    final r = latestReleaseFor(s.country.code);
    if (r != null &&
        r.ytd != null &&
        sameMonth(r.month, DateTime(year, lastMonth))) {
      ytd = r.ytd;
    }
    if (full) {
      // Año cerrado: la inflación del año es la variación de diciembre a diciembre.
      ytd = valueAt(s.inflationYoY, year, 12)?.value ?? ytd;
    }
    final lastYoY = valueAt(s.inflationYoY, year, lastMonth)?.value;
    final ytdLabel = full
        ? 'Inflación del año'
        : 'Acumulada ene–${_monthAbbr[lastMonth - 1].toLowerCase()}';

    final start = rateAtYearStart(s.policyRate, s.rateChanges, year);
    final endMonth = year == DateTime.now().year ? DateTime.now().month : 12;
    final end = rateAtMonthEnd(s.policyRate, s.rateChanges, year, endMonth);
    final covered =
        s.rateChanges.isNotEmpty &&
        !s.rateChanges.first.date.isAfter(DateTime(year));
    var moves = movesIn(s.rateChanges, year);
    if (!covered) {
      // Sin serie diaria para ese año: se usan los cambios del dato mensual.
      final monthly = rateChangesFrom(s.policyRate);
      moves = movesIn(monthly, year);
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text('Año $year', style: t.titleSmall),
        const SizedBox(height: 10),
        Row(
          children: [
            Expanded(child: _Figure(ytdLabel, ytd == null ? '—' : fmtPct(ytd))),
            Expanded(
              child: _Figure(
                'Anual a ${_monthAbbr[lastMonth - 1].toLowerCase()}',
                lastYoY == null ? '—' : fmtPct(lastYoY),
              ),
            ),
          ],
        ),
        const SizedBox(height: 14),
        // Tabla mes a mes
        Container(
          decoration: BoxDecoration(
            border: Border.all(color: p.border),
            borderRadius: BorderRadius.circular(12),
          ),
          child: Column(
            children: [
              _Row('Mes', 'Mensual', 'Anual', header: true),
              for (final m in months)
                _Row(
                  _monthAbbr[m - 1],
                  _pct(valueAt(s.inflationMoM, year, m)?.value),
                  _pct(valueAt(s.inflationYoY, year, m)?.value),
                ),
            ],
          ),
        ),
        const SizedBox(height: 16),
        Divider(color: p.border, height: 1),
        const SizedBox(height: 14),
        Text(s.country.rateName, style: t.titleSmall),
        const SizedBox(height: 8),
        Row(
          children: [
            Expanded(
              child: _Figure(
                'Al iniciar $year',
                start == null ? '—' : fmtPct(start),
              ),
            ),
            Expanded(
              child: _Figure(
                year == DateTime.now().year ? 'Hoy' : 'Al cerrar $year',
                end == null ? '—' : fmtPct(end),
              ),
            ),
            if (start != null && end != null)
              ChangePill(end - start, suffix: ' pp', neutral: true),
          ],
        ),
        const SizedBox(height: 10),
        if (moves.isEmpty)
          Text('Sin cambios de tasa en $year.', style: t.bodySmall)
        else ...[
          Text(
            covered ? 'Decisiones con cambio' : 'Cambios (según dato mensual)',
            style: t.labelSmall,
          ),
          const SizedBox(height: 6),
          for (final mv in moves)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 4),
              child: Row(
                children: [
                  SizedBox(
                    width: 80,
                    child: Text(
                      covered
                          ? '${mv.date.day} ${monthShort(mv.date)}'
                          : cap(monthShort(mv.date)),
                      style: t.bodyMedium?.copyWith(fontFeatures: tabular),
                    ),
                  ),
                  Expanded(
                    child: Row(
                      children: [
                        Text(
                          fmtPct(mv.from),
                          style: t.bodyMedium?.copyWith(fontFeatures: tabular),
                        ),
                        Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 6),
                          child: Icon(
                            Icons.arrow_forward_rounded,
                            size: 14,
                            color: p.muted,
                          ),
                        ),
                        Text(
                          fmtPct(mv.to),
                          style: t.bodyMedium?.copyWith(fontFeatures: tabular),
                        ),
                      ],
                    ),
                  ),
                  ChangePill(
                    mv.delta,
                    suffix: ' pp',
                    neutral: true,
                    compact: true,
                  ),
                ],
              ),
            ),
        ],
      ],
    );
  }

  static String _pct(double? v) => v == null ? '—' : fmtPct(v);
}

class _Row extends StatelessWidget {
  final String a, b, c;
  final bool header;
  const _Row(this.a, this.b, this.c, {this.header = false});
  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    final p = context.pal;
    final style = header
        ? t.labelSmall
        : t.bodyMedium?.copyWith(fontFeatures: tabular);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
      decoration: BoxDecoration(
        border: header ? null : Border(top: BorderSide(color: p.border)),
      ),
      child: Row(
        children: [
          Expanded(child: Text(a, style: style)),
          Expanded(
            child: Text(b, style: style, textAlign: TextAlign.right),
          ),
          Expanded(
            child: Text(c, style: style, textAlign: TextAlign.right),
          ),
        ],
      ),
    );
  }
}

class _Figure extends StatelessWidget {
  final String label, value;
  const _Figure(this.label, this.value);
  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: t.labelSmall,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
        ),
        const SizedBox(height: 4),
        Text(value, style: t.titleLarge?.copyWith(fontFeatures: tabular)),
      ],
    );
  }
}

/// Próximo dato de inflación y próxima decisión de tasa, con la regla de
/// publicación de cada entidad.
class _AnnouncementsCard extends StatelessWidget {
  final Country country;
  final EconomicEvent? nextCpi;
  final EconomicEvent? nextRate;
  const _AnnouncementsCard({
    required this.country,
    required this.nextCpi,
    required this.nextRate,
  });

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    final p = context.pal;
    Widget item(
      IconData icon,
      Color color,
      String heading,
      EconomicEvent? e,
      String rule,
    ) => Padding(
      padding: const EdgeInsets.symmetric(vertical: 8),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: 40,
            height: 40,
            decoration: BoxDecoration(
              color: color.withValues(alpha: 0.14),
              borderRadius: BorderRadius.circular(12),
            ),
            child: Icon(icon, color: color, size: 20),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(heading, style: t.titleSmall),
                const SizedBox(height: 2),
                if (e != null)
                  Text(
                    '${cap(longDate(e.date))} ${e.date.year}'
                    '${e.time.isEmpty ? '' : ' · ${e.time}'}'
                    '${e.estimated ? ' · fecha probable' : ''}',
                    style: t.bodyMedium,
                  ),
                if (rule.isNotEmpty) ...[
                  const SizedBox(height: 4),
                  Text(rule, style: t.bodySmall),
                ],
              ],
            ),
          ),
          if (e != null) ...[
            const SizedBox(width: 8),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
              decoration: BoxDecoration(
                color: p.warn.withValues(alpha: 0.12),
                borderRadius: BorderRadius.circular(99),
              ),
              child: Text(
                relativeDays(e.date),
                style: t.labelMedium?.copyWith(
                  color: p.warn,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
          ],
        ],
      ),
    );

    return PCard(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('Próximos anuncios', style: t.titleMedium),
          item(
            Icons.receipt_long_rounded,
            p.accent,
            'Dato de inflación${country.cpiAgency.isEmpty ? '' : ' (${country.cpiAgency})'}',
            nextCpi,
            country.cpiSchedule,
          ),
          Divider(color: p.border, height: 1),
          item(
            Icons.gavel_rounded,
            p.info,
            'Decisión de tasa',
            nextRate,
            country.rateSchedule,
          ),
        ],
      ),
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
    super.key,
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
    // Unas 5 etiquetas en el eje sin importar el rango elegido.
    final labelEvery = (data.length / 5)
        .ceilToDouble()
        .clamp(1, 1000)
        .toDouble();
    final barWidth = data.length <= 14
        ? 12.0
        : data.length <= 40
        ? 5.0
        : data.length <= 70
        ? 3.0
        : 1.6;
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
          interval: labelEvery,
          getTitlesWidget: (v, m) {
            final i = v.toInt();
            if (i < 0 ||
                i % labelEvery.toInt() != 0 ||
                i > data.length - 1 - labelEvery / 2 ||
                v != i.toDouble()) {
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
                    width: barWidth,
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
