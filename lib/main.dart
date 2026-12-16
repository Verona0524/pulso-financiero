import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import 'app_state.dart';
import 'market_state.dart';
import 'newsletter/newsletter_state.dart';
import 'savings/savings_screen.dart';
import 'screens/alerts_screen.dart';
import 'screens/calculators_screen.dart';
import 'screens/calendar_screen.dart';
import 'screens/countries_screen.dart';
import 'screens/home_screen.dart';
import 'screens/markets_screen.dart';
import 'screens/newsletter_screen.dart';
import 'ui/motion.dart';
import 'ui/theme.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  final state = AppState()..init();
  final market = MarketState()..init();
  final news = NewsletterState()..init();
  runApp(PulsoApp(state: state, market: market, news: news));
}

class PulsoApp extends StatelessWidget {
  final AppState state;
  final MarketState market;
  final NewsletterState news;
  final ThemeMode themeMode;
  const PulsoApp({
    super.key,
    required this.state,
    required this.market,
    required this.news,
    this.themeMode = ThemeMode.dark,
  });

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: state,
      builder: (context, _) => MaterialApp(
        title: 'Pulso Financiero',
        debugShowCheckedModeBanner: false,
        theme: buildTheme(Brightness.light),
        darkTheme: buildTheme(Brightness.dark),
        themeMode: state.themeMode ?? themeMode,
        home: Shell(state: state, market: market, news: news),
      ),
    );
  }
}

class Shell extends StatefulWidget {
  final AppState state;
  final MarketState market;
  final NewsletterState news;
  const Shell({
    super.key,
    required this.state,
    required this.market,
    required this.news,
  });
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

  void go(int i) {
    if (i != index) HapticFeedback.selectionClick();
    setState(() => index = i);
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: widget.state,
      builder: (context, _) {
        final s = widget.state;
        final p = context.pal;
        final pages = [
          HomeScreen(state: s, market: widget.market, onNavigate: go),
          MarketsScreen(market: widget.market),
          CountriesScreen(state: s),
          CalendarScreen(state: s),
          CalculatorsScreen(state: s, market: widget.market),
          const SavingsScreen(),
          NewsletterScreen(news: widget.news),
          AlertsScreen(state: s),
        ];
        final badge = s.unseen.length;
        const List<NavDest> dests = [
          (
            'Inicio',
            Icons.space_dashboard_outlined,
            Icons.space_dashboard_rounded,
          ),
          ('Mercados', Icons.show_chart_rounded, Icons.show_chart_rounded),
          ('Países', Icons.public_outlined, Icons.public_rounded),
          ('Calendario', Icons.event_outlined, Icons.event_rounded),
          ('Calculadoras', Icons.calculate_outlined, Icons.calculate_rounded),
          ('Ahorro', Icons.savings_outlined, Icons.savings_rounded),
          ('Newsletter', Icons.newspaper_outlined, Icons.newspaper_rounded),
          (
            'Alertas',
            Icons.notifications_none_rounded,
            Icons.notifications_rounded,
          ),
        ];
        // El contador va en Alertas, esté donde esté en la lista.
        Widget icon(int i, IconData d) => dests[i].$1 == 'Alertas' && badge > 0
            ? Badge(
                backgroundColor: p.down,
                label: Text('$badge'),
                child: Icon(d),
              )
            : Icon(d);

        final body = AnimatedSwitcher(
          duration: reduceMotion(context)
              ? Duration.zero
              : const Duration(milliseconds: 320),
          switchInCurve: kEase,
          transitionBuilder: tabTransition,
          child: KeyedSubtree(key: ValueKey(index), child: pages[index]),
        );

        // Pantallas anchas (Mac, iPad): barra lateral.
        if (MediaQuery.sizeOf(context).width >= 800) {
          return Scaffold(
            body: Row(
              children: [
                NavigationRail(
                  selectedIndex: index,
                  onDestinationSelected: go,
                  labelType: NavigationRailLabelType.all,
                  minWidth: 88,
                  leading: Padding(
                    padding: const EdgeInsets.fromLTRB(0, 12, 0, 20),
                    child: _Logo(),
                  ),
                  destinations: [
                    for (var i = 0; i < dests.length; i++)
                      NavigationRailDestination(
                        icon: icon(i, dests[i].$2),
                        selectedIcon: icon(i, dests[i].$3),
                        label: Text(dests[i].$1),
                      ),
                  ],
                ),
                VerticalDivider(width: 1, color: p.border),
                Expanded(child: body),
              ],
            ),
          );
        }
        return Scaffold(
          body: body,
          // Barra flotante con indicador que se desliza a la pestaña activa.
          bottomNavigationBar: FloatingNavBar(
            dests: dests,
            index: index,
            onTap: go,
            decorate: (i, child) => dests[i].$1 == 'Alertas' && badge > 0
                ? Badge(
                    backgroundColor: p.down,
                    label: Text('$badge'),
                    child: child,
                  )
                : child,
          ),
        );
      },
    );
  }
}

class _Logo extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    final p = context.pal;
    return Container(
      width: 40,
      height: 40,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(12),
        gradient: LinearGradient(
          colors: [p.accent, p.info],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
      ),
      child: const Icon(
        Icons.monitor_heart_outlined,
        color: Color(0xFF04140D),
        size: 22,
      ),
    );
  }
}
