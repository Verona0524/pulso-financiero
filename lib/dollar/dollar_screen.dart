import 'package:flutter/services.dart' show Clipboard, ClipboardData;
import 'package:material_ui/material_ui.dart';

import '../data/market_api.dart';
import '../i18n.dart';
import '../market_state.dart';
import '../newsletter/legal.dart' show recordatorioLegal;
import '../newsletter/widgets.dart' show BoldText, Bullets, KeyValueTable;
import '../ui/dollar_source.dart';
import '../ui/format.dart';
import '../ui/hourly_chart.dart';
import '../ui/kit.dart';
import '../ui/motion.dart';
import '../ui/theme.dart';
import 'dollar_state.dart';
import 'models.dart';

String _signed(double v) =>
    '${v > 0 ? '+' : ''}${v < 0 ? '−' : ''}${fmtCop(v.abs())}';

String _periodo(LecturaDolar l) {
  String d(DateTime x) =>
      isEn ? '${monthShort(x)} ${x.day}' : '${x.day} ${monthShort(x)}';
  return l.semanal
      ? tr(
          'Semana del ${d(l.desde)} al ${d(l.hasta)}',
          'Week of ${d(l.desde)} to ${d(l.hasta)}',
        )
      : cap(longDate(l.hasta));
}

/// Apartado Dólar (solo versión personal): precio en vivo y lo que dice el
/// agente de Jhon sobre el movimiento del dólar en Colombia.
class DollarScreen extends StatelessWidget {
  final DollarState dollar;
  final MarketState market;
  const DollarScreen({super.key, required this.dollar, required this.market});

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: dollar,
      builder: (context, _) {
        final t = Theme.of(context).textTheme;
        final p = context.pal;
        final l = dollar.actual;
        return Scaffold(
          body: SafeArea(
            bottom: false,
            child: RefreshIndicator(
              color: p.accent,
              onRefresh: () => Future.wait([dollar.refresh(), market.tick()]),
              child: ContentWidth(
                max: 820,
                child: ListView(
                  padding: const EdgeInsets.only(bottom: 32),
                  physics: const AlwaysScrollableScrollPhysics(),
                  children: [
                    Padding(
                      padding: const EdgeInsets.fromLTRB(20, 16, 12, 12),
                      child: Row(
                        children: [
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  tr('Dólar', 'Dollar'),
                                  style: t.headlineLarge,
                                ),
                                const SizedBox(height: 4),
                                Text(
                                  tr(
                                    'El precio en vivo y la lectura de tu agente',
                                    'Live price and your agent\'s reading',
                                  ),
                                  style: t.bodySmall,
                                ),
                              ],
                            ),
                          ),
                          IconButton(
                            tooltip: tr(
                              'Conectar el agente',
                              'Connect the agent',
                            ),
                            onPressed: () => _openSource(context),
                            icon: const Icon(Icons.link_rounded),
                          ),
                        ],
                      ),
                    ),
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 16),
                      child: _LiveCard(market: market),
                    ),
                    if (dollar.error != null)
                      ErrorNote(
                        tr(
                          'No se pudo actualizar la lectura del agente',
                          'Couldn\'t update the agent\'s reading',
                        ),
                        detail: dollar.error,
                        onRetry: dollar.refresh,
                      ),
                    if (l == null)
                      Padding(
                        padding: const EdgeInsets.fromLTRB(16, 16, 16, 0),
                        child: _Empty(
                          loading: dollar.loading,
                          onConnect: () => _openSource(context),
                        ),
                      )
                    else ...[
                      LecturaView(l, now: dollar.clock()),
                      if (dollar.lecturas.length > 1) ...[
                        SectionHeader(
                          tr('Lecturas anteriores', 'Previous readings'),
                        ),
                        Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 16),
                          child: _History(dollar: dollar),
                        ),
                      ],
                    ],
                  ],
                ),
              ),
            ),
          ),
        );
      },
    );
  }

  void _openSource(BuildContext context) => showModalBottomSheet<void>(
    context: context,
    showDragHandle: true,
    isScrollControlled: true,
    backgroundColor: context.pal.surface,
    builder: (_) => _SourceSheet(dollar: dollar),
  );
}

/// Precio en vivo del USD/COP con gráfica de hoy, la semana o el mes, y TRM.
class _LiveCard extends StatefulWidget {
  final MarketState market;
  const _LiveCard({required this.market});
  @override
  State<_LiveCard> createState() => _LiveCardState();
}

class _LiveCardState extends State<_LiveCard> {
  static const _ranges = [ChartRange.dia, ChartRange.semana, ChartRange.mes];
  int i = 0;
  final Map<ChartRange, List<PricePoint>> _cache = {};

  Future<void> _pick(int n) async {
    setState(() => i = n);
    final r = _ranges[n];
    if (r == ChartRange.dia || _cache.containsKey(r)) return;
    try {
      final pts = await widget.market.api.stockChart('COP=X', r);
      if (mounted) setState(() => _cache[r] = pts);
    } catch (_) {
      if (mounted) setState(() => _cache[r] = const []);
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
        final r = _ranges[i];
        final q = m.quotes['USD-COP'];
        final trm = m.quotes['TRM'];
        final day = m.dayChart('USD-COP');
        final pts = r == ChartRange.dia ? day : _cache[r];
        // En semana y mes la variación es la de la gráfica que se ve.
        final change = r == ChartRange.dia
            ? m.dayChange('USD-COP')
            : pts == null || pts.length < 2
            ? null
            : PriceChange.between(
                pts.first.price,
                q?.source == MarketApi.yahoo ? q!.price : pts.last.price,
              );
        String fecha(DateTime d) => '${d.day} ${monthShort(d)}';
        return PCard(
          padding: const EdgeInsets.all(20),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  LiveDot(active: m.running),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      tr('Dólar en Colombia · USD/COP', 'USD/COP'),
                      style: t.bodySmall,
                    ),
                  ),
                  ChangePill(change?.pct),
                ],
              ),
              const SizedBox(height: 8),
              Text(
                q == null ? '—' : fmtCop(q.price),
                style: t.displaySmall?.copyWith(fontFeatures: tabular),
              ),
              if (change != null) ...[
                const SizedBox(height: 4),
                PesosChange(change.amount),
              ],
              const SizedBox(height: 4),
              DollarSource(m),
              if (trm != null) ...[
                const SizedBox(height: 4),
                Text(
                  '${tr('TRM oficial', 'Official TRM')}: ${fmtCop(trm.price)}',
                  style: t.bodySmall,
                ),
              ],
              const SizedBox(height: 16),
              SizedBox(
                height: 170,
                child: pts == null
                    ? const Skeleton(height: 170)
                    : pts.length < 2
                    ? Center(
                        child: Text(
                          tr('Sin gráfica por ahora', 'No chart right now'),
                          style: t.bodySmall?.copyWith(color: p.faint),
                        ),
                      )
                    : r == ChartRange.dia
                    ? HourlyChart(pts, format: fmtCop)
                    : PeriodChart(
                        pts,
                        format: fmtCop,
                        labelOf: fecha,
                        tooltipOf: fecha,
                      ),
              ),
              const SizedBox(height: 14),
              Segmented(
                labels: [
                  tr('24 horas', '24 hours'),
                  tr('Semana', 'Week'),
                  tr('Mes', 'Month'),
                ],
                index: i,
                onChanged: _pick,
              ),
            ],
          ),
        );
      },
    );
  }
}

class _Empty extends StatelessWidget {
  final bool loading;
  final VoidCallback onConnect;
  const _Empty({required this.loading, required this.onConnect});

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    if (loading) return const Skeleton(height: 120);
    return PCard(
      padding: const EdgeInsets.all(20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            tr(
              'Tu agente aún no ha enviado una lectura',
              'Your agent hasn\'t sent a reading yet',
            ),
            style: t.titleMedium,
          ),
          const SizedBox(height: 6),
          Text(
            tr(
              'Cuando la publique, aquí verás qué pasó con el dólar, por qué y las claves para vigilar.',
              'Once it does, you\'ll see here what the dollar did, why, and what to watch.',
            ),
            style: t.bodySmall,
          ),
          const SizedBox(height: 14),
          FilledButton(
            onPressed: onConnect,
            child: Text(tr('Conectar el agente', 'Connect the agent')),
          ),
        ],
      ),
    );
  }
}

/// Una lectura completa del agente.
class LecturaView extends StatelessWidget {
  final LecturaDolar l;
  final DateTime now;
  const LecturaView(this.l, {super.key, required this.now});

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    final p = context.pal;
    final g = l.generadoBogota;
    final hora = hhmmss(g).substring(0, 5);
    final rows = <(String, String)>[
      if (l.apertura != null) (tr('Apertura', 'Open'), fmtCop(l.apertura!)),
      (
        l.semanal ? tr('Cierre', 'Close') : tr('Precio', 'Price'),
        fmtCop(l.cierre),
      ),
      if (l.cambio != null) (tr('Cambio', 'Change'), _signed(l.cambio!)),
      if (l.maximo != null) (tr('Máximo', 'High'), fmtCop(l.maximo!)),
      if (l.minimo != null) (tr('Mínimo', 'Low'), fmtCop(l.minimo!)),
      if (l.mayorMovimiento case final m?)
        (
          '${tr('Mayor movimiento', 'Biggest move')} (${weekdayLong(m.fecha)})',
          _signed(m.cambio),
        ),
      if (l.internacional case final x?)
        (
          '${tr('Referencia internacional', 'International reference')}${x.hora == null ? '' : ' (${x.hora})'}',
          fmtCop(x.valor),
        ),
      if (l.trm case final x?)
        ('TRM (${x.fecha.day} ${monthShort(x.fecha)})', fmtCop(x.valor)),
    ];
    Widget block(Widget child) => Padding(
      padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
      child: PCard(padding: const EdgeInsets.all(20), child: child),
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SectionHeader(tr('Lo que dice tu agente', 'What your agent says')),
        block(
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(_periodo(l), style: t.bodySmall),
              if (l.titular != null) ...[
                const SizedBox(height: 6),
                Text(l.titular!, style: t.headlineSmall),
              ],
              if (l.senal != null) ...[
                const SizedBox(height: 12),
                _SenalChip(l.senal!, l.confianza),
              ],
              if (l.vencida(now)) ...[
                const SizedBox(height: 12),
                Row(
                  children: [
                    Icon(Icons.history_rounded, size: 18, color: p.warn),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        tr(
                          'Esta lectura ya es vieja. Espera la próxima antes de tenerla en cuenta.',
                          'This reading is out of date. Wait for the next one before relying on it.',
                        ),
                        style: t.bodySmall?.copyWith(color: p.warn),
                      ),
                    ),
                  ],
                ),
              ],
              for (final s in l.resumen) ...[
                const SizedBox(height: 12),
                BoldText(s),
              ],
              const SizedBox(height: 14),
              Text(
                tr(
                  'Escrita el ${g.day} ${monthShort(g)} a las $hora, hora de Colombia',
                  'Written ${monthShort(g)} ${g.day} at $hora, Colombia time',
                ),
                style: t.bodySmall?.copyWith(color: p.faint),
              ),
            ],
          ),
        ),
        block(KeyValueTable(rows)),
        if (l.dias.isNotEmpty)
          block(
            Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(tr('Día por día', 'Day by day'), style: t.titleMedium),
                const SizedBox(height: 6),
                for (final d in l.dias)
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 7),
                    child: Row(
                      children: [
                        Expanded(
                          child: Text(
                            '${cap(weekdayShort(d.fecha))} ${d.fecha.day}',
                            style: t.bodyMedium,
                          ),
                        ),
                        Text(
                          fmtCop(d.cierre),
                          style: t.titleSmall?.copyWith(fontFeatures: tabular),
                        ),
                        SizedBox(
                          width: 92,
                          child: Text(
                            d.cambio == null ? '' : _signed(d.cambio!),
                            textAlign: TextAlign.right,
                            style: t.bodySmall?.copyWith(
                              color: p.change(d.cambio),
                              fontFeatures: tabular,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
              ],
            ),
          ),
        if (l.claves.isNotEmpty)
          block(
            Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(tr('Claves', 'Key points'), style: t.titleMedium),
                const SizedBox(height: 10),
                Bullets(l.claves, color: p.accent),
              ],
            ),
          ),
        if (l.textoMd != null)
          block(
            Theme(
              data: Theme.of(context)
                  .copyWith(dividerColor: Colors.transparent),
              child: ExpansionTile(
                tilePadding: EdgeInsets.zero,
                childrenPadding: EdgeInsets.zero,
                expandedCrossAxisAlignment: CrossAxisAlignment.start,
                title: Text(
                  tr('Lectura completa', 'Full reading'),
                  style: t.titleMedium,
                ),
                children: _markdown(context, l.textoMd!),
              ),
            ),
          ),
        Padding(
          padding: const EdgeInsets.fromLTRB(20, 4, 20, 0),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // El aviso siempre se muestra, aunque el agente no lo mande.
              Text(l.aviso ?? recordatorioLegal, style: t.bodySmall),
              if (l.fuentes.isNotEmpty) ...[
                const SizedBox(height: 8),
                Text(
                  '${tr('Fuentes', 'Sources')}: ${l.fuentes.map((f) => f.nombre).join(', ')}',
                  style: t.bodySmall?.copyWith(color: p.faint),
                ),
              ],
            ],
          ),
        ),
      ],
    );
  }

  /// Markdown sencillo: títulos, viñetas y negrillas.
  static List<Widget> _markdown(BuildContext context, String md) {
    final t = Theme.of(context).textTheme;
    return [
      for (final raw in md.split('\n'))
        if (raw.trim() case final s when s.isNotEmpty)
          Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: s.startsWith('#')
                ? Text(
                    s.replaceFirst(RegExp(r'^#+\s*'), '').replaceAll('**', ''),
                    style: t.titleSmall,
                  )
                : RegExp(r'^[-*]\s').hasMatch(s)
                ? Bullets([s.substring(2)])
                : BoldText(s),
          ),
    ];
  }
}

class _SenalChip extends StatelessWidget {
  final Senal senal;
  final String? confianza;
  const _SenalChip(this.senal, this.confianza);

  @override
  Widget build(BuildContext context) {
    final p = context.pal;
    final (color, text) = switch (senal) {
      Senal.comprar => (p.up, tr('Comprar', 'Buy')),
      Senal.vender => (p.down, tr('Vender', 'Sell')),
      Senal.esperar => (p.warn, tr('Esperar', 'Wait')),
      Senal.sinSenal => (p.muted, tr('Sin señal', 'No signal')),
    };
    final conf = switch (confianza) {
      'alta' => tr('confianza alta', 'high confidence'),
      'media' => tr('confianza media', 'medium confidence'),
      'baja' => tr('confianza baja', 'low confidence'),
      _ => null,
    };
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.14),
        borderRadius: BorderRadius.circular(99),
      ),
      child: Text(
        [text, ?conf].join(' · '),
        style: TextStyle(
          fontFamily: 'Inter',
          fontSize: 13,
          fontWeight: FontWeight.w600,
          color: color,
        ),
      ),
    );
  }
}

class _History extends StatelessWidget {
  final DollarState dollar;
  const _History({required this.dollar});

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    final p = context.pal;
    final items = dollar.lecturas.skip(1).toList();
    return PCard(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Column(
        children: [
          for (final (i, l) in items.indexed) ...[
            if (i > 0) Divider(indent: 16, color: p.border, height: 1),
            ListTile(
              title: Text(_periodo(l), style: t.titleSmall),
              subtitle: l.titular == null
                  ? null
                  : Text(l.titular!, style: t.bodySmall),
              trailing: Text(
                fmtCop(l.cierre),
                style: t.titleSmall?.copyWith(fontFeatures: tabular),
              ),
              onTap: () => Navigator.of(context).push(
                SmoothRoute(
                  builder: (_) => Scaffold(
                    appBar: AppBar(title: Text(_periodo(l))),
                    body: ContentWidth(
                      max: 820,
                      child: SingleChildScrollView(
                        padding: const EdgeInsets.only(bottom: 32),
                        // En el historial no hace falta avisar que es vieja.
                        child: LecturaView(l, now: l.generado),
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }
}

/// De dónde salen las lecturas: una dirección o el JSON pegado.
class _SourceSheet extends StatefulWidget {
  final DollarState dollar;
  const _SourceSheet({required this.dollar});
  @override
  State<_SourceSheet> createState() => _SourceSheetState();
}

class _SourceSheetState extends State<_SourceSheet> {
  late final _url = TextEditingController(text: widget.dollar.url);
  String? _error;

  @override
  void dispose() {
    _url.dispose();
    super.dispose();
  }

  Future<void> _run(Future<void> Function() job) async {
    try {
      await job();
      if (mounted) Navigator.of(context).pop();
    } on FormatException catch (e) {
      if (mounted) setState(() => _error = e.message);
    }
  }

  Future<void> _paste() => _run(() async {
    final ClipboardData? d = await Clipboard.getData(Clipboard.kTextPlain);
    await widget.dollar.importar(d?.text ?? '');
  });

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    return SafeArea(
      child: Padding(
        padding: EdgeInsets.fromLTRB(
          20,
          0,
          20,
          20 + MediaQuery.viewInsetsOf(context).bottom,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              tr('Conectar el agente', 'Connect the agent'),
              style: t.titleLarge,
            ),
            const SizedBox(height: 6),
            Text(
              tr(
                'Escribe la dirección donde tu agente publica dolar.json, o copia ese archivo y pégalo aquí.',
                'Enter the address where your agent publishes dolar.json, or copy that file and paste it here.',
              ),
              style: t.bodySmall,
            ),
            const SizedBox(height: 14),
            TextField(
              controller: _url,
              keyboardType: TextInputType.url,
              autocorrect: false,
              decoration: InputDecoration(
                labelText: tr('Dirección', 'Address'),
                hintText: 'https://…/dolar.json',
                errorText: _error,
                errorMaxLines: 3,
              ),
            ),
            const SizedBox(height: 14),
            FilledButton(
              onPressed: () => _run(() => widget.dollar.setUrl(_url.text)),
              child: Text(tr('Guardar', 'Save')),
            ),
            const SizedBox(height: 8),
            TextButton(
              onPressed: _paste,
              child: Text(
                tr('Pegar el archivo copiado', 'Paste the copied file'),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
