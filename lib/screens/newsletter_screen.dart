import 'package:material_ui/material_ui.dart';

import '../newsletter/legal.dart';
import '../newsletter/models.dart';
import '../newsletter/newsletter_state.dart';
import '../newsletter/widgets.dart';
import '../ui/format.dart';
import '../ui/kit.dart';
import '../ui/theme.dart';
import 'newsletter_company_screen.dart';
import 'newsletter_editor_screen.dart';
import 'newsletter_subscribe_screen.dart';
import '../i18n.dart';

/// Sección pública "Newsletter": edición de la semana, archivo y suscripción.
class NewsletterScreen extends StatefulWidget {
  final NewsletterState news;
  const NewsletterScreen({super.key, required this.news});

  @override
  State<NewsletterScreen> createState() => _NewsletterScreenState();
}

class _NewsletterScreenState extends State<NewsletterScreen> {
  int tab = 0;
  String query = '';

  NewsletterState get news => widget.news;

  void _openMenu() {
    showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      backgroundColor: context.pal.surface,
      builder: (ctx) => ListenableBuilder(
        listenable: news,
        builder: (ctx, _) => SafeArea(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              ListTile(
                leading: const Icon(Icons.mail_outline_rounded),
                title: Text(tr('Suscribirme por correo', 'Subscribe by email')),
                onTap: () {
                  Navigator.pop(ctx);
                  _openSubscribe();
                },
              ),
              SwitchListTile(
                secondary: const Icon(Icons.edit_note_rounded),
                title: Text(tr('Modo editor', 'Editor mode')),
                subtitle: Text(
                  tr(
                    'Importar ediciones aprobadas, verlas en vista previa y publicarlas.',
                    'Import approved editions, preview and publish them.',
                  ),
                ),
                value: news.editorMode,
                onChanged: news.setEditorMode,
              ),
              const SizedBox(height: 8),
            ],
          ),
        ),
      ),
    );
  }

  void _openSubscribe() => Navigator.of(context).push(
    MaterialPageRoute(builder: (_) => NewsletterSubscribeScreen(news: news)),
  );

  void _openEditor() => Navigator.of(
    context,
  ).push(MaterialPageRoute(builder: (_) => NewsletterEditorScreen(news: news)));

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: news,
      builder: (context, _) {
        final t = Theme.of(context).textTheme;
        final actual = news.actual;
        return Scaffold(
          body: SafeArea(
            bottom: false,
            child: RefreshIndicator(
              onRefresh: news.refresh,
              child: ContentWidth(
                max: 820,
                child: ListView(
                  padding: const EdgeInsets.only(bottom: 32),
                  children: [
                    Padding(
                      padding: const EdgeInsets.fromLTRB(20, 16, 8, 4),
                      child: Row(
                        children: [
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text('Newsletter', style: t.headlineLarge),
                                const SizedBox(height: 4),
                                Text(
                                  tr(
                                    'El dólar y 3 acciones para estudiar cada semana',
                                    'The dollar and 3 stocks to study every week',
                                  ),
                                  style: t.bodySmall,
                                ),
                              ],
                            ),
                          ),
                          if (news.editorMode)
                            IconButton(
                              tooltip: 'Editor',
                              onPressed: _openEditor,
                              icon: Badge(
                                isLabelVisible: news.borradores.isNotEmpty,
                                label: Text('${news.borradores.length}'),
                                child: const Icon(Icons.edit_note_rounded),
                              ),
                            ),
                          IconButton(
                            tooltip: tr('Más opciones', 'More options'),
                            onPressed: _openMenu,
                            icon: const Icon(Icons.more_horiz_rounded),
                          ),
                        ],
                      ),
                    ),
                    if (news.error != null && !news.loading)
                      ErrorNote(
                        tr(
                          'No se pudo actualizar la newsletter',
                          'Couldn\'t update the newsletter',
                        ),
                        detail: news.error,
                        onRetry: news.refresh,
                      ),
                    Padding(
                      padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
                      child: Segmented(
                        labels: [
                          tr('Esta semana', 'This week'),
                          tr('Archivo', 'Archive'),
                        ],
                        index: tab,
                        onChanged: (i) => setState(() => tab = i),
                      ),
                    ),
                    if (tab == 0) ...[
                      if (actual == null)
                        _Empty(editor: news.editorMode, onEditor: _openEditor)
                      else
                        EdicionView(news: news, edicion: actual),
                      Padding(
                        padding: const EdgeInsets.fromLTRB(16, 20, 16, 0),
                        child: _SubscribeCta(
                          email: news.subscribedEmail,
                          onTap: _openSubscribe,
                        ),
                      ),
                      // El aviso legal va al final, después del contenido.
                      const Padding(
                        padding: EdgeInsets.fromLTRB(16, 20, 16, 0),
                        child: AdvertenciaCard(),
                      ),
                    ] else
                      _Archive(
                        news: news,
                        query: query,
                        onQuery: (q) => setState(() => query = q),
                      ),
                  ],
                ),
              ),
            ),
          ),
        );
      },
    );
  }
}

class _Empty extends StatelessWidget {
  final bool editor;
  final VoidCallback onEditor;
  const _Empty({required this.editor, required this.onEditor});

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    final p = context.pal;
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 0),
      child: PCard(
        padding: const EdgeInsets.all(24),
        child: Column(
          children: [
            Icon(Icons.newspaper_rounded, size: 40, color: p.faint),
            const SizedBox(height: 12),
            Text(
              tr(
                'Aún no hay ediciones publicadas',
                'No editions published yet',
              ),
              style: t.titleMedium,
            ),
            const SizedBox(height: 6),
            Text(
              tr(
                'Suscríbete y te avisamos por correo cuando salga la primera.',
                'Subscribe and we\'ll email you when the first one is out.',
              ),
              style: t.bodySmall,
              textAlign: TextAlign.center,
            ),
            if (editor) ...[
              const SizedBox(height: 14),
              FilledButton.tonal(
                onPressed: onEditor,
                child: Text(tr('Importar una edición', 'Import an edition')),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _SubscribeCta extends StatelessWidget {
  final String? email;
  final VoidCallback onTap;
  const _SubscribeCta({required this.email, required this.onTap});

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    final p = context.pal;
    return PCard(
      onTap: onTap,
      gradient: LinearGradient(
        colors: [
          p.accent.withValues(alpha: 0.16),
          p.info.withValues(alpha: 0.10),
        ],
      ),
      child: Row(
        children: [
          Icon(Icons.mark_email_unread_outlined, color: p.accent, size: 28),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  email == null
                      ? tr('Recíbela en tu correo', 'Get it by email')
                      : tr('Suscripción enviada', 'Subscription sent'),
                  style: t.titleMedium,
                ),
                const SizedBox(height: 2),
                Text(
                  email == null
                      ? tr(
                          'Gratis, cada semana. Te puedes dar de baja cuando quieras.',
                          'Free, every week. Unsubscribe anytime.',
                        )
                      : tr(
                          'Revisa $email para confirmarla.',
                          'Check $email to confirm it.',
                        ),
                  style: t.bodySmall,
                ),
              ],
            ),
          ),
          Icon(Icons.chevron_right_rounded, color: p.faint),
        ],
      ),
    );
  }
}

class _Archive extends StatelessWidget {
  final NewsletterState news;
  final String query;
  final ValueChanged<String> onQuery;
  const _Archive({
    required this.news,
    required this.query,
    required this.onQuery,
  });

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    final p = context.pal;
    final items = news.archivo(query);
    final hasAny = news.publicadas.length > 1;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 16, 16, 4),
          child: TextField(
            onChanged: onQuery,
            decoration: InputDecoration(
              prefixIcon: Icon(Icons.search_rounded),
              hintText: tr(
                'Buscar por empresa, ticker o fecha',
                'Search by company, ticker or date',
              ),
            ),
          ),
        ),
        if (items.isEmpty)
          Padding(
            padding: const EdgeInsets.all(24),
            child: Text(
              hasAny
                  ? tr(
                      'Ninguna edición coincide con "$query".',
                      'No edition matches "$query".',
                    )
                  : tr(
                      'Las ediciones anteriores aparecerán aquí.',
                      'Past editions will appear here.',
                    ),
              style: t.bodySmall,
              textAlign: TextAlign.center,
            ),
          ),
        for (final e in items)
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 10, 16, 0),
            child: PCard(
              onTap: () => Navigator.of(context).push(
                MaterialPageRoute(
                  builder: (_) => EdicionScreen(news: news, edicion: e),
                ),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    cap(fechaEdicion(e.fecha)).toUpperCase(),
                    style: t.labelSmall,
                  ),
                  const SizedBox(height: 6),
                  Text(e.titulo, style: t.titleMedium),
                  const SizedBox(height: 10),
                  Wrap(
                    spacing: 6,
                    runSpacing: 6,
                    children: [
                      for (final c in e.empresas)
                        Container(
                          padding: const EdgeInsets.fromLTRB(8, 4, 8, 4),
                          decoration: BoxDecoration(
                            color: etiquetaColor(
                              context,
                              c.etiqueta,
                            ).withValues(alpha: 0.12),
                            borderRadius: BorderRadius.circular(8),
                          ),
                          child: Text(
                            c.ticker,
                            style: t.labelMedium?.copyWith(
                              color: etiquetaColor(context, c.etiqueta),
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),
                    ],
                  ),
                ],
              ),
            ),
          ),
        if (items.isNotEmpty)
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 14, 20, 0),
            child: Text(
              '${items.length} ${items.length == 1 ? 'edición' : 'ediciones'}',
              style: t.bodySmall?.copyWith(color: p.faint),
            ),
          ),
      ],
    );
  }
}

/// Una edición en pantalla completa (archivo o vista previa del editor).
class EdicionScreen extends StatelessWidget {
  final NewsletterState news;
  final Edicion edicion;

  /// Barra inferior opcional (el botón "Publicar" de la vista previa).
  final Widget? bottom;
  final String? banner;
  const EdicionScreen({
    super.key,
    required this.news,
    required this.edicion,
    this.bottom,
    this.banner,
  });

  @override
  Widget build(BuildContext context) {
    final p = context.pal;
    final t = Theme.of(context).textTheme;
    return Scaffold(
      appBar: AppBar(title: Text(banner ?? tr('Edición', 'Edition'))),
      bottomNavigationBar: bottom,
      body: ContentWidth(
        max: 820,
        child: ListView(
          padding: const EdgeInsets.only(bottom: 32),
          children: [
            if (banner != null)
              Container(
                margin: const EdgeInsets.fromLTRB(16, 8, 16, 0),
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: p.info.withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Text(
                  'Así la verá la gente. Nada se publica hasta que '
                  'toques "Publicar".',
                  style: t.bodySmall?.copyWith(color: p.text),
                ),
              ),
            const Padding(
              padding: EdgeInsets.fromLTRB(16, 16, 16, 0),
              child: AdvertenciaCard(),
            ),
            EdicionView(news: news, edicion: edicion),
          ],
        ),
      ),
    );
  }
}

/// Contenido de una edición, en el orden de la estructura acordada.
class EdicionView extends StatelessWidget {
  final NewsletterState news;
  final Edicion edicion;
  const EdicionView({super.key, required this.news, required this.edicion});

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    final p = context.pal;
    final e = edicion;
    Widget pad(Widget w, [double top = 12]) =>
        Padding(padding: EdgeInsets.fromLTRB(16, top, 16, 0), child: w);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        // Título y subtítulo
        pad(
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                tr(
                  'EDICIÓN DEL ${fechaEdicion(e.fecha).toUpperCase()}',
                  'EDITION OF ${fechaEdicion(e.fecha).toUpperCase()}',
                ),
                style: t.labelSmall?.copyWith(color: p.accent),
              ),
              const SizedBox(height: 8),
              Text(e.titulo, style: t.headlineMedium),
              if (e.subtitulo.isNotEmpty) ...[
                const SizedBox(height: 6),
                Text(
                  e.subtitulo,
                  style: t.bodyMedium?.copyWith(color: p.muted),
                ),
              ],
            ],
          ),
          22,
        ),

        // La semana en 3 líneas
        if (e.semanaEn3Lineas.isNotEmpty) ...[
          SectionHeader(tr('La semana en 3 líneas', 'The week in 3 lines')),
          pad(
            PCard(
              child: Column(
                children: [
                  for (var i = 0; i < e.semanaEn3Lineas.length; i++)
                    Padding(
                      padding: EdgeInsets.only(
                        bottom: i < e.semanaEn3Lineas.length - 1 ? 10 : 0,
                      ),
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Container(
                            width: 22,
                            height: 22,
                            alignment: Alignment.center,
                            decoration: BoxDecoration(
                              color: p.accent.withValues(alpha: 0.15),
                              shape: BoxShape.circle,
                            ),
                            child: Text(
                              '${i + 1}',
                              style: t.labelMedium?.copyWith(
                                color: p.accent,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: BoldText(
                              e.semanaEn3Lineas[i],
                              style: t.bodyMedium,
                            ),
                          ),
                        ],
                      ),
                    ),
                ],
              ),
            ),
            0,
          ),
        ],

        // El dólar en el mundo
        if (e.dolar.resumen.isNotEmpty || e.dolar.indicadores.isNotEmpty) ...[
          const SectionHeader('💵 El dólar en el mundo'),
          pad(
            PCard(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  if (e.dolar.resumen.isNotEmpty)
                    BoldText(e.dolar.resumen, style: t.bodyMedium),
                  if (e.dolar.indicadores.isNotEmpty) ...[
                    const SizedBox(height: 10),
                    for (final i in e.dolar.indicadores)
                      Padding(
                        padding: const EdgeInsets.symmetric(vertical: 6),
                        child: Row(
                          children: [
                            Expanded(
                              child: Text(
                                i.nota == null
                                    ? i.nombre
                                    : '${i.nombre} (${i.nota})',
                                style: t.bodySmall,
                              ),
                            ),
                            Text(
                              i.valor == null
                                  ? '—'
                                  : fmtNum(
                                      i.valor!,
                                      dec: i.valor! >= 1000
                                          ? 0
                                          : (i.valor! < 10 ? 3 : 2),
                                    ),
                              style: t.titleSmall?.copyWith(
                                fontFeatures: tabular,
                              ),
                            ),
                            const SizedBox(width: 8),
                            ConstrainedBox(
                              constraints: const BoxConstraints(minWidth: 78),
                              child: Align(
                                alignment: Alignment.centerRight,
                                widthFactor: 1,
                                child: ChangePill(
                                  i.cambioPct,
                                  compact: true,
                                  neutral: true,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                  ],
                  if (e.dolar.queSignifica.isNotEmpty) ...[
                    const SizedBox(height: 10),
                    Container(
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color: p.surface2,
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            tr(
                              'Qué significa para ti',
                              'What it means for you',
                            ),
                            style: t.titleSmall,
                          ),
                          const SizedBox(height: 4),
                          BoldText(e.dolar.queSignifica, style: t.bodyMedium),
                        ],
                      ),
                    ),
                  ],
                ],
              ),
            ),
            0,
          ),
        ],

        // Las 3 empresas
        const SectionHeader('📈 Las 3 empresas de la semana'),
        for (final c in e.empresas)
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 10),
            child: EmpresaCard(
              c,
              onTap: () => Navigator.of(context).push(
                MaterialPageRoute(
                  builder: (_) => NewsletterCompanyScreen(
                    edicion: e,
                    empresa: c,
                    anterior: news.aparicionAnterior(c.ticker, e.fecha),
                  ),
                ),
              ),
            ),
          ),

        // Lección
        if (e.leccionTexto.isNotEmpty) ...[
          const SectionHeader('🧠 La lección de la semana'),
          pad(
            PCard(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  if (e.leccionTitulo.isNotEmpty) ...[
                    Text(e.leccionTitulo, style: t.titleMedium),
                    const SizedBox(height: 6),
                  ],
                  BoldText(e.leccionTexto, style: t.bodyMedium),
                ],
              ),
            ),
            0,
          ),
        ],

        // Cierre
        if (e.cierre.isNotEmpty)
          pad(BoldText(e.cierre, style: t.bodyMedium), 20),
        pad(
          Text(recordatorioLegal, style: t.bodySmall?.copyWith(color: p.faint)),
          12,
        ),
      ],
    );
  }
}
