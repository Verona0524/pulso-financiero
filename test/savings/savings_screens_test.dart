// Capturas y flujo de la pestaña Plantillas de ahorro.
// Ejecutar: flutter test test/savings --update-goldens
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:pulso_financiero/savings/plan.dart';
import 'package:pulso_financiero/savings/reminders.dart';
import 'package:pulso_financiero/savings/savings_screen.dart';
import 'package:pulso_financiero/savings/savings_state.dart';
import 'package:pulso_financiero/ui/theme.dart';

import '../screens/screenshots_test.dart' show loadFonts;

final now = DateTime(2026, 12, 16, 10);

Future<SavingsState> state(WidgetTester t, {bool withPlans = true}) async {
  SharedPreferences.setMockInitialValues({});
  final s = SavingsState(scheduler: NoopScheduler(), clock: () => now);
  await t.runAsync(() async {
    await loadFonts();
    await s.init();
    if (!withPlans) return;
    // 5 millones en 6 meses, cada 3 días, empezó el 16 de noviembre: lleva
    // casi todo al día y debe una cuota.
    final a = await s.create(
      goal: 5000000,
      months: 6,
      frequency: Frequency.every3,
      start: DateTime(2026, 11, 16),
    );
    for (var i = 0; i < 10; i++) {
      if (i != 7) a.paid.add(i);
    }
    final b = await s.create(
      goal: 1000000,
      months: 1,
      frequency: Frequency.weekly,
      start: DateTime(2026, 12, 9),
    );
    b.paid.add(0);
    await s.toggle(b, 1);
  });
  return s;
}

Future<void> app(
  WidgetTester t,
  SavingsState s,
  Size size, {
  ThemeMode mode = ThemeMode.dark,
}) async {
  t.view.physicalSize = size * 2;
  t.view.devicePixelRatio = 2;
  addTearDown(t.view.reset);
  await t.pumpWidget(
    MaterialApp(
      debugShowCheckedModeBanner: false,
      theme: buildTheme(Brightness.light),
      darkTheme: buildTheme(Brightness.dark),
      themeMode: mode,
      home: SavingsScreen(savings: s),
    ),
  );
  await t.pump(const Duration(seconds: 2));
}

Future<void> snap(WidgetTester t, String name) async {
  await t.pump(const Duration(seconds: 2));
  await expectLater(
    find.byType(MaterialApp),
    matchesGoldenFile('shots/$name.png'),
  );
}

Future<void> tap(WidgetTester t, Finder f) async {
  await t.ensureVisible(f);
  await t.pump();
  await t.tap(f);
  await t.pump(const Duration(milliseconds: 400));
  await t.pump(const Duration(milliseconds: 800));
}

void main() {
  const phone = Size(390, 844);

  testWidgets('inicio sin plantillas', (t) async {
    await app(t, await state(t, withPlans: false), phone);
    await snap(t, '40_ahorro_metas');
  });

  testWidgets('inicio con plantillas', (t) async {
    await app(t, await state(t), phone);
    await snap(t, '41_ahorro_mis_plantillas');
  });

  testWidgets('asistente completo: 1 millón, 1 mes, semanal', (t) async {
    final s = await state(t, withPlans: false);
    await app(t, s, phone);
    await tap(t, find.text('\$1.000.000'));
    await snap(t, '42_ahorro_plazo');
    await tap(t, find.text('1 mes'));
    await snap(t, '43_ahorro_frecuencia');
    expect(find.text('5 cuotas'), findsOneWidget);
    await tap(t, find.text('Semanal'));
    await tap(t, find.text('Miércoles'));
    await snap(t, '44_ahorro_dia_y_alarma');
    await tap(t, find.text('Siguiente'));
    await snap(t, '45_ahorro_resumen');
    expect(find.text('\$200.000'), findsWidgets);
    await t.runAsync(() async {
      await t.tap(find.text('Crear mi plantilla'));
      await Future<void>.delayed(const Duration(milliseconds: 200));
    });
    for (var i = 0; i < 4; i++) {
      await t.pump(const Duration(milliseconds: 500));
    }
    expect(s.plans.single.count, 5);
    expect(
      find.text(
        '¡Plantilla creada! Marca cada casilla cuando hagas tu '
        'aporte.',
      ),
      findsOneWidget,
    );
    expect(s.plans.single.amount, 200000);
    // Marca la primera casilla de la plantilla.
    await t.runAsync(() async {
      await t.ensureVisible(find.text('\$200 mil').first);
      await t.tap(find.text('\$200 mil').first);
      await Future<void>.delayed(const Duration(milliseconds: 200));
    });
    await t.pump(const Duration(milliseconds: 800));
    expect(s.plans.single.saved, 200000);
    expect((s.scheduler as NoopScheduler).last.length, 4);
    await snap(t, '46_ahorro_plantilla_nueva');
  });

  testWidgets('detalle: plantilla que se llena', (t) async {
    await app(t, await state(t), const Size(390, 1300));
    await tap(t, find.text('Meta de 5 millones').first);
    await snap(t, '47_ahorro_plantilla');
  });

  testWidgets('detalle: calendario', (t) async {
    await app(t, await state(t), const Size(390, 1100));
    await tap(t, find.text('Meta de 5 millones').first);
    await t.tap(find.text('Calendario'));
    await t.pump(const Duration(milliseconds: 600));
    await snap(t, '48_ahorro_calendario');
  });

  testWidgets('mac', (t) async {
    await app(t, await state(t), const Size(1280, 820));
    await snap(t, '49_ahorro_mac');
  });

  testWidgets('claro', (t) async {
    await app(t, await state(t), const Size(390, 1300), mode: ThemeMode.light);
    await tap(t, find.text('Meta de 5 millones').first);
    await snap(t, '50_ahorro_plantilla_claro');
  });
}
