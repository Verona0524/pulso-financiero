import 'dart:convert';

import 'package:material_ui/material_ui.dart' show ChangeNotifier;
import 'package:shared_preferences/shared_preferences.dart';

import 'plan.dart';
import 'reminders.dart';

/// Plantillas de ahorro del usuario, guardadas en el teléfono.
class SavingsState extends ChangeNotifier {
  final ReminderScheduler scheduler;
  final DateTime Function() clock;
  SavingsState({ReminderScheduler? scheduler, DateTime Function()? clock})
    : scheduler = scheduler ?? LocalNotificationScheduler(),
      clock = clock ?? DateTime.now;

  static const _key = 'savingsPlans';
  List<SavingsPlan> plans = [];

  /// Moneda en la que el usuario ve y crea sus plantillas.
  Currency currency = Currency.cop;

  Future<void> setCurrency(Currency c) async {
    currency = c;
    notifyListeners();
    (await SharedPreferences.getInstance()).setString(
      'savingsCurrency',
      c.name,
    );
  }

  /// false si el usuario negó el permiso de notificaciones.
  bool notificationsAllowed = true;

  Future<void> init() async {
    final prefs = await SharedPreferences.getInstance();
    final cur = prefs.getString('savingsCurrency');
    currency =
        Currency.values.where((c) => c.name == cur).firstOrNull ?? Currency.cop;
    final raw = prefs.getString(_key);
    if (raw != null) {
      try {
        plans = [
          for (final j in jsonDecode(raw) as List)
            SavingsPlan.fromJson(j as Map<String, dynamic>),
        ];
      } catch (_) {
        plans = [];
      }
    }
    notifyListeners();
    // Rehace la ventana de recordatorios (iOS guarda máximo 64).
    await _reschedule();
  }

  SavingsPlan? byId(int id) => plans.where((p) => p.id == id).firstOrNull;

  Future<SavingsPlan> create({
    required int goal,
    required int months,
    required Frequency frequency,
    SplitMode mode = SplitMode.equal,
    Currency? currency,
    required DateTime start,
    bool reminders = true,
    int hour = 8,
    int minute = 0,
  }) async {
    final id = plans.fold(0, (m, p) => p.id > m ? p.id : m) + 1;
    final plan = SavingsPlan(
      id: id,
      goal: goal,
      months: months,
      frequency: frequency,
      mode: mode,
      currency: currency ?? this.currency,
      start: start,
      createdAt: clock(),
      remindersOn: reminders,
      hour: hour,
      minute: minute,
    );
    plans = [plan, ...plans];
    if (reminders) {
      notificationsAllowed = await _safe(scheduler.requestPermission) ?? false;
    }
    await _save();
    return plan;
  }

  Future<void> toggle(SavingsPlan plan, int index) async {
    if (!plan.paid.remove(index)) plan.paid.add(index);
    await _save();
  }

  Future<void> setReminders(
    SavingsPlan plan, {
    bool? on,
    int? hour,
    int? minute,
  }) async {
    if (on != null) plan.remindersOn = on;
    if (hour != null) plan.hour = hour;
    if (minute != null) plan.minute = minute;
    if (on == true) {
      notificationsAllowed = await _safe(scheduler.requestPermission) ?? false;
    }
    await _save();
  }

  Future<void> delete(SavingsPlan plan) async {
    plans = [...plans]..remove(plan);
    await _save();
  }

  Future<void> _save() async {
    notifyListeners();
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(
      _key,
      jsonEncode([for (final p in plans) p.toJson()]),
    );
    await _reschedule();
  }

  Future<void> _reschedule() =>
      _safe(() => scheduler.replaceAll(upcomingReminders(plans, clock())));

  /// Un fallo del sistema de notificaciones no debe romper la plantilla.
  Future<T?> _safe<T>(Future<T> Function() f) async {
    try {
      return await f();
    } catch (_) {
      return null;
    }
  }
}
