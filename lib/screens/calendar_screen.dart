import 'package:material_ui/material_ui.dart';

import '../app_state.dart';
import '../data/calendar_data.dart';
import '../data/countries.dart';
import '../models.dart';
import '../ui/format.dart';
import '../ui/kit.dart';
import '../ui/theme.dart';
import '../i18n.dart';
import 'home_screen.dart' show DateTile;

class CalendarScreen extends StatefulWidget {
  final AppState state;
  const CalendarScreen({super.key, required this.state});
  @override
  State<CalendarScreen> createState() => _CalendarScreenState();
}

class _CalendarScreenState extends State<CalendarScreen> {
  String? filter; // null = todos
  EventType? kind; // null = inflación y tasas

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    final p = context.pal;
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final events =
        officialEvents
            .where((e) => !e.date.isBefore(today))
            .where((e) => filter == null || e.countryCode == filter)
            .where((e) => kind == null || e.type == kind)
            .toList()
          ..sort((a, b) => a.date.compareTo(b.date));
    final groups = <String, List<EconomicEvent>>{};
    for (final e in events) {
      groups.putIfAbsent(cap(monthYear(e.date)), () => []).add(e);
    }
    final withEvents = {for (final e in officialEvents) e.countryCode};
    final next = events.isEmpty ? null : events.first;

    Widget chip(String label, String? code) {
      final sel = filter == code;
      return Padding(
        padding: const EdgeInsets.only(right: 8),
        child: GestureDetector(
          onTap: () => setState(() => filter = code),
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 160),
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
            decoration: BoxDecoration(
              color: sel ? p.text : p.surface,
              borderRadius: BorderRadius.circular(99),
              border: Border.all(color: sel ? p.text : p.border),
            ),
            child: Text(
              label,
              style: t.labelLarge?.copyWith(color: sel ? p.bg : p.text),
            ),
          ),
        ),
      );
    }

    return Scaffold(
      body: SafeArea(
        bottom: false,
        child: ContentWidth(
          max: 820,
          child: ListView(
            padding: const EdgeInsets.only(bottom: 32),
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 16, 20, 4),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(tr('Calendario', 'Calendar'), style: t.headlineLarge),
                    const SizedBox(height: 4),
                    Text(
                      tr(
                        'Cuándo sale el dato de inflación y cuándo deciden '
                            'la tasa los bancos centrales',
                        'When inflation data comes out and when central banks '
                            'set their rates',
                      ),
                      style: t.bodySmall,
                    ),
                    const SizedBox(height: 12),
                    Segmented(
                      labels: [
                        tr('Todo', 'All'),
                        tr('Inflación', 'Inflation'),
                        tr('Tasas', 'Rates'),
                      ],
                      index: kind == null
                          ? 0
                          : (kind == EventType.inflationRelease ? 1 : 2),
                      onChanged: (i) => setState(
                        () => kind = [
                          null,
                          EventType.inflationRelease,
                          EventType.rateDecision,
                        ][i],
                      ),
                    ),
                  ],
                ),
              ),
              if (next != null)
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 16, 16, 0),
                  child: PCard(
                    padding: const EdgeInsets.all(20),
                    gradient: LinearGradient(
                      colors: [p.surface2, p.surface],
                      begin: Alignment.topLeft,
                      end: Alignment.bottomRight,
                    ),
                    child: Row(
                      children: [
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                tr('PRÓXIMO ANUNCIO', 'NEXT ANNOUNCEMENT'),
                                style: t.labelSmall,
                              ),
                              const SizedBox(height: 8),
                              Text(next.title, style: t.titleLarge),
                              const SizedBox(height: 4),
                              Text(
                                cap(longDate(next.date)),
                                style: t.bodySmall,
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(width: 12),
                        Column(
                          children: [
                            Text(
                              '${next.date.difference(today).inDays}',
                              style: t.displaySmall?.copyWith(
                                color: p.info,
                                fontFeatures: tabular,
                              ),
                            ),
                            Text(tr('días', 'days'), style: t.labelMedium),
                          ],
                        ),
                      ],
                    ),
                  ),
                ),
              SizedBox(
                height: 56,
                child: ListView(
                  scrollDirection: Axis.horizontal,
                  padding: const EdgeInsets.fromLTRB(16, 14, 16, 4),
                  children: [
                    chip(tr('Todos', 'All'), null),
                    for (final c in countries.where(
                      (c) => withEvents.contains(c.code),
                    ))
                      chip(c.name, c.code),
                  ],
                ),
              ),
              for (final g in groups.entries) ...[
                Padding(
                  padding: const EdgeInsets.fromLTRB(20, 20, 20, 10),
                  child: Text(g.key, style: t.titleMedium),
                ),
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                  child: PCard(
                    padding: const EdgeInsets.symmetric(vertical: 4),
                    child: Column(
                      children: [
                        for (var i = 0; i < g.value.length; i++) ...[
                          if (i > 0) Divider(indent: 70, color: p.border),
                          _EventTile(g.value[i]),
                        ],
                      ],
                    ),
                  ),
                ),
              ],
              Padding(
                padding: const EdgeInsets.fromLTRB(24, 24, 24, 0),
                child: Text(
                  tr(
                    'Fechas oficiales publicadas por cada banco central y cada '
                        'instituto de estadística (DANE, BLS, Eurostat, INEGI, IBGE, '
                        'INE, INEI). "Fecha probable" = la entidad aún no la confirma '
                        'y se calculó con su calendario habitual.',
                    'Official dates published by each central bank and each '
                        'statistics office (DANE, BLS, Eurostat, INEGI, IBGE, '
                        'INE, INEI). "Likely date" = not yet confirmed by the '
                        'agency; estimated from its usual schedule.',
                  ),
                  style: t.bodySmall?.copyWith(color: p.faint),
                  textAlign: TextAlign.center,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _EventTile extends StatelessWidget {
  final EconomicEvent e;
  const _EventTile(this.e);
  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    final p = context.pal;
    final c = countryByCode(e.countryCode);
    final days = e.date.difference(DateTime.now()).inDays;
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
      child: Row(
        children: [
          DateTile(e.date),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Icon(
                      e.type == EventType.inflationRelease
                          ? Icons.receipt_long_rounded
                          : Icons.gavel_rounded,
                      size: 15,
                      color: e.type == EventType.inflationRelease
                          ? p.accent
                          : p.info,
                    ),
                    const SizedBox(width: 6),
                    Expanded(child: Text(e.title, style: t.titleSmall)),
                  ],
                ),
                const SizedBox(height: 3),
                Row(
                  children: [
                    CountryBadge(c.code, size: 18),
                    const SizedBox(width: 6),
                    Flexible(
                      child: Text(
                        '${c.name} · ${cap(weekdayShort(e.date))}'
                        '${e.time.isEmpty ? '' : ' · ${e.time}'}'
                        '${e.estimated ? tr(' · fecha probable', ' · likely date') : ''}',
                        style: t.bodySmall,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
            decoration: BoxDecoration(
              color: (days < 7 ? p.warn : p.muted).withValues(alpha: 0.12),
              borderRadius: BorderRadius.circular(99),
            ),
            child: Text(
              relativeDays(e.date),
              style: t.labelMedium?.copyWith(
                color: days < 7 ? p.warn : p.muted,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
