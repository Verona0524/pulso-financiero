import 'package:material_ui/material_ui.dart';

import '../app_state.dart';
import '../data/calendar_data.dart';
import '../data/countries.dart';
import '../models.dart';
import '../ui/format.dart';
import '../ui/kit.dart';
import '../ui/theme.dart';
import 'home_screen.dart' show DateTile;

class CalendarScreen extends StatefulWidget {
  final AppState state;
  const CalendarScreen({super.key, required this.state});
  @override
  State<CalendarScreen> createState() => _CalendarScreenState();
}

class _CalendarScreenState extends State<CalendarScreen> {
  String? filter; // null = todos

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
                    Text('Calendario', style: t.headlineLarge),
                    const SizedBox(height: 4),
                    Text(
                      'Decisiones de tasas de los bancos centrales',
                      style: t.bodySmall,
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
                      colors: [p.info.withValues(alpha: 0.18), p.surface],
                      begin: Alignment.topLeft,
                      end: Alignment.bottomRight,
                    ),
                    child: Row(
                      children: [
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text('PRÓXIMO ANUNCIO', style: t.labelSmall),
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
                            Text('días', style: t.labelMedium),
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
                    chip('Todos', null),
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
                  'Fechas oficiales de la Fed, el BCE y el Banco de la República. '
                  'México, Brasil, Chile y Perú se agregarán próximamente.',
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
                Text(e.title, style: t.titleSmall),
                const SizedBox(height: 3),
                Row(
                  children: [
                    CountryBadge(c.code, size: 18),
                    const SizedBox(width: 6),
                    Text(
                      '${c.name} · ${cap(weekdayShort(e.date))}',
                      style: t.bodySmall,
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
