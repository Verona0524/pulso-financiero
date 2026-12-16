import 'package:material_ui/material_ui.dart';

import '../ui/format.dart';
import '../ui/kit.dart';
import '../ui/motion.dart';
import '../ui/theme.dart';
import 'plan.dart';
import 'plan_screen.dart';
import 'savings_state.dart';
import 'widgets.dart';
import 'wizard_screen.dart';

SavingsState? _shared;

/// Estado compartido de la app (se crea y carga la primera vez que se usa).
SavingsState get sharedSavings => _shared ??= SavingsState()..init();

/// Pestaña "Plantillas de ahorro": metas para elegir y plantillas en curso.
class SavingsScreen extends StatelessWidget {
  final SavingsState? savings;
  const SavingsScreen({super.key, this.savings});

  @override
  Widget build(BuildContext context) {
    final s = savings ?? sharedSavings;
    return ListenableBuilder(
      listenable: s,
      builder: (context, _) => _SavingsHome(s),
    );
  }
}

class _SavingsHome extends StatelessWidget {
  final SavingsState s;
  const _SavingsHome(this.s);

  void _open(BuildContext context, Widget page) =>
      Navigator.of(context).push(SmoothRoute<void>(builder: (_) => page));

  @override
  Widget build(BuildContext context) {
    final p = context.pal;
    final t = Theme.of(context).textTheme;
    final now = s.clock();
    final wide = MediaQuery.sizeOf(context).width >= 700;

    final goals = GridView.count(
      crossAxisCount: wide ? 4 : 2,
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      mainAxisSpacing: 12,
      crossAxisSpacing: 12,
      childAspectRatio: wide ? 1.5 : 1.4,
      children: [
        for (var i = 0; i < savingsGoals.length; i++)
          _GoalTile(
            goal: savingsGoals[i],
            level: i / (savingsGoals.length - 1),
            onTap: () =>
                _open(context, WizardScreen(savings: s, goal: savingsGoals[i])),
          ),
      ],
    );

    return Scaffold(
      body: SafeArea(
        bottom: false,
        child: ContentWidth(
          max: 900,
          child: ListView(
            padding: const EdgeInsets.fromLTRB(16, 16, 16, kSavingsBottomSpace),
            children: [
              Staggered(
                children: [
                  Padding(
                    padding: const EdgeInsets.fromLTRB(4, 4, 4, 4),
                    child: Text(
                      'Plantillas de ahorro',
                      style: t.headlineMedium,
                    ),
                  ),
                  Padding(
                    padding: const EdgeInsets.fromLTRB(4, 0, 4, 20),
                    child: Text(
                      'Elige tu meta, el plazo y cada cuánto quieres ahorrar. '
                      'Te armamos el calendario de cuotas y te avisamos el '
                      'día que toca.',
                      style: t.bodyMedium?.copyWith(color: p.muted),
                    ),
                  ),
                  if (s.plans.isNotEmpty) ...[
                    _label(t, 'Mis plantillas'),
                    for (final plan in s.plans)
                      Padding(
                        padding: const EdgeInsets.only(bottom: 12),
                        child: _PlanCard(
                          plan: plan,
                          now: now,
                          onTap: () => _open(
                            context,
                            PlanScreen(savings: s, planId: plan.id),
                          ),
                        ),
                      ),
                    const SizedBox(height: 12),
                  ],
                  _label(
                    t,
                    s.plans.isEmpty ? '¿Cuánto quieres ahorrar?' : 'Nueva meta',
                  ),
                  goals,
                  const SizedBox(height: 20),
                  Text(
                    'Las cuotas son una guía para separar tu dinero; la app '
                    'no mueve plata ni se conecta con tu banco.',
                    style: t.bodySmall?.copyWith(color: p.faint),
                    textAlign: TextAlign.center,
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _label(TextTheme t, String s) => Padding(
    padding: const EdgeInsets.fromLTRB(4, 0, 4, 10),
    child: Text(s.toUpperCase(), style: t.labelSmall),
  );
}

class _GoalTile extends StatelessWidget {
  final int goal;
  final double level;
  final VoidCallback onTap;
  const _GoalTile({
    required this.goal,
    required this.level,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final p = context.pal;
    final t = Theme.of(context).textTheme;
    final c = Color.lerp(p.accent, p.info, level)!;
    return PCard(
      onTap: onTap,
      padding: const EdgeInsets.all(14),
      gradient: LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        colors: [
          c.withValues(alpha: 0.22 + 0.1 * level),
          p.surface,
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: 34,
            height: 34,
            decoration: BoxDecoration(
              color: c.withValues(alpha: 0.18),
              borderRadius: BorderRadius.circular(11),
            ),
            child: Icon(Icons.savings_rounded, size: 19, color: c),
          ),
          const Spacer(),
          FittedBox(
            fit: BoxFit.scaleDown,
            alignment: Alignment.centerLeft,
            child: Text(cop(goal), style: t.headlineSmall),
          ),
          const SizedBox(height: 2),
          Row(
            children: [
              Expanded(
                child: Text(
                  'Meta de ${goalLabel(goal)}',
                  style: t.bodySmall,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
              Icon(Icons.arrow_forward_rounded, size: 16, color: c),
            ],
          ),
        ],
      ),
    );
  }
}

class _PlanCard extends StatelessWidget {
  final SavingsPlan plan;
  final DateTime now;
  final VoidCallback onTap;
  const _PlanCard({required this.plan, required this.now, required this.onTap});

  @override
  Widget build(BuildContext context) {
    final p = context.pal;
    final t = Theme.of(context).textTheme;
    final next = plan.next;
    final late = plan.overdue(now).length;
    final (statusText, statusColor) = plan.done
        ? ('¡Meta cumplida!', p.accent)
        : late > 0
        ? (late == 1 ? '1 cuota atrasada' : '$late cuotas atrasadas', p.warn)
        : ('Vas al día', p.accent);
    return PCard(
      onTap: onTap,
      child: Row(
        children: [
          ProgressRing(
            value: plan.progress,
            color: p.accent,
            size: 64,
            stroke: 7,
            center: Text(
              '${(plan.progress * 100).floor()}%',
              style: t.titleSmall,
            ),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(plan.title, style: t.titleMedium),
                const SizedBox(height: 2),
                Text(
                  '${cop(plan.saved)} de ${cop(plan.goal)} · '
                  '${plan.paid.length} de ${plan.count} cuotas',
                  style: t.bodySmall,
                ),
                const SizedBox(height: 8),
                Wrap(
                  spacing: 6,
                  runSpacing: 6,
                  children: [
                    _Chip(statusText, statusColor),
                    if (next != null && !plan.done)
                      _Chip(
                        'Próxima: ${weekdayShort(next.date)} ${next.date.day} '
                        '${monthShort(next.date)} · ${cop(next.amount)}',
                        p.muted,
                      ),
                  ],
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

class _Chip extends StatelessWidget {
  final String text;
  final Color color;
  const _Chip(this.text, this.color);
  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
    decoration: BoxDecoration(
      color: color.withValues(alpha: 0.13),
      borderRadius: BorderRadius.circular(99),
    ),
    child: Text(
      text,
      style: TextStyle(
        fontFamily: 'Inter',
        fontSize: 11,
        fontWeight: FontWeight.w600,
        color: color,
      ),
    ),
  );
}
