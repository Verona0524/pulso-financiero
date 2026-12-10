import 'package:material_ui/material_ui.dart';

import '../app_state.dart';
import '../market_state.dart';
import '../data/countries.dart';
import '../widgets/common.dart';
import 'country_detail_screen.dart';
import 'markets_screen.dart' show fmtNum;
import 'settings_screen.dart';

class HomeScreen extends StatelessWidget {
  final AppState state;
  final MarketState market;
  const HomeScreen({super.key, required this.state, required this.market});

  @override
  Widget build(BuildContext context) {
    final news = state.latestNews;
    final fav = state.data[state.favorite];
    final text = Theme.of(context).textTheme;
    return Scaffold(
      appBar: AppBar(
        title: const Text('Pulso Financiero'),
        actions: [
          IconButton(
            tooltip: 'Actualizar',
            onPressed: state.loading ? null : state.refresh,
            icon: const Icon(Icons.refresh),
          ),
          IconButton(
            tooltip: 'Ajustes',
            onPressed: () => Navigator.of(context).push(
              MaterialPageRoute(
                builder: (_) => ListenableBuilder(
                  listenable: state,
                  builder: (_, _) => SettingsScreen(state: state),
                ),
              ),
            ),
            icon: const Icon(Icons.settings),
          ),
        ],
      ),
      body: RefreshIndicator(
        onRefresh: state.refresh,
        child: ListView(
          children: [
            StatusBanner(state: state),
            if (fav != null)
              Card(
                margin: const EdgeInsets.all(12),
                child: InkWell(
                  onTap: () => openCountry(context, state, fav.country.code),
                  child: Padding(
                    padding: const EdgeInsets.all(16),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          '${fav.country.flag}  ${fav.country.name}',
                          style: text.titleLarge,
                        ),
                        const SizedBox(height: 12),
                        Row(
                          children: [
                            Expanded(
                              child: _Kpi(
                                label: 'Inflación anual',
                                value: fav.lastYoY == null
                                    ? '—'
                                    : fmtPct(fav.lastYoY!.value),
                                sub: fav.lastYoY == null
                                    ? ''
                                    : monthName(fav.lastYoY!.date),
                              ),
                            ),
                            Expanded(
                              child: _Kpi(
                                label: fav.country.rateName,
                                value: fav.currentRate == null
                                    ? '—'
                                    : fmtPct(fav.currentRate!.value),
                                sub: fav.country.centralBank,
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ListenableBuilder(
              listenable: market,
              builder: (context, _) {
                final btc = market.quotes['BTC-USD'];
                final cop = market.quotes['USD-COP'];
                if (btc == null && cop == null) return const SizedBox.shrink();
                return Card(
                  margin: const EdgeInsets.symmetric(horizontal: 12),
                  child: ListTile(
                    leading: const Icon(Icons.candlestick_chart),
                    title: Text(
                      [
                        if (cop != null) 'Dólar: \$ ${fmtNum(cop.price)}',
                        if (btc != null)
                          'BTC: US\$ ${fmtNum(btc.price, dec: 0)}',
                      ].join('   ·   '),
                    ),
                    subtitle: const Text('Ver más en Mercados'),
                  ),
                );
              },
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 4),
              child: Text('Últimos datos', style: text.titleMedium),
            ),
            if (news.isEmpty && !state.loading)
              const Padding(
                padding: EdgeInsets.all(24),
                child: Center(child: Text('Aún no hay datos.')),
              ),
            for (final n in news)
              ListTile(
                leading: CircleAvatar(child: Text(n.country.flag)),
                title: Text('${n.country.name}: ${n.title}'),
                subtitle: Text(n.detail),
                trailing: Icon(
                  n.isRate ? Icons.account_balance : Icons.show_chart,
                  size: 20,
                ),
                onTap: () => openCountry(context, state, n.country.code),
              ),
            const SourceNote(),
          ],
        ),
      ),
    );
  }
}

class _Kpi extends StatelessWidget {
  final String label, value, sub;
  const _Kpi({required this.label, required this.value, required this.sub});
  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(label, style: t.labelMedium),
        Text(value, style: t.headlineMedium),
        Text(
          sub,
          style: t.bodySmall,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
        ),
      ],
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
