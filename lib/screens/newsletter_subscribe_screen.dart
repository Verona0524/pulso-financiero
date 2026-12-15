import 'package:material_ui/material_ui.dart';

import '../newsletter/legal.dart';
import '../newsletter/newsletter_state.dart';
import '../newsletter/widgets.dart';
import '../ui/kit.dart';
import '../ui/theme.dart';

/// Formulario de suscripción con autorización de datos (Ley 1581 de 2012).
/// La doble confirmación y el enlace de baja los maneja el servicio de correo.
class NewsletterSubscribeScreen extends StatefulWidget {
  final NewsletterState news;
  const NewsletterSubscribeScreen({super.key, required this.news});

  @override
  State<NewsletterSubscribeScreen> createState() =>
      _NewsletterSubscribeScreenState();
}

class _NewsletterSubscribeScreenState extends State<NewsletterSubscribeScreen> {
  final _email = TextEditingController();
  bool _autoriza = false;
  bool _sending = false;
  SuscripcionResultado? _result;

  @override
  void dispose() {
    _email.dispose();
    super.dispose();
  }

  Future<void> _send() async {
    setState(() {
      _sending = true;
      _result = null;
    });
    final r = await widget.news.suscribir(_email.text, autoriza: _autoriza);
    if (!mounted) return;
    setState(() {
      _sending = false;
      _result = r;
    });
  }

  void _showPolicy() => showDialog<void>(
    context: context,
    builder: (ctx) {
      final t = Theme.of(ctx).textTheme;
      return AlertDialog(
        title: const Text('Tratamiento de datos'),
        content: SingleChildScrollView(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              for (final s in politicaDatos) ...[
                BoldText(s, style: t.bodyMedium),
                const SizedBox(height: 10),
              ],
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Cerrar'),
          ),
        ],
      );
    },
  );

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    final p = context.pal;
    final r = _result;
    final (msg, ok) = switch (r) {
      SuscripcionResultado.enviada => (
        'Listo. Te enviamos un correo a ${widget.news.subscribedEmail}: '
            'ábrelo y confirma para empezar a recibir la newsletter.',
        true,
      ),
      SuscripcionResultado.correoInvalido => (
        'Revisa el correo: no parece una dirección válida.',
        false,
      ),
      SuscripcionResultado.sinAutorizacion => (
        'Para suscribirte necesitamos tu autorización para tratar tu correo.',
        false,
      ),
      SuscripcionResultado.servicioNoConfigurado => (
        'Las suscripciones todavía no están abiertas. Muy pronto podrás '
            'dejar tu correo aquí.',
        false,
      ),
      SuscripcionResultado.error => (
        'No pudimos registrar tu correo. Revisa tu conexión e inténtalo otra vez.',
        false,
      ),
      null => ('', true),
    };
    return Scaffold(
      appBar: AppBar(title: const Text('Suscribirme')),
      body: ContentWidth(
        max: 640,
        child: ListView(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 32),
          children: [
            Text('Recibe la newsletter en tu correo', style: t.headlineSmall),
            const SizedBox(height: 6),
            Text(
              'Cada semana: el dólar en el mundo y 3 empresas analizadas para '
              'que las estudies. Gratis.',
              style: t.bodyMedium?.copyWith(color: p.muted),
            ),
            const SizedBox(height: 16),
            const AdvertenciaCard(),
            const SizedBox(height: 20),
            TextField(
              controller: _email,
              keyboardType: TextInputType.emailAddress,
              autocorrect: false,
              textInputAction: TextInputAction.done,
              decoration: const InputDecoration(
                prefixIcon: Icon(Icons.alternate_email_rounded),
                hintText: 'tu@correo.com',
              ),
            ),
            const SizedBox(height: 12),
            InkWell(
              borderRadius: BorderRadius.circular(12),
              onTap: () => setState(() => _autoriza = !_autoriza),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Checkbox(
                    value: _autoriza,
                    onChanged: (v) => setState(() => _autoriza = v ?? false),
                  ),
                  Expanded(
                    child: Padding(
                      padding: const EdgeInsets.only(top: 12),
                      child: Text(autorizacionDatosCorta, style: t.bodySmall),
                    ),
                  ),
                ],
              ),
            ),
            Align(
              alignment: Alignment.centerLeft,
              child: TextButton(
                onPressed: _showPolicy,
                child: const Text('Leer la política de tratamiento de datos'),
              ),
            ),
            const SizedBox(height: 8),
            FilledButton(
              onPressed: _sending ? null : _send,
              child: _sending
                  ? const SizedBox(
                      width: 18,
                      height: 18,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : const Text('Suscribirme'),
            ),
            if (r != null) ...[
              const SizedBox(height: 14),
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: (ok ? p.up : p.warn).withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Text(msg, style: t.bodyMedium),
              ),
            ],
            const SizedBox(height: 16),
            Text(
              'Te enviaremos un correo para confirmar tu suscripción. Cada '
              'newsletter trae un enlace para darte de baja.',
              style: t.bodySmall?.copyWith(color: p.faint),
            ),
          ],
        ),
      ),
    );
  }
}
