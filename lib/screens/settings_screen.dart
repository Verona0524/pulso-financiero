import 'package:material_ui/material_ui.dart';

import '../app_state.dart';
import '../data/countries.dart';

class SettingsScreen extends StatelessWidget {
  final AppState state;
  const SettingsScreen({super.key, required this.state});

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    final updated = state.data.values.isEmpty
        ? null
        : state.data.values
              .map((s) => s.fetchedAt)
              .reduce((a, b) => a.isAfter(b) ? a : b);
    return Scaffold(
      appBar: AppBar(title: const Text('Ajustes')),
      body: ListView(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 16, 16, 4),
            child: Text('País favorito', style: t.titleMedium),
          ),
          RadioGroup<String>(
            groupValue: state.favorite,
            onChanged: (v) {
              if (v != null) state.setFavorite(v);
            },
            child: Column(
              children: [
                for (final c in countries)
                  RadioListTile<String>(
                    value: c.code,
                    title: Text('${c.flag}  ${c.name}'),
                  ),
              ],
            ),
          ),
          const Divider(),
          ListTile(
            leading: const Icon(Icons.sync),
            title: const Text('Actualizar datos ahora'),
            subtitle: Text(
              updated == null
                  ? 'Sin datos todavía'
                  : 'Última actualización: ${shortDate(updated)} '
                        '${updated.hour.toString().padLeft(2, '0')}:'
                        '${updated.minute.toString().padLeft(2, '0')}',
            ),
            onTap: state.loading ? null : state.refresh,
          ),
          const ListTile(
            leading: Icon(Icons.info_outline),
            title: Text('Acerca de los datos'),
            subtitle: Text(
              'Tasas de política monetaria e inflación del Banco de Pagos '
              'Internacionales (BIS). La información es solo informativa y no '
              'constituye asesoría financiera.',
            ),
          ),
          const ListTile(
            leading: Icon(Icons.language),
            title: Text('Idioma'),
            subtitle: Text('Español'),
          ),
        ],
      ),
    );
  }
}
