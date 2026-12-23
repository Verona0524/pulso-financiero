import 'package:material_ui/material_ui.dart';

import '../app_state.dart';
import '../data/countries.dart';
import '../home_tiles.dart';
import '../i18n.dart';
import '../instruments.dart';
import '../market_state.dart';
import '../models.dart';
import '../ui/format.dart';
import '../ui/kit.dart';
import '../ui/motion.dart';
import '../ui/theme.dart';
import 'home_screen.dart' show openCountry;
import 'markets_screen.dart' show SearchMode, StockSearchDelegate;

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

/// Tarjeta de Inicio que cada usuario llena con lo que quiera ver: inflación
/// o tasa de cualquier país, o un precio del mercado.
class HomeTileCard extends StatelessWidget {
  final AppState state;
  final MarketState market;
  final int slot;

  /// La gráfica ocupa todo el alto que sobra (tablero en Mac).
  final bool expand;
  final ValueChanged<String> onOpenQuote;
  const HomeTileCard({
    super.key,
    required this.state,
    required this.market,
    required this.slot,
    required this.onOpenQuote,
    this.expand = false,
  });

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: market,
    builder: (context, _) {
      final t = Theme.of(context).textTheme;
      final p = context.pal;
      final tile = HomeTile.parse(market.homeTiles[slot])!;
      final metric = tile.metric;
      final String title;
      final VoidCallback onTap;
      final Widget body;
      if (metric == null) {
        final inst = Instrument(tile.symbol!);
        title = inst.name ?? market.nameOf(inst.symbol) ?? inst.symbol;
        onTap = () => onOpenQuote(inst.symbol);
        body = _quote(context, inst);
      } else {
        final code = tile.country ?? state.favorite;
        final country = countryByCode(code);
        title = switch (metric) {
          CountryMetric.cpi => tr(
            'Inflación ${country.name}',
            '${country.name} inflation',
          ),
          CountryMetric.mom => tr(
            'Inflación mensual ${country.name}',
            '${country.name} monthly inflation',
          ),
          CountryMetric.rate => tr(
            'Tasa de interés ${country.name}',
            '${country.name} interest rate',
          ),
        };
        onTap = () => openCountry(context, state, code);
        body = _country(context, metric, state.data[code]);
      }
      return PCard(
        onTap: onTap,
        padding: const EdgeInsets.fromLTRB(14, 6, 6, 12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    title,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: t.bodySmall,
                  ),
                ),
                IconButton(
                  key: ValueKey('home-tile-$slot'),
                  tooltip: tr('Elegir qué ver aquí', 'Choose what to show'),
                  onPressed: () => showModalBottomSheet<void>(
                    context: context,
                    showDragHandle: true,
                    isScrollControlled: true,
                    backgroundColor: p.surface,
                    builder: (_) => _TilePicker(
                      state: state,
                      market: market,
                      slot: slot,
                      page: context,
                    ),
                  ),
                  icon: Icon(
                    Icons.swap_horiz_rounded,
                    size: 18,
                    color: p.muted,
                  ),
                ),
              ],
            ),
            if (expand)
              Expanded(
                child: Padding(
                  padding: const EdgeInsets.only(right: 8),
                  child: body,
                ),
              )
            else
              Padding(padding: const EdgeInsets.only(right: 8), child: body),
          ],
        ),
      );
    },
  );

  Widget _quote(BuildContext context, Instrument inst) {
    final p = context.pal;
    final key = inst.symbol;
    final q = market.quotes[key];
    final day = market.dayChart(key);
    final change = inst.alwaysLive ? market.dayChangePct(key) : q?.changePct;
    final failed = q == null && market.errors[key] != null;
    return _ValueBody(
      value: q?.price,
      missing: failed,
      format: (v) => inst.format(
        v,
        dec: key == 'BTC-USD' ? 0 : null,
        currency: q?.currency,
      ),
      note: failed
          ? Text(
              tr('Sin conexión con la fuente', 'Source not responding'),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: Theme.of(context).textTheme.bodySmall,
            )
          : ChangePill(change, compact: true),
      series: day.length >= 2
          ? [for (final x in day) x.price]
          : market.history[key] ?? const [],
      color: p.change(change),
      expand: expand,
    );
  }

  Widget _country(
    BuildContext context,
    CountryMetric metric,
    CountrySnapshot? s,
  ) {
    if (metric == CountryMetric.cpi) return _InflationRing(snapshot: s);
    final t = Theme.of(context).textTheme;
    final p = context.pal;
    final isRate = metric == CountryMetric.rate;
    final list = isRate ? s?.policyRate : s?.inflationMoM;
    final n = isRate ? 24 : 12;
    final prev = s?.previousRate;
    final date = s?.lastMoM?.date;
    final note = isRate
        ? (prev == null
              ? null
              : '${tr('Antes', 'Before')}: ${fmtPct(prev.value)}')
        : (date == null ? null : cap(monthYear(date)));
    return _ValueBody(
      value: metric.valueFrom(s),
      missing: s != null && metric.valueFrom(s) == null,
      format: fmtPct,
      note: Text(note ?? '', style: t.bodySmall),
      series: [
        for (final o in (list ?? const <Observation>[]).skip(
          (list?.length ?? 0) > n ? list!.length - n : 0,
        ))
          o.value,
      ],
      color: p.accent,
      expand: expand,
    );
  }
}

/// Número grande, una nota debajo y una gráfica pequeña.
class _ValueBody extends StatelessWidget {
  final double? value;

  /// Ya se sabe que no hay dato (en vez de estar cargando).
  final bool missing;
  final String Function(double) format;
  final Widget note;
  final List<double> series;
  final Color color;
  final bool expand;
  const _ValueBody({
    required this.value,
    required this.missing,
    required this.format,
    required this.note,
    required this.series,
    required this.color,
    required this.expand,
  });

  @override
  Widget build(BuildContext context) {
    final style = Theme.of(context).textTheme.titleLarge?.copyWith(
      fontWeight: FontWeight.w300,
      fontSize: 26,
      letterSpacing: -0.8,
      fontFeatures: tabular,
    );
    final chart = series.length >= 2
        ? FlowChart(
            series,
            color: color,
            fill: false,
            dot: false,
            strokeWidth: 2,
          )
        : const SizedBox.shrink();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (value == null)
          missing
              ? Text('—', style: style)
              : const Skeleton(height: 24, width: 110)
        else
          FittedBox(
            fit: BoxFit.scaleDown,
            alignment: Alignment.centerLeft,
            child: CountUp(value!, format: format, style: style),
          ),
        const SizedBox(height: 6),
        note,
        const SizedBox(height: 10),
        if (expand)
          Expanded(child: chart)
        else
          SizedBox(height: 48, child: chart),
      ],
    );
  }
}

/// Anillo con la inflación anual de un país frente a la meta.
class _InflationRing extends StatelessWidget {
  final CountrySnapshot? snapshot;
  const _InflationRing({required this.snapshot});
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
    return Column(
      children: [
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
          Text(
            '${tr('Meta', 'Target')}: ${fmtNum(target, dec: 0)}%',
            style: t.bodySmall?.copyWith(color: p.muted),
          ),
      ],
    );
  }
}

/// Hoja para elegir qué muestra una tarjeta: primero el país y su dato, y
/// debajo los precios del mercado.
class _TilePicker extends StatefulWidget {
  final AppState state;
  final MarketState market;
  final int slot;

  /// Pantalla de Inicio, para abrir el buscador al cerrar la hoja.
  final BuildContext page;
  const _TilePicker({
    required this.state,
    required this.market,
    required this.slot,
    required this.page,
  });
  @override
  State<_TilePicker> createState() => _TilePickerState();
}

class _TilePickerState extends State<_TilePicker> {
  late final String current = HomeTile.resolve(
    widget.market.homeTiles[widget.slot],
    widget.state.favorite,
  );
  late String country =
      HomeTile.parse(current)?.country ?? widget.state.favorite;

  void _set(String key) =>
      widget.market.setHomeTile(widget.slot, key, widget.state.favorite);

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    final p = context.pal;
    final shape = RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(16),
    );
    Widget option(String key, Widget leading, String title, {String? value}) =>
        ListTile(
          key: ValueKey('tile-$key'),
          shape: shape,
          leading: leading,
          title: Text(title, style: t.titleSmall),
          trailing: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (value != null)
                Text(
                  value,
                  style: t.bodyMedium?.copyWith(
                    color: p.muted,
                    fontFeatures: tabular,
                  ),
                ),
              if (key == current) ...[
                const SizedBox(width: 8),
                Icon(Icons.check_circle_rounded, color: p.accent),
              ],
            ],
          ),
          onTap: () {
            Navigator.of(context).pop();
            _set(key);
          },
        );
    Widget header(String text) => Padding(
      padding: const EdgeInsets.fromLTRB(12, 16, 12, 8),
      child: Text(text, style: t.titleMedium),
    );
    return SafeArea(
      child: ConstrainedBox(
        constraints: BoxConstraints(
          maxHeight: MediaQuery.sizeOf(context).height * 0.85,
        ),
        child: ListView(
          shrinkWrap: true,
          padding: const EdgeInsets.fromLTRB(8, 0, 8, 16),
          children: [
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 12),
              child: Text(
                tr('¿Qué quieres ver aquí?', 'What do you want to see here?'),
                style: t.headlineSmall,
              ),
            ),
            header(tr('Datos de un país', 'Country data')),
            Padding(
              padding: const EdgeInsets.fromLTRB(12, 0, 12, 4),
              child: Wrap(
                spacing: 8,
                runSpacing: 4,
                children: [
                  for (final c in countries)
                    ChoiceChip(
                      key: ValueKey('tile-country-${c.code}'),
                      label: Text(c.name),
                      showCheckmark: false,
                      selected: c.code == country,
                      onSelected: (_) => setState(() => country = c.code),
                    ),
                ],
              ),
            ),
            for (final m in CountryMetric.values)
              option(
                HomeTile.keyFor(m, country),
                CountryBadge(country),
                m.label,
                value: switch (m.valueFrom(widget.state.data[country])) {
                  final v? => fmtPct(v),
                  null => null,
                },
              ),
            header(tr('Mercados', 'Markets')),
            // Una acción elegida antes con el buscador también sale marcada.
            if (HomeTile.parse(current)?.symbol case final s?
                when !summaryOptions.containsKey(s))
              option(s, SymbolBadge(s), widget.market.nameOf(s) ?? s),
            for (final e in summaryOptions.entries)
              option(
                e.key,
                SymbolBadge(e.value.$3),
                tr(e.value.$1, e.value.$2),
              ),
            ListTile(
              shape: shape,
              leading: Icon(Icons.search_rounded, color: p.accent),
              title: Text(
                tr('Buscar una acción…', 'Search a stock…'),
                style: t.titleSmall,
              ),
              onTap: () async {
                Navigator.of(context).pop();
                final s = await showSearch(
                  context: widget.page,
                  delegate: StockSearchDelegate(
                    widget.market,
                    mode: SearchMode.pick,
                  ),
                );
                if (s != null) _set(s);
              },
            ),
          ],
        ),
      ),
    );
  }
}
