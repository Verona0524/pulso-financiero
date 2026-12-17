import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../ui/format.dart';
import '../ui/kit.dart';
import '../ui/motion.dart';
import '../ui/theme.dart';
import 'plan.dart';
import 'plan_screen.dart';
import 'savings_state.dart';
import 'wizard_screen.dart';
import '../i18n.dart';

SavingsState? _shared;

/// Estado compartido de la app (se crea y carga la primera vez que se usa).
SavingsState get sharedSavings => _shared ??= SavingsState()..init();

/// Pestaña "Plantillas de ahorro": meta libre, plantillas y planes en curso.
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

void _openWizard(BuildContext context, SavingsState s, int goal) =>
    Navigator.of(context).push(
      SmoothRoute<void>(
        builder: (_) => WizardScreen(savings: s, goal: goal),
      ),
    );

class _SavingsHome extends StatelessWidget {
  final SavingsState s;
  const _SavingsHome(this.s);

  @override
  Widget build(BuildContext context) {
    final p = context.pal;
    final t = Theme.of(context).textTheme;
    final now = s.clock();
    var n = 0;
    Widget enter(Widget w) => Reveal(index: n++, child: w);

    return Scaffold(
      body: SafeArea(
        bottom: false,
        child: ContentWidth(
          max: 900,
          child: ListView(
            padding: const EdgeInsets.fromLTRB(16, 16, 16, 32),
            physics: const BouncingScrollPhysics(
              parent: AlwaysScrollableScrollPhysics(),
            ),
            children: [
              enter(
                Padding(
                  padding: const EdgeInsets.fromLTRB(4, 4, 4, 4),
                  child: Text(
                    tr('Plantillas de ahorro', 'Savings templates'),
                    style: t.headlineMedium,
                  ),
                ),
              ),
              enter(
                Padding(
                  padding: const EdgeInsets.fromLTRB(4, 0, 4, 18),
                  child: Text(
                    tr(
                      'Escribe tu meta o elige una plantilla. Te armamos el '
                          'calendario de cuotas y te avisamos el día que toca.',
                      'Type your goal or pick a template. We build the '
                          'installment calendar and remind you on each day.',
                    ),
                    style: t.bodyMedium?.copyWith(color: p.muted),
                  ),
                ),
              ),
              enter(_CurrencyPicker(savings: s)),
              const SizedBox(height: 14),
              enter(_GoalInputCard(savings: s)),
              if (s.plans.isNotEmpty) ...[
                const SizedBox(height: 24),
                enter(_label(t, tr('Mis plantillas', 'My templates'))),
                for (final plan in s.plans)
                  enter(
                    Padding(
                      padding: const EdgeInsets.only(bottom: 12),
                      child: _PlanCard(
                        plan: plan,
                        now: now,
                        onTap: () => Navigator.of(context).push(
                          SmoothRoute<void>(
                            builder: (_) =>
                                PlanScreen(savings: s, planId: plan.id),
                          ),
                        ),
                      ),
                    ),
                  ),
              ],
              const SizedBox(height: 24),
              enter(_label(t, tr('Plantillas listas', 'Ready-made templates'))),
              enter(
                LayoutBuilder(
                  builder: (context, c) {
                    final cols = c.maxWidth >= 640 ? 4 : 2;
                    const gap = 12.0;
                    final w = (c.maxWidth - gap * (cols - 1)) / cols;
                    return Wrap(
                      spacing: gap,
                      runSpacing: gap,
                      children: [
                        for (var i = 0; i < s.currency.goals.length; i++)
                          SizedBox(
                            width: w,
                            child: Reveal(
                              key: ValueKey('${s.currency.name}$i'),
                              index: i,
                              child: _GoalTile(
                                goal: s.currency.goals[i],
                                currency: s.currency,
                                level: i / (s.currency.goals.length - 1),
                                index: i,
                                onTap: () => _openWizard(
                                  context,
                                  s,
                                  s.currency.goals[i],
                                ),
                              ),
                            ),
                          ),
                      ],
                    );
                  },
                ),
              ),
              const SizedBox(height: 20),
              Text(
                tr(
                  'Las cuotas son una guía para separar tu dinero; la app no '
                      'mueve plata ni se conecta con tu banco.',
                  'Installments are a guide to set money aside; the app does not '
                      'move money or connect to your bank.',
                ),
                style: t.bodySmall?.copyWith(color: p.faint),
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 8),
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

/// Pone puntos de miles mientras se escribe: 3500000 → 3.500.000.
class ThousandsFormatter extends TextInputFormatter {
  @override
  TextEditingValue formatEditUpdate(TextEditingValue old, TextEditingValue v) {
    final digits = v.text.replaceAll(RegExp(r'[^0-9]'), '');
    if (digits.length > 10) return old;
    final txt = digits.isEmpty ? '' : fmtNum(double.parse(digits), dec: 0);
    return TextEditingValue(
      text: txt,
      selection: TextSelection.collapsed(offset: txt.length),
    );
  }
}

/// Tarjeta principal: el usuario escribe cuánto quiere ahorrar.
class _GoalInputCard extends StatefulWidget {
  final SavingsState savings;
  const _GoalInputCard({required this.savings});

  @override
  State<_GoalInputCard> createState() => _GoalInputCardState();
}

class _GoalInputCardState extends State<_GoalInputCard> {
  final ctrl = TextEditingController();
  final focus = FocusNode();

  @override
  void dispose() {
    ctrl.dispose();
    focus.dispose();
    super.dispose();
  }

  int? get goal => parseGoal(ctrl.text);

  String? get error {
    final g = goal;
    if (g == null) return null;
    final c = widget.savings.currency;
    if (g < c.minGoal) {
      return tr(
        'La meta mínima es ${money(c.minGoal, c)}',
        'The minimum goal is ${money(c.minGoal, c)}',
      );
    }
    if (g > c.maxGoal) {
      return tr(
        'La meta máxima es ${moneyShort(c.maxGoal, c)}',
        'The maximum goal is ${moneyShort(c.maxGoal, c)}',
      );
    }
    return null;
  }

  bool get valid => goal != null && error == null;

  void submit() {
    if (!valid) return;
    focus.unfocus();
    _openWizard(context, widget.savings, goal!);
  }

  @override
  Widget build(BuildContext context) {
    final p = context.pal;
    final t = Theme.of(context).textTheme;
    final g = goal;
    final cur = widget.savings.currency;
    final quick = cur.quick;
    final big = t.displaySmall?.copyWith(fontSize: 28);
    return Container(
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(28),
        color: p.surface,
        border: Border.all(color: p.border),
      ),
      padding: const EdgeInsets.fromLTRB(20, 20, 20, 18),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Container(
                width: 38,
                height: 38,
                decoration: BoxDecoration(
                  color: p.accent.withValues(alpha: 0.2),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Icon(Icons.savings_rounded, color: p.accent, size: 21),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Text(
                  tr(
                    '¿Cuánto quieres ahorrar?',
                    'How much do you want to save?',
                  ),
                  style: t.titleLarge,
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          TextField(
            key: const ValueKey('meta'),
            controller: ctrl,
            focusNode: focus,
            keyboardType: TextInputType.number,
            inputFormatters: [ThousandsFormatter()],
            onChanged: (_) => setState(() {}),
            onSubmitted: (_) => submit(),
            style: big,
            cursorColor: p.accent,
            decoration: InputDecoration(
              hintText: fmtNum(cur.quick[2].toDouble(), dec: 0),
              hintStyle: big?.copyWith(color: p.faint),
              prefixIcon: Padding(
                padding: const EdgeInsets.only(left: 16, right: 6),
                child: Text(cur.symbol, style: big?.copyWith(color: p.muted)),
              ),
              prefixIconConstraints: const BoxConstraints(),
              filled: true,
              fillColor: p.bg.withValues(alpha: 0.45),
              contentPadding: const EdgeInsets.symmetric(
                horizontal: 16,
                vertical: 14,
              ),
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(16),
                borderSide: BorderSide.none,
              ),
              enabledBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(16),
                borderSide: BorderSide(color: p.border),
              ),
              focusedBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(16),
                borderSide: BorderSide(color: p.accent, width: 1.5),
              ),
            ),
          ),
          const SizedBox(height: 8),
          AnimatedSwitcher(
            duration: const Duration(milliseconds: 250),
            layoutBuilder: (cur, prev) => Stack(
              alignment: Alignment.centerLeft,
              children: [...prev, ?cur],
            ),
            child: Text(
              key: ValueKey(error ?? g ?? 0),
              error ??
                  (g == null
                      ? tr(
                          'Escribe cualquier cifra en ${cur.name.toLowerCase()} o toca una sugerencia.',
                          'Type any amount in ${cur.name} or tap a suggestion.',
                        )
                      : tr(
                          'Unos ${money(g / 12, cur)} al mes si lo ahorras en 1 año.',
                          'About ${money(g / 12, cur)} a month if you save it in 1 year.',
                        )),
              style: t.bodySmall?.copyWith(
                color: error != null ? p.warn : p.muted,
              ),
            ),
          ),
          const SizedBox(height: 12),
          SizedBox(
            height: 40,
            child: ListView.separated(
              scrollDirection: Axis.horizontal,
              itemCount: quick.length,
              separatorBuilder: (_, _) => const SizedBox(width: 8),
              itemBuilder: (_, i) => ChoiceChip(
                label: Text(goalLabel(quick[i], cur)),
                selected: g == quick[i],
                showCheckmark: false,
                onSelected: (_) => setState(() {
                  ctrl.text = fmtNum(quick[i].toDouble(), dec: 0);
                }),
              ),
            ),
          ),
          const SizedBox(height: 16),
          SizedBox(
            height: 52,
            child: FilledButton.icon(
              onPressed: valid ? submit : null,
              style: FilledButton.styleFrom(
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(16),
                ),
                textStyle: t.titleMedium,
              ),
              iconAlignment: IconAlignment.end,
              icon: const Icon(Icons.arrow_forward_rounded),
              label: Text(
                valid
                    ? tr(
                        'Armar mi plan de ${goalLabel(g!, cur)}',
                        'Build my ${goalLabel(g, cur)} plan',
                      )
                    : tr('Armar mi plan', 'Build my plan'),
                overflow: TextOverflow.ellipsis,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _GoalTile extends StatelessWidget {
  final int goal;
  final Currency currency;
  final double level;
  final int index;
  final VoidCallback onTap;
  const _GoalTile({
    required this.goal,
    required this.currency,
    required this.level,
    required this.index,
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
        colors: [p.surface, p.surface],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          Row(
            children: [
              Container(
                width: 32,
                height: 32,
                decoration: BoxDecoration(
                  color: c.withValues(alpha: 0.18),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Icon(Icons.savings_rounded, size: 18, color: c),
              ),
              const Spacer(),
              Icon(Icons.arrow_outward_rounded, size: 18, color: c),
            ],
          ),
          const SizedBox(height: 16),
          FittedBox(
            fit: BoxFit.scaleDown,
            alignment: Alignment.centerLeft,
            child: Text(moneyShort(goal, currency), style: t.headlineMedium),
          ),
          const SizedBox(height: 2),
          Text(
            tr(
              'Meta de ${money(goal, currency)}',
              'Goal of ${money(goal, currency)}',
            ),
            style: t.bodySmall,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
          const SizedBox(height: 12),
          GrowBar(
            value: 0.25 + 0.75 * level,
            color: c,
            index: index,
            height: 6,
          ),
          const SizedBox(height: 8),
          Text(
            tr(
              '${money(goal / 52, currency)} a la semana',
              '${money(goal / 52, currency)} a week',
            ),
            style: t.labelMedium,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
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
        ? (tr('¡Meta cumplida!', 'Goal reached!'), p.accent)
        : late > 0
        ? (
            late == 1
                ? tr('1 cuota atrasada', '1 late installment')
                : tr('$late cuotas atrasadas', '$late late installments'),
            p.warn,
          )
        : (tr('Vas al día', 'On track'), p.accent);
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
                  tr(
                    '${moneyShort(plan.saved, plan.currency)} de ${moneyShort(plan.goal, plan.currency)} · '
                        '${plan.paid.length} de ${plan.count} cuotas',
                    '${moneyShort(plan.saved, plan.currency)} of ${moneyShort(plan.goal, plan.currency)} · '
                        '${plan.paid.length} of ${plan.count} installments',
                  ),
                  style: t.bodySmall,
                ),
                const SizedBox(height: 8),
                Wrap(
                  spacing: 6,
                  runSpacing: 6,
                  children: [
                    _Chip(statusText, statusColor),
                    if (plan.mode == SplitMode.balanced)
                      _Chip(tr('Balanceado', 'Balanced'), p.info),
                    if (next != null && !plan.done)
                      _Chip(
                        '${tr('Próxima', 'Next')}: ${weekdayShort(next.date)} ${next.date.day} '
                        '${monthShort(next.date)} · ${money(next.amount, plan.currency)}',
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

/// Moneda en la que se ven y se crean las plantillas.
class _CurrencyPicker extends StatelessWidget {
  final SavingsState savings;
  const _CurrencyPicker({required this.savings});

  @override
  Widget build(BuildContext context) {
    final p = context.pal;
    return SizedBox(
      height: 40,
      child: ListView(
        scrollDirection: Axis.horizontal,
        physics: const BouncingScrollPhysics(),
        children: [
          for (final c in Currency.values)
            Padding(
              padding: const EdgeInsets.only(right: 8),
              child: Pressable(
                onTap: () => savings.setCurrency(c),
                child: Tooltip(
                  message: c.name,
                  child: GestureDetector(
                    onTap: () => savings.setCurrency(c),
                    child: AnimatedContainer(
                      key: ValueKey('moneda-${c.code}'),
                      duration: const Duration(milliseconds: 220),
                      padding: const EdgeInsets.symmetric(horizontal: 16),
                      alignment: Alignment.center,
                      decoration: BoxDecoration(
                        color: c == savings.currency ? p.accent : p.surface,
                        borderRadius: BorderRadius.circular(99),
                        border: Border.all(
                          color: c == savings.currency ? p.accent : p.border,
                        ),
                      ),
                      child: Text(
                        c.code,
                        style: TextStyle(
                          fontFamily: 'Inter',
                          fontSize: 13,
                          fontWeight: FontWeight.w500,
                          color: c == savings.currency ? Colors.white : p.text,
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}
