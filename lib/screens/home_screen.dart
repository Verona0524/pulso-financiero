import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../app_state.dart';
import '../data/calendar_data.dart';
import '../data/countries.dart';
import '../data/market_api.dart';
import '../market_state.dart';
import '../models.dart';
import '../ui/dollar_source.dart';
import '../ui/format.dart';
import '../ui/kit.dart';
import '../ui/motion.dart';
import '../ui/theme.dart';
import 'country_detail_screen.dart';
import 'settings_screen.dart';
import '../i18n.dart';

class HomeScreen extends StatelessWidget {
  final AppState state;
  final MarketState market;
  final ValueChanged<int> onNavigate;

  /// Pestaña que abre la tarjeta del dólar: Mercados, o Dólar en la versión
  /// personal.
  final int dollarTab;
  const HomeScreen({
    super.key,
    required this.state,
    required this.market,
    required this.onNavigate,
    this.dollarTab = 1,
  });

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    final p = context.pal;
    final now = DateTime.now();
    final fav = state.data[state.favorite];
    final news = state.latestNews.take(6).toList();
    final today = DateTime(now.year, now.month, now.day);
    final upcoming =
        (officialEvents.where((e) => !e.date.isBefore(today)).toList()
              ..sort((a, b) => a.date.compareTo(b.date)))
            .take(3)
            .toList();

    var n = 0; // orden de entrada de cada bloque
    Widget enter(Widget w) => Reveal(index: n++, child: w);
    final rates = [
      for (final c in countries)
        if (state.data[c.code]?.currentRate case final r?) (c, r.value),
    ]..sort((a, b) => b.$2.compareTo(a.$2));

    final wide = MediaQuery.sizeOf(context).width >= (isDesktop ? 900 : 1000);
    Widget hero(bool expand) => _DollarHero(
      market: market,
      expand: expand,
      onTap: () => onNavigate(dollarTab),
    );
    Widget btc(bool expand) => _BitcoinTile(
      market: market,
      expand: expand,
      onTap: () => onNavigate(1),
    );
    Widget ring() => _InflationRing(
      snapshot: fav,
      onTap: fav == null
          ? null
          : () => openCountry(context, state, fav.country.code),
    );

    return Scaffold(
      body: SafeArea(
        bottom: false,
        child: RefreshIndicator(
          onRefresh: state.refresh,
          color: p.accent,
          child: ContentWidth(
            child: ListView(
              padding: const EdgeInsets.only(bottom: 32),
              physics: const BouncingScrollPhysics(
                parent: AlwaysScrollableScrollPhysics(),
              ),
              children: [
                // Encabezado
                enter(
                  Padding(
                    padding: const EdgeInsets.fromLTRB(20, 16, 16, 8),
                    child: Row(
                      children: [
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                '${tr('Resumen de hoy', 'Today\'s summary')} · ${cap(longDate(now))}',
                                style: t.bodySmall,
                              ),
                              const SizedBox(height: 4),
                              Text(greeting(now), style: t.displaySmall),
                            ],
                          ),
                        ),
                        _RoundButton(
                          tooltip: tr('Actualizar', 'Refresh'),
                          onPressed: state.loading ? null : state.refresh,
                          child: state.loading
                              ? SizedBox(
                                  width: 18,
                                  height: 18,
                                  child: CircularProgressIndicator(
                                    strokeWidth: 2,
                                    color: p.accent,
                                  ),
                                )
                              : const Icon(Icons.refresh_rounded, size: 20),
                        ),
                        const SizedBox(width: 8),
                        _RoundButton(
                          tooltip: tr('Ajustes', 'Settings'),
                          onPressed: () => Navigator.of(context).push(
                            SmoothRoute(
                              builder: (_) => SettingsScreen(state: state),
                            ),
                          ),
                          child: const Icon(Icons.tune_rounded, size: 20),
                        ),
                      ],
                    ),
                  ),
                ),
                if (state.errors.isNotEmpty && !state.loading)
                  ErrorNote(
                    state.data.isEmpty
                        ? tr(
                            'No se pudieron descargar los datos',
                            'Couldn\'t download the data',
                          )
                        : tr('Mostrando datos guardados', 'Showing saved data'),
                    detail: state.errorNote,
                    onRetry: state.refresh,
                  ),

                // Dólar (grande), Bitcoin e inflación del país favorito.
                // En Mac quedan lado a lado, como un tablero.
                if (wide)
                  enter(
                    Padding(
                      padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
                      child: SizedBox(
                        height: 480,
                        child: Row(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            Expanded(flex: 3, child: hero(true)),
                            const SizedBox(width: 16),
                            Expanded(
                              flex: 2,
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.stretch,
                                children: [
                                  Expanded(child: btc(true)),
                                  const SizedBox(height: 16),
                                  Expanded(child: ring()),
                                ],
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  )
                else ...[
                  enter(
                    Padding(
                      padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
                      child: hero(false),
                    ),
                  ),
                  enter(
                    Padding(
                      padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
                      child: IntrinsicHeight(
                        child: Row(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            Expanded(child: btc(false)),
                            const SizedBox(width: 12),
                            Expanded(child: ring()),
                          ],
                        ),
                      ),
                    ),
                  ),
                ],

                // Cinta de mercados
                enter(
                  SectionHeader(
                    tr('Mercados ahora', 'Markets now'),
                    action: tr('Ver todo', 'See all'),
                    onAction: () => onNavigate(1),
                  ),
                ),
                enter(
                  SizedBox(
                    height: 132,
                    child: ListenableBuilder(
                      listenable: market,
                      builder: (context, _) => ListView(
                        scrollDirection: Axis.horizontal,
                        physics: const BouncingScrollPhysics(),
                        padding: const EdgeInsets.symmetric(horizontal: 16),
                        children: [
                          _TickerCard(
                            title: 'Euro',
                            subtitle: 'EUR/USD',
                            value:
                                fxPairs.first.priceFrom(market.fxRates) == null
                                ? null
                                : fmtNum(
                                    fxPairs.first.priceFrom(market.fxRates)!,
                                    dec: 4,
                                  ),
                            change: market.fxChangePct(fxPairs.first),
                            onTap: () => onNavigate(1),
                          ),
                          for (final s in market.symbols.take(4))
                            _TickerCard(
                              title: market.nameOf(s) ?? s,
                              subtitle: s,
                              value: market.quotes[s] == null
                                  ? null
                                  : stockMoney(
                                      market.quotes[s]!.price,
                                      market.quotes[s]!.currency,
                                    ),
                              change: market.quotes[s]?.changePct,
                              history: market.history[s],
                              onTap: () => onNavigate(1),
                            ),
                        ],
                      ),
                    ),
                  ),
                ),

                // País favorito
                enter(
                  SectionHeader(
                    tr('Tu país', 'Your country'),
                    action: tr('Todos', 'All'),
                    onAction: () => onNavigate(2),
                  ),
                ),
                enter(
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 16),
                    child: fav == null
                        ? const _FavSkeleton()
                        : _FavoriteCard(snapshot: fav, state: state),
                  ),
                ),

                // Tasas de los bancos centrales, en barras
                if (rates.isNotEmpty) ...[
                  enter(
                    SectionHeader(
                      tr('Tasas de bancos centrales', 'Central bank rates'),
                      action: tr('Países', 'Countries'),
                      onAction: () => onNavigate(2),
                    ),
                  ),
                  enter(
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 16),
                      child: _RatesCard(rates: rates, state: state),
                    ),
                  ),
                ],

                // Próximos eventos
                if (upcoming.isNotEmpty) ...[
                  enter(
                    SectionHeader(
                      tr('Próximos anuncios', 'Upcoming announcements'),
                      action: tr('Calendario', 'Calendar'),
                      onAction: () => onNavigate(3),
                    ),
                  ),
                  enter(
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 16),
                      child: PCard(
                        padding: const EdgeInsets.symmetric(vertical: 6),
                        child: Column(
                          children: [
                            for (var i = 0; i < upcoming.length; i++) ...[
                              if (i > 0) Divider(indent: 68, color: p.border),
                              _EventRow(upcoming[i]),
                            ],
                          ],
                        ),
                      ),
                    ),
                  ),
                ],

                // Últimos datos
                enter(SectionHeader(tr('Lo último', 'Latest'))),
                if (news.isEmpty)
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 16),
                    child: Column(
                      children: [
                        for (var i = 0; i < 3; i++)
                          const Padding(
                            padding: EdgeInsets.only(bottom: 10),
                            child: Skeleton(height: 64),
                          ),
                      ],
                    ),
                  )
                else
                  enter(
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 16),
                      child: PCard(
                        padding: const EdgeInsets.symmetric(vertical: 6),
                        child: Column(
                          children: [
                            for (var i = 0; i < news.length; i++) ...[
                              if (i > 0) Divider(indent: 68, color: p.border),
                              _NewsRow(news[i], state: state),
                            ],
                          ],
                        ),
                      ),
                    ),
                  ),
                const SizedBox(height: 16),
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 24),
                  child: Text(
                    tr(
                      'Datos oficiales vía BIS, Coinbase, Yahoo Finance y datos.gov.co. '
                          'Solo informativo, no es asesoría financiera.',
                      'Official data from BIS, Coinbase, Yahoo Finance and datos.gov.co. '
                          'For information only; not financial advice.',
                    ),
                    style: t.bodySmall?.copyWith(color: p.faint),
                    textAlign: TextAlign.center,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Botón redondo con borde fino para el encabezado.
class _RoundButton extends StatelessWidget {
  final String tooltip;
  final VoidCallback? onPressed;
  final Widget child;
  const _RoundButton({
    required this.tooltip,
    required this.onPressed,
    required this.child,
  });
  @override
  Widget build(BuildContext context) {
    final p = context.pal;
    return Pressable(
      onTap: onPressed,
      scale: 0.9,
      child: IconButton(
        tooltip: tooltip,
        onPressed: onPressed,
        style: IconButton.styleFrom(
          fixedSize: const Size(44, 44),
          backgroundColor: p.surface,
          side: BorderSide(color: p.border),
        ),
        icon: child,
      ),
    );
  }
}

/// Periodos de la gráfica del dólar en Inicio.
const _heroRanges = [
  ChartRange.dia,
  ChartRange.semana,
  ChartRange.mes,
  ChartRange.anio,
];

/// Tarjeta principal: dólar en pesos, en vivo, con gráfica por periodo.
class _DollarHero extends StatefulWidget {
  final MarketState market;
  final VoidCallback onTap;

  /// La gráfica ocupa todo el alto que sobra (tablero en Mac).
  final bool expand;
  const _DollarHero({
    required this.market,
    required this.onTap,
    this.expand = false,
  });
  @override
  State<_DollarHero> createState() => _DollarHeroState();
}

class _DollarHeroState extends State<_DollarHero> {
  ChartRange range = ChartRange.dia;
  final Map<ChartRange, List<double>> _cache = {};

  Future<void> _pick(ChartRange r) async {
    setState(() => range = r);
    if (r == ChartRange.dia || _cache.containsKey(r)) return;
    try {
      final pts = await widget.market.api.stockChart('COP=X', r);
      if (pts.length >= 2 && mounted) {
        setState(() => _cache[r] = [for (final x in pts) x.price]);
      }
    } catch (_) {
      // Sin conexión: se queda la gráfica anterior.
    }
  }

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    final p = context.pal;
    return ListenableBuilder(
      listenable: widget.market,
      builder: (context, _) {
        final m = widget.market;
        final q = m.quotes['USD-COP'];
        final day = m.dayChart('USD-COP');
        final series = range == ChartRange.dia
            ? (day.length >= 2
                  ? [for (final x in day) x.price]
                  : m.history['USD-COP'])
            : _cache[range];
        final change = range == ChartRange.dia
            ? m.dayChange('USD-COP')
            : PriceChange.between(series?.first, series?.last);
        final color =
            p.accent; // la línea siempre naranja; el chip dice si sube
        return PCard(
          onTap: widget.onTap,
          padding: const EdgeInsets.fromLTRB(22, 20, 22, 18),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          tr('USD/COP · en pesos', 'USD/COP · in pesos'),
                          style: t.bodySmall,
                        ),
                        const SizedBox(height: 2),
                        Text(
                          tr('Dólar hoy', 'Dollar today'),
                          style: t.headlineSmall,
                        ),
                      ],
                    ),
                  ),
                  if (m.running) ...[
                    const LiveDot(),
                    const SizedBox(width: 6),
                    Text(
                      tr('En vivo', 'Live'),
                      style: t.labelMedium?.copyWith(
                        color: p.accent,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ],
                ],
              ),
              const SizedBox(height: 6),
              Row(
                crossAxisAlignment: CrossAxisAlignment.center,
                children: [
                  Flexible(
                    child: q == null
                        ? const Skeleton(height: 40, width: 190)
                        : FittedBox(
                            fit: BoxFit.scaleDown,
                            alignment: Alignment.centerLeft,
                            child: CountUp(
                              q.price,
                              format: (v) => '\$${fmtNum(v)}',
                              style: TextStyle(
                                fontFamily: 'Inter',
                                fontSize: 46,
                                fontWeight: FontWeight.w300,
                                letterSpacing: -1.8,
                                color: p.text,
                                fontFeatures: tabular,
                              ),
                            ),
                          ),
                  ),
                  const SizedBox(width: 10),
                  AnimatedSwitcher(
                    duration: const Duration(milliseconds: 300),
                    transitionBuilder: (c, a) => FadeTransition(
                      opacity: a,
                      child: ScaleTransition(scale: a, child: c),
                    ),
                    child: KeyedSubtree(
                      key: ValueKey('$range${change?.pct}'),
                      child: ChangePill(change?.pct, compact: true),
                    ),
                  ),
                ],
              ),
              Row(
                children: [
                  if (change != null) ...[
                    PesosChange(change.amount),
                    const SizedBox(width: 6),
                  ],
                  Flexible(
                    child: Text(
                      '${tr('Cambio', 'Change')} ${range.changeLabel}',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: t.bodySmall?.copyWith(color: p.faint),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 2),
              DollarSource(m),
              const SizedBox(height: 10),
              () {
                final chart = (series?.length ?? 0) >= 2
                    ? FlowChart(series!, color: color, grid: true)
                    : const Center(child: Skeleton(height: 120));
                return widget.expand
                    ? Expanded(child: chart)
                    : SizedBox(height: 140, child: chart);
              }(),
              const SizedBox(height: 12),
              Segmented(
                labels: [for (final r in _heroRanges) r.label],
                index: _heroRanges.indexOf(range),
                onChanged: (i) => _pick(_heroRanges[i]),
              ),
            ],
          ),
        );
      },
    );
  }
}

class _BitcoinTile extends StatelessWidget {
  final MarketState market;
  final VoidCallback onTap;
  final bool expand;
  const _BitcoinTile({
    required this.market,
    required this.onTap,
    this.expand = false,
  });
  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    final p = context.pal;
    return ListenableBuilder(
      listenable: market,
      builder: (context, _) {
        final q = market.quotes['BTC-USD'];
        final day = market.dayChart('BTC-USD');
        final hist = day.length >= 2
            ? [for (final x in day) x.price]
            : market.history['BTC-USD'];
        final ch = market.dayChangePct('BTC-USD');
        return PCard(
          onTap: onTap,
          padding: const EdgeInsets.fromLTRB(14, 14, 14, 12),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('Bitcoin', style: t.bodySmall),
              const SizedBox(height: 6),
              q == null
                  ? const Skeleton(height: 24, width: 110)
                  : FittedBox(
                      fit: BoxFit.scaleDown,
                      alignment: Alignment.centerLeft,
                      child: CountUp(
                        q.price,
                        format: (v) => 'US\$${fmtNum(v, dec: 0)}',
                        style: t.titleLarge?.copyWith(
                          fontWeight: FontWeight.w300,
                          fontSize: 26,
                          letterSpacing: -0.8,
                          fontFeatures: tabular,
                        ),
                      ),
                    ),
              const SizedBox(height: 6),
              ChangePill(ch, compact: true),
              const SizedBox(height: 10),
              () {
                final chart = (hist?.length ?? 0) >= 2
                    ? FlowChart(
                        hist!,
                        color: p.change(ch),
                        fill: false,
                        dot: false,
                        strokeWidth: 2,
                      )
                    : const SizedBox.shrink();
                return expand
                    ? Expanded(child: chart)
                    : SizedBox(height: 48, child: chart);
              }(),
            ],
          ),
        );
      },
    );
  }
}

/// Meta de inflación de cada banco central (punto medio del rango).
const inflationTargets = {
  'CO': 3.0,
  'US': 2.0,
  'XM': 2.0,
  'MX': 3.0,
  'BR': 3.0,
  'CL': 3.0,
  'PE': 2.0,
};

/// Anillo con la inflación del país favorito frente a la meta.
class _InflationRing extends StatelessWidget {
  final CountrySnapshot? snapshot;
  final VoidCallback? onTap;
  const _InflationRing({required this.snapshot, this.onTap});
  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    final p = context.pal;
    final s = snapshot;
    final yoy = s?.lastYoY?.value;
    final target = s == null ? null : inflationTargets[s.country.code];
    // El anillo lleno es el doble de la meta: a la mitad, justo en la meta.
    final frac = yoy == null || target == null ? 0.0 : yoy / (target * 2);
    final color = yoy == null || target == null
        ? p.accent
        : (yoy > target + 1 ? p.accent : (yoy < target - 1 ? p.info : p.up));
    return PCard(
      onTap: onTap,
      padding: const EdgeInsets.fromLTRB(14, 14, 14, 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            s == null
                ? tr('Inflación', 'Inflation')
                : tr(
                    'Inflación ${s.country.name}',
                    '${s.country.name} inflation',
                  ),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: t.bodySmall,
          ),
          const SizedBox(height: 10),
          Center(
            child: s == null
                ? const Skeleton(height: 84, width: 84)
                : ProgressRing(
                    value: frac,
                    color: color,
                    center: Text(
                      yoy == null ? '—' : fmtPct(yoy),
                      style: t.titleMedium?.copyWith(
                        fontWeight: FontWeight.w400,
                        fontFeatures: tabular,
                      ),
                    ),
                  ),
          ),
          const SizedBox(height: 8),
          if (target != null)
            Center(
              child: Text(
                '${tr('Meta', 'Target')}: ${fmtNum(target, dec: 0)}%',
                style: t.bodySmall?.copyWith(color: p.muted),
              ),
            ),
        ],
      ),
    );
  }
}

/// Tasas de política de cada país, en barras que crecen al aparecer.
class _RatesCard extends StatelessWidget {
  final List<(Country, double)> rates;
  final AppState state;
  const _RatesCard({required this.rates, required this.state});
  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    final p = context.pal;
    final top = rates.map((r) => r.$2).reduce(math.max);
    return PCard(
      padding: const EdgeInsets.fromLTRB(16, 14, 16, 14),
      child: Column(
        children: [
          for (var i = 0; i < rates.length; i++)
            InkWell(
              borderRadius: BorderRadius.circular(10),
              onTap: () => openCountry(context, state, rates[i].$1.code),
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: 7),
                child: Row(
                  children: [
                    SizedBox(
                      width: 92,
                      child: Text(
                        rates[i].$1.name,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: t.bodySmall?.copyWith(
                          color: rates[i].$1.code == state.favorite
                              ? p.text
                              : p.muted,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                    Expanded(
                      child: GrowBar(
                        value: top == 0 ? 0 : rates[i].$2 / top,
                        index: i,
                        color: rates[i].$1.code == state.favorite
                            ? p.accent
                            : p.accent.withValues(alpha: 0.55),
                      ),
                    ),
                    SizedBox(
                      width: 62,
                      child: Text(
                        fmtPct(rates[i].$2),
                        textAlign: TextAlign.right,
                        style: t.titleSmall?.copyWith(fontFeatures: tabular),
                      ),
                    ),
                  ],
                ),
              ),
            ),
        ],
      ),
    );
  }
}

class _TickerCard extends StatelessWidget {
  final String title, subtitle;
  final String? value;
  final double? change;
  final List<double>? history;
  final VoidCallback? onTap;
  const _TickerCard({
    required this.title,
    required this.subtitle,
    required this.value,
    this.change,
    this.history,
    this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 4),
      child: SizedBox(
        width: 168,
        child: PCard(
          onTap: onTap,
          padding: const EdgeInsets.fromLTRB(14, 12, 14, 10),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text(
                      title,
                      style: t.titleSmall,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                  Text(subtitle, style: t.labelSmall),
                ],
              ),
              const SizedBox(height: 8),
              value == null
                  ? const Skeleton(height: 22, width: 100)
                  : FittedBox(
                      fit: BoxFit.scaleDown,
                      alignment: Alignment.centerLeft,
                      child: Text(
                        value!,
                        style: t.titleLarge?.copyWith(
                          fontWeight: FontWeight.w400,
                          fontSize: 22,
                          letterSpacing: -0.6,
                          fontFeatures: tabular,
                        ),
                      ),
                    ),
              const SizedBox(height: 6),
              Expanded(
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    ChangePill(change, compact: true),
                    const SizedBox(width: 8),
                    if ((history?.length ?? 0) >= 2)
                      Expanded(
                        child: Sparkline(
                          history!,
                          strokeWidth: 1.5,
                          fill: false,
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

class _FavoriteCard extends StatelessWidget {
  final CountrySnapshot snapshot;
  final AppState state;
  const _FavoriteCard({required this.snapshot, required this.state});

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    final p = context.pal;
    final s = snapshot;
    final c = s.country;
    final yoy = s.lastYoY, prev = s.prevYoY, rate = s.currentRate;
    final prevRate = s.previousRate;
    return PCard(
      onTap: () => openCountry(context, state, c.code),
      padding: const EdgeInsets.all(22),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              CountryBadge(c.code),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(c.name, style: t.titleLarge),
                    Text(c.centralBank, style: t.bodySmall),
                  ],
                ),
              ),
              Icon(Icons.chevron_right_rounded, color: p.faint),
            ],
          ),
          const SizedBox(height: 20),
          LayoutBuilder(
            builder: (context, box) {
              final wide = box.maxWidth > 520;
              final a = Stat(
                label: tr('Inflación anual', 'Annual inflation'),
                value: yoy == null ? '—' : fmtPct(yoy.value),
                trailing: yoy != null && prev != null
                    ? ChangePill(
                        yoy.value - prev.value,
                        suffix: ' pp',
                        neutral: true,
                        compact: true,
                      )
                    : null,
                caption: yoy == null ? null : monthName(yoy.date),
              );
              final b = Stat(
                label: c.rateName,
                value: rate == null ? '—' : fmtPct(rate.value),
                trailing: rate != null && prevRate != null
                    ? ChangePill(
                        rate.value - prevRate.value,
                        suffix: ' pp',
                        neutral: true,
                        compact: true,
                      )
                    : null,
                caption: prevRate == null
                    ? tr('Sin cambios recientes', 'No recent changes')
                    : tr('vs. anterior', 'vs. previous'),
              );
              final chart = s.inflationYoY.length >= 2
                  ? SizedBox(
                      height: 72,
                      child: FlowChart(
                        s.inflationYoY.map((o) => o.value).toList(),
                        color: p.accent,
                        strokeWidth: 2,
                      ),
                    )
                  : const SizedBox.shrink();
              if (wide) {
                return Row(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    Expanded(child: a),
                    Expanded(child: b),
                    Expanded(child: chart),
                  ],
                );
              }
              return Column(
                children: [
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Expanded(child: a),
                      const SizedBox(width: 12),
                      Expanded(child: b),
                    ],
                  ),
                  const SizedBox(height: 16),
                  chart,
                ],
              );
            },
          ),
        ],
      ),
    );
  }
}

class _FavSkeleton extends StatelessWidget {
  const _FavSkeleton();
  @override
  Widget build(BuildContext context) => const PCard(
    padding: EdgeInsets.all(20),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Skeleton(height: 40, width: 180),
        SizedBox(height: 20),
        Skeleton(height: 56),
        SizedBox(height: 16),
        Skeleton(height: 60),
      ],
    ),
  );
}

class _EventRow extends StatelessWidget {
  final EconomicEvent e;
  const _EventRow(this.e);
  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    final p = context.pal;
    final soon = e.date.difference(DateTime.now()).inDays < 7;
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
      child: Row(
        children: [
          DateTile(e.date),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(e.title, style: t.titleSmall),
                const SizedBox(height: 2),
                Text(countryByCode(e.countryCode).name, style: t.bodySmall),
              ],
            ),
          ),
          Text(
            relativeDays(e.date),
            style: t.labelMedium?.copyWith(
              color: soon ? p.warn : p.muted,
              fontWeight: FontWeight.w600,
            ),
          ),
        ],
      ),
    );
  }
}

/// Fecha en bloque: día grande y mes pequeño.
class DateTile extends StatelessWidget {
  final DateTime date;
  const DateTile(this.date, {super.key});
  @override
  Widget build(BuildContext context) {
    final p = context.pal;
    return Container(
      width: 40,
      padding: const EdgeInsets.symmetric(vertical: 5),
      decoration: BoxDecoration(
        color: p.surface2,
        borderRadius: BorderRadius.circular(12),
      ),
      child: Column(
        children: [
          Text(
            monthShort(date).toUpperCase(),
            style: TextStyle(
              fontFamily: 'Inter',
              fontSize: 9,
              fontWeight: FontWeight.w700,
              letterSpacing: 0.6,
              color: p.accent,
            ),
          ),
          Text(
            '${date.day}',
            style: TextStyle(
              fontFamily: 'Inter',
              fontSize: 17,
              fontWeight: FontWeight.w700,
              color: p.text,
              fontFeatures: tabular,
            ),
          ),
        ],
      ),
    );
  }
}

class _NewsRow extends StatelessWidget {
  final NewsItem n;
  final AppState state;
  const _NewsRow(this.n, {required this.state});
  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    final p = context.pal;
    return InkWell(
      onTap: () => openCountry(context, state, n.country.code),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
        child: Row(
          children: [
            CountryBadge(n.country.code),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Icon(
                        n.isRate
                            ? Icons.account_balance_rounded
                            : Icons.local_offer_outlined,
                        size: 13,
                        color: n.isRate ? p.info : p.warn,
                      ),
                      const SizedBox(width: 5),
                      Text(
                        n.isRate
                            ? tr('TASAS', 'RATES')
                            : tr('INFLACIÓN', 'INFLATION'),
                        style: t.labelSmall?.copyWith(
                          color: n.isRate ? p.info : p.warn,
                        ),
                      ),
                      const SizedBox(width: 8),
                      Text(n.country.name, style: t.labelSmall),
                    ],
                  ),
                  const SizedBox(height: 3),
                  Text(n.title, style: t.titleSmall),
                  const SizedBox(height: 2),
                  Text(
                    n.detail,
                    style: t.bodySmall?.copyWith(fontFeatures: tabular),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

void openCountry(BuildContext context, AppState state, String code) {
  Navigator.of(context).push(
    SmoothRoute(
      builder: (_) =>
          CountryDetailScreen(state: state, country: countryByCode(code)),
    ),
  );
}
