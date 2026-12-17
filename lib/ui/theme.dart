import 'package:material_ui/material_ui.dart';

/// Colores de la marca. Se leen con `context.pal`.
@immutable
class Palette extends ThemeExtension<Palette> {
  final Color bg, surface, surface2, border, text, muted, faint;
  final Color accent, up, down, warn, info;

  const Palette({
    required this.bg,
    required this.surface,
    required this.surface2,
    required this.border,
    required this.text,
    required this.muted,
    required this.faint,
    required this.accent,
    required this.up,
    required this.down,
    required this.warn,
    required this.info,
  });

  static const dark = Palette(
    bg: Color(0xFF0A0A0A),
    surface: Color(0xFF161616),
    surface2: Color(0xFF202020),
    border: Color(0xFF262626),
    text: Color(0xFFF4F4F4),
    muted: Color(0xFF9E9E9E),
    faint: Color(0xFF6B6B6B),
    accent: Color(0xFFFF7A33),
    up: Color(0xFF3DD68C),
    down: Color(0xFFFF6B6B),
    warn: Color(0xFFF5B83D),
    info: Color(0xFF6AA8FF),
  );

  /// Claro (por defecto): fondo gris suave, tarjetas blancas y acento naranja.
  static const light = Palette(
    bg: Color(0xFFEFEFEF),
    surface: Color(0xFFFFFFFF),
    surface2: Color(0xFFF5F5F4),
    border: Color(0xFFEAEAEA),
    text: Color(0xFF141414),
    muted: Color(0xFF6B6B6B),
    faint: Color(0xFF9C9C9C),
    accent: Color(0xFFF26A21),
    up: Color(0xFF1E9E57),
    down: Color(0xFFE0453F),
    warn: Color(0xFFC77700),
    info: Color(0xFF2F6FEB),
  );

  Color change(num? v) => v == null || v == 0 ? muted : (v > 0 ? up : down);

  @override
  Palette copyWith() => this;

  @override
  Palette lerp(Palette? other, double t) {
    if (other == null) return this;
    Color l(Color a, Color b) => Color.lerp(a, b, t)!;
    return Palette(
      bg: l(bg, other.bg),
      surface: l(surface, other.surface),
      surface2: l(surface2, other.surface2),
      border: l(border, other.border),
      text: l(text, other.text),
      muted: l(muted, other.muted),
      faint: l(faint, other.faint),
      accent: l(accent, other.accent),
      up: l(up, other.up),
      down: l(down, other.down),
      warn: l(warn, other.warn),
      info: l(info, other.info),
    );
  }
}

extension PaletteX on BuildContext {
  Palette get pal => Theme.of(this).extension<Palette>()!;
}

/// Números con cifras de ancho fijo, para que no "bailen" al actualizarse.
const tabular = [FontFeature.tabularFigures()];

ThemeData buildTheme(Brightness b) {
  final p = b == Brightness.dark ? Palette.dark : Palette.light;
  final scheme = ColorScheme.fromSeed(seedColor: p.accent, brightness: b)
      .copyWith(
        primary: p.accent,
        onPrimary: Colors.white,
        surface: p.surface,
        onSurface: p.text,
        onSurfaceVariant: p.muted,
        outline: p.border,
        outlineVariant: p.border,
        error: p.down,
      );

  TextStyle t(double size, FontWeight w, {double h = 1.25, double ls = 0}) =>
      TextStyle(
        fontFamily: 'Inter',
        fontSize: size,
        fontWeight: w,
        height: h,
        letterSpacing: ls,
        color: p.text,
      );

  final text = TextTheme(
    displayLarge: t(48, FontWeight.w300, h: 1.05, ls: -1.6),
    displayMedium: t(40, FontWeight.w300, h: 1.1, ls: -1.2),
    displaySmall: t(32, FontWeight.w300, h: 1.1, ls: -0.9),
    headlineLarge: t(32, FontWeight.w400, h: 1.15, ls: -1.0),
    headlineMedium: t(26, FontWeight.w400, ls: -0.7),
    headlineSmall: t(21, FontWeight.w400, ls: -0.4),
    titleLarge: t(19, FontWeight.w500, ls: -0.3),
    titleMedium: t(15, FontWeight.w500, ls: -0.1),
    titleSmall: t(13, FontWeight.w500),
    bodyLarge: t(15, FontWeight.w400, h: 1.45),
    bodyMedium: t(14, FontWeight.w400, h: 1.45),
    bodySmall: t(12, FontWeight.w400, h: 1.4).copyWith(color: p.muted),
    labelLarge: t(14, FontWeight.w600),
    labelMedium: t(12, FontWeight.w500).copyWith(color: p.muted),
    labelSmall: t(11, FontWeight.w500, ls: 0.3).copyWith(color: p.muted),
  );

  return ThemeData(
    useMaterial3: true,
    brightness: b,
    fontFamily: 'Inter',
    colorScheme: scheme,
    scaffoldBackgroundColor: p.bg,
    textTheme: text,
    extensions: [p],
    splashFactory: InkSparkle.splashFactory,
    appBarTheme: AppBarTheme(
      backgroundColor: p.bg,
      surfaceTintColor: Colors.transparent,
      elevation: 0,
      scrolledUnderElevation: 0,
      centerTitle: false,
      titleTextStyle: text.headlineSmall,
      iconTheme: IconThemeData(color: p.text),
    ),
    dividerTheme: DividerThemeData(color: p.border, space: 1, thickness: 1),
    navigationBarTheme: NavigationBarThemeData(
      backgroundColor: p.surface,
      surfaceTintColor: Colors.transparent,
      indicatorColor: p.accent.withValues(alpha: 0.14),
      height: 68,
      labelTextStyle: WidgetStateProperty.resolveWith(
        (s) => TextStyle(
          fontFamily: 'Inter',
          fontSize: 11,
          fontWeight: s.contains(WidgetState.selected)
              ? FontWeight.w600
              : FontWeight.w500,
          color: s.contains(WidgetState.selected) ? p.text : p.muted,
        ),
      ),
      iconTheme: WidgetStateProperty.resolveWith(
        (s) => IconThemeData(
          size: 22,
          color: s.contains(WidgetState.selected) ? p.accent : p.muted,
        ),
      ),
    ),
    navigationRailTheme: NavigationRailThemeData(
      backgroundColor: p.surface,
      indicatorColor: p.accent.withValues(alpha: 0.14),
      selectedIconTheme: IconThemeData(color: p.accent, size: 22),
      unselectedIconTheme: IconThemeData(color: p.muted, size: 22),
      selectedLabelTextStyle: TextStyle(
        fontFamily: 'Inter',
        fontSize: 11,
        fontWeight: FontWeight.w600,
        color: p.text,
      ),
      unselectedLabelTextStyle: TextStyle(
        fontFamily: 'Inter',
        fontSize: 11,
        fontWeight: FontWeight.w500,
        color: p.muted,
      ),
    ),
    switchTheme: SwitchThemeData(
      thumbColor: WidgetStateProperty.resolveWith(
        (s) => s.contains(WidgetState.selected) ? scheme.onPrimary : p.muted,
      ),
      trackColor: WidgetStateProperty.resolveWith(
        (s) => s.contains(WidgetState.selected) ? p.accent : p.surface2,
      ),
      trackOutlineColor: WidgetStateProperty.all(Colors.transparent),
    ),
    outlinedButtonTheme: OutlinedButtonThemeData(
      style: OutlinedButton.styleFrom(
        minimumSize: const Size(0, 44),
        foregroundColor: p.text,
        side: BorderSide(color: p.border),
        shape: const StadiumBorder(),
        textStyle: text.labelLarge,
      ),
    ),
    chipTheme: ChipThemeData(
      backgroundColor: p.surface,
      selectedColor: p.accent,
      side: BorderSide(color: p.border),
      shape: const StadiumBorder(),
      labelStyle: text.labelLarge?.copyWith(fontWeight: FontWeight.w400),
      secondaryLabelStyle: text.labelLarge?.copyWith(color: Colors.white),
    ),
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: p.surface2,
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(22),
        borderSide: BorderSide.none,
      ),
      hintStyle: TextStyle(color: p.faint),
    ),
    filledButtonTheme: FilledButtonThemeData(
      // Botón principal: píldora negra (blanca en oscuro), como el dashboard.
      style: FilledButton.styleFrom(
        minimumSize: const Size(0, 48),
        backgroundColor: p.text,
        foregroundColor: p.bg,
        shape: const StadiumBorder(),
        padding: const EdgeInsets.symmetric(horizontal: 22),
        textStyle: text.labelLarge,
      ),
    ),
    snackBarTheme: SnackBarThemeData(
      behavior: SnackBarBehavior.floating,
      backgroundColor: p.surface2,
      contentTextStyle: text.bodyMedium,
    ),
    progressIndicatorTheme: ProgressIndicatorThemeData(
      color: p.accent,
      linearTrackColor: Colors.transparent,
    ),
  );
}
