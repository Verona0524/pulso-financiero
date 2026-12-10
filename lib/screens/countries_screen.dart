import 'package:material_ui/material_ui.dart';

import '../app_state.dart';
import '../data/countries.dart';
import '../widgets/common.dart';
import 'home_screen.dart';

class CountriesScreen extends StatelessWidget {
  final AppState state;
  const CountriesScreen({super.key, required this.state});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Países')),
      body: ListView(
        children: [
          StatusBanner(state: state),
          for (final c in countries)
            Builder(
              builder: (context) {
                final s = state.data[c.code];
                final yoy = s?.lastYoY;
                final rate = s?.currentRate;
                return ListTile(
                  leading: Text(c.flag, style: const TextStyle(fontSize: 28)),
                  title: Text(c.name),
                  subtitle: Text(c.centralBank),
                  trailing: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    crossAxisAlignment: CrossAxisAlignment.end,
                    children: [
                      Text('IPC ${yoy == null ? '—' : fmtPct(yoy.value)}'),
                      Text('Tasa ${rate == null ? '—' : fmtPct(rate.value)}'),
                    ],
                  ),
                  onTap: () => openCountry(context, state, c.code),
                );
              },
            ),
          const SourceNote(),
        ],
      ),
    );
  }
}
