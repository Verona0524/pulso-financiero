import 'package:material_ui/material_ui.dart';

import '../data/market_api.dart';
import '../i18n.dart';
import '../market_state.dart';
import 'format.dart';
import 'theme.dart';

/// "Yahoo Finance · 4:58 p. m.": de dónde
/// sale el precio del dólar que se ve y de qué hora es.
class DollarSource extends StatelessWidget {
  final MarketState market;
  const DollarSource(this.market, {super.key});

  @override
  Widget build(BuildContext context) {
    final q = market.quotes['USD-COP'];
    if (q == null) return const SizedBox.shrink();
    final backup = q.source != MarketApi.yahoo;
    return Text(
      [
        q.source,
        if (q.source == 'TRM')
          '${q.time.day} ${monthShort(q.time)}'
        else
          _when(q.time, market.api.clock()),
        if (backup) tr('respaldo', 'backup'),
      ].join(' · '),
      style: Theme.of(context).textTheme.bodySmall?.copyWith(
        color: backup ? context.pal.warn : context.pal.faint,
        fontFeatures: tabular,
      ),
    );
  }

  static String _when(DateTime d, DateTime now) {
    final t = d.toLocal(), n = now.toLocal();
    final h = t.hour % 12 == 0 ? 12 : t.hour % 12;
    final hour =
        '$h:${t.minute.toString().padLeft(2, '0')} '
        '${t.hour < 12 ? 'a. m.' : 'p. m.'}';
    final today = t.year == n.year && t.month == n.month && t.day == n.day;
    return today ? hour : '${t.day} ${monthShort(t)}, $hour';
  }
}
