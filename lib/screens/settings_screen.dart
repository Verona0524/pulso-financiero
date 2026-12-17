import 'package:material_ui/material_ui.dart';

import '../app_state.dart';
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
          appBar: AppBar(title: const Text('Ajustes')),
          body: ContentWidth(
            max: 720,
            child: ListView(
              padding: const EdgeInsets.only(bottom: 32),
              children: [
                const SectionHeader('Apariencia'),
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                  child: Segmented(
                    labels: const ['Claro', 'Oscuro', 'Sistema'],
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
                const SectionHeader('País favorito'),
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
                const SectionHeader('Datos'),
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                  child: PCard(
                    padding: const EdgeInsets.symmetric(vertical: 4),
                    child: Column(
                      children: [
                        ListTile(
                          leading: Icon(Icons.sync_rounded, color: p.accent),
                          title: Text('Actualizar ahora', style: t.titleSmall),
                          subtitle: Text(
                            updated == null
                                ? 'Sin datos todavía'
                                : 'Última actualización: ${monthShort(updated)} ${updated.day}, ${hhmmss(updated).substring(0, 5)}',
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
                          title: Text('Fuentes', style: t.titleSmall),
                          subtitle: Text(
                            'BIS (inflación y tasas), Coinbase (Bitcoin y divisas), '
                            'Yahoo Finance (acciones) y datos.gov.co (TRM). Información '
                            'solo informativa; no es asesoría financiera.',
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
