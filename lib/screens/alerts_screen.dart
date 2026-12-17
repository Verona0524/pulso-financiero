import 'package:material_ui/material_ui.dart';

import '../app_state.dart';
import '../data/countries.dart';
import '../ui/kit.dart';
import '../ui/theme.dart';
import 'home_screen.dart';
import '../i18n.dart';

class AlertsScreen extends StatelessWidget {
  final AppState state;
  const AlertsScreen({super.key, required this.state});

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    final p = context.pal;
    return Scaffold(
      body: SafeArea(
        bottom: false,
        child: ContentWidth(
          max: 820,
          child: ListView(
            padding: const EdgeInsets.only(bottom: 32),
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 16, 12, 4),
                child: Row(
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(tr('Alertas', 'Alerts'), style: t.headlineLarge),
                          const SizedBox(height: 4),
                          Text(
                            tr(
                              'Datos nuevos desde tu última visita',
                              'New data since your last visit',
                            ),
                            style: t.bodySmall,
                          ),
                        ],
                      ),
                    ),
                    if (state.unseen.isNotEmpty)
                      TextButton(
                        onPressed: state.markAllSeen,
                        child: Text(tr('Marcar leídas', 'Mark as read')),
                      ),
                  ],
                ),
              ),
              const SizedBox(height: 12),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16),
                child: state.unseen.isEmpty
                    ? PCard(
                        padding: const EdgeInsets.all(24),
                        child: Column(
                          children: [
                            Container(
                              width: 56,
                              height: 56,
                              decoration: BoxDecoration(
                                color: p.up.withValues(alpha: 0.14),
                                shape: BoxShape.circle,
                              ),
                              child: Icon(Icons.done_all_rounded, color: p.up),
                            ),
                            const SizedBox(height: 14),
                            Text(
                              tr('Estás al día', 'You\'re all caught up'),
                              style: t.titleMedium,
                            ),
                            const SizedBox(height: 4),
                            Text(
                              tr(
                                'Cuando salga un dato nuevo de los países que sigues, '
                                    'lo verás aquí.',
                                'When new data comes out for the countries you follow, '
                                    'you\'ll see it here.',
                              ),
                              style: t.bodySmall,
                              textAlign: TextAlign.center,
                            ),
                          ],
                        ),
                      )
                    : PCard(
                        padding: const EdgeInsets.symmetric(vertical: 4),
                        child: Column(
                          children: [
                            for (var i = 0; i < state.unseen.length; i++) ...[
                              if (i > 0) Divider(indent: 68, color: p.border),
                              ListTile(
                                leading: CountryBadge(
                                  state.unseen[i].country.code,
                                ),
                                title: Text(
                                  '${state.unseen[i].country.name}: ${state.unseen[i].title}',
                                  style: t.titleSmall,
                                ),
                                subtitle: Text(
                                  state.unseen[i].detail,
                                  style: t.bodySmall,
                                ),
                                trailing: Container(
                                  width: 8,
                                  height: 8,
                                  decoration: BoxDecoration(
                                    color: p.accent,
                                    shape: BoxShape.circle,
                                  ),
                                ),
                                onTap: () => openCountry(
                                  context,
                                  state,
                                  state.unseen[i].country.code,
                                ),
                              ),
                            ],
                          ],
                        ),
                      ),
              ),
              SectionHeader(tr('Qué quiero seguir', 'What I want to follow')),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16),
                child: PCard(
                  padding: const EdgeInsets.symmetric(vertical: 4),
                  child: Column(
                    children: [
                      _SwitchRow(
                        icon: Icons.account_balance_rounded,
                        color: p.info,
                        title: tr('Decisiones de tasas', 'Rate decisions'),
                        subtitle: tr(
                          'Cuando un banco central sube o baja su tasa',
                          'When a central bank raises or cuts its rate',
                        ),
                        value: state.alertRates,
                        onChanged: (v) => state.setAlertTypes(rates: v),
                      ),
                      Divider(indent: 68, color: p.border),
                      _SwitchRow(
                        icon: Icons.local_offer_outlined,
                        color: p.warn,
                        title: tr('Datos de inflación', 'Inflation data'),
                        subtitle: tr(
                          'Cada nuevo dato mensual del IPC',
                          'Every new monthly CPI figure',
                        ),
                        value: state.alertInflation,
                        onChanged: (v) => state.setAlertTypes(inflation: v),
                      ),
                    ],
                  ),
                ),
              ),
              SectionHeader(tr('Países', 'Countries')),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16),
                child: Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    for (final c in countries)
                      _CountryToggle(
                        code: c.code,
                        name: c.name,
                        selected: state.alertCountries.contains(c.code),
                        onTap: () => state.toggleAlertCountry(
                          c.code,
                          !state.alertCountries.contains(c.code),
                        ),
                      ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _SwitchRow extends StatelessWidget {
  final IconData icon;
  final Color color;
  final String title, subtitle;
  final bool value;
  final ValueChanged<bool> onChanged;
  const _SwitchRow({
    required this.icon,
    required this.color,
    required this.title,
    required this.subtitle,
    required this.value,
    required this.onChanged,
  });
  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
      child: Row(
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
                Text(title, style: t.titleSmall),
                Text(subtitle, style: t.bodySmall),
              ],
            ),
          ),
          Switch(value: value, onChanged: onChanged),
        ],
      ),
    );
  }
}

class _CountryToggle extends StatelessWidget {
  final String code, name;
  final bool selected;
  final VoidCallback onTap;
  const _CountryToggle({
    required this.code,
    required this.name,
    required this.selected,
    required this.onTap,
  });
  @override
  Widget build(BuildContext context) {
    final p = context.pal;
    final t = Theme.of(context).textTheme;
    return GestureDetector(
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 160),
        padding: const EdgeInsets.fromLTRB(6, 6, 14, 6),
        decoration: BoxDecoration(
          color: selected ? p.accent.withValues(alpha: 0.12) : p.surface,
          borderRadius: BorderRadius.circular(99),
          border: Border.all(color: selected ? p.accent : p.border),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            CountryBadge(code, size: 26),
            const SizedBox(width: 8),
            Text(name, style: t.labelLarge),
            const SizedBox(width: 6),
            Icon(
              selected ? Icons.check_rounded : Icons.add_rounded,
              size: 16,
              color: selected ? p.accent : p.muted,
            ),
          ],
        ),
      ),
    );
  }
}
