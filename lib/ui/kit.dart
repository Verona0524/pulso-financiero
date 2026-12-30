import 'dart:math' as math;

import 'package:fl_chart/fl_chart.dart';
import 'package:material_ui/material_ui.dart';

import 'format.dart';
import 'motion.dart';
import 'theme.dart';
import '../i18n.dart';

/// Tarjeta base: superficie con borde fino y esquinas suaves.
class PCard extends StatelessWidget {
  final Widget child;
  final EdgeInsetsGeometry padding;
  final VoidCallback? onTap;
  final Color? color;
  final Gradient? gradient;
  const PCard({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.all(16),
    this.onTap,
    this.color,
    this.gradient,
  });

  @override
  Widget build(BuildContext context) {
    final p = context.pal;
    final r = BorderRadius.circular(28);
    final card = Material(
      color: Colors.transparent,
      child: Ink(
        decoration: BoxDecoration(
          color: gradient == null ? (color ?? p.surface) : null,
          gradient: gradient,
          borderRadius: r,
          border: Border.all(color: p.border),
        ),
        child: InkWell(
          borderRadius: r,
          onTap: onTap,
          child: Padding(padding: padding, child: child),
        ),
      ),
    );
    // Al tocar, la tarjeta se hunde un poco.
    return onTap == null ? card : Pressable(onTap: onTap, child: card);
  }
}

/// Título de sección con acción opcional a la derecha.
class SectionHeader extends StatelessWidget {
  final String title;
  final String? action;
  final VoidCallback? onAction;
  const SectionHeader(this.title, {super.key, this.action, this.onAction});

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 24, 12, 10),
      child: Row(
        children: [
          Expanded(child: Text(title, style: t.titleLarge)),
          if (action != null)
            TextButton(
              onPressed: onAction,
              style: TextButton.styleFrom(
                foregroundColor: context.pal.accent,
                textStyle: t.labelLarge,
              ),
              child: Text(action!),
            ),
        ],
      ),
    );
  }
}

/// Etiqueta de variación: ▲ 0,25% en verde o ▼ en rojo.
class ChangePill extends StatelessWidget {
  final double? value;
  final String suffix;
  final bool compact;

  /// Para indicadores macro (inflación, tasas): subir no es "bueno" ni
  /// "malo", así que se muestra la dirección con un color neutro.
  final bool neutral;
  const ChangePill(
    this.value, {
    super.key,
    this.suffix = '%',
    this.compact = false,
    this.neutral = false,
  });

  @override
  Widget build(BuildContext context) {
    final p = context.pal;
    final v = value;
    if (v == null) return const SizedBox.shrink();
    final c = neutral ? (v == 0 ? p.muted : p.info) : p.change(v);
    final icon = v > 0
        ? Icons.arrow_drop_up_rounded
        : v < 0
        ? Icons.arrow_drop_down_rounded
        : Icons.remove_rounded;
    final txt = '${fmtNum(v.abs())}$suffix';
    return Container(
      padding: EdgeInsets.fromLTRB(2, compact ? 1 : 3, 8, compact ? 1 : 3),
      decoration: BoxDecoration(
        color: c.withValues(alpha: 0.14),
        borderRadius: BorderRadius.circular(99),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: compact ? 16 : 20, color: c),
          Text(
            txt,
            style: TextStyle(
              fontFamily: 'Inter',
              fontSize: compact ? 11 : 12,
              fontWeight: FontWeight.w600,
              color: c,
              fontFeatures: tabular,
            ),
          ),
        ],
      ),
    );
  }
}

/// Cambio del dólar en pesos, con signo y color: "−$47,53 pesos".
class PesosChange extends StatelessWidget {
  final double? value;
  const PesosChange(this.value, {super.key});

  @override
  Widget build(BuildContext context) {
    final v = value;
    if (v == null) return const SizedBox.shrink();
    final sign = v > 0
        ? '+'
        : v < 0
        ? '−'
        : '';
    return Text(
      '$sign\$${fmtNum(v.abs())} pesos',
      style: TextStyle(
        fontFamily: 'Inter',
        fontSize: 14,
        fontWeight: FontWeight.w600,
        color: context.pal.change(v),
        fontFeatures: tabular,
      ),
    );
  }
}

/// Insignia del país: código de 2 letras sobre un color propio.
class CountryBadge extends StatelessWidget {
  final String code;
  final double size;
  const CountryBadge(this.code, {super.key, this.size = 40});

  static const _colors = {
    'CO': Color(0xFFF2C230),
    'US': Color(0xFF6AA8FF),
    'XM': Color(0xFF8C7CFF),
    'MX': Color(0xFF3DDC97),
    'BR': Color(0xFF2BC48A),
    'CL': Color(0xFFFF6B6B),
    'PE': Color(0xFFFF8A65),
  };

  @override
  Widget build(BuildContext context) {
    final c = _colors[code] ?? context.pal.info;
    final label = code == 'XM' ? 'EU' : code;
    return Container(
      width: size,
      height: size,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: c.withValues(alpha: 0.16),
        borderRadius: BorderRadius.circular(size * 0.32),
        border: Border.all(color: c.withValues(alpha: 0.35)),
      ),
      child: Text(
        label,
        style: TextStyle(
          fontFamily: 'Inter',
          fontSize: size * 0.34,
          fontWeight: FontWeight.w700,
          letterSpacing: 0.3,
          color: c,
        ),
      ),
    );
  }
}

/// Insignia de un activo (acción, cripto, moneda) con sus iniciales.
class SymbolBadge extends StatelessWidget {
  final String text;
  final Color? color;
  final double size;
  const SymbolBadge(this.text, {super.key, this.color, this.size = 40});

  @override
  Widget build(BuildContext context) {
    final p = context.pal;
    final c = color ?? p.muted;
    final label = text.length > 4 ? text.substring(0, 4) : text;
    return Container(
      width: size,
      height: size,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: color == null ? p.surface2 : c.withValues(alpha: 0.16),
        borderRadius: BorderRadius.circular(size * 0.32),
      ),
      child: Text(
        label,
        style: TextStyle(
          fontFamily: 'Inter',
          fontSize: label.length > 3 ? size * 0.24 : size * 0.3,
          fontWeight: FontWeight.w700,
          color: color == null ? p.text : c,
        ),
      ),
    );
  }
}

/// Gráfico mínimo de tendencia, con relleno degradado.
class Sparkline extends StatelessWidget {
  final List<double> values;
  final Color? color;
  final double strokeWidth;
  final bool fill;
  const Sparkline(
    this.values, {
    super.key,
    this.color,
    this.strokeWidth = 2,
    this.fill = true,
  });

  @override
  Widget build(BuildContext context) {
    if (values.length < 2) return const SizedBox.shrink();
    final p = context.pal;
    final c = color ?? p.change(values.last - values.first);
    final lo = values.reduce(math.min), hi = values.reduce(math.max);
    final pad = (hi - lo) == 0 ? 1.0 : (hi - lo) * 0.15;
    return LineChart(
      LineChartData(
        minY: lo - pad,
        maxY: hi + pad,
        gridData: const FlGridData(show: false),
        titlesData: const FlTitlesData(show: false),
        borderData: FlBorderData(show: false),
        lineTouchData: const LineTouchData(enabled: false),
        lineBarsData: [
          LineChartBarData(
            spots: [
              for (var i = 0; i < values.length; i++)
                FlSpot(i.toDouble(), values[i]),
            ],
            isCurved: true,
            curveSmoothness: 0.25,
            preventCurveOverShooting: true,
            color: c,
            barWidth: strokeWidth,
            isStrokeCapRound: true,
            dotData: const FlDotData(show: false),
            belowBarData: BarAreaData(
              show: fill,
              gradient: LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: [c.withValues(alpha: 0.28), c.withValues(alpha: 0)],
              ),
            ),
          ),
        ],
      ),
      duration: const Duration(milliseconds: 250),
    );
  }
}

/// Punto verde que "late" para indicar datos en vivo.
class LiveDot extends StatefulWidget {
  final bool active;
  const LiveDot({super.key, this.active = true});
  @override
  State<LiveDot> createState() => _LiveDotState();
}

class _LiveDotState extends State<LiveDot> with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1400),
  );

  @override
  void initState() {
    super.initState();
    if (widget.active) _c.repeat();
  }

  @override
  void didUpdateWidget(LiveDot old) {
    super.didUpdateWidget(old);
    if (widget.active && !_c.isAnimating) _c.repeat();
    if (!widget.active) _c.stop();
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final p = context.pal;
    final color = widget.active ? p.up : p.faint;
    return SizedBox(
      width: 14,
      height: 14,
      child: AnimatedBuilder(
        animation: _c,
        builder: (_, _) => Stack(
          alignment: Alignment.center,
          children: [
            if (widget.active)
              Container(
                width: 6 + 8 * _c.value,
                height: 6 + 8 * _c.value,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: color.withValues(alpha: 0.35 * (1 - _c.value)),
                ),
              ),
            Container(
              width: 6,
              height: 6,
              decoration: BoxDecoration(shape: BoxShape.circle, color: color),
            ),
          ],
        ),
      ),
    );
  }
}

/// Control segmentado en forma de pastilla.
class Segmented extends StatelessWidget {
  final List<String> labels;
  final int index;
  final ValueChanged<int> onChanged;
  const Segmented({
    super.key,
    required this.labels,
    required this.index,
    required this.onChanged,
  });

  @override
  Widget build(BuildContext context) {
    final p = context.pal;
    final reduce = reduceMotion(context);
    // El fondo de la opción elegida se desliza de una a otra.
    return Container(
      padding: const EdgeInsets.all(4),
      decoration: BoxDecoration(
        color: p.surface2,
        borderRadius: BorderRadius.circular(99),
      ),
      child: LayoutBuilder(
        builder: (context, box) {
          final w = box.maxWidth / labels.length;
          return Stack(
            children: [
              AnimatedPositioned(
                duration: reduce
                    ? Duration.zero
                    : const Duration(milliseconds: 320),
                curve: kEase,
                left: w * index,
                width: w,
                top: 0,
                bottom: 0,
                child: Container(
                  decoration: BoxDecoration(
                    color: p.accent,
                    borderRadius: BorderRadius.circular(99),
                    boxShadow: [
                      BoxShadow(
                        color: p.accent.withValues(alpha: 0.28),
                        blurRadius: 10,
                        offset: const Offset(0, 3),
                      ),
                    ],
                  ),
                ),
              ),
              Row(
                children: [
                  for (var i = 0; i < labels.length; i++)
                    Expanded(
                      child: GestureDetector(
                        onTap: () => onChanged(i),
                        behavior: HitTestBehavior.opaque,
                        child: Padding(
                          padding: const EdgeInsets.symmetric(vertical: 9),
                          child: AnimatedDefaultTextStyle(
                            duration: const Duration(milliseconds: 200),
                            textAlign: TextAlign.center,
                            style: TextStyle(
                              fontFamily: 'Inter',
                              fontSize: 13,
                              fontWeight: FontWeight.w500,
                              color: i == index ? Colors.white : p.muted,
                            ),
                            child: Text(
                              labels[i],
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                        ),
                      ),
                    ),
                ],
              ),
            ],
          );
        },
      ),
    );
  }
}

/// Dato con etiqueta pequeña arriba y valor grande.
class Stat extends StatelessWidget {
  final String label;
  final String value;
  final Widget? trailing;
  final String? caption;
  final TextStyle? valueStyle;
  const Stat({
    super.key,
    required this.label,
    required this.value,
    this.trailing,
    this.caption,
    this.valueStyle,
  });

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(
          label.toUpperCase(),
          style: t.labelSmall,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
        ),
        const SizedBox(height: 6),
        Text(
          value,
          style: (valueStyle ?? t.headlineLarge)?.copyWith(
            fontFeatures: tabular,
          ),
        ),
        if (trailing != null || caption != null) const SizedBox(height: 6),
        if (trailing != null || caption != null)
          Wrap(
            spacing: 6,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              ?trailing,
              if (caption != null) Text(caption!, style: t.bodySmall),
            ],
          ),
      ],
    );
  }
}

/// Mensaje de error compacto con botón para reintentar.
class ErrorNote extends StatelessWidget {
  final String title;
  final String? detail;
  final VoidCallback? onRetry;

  /// La nube tachada solo sale cuando no hay internet.
  final bool offline;
  const ErrorNote(
    this.title, {
    super.key,
    this.detail,
    this.onRetry,
    this.offline = false,
  });

  @override
  Widget build(BuildContext context) {
    final p = context.pal;
    final t = Theme.of(context).textTheme;
    return Container(
      margin: const EdgeInsets.fromLTRB(16, 8, 16, 0),
      padding: const EdgeInsets.fromLTRB(14, 10, 6, 10),
      decoration: BoxDecoration(
        color: p.down.withValues(alpha: 0.10),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: p.down.withValues(alpha: 0.3)),
      ),
      child: Row(
        children: [
          Icon(
            offline ? Icons.cloud_off_rounded : Icons.info_outline_rounded,
            color: p.down,
            size: 20,
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(title, style: t.titleSmall),
                if (detail != null)
                  Text(
                    detail!,
                    style: t.bodySmall,
                    maxLines: 3,
                    overflow: TextOverflow.ellipsis,
                  ),
              ],
            ),
          ),
          if (onRetry != null)
            TextButton(
              onPressed: onRetry,
              child: Text(tr('Reintentar', 'Retry')),
            ),
        ],
      ),
    );
  }
}

/// Bloque de carga con brillo, para cuando aún no hay datos.
class Skeleton extends StatelessWidget {
  final double height;
  final double? width;
  const Skeleton({super.key, this.height = 16, this.width});
  @override
  Widget build(BuildContext context) => Container(
    height: height,
    width: width,
    decoration: BoxDecoration(
      color: context.pal.surface2,
      borderRadius: BorderRadius.circular(8),
    ),
  );
}

/// Limita el ancho del contenido en pantallas grandes (Mac, iPad).
class ContentWidth extends StatelessWidget {
  final Widget child;
  final double max;
  const ContentWidth({super.key, required this.child, this.max = 980});
  @override
  Widget build(BuildContext context) => Align(
    alignment: Alignment.topCenter,
    child: ConstrainedBox(
      constraints: BoxConstraints(maxWidth: max),
      child: child,
    ),
  );
}
