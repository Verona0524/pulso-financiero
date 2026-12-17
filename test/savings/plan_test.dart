import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:pulso_financiero/savings/plan.dart';
import 'package:pulso_financiero/savings/reminders.dart';
import 'package:pulso_financiero/savings/savings_state.dart';

void main() {
  test('1 millón en 1 mes, semanal: 5 cuotas de 200.000', () {
    final p = SavingsPlan(
      id: 1,
      goal: 1000000,
      months: 1,
      frequency: Frequency.weekly,
      start: DateTime(2026, 12, 16),
    );
    expect(p.count, 5);
    expect([for (final i in p.installments) i.date.day], [16, 23, 30, 6, 13]);
    expect(p.installments.every((i) => i.amount == 200000), isTrue);
  });

  test('las cuotas siempre suman la meta exacta', () {
    for (final g in savingsGoals) {
      for (final m in savingsTerms) {
        for (final f in Frequency.values) {
          final p = SavingsPlan(
            id: 1,
            goal: g,
            months: m,
            frequency: f,
            start: DateTime(2026, 1, 31),
          );
          expect(p.count, greaterThan(0));
          final sum = p.installments.fold(0, (a, i) => a + i.amount);
          expect(sum, g, reason: '$g $m $f');
          final amts = p.installments.map((i) => i.amount).toSet();
          expect(amts.length, lessThanOrEqualTo(2));
          expect(
            p.installments.last.date.isBefore(addMonths(p.start, m)),
            isTrue,
          );
        }
      }
    }
  });

  test('frecuencias: número de cuotas en 1 mes desde el 1 de enero', () {
    int n(Frequency f) => scheduleDates(DateTime(2027, 1, 1), 1, f).length;
    expect(n(Frequency.daily), 31);
    expect(n(Frequency.every2), 16);
    expect(n(Frequency.every3), 11);
    expect(n(Frequency.weekly), 5);
    expect(n(Frequency.biweekly), 3); // 1, 16 y 31 de enero
    expect(n(Frequency.monthly), 1);
  });

  test('mensual respeta el fin de mes', () {
    final d = scheduleDates(DateTime(2027, 1, 31), 3, Frequency.monthly);
    expect(d, [
      DateTime(2027, 1, 31),
      DateTime(2027, 2, 28),
      DateTime(2027, 3, 31),
    ]);
  });

  test('2 años diario = 731 cuotas (2028 es bisiesto)', () {
    final p = SavingsPlan(
      id: 1,
      goal: 20000000,
      months: 24,
      frequency: Frequency.daily,
      start: DateTime(2027, 1, 1),
    );
    expect(p.count, 731);
  });

  test('recordatorios: solo futuras, sin marcar y máximo 60', () {
    final a = SavingsPlan(
      id: 1,
      goal: 1000000,
      months: 3,
      frequency: Frequency.daily,
      start: DateTime(2026, 12, 15),
      hour: 9,
    )..paid.addAll({0, 2});
    final b = SavingsPlan(
      id: 2,
      goal: 1000000,
      months: 1,
      frequency: Frequency.weekly,
      start: DateTime(2026, 12, 16),
      remindersOn: false,
    );
    final r = upcomingReminders([a, b], DateTime(2026, 12, 16, 8));
    expect(r.length, 60);
    expect(r.first.at, DateTime(2026, 12, 16, 9));
    expect(r.any((x) => x.installment.index == 2), isFalse);
    expect(r.every((x) => x.plan.id == 1), isTrue);
    expect(r.first.body, contains('\$11.200'));
  });

  test('el estado guarda, recupera y reprograma alarmas', () async {
    SharedPreferences.setMockInitialValues({});
    final sched = NoopScheduler();
    final now = DateTime(2026, 12, 16, 7);
    final s = SavingsState(scheduler: sched, clock: () => now);
    await s.init();
    final p = await s.create(
      goal: 1000000,
      months: 1,
      frequency: Frequency.weekly,
      start: DateTime(2026, 12, 16),
    );
    expect(sched.last.length, 5);
    await s.toggle(p, 0);
    expect(p.saved, 200000);
    expect(sched.last.length, 4);

    final s2 = SavingsState(scheduler: NoopScheduler(), clock: () => now);
    await s2.init();
    expect(s2.plans.single.paid, {0});
    expect(s2.plans.single.frequency, Frequency.weekly);
    await s2.delete(s2.plans.single);
    expect(s2.plans, isEmpty);
  });

  test('modo balanceado: alta, baja, intermedia y suma exacta', () {
    final a = splitAmounts(1000000, 6, SplitMode.balanced);
    expect(a.fold(0, (x, y) => x + y), 1000000);
    expect(a[0] > a[2] && a[2] > a[1], isTrue);
    expect(a[3] > a[5] && a[5] > a[4], isTrue);
    expect(a.every((v) => v % 100 == 0), isTrue);
    for (final g in [3500000, 6000000, 7000000, 1234567, 10000]) {
      for (final n in [1, 2, 3, 5, 31, 731]) {
        for (final m in SplitMode.values) {
          final x = splitAmounts(g, n, m);
          expect(x.length, n);
          expect(x.fold(0, (p, q) => p + q), g, reason: '$g $n $m');
        }
      }
    }
  });

  test('meta escrita por el usuario', () {
    expect(parseGoal('3.500.000'), 3500000);
    expect(parseGoal('\$ 6000000'), 6000000);
    expect(parseGoal(''), isNull);
    expect(goalLabel(3500000), '\$3,5M');
    expect(goalLabel(7000000), '\$7M');
    expect(goalLabel(1234567), '\$1,23M');
    expect(goalLabel(500000), '\$500.000');
    expect(goalLabel(3000000, Currency.usd), 'US\$3M');
    expect(money(2500, Currency.eur), '€2.500');
    final p = SavingsPlan(
      id: 1,
      goal: 3500000,
      months: 12,
      frequency: Frequency.monthly,
      mode: SplitMode.balanced,
      start: DateTime(2027, 1, 1),
    );
    expect(p.count, 12);
    expect(p.saved, 0);
    final back = SavingsPlan.fromJson(p.toJson());
    expect(back.mode, SplitMode.balanced);
    expect(
      back.installments.map((i) => i.amount).toList(),
      p.installments.map((i) => i.amount).toList(),
    );
  });
}
