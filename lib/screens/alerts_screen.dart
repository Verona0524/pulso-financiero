import 'package:material_ui/material_ui.dart';

import '../app_state.dart';
import '../data/countries.dart';
import 'home_screen.dart';

class AlertsScreen extends StatelessWidget {
  final AppState state;
  const AlertsScreen({super.key, required this.state});

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    return Scaffold(
      appBar: AppBar(
        title: const Text('Alertas'),
        actions: [
          if (state.unseen.isNotEmpty)
            TextButton(
              onPressed: state.markAllSeen,
              child: const Text('Marcar como vistas'),
            ),
        ],
      ),
      body: ListView(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 16, 16, 4),
            child: Text('Novedades', style: t.titleMedium),
          ),
          if (state.unseen.isEmpty)
            const ListTile(
              leading: Icon(Icons.check_circle_outline),
              title: Text('Estás al día'),
              subtitle: Text(
                'Te avisaremos aquí cuando salga un dato nuevo de los países que sigues.',
              ),
            ),
          for (final n in state.unseen)
            ListTile(
              leading: CircleAvatar(child: Text(n.country.flag)),
              title: Text('${n.country.name}: ${n.title}'),
              subtitle: Text(n.detail),
              onTap: () => openCountry(context, state, n.country.code),
            ),
          const Divider(),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 4),
            child: Text('Qué quiero seguir', style: t.titleMedium),
          ),
          SwitchListTile(
            title: const Text('Decisiones de tasas de interés'),
            value: state.alertRates,
            onChanged: (v) => state.setAlertTypes(rates: v),
          ),
          SwitchListTile(
            title: const Text('Datos de inflación'),
            value: state.alertInflation,
            onChanged: (v) => state.setAlertTypes(inflation: v),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 4),
            child: Text('Países', style: t.titleMedium),
          ),
          for (final c in countries)
            CheckboxListTile(
              secondary: Text(c.flag, style: const TextStyle(fontSize: 24)),
              title: Text(c.name),
              value: state.alertCountries.contains(c.code),
              onChanged: (v) => state.toggleAlertCountry(c.code, v ?? false),
            ),
        ],
      ),
    );
  }
}
