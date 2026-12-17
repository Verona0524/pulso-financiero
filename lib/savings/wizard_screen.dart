import 'package:material_ui/material_ui.dart';

import '../ui/format.dart';
import '../ui/kit.dart';
import '../ui/motion.dart';
import '../ui/theme.dart';
import 'plan.dart';
import 'plan_screen.dart';
import 'savings_state.dart';
import 'widgets.dart';

const _weekdays = [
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
  return '$h12:${m.toString().padLeft(2, '0')} ${am ? 'a. m.' : 'p. m.'}';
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
        title: Text('Meta de ${goalLabel(widget.goal)}'),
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
                    'PASO ${step + 1} DE ${pages.length}',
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
                          ? 'Crear mi plantilla'
                          : 'Siguiente',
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
      '¿En qué plazo quieres ahorrar tu meta de ${goalLabel(widget.goal)}?',
      'Puedes elegir de 1 a 12 meses, o 2 años como máximo.',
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
                hint: '${cop(widget.goal / m)}/mes',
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
          'El valor por mes es aproximado; en el siguiente paso eliges cada '
          'cuánto aportas.',
          style: t.bodySmall?.copyWith(color: p.faint),
        ),
      ],
    );
  }

  Widget _freqStep(BuildContext context) {
    return _question(
      context,
      '¿Cada cuánto quieres ahorrar?',
      'Ahorrar ${cop(widget.goal)} en ${termLabel(months!)}:',
      [
        for (final f in Frequency.values)
          Padding(
            padding: const EdgeInsets.only(bottom: 10),
            child: () {
              final n = scheduleDates(start, months!, f).length;
              final amt = splitAmounts(widget.goal, n).last;
              final ok = _fits(f);
              return ChoiceTile(
                title: f.label,
                subtitle: !ok
                    ? 'Cuotas de menos de ${cop(minInstallment)}'
                    : n == 1
                    ? '1 cuota'
                    : '$n cuotas',
                enabled: ok,
                trailing: cop(amt),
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
      widget.goal / scheduleDates(start, months!, f).length >= minInstallment;

  Widget _modeStep(BuildContext context) {
    final t = Theme.of(context).textTheme;
    final p = context.pal;
    final n = scheduleDates(start, months!, freq!).length;
    return _question(
      context,
      '¿Cómo quieres tus cuotas?',
      '$n ${n == 1 ? 'cuota' : 'cuotas'} ${freq!.every} para llegar a '
          '${cop(widget.goal)}.',
      [
        for (final m in SplitMode.values)
          Padding(
            padding: const EdgeInsets.only(bottom: 12),
            child: ModeCard(
              mode: m,
              amounts: splitAmounts(widget.goal, n, m),
              selected: mode == m,
              onTap: () => pickAndNext(() => mode = m),
            ),
          ),
        if (n < 3)
          Text(
            'Con menos de 3 cuotas el modo balanceado alterna solo entre '
            'una alta y una baja.',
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
      ('Hoy', today),
      ('Mañana', tomorrow),
      (
        'El próximo lunes',
        nextWeekday(DateTime.monday)
            .add(Duration(days: today.weekday == DateTime.monday ? 7 : 0)),
      ),
      ('El 1.° del mes', DateTime(today.year, today.month + 1, 1)),
    ];
    final customStart = !weekly && !presets.any((x) => x.$2 == start);

    return _question(
      context,
      weekly ? '¿Qué día de la semana ahorras?' : '¿Cuándo empiezas?',
      weekly
          ? 'Tu cuota caerá ese día todas las semanas.'
          : 'La primera cuota será ese día.',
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
                label: Text(customStart ? _shortDate(start) : 'Otra fecha'),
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
          'Primera cuota: ${cap(longDate(start))} de ${start.year}',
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
                        Text('Alarma automática', style: t.titleSmall),
                        Text(
                          'Te avisamos el día de cada cuota.',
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
                  title: Text('Hora del aviso', style: t.bodyMedium),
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
      start: start,
    );
    final balanced = mode == SplitMode.balanced;
    final first = plan.installments.take(6).toList();
    final firstAmt = plan.installments.first.amount;
    return _question(context, 'Así queda tu plantilla', null, [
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
                  ? '1 cuota única'
                  : '${plan.count} cuotas ${freq!.plural}'
                        '${balanced ? ' · balanceadas' : ''}',
              style: t.labelMedium,
            ),
            const SizedBox(height: 4),
            FittedBox(
              fit: BoxFit.scaleDown,
              alignment: Alignment.centerLeft,
              child: CountUp(
                (balanced ? plan.maxAmount : plan.amount).toDouble(),
                format: (v) => balanced && plan.minAmount != plan.maxAmount
                    ? '${cop(plan.minAmount)} – ${cop(v)}'
                    : cop(v),
                style: t.displaySmall,
              ),
            ),
            if (balanced && plan.count > 2)
              Text(
                'Se repite: una alta, una baja y una intermedia.',
                style: t.bodySmall,
              )
            else if (!balanced && firstAmt != plan.amount)
              Text(
                'Las primeras cuotas son de ${cop(firstAmt)} para que la '
                'suma dé exacta.',
                style: t.bodySmall,
              ),
            const SizedBox(height: 14),
            _kv(t, 'Meta', cop(plan.goal)),
            _kv(t, 'Plazo', termLabel(plan.months)),
            _kv(t, 'Frecuencia', freq!.label),
            _kv(t, 'Cuotas', mode!.label),
            _kv(t, 'Primera cuota', _shortDate(plan.start)),
            _kv(t, 'Última cuota', _shortDate(plan.endDate)),
            _kv(
              t,
              'Alarma',
              reminders ? 'Sí, a las ${_hhmm(hour, minute)}' : 'No',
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
                    const ['Alta', 'Baja', 'Media'][i.index % 3],
                    style: t.labelMedium?.copyWith(
                      color: [p.accent, p.info, p.muted][i.index % 3],
                    ),
                  ),
                ),
              Text(cop(i.amount), style: t.titleSmall),
            ],
          ),
        ),
      if (plan.count > first.length)
        Padding(
          padding: const EdgeInsets.only(top: 6),
          child: Text(
            'y ${plan.count - first.length} más…',
            style: t.bodySmall,
          ),
        ),
    ]);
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
