import 'package:flutter/services.dart'
    show Clipboard, ClipboardData, rootBundle;
import 'package:material_ui/material_ui.dart';

import '../newsletter/models.dart';
import '../newsletter/newsletter_state.dart';
import '../ui/kit.dart';
import '../ui/theme.dart';
import 'newsletter_screen.dart';

/// Modo editor: Jhon importa la edición que aprobaron los agentes, la ve en
/// vista previa y da "Publicar". Nada se publica solo.
class NewsletterEditorScreen extends StatefulWidget {
  final NewsletterState news;
  const NewsletterEditorScreen({super.key, required this.news});

  @override
  State<NewsletterEditorScreen> createState() => _NewsletterEditorScreenState();
}

class _NewsletterEditorScreenState extends State<NewsletterEditorScreen> {
  final _json = TextEditingController();
  late final _feed = TextEditingController(text: widget.news.feedUrl);
  late final _sub = TextEditingController(text: widget.news.subscribeUrl);
  String? _importError;

  NewsletterState get news => widget.news;

  @override
  void dispose() {
    _json.dispose();
    _feed.dispose();
    _sub.dispose();
    super.dispose();
  }

  void _snack(String s) =>
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(s)));

  Future<void> _import([String? text]) async {
    setState(() => _importError = null);
    try {
      final e = await news.importar(text ?? _json.text);
      _json.clear();
      if (!mounted) return;
      _snack('Edición del ${fechaEdicion(e.fecha)} importada como borrador.');
      _preview(e);
    } on FormatException catch (e) {
      setState(() => _importError = e.message);
    }
  }

  Future<void> _paste() async {
    final d = await Clipboard.getData(Clipboard.kTextPlain);
    if (d?.text != null) _json.text = d!.text!;
  }

  Future<void> _loadExample() async =>
      _import(await rootBundle.loadString('assets/newsletter/ejemplo.json'));

  void _preview(Edicion e) {
    Navigator.of(context).push(
      MaterialPageRoute(
        builder: (ctx) => EdicionScreen(
          news: news,
          edicion: e,
          banner: 'Vista previa',
          bottom: _PublishBar(
            edicion: e,
            onPublish: () async {
              await news.publicar(e);
              if (!ctx.mounted) return;
              Navigator.of(ctx).pop();
              _snack('Publicada: ya aparece en la sección Newsletter.');
            },
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: news,
      builder: (context, _) {
        final t = Theme.of(context).textTheme;
        final p = context.pal;
        return Scaffold(
          appBar: AppBar(title: const Text('Editor de la newsletter')),
          body: ContentWidth(
            max: 820,
            child: ListView(
              padding: const EdgeInsets.only(bottom: 40),
              children: [
                const SectionHeader('1. Importar la edición aprobada'),
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                  child: PCard(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Text(
                          'Pega el contenido de salidas/newsletter-AAAA-MM-DD.json '
                          '(lo genera "npm run newsletter" cuando el revisor la '
                          'aprueba). Las ediciones RECHAZADAS no se pueden publicar.',
                          style: t.bodySmall,
                        ),
                        const SizedBox(height: 12),
                        TextField(
                          controller: _json,
                          minLines: 4,
                          maxLines: 8,
                          style: const TextStyle(
                            fontFamily: 'monospace',
                            fontSize: 12,
                          ),
                          decoration: InputDecoration(
                            hintText: '{ "fecha": "2026-12-11", ... }',
                            errorText: _importError,
                            errorMaxLines: 4,
                          ),
                        ),
                        const SizedBox(height: 12),
                        Wrap(
                          spacing: 8,
                          runSpacing: 8,
                          children: [
                            FilledButton.icon(
                              onPressed: () => _import(),
                              icon: const Icon(Icons.download_rounded),
                              label: const Text('Importar'),
                            ),
                            OutlinedButton.icon(
                              onPressed: _paste,
                              icon: const Icon(Icons.content_paste_rounded),
                              label: const Text('Pegar'),
                            ),
                            TextButton(
                              onPressed: _loadExample,
                              child: const Text('Probar con el ejemplo'),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                ),

                const SectionHeader('2. Revisar y publicar'),
                if (news.borradores.isEmpty)
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 20),
                    child: Text(
                      'No hay borradores pendientes.',
                      style: t.bodySmall,
                    ),
                  ),
                for (final e in news.borradores)
                  Padding(
                    padding: const EdgeInsets.fromLTRB(16, 0, 16, 10),
                    child: _DraftCard(
                      edicion: e,
                      onPreview: () => _preview(e),
                      onDelete: () => news.eliminar(e),
                    ),
                  ),

                const SectionHeader('Publicadas desde este dispositivo'),
                if (news.publicadasLocales.isEmpty)
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 20),
                    child: Text('Ninguna todavía.', style: t.bodySmall),
                  ),
                for (final e in news.publicadasLocales)
                  Padding(
                    padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
                    child: PCard(
                      padding: const EdgeInsets.fromLTRB(16, 8, 8, 8),
                      child: Row(
                        children: [
                          Icon(Icons.public_rounded, color: p.up, size: 20),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(e.titulo, style: t.titleSmall),
                                Text(fechaEdicion(e.fecha), style: t.bodySmall),
                              ],
                            ),
                          ),
                          TextButton(
                            onPressed: () => news.despublicar(e),
                            child: const Text('Despublicar'),
                          ),
                        ],
                      ),
                    ),
                  ),

                const SectionHeader('3. Llevarla a todos los usuarios'),
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                  child: PCard(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Text(
                          'La app de cada persona lee las ediciones de un '
                          'archivo público (feed). Copia el feed y súbelo a esa '
                          'dirección; las ediciones aparecen al actualizar.',
                          style: t.bodySmall,
                        ),
                        const SizedBox(height: 10),
                        OutlinedButton.icon(
                          onPressed: () async {
                            await Clipboard.setData(
                              ClipboardData(text: news.exportarFeed()),
                            );
                            _snack(
                              'Feed copiado (${news.publicadas.length} ediciones).',
                            );
                          },
                          icon: const Icon(Icons.copy_rounded),
                          label: const Text('Copiar feed.json'),
                        ),
                        const SizedBox(height: 16),
                        Text('Dirección del feed público', style: t.titleSmall),
                        const SizedBox(height: 6),
                        TextField(
                          controller: _feed,
                          keyboardType: TextInputType.url,
                          decoration: const InputDecoration(
                            hintText: 'https://…/newsletter/feed.json',
                          ),
                        ),
                        const SizedBox(height: 12),
                        Text(
                          'Servicio de suscripción (doble confirmación)',
                          style: t.titleSmall,
                        ),
                        const SizedBox(height: 6),
                        TextField(
                          controller: _sub,
                          keyboardType: TextInputType.url,
                          decoration: const InputDecoration(
                            hintText:
                                'https://… (formulario de Brevo, Resend…)',
                          ),
                        ),
                        const SizedBox(height: 12),
                        FilledButton.tonal(
                          onPressed: () async {
                            await news.setUrls(
                              feed: _feed.text,
                              subscribe: _sub.text,
                            );
                            _snack('Direcciones guardadas.');
                          },
                          child: const Text('Guardar direcciones'),
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}

class _DraftCard extends StatelessWidget {
  final Edicion edicion;
  final VoidCallback onPreview;
  final VoidCallback onDelete;
  const _DraftCard({
    required this.edicion,
    required this.onPreview,
    required this.onDelete,
  });

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    final p = context.pal;
    final e = edicion;
    final problemas = e.revisar();
    return PCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(child: Text(e.titulo, style: t.titleMedium)),
              _EstadoChip(e.aprobada, e.estado),
            ],
          ),
          const SizedBox(height: 4),
          Text(
            '${fechaEdicion(e.fecha)} · ${e.empresas.map((c) => c.ticker).join(', ')}',
            style: t.bodySmall,
          ),
          if (problemas.isNotEmpty) ...[
            const SizedBox(height: 10),
            for (final pr in problemas)
              Padding(
                padding: const EdgeInsets.only(bottom: 4),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Icon(Icons.warning_amber_rounded, size: 16, color: p.warn),
                    const SizedBox(width: 6),
                    Expanded(child: Text(pr, style: t.bodySmall)),
                  ],
                ),
              ),
          ],
          const SizedBox(height: 10),
          Row(
            children: [
              FilledButton.tonal(
                onPressed: onPreview,
                child: const Text('Vista previa'),
              ),
              const Spacer(),
              TextButton(
                onPressed: onDelete,
                style: TextButton.styleFrom(foregroundColor: p.down),
                child: const Text('Descartar'),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _EstadoChip extends StatelessWidget {
  final bool ok;
  final String estado;
  const _EstadoChip(this.ok, this.estado);
  @override
  Widget build(BuildContext context) {
    final p = context.pal;
    final c = ok ? p.up : p.down;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: c.withValues(alpha: 0.14),
        borderRadius: BorderRadius.circular(99),
      ),
      child: Text(
        ok ? 'APROBADA' : estado,
        style: TextStyle(
          fontFamily: 'Inter',
          fontSize: 10,
          fontWeight: FontWeight.w700,
          color: c,
        ),
      ),
    );
  }
}

class _PublishBar extends StatelessWidget {
  final Edicion edicion;
  final Future<void> Function() onPublish;
  const _PublishBar({required this.edicion, required this.onPublish});

  @override
  Widget build(BuildContext context) {
    final p = context.pal;
    final t = Theme.of(context).textTheme;
    final ok = edicion.aprobada;
    return Container(
      decoration: BoxDecoration(
        color: p.surface,
        border: Border(top: BorderSide(color: p.border)),
      ),
      child: SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 10, 16, 10),
          child: Row(
            children: [
              Expanded(
                child: Text(
                  ok
                      ? 'Aprobada por el revisor. ¿La publicas?'
                      : 'Rechazada por el revisor: no se puede publicar.',
                  style: t.bodySmall?.copyWith(color: ok ? p.text : p.down),
                ),
              ),
              const SizedBox(width: 12),
              FilledButton.icon(
                onPressed: ok ? onPublish : null,
                icon: const Icon(Icons.send_rounded, size: 18),
                label: const Text('Publicar'),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
