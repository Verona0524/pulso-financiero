import 'package:material_ui/material_ui.dart';

import 'app_state.dart';
import 'market_state.dart';
import 'screens/alerts_screen.dart';
import 'screens/calendar_screen.dart';
import 'screens/countries_screen.dart';
import 'screens/home_screen.dart';
import 'screens/markets_screen.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  final state = AppState()..init();
  final market = MarketState()..init();
  runApp(PulsoApp(state: state, market: market));
}

class PulsoApp extends StatelessWidget {
  final AppState state;
  final MarketState market;
  const PulsoApp({super.key, required this.state, required this.market});

  @override
  Widget build(BuildContext context) {
    const seed = Color(0xFF0B6E4F);
    return MaterialApp(
      title: 'Pulso Financiero',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(colorSchemeSeed: seed, useMaterial3: true),
      darkTheme: ThemeData(
        colorSchemeSeed: seed,
        brightness: Brightness.dark,
        useMaterial3: true,
      ),
      home: Shell(state: state, market: market),
    );
  }
}

class Shell extends StatefulWidget {
  final AppState state;
  final MarketState market;
  const Shell({super.key, required this.state, required this.market});
  @override
  State<Shell> createState() => _ShellState();
}

class _ShellState extends State<Shell> {
  int index = 0;
  late final AppLifecycleListener _life;

  @override
  void initState() {
    super.initState();
    // Precios en vivo cada 10 s mientras la app está en pantalla.
    widget.market.start();
    _life = AppLifecycleListener(
      onShow: widget.market.start,
      onResume: widget.market.start,
      onHide: widget.market.stop,
      onPause: widget.market.stop,
    );
  }

  @override
  void dispose() {
    _life.dispose();
    widget.market.stop();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: widget.state,
      builder: (context, _) {
        final s = widget.state;
        final pages = [
          HomeScreen(state: s, market: widget.market),
          MarketsScreen(market: widget.market),
          CountriesScreen(state: s),
          CalendarScreen(state: s),
          AlertsScreen(state: s),
        ];
        final badge = s.unseen.length;
        final dests = [
          ('Inicio', Icons.home_outlined, Icons.home),
          (
            'Mercados',
            Icons.candlestick_chart_outlined,
            Icons.candlestick_chart,
          ),
          ('Países', Icons.public_outlined, Icons.public),
          ('Calendario', Icons.event_outlined, Icons.event),
          ('Alertas', Icons.notifications_outlined, Icons.notifications),
        ];
        Widget icon(int i, IconData d) => i == 4 && badge > 0
            ? Badge(label: Text('$badge'), child: Icon(d))
            : Icon(d);

        // En pantallas anchas (Mac, iPad) se usa una barra lateral.
        final wide = MediaQuery.sizeOf(context).width >= 800;
        if (wide) {
          return Scaffold(
            body: Row(
              children: [
                NavigationRail(
                  selectedIndex: index,
                  onDestinationSelected: (i) => setState(() => index = i),
                  labelType: NavigationRailLabelType.all,
                  destinations: [
                    for (var i = 0; i < dests.length; i++)
                      NavigationRailDestination(
                        icon: icon(i, dests[i].$2),
                        selectedIcon: icon(i, dests[i].$3),
                        label: Text(dests[i].$1),
                      ),
                  ],
                ),
                const VerticalDivider(width: 1),
                Expanded(child: pages[index]),
              ],
            ),
          );
        }
        return Scaffold(
          body: pages[index],
          bottomNavigationBar: NavigationBar(
            selectedIndex: index,
            onDestinationSelected: (i) => setState(() => index = i),
            destinations: [
              for (var i = 0; i < dests.length; i++)
                NavigationDestination(
                  icon: icon(i, dests[i].$2),
                  selectedIcon: icon(i, dests[i].$3),
                  label: dests[i].$1,
                ),
            ],
          ),
        );
      },
    );
  }
}
