import 'package:material_ui/material_ui.dart';

import '../i18n.dart';
import '../ui/format.dart';
import '../ui/kit.dart';
import '../ui/theme.dart';
import 'narrador.dart';

String _mmss(Duration d) =>
    '${d.inMinutes}:${(d.inSeconds % 60).toString().padLeft(2, '0')}';

/// Botón "Escuchar" con avance, saltos y velocidad.
class EscucharCard extends StatelessWidget {
  final String url;
  final Narrador? narrador;
  const EscucharCard({super.key, required this.url, this.narrador});

  @override
  Widget build(BuildContext context) {
    final n = narrador ?? Narrador.instance;
    final t = Theme.of(context).textTheme;
    final p = context.pal;
    return ListenableBuilder(
      listenable: n,
      builder: (context, _) {
        final mio = n.es(url);
        final abierto = mio && !n.cargando && !n.error;
        final sonando = abierto && n.sonando;
        final total = n.duracion.inMilliseconds.toDouble();
        final accion = sonando
            ? tr('Pausar', 'Pause')
            : tr('Escuchar', 'Listen');
        return PCard(
          padding: const EdgeInsets.fromLTRB(14, 14, 14, 14),
          child: Column(
            children: [
              Row(
                children: [
                  if (mio && n.cargando)
                    const SizedBox(
                      width: 52,
                      height: 52,
                      child: Padding(
                        padding: EdgeInsets.all(12),
                        child: CircularProgressIndicator(strokeWidth: 3),
                      ),
                    )
                  else
                    IconButton.filled(
                      tooltip: accion,
                      onPressed: () => n.alternar(url),
                      iconSize: 28,
                      style: IconButton.styleFrom(
                        fixedSize: const Size(52, 52),
                        backgroundColor: p.accent,
                        foregroundColor: Colors.white,
                      ),
                      icon: Icon(
                        sonando
                            ? Icons.pause_rounded
                            : Icons.play_arrow_rounded,
                      ),
                    ),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          tr('Escuchar la newsletter', 'Listen to it'),
                          style: t.titleMedium,
                        ),
                        const SizedBox(height: 2),
                        Text(
                          mio && n.error
                              ? tr(
                                  'No se pudo cargar el audio. Toca para reintentar.',
                                  'Couldn\'t load the audio. Tap to retry.',
                                )
                              : mio && n.cargando
                              ? tr('Preparando el audio…', 'Loading…')
                              : abierto
                              ? '${_mmss(n.posicion)} / ${_mmss(n.duracion)}'
                              : tr(
                                  'Te la leo completa',
                                  'Read aloud in Spanish',
                                ),
                          style: t.bodySmall?.copyWith(
                            fontFeatures: abierto ? tabular : null,
                            color: mio && n.error ? p.down : null,
                          ),
                        ),
                      ],
                    ),
                  ),
                  if (abierto)
                    TextButton(
                      onPressed: n.cambiarVelocidad,
                      child: Text(
                        '${fmtNum(n.velocidad, dec: n.velocidad == 1.5 || n.velocidad == 1 ? 1 : 2)}x',
                      ),
                    ),
                ],
              ),
              if (abierto && total > 0)
                Row(
                  children: [
                    IconButton(
                      tooltip: tr('Atrás 15 segundos', 'Back 15 seconds'),
                      onPressed: () => n.saltar(-Narrador.salto),
                      icon: const Icon(Icons.fast_rewind_rounded),
                    ),
                    Expanded(
                      child: Slider(
                        value: n.posicion.inMilliseconds
                            .toDouble()
                            .clamp(0, total)
                            .toDouble(),
                        max: total,
                        activeColor: p.accent,
                        onChanged: (v) =>
                            n.irA(Duration(milliseconds: v.round())),
                      ),
                    ),
                    IconButton(
                      tooltip: tr('Adelante 15 segundos', 'Ahead 15 seconds'),
                      onPressed: () => n.saltar(Narrador.salto),
                      icon: const Icon(Icons.fast_forward_rounded),
                    ),
                  ],
                ),
            ],
          ),
        );
      },
    );
  }
}
