import 'package:flutter/foundation.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter_timezone/flutter_timezone.dart';
import 'package:timezone/data/latest_all.dart' as tzdata;
import 'package:timezone/timezone.dart' as tz;

import 'plan.dart';
import '../i18n.dart';

/// Un recordatorio para programar: la cuota [installment] del plan [plan].
class Reminder {
  final SavingsPlan plan;
  final Installment installment;
  final DateTime at;
  Reminder(this.plan, this.installment, this.at);

  int get id => plan.id * 10000 + installment.index;
  String get title => tr(
    'Hoy toca tu cuota de ahorro',
    'Your savings installment is due today',
  );
  String get body => tr(
    'Aparta ${money(installment.amount, plan.currency)} para tu ${plan.title.toLowerCase()} '
        '(cuota ${installment.index + 1} de ${plan.count}).',
    'Set aside ${money(installment.amount, plan.currency)} for your ${plan.title.toLowerCase()} '
        '(installment ${installment.index + 1} of ${plan.count}).',
  );
}

/// Elige los próximos recordatorios de todas las plantillas. iOS solo guarda
/// 64 notificaciones pendientes por app, así que se programan las más cercanas
/// y la lista se rehace cada vez que se abre la app o cambia una plantilla.
List<Reminder> upcomingReminders(
  List<SavingsPlan> plans,
  DateTime now, {
  int max = 60,
}) {
  final out = <Reminder>[];
  for (final p in plans) {
    if (!p.remindersOn) continue;
    for (final i in p.installments) {
      if (p.paid.contains(i.index)) continue;
      final at = DateTime(
        i.date.year,
        i.date.month,
        i.date.day,
        p.hour,
        p.minute,
      );
      if (at.isAfter(now)) out.add(Reminder(p, i, at));
    }
  }
  out.sort((a, b) => a.at.compareTo(b.at));
  return out.take(max).toList();
}

/// Programa las alarmas en el sistema. En pruebas se usa una versión falsa.
abstract class ReminderScheduler {
  /// Pide permiso de notificaciones. Devuelve false si el usuario lo negó.
  Future<bool> requestPermission();

  /// Reemplaza todas las alarmas programadas por [reminders].
  Future<void> replaceAll(List<Reminder> reminders);
}

class NoopScheduler implements ReminderScheduler {
  List<Reminder> last = [];
  @override
  Future<bool> requestPermission() async => true;
  @override
  Future<void> replaceAll(List<Reminder> reminders) async => last = reminders;
}

/// Notificaciones locales en iOS, Android y macOS: no necesitan servidor ni
/// internet; el sistema las muestra aunque la app esté cerrada.
class LocalNotificationScheduler implements ReminderScheduler {
  final _plugin = FlutterLocalNotificationsPlugin();
  Future<void>? _ready;

  static const _details = NotificationDetails(
    android: AndroidNotificationDetails(
      'ahorro',
      'Plantillas de ahorro',
      channelDescription: 'Recordatorios de las cuotas de tus metas de ahorro',
      importance: Importance.high,
      priority: Priority.high,
    ),
    iOS: DarwinNotificationDetails(),
    macOS: DarwinNotificationDetails(),
  );

  bool get _supported =>
      !kIsWeb &&
      (defaultTargetPlatform == TargetPlatform.android ||
          defaultTargetPlatform == TargetPlatform.iOS ||
          defaultTargetPlatform == TargetPlatform.macOS);

  Future<void> _init() => _ready ??= () async {
    tzdata.initializeTimeZones();
    try {
      final info = await FlutterTimezone.getLocalTimezone();
      tz.setLocalLocation(tz.getLocation(info.identifier));
    } catch (_) {
      tz.setLocalLocation(tz.getLocation('America/Bogota'));
    }
    const darwin = DarwinInitializationSettings(
      // El permiso se pide al crear la primera plantilla, no al abrir la app.
      requestAlertPermission: false,
      requestBadgePermission: false,
      requestSoundPermission: false,
    );
    await _plugin.initialize(
      settings: const InitializationSettings(
        android: AndroidInitializationSettings('@mipmap/ic_launcher'),
        iOS: darwin,
        macOS: darwin,
      ),
    );
  }();

  @override
  Future<bool> requestPermission() async {
    if (!_supported) return false;
    await _init();
    switch (defaultTargetPlatform) {
      case TargetPlatform.android:
        return await _plugin
                .resolvePlatformSpecificImplementation<
                  AndroidFlutterLocalNotificationsPlugin
                >()
                ?.requestNotificationsPermission() ??
            false;
      case TargetPlatform.iOS:
        return await _plugin
                .resolvePlatformSpecificImplementation<
                  IOSFlutterLocalNotificationsPlugin
                >()
                ?.requestPermissions(alert: true, badge: true, sound: true) ??
            false;
      case TargetPlatform.macOS:
        return await _plugin
                .resolvePlatformSpecificImplementation<
                  MacOSFlutterLocalNotificationsPlugin
                >()
                ?.requestPermissions(alert: true, badge: true, sound: true) ??
            false;
      default:
        return false;
    }
  }

  @override
  Future<void> replaceAll(List<Reminder> reminders) async {
    if (!_supported) return;
    await _init();
    await _plugin.cancelAllPendingNotifications();
    for (final r in reminders) {
      await _plugin.zonedSchedule(
        id: r.id,
        scheduledDate: tz.TZDateTime.from(r.at, tz.local),
        notificationDetails: _details,
        // Sin alarmas exactas: no requiere permisos especiales en Android 14+
        // y el aviso puede llegar con unos minutos de diferencia.
        androidScheduleMode: AndroidScheduleMode.inexactAllowWhileIdle,
        title: r.title,
        body: r.body,
      );
    }
  }
}
