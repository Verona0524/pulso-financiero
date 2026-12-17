import 'package:material_ui/material_ui.dart';

import '../ui/format.dart';
import '../ui/kit.dart';
import '../ui/motion.dart';
import '../ui/theme.dart';
import 'plan.dart';
import 'savings_state.dart';
import 'widgets.dart';
import '../i18n.dart';

String _hhmm(int h, int m) {
  final h12 = h % 12 == 0 ? 12 : h % 12;
  return '$h12:${m.toString().padLeft(2, '0')} ${h < 12 ? tr('a. m.', 'a.m.') : tr('p. m.', 'p.m.')}';
}

/// "$33,4 mil", "$1,2 M": montos cortos para las casillas de la plantilla.

/// Detalle de una plantilla: progreso, próxima cuota, alarma y la plantilla
/// de casillas que se van llenando (o el calendario por meses).
class PlanScreen extends StatefulWidget {
  final SavingsState savings;
  final int planId;
  final bool justCreated;
  const PlanScreen({
    super.key,
    required this.savings,
    required this.planId,
    this.justCreated = false,
  });

  @override
  State<PlanScreen> createState() => _PlanScreenState();
}

class _PlanScreenState extends State<PlanScreen> {
  int view = 0; // 0 = plantilla, 1 = calendario

  Future<void> _delete(SavingsPlan plan) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        title: Text(tr('¿Eliminar plantilla?', 'Delete template?')),
        content: Text(
          tr(
            'Se borrará tu ${plan.title.toLowerCase()} con sus casillas '
                'marcadas y sus alarmas.',
            'Your ${plan.title.toLowerCase()} will be deleted with its checked '
                'boxes and alarms.',
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(c, false),
            child: Text(tr('Cancelar', 'Cancel')),
          ),
          TextButton(
            onPressed: () => Navigator.pop(c, true),
            child: Text(tr('Eliminar', 'Delete')),
          ),
        ],
      ),
    );
    if (ok != true || !mounted) return;
    Navigator.of(context).pop();
    await widget.savings.delete(plan);
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: widget.savings,
      builder: (context, _) {
        final plan = widget.savings.byId(widget.planId);
        if (plan == null) return const Scaffold();
        return _build(context, plan);
      },
    );
  }

  Widget _build(BuildContext context, SavingsPlan plan) {
    final p = context.pal;
    final t = Theme.of(context).textTheme;
    final s = widget.savings;
    final now = s.clock();
    final today = DateTime(now.year, now.month, now.day);
    final late = plan.overdue(now);
    final next = plan.next;
    final wide = MediaQuery.sizeOf(context).width >= 700;

    final header = <Widget>[
      if (widget.justCreated)
        Padding(
          padding: const EdgeInsets.only(bottom: 12),
          child: PCard(
            color: p.accent.withValues(alpha: 0.12),
            padding: const EdgeInsets.all(12),
            child: Row(
              children: [
                Icon(Icons.celebration_rounded, color: p.accent),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    tr(
                      '¡Plantilla creada! Marca cada casilla cuando hagas tu '
                          'aporte.',
                      'Template created! Check each box when you make your '
                          'deposit.',
                    ),
                    style: t.bodyMedium,
                  ),
                ),
              ],
            ),
          ),
        ),
      PCard(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [p.accent.withValues(alpha: 0.18), p.surface],
        ),
        child: Row(
          children: [
            ProgressRing(
              value: plan.progress,
              color: p.accent,
              size: 112,
              stroke: 11,
              center: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    '${(plan.progress * 100).floor()}%',
                    style: t.headlineMedium,
                  ),
                  Text('ahorrado', style: t.bodySmall),
                ],
              ),
            ),
            const SizedBox(width: 18),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('LLEVAS', style: t.labelSmall),
                  FittedBox(
                    fit: BoxFit.scaleDown,
                    alignment: Alignment.centerLeft,
                    child: CountUp(
                      plan.saved.toDouble(),
                      format: cop,
                      style: t.headlineMedium,
                    ),
                  ),
                  Text(
                    tr(
                      'de ${moneyShort(plan.goal, plan.currency)}',
                      'of ${moneyShort(plan.goal, plan.currency)}',
                    ),
                    style: t.bodySmall,
                  ),
                  const SizedBox(height: 10),
                  Text(
                    plan.done
                        ? tr('¡Cumpliste tu meta!', 'You reached your goal!')
                        : tr(
                            'Te faltan ${money(plan.goal - plan.saved, plan.currency)} · '
                                '${plan.count - plan.paid.length} cuotas',
                            '${money(plan.goal - plan.saved, plan.currency)} to go · '
                                '${plan.count - plan.paid.length} installments',
                          ),
                    style: t.bodySmall?.copyWith(color: p.text),
                  ),
                  Text(
                    '${plan.frequency.label} · ${termLabel(plan.months)} · '
                    '${plan.mode == SplitMode.balanced ? tr('balanceado · ', 'balanced · ') : ''}'
                    '${tr('hasta', 'until')} ${plan.endDate.day} ${monthShort(plan.endDate)} '
                    '${plan.endDate.year}',
                    style: t.bodySmall,
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
      const SizedBox(height: 12),
      if (!plan.done && next != null)
        PCard(
          child: Row(
            children: [
              Container(
                width: 44,
                height: 44,
                decoration: BoxDecoration(
                  color: (late.isNotEmpty ? p.warn : p.accent).withValues(
                    alpha: 0.15,
                  ),
                  borderRadius: BorderRadius.circular(14),
                ),
                child: Icon(
                  late.isNotEmpty
                      ? Icons.priority_high_rounded
                      : Icons.event_available_rounded,
                  color: late.isNotEmpty ? p.warn : p.accent,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      late.isEmpty
                          ? tr(
                              'Próxima cuota · ${relativeDays(next.date, now)}',
                              'Next installment · ${relativeDays(next.date, now)}',
                            )
                          : late.length == 1
                          ? tr(
                              'Tienes 1 cuota atrasada',
                              'You have 1 late installment',
                            )
                          : tr(
                              'Tienes ${late.length} cuotas atrasadas',
                              'You have ${late.length} late installments',
                            ),
                      style: t.labelMedium?.copyWith(
                        color: late.isEmpty ? p.muted : p.warn,
                      ),
                    ),
                    Text(
                      money(next.amount, plan.currency),
                      style: t.titleLarge,
                    ),
                    Text(
                      '${tr('Cuota', 'Installment')} ${next.index + 1} · '
                      '${cap(longDate(next.date))}',
                      style: t.bodySmall,
                    ),
                  ],
                ),
              ),
              FilledButton.tonal(
                onPressed: () => s.toggle(plan, next.index),
                child: Text(tr('Hecha', 'Done')),
              ),
            ],
          ),
        ),
      const SizedBox(height: 12),
      PCard(
        padding: const EdgeInsets.fromLTRB(16, 6, 8, 6),
        child: Column(
          children: [
            Row(
              children: [
                Icon(Icons.alarm_rounded, color: p.accent),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        tr('Alarma automática', 'Automatic alarm'),
                        style: t.titleSmall,
                      ),
                      Text(
                        plan.remindersOn
                            ? tr(
                                'El día de cada cuota a las '
                                    '${_hhmm(plan.hour, plan.minute)}',
                                'On each installment day at '
                                    '${_hhmm(plan.hour, plan.minute)}',
                              )
                            : tr('Apagada', 'Off'),
                        style: t.bodySmall,
                      ),
                    ],
                  ),
                ),
                if (plan.remindersOn)
                  TextButton(
                    onPressed: () async {
                      final r = await showTimePicker(
                        context: context,
                        initialTime: TimeOfDay(
                          hour: plan.hour,
                          minute: plan.minute,
                        ),
                      );
                      if (r != null) {
                        await s.setReminders(
                          plan,
                          hour: r.hour,
                          minute: r.minute,
                        );
                      }
                    },
                    child: Text(tr('Cambiar hora', 'Change time')),
                  ),
                Switch(
                  value: plan.remindersOn,
                  onChanged: (v) => s.setReminders(plan, on: v),
                ),
              ],
            ),
            if (plan.remindersOn && !s.notificationsAllowed)
              Padding(
                padding: const EdgeInsets.fromLTRB(0, 4, 8, 8),
                child: Text(
                  tr(
                    'Las notificaciones están desactivadas para Pulso '
                        'Financiero. Actívalas en los ajustes del teléfono para '
                        'recibir las alarmas.',
                    'Notifications are off for Pulso Financiero. Turn them on '
                        'in your device settings to get the alarms.',
                  ),
                  style: t.bodySmall?.copyWith(color: p.warn),
                ),
              ),
          ],
        ),
      ),
      const SizedBox(height: 20),
      Row(
        children: [
          Expanded(
            child: Text(
              view == 0 ? 'TU PLANTILLA' : 'CALENDARIO DE CUOTAS',
              style: t.labelSmall,
            ),
          ),
          SizedBox(
            width: 210,
            child: Segmented(
              labels: [
                tr('Plantilla', 'Template'),
                tr('Calendario', 'Calendar'),
              ],
              index: view,
              onChanged: (i) => setState(() => view = i),
            ),
          ),
        ],
      ),
      const SizedBox(height: 12),
    ];

    final Widget body = view == 0
        ? SliverGrid(
            gridDelegate: SliverGridDelegateWithMaxCrossAxisExtent(
              maxCrossAxisExtent: wide ? 96 : 84,
              mainAxisSpacing: 8,
              crossAxisSpacing: 8,
              childAspectRatio: 0.92,
            ),
            delegate: SliverChildBuilderDelegate((_, i) {
              final inst = plan.installments[i];
              return _Box(
                inst: inst,
                paid: plan.paid.contains(i),
                isToday: inst.date == today,
                overdue: inst.date.isBefore(today),
                onTap: () => s.toggle(plan, i),
              );
            }, childCount: plan.count),
          )
        : SliverList(
            delegate: SliverChildBuilderDelegate((_, i) {
              final inst = plan.installments[i];
              final prev = i == 0 ? null : plan.installments[i - 1];
              final newMonth =
                  prev == null ||
                  prev.date.month != inst.date.month ||
                  prev.date.year != inst.date.year;
              return Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  if (newMonth) _MonthHeader(plan: plan, month: inst.date),
                  _Row(
                    inst: inst,
                    paid: plan.paid.contains(i),
                    isToday: inst.date == today,
                    overdue: inst.date.isBefore(today),
                    onTap: () => s.toggle(plan, i),
                  ),
                ],
              );
            }, childCount: plan.count),
          );

    return Scaffold(
      appBar: AppBar(
        title: Text(plan.title),
        actions: [
          IconButton(
            tooltip: tr('Eliminar plantilla', 'Delete template'),
            icon: const Icon(Icons.delete_outline_rounded),
            onPressed: () => _delete(plan),
          ),
        ],
      ),
      body: SafeArea(
        bottom: false,
        child: ContentWidth(
          max: 900,
          child: CustomScrollView(
            slivers: [
              SliverPadding(
                padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
                sliver: SliverToBoxAdapter(child: Staggered(children: header)),
              ),
              SliverPadding(
                padding: const EdgeInsets.fromLTRB(16, 0, 16, 0),
                sliver: body,
              ),
              SliverToBoxAdapter(
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(24, 20, 24, 48),
                  child: Text(
                    tr(
                      'Toca una casilla para marcarla como hecha; tócala otra '
                          'vez para desmarcarla.',
                      'Tap a box to mark it done; tap it again to '
                          'uncheck it.',
                    ),
                    textAlign: TextAlign.center,
                    style: t.bodySmall?.copyWith(color: p.faint),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Casilla de la plantilla: número, monto y fecha. Se "llena" al marcarla.
class _Box extends StatelessWidget {
  final Installment inst;
  final bool paid, isToday, overdue;
  final VoidCallback onTap;
  const _Box({
    required this.inst,
    required this.paid,
    required this.isToday,
    required this.overdue,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final p = context.pal;
    final fg = paid ? const Color(0xFF04140D) : p.text;
    final border = paid
        ? p.accent
        : isToday
        ? p.accent
        : overdue
        ? p.warn.withValues(alpha: 0.7)
        : p.border;
    return Semantics(
      button: true,
      checked: paid,
      label: tr(
        'Cuota ${inst.index + 1}, ${money(inst.amount, inst.currency)}, ${longDate(inst.date)}',
        'Installment ${inst.index + 1}, ${money(inst.amount, inst.currency)}, ${longDate(inst.date)}',
      ),
      child: GestureDetector(
        onTap: onTap,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 260),
          curve: Curves.easeOutCubic,
          padding: const EdgeInsets.fromLTRB(6, 6, 6, 6),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(14),
            color: paid ? p.accent : p.surface,
            gradient: paid
                ? LinearGradient(
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                    colors: [p.accent, Color.lerp(p.accent, p.info, 0.45)!],
                  )
                : null,
            border: Border.all(color: border, width: isToday ? 1.6 : 1),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  Text(
                    '${inst.index + 1}',
                    style: TextStyle(
                      fontFamily: 'Inter',
                      fontSize: 10,
                      fontWeight: FontWeight.w600,
                      color: paid ? fg.withValues(alpha: 0.7) : p.faint,
                    ),
                  ),
                  const Spacer(),
                  AnimatedScale(
                    scale: paid ? 1 : 0,
                    duration: const Duration(milliseconds: 260),
                    curve: Curves.easeOutBack,
                    child: Icon(Icons.check_rounded, size: 14, color: fg),
                  ),
                ],
              ),
              const Spacer(),
              FittedBox(
                fit: BoxFit.scaleDown,
                child: Text(
                  moneyCompact(inst.amount, inst.currency),
                  style: TextStyle(
                    fontFamily: 'Inter',
                    fontSize: 13,
                    fontWeight: FontWeight.w700,
                    color: fg,
                  ),
                ),
              ),
              const SizedBox(height: 2),
              Text(
                '${inst.date.day} ${monthShort(inst.date)}',
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontFamily: 'Inter',
                  fontSize: 10.5,
                  fontWeight: FontWeight.w500,
                  color: paid
                      ? fg.withValues(alpha: 0.75)
                      : overdue
                      ? p.warn
                      : p.muted,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _MonthHeader extends StatelessWidget {
  final SavingsPlan plan;
  final DateTime month;
  const _MonthHeader({required this.plan, required this.month});

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    final items = plan.installments.where(
      (i) => i.date.year == month.year && i.date.month == month.month,
    );
    final total = items.fold(0, (a, i) => a + i.amount);
    final done = items.where((i) => plan.paid.contains(i.index)).length;
    return Padding(
      padding: const EdgeInsets.fromLTRB(4, 14, 4, 6),
      child: Row(
        children: [
          Expanded(child: Text(cap(monthYear(month)), style: t.titleMedium)),
          Text(
            '$done/${items.length} · ${moneyShort(total, plan.currency)}',
            style: t.labelMedium,
          ),
        ],
      ),
    );
  }
}

class _Row extends StatelessWidget {
  final Installment inst;
  final bool paid, isToday, overdue;
  final VoidCallback onTap;
  const _Row({
    required this.inst,
    required this.paid,
    required this.isToday,
    required this.overdue,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final p = context.pal;
    final t = Theme.of(context).textTheme;
    final (tag, tagColor) = paid
        ? (tr(tr('Hecha', 'Done'), 'Done'), p.accent)
        : isToday
        ? (tr('Hoy', 'Today'), p.info)
        : overdue
        ? (tr('Atrasada', 'Late'), p.warn)
        : (null, p.muted);
    return InkWell(
      borderRadius: BorderRadius.circular(12),
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 4),
        child: Row(
          children: [
            Checkbox(value: paid, onChanged: (_) => onTap()),
            const SizedBox(width: 4),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    '${cap(weekdayShort(inst.date))} ${inst.date.day} '
                    '${monthShort(inst.date)}',
                    style: t.titleSmall?.copyWith(
                      decoration: paid ? TextDecoration.lineThrough : null,
                      color: paid ? p.muted : p.text,
                    ),
                  ),
                  Text(
                    tr(
                      'Cuota ${inst.index + 1}',
                      'Installment ${inst.index + 1}',
                    ),
                    style: t.bodySmall,
                  ),
                ],
              ),
            ),
            if (tag != null)
              Container(
                margin: const EdgeInsets.only(right: 10),
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                decoration: BoxDecoration(
                  color: tagColor.withValues(alpha: 0.13),
                  borderRadius: BorderRadius.circular(99),
                ),
                child: Text(
                  tag,
                  style: TextStyle(
                    fontFamily: 'Inter',
                    fontSize: 11,
                    fontWeight: FontWeight.w600,
                    color: tagColor,
                  ),
                ),
              ),
            Text(money(inst.amount, inst.currency), style: t.titleSmall),
          ],
        ),
      ),
    );
  }
}
