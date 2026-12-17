import 'package:material_ui/material_ui.dart';

import '../ui/format.dart';
import '../ui/kit.dart';
import '../ui/motion.dart';
import '../ui/theme.dart';
import 'plan.dart';
import 'plan_screen.dart';
import 'savings_state.dart';
import 'widgets.dart';
import '../i18n.dart';

List<String> get _weekdays => isEn
    ? const [
        'Monday',
        'Tuesday',
        'Wednesday',
        'Thursday',
        'Friday',
        'Saturday',
        'Sunday',
      ]
    : const [
        'Lunes',
        'Martes',
        'Miércoles',
        'Jueves',
        'Viernes',
        'Sábado',
        'Domingo',
      ];

String _hhmm(int h, int m) {
  final am = h < 12;
  final h12 = h % 12 == 0 ? 12 : h % 12;
  return '$h12:${m.toString().padLeft(2, '0')} ${am ? tr('a. m.', 'a.m.') : tr('p. m.', 'p.m.')}';
}

String _shortDate(DateTime d) =>
    '${weekdayShort(d)} ${d.day} ${monthShort(d)} ${d.year}';

/// Asistente por preguntas: plazo → frecuencia → inicio y alarma → resumen.
class WizardScreen extends StatefulWidget {
  final SavingsState savings;
  final int goal;
  const WizardScreen({super.key, required this.savings, required this.goal});

  @override
  State<WizardScreen> createState() => _WizardScreenState();
}

class _WizardScreenState extends State<WizardScreen> {
  /// Moneda de la plantilla que se está armando.
  late final Currency cur = widget.savings.currency;
  int step = 0;
  int? months;
  Frequency? freq;
  SplitMode? mode;
  late DateTime start;
  bool reminders = true;
  int hour = 8, minute = 0;
  bool saving = false;
  bool forward = true;

  @override
  void initState() {
    super.initState();
    final n = widget.savings.clock();
    start = DateTime(n.year, n.month, n.day);
  }

  DateTime get today {
    final n = widget.savings.clock();
    return DateTime(n.year, n.month, n.day);
  }

  bool get canNext => switch (step) {
    0 => months != null,
    1 => freq != null,
    2 => mode != null,
    _ => true,
  };

  void go(int s) => setState(() {
    forward = s > step;
    step = s;
  });

  void pickAndNext(VoidCallback set) {
    setState(set);
    Future.delayed(const Duration(milliseconds: 260), () {
      if (mounted) go(step + 1);
    });
  }

  Future<void> create() async {
    setState(() => saving = true);
    final plan = await widget.savings.create(
      currency: cur,
      goal: widget.goal,
      months: months!,
      frequency: freq!,
      mode: mode!,
      start: start,
      reminders: reminders,
      hour: hour,
      minute: minute,
    );
    if (!mounted) return;
    Navigator.of(context).pushReplacement(
      SmoothRoute<void>(
        builder: (_) => PlanScreen(
          savings: widget.savings,
          planId: plan.id,
          justCreated: true,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final p = context.pal;
    final t = Theme.of(context).textTheme;
    final pages = [_termStep, _freqStep, _modeStep, _startStep, _summaryStep];
    return Scaffold(
      appBar: AppBar(
        leading: IconButton(
          icon: const Icon(Icons.arrow_back_rounded),
          onPressed: () =>
              step == 0 ? Navigator.of(context).pop() : go(step - 1),
        ),
        title: Text(
          tr(
            'Meta de ${goalLabel(widget.goal, cur)}',
            'Goal of ${goalLabel(widget.goal, cur)}',
          ),
        ),
      ),
      body: SafeArea(
        child: ContentWidth(
          max: 640,
          child: Column(
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 4, 20, 8),
                child: Row(
                  children: [
                    for (var i = 0; i < pages.length; i++)
                      Expanded(
                        child: AnimatedContainer(
                          duration: const Duration(milliseconds: 300),
                          height: 4,
                          margin: const EdgeInsets.symmetric(horizontal: 3),
                          decoration: BoxDecoration(
                            color: i <= step ? p.accent : p.border,
                            borderRadius: BorderRadius.circular(9),
                          ),
                        ),
                      ),
                  ],
                ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(24, 6, 24, 0),
                child: Align(
                  alignment: Alignment.centerLeft,
                  child: Text(
                    tr(
                      'PASO ${step + 1} DE ${pages.length}',
                      'STEP ${step + 1} OF ${pages.length}',
                    ),
                    style: t.labelSmall,
                  ),
                ),
              ),
              Expanded(
                child: AnimatedSwitcher(
                  duration: const Duration(milliseconds: 320),
                  switchInCurve: Curves.easeOutCubic,
                  switchOutCurve: Curves.easeInCubic,
                  transitionBuilder: (child, a) {
                    final incoming = child.key == ValueKey(step);
                    final dx = (incoming == forward) ? 0.15 : -0.15;
                    return FadeTransition(
                      opacity: a,
                      child: SlideTransition(
                        position: Tween(
                          begin: Offset(dx, 0),
                          end: Offset.zero,
                        ).animate(a),
                        child: child,
                      ),
                    );
                  },
                  child: KeyedSubtree(
                    key: ValueKey(step),
                    child: pages[step](context),
                  ),
                ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 8, 20, 16),
                child: SizedBox(
                  width: double.infinity,
                  height: 52,
                  child: FilledButton(
                    onPressed: !canNext || saving
                        ? null
                        : step == pages.length - 1
                        ? create
                        : () => go(step + 1),
                    style: FilledButton.styleFrom(
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(16),
                      ),
                      textStyle: t.titleMedium,
                    ),
                    child: Text(
                      step == pages.length - 1
                          ? tr('Crear mi plantilla', 'Create my template')
                          : tr('Siguiente', 'Next'),
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _question(
    BuildContext context,
    String q,
    String? hint,
    List<Widget> children,
  ) {
    final t = Theme.of(context).textTheme;
    final p = context.pal;
    return ListView(
      padding: const EdgeInsets.fromLTRB(20, 10, 20, 16),
      children: [
        Text(q, style: t.headlineSmall),
        if (hint != null) ...[
          const SizedBox(height: 6),
          Text(hint, style: t.bodyMedium?.copyWith(color: p.muted)),
        ],
        const SizedBox(height: 18),
        Staggered(step: const Duration(milliseconds: 30), children: children),
      ],
    );
  }

  Widget _termStep(BuildContext context) {
    final p = context.pal;
    final t = Theme.of(context).textTheme;
    return _question(
      context,
      tr(
        '¿En qué plazo quieres ahorrar tu meta de ${goalLabel(widget.goal, cur)}?',
        'How long do you want to save for your ${goalLabel(widget.goal, cur)} goal?',
      ),
      tr(
        'Puedes elegir de 1 a 12 meses, o 2 años como máximo.',
        'Choose 1 to 12 months, or 2 years at most.',
      ),
      [
        GridView(
          gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
            crossAxisCount: 3,
            mainAxisSpacing: 10,
            crossAxisSpacing: 10,
            mainAxisExtent: 64,
          ),
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          children: [
            for (final m in savingsTerms)
              _TermChip(
                label: termLabel(m),
                hint: tr(
                  '${money(widget.goal / m, cur)}/mes',
                  '${money(widget.goal / m, cur)}/mo',
                ),
                selected: months == m,
                onTap: () => pickAndNext(() {
                  months = m;
                  if (freq != null && !_fits(freq!)) freq = null;
                }),
              ),
          ],
        ),
        const SizedBox(height: 14),
        Text(
          tr(
            'El valor por mes es aproximado; en el siguiente paso eliges cada '
                'cuánto aportas.',
            'The monthly amount is approximate; next you choose how often '
                'you save.',
          ),
          style: t.bodySmall?.copyWith(color: p.faint),
        ),
      ],
    );
  }

  Widget _freqStep(BuildContext context) {
    return _question(
      context,
      tr('¿Cada cuánto quieres ahorrar?', 'How often do you want to save?'),
      tr(
        'Ahorrar ${moneyShort(widget.goal, cur)} en ${termLabel(months!)}:',
        'Save ${moneyShort(widget.goal, cur)} in ${termLabel(months!)}:',
      ),
      [
        for (final f in Frequency.values)
          Padding(
            padding: const EdgeInsets.only(bottom: 10),
            child: () {
              final n = scheduleDates(start, months!, f).length;
              final amt = splitAmounts(
                widget.goal,
                n,
                SplitMode.equal,
                cur.unit,
              ).last;
              final ok = _fits(f);
              return ChoiceTile(
                title: f.label,
                subtitle: !ok
                    ? tr(
                        'Cuotas de menos de ${money(cur.minInstallment, cur)}',
                        'Installments under ${money(cur.minInstallment, cur)}',
                      )
                    : n == 1
                    ? tr('1 cuota', '1 installment')
                    : tr('$n cuotas', '$n installments'),
                enabled: ok,
                trailing: money(amt, cur),
                icon: switch (f) {
                  Frequency.daily => Icons.today_rounded,
                  Frequency.every2 || Frequency.every3 => Icons.repeat_rounded,
                  Frequency.weekly => Icons.view_week_rounded,
                  Frequency.biweekly => Icons.date_range_rounded,
                  Frequency.monthly => Icons.calendar_month_rounded,
                },
                selected: freq == f,
                onTap: () => pickAndNext(() => freq = f),
              );
            }(),
          ),
      ],
    );
  }

  /// Una frecuencia sirve si cada cuota queda de al menos [minInstallment].
  bool _fits(Frequency f) =>
      widget.goal / scheduleDates(start, months!, f).length >=
      cur.minInstallment;

  Widget _modeStep(BuildContext context) {
    final t = Theme.of(context).textTheme;
    final p = context.pal;
    final n = scheduleDates(start, months!, freq!).length;
    return _question(
      context,
      tr('¿Cómo quieres tus cuotas?', 'How do you want your installments?'),
      tr(
        '$n ${n == 1 ? 'cuota' : 'cuotas'} ${freq!.every} para llegar a '
            '${moneyShort(widget.goal, cur)}.',
        '$n ${n == 1 ? 'installment' : 'installments'} ${freq!.every} to reach '
            '${moneyShort(widget.goal, cur)}.',
      ),
      [
        for (final m in SplitMode.values)
          Padding(
            padding: const EdgeInsets.only(bottom: 12),
            child: ModeCard(
              mode: m,
              amounts: splitAmounts(widget.goal, n, m, cur.unit),
              currency: cur,
              selected: mode == m,
              onTap: () => pickAndNext(() => mode = m),
            ),
          ),
        if (n < 3)
          Text(
            tr(
              'Con menos de 3 cuotas el modo balanceado alterna solo entre '
                  'una alta y una baja.',
              'With fewer than 3 installments, balanced mode only alternates '
                  'between a high and a low one.',
            ),
            style: t.bodySmall?.copyWith(color: p.faint),
          ),
      ],
    );
  }

  Widget _startStep(BuildContext context) {
    final p = context.pal;
    final t = Theme.of(context).textTheme;
    final weekly = freq == Frequency.weekly;
    DateTime nextWeekday(int wd) =>
        today.add(Duration(days: (wd - today.weekday + 7) % 7));
    final tomorrow = today.add(const Duration(days: 1));
    final presets = <(String, DateTime)>[
      (tr('Hoy', 'Today'), today),
      (tr('Mañana', 'Tomorrow'), tomorrow),
      (
        tr('El próximo lunes', 'Next Monday'),
        nextWeekday(DateTime.monday)
            .add(Duration(days: today.weekday == DateTime.monday ? 7 : 0)),
      ),
      (
        tr('El 1.° del mes', 'The 1st of the month'),
        DateTime(today.year, today.month + 1, 1),
      ),
    ];
    final customStart = !weekly && !presets.any((x) => x.$2 == start);

    return _question(
      context,
      weekly
          ? tr(
              '¿Qué día de la semana ahorras?',
              'Which day of the week do you save?',
            )
          : tr('¿Cuándo empiezas?', 'When do you start?'),
      weekly
          ? tr(
              'Tu cuota caerá ese día todas las semanas.',
              'Your installment will fall on that day every week.',
            )
          : tr(
              'La primera cuota será ese día.',
              'The first installment will be on that day.',
            ),
      [
        if (weekly)
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (var wd = 1; wd <= 7; wd++)
                ChoiceChip(
                  label: Text(_weekdays[wd - 1]),
                  selected: start.weekday == wd,
                  onSelected: (_) => setState(() => start = nextWeekday(wd)),
                ),
            ],
          )
        else
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final (label, d) in presets)
                ChoiceChip(
                  label: Text(label),
                  selected: start == d,
                  onSelected: (_) => setState(() => start = d),
                ),
              ChoiceChip(
                label: Text(
                  customStart
                      ? _shortDate(start)
                      : tr('Otra fecha', 'Another date'),
                ),
                selected: customStart,
                avatar: const Icon(Icons.edit_calendar_rounded, size: 16),
                onSelected: (_) async {
                  final d = await showDatePicker(
                    context: context,
                    initialDate: start,
                    firstDate: today,
                    lastDate: today.add(const Duration(days: 366)),
                  );
                  if (d != null) setState(() => start = d);
                },
              ),
            ],
          ),
        const SizedBox(height: 10),
        Text(
          tr(
            'Primera cuota: ${cap(longDate(start))} de ${start.year}',
            'First installment: ${cap(longDate(start))}, ${start.year}',
          ),
          style: t.bodySmall,
        ),
        const SizedBox(height: 22),
        PCard(
          padding: const EdgeInsets.fromLTRB(16, 8, 8, 8),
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
                          tr(
                            'Te avisamos el día de cada cuota.',
                            'We\'ll remind you on each installment day.',
                          ),
                          style: t.bodySmall,
                        ),
                      ],
                    ),
                  ),
                  Switch(
                    value: reminders,
                    onChanged: (v) => setState(() => reminders = v),
                  ),
                ],
              ),
              if (reminders)
                ListTile(
                  contentPadding: const EdgeInsets.only(left: 36, right: 8),
                  title: Text(
                    tr('Hora del aviso', 'Reminder time'),
                    style: t.bodyMedium,
                  ),
                  trailing: Text(
                    _hhmm(hour, minute),
                    style: t.titleSmall?.copyWith(color: p.accent),
                  ),
                  onTap: () async {
                    final r = await showTimePicker(
                      context: context,
                      initialTime: TimeOfDay(hour: hour, minute: minute),
                    );
                    if (r != null) {
                      setState(() {
                        hour = r.hour;
                        minute = r.minute;
                      });
                    }
                  },
                ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _summaryStep(BuildContext context) {
    final p = context.pal;
    final t = Theme.of(context).textTheme;
    final plan = SavingsPlan(
      id: 0,
      goal: widget.goal,
      months: months!,
      frequency: freq!,
      mode: mode!,
      currency: cur,
      start: start,
    );
    final balanced = mode == SplitMode.balanced;
    final first = plan.installments.take(6).toList();
    final firstAmt = plan.installments.first.amount;
    return _question(
      context,
      tr('Así queda tu plantilla', 'Here\'s your template'),
      null,
      [
        PCard(
          gradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [p.accent.withValues(alpha: 0.22), p.surface],
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                plan.count == 1
                    ? tr('1 cuota única', '1 single installment')
                    : tr(
                        '${plan.count} cuotas ${freq!.plural}'
                            '${balanced ? ' · balanceadas' : ''}',
                        '${plan.count} ${freq!.plural} installments'
                            '${balanced ? ' · balanced' : ''}',
                      ),
                style: t.labelMedium,
              ),
              const SizedBox(height: 4),
              FittedBox(
                fit: BoxFit.scaleDown,
                alignment: Alignment.centerLeft,
                child: CountUp(
                  (balanced ? plan.maxAmount : plan.amount).toDouble(),
                  format: (v) => balanced && plan.minAmount != plan.maxAmount
                      ? '${money(plan.minAmount, cur)} – ${money(v, cur)}'
                      : money(v, cur),
                  style: t.displaySmall,
                ),
              ),
              if (balanced && plan.count > 2)
                Text(
                  tr(
                    'Se repite: una alta, una baja y una intermedia.',
                    'It repeats: one high, one low and one in between.',
                  ),
                  style: t.bodySmall,
                )
              else if (!balanced && firstAmt != plan.amount)
                Text(
                  tr(
                    'Las primeras cuotas son de ${money(firstAmt, cur)} para que la '
                        'suma dé exacta.',
                    'The first installments are ${money(firstAmt, cur)} so the '
                        'total adds up exactly.',
                  ),
                  style: t.bodySmall,
                ),
              const SizedBox(height: 14),
              _kv(t, tr('Meta', 'Goal'), moneyShort(plan.goal, cur)),
              _kv(t, tr('Plazo', 'Term'), termLabel(plan.months)),
              _kv(t, tr('Frecuencia', 'Frequency'), freq!.label),
              _kv(t, tr('Cuotas', 'Installments'), mode!.label),
              _kv(
                t,
                tr('Primera cuota', 'First installment'),
                _shortDate(plan.start),
              ),
              _kv(
                t,
                tr('Última cuota', 'Last installment'),
                _shortDate(plan.endDate),
              ),
              _kv(
                t,
                tr('Alarma', 'Alarm'),
                reminders
                    ? tr(
                        'Sí, a las ${_hhmm(hour, minute)}',
                        'Yes, at ${_hhmm(hour, minute)}',
                      )
                    : 'No',
              ),
            ],
          ),
        ),
        const SizedBox(height: 18),
        Text('PRIMERAS CUOTAS', style: t.labelSmall),
        const SizedBox(height: 8),
        for (final i in first)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 6),
            child: Row(
              children: [
                Container(
                  width: 28,
                  height: 28,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    border: Border.all(color: p.border),
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Text('${i.index + 1}', style: t.labelMedium),
                ),
                const SizedBox(width: 12),
                Expanded(child: Text(_shortDate(i.date), style: t.bodyMedium)),
                if (balanced && plan.count > 2)
                  Padding(
                    padding: const EdgeInsets.only(right: 10),
                    child: Text(
                      (isEn
                          ? const ['High', 'Low', 'Mid']
                          : const ['Alta', 'Baja', 'Media'])[i.index % 3],
                      style: t.labelMedium?.copyWith(
                        color: [p.accent, p.info, p.muted][i.index % 3],
                      ),
                    ),
                  ),
                Text(money(i.amount, cur), style: t.titleSmall),
              ],
            ),
          ),
        if (plan.count > first.length)
          Padding(
            padding: const EdgeInsets.only(top: 6),
            child: Text(
              tr(
                'y ${plan.count - first.length} más…',
                'and ${plan.count - first.length} more…',
              ),
              style: t.bodySmall,
            ),
          ),
      ],
    );
  }

  Widget _kv(TextTheme t, String k, String v) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 3),
    child: Row(
      children: [
        Expanded(child: Text(k, style: t.bodySmall)),
        Text(v, style: t.titleSmall),
      ],
    ),
  );
}

class _TermChip extends StatelessWidget {
  final String label;
  final String hint;
  final bool selected;
  final VoidCallback onTap;
  const _TermChip({
    required this.label,
    required this.hint,
    required this.selected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final p = context.pal;
    final t = Theme.of(context).textTheme;
    final r = BorderRadius.circular(16);
    return AnimatedContainer(
      duration: const Duration(milliseconds: 220),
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
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Text(
                  label,
                  style: t.titleSmall?.copyWith(
                    color: selected ? p.accent : p.text,
                  ),
                ),
                const SizedBox(height: 2),
                FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Text(hint, style: t.bodySmall),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
