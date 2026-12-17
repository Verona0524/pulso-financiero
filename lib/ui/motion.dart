import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';

import 'theme.dart';

/// Curva de la app: arranca rápido y frena suave.
const kEase = Curves.easeOutCubic;

/// True en Mac, Windows y Linux: diseño de escritorio aunque la ventana
/// sea angosta (pestañas arriba, tablero, cursor de mano).
bool get isDesktop => switch (defaultTargetPlatform) {
  TargetPlatform.macOS ||
  TargetPlatform.windows ||
  TargetPlatform.linux => true,
  _ => false,
};

/// True si el usuario pidió reducir el movimiento en su sistema.
bool reduceMotion(BuildContext context) =>
    MediaQuery.maybeDisableAnimationsOf(context) ?? false;

/// Entrada escalonada: el hijo aparece subiendo y con un fundido.
/// [index] retrasa la entrada para que las tarjetas lleguen una tras otra.
class Reveal extends StatefulWidget {
  final Widget child;
  final int index;
  final Duration step;
  final double offset;
  const Reveal({
    super.key,
    required this.child,
    this.index = 0,
    this.step = const Duration(milliseconds: 60),
    this.offset = 22,
  });

  @override
  State<Reveal> createState() => _RevealState();
}

class _RevealState extends State<Reveal> with SingleTickerProviderStateMixin {
  static const _dur = Duration(milliseconds: 520);
  late final AnimationController _c;
  late final Animation<double> _a;

  @override
  void initState() {
    super.initState();
    final delay = widget.step * math.min(widget.index, 8);
    final total = delay + _dur;
    _c = AnimationController(vsync: this, duration: total);
    final start = delay.inMicroseconds / total.inMicroseconds;
    _a = CurvedAnimation(
      parent: _c,
      curve: Interval(start, 1, curve: kEase),
    );
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_c.status == AnimationStatus.dismissed) {
      reduceMotion(context) ? _c.value = 1 : _c.forward();
    }
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _a,
      child: widget.child,
      builder: (context, child) {
        final v = _a.value;
        return Opacity(
          opacity: v.clamp(0.0, 1.0),
          child: Transform.translate(
            offset: Offset(0, (1 - v) * widget.offset),
            child: Transform.scale(scale: 0.98 + 0.02 * v, child: child),
          ),
        );
      },
    );
  }
}

/// Número que "cuenta" hasta su valor: desde cerca de él la primera vez y
/// desde el valor anterior cuando cambia (por ejemplo, cada 10 s en vivo).
class CountUp extends StatefulWidget {
  final double value;
  final String Function(double) format;
  final TextStyle? style;
  final Duration duration;
  const CountUp(
    this.value, {
    super.key,
    required this.format,
    this.style,
    this.duration = const Duration(milliseconds: 900),
  });

  @override
  State<CountUp> createState() => _CountUpState();
}

class _CountUpState extends State<CountUp> {
  late double _from = widget.value * 0.92;

  @override
  void didUpdateWidget(CountUp old) {
    super.didUpdateWidget(old);
    if (old.value != widget.value) _from = old.value;
  }

  @override
  Widget build(BuildContext context) {
    if (reduceMotion(context)) {
      return Text(widget.format(widget.value), style: widget.style);
    }
    return TweenAnimationBuilder<double>(
      key: ValueKey(widget.value),
      tween: Tween(begin: _from, end: widget.value),
      duration: widget.duration,
      curve: kEase,
      builder: (context, v, _) => Text(widget.format(v), style: widget.style),
    );
  }
}

/// Encoge un poco al presionar: respuesta táctil para tarjetas y botones.
class Pressable extends StatefulWidget {
  final Widget child;
  final VoidCallback? onTap;
  final double scale;
  const Pressable({
    super.key,
    required this.child,
    this.onTap,
    this.scale = 0.97,
  });

  @override
  State<Pressable> createState() => _PressableState();
}

class _PressableState extends State<Pressable> {
  bool _down = false;
  void _set(bool v) {
    if (widget.onTap != null && v != _down) setState(() => _down = v);
  }

  @override
  Widget build(BuildContext context) {
    // En Mac la mano aparece al pasar el mouse por algo que se puede tocar.
    return MouseRegion(
      cursor: widget.onTap == null
          ? MouseCursor.defer
          : SystemMouseCursors.click,
      child: Listener(
        onPointerDown: (_) => _set(true),
        onPointerUp: (_) => _set(false),
        onPointerCancel: (_) => _set(false),
        child: AnimatedScale(
          scale: _down ? widget.scale : 1,
          duration: const Duration(milliseconds: 140),
          curve: Curves.easeOut,
          child: widget.child,
        ),
      ),
    );
  }
}

/// Gráfica de línea que se dibuja de izquierda a derecha al aparecer y que
/// cambia de forma con suavidad cuando llegan otros datos (otro periodo).
class FlowChart extends StatefulWidget {
  final List<double> values;
  final Color color;
  final double strokeWidth;
  final bool fill;
  final bool grid;
  final bool dot;
  const FlowChart(
    this.values, {
    super.key,
    required this.color,
    this.strokeWidth = 2.5,
    this.fill = true,
    this.grid = false,
    this.dot = true,
  });

  @override
  State<FlowChart> createState() => _FlowChartState();
}

class _FlowChartState extends State<FlowChart> with TickerProviderStateMixin {
  static const _n = 64;
  late final AnimationController _draw = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1300),
  );
  late final AnimationController _morph = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 650),
  );
  late List<double> _old = _norm(widget.values);
  late List<double> _new = _old;
  Color? _oldColor;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_draw.status == AnimationStatus.dismissed) {
      reduceMotion(context) ? _draw.value = 1 : _draw.forward();
    }
  }

  @override
  void didUpdateWidget(FlowChart old) {
    super.didUpdateWidget(old);
    final next = _norm(widget.values);
    if (!_same(next, _new)) {
      _old = _current();
      _new = next;
      _oldColor = old.color;
      reduceMotion(context) ? _morph.value = 1 : _morph.forward(from: 0);
    }
  }

  bool _same(List<double> a, List<double> b) {
    for (var i = 0; i < a.length; i++) {
      if ((a[i] - b[i]).abs() > 1e-6) return false;
    }
    return true;
  }

  List<double> _current() {
    final t = kEase.transform(_morph.value);
    return [for (var i = 0; i < _n; i++) ui.lerpDouble(_old[i], _new[i], t)!];
  }

  /// Lleva la serie a [_n] puntos entre 0 y 1 para poder mezclar dos series.
  static List<double> _norm(List<double> v) {
    if (v.length < 2) return List.filled(_n, 0.5);
    final lo = v.reduce(math.min), hi = v.reduce(math.max);
    final span = hi - lo == 0 ? 1.0 : hi - lo;
    return [
      for (var i = 0; i < _n; i++)
        () {
          final x = i * (v.length - 1) / (_n - 1);
          final a = x.floor(), b = math.min(a + 1, v.length - 1);
          final y = ui.lerpDouble(v[a], v[b], x - a)!;
          return (y - lo) / span;
        }(),
    ];
  }

  @override
  void dispose() {
    _draw.dispose();
    _morph.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final p = context.pal;
    return RepaintBoundary(
      child: AnimatedBuilder(
        animation: Listenable.merge([_draw, _morph]),
        builder: (context, _) => CustomPaint(
          size: Size.infinite,
          painter: _FlowPainter(
            points: _current(),
            progress: kEase.transform(_draw.value),
            color: Color.lerp(
              _oldColor ?? widget.color,
              widget.color,
              _morph.isAnimating ? _morph.value : 1,
            )!,
            stroke: widget.strokeWidth,
            fill: widget.fill,
            grid: widget.grid ? p.border : null,
            dot: widget.dot,
            background: p.bg,
          ),
        ),
      ),
    );
  }
}

class _FlowPainter extends CustomPainter {
  final List<double> points;
  final double progress, stroke;
  final Color color, background;
  final Color? grid;
  final bool fill, dot;
  _FlowPainter({
    required this.points,
    required this.progress,
    required this.color,
    required this.stroke,
    required this.fill,
    required this.grid,
    required this.dot,
    required this.background,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final pad = dot ? 7.0 : stroke;
    final w = size.width - pad, h = size.height;
    final top = pad, bottom = h - pad;
    Offset at(int i) => Offset(
      i * w / (points.length - 1),
      bottom - points[i] * (bottom - top),
    );

    if (grid != null) {
      final g = Paint()
        ..color = grid!.withValues(alpha: 0.6)
        ..strokeWidth = 1;
      for (final f in [0.3, 0.65]) {
        for (var x = 0.0; x < size.width; x += 8) {
          canvas.drawLine(Offset(x, h * f), Offset(x + 3, h * f), g);
        }
      }
    }

    // Curva suave (Catmull-Rom → Bézier).
    final path = Path()..moveTo(at(0).dx, at(0).dy);
    for (var i = 0; i < points.length - 1; i++) {
      final p0 = at(math.max(i - 1, 0)), p1 = at(i);
      final p2 = at(i + 1), p3 = at(math.min(i + 2, points.length - 1));
      path.cubicTo(
        p1.dx + (p2.dx - p0.dx) / 6,
        p1.dy + (p2.dy - p0.dy) / 6,
        p2.dx - (p3.dx - p1.dx) / 6,
        p2.dy - (p3.dy - p1.dy) / 6,
        p2.dx,
        p2.dy,
      );
    }

    final metric = path.computeMetrics().first;
    final drawn = metric.extractPath(0, metric.length * progress);
    final tip = metric.getTangentForOffset(metric.length * progress)?.position;

    if (fill && tip != null) {
      final area = Path.from(drawn)
        ..lineTo(tip.dx, h)
        ..lineTo(0, h)
        ..close();
      canvas.drawPath(
        area,
        Paint()
          ..shader = ui.Gradient.linear(Offset(0, top), Offset(0, h), [
            color.withValues(alpha: 0.32 * progress),
            color.withValues(alpha: 0),
          ]),
      );
    }

    canvas.drawPath(
      drawn,
      Paint()
        ..color = color
        ..style = PaintingStyle.stroke
        ..strokeWidth = stroke
        ..strokeCap = StrokeCap.round
        ..strokeJoin = StrokeJoin.round,
    );

    if (dot && tip != null) {
      canvas.drawCircle(tip, 9, Paint()..color = color.withValues(alpha: 0.18));
      canvas.drawCircle(tip, 5, Paint()..color = background);
      canvas.drawCircle(tip, 3.5, Paint()..color = color);
    }
  }

  @override
  bool shouldRepaint(_FlowPainter o) => true;
}

/// Anillo de progreso que se llena al aparecer.
class ProgressRing extends StatelessWidget {
  final double value; // 0..1
  final Color color;
  final double size, stroke;
  final Widget? center;
  const ProgressRing({
    super.key,
    required this.value,
    required this.color,
    this.size = 84,
    this.stroke = 8,
    this.center,
  });

  @override
  Widget build(BuildContext context) {
    final track = context.pal.surface2;
    return SizedBox.square(
      dimension: size,
      child: TweenAnimationBuilder<double>(
        tween: Tween(begin: 0, end: value.clamp(0, 1)),
        duration: reduceMotion(context)
            ? Duration.zero
            : const Duration(milliseconds: 1200),
        curve: kEase,
        builder: (context, v, child) => CustomPaint(
          painter: _RingPainter(v, color, track, stroke),
          child: child,
        ),
        child: Center(child: center),
      ),
    );
  }
}

class _RingPainter extends CustomPainter {
  final double v, stroke;
  final Color color, track;
  _RingPainter(this.v, this.color, this.track, this.stroke);
  @override
  void paint(Canvas canvas, Size s) {
    final r = Rect.fromLTWH(
      stroke / 2,
      stroke / 2,
      s.width - stroke,
      s.height - stroke,
    );
    final base = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = stroke
      ..strokeCap = StrokeCap.round;
    canvas.drawArc(r, 0, math.pi * 2, false, base..color = track);
    if (v > 0) {
      canvas.drawArc(
        r,
        -math.pi / 2,
        math.pi * 2 * v,
        false,
        base..color = color,
      );
    }
  }

  @override
  bool shouldRepaint(_RingPainter o) => o.v != v || o.color != color;
}

/// Barra de bloques redondeados que se van llenando de izquierda a derecha;
/// lo que falta se ve rayado, como en los tableros de referencia.
class GrowBar extends StatelessWidget {
  final double value; // 0..1
  final Color color;
  final int index;
  final double height;
  final int segments;
  const GrowBar({
    super.key,
    required this.value,
    required this.color,
    this.index = 0,
    this.height = 14,
    this.segments = 10,
  });

  @override
  Widget build(BuildContext context) {
    final p = context.pal;
    final reduce = reduceMotion(context);
    return SizedBox(
      height: height,
      child: TweenAnimationBuilder<double>(
        tween: Tween(begin: 0, end: value.clamp(0, 1)),
        duration: reduce
            ? Duration.zero
            : Duration(milliseconds: 900 + 70 * index),
        curve: Interval(
          reduce ? 0 : 0.07 * index / (1 + 0.07 * index),
          1,
          curve: kEase,
        ),
        builder: (context, v, _) => CustomPaint(
          size: Size.infinite,
          painter: _SegPainter(v, segments, color, p.surface2, p.border),
        ),
      ),
    );
  }
}

class _SegPainter extends CustomPainter {
  final double v;
  final int n;
  final Color color, track, stripe;
  _SegPainter(this.v, this.n, this.color, this.track, this.stripe);

  @override
  void paint(Canvas canvas, Size s) {
    const gap = 4.0;
    final w = (s.width - gap * (n - 1)) / n;
    final r = Radius.circular(math.min(s.height / 2, 6));
    final filled = v * n;
    for (var i = 0; i < n; i++) {
      final rect = RRect.fromLTRBR(
        i * (w + gap),
        0,
        i * (w + gap) + w,
        s.height,
        r,
      );
      final f = (filled - i).clamp(0.0, 1.0);
      if (f >= 1) {
        canvas.drawRRect(rect, Paint()..color = color);
        continue;
      }
      // Bloque vacío: fondo suave con rayas diagonales.
      canvas.save();
      canvas.clipRRect(rect);
      canvas.drawRect(rect.outerRect, Paint()..color = track);
      final sp = Paint()
        ..color = stripe
        ..strokeWidth = 1.5;
      for (var x = rect.left - s.height; x < rect.right; x += 5) {
        canvas.drawLine(Offset(x, s.height), Offset(x + s.height, 0), sp);
      }
      if (f > 0) {
        canvas.drawRect(
          Rect.fromLTWH(rect.left, 0, w * f, s.height),
          Paint()..color = color,
        );
      }
      canvas.restore();
    }
  }

  @override
  bool shouldRepaint(_SegPainter o) => o.v != v || o.color != color;
}

/// Cambio entre pestañas: la nueva entra con un fundido y sube un poco.
Widget tabTransition(Widget child, Animation<double> a) {
  final c = CurvedAnimation(parent: a, curve: kEase);
  return FadeTransition(
    opacity: c,
    child: SlideTransition(
      position: Tween(
        begin: const Offset(0, 0.015),
        end: Offset.zero,
      ).animate(c),
      child: child,
    ),
  );
}

/// Ruta con deslizamiento y fundido, más suave que la de Material.
class SmoothRoute<T> extends PageRouteBuilder<T> {
  SmoothRoute({required WidgetBuilder builder})
    : super(
        transitionDuration: const Duration(milliseconds: 380),
        reverseTransitionDuration: const Duration(milliseconds: 300),
        pageBuilder: (context, _, _) => builder(context),
        transitionsBuilder: (context, a, b, child) {
          final c = CurvedAnimation(parent: a, curve: kEase);
          return FadeTransition(
            opacity: c,
            child: SlideTransition(
              position: Tween(
                begin: const Offset(0.08, 0),
                end: Offset.zero,
              ).animate(c),
              child: child,
            ),
          );
        },
      );
}

/// Ícono de Alertas: la campana va aparte en Mac y lleva el contador.
const kAlertsIcon = Icons.notifications_none_rounded;

/// Destino de la barra de navegación.
typedef NavDest = (String label, IconData icon, IconData selected);

/// Barra inferior flotante con un indicador que se desliza a la pestaña
/// activa. Muestra íconos; el nombre aparece bajo la pestaña activa.
class FloatingNavBar extends StatelessWidget {
  final List<NavDest> dests;
  final int index;
  final ValueChanged<int> onTap;
  final Widget Function(int i, Widget icon)? decorate;
  const FloatingNavBar({
    super.key,
    required this.dests,
    required this.index,
    required this.onTap,
    this.decorate,
  });

  @override
  Widget build(BuildContext context) {
    final p = context.pal;
    final dark = Theme.of(context).brightness == Brightness.dark;
    final reduce = reduceMotion(context);
    return SafeArea(
      top: false,
      minimum: const EdgeInsets.only(bottom: 10),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(12, 4, 12, 0),
        child: ClipRRect(
          borderRadius: BorderRadius.circular(30),
          child: BackdropFilter(
            filter: ui.ImageFilter.blur(sigmaX: 18, sigmaY: 18),
            child: Container(
              height: 66,
              padding: const EdgeInsets.all(5),
              decoration: BoxDecoration(
                color: (dark ? const Color(0xFF161616) : p.surface).withValues(
                  alpha: 0.92,
                ),
                borderRadius: BorderRadius.circular(30),
                border: Border.all(color: p.border),
                boxShadow: [
                  BoxShadow(
                    color: Colors.black.withValues(alpha: dark ? 0.5 : 0.08),
                    blurRadius: 24,
                    offset: const Offset(0, 8),
                  ),
                ],
              ),
              child: LayoutBuilder(
                builder: (context, box) {
                  final w = box.maxWidth / dests.length;
                  return Stack(
                    children: [
                      AnimatedPositioned(
                        duration: reduce
                            ? Duration.zero
                            : const Duration(milliseconds: 420),
                        curve: Curves.easeOutBack,
                        left: w * index,
                        top: 0,
                        bottom: 0,
                        width: w,
                        child: Container(
                          decoration: BoxDecoration(
                            color: p.accent,
                            borderRadius: BorderRadius.circular(25),
                            boxShadow: [
                              BoxShadow(
                                color: p.accent.withValues(alpha: 0.35),
                                blurRadius: 12,
                                offset: const Offset(0, 4),
                              ),
                            ],
                          ),
                        ),
                      ),
                      Row(
                        children: [
                          for (var i = 0; i < dests.length; i++)
                            Expanded(child: _item(context, i)),
                        ],
                      ),
                    ],
                  );
                },
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _item(BuildContext context, int i) {
    final p = context.pal;
    final on = i == index;
    final d = dests[i];
    final icon = Icon(on ? d.$3 : d.$2, size: 22);
    // Con muchas pestañas el nombre no cabe: solo ícono (el nombre queda
    // para lectores de pantalla y en el mensaje al mantener presionado).
    final showLabel = on && dests.length <= 6;
    return Semantics(
      key: ValueKey('nav-$i'),
      button: true,
      selected: on,
      label: d.$1,
      excludeSemantics: true,
      child: Tooltip(
        message: d.$1,
        child: Pressable(
          onTap: () => onTap(i),
          scale: 0.9,
          child: GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTap: () => onTap(i),
            child: TweenAnimationBuilder<Color?>(
              tween: ColorTween(end: on ? Colors.white : p.muted),
              duration: const Duration(milliseconds: 250),
              builder: (context, c, _) => Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  IconTheme.merge(
                    data: IconThemeData(color: c),
                    child: decorate?.call(i, icon) ?? icon,
                  ),
                  AnimatedContainer(
                    duration: const Duration(milliseconds: 250),
                    curve: kEase,
                    height: showLabel ? 16 : 0,
                    alignment: Alignment.bottomCenter,
                    child: AnimatedOpacity(
                      opacity: showLabel ? 1 : 0,
                      duration: const Duration(milliseconds: 220),
                      child: OverflowBox(
                        maxWidth: 120,
                        maxHeight: 14,
                        alignment: Alignment.bottomCenter,
                        child: Text(
                          d.$1,
                          maxLines: 1,
                          softWrap: false,
                          style: TextStyle(
                            fontFamily: 'Inter',
                            fontSize: 10.5,
                            fontWeight: FontWeight.w700,
                            color: c,
                            height: 1.2,
                          ),
                        ),
                      ),
                    ),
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

/// Navegación de pantallas anchas (Mac, iPad): logo y pestañas tipo píldora
/// arriba; la activa se rellena de naranja. Alertas va como campana a la
/// derecha.
class TopPillNav extends StatelessWidget {
  final List<NavDest> dests;
  final int index;
  final ValueChanged<int> onTap;
  final Widget logo;
  final int badge;
  const TopPillNav({
    super.key,
    required this.dests,
    required this.index,
    required this.onTap,
    required this.logo,
    this.badge = 0,
  });

  @override
  Widget build(BuildContext context) {
    final p = context.pal;
    final alerts = dests.indexWhere((d) => d.$2 == kAlertsIcon);
    return SafeArea(
      bottom: false,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(24, 14, 24, 6),
        child: Row(
          children: [
            logo,
            const SizedBox(width: 20),
            Expanded(
              child: SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                child: Row(
                  children: [
                    for (var i = 0; i < dests.length; i++)
                      if (i != alerts)
                        Padding(
                          padding: const EdgeInsets.only(right: 8),
                          child: _pill(context, i),
                        ),
                  ],
                ),
              ),
            ),
            if (alerts >= 0) ...[
              const SizedBox(width: 12),
              Pressable(
                onTap: () => onTap(alerts),
                scale: 0.9,
                child: Material(
                  key: ValueKey('nav-$alerts'),
                  color: index == alerts ? p.accent : p.surface,
                  shape: CircleBorder(side: BorderSide(color: p.border)),
                  child: InkWell(
                    customBorder: const CircleBorder(),
                    onTap: () => onTap(alerts),
                    child: SizedBox.square(
                      dimension: 44,
                      child: Badge(
                        isLabelVisible: badge > 0,
                        backgroundColor: p.down,
                        label: Text('$badge'),
                        child: Icon(
                          index == alerts ? dests[alerts].$3 : dests[alerts].$2,
                          size: 20,
                          color: index == alerts ? Colors.white : p.text,
                          semanticLabel: dests[alerts].$1,
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }

  Widget _pill(BuildContext context, int i) {
    final p = context.pal;
    final on = i == index;
    return Pressable(
      key: ValueKey('nav-$i'),
      onTap: () => onTap(i),
      child: Semantics(
        button: true,
        selected: on,
        child: GestureDetector(
          onTap: () => onTap(i),
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 260),
            curve: kEase,
            height: 42,
            padding: const EdgeInsets.symmetric(horizontal: 20),
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: on ? p.accent : p.surface,
              borderRadius: BorderRadius.circular(99),
              border: Border.all(color: on ? p.accent : p.border),
              boxShadow: on
                  ? [
                      BoxShadow(
                        color: p.accent.withValues(alpha: 0.3),
                        blurRadius: 12,
                        offset: const Offset(0, 4),
                      ),
                    ]
                  : null,
            ),
            child: AnimatedDefaultTextStyle(
              duration: const Duration(milliseconds: 200),
              style: TextStyle(
                fontFamily: 'Inter',
                fontSize: 14,
                fontWeight: FontWeight.w400,
                color: on ? Colors.white : p.text,
              ),
              child: Text(dests[i].$1),
            ),
          ),
        ),
      ),
    );
  }
}
