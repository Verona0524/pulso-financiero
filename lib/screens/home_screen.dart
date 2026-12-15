import 'package:material_ui/material_ui.dart';

import '../app_state.dart';
import '../data/calendar_data.dart';
import '../data/countries.dart';
import '../data/market_api.dart';
import '../market_state.dart';
import '../models.dart';
import '../ui/format.dart';
import '../ui/kit.dart';
import '../ui/theme.dart';
import 'country_detail_screen.dart';
import 'settings_screen.dart';

class HomeScreen extends StatelessWidget {
  final AppState state;
  final MarketState market;
  final ValueChanged<int> onNavigate;
  const HomeScreen({
    super.key,
    required this.state,
    required this.market,
    required this.onNavigate,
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

    return Scaffold(
      body: SafeArea(
        bottom: false,
        child: RefreshIndicator(
          onRefresh: state.refresh,
          child: ContentWidth(
            child: ListView(
              padding: const EdgeInsets.only(bottom: 32),
              children: [
                // Encabezado
                Padding(
                  padding: const EdgeInsets.fromLTRB(20, 16, 8, 4),
                  child: Row(
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(cap(longDate(now)), style: t.labelMedium),
                            const SizedBox(height: 4),
                            Text(greeting(now), style: t.headlineLarge),
                          ],
                        ),
                      ),
                      IconButton(
                        tooltip: 'Actualizar',
                        onPressed: state.loading ? null : state.refresh,
                        icon: state.loading
                            ? SizedBox(
                                width: 18,
                                height: 18,
                                child: CircularProgressIndicator(
                                  strokeWidth: 2,
                                  color: p.accent,
                                ),
                              )
                            : const Icon(Icons.refresh_rounded),
                      ),
                      IconButton(
                        tooltip: 'Ajustes',
                        onPressed: () => Navigator.of(context).push(
                          MaterialPageRoute(
                            builder: (_) => SettingsScreen(state: state),
                          ),
                        ),
                        icon: const Icon(Icons.tune_rounded),
                      ),
                    ],
                  ),
                ),
                if (state.errors.isNotEmpty && !state.loading)
                  ErrorNote(
                    state.data.isEmpty
                        ? 'No se pudieron descargar los datos'
                        : 'Algunos países no se actualizaron',
                    detail: state.errors.first,
                    onRetry: state.refresh,
                  ),

                // Cinta de mercados
                SectionHeader(
                  'Mercados ahora',
                  action: 'Ver todo',
                  onAction: () => onNavigate(1),
                ),
                SizedBox(
                  height: 132,
                  child: ListenableBuilder(
                    listenable: market,
                    builder: (context, _) => ListView(
                      scrollDirection: Axis.horizontal,
                      padding: const EdgeInsets.symmetric(horizontal: 16),
                      children: [
                        _TickerCard(
                          title: 'Dólar',
                          subtitle: 'USD/COP',
                          value: market.quotes['USD-COP'] == null
                              ? null
                              : '\$${fmtNum(market.quotes['USD-COP']!.price)}',
                          change: market.dayChangePct('USD-COP'),
                          history: market.dayChart('USD-COP').length >= 2
                              ? [
                                  for (final x in market.dayChart('USD-COP'))
                                    x.price,
                                ]
                              : market.history['USD-COP'],
                          onTap: () => onNavigate(1),
                        ),
                        _TickerCard(
                          title: 'Bitcoin',
                          subtitle: 'BTC/USD',
                          value: market.quotes['BTC-USD'] == null
                              ? null
                              : 'US\$${fmtNum(market.quotes['BTC-USD']!.price, dec: 0)}',
                          change: market.dayChangePct('BTC-USD'),
                          history: market.dayChart('BTC-USD').length >= 2
                              ? [
                                  for (final x in market.dayChart('BTC-USD'))
                                    x.price,
                                ]
                              : market.history['BTC-USD'],
                          onTap: () => onNavigate(1),
                        ),
                        _TickerCard(
                          title: 'Euro',
                          subtitle: 'EUR/USD',
                          value: fxPairs.first.priceFrom(market.fxRates) == null
                              ? null
                              : fmtNum(
                                  fxPairs.first.priceFrom(market.fxRates)!,
                                  dec: 4,
                                ),
                          change: market.fxChangePct(fxPairs.first),
                          onTap: () => onNavigate(1),
                        ),
                        for (final s in market.symbols.take(3))
                          _TickerCard(
                            title: stockNames[s] ?? s,
                            subtitle: s,
                            value: market.quotes[s] == null
                                ? null
                                : 'US\$${fmtNum(market.quotes[s]!.price)}',
                            change: market.quotes[s]?.changePct,
                            history: market.history[s],
                            onTap: () => onNavigate(1),
                          ),
                      ],
                    ),
                  ),
                ),

                // País favorito
                SectionHeader(
                  'Tu país',
                  action: 'Todos',
                  onAction: () => onNavigate(2),
                ),
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                  child: fav == null
                      ? const _FavSkeleton()
                      : _FavoriteCard(snapshot: fav, state: state),
                ),

                // Próximos eventos
                if (upcoming.isNotEmpty) ...[
                  SectionHeader(
                    'Próximos anuncios',
                    action: 'Calendario',
                    onAction: () => onNavigate(3),
                  ),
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
                ],

                // Últimos datos
                SectionHeader('Lo último'),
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
                const SizedBox(height: 16),
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 24),
                  child: Text(
                    'Datos oficiales vía BIS, Coinbase, Yahoo Finance y datos.gov.co. '
                    'Solo informativo, no es asesoría financiera.',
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
                          fontWeight: FontWeight.w700,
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
      padding: const EdgeInsets.all(20),
      gradient: LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        colors: [p.surface2, p.surface],
      ),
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
                label: 'Inflación anual',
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
                    ? 'Sin cambios recientes'
                    : 'vs. anterior',
              );
              final chart = s.inflationYoY.length >= 2
                  ? SizedBox(
                      height: 72,
                      child: Sparkline(
                        s.inflationYoY.map((o) => o.value).toList(),
                        color: p.accent,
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
                        n.isRate ? 'TASAS' : 'INFLACIÓN',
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
    MaterialPageRoute(
      builder: (_) =>
          CountryDetailScreen(state: state, country: countryByCode(code)),
    ),
  );
}
