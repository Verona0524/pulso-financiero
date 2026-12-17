import 'package:material_ui/material_ui.dart';

import '../app_state.dart';
import '../i18n.dart';
import '../ui/motion.dart';
import '../ui/theme.dart';

/// Primera pantalla al instalar: elegir español o inglés. Se puede cambiar
/// después en Ajustes.
class LanguageScreen extends StatelessWidget {
  final AppState state;
  const LanguageScreen({super.key, required this.state});

  @override
  Widget build(BuildContext context) {
    final p = context.pal;
    final t = Theme.of(context).textTheme;
    return Scaffold(
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 460),
            child: Padding(
              padding: const EdgeInsets.all(28),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Reveal(
                    child: Container(
                      width: 56,
                      height: 56,
                      alignment: Alignment.centerLeft,
                      child: Container(
                        width: 56,
                        height: 56,
                        decoration: BoxDecoration(
                          color: p.text,
                          shape: BoxShape.circle,
                        ),
                        child: Icon(
                          Icons.monitor_heart_outlined,
                          color: p.accent,
                          size: 28,
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(height: 28),
                  Reveal(
                    index: 1,
                    child: Text('Pulso Financiero', style: t.bodySmall),
                  ),
                  const SizedBox(height: 6),
                  Reveal(
                    index: 2,
                    child: Text(
                      'Elige tu idioma\nChoose your language',
                      style: t.displaySmall,
                    ),
                  ),
                  const SizedBox(height: 28),
                  for (final (i, l) in AppLang.values.indexed)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 12),
                      child: Reveal(
                        index: 3 + i,
                        child: _LangButton(
                          lang: l,
                          subtitle: l == AppLang.es
                              ? 'La app en español'
                              : 'The app in English',
                          onTap: () => state.setLang(l),
                        ),
                      ),
                    ),
                  const SizedBox(height: 8),
                  Reveal(
                    index: 5,
                    child: Text(
                      'Puedes cambiarlo en Ajustes · You can change it in '
                      'Settings',
                      style: t.bodySmall?.copyWith(color: p.faint),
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

class _LangButton extends StatelessWidget {
  final AppLang lang;
  final String subtitle;
  final VoidCallback onTap;
  const _LangButton({
    required this.lang,
    required this.subtitle,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final p = context.pal;
    final t = Theme.of(context).textTheme;
    return Pressable(
      onTap: onTap,
      child: Material(
        color: p.surface,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(28),
          side: BorderSide(color: p.border),
        ),
        child: InkWell(
          key: ValueKey('lang-${lang.code}'),
          borderRadius: BorderRadius.circular(28),
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(22, 18, 18, 18),
            child: Row(
              children: [
                Container(
                  width: 44,
                  height: 44,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    color: p.accent.withValues(alpha: 0.12),
                    shape: BoxShape.circle,
                  ),
                  child: Text(
                    lang.code.toUpperCase(),
                    style: t.titleSmall?.copyWith(color: p.accent),
                  ),
                ),
                const SizedBox(width: 16),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(lang.label, style: t.headlineSmall),
                      Text(subtitle, style: t.bodySmall),
                    ],
                  ),
                ),
                Container(
                  width: 40,
                  height: 40,
                  decoration: BoxDecoration(
                    color: p.text,
                    shape: BoxShape.circle,
                  ),
                  child: Icon(
                    Icons.arrow_forward_rounded,
                    color: p.bg,
                    size: 18,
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
