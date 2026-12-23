import 'dart:async';

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import 'analytics/analytics.dart';
import 'app_state.dart';
import 'dollar/dollar_screen.dart';
import 'dollar/dollar_state.dart';
import 'market_state.dart';
import 'newsletter/newsletter_state.dart';
import 'savings/savings_screen.dart';
import 'screens/alerts_screen.dart';
import 'screens/calculators_screen.dart';
import 'screens/calendar_screen.dart';
import 'screens/countries_screen.dart';
import 'screens/home_screen.dart';
import 'screens/language_screen.dart';
import 'screens/markets_screen.dart';
import 'screens/newsletter_screen.dart';
import 'i18n.dart';
import 'ui/motion.dart';
import 'ui/theme.dart';
import 'version.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  // Medición de visitas y errores (apagada si Firebase no está configurado).
  unawaited(Analytics.init().then((_) => Analytics.tab(0)));
  final state = AppState()..init();
  final market = MarketState()..init();
  final news = NewsletterState()..init();
  runApp(
    PulsoApp(
      state: state,
      market: market,
      news: news,
      // Solo la versión personal lleva el apartado Dólar (ver version.dart).
      dollar: kPersonal ? (DollarState()..init()) : null,
    ),
  );
}

class PulsoApp extends StatelessWidget {
  final AppState state;
  final MarketState market;
  final NewsletterState news;

  /// Lecturas del agente del dólar. `null` en la versión pública: sin esto
  /// no hay apartado Dólar.
  final DollarState? dollar;
  final ThemeMode themeMode;

  /// Pide elegir idioma la primera vez (las pruebas lo apagan).
  final bool askLanguage;
  const PulsoApp({
    super.key,
    required this.state,
    required this.market,
    required this.news,
    this.dollar,
    this.themeMode = ThemeMode.light,
    this.askLanguage = true,
  });

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: state,
      // Al cambiar de idioma se reconstruye toda la app (clave por idioma).
      builder: (context, _) => MaterialApp(
        key: ValueKey(appLang),
        title: 'Pulso Financiero',
        debugShowCheckedModeBanner: false,
        theme: buildTheme(Brightness.light),
        darkTheme: buildTheme(Brightness.dark),
        themeMode: state.themeMode ?? themeMode,
        locale: Locale(appLang.code),
        supportedLocales: const [Locale('es'), Locale('en')],
        localizationsDelegates: GlobalMaterialLocalizations.delegates,
        home: askLanguage && state.lang == null
            ? LanguageScreen(state: state)
            : Shell(state: state, market: market, news: news, dollar: dollar),
      ),
    );
  }
}

class Shell extends StatefulWidget {
  final AppState state;
  final MarketState market;
  final NewsletterState news;
  final DollarState? dollar;
  const Shell({
    super.key,
    required this.state,
    required this.market,
    required this.news,
    this.dollar,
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
      onResume: () {
        widget.market.start();
        widget.dollar?.refreshIfStale();
      },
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
    if (i != index) {
      HapticFeedback.selectionClick();
      Analytics.tab(i);
    }
    setState(() => index = i);
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: widget.state,
      builder: (context, _) {
        final s = widget.state;
        final p = context.pal;
        final dollar = widget.dollar;
        final pages = [
          HomeScreen(
            state: s,
            market: widget.market,
            onNavigate: go,
            dollarTab: dollar == null ? null : 8,
          ),
          MarketsScreen(market: widget.market),
          CountriesScreen(state: s),
          CalendarScreen(state: s),
          CalculatorsScreen(state: s, market: widget.market),
          const SavingsScreen(),
          NewsletterScreen(news: widget.news),
          AlertsScreen(state: s),
          // Versión personal: va de última para no mover las demás.
          if (dollar != null)
            DollarScreen(dollar: dollar, market: widget.market),
        ];
        final badge = s.unseen.length;
        final List<NavDest> dests = [
          (
            tr('Inicio', 'Home'),
            Icons.space_dashboard_outlined,
            Icons.space_dashboard_rounded,
          ),
          (
            tr('Mercados', 'Markets'),
            Icons.show_chart_rounded,
            Icons.show_chart_rounded,
          ),
          (
            tr('Países', 'Countries'),
            Icons.public_outlined,
            Icons.public_rounded,
          ),
          (
            tr('Calendario', 'Calendar'),
            Icons.event_outlined,
            Icons.event_rounded,
          ),
          (
            tr('Calculadoras', 'Calculators'),
            Icons.calculate_outlined,
            Icons.calculate_rounded,
          ),
          (
            tr('Ahorro', 'Savings'),
            Icons.savings_outlined,
            Icons.savings_rounded,
          ),
          ('Newsletter', Icons.newspaper_outlined, Icons.newspaper_rounded),
          (
            tr('Alertas', 'Alerts'),
            Icons.notifications_none_rounded,
            Icons.notifications_rounded,
          ),
          if (dollar != null)
            (
              tr('Dólar', 'Dollar'),
              Icons.attach_money_rounded,
              Icons.attach_money_rounded,
            ),
        ];
        final body = AnimatedSwitcher(
          duration: reduceMotion(context)
              ? Duration.zero
              : const Duration(milliseconds: 320),
          switchInCurve: kEase,
          transitionBuilder: tabTransition,
          child: KeyedSubtree(key: ValueKey(index), child: pages[index]),
        );

        // Pantallas anchas (Mac, iPad): barra lateral.
        // Mac (y otros escritorios): siempre pestañas arriba. Tablets anchas
        // también las usan.
        if (isDesktop || MediaQuery.sizeOf(context).width >= 800) {
          return Scaffold(
            body: Column(
              children: [
                TopPillNav(
                  dests: dests,
                  index: index,
                  onTap: go,
                  logo: _Logo(),
                  badge: badge,
                ),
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
            decorate: (i, child) => dests[i].$2 == kAlertsIcon && badge > 0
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
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: 38,
          height: 38,
          decoration: BoxDecoration(color: p.text, shape: BoxShape.circle),
          child: Icon(Icons.monitor_heart_outlined, color: p.accent, size: 20),
        ),
        const SizedBox(width: 10),
        Text(
          'Pulso',
          style: TextStyle(
            fontFamily: 'Inter',
            fontSize: 18,
            fontWeight: FontWeight.w500,
            letterSpacing: -0.4,
            color: p.text,
          ),
        ),
      ],
    );
  }
}
