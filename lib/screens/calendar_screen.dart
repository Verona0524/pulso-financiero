import 'package:material_ui/material_ui.dart';

import '../app_state.dart';
import '../data/calendar_data.dart';
import '../data/countries.dart';
import '../models.dart';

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
      groups.putIfAbsent(monthName(e.date), () => []).add(e);
    }
    final withEvents = {for (final e in officialEvents) e.countryCode};

    return Scaffold(
      appBar: AppBar(title: const Text('Calendario')),
      body: ListView(
        children: [
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
            child: Row(
              children: [
                Padding(
                  padding: const EdgeInsets.only(right: 8),
                  child: ChoiceChip(
                    label: const Text('Todos'),
                    selected: filter == null,
                    onSelected: (_) => setState(() => filter = null),
                  ),
                ),
                for (final c in countries.where(
                  (c) => withEvents.contains(c.code),
                ))
                  Padding(
                    padding: const EdgeInsets.only(right: 8),
                    child: ChoiceChip(
                      label: Text('${c.flag} ${c.name}'),
                      selected: filter == c.code,
                      onSelected: (_) => setState(() => filter = c.code),
                    ),
                  ),
              ],
            ),
          ),
          for (final g in groups.entries) ...[
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 16, 16, 4),
              child: Text(
                g.key[0].toUpperCase() + g.key.substring(1),
                style: Theme.of(context).textTheme.titleMedium,
              ),
            ),
            for (final e in g.value)
              ListTile(
                leading: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Text(
                      '${e.date.day}',
                      style: Theme.of(context).textTheme.titleLarge,
                    ),
                  ],
                ),
                title: Text('${countryByCode(e.countryCode).flag}  ${e.title}'),
                subtitle: Text('Fuente: ${e.source}'),
              ),
          ],
          Padding(
            padding: const EdgeInsets.all(16),
            child: Text(
              'Fechas oficiales publicadas por cada banco central. '
              'México, Brasil, Chile y Perú se agregarán próximamente.',
              style: Theme.of(context).textTheme.bodySmall,
              textAlign: TextAlign.center,
            ),
          ),
        ],
      ),
    );
  }
}
