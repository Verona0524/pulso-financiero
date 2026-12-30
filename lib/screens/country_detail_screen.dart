import 'package:fl_chart/fl_chart.dart';
import 'package:material_ui/material_ui.dart';

import '../app_state.dart';
import '../data/calendar_data.dart';
import '../data/data_gaps.dart';
import '../data/latest_releases.dart';
import '../data/periods.dart';
import '../models.dart';
import '../ui/format.dart';
import '../ui/kit.dart';
import '../ui/theme.dart';
import '../i18n.dart';

/// Rangos de la gráfica: etiqueta y meses (0 = todo lo disponible).
List<(String, int)> get _ranges => [
  ('6M', 6),
  (tr('1A', '1Y'), 12),
  (tr('3A', '3Y'), 36),
  (tr('5A', '5Y'), 60),
  (tr('10A', '10Y'), 120),
];
List<String> get _rangeNames => [
  tr('Últimos 6 meses', 'Last 6 months'),
  tr('Último año', 'Last year'),
  tr('Últimos 3 años', 'Last 3 years'),
  tr('Últimos 5 años', 'Last 5 years'),
  tr('Últimos 10 años', 'Last 10 years'),
];
List<String> get _monthAbbr => isEn
    ? const [
        'Jan',
        'Feb',
        'Mar',
        'Apr',
        'May',
        'Jun',
        'Jul',
        'Aug',
        'Sep',
        'Oct',
        'Nov',
        'Dec',
      ]
    : const [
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
                tooltip: isFav
                    ? tr('Es tu país favorito', 'Your favorite country')
                    : tr('Marcar como favorito', 'Mark as favorite'),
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
                          tr(
                            'Sin datos para este país todavía.',
                            'No data for this country yet.',
                          ),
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
                              label: tr('Anual', 'Annual'),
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
                              label: tr('Mensual', 'Monthly'),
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
                              label: tr('Tasa', 'Rate'),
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
                        tr(
                          'Fuentes: ${country.cpiAgency.isEmpty ? '' : '${country.cpiAgency} y '}'
                              '${country.centralBank}. El historial de inflación viene '
                              'del Banco de Pagos Internacionales (BIS), que puede '
                              'tardar unos días; por eso el último mes se toma del '
                              'comunicado oficial.',
                          'Sources: ${country.cpiAgency.isEmpty ? '' : '${country.cpiAgency} and '}'
                              '${country.centralBank}. Inflation history comes from '
                              'the Bank for International Settlements (BIS), which can '
                              'take a few days, so the latest month comes from the '
                              'official release.',
                        ),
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
            labels: [
              tr('Inflación anual', 'Annual inflation'),
              tr('Mensual', 'Monthly'),
              tr('Tasa', 'Rate'),
            ],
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
              country: s.country.code,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            data.length < series.length || range < 4
                ? _rangeNames[range]
                : tr('Todo el historial disponible', 'All available history'),
            style: t.bodySmall,
          ),
          if (chart != 2)
            for (final n in gapNotesIn(s.country.code, data)) _GapNote(n),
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
                valueAt(s.inflationMoM, yy, i) != null ||
                isUnpublished(s.country.code, yy, i)))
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
          Text(
            tr('Consultar por mes o por año', 'Look up by month or year'),
            style: t.titleMedium,
          ),
          const SizedBox(height: 2),
          Text(
            tr(
              'Elige un mes para ver su dato, o "Año completo" para ver el '
                  'acumulado.',
              'Pick a month to see its figure, or "Full year" to see the '
                  'year to date.',
            ),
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
              chip(
                tr('Año completo', 'Full year'),
                m == 0,
                () => setState(() => month = 0),
              ),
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
      text = tr(
        'Dato de ${monthName(last).toLowerCase()} publicado por ${r.agency}'
            '${r.note.isEmpty ? '' : ' (${r.note})'} el ${shortDate(r.published)}.',
        '${monthName(last)} figure published by ${r.agency}'
            '${r.note.isEmpty ? '' : ' (${r.note})'} on ${shortDate(r.published)}.',
      );
    } else {
      final src = snapshot.inflationSource.isEmpty
          ? 'BIS'
          : snapshot.inflationSource;
      text = tr(
        'Último dato: ${monthName(last).toLowerCase()} · fuente $src.',
        'Latest figure: ${monthName(last)} · source $src.',
      );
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
    var ytd = yearToDate(
      s.inflationMoM,
      year,
      month,
      covered: (m) => isUnpublished(s.country.code, year, m),
    );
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
            (mv) => tr(
              '${mv.delta > 0 ? 'Subió' : 'Bajó'} ${fmtNum(mv.delta.abs())} pp '
                  'el ${mv.date.day} de ${monthShort(mv.date)}: de ${fmtPct(mv.from)} '
                  'a ${fmtPct(mv.to)}.',
              '${mv.delta > 0 ? 'Up' : 'Down'} ${fmtNum(mv.delta.abs())} pp '
                  'on ${monthShort(mv.date)} ${mv.date.day}: from ${fmtPct(mv.from)} '
                  'to ${fmtPct(mv.to)}.',
            ),
          )
          .join('\n');
    } else if (meeting.isNotEmpty &&
        meeting.first.date.isAfter(DateTime.now())) {
      rateText = tr(
        'Reunión programada el ${meeting.first.date.day} de '
            '${monthShort(meeting.first.date)}.',
        'Meeting scheduled for ${monthShort(meeting.first.date)} '
            '${meeting.first.date.day}.',
      );
    } else if (covered) {
      rateText = tr('Sin cambios en el mes.', 'No change this month.');
    } else {
      rateText = tr('Tasa al cierre del mes.', 'Rate at month end.');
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
                tr('Inflación del mes', 'Inflation for the month'),
                mom == null ? '—' : fmtPct(mom),
              ),
            ),
            Expanded(
              child: _Figure(
                tr('Anual', 'Annual'),
                yoy == null ? '—' : fmtPct(yoy),
              ),
            ),
            Expanded(
              child: _Figure(
                tr('Acumulada año', 'Year to date'),
                ytd == null ? '—' : fmtPct(ytd),
              ),
            ),
          ],
        ),
        if (gapNote(s.country.code, year, month) case final n?) _GapNote(n),
        const SizedBox(height: 12),
        Divider(color: p.border, height: 1),
        const SizedBox(height: 12),
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(
              child: _Figure(
                tr('Tasa al cierre', 'Rate at close'),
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
    var ytd = yearToDate(
      s.inflationMoM,
      year,
      lastMonth,
      covered: (m) => isUnpublished(s.country.code, year, m),
    );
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
        ? tr('Inflación del año', 'Inflation for the year')
        : tr(
            'Acumulada ene–${_monthAbbr[lastMonth - 1].toLowerCase()}',
            'Year to date Jan–${_monthAbbr[lastMonth - 1]}',
          );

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
        Text(tr('Año $year', 'Year $year'), style: t.titleSmall),
        const SizedBox(height: 10),
        Row(
          children: [
            Expanded(child: _Figure(ytdLabel, ytd == null ? '—' : fmtPct(ytd))),
            Expanded(
              child: _Figure(
                tr(
                  'Anual a ${_monthAbbr[lastMonth - 1].toLowerCase()}',
                  'Annual to ${_monthAbbr[lastMonth - 1]}',
                ),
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
              _Row(
                tr('Mes', 'Month'),
                tr('Mensual', 'Monthly'),
                tr('Anual', 'Annual'),
                header: true,
              ),
              for (final m in months)
                _Row(
                  _monthAbbr[m - 1],
                  _pct(
                    valueAt(s.inflationMoM, year, m)?.value,
                    unpublished: isUnpublished(s.country.code, year, m),
                    mark: spansTwoMonths(s.country.code, year, m),
                  ),
                  _pct(
                    valueAt(s.inflationYoY, year, m)?.value,
                    unpublished: lacksAnnual(s.country.code, year, m),
                  ),
                ),
            ],
          ),
        ),
        for (final m in months)
          if (gapNote(s.country.code, year, m) case final n?)
            _GapNote(spansTwoMonths(s.country.code, year, m) ? '* $n' : n),
        const SizedBox(height: 16),
        Divider(color: p.border, height: 1),
        const SizedBox(height: 14),
        Text(s.country.rateName, style: t.titleSmall),
        const SizedBox(height: 8),
        Row(
          children: [
            Expanded(
              child: _Figure(
                tr('Al iniciar $year', 'Start of $year'),
                start == null ? '—' : fmtPct(start),
              ),
            ),
            Expanded(
              child: _Figure(
                year == DateTime.now().year
                    ? tr('Hoy', 'Today')
                    : tr('Al cerrar $year', 'End of $year'),
                end == null ? '—' : fmtPct(end),
              ),
            ),
            if (start != null && end != null)
              ChangePill(end - start, suffix: ' pp', neutral: true),
          ],
        ),
        const SizedBox(height: 10),
        if (moves.isEmpty)
          Text(
            tr('Sin cambios de tasa en $year.', 'No rate changes in $year.'),
            style: t.bodySmall,
          )
        else ...[
          Text(
            covered
                ? tr('Decisiones con cambio', 'Decisions with a change')
                : tr(
                    'Cambios (según dato mensual)',
                    'Changes (from monthly data)',
                  ),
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

  static String _pct(double? v, {bool unpublished = false, bool mark = false}) {
    if (v != null) return '${fmtPct(v)}${mark ? '*' : ''}';
    return unpublished ? tr('No publicado', 'Not published') : '—';
  }
}

/// Aviso de por qué falta un dato que la entidad oficial no publicó.
class _GapNote extends StatelessWidget {
  final String text;
  const _GapNote(this.text);
  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(top: 10),
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Icon(Icons.info_outline_rounded, size: 16, color: context.pal.muted),
        const SizedBox(width: 6),
        Expanded(
          child: Text(text, style: Theme.of(context).textTheme.bodySmall),
        ),
      ],
    ),
  );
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
                    '${e.estimated ? tr(' · fecha probable', ' · likely date') : ''}',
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
          Text(
            tr('Próximos anuncios', 'Upcoming announcements'),
            style: t.titleMedium,
          ),
          item(
            Icons.receipt_long_rounded,
            p.accent,
            '${tr('Dato de inflación', 'Inflation data')}${country.cpiAgency.isEmpty ? '' : ' (${country.cpiAgency})'}',
            nextCpi,
            country.cpiSchedule,
          ),
          Divider(color: p.border, height: 1),
          item(
            Icons.gavel_rounded,
            p.info,
            tr('Decisión de tasa', 'Rate decision'),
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
  final String country;
  const _HistoryChart({
    super.key,
    required this.data,
    this.step = false,
    this.bars = false,
    required this.country,
  });

  String _barLabel(DateTime d) => spansTwoMonths(country, d.year, d.month)
      ? '${cap(monthShort(DateTime(d.year, d.month - 2)))}–${monthName(d)}'
      : monthName(d);

  @override
  Widget build(BuildContext context) {
    final p = context.pal;
    final t = Theme.of(context).textTheme;
    if (data.length < 2) {
      return Center(
        child: Text(
          tr('Sin suficientes datos.', 'Not enough data.'),
          style: t.bodySmall,
        ),
      );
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
            '${fmtNum(v, dec: 1)}%',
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
                '${_barLabel(data[g.x].date)}\n${fmtPct(r.toY)}',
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
