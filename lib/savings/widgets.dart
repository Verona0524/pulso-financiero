import 'package:material_ui/material_ui.dart';

import '../ui/motion.dart';
import '../ui/theme.dart';

/// Espacio libre al final de las listas para que la barra de navegación
/// flotante no tape el último elemento.
const double kSavingsBottomSpace = 110;

/// Hace entrar a sus hijos uno tras otro con el [Reveal] de la app.
class Staggered extends StatelessWidget {
  final List<Widget> children;
  final Duration step;
  const Staggered({
    super.key,
    required this.children,
    this.step = const Duration(milliseconds: 55),
  });

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      for (var i = 0; i < children.length; i++)
        Reveal(index: i, step: step, child: children[i]),
    ],
  );
}

/// Opción seleccionable en forma de tarjeta (para las preguntas del asistente).
class ChoiceTile extends StatelessWidget {
  final String title;
  final String? subtitle;
  final String? trailing;
  final bool selected;
  final VoidCallback onTap;
  final IconData? icon;
  const ChoiceTile({
    super.key,
    required this.title,
    this.subtitle,
    this.trailing,
    required this.selected,
    required this.onTap,
    this.icon,
  });

  @override
  Widget build(BuildContext context) {
    final p = context.pal;
    final t = Theme.of(context).textTheme;
    final r = BorderRadius.circular(16);
    return AnimatedContainer(
      duration: const Duration(milliseconds: 220),
      curve: Curves.easeOut,
      decoration: BoxDecoration(
        borderRadius: r,
        color: selected ? p.accent.withValues(alpha: 0.14) : p.surface,
        border: Border.all(
          color: selected ? p.accent : p.border,
          width: selected ? 1.5 : 1,
        ),
      ),
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          borderRadius: r,
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
            child: Row(
              children: [
                if (icon != null) ...[
                  Icon(icon, size: 20, color: selected ? p.accent : p.muted),
                  const SizedBox(width: 12),
                ],
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(title, style: t.titleSmall),
                      if (subtitle != null) ...[
                        const SizedBox(height: 2),
                        Text(subtitle!, style: t.bodySmall),
                      ],
                    ],
                  ),
                ),
                if (trailing != null)
                  Text(
                    trailing!,
                    style: t.titleSmall?.copyWith(
                      color: selected ? p.accent : p.text,
                    ),
                  ),
                const SizedBox(width: 8),
                AnimatedScale(
                  scale: selected ? 1 : 0,
                  duration: const Duration(milliseconds: 200),
                  curve: Curves.easeOutBack,
                  child: Icon(
                    Icons.check_circle_rounded,
                    size: 20,
                    color: p.accent,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
