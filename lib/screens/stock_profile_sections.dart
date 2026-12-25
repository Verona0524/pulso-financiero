import 'package:material_ui/material_ui.dart';
import 'package:url_launcher/url_launcher.dart';

import '../data/market_api.dart';
import '../data/stock_profile.dart';
import '../i18n.dart';
import '../ui/format.dart';
import '../ui/kit.dart';
import '../ui/theme.dart';

/// Empresa, dividendos y noticias en el detalle de una acción. Cada parte se
/// carga por su cuenta: si una falla, las otras se ven.
class StockProfileSections extends StatefulWidget {
  final MarketApi api;
  final String symbol;
  final Quote? quote;
  const StockProfileSections({
    super.key,
    required this.api,
    required this.symbol,
    required this.quote,
  });
  @override
  State<StockProfileSections> createState() => _StockProfileSectionsState();
}

class _StockProfileSectionsState extends State<StockProfileSections> {
  late Future<Fundamentals> _company;
  late Future<List<Dividend>> _dividends;
  Future<List<StockNews>>? _news;

  @override
  void initState() {
    super.initState();
    _company = widget.api.fundamentals(widget.symbol);
    _dividends = widget.api.dividends(widget.symbol);
    _loadNews();
  }

  @override
  void didUpdateWidget(StockProfileSections old) {
    super.didUpdateWidget(old);
    _loadNews();
  }

  /// Espera la cotización, que trae el nombre de la empresa.
  void _loadNews() {
    final q = widget.quote;
    if (_news != null || q == null) return;
    _news = widget.api.news(widget.symbol, name: q.name);
  }

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      _Section(
        title: tr('Empresa', 'Company'),
        future: _company,
        // Con llaves: setState no acepta una función que devuelva un Future.
        onRetry: () => setState(() {
          _company = widget.api.fundamentals(widget.symbol);
        }),
        // Los índices y fondos no tienen estados financieros.
        builder: (context, f) => f.isEmpty ? null : _companyRows(context, f),
      ),
      _Section(
        title: tr('Dividendos', 'Dividends'),
        future: _dividends,
        onRetry: () => setState(() {
          _dividends = widget.api.dividends(widget.symbol);
        }),
        builder: _dividendRows,
      ),
      if (_news != null)
        _Section(
          title: tr('Noticias', 'News'),
          future: _news!,
          onRetry: () => setState(() {
            _news = null;
            _loadNews();
          }),
          builder: _newsRows,
        ),
    ],
  );

  Widget _companyRows(BuildContext context, Fundamentals f) {
    final q = widget.quote;
    final cap = q == null ? null : f.marketCap(q.price, q.currency);
    final quarter = f.quarters.lastOrNull;
    final growth = f.quarterGrowth;
    String at(DateTime d) => tr('al ${_day(d)}', 'as of ${_day(d)}');
    return Column(
      children: [
        ProfileRow(
          tr('Valor de la empresa', 'Market cap'),
          cap == null
              ? tr('No disponible', 'Not available')
              : bigMoney(cap, q!.currency),
          note: cap == null
              ? null
              : tr(
                  'Acciones en circulación × precio actual',
                  'Shares outstanding × current price',
                ),
        ),
        if (f.revenue case final r?)
          ProfileRow(
            tr('Ingresos', 'Revenue'),
            bigMoney(r.value, r.currency),
            note: tr('12 meses ${at(r.asOf)}', '12 months ${at(r.asOf)}'),
          ),
        if (f.netIncome case final n?)
          ProfileRow(
            n.value < 0
                ? tr('Pérdida neta', 'Net loss')
                : tr('Utilidad neta', 'Net income'),
            bigMoney(n.value, n.currency),
            note: tr('12 meses ${at(n.asOf)}', '12 months ${at(n.asOf)}'),
          ),
        if (quarter != null)
          ProfileRow(
            quarter.value < 0
                ? tr('Pérdida del trimestre', 'Quarterly loss')
                : tr('Utilidad del trimestre', 'Quarterly income'),
            bigMoney(quarter.value, quarter.currency),
            note:
                at(quarter.asOf) +
                (growth == null
                    ? ''
                    : tr(
                        ' · ${_signed(growth)} frente a un año antes',
                        ' · ${_signed(growth)} vs. a year earlier',
                      )),
          ),
        if (f.pe case final pe? when f.sameCurrency(q?.currency))
          ProfileRow(
            tr('Precio / utilidad', 'P/E ratio'),
            fmtNum(pe.value),
            note: at(pe.asOf),
          ),
      ],
    );
  }

  Widget? _dividendRows(BuildContext context, List<Dividend> all) {
    final q = widget.quote;
    if (all.isEmpty) {
      return Text(
        tr(
          'Sin dividendos en los últimos 5 años.',
          'No dividends in the last 5 years.',
        ),
        style: Theme.of(context).textTheme.bodyMedium
            ?.copyWith(color: context.pal.muted),
      );
    }
    final now = widget.api.clock();
    final year = all.where(
      (d) => !d.date.isAfter(now) && now.difference(d.date).inDays < 365,
    );
    final total = year.fold(0.0, (s, d) => s + d.amount);
    return Column(
      children: [
        ProfileRow(
          tr('Últimos 12 meses', 'Last 12 months'),
          stockMoney(total, q?.currency),
          note: q == null
              ? null
              : tr(
                  '${fmtNum(total / q.price * 100)}% del precio actual',
                  '${fmtNum(total / q.price * 100)}% of the current price',
                ),
        ),
        for (final d in all.take(4))
          ProfileRow(
            _day(d.date),
            stockMoney(d.amount, q?.currency),
            note: tr('Por acción · fecha ex-dividendo', 'Per share · ex-date'),
          ),
      ],
    );
  }

  Widget _newsRows(BuildContext context, List<StockNews> news) {
    final t = Theme.of(context).textTheme;
    final p = context.pal;
    if (news.isEmpty) {
      return Text(
        tr('Sin noticias recientes.', 'No recent news.'),
        style: t.bodyMedium?.copyWith(color: p.muted),
      );
    }
    return Column(
      children: [
        for (final n in news)
          InkWell(
            onTap: () => _open(context, n.link),
            child: Container(
              padding: const EdgeInsets.symmetric(vertical: 14),
              decoration: BoxDecoration(
                border: Border(bottom: BorderSide(color: p.border)),
              ),
              child: Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          n.title,
                          style: t.titleSmall,
                          maxLines: 3,
                          overflow: TextOverflow.ellipsis,
                        ),
                        const SizedBox(height: 4),
                        Text(
                          '${n.publisher} · ${_day(n.time)}',
                          style: t.bodySmall,
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 12),
                  Icon(Icons.open_in_new_rounded, size: 18, color: p.muted),
                ],
              ),
            ),
          ),
      ],
    );
  }

  Future<void> _open(BuildContext context, Uri link) async {
    final messenger = ScaffoldMessenger.of(context);
    var ok = false;
    try {
      ok = await launchUrl(link, mode: LaunchMode.externalApplication);
    } catch (_) {
      // Sin navegador disponible: se avisa abajo.
    }
    if (!ok) {
      messenger.showSnackBar(
        SnackBar(
          content: Text(
            tr('No se pudo abrir la noticia', 'Couldn\'t open the article'),
          ),
        ),
      );
    }
  }
}

String _signed(double pct) =>
    '${pct < 0 ? '−' : '+'}${fmtNum(pct.abs(), dec: 1)}%';

String _day(DateTime d) => isEn
    ? '${monthShort(d)} ${d.day}, ${d.year}'
    : '${d.day} ${monthShort(d)} ${d.year}';

/// Título, carga, error con reintento y contenido. Sin contenido no se ve.
class _Section<T> extends StatelessWidget {
  final String title;
  final Future<T> future;
  final VoidCallback onRetry;
  final Widget? Function(BuildContext, T) builder;
  const _Section({
    required this.title,
    required this.future,
    required this.onRetry,
    required this.builder,
  });

  @override
  Widget build(BuildContext context) => FutureBuilder<T>(
    future: future,
    builder: (context, snap) {
      final Widget? child;
      if (snap.connectionState != ConnectionState.done) {
        child = const Skeleton(height: 60, width: double.infinity);
      } else if (snap.hasError) {
        child = TextButton(
          onPressed: onRetry,
          child: Text(
            tr('No se pudo cargar. Reintentar', 'Couldn\'t load. Retry'),
          ),
        );
      } else {
        child = builder(context, snap.data as T);
      }
      if (child == null) return const SizedBox.shrink();
      return Padding(
        padding: const EdgeInsets.only(top: 28),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(title, style: Theme.of(context).textTheme.headlineSmall),
            const SizedBox(height: 8),
            child,
          ],
        ),
      );
    },
  );
}

/// Etiqueta con una nota debajo (fecha o explicación) y su valor.
class ProfileRow extends StatelessWidget {
  final String label, value;
  final String? note;
  const ProfileRow(this.label, this.value, {super.key, this.note});
  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    final p = context.pal;
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 12),
      decoration: BoxDecoration(
        border: Border(bottom: BorderSide(color: p.border)),
      ),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(label, style: t.bodyMedium?.copyWith(color: p.muted)),
                if (note != null)
                  Text(note!, style: t.bodySmall?.copyWith(color: p.faint)),
              ],
            ),
          ),
          const SizedBox(width: 12),
          Text(value, style: t.titleSmall?.copyWith(fontFeatures: tabular)),
        ],
      ),
    );
  }
}
