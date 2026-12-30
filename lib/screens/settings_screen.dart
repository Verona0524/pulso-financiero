import 'package:material_ui/material_ui.dart';

import '../app_state.dart';
import '../i18n.dart';
import '../data/countries.dart';
import '../ui/format.dart';
import '../ui/kit.dart';
import '../ui/theme.dart';

class SettingsScreen extends StatelessWidget {
  final AppState state;
  const SettingsScreen({super.key, required this.state});

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: state,
      builder: (context, _) {
        final t = Theme.of(context).textTheme;
        final p = context.pal;
        final updated = state.data.values.isEmpty
            ? null
            : state.data.values
                  .map((s) => s.fetchedAt)
                  .reduce((a, b) => a.isAfter(b) ? a : b);
        final mode = state.themeMode ?? ThemeMode.light;
        return Scaffold(
          appBar: AppBar(title: Text(tr('Ajustes', 'Settings'))),
          body: ContentWidth(
            max: 720,
            child: ListView(
              padding: const EdgeInsets.only(bottom: 32),
              children: [
                SectionHeader(tr('Apariencia', 'Appearance')),
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                  child: Segmented(
                    labels: [
                      tr('Claro', 'Light'),
                      tr('Oscuro', 'Dark'),
                      tr('Sistema', 'System'),
                    ],
                    index: [
                      ThemeMode.light,
                      ThemeMode.dark,
                      ThemeMode.system,
                    ].indexOf(mode),
                    onChanged: (i) => state.setThemeMode(
                      [ThemeMode.light, ThemeMode.dark, ThemeMode.system][i],
                    ),
                  ),
                ),
                SectionHeader(tr('Idioma', 'Language')),
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                  child: Segmented(
                    labels: [for (final l in AppLang.values) l.label],
                    index: AppLang.values.indexOf(appLang),
                    onChanged: (i) => state.setLang(AppLang.values[i]),
                  ),
                ),
                SectionHeader(tr('País favorito', 'Favorite country')),
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                  child: PCard(
                    padding: const EdgeInsets.symmetric(vertical: 4),
                    child: Column(
                      children: [
                        for (var i = 0; i < countries.length; i++) ...[
                          if (i > 0) Divider(indent: 64, color: p.border),
                          InkWell(
                            onTap: () => state.setFavorite(countries[i].code),
                            child: Padding(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 16,
                                vertical: 10,
                              ),
                              child: Row(
                                children: [
                                  CountryBadge(countries[i].code, size: 32),
                                  const SizedBox(width: 14),
                                  Expanded(
                                    child: Text(
                                      countries[i].name,
                                      style: t.titleSmall,
                                    ),
                                  ),
                                  if (state.favorite == countries[i].code)
                                    Icon(
                                      Icons.check_circle_rounded,
                                      color: p.accent,
                                    ),
                                ],
                              ),
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),
                ),
                SectionHeader(tr('Datos', 'Data')),
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                  child: PCard(
                    padding: const EdgeInsets.symmetric(vertical: 4),
                    child: Column(
                      children: [
                        ListTile(
                          leading: Icon(Icons.sync_rounded, color: p.accent),
                          title: Text(
                            tr('Actualizar ahora', 'Refresh now'),
                            style: t.titleSmall,
                          ),
                          subtitle: Text(
                            updated == null
                                ? tr('Sin datos todavía', 'No data yet')
                                : '${tr('Última actualización', 'Last update')}: ${monthShort(updated)} ${updated.day}, ${hhmmss(updated).substring(0, 5)}',
                            style: t.bodySmall,
                          ),
                          onTap: state.loading ? null : state.refresh,
                        ),
                        Divider(indent: 56, color: p.border),
                        ListTile(
                          leading: Icon(
                            Icons.info_outline_rounded,
                            color: p.muted,
                          ),
                          title: Text(
                            tr('Fuentes', 'Sources'),
                            style: t.titleSmall,
                          ),
                          subtitle: Text(
                            tr(
                              'Bancos centrales (tasas), BIS e institutos de estadística (inflación), Coinbase (Bitcoin y divisas), '
                                  'Yahoo Finance (acciones) y datos.gov.co (TRM). Información '
                                  'solo informativa; no es asesoría financiera.',
                              'Central banks (rates), BIS and statistics offices (inflation), Coinbase (Bitcoin and FX), '
                                  'Yahoo Finance (stocks) and datos.gov.co (TRM). For '
                                  'information only; not financial advice.',
                            ),
                            style: t.bodySmall,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}
