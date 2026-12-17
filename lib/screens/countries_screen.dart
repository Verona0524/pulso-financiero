import 'package:material_ui/material_ui.dart';

import '../app_state.dart';
import '../data/countries.dart';
import '../models.dart';
import '../ui/kit.dart';
import '../ui/theme.dart';
import 'home_screen.dart';
import '../i18n.dart';

class CountriesScreen extends StatelessWidget {
  final AppState state;
  const CountriesScreen({super.key, required this.state});

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    return Scaffold(
      body: SafeArea(
        bottom: false,
        child: ContentWidth(
          child: CustomScrollView(
            slivers: [
              SliverToBoxAdapter(
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(20, 16, 20, 4),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(tr('Países', 'Countries'), style: t.headlineLarge),
                      const SizedBox(height: 4),
                      Text(
                        tr(
                          'Inflación y tasas de los bancos centrales',
                          'Inflation and central bank rates',
                        ),
                        style: t.bodySmall,
                      ),
                    ],
                  ),
                ),
              ),
              if (state.errors.isNotEmpty && !state.loading)
                SliverToBoxAdapter(
                  child: ErrorNote(
                    tr(
                      'Algunos datos no se actualizaron',
                      'Some data didn\'t update',
                    ),
                    detail: state.errors.first,
                    onRetry: state.refresh,
                  ),
                ),
              SliverPadding(
                padding: const EdgeInsets.fromLTRB(16, 16, 16, 32),
                sliver: SliverLayoutBuilder(
                  builder: (context, c) {
                    final cols = c.crossAxisExtent > 640 ? 2 : 1;
                    return SliverGrid(
                      gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                        crossAxisCount: cols,
                        mainAxisSpacing: 12,
                        crossAxisSpacing: 12,
                        mainAxisExtent: 164,
                      ),
                      delegate: SliverChildBuilderDelegate(
                        (context, i) => _CountryCard(
                          country: countries[i],
                          snapshot: state.data[countries[i].code],
                          state: state,
                        ),
                        childCount: countries.length,
                      ),
                    );
                  },
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _CountryCard extends StatelessWidget {
  final Country country;
  final CountrySnapshot? snapshot;
  final AppState state;
  const _CountryCard({
    required this.country,
    required this.snapshot,
    required this.state,
  });

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    final p = context.pal;
    final s = snapshot;
    final yoy = s?.lastYoY, prev = s?.prevYoY, rate = s?.currentRate;
    final prevRate = s?.previousRate;
    final isFav = state.favorite == country.code;
    return PCard(
      onTap: () => openCountry(context, state, country.code),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              CountryBadge(country.code, size: 36),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Flexible(
                          child: Text(
                            country.name,
                            style: t.titleMedium,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                        if (isFav) ...[
                          const SizedBox(width: 6),
                          Icon(Icons.star_rounded, size: 16, color: p.warn),
                        ],
                      ],
                    ),
                    Text(
                      country.centralBank,
                      style: t.bodySmall,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ],
                ),
              ),
            ],
          ),
          const Spacer(),
          Row(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Expanded(
                child: Stat(
                  label: tr('Inflación', 'Inflation'),
                  value: yoy == null ? '—' : fmtPct(yoy.value),
                  valueStyle: t.headlineSmall,
                  trailing: yoy != null && prev != null
                      ? ChangePill(
                          yoy.value - prev.value,
                          suffix: ' pp',
                          neutral: true,
                          compact: true,
                        )
                      : null,
                ),
              ),
              Expanded(
                child: Stat(
                  label: tr('Tasa', 'Rate'),
                  value: rate == null ? '—' : fmtPct(rate.value),
                  valueStyle: t.headlineSmall,
                  trailing: rate != null && prevRate != null
                      ? ChangePill(
                          rate.value - prevRate.value,
                          suffix: ' pp',
                          neutral: true,
                          compact: true,
                        )
                      : null,
                ),
              ),
              SizedBox(
                width: 84,
                height: 52,
                child: (s?.inflationYoY.length ?? 0) >= 2
                    ? Sparkline(
                        s!.inflationYoY.map((o) => o.value).toList(),
                        strokeWidth: 1.6,
                      )
                    : null,
              ),
            ],
          ),
        ],
      ),
    );
  }
}
