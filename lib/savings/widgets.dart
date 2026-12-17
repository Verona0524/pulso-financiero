import 'package:material_ui/material_ui.dart';

import '../ui/motion.dart';
import 'plan.dart';
import '../ui/theme.dart';
import '../i18n.dart';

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
  final bool enabled;
  const ChoiceTile({
    super.key,
    required this.title,
    this.subtitle,
    this.trailing,
    required this.selected,
    required this.onTap,
    this.icon,
    this.enabled = true,
  });

  @override
  Widget build(BuildContext context) {
    final p = context.pal;
    final t = Theme.of(context).textTheme;
    final r = BorderRadius.circular(16);
    final tile = AnimatedContainer(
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
          onTap: enabled ? onTap : null,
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
    return enabled
        ? Pressable(onTap: onTap, child: tile)
        : Opacity(opacity: 0.4, child: tile);
  }
}

/// Tarjeta de un modo de reparto con una mini gráfica de las primeras cuotas.
class ModeCard extends StatelessWidget {
  final SplitMode mode;
  final List<int> amounts;
  final Currency currency;
  final bool selected;
  final VoidCallback onTap;
  const ModeCard({
    super.key,
    required this.mode,
    required this.amounts,
    this.currency = Currency.cop,
    required this.selected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final p = context.pal;
    final t = Theme.of(context).textTheme;
    final shown = amounts.take(6).toList();
    final hi = shown.fold(1, (a, b) => b > a ? b : a);
    final r = BorderRadius.circular(20);
    final balanced = mode == SplitMode.balanced;
    final lo = amounts.isEmpty ? 0 : amounts.reduce((a, b) => a < b ? a : b);
    final top = amounts.isEmpty ? 0 : amounts.reduce((a, b) => a > b ? a : b);
    return Pressable(
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 240),
        curve: kEase,
        decoration: BoxDecoration(
          borderRadius: r,
          gradient: selected
              ? LinearGradient(
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                  colors: [
                    (balanced ? p.info : p.accent).withValues(alpha: 0.2),
                    p.surface,
                  ],
                )
              : null,
          color: selected ? null : p.surface,
          border: Border.all(
            color: selected ? (balanced ? p.info : p.accent) : p.border,
            width: selected ? 1.5 : 1,
          ),
        ),
        child: Material(
          color: Colors.transparent,
          child: InkWell(
            borderRadius: r,
            onTap: onTap,
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Icon(
                        balanced
                            ? Icons.equalizer_rounded
                            : Icons.drag_handle_rounded,
                        color: balanced ? p.info : p.accent,
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(mode.label, style: t.titleMedium),
                            Text(mode.hint, style: t.bodySmall),
                          ],
                        ),
                      ),
                      AnimatedScale(
                        scale: selected ? 1 : 0,
                        duration: const Duration(milliseconds: 220),
                        curve: Curves.easeOutBack,
                        child: Icon(
                          Icons.check_circle_rounded,
                          color: balanced ? p.info : p.accent,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 14),
                  SizedBox(
                    height: 92,
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.end,
                      children: [
                        for (var i = 0; i < shown.length; i++)
                          Expanded(
                            child: Padding(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 3,
                              ),
                              child: _Bar(
                                value: shown[i] / hi,
                                index: i,
                                color: !balanced
                                    ? p.accent
                                    : [p.accent, p.info, p.muted][i % 3],
                                label: moneyCompact(shown[i], currency),
                              ),
                            ),
                          ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 10),
                  Text(
                    lo == top
                        ? tr(
                            'Todas de ${money(top, currency)}',
                            'All ${money(top, currency)}',
                          )
                        : balanced
                        ? tr(
                            'Entre ${money(lo, currency)} y ${money(top, currency)} · suma exacta',
                            'Between ${money(lo, currency)} and ${money(top, currency)} · exact total',
                          )
                        : tr(
                            'De ${money(lo, currency)} a ${money(top, currency)} · suma exacta',
                            'From ${money(lo, currency)} to ${money(top, currency)} · exact total',
                          ),
                    style: t.labelMedium,
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _Bar extends StatelessWidget {
  final double value;
  final int index;
  final Color color;
  final String label;
  const _Bar({
    required this.value,
    required this.index,
    required this.color,
    required this.label,
  });

  @override
  Widget build(BuildContext context) {
    return Column(
      mainAxisAlignment: MainAxisAlignment.end,
      children: [
        Expanded(
          child: Align(
            alignment: Alignment.bottomCenter,
            child: TweenAnimationBuilder<double>(
              tween: Tween(begin: 0, end: value),
              duration: Duration(milliseconds: 700 + 60 * index),
              curve: kEase,
              builder: (_, v, _) => FractionallySizedBox(
                heightFactor: v.clamp(0.05, 1),
                child: Container(
                  decoration: BoxDecoration(
                    color: color,
                    borderRadius: BorderRadius.circular(6),
                  ),
                ),
              ),
            ),
          ),
        ),
        const SizedBox(height: 4),
        FittedBox(
          fit: BoxFit.scaleDown,
          child: Text(
            label,
            style: TextStyle(
              fontFamily: 'Inter',
              fontSize: 10.5,
              fontWeight: FontWeight.w600,
              color: context.pal.muted,
            ),
          ),
        ),
      ],
    );
  }
}
