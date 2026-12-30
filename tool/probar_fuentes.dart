// Consulta en vivo todas las fuentes de tasas e inflación y muestra qué trae
// cada una. Ejecutar: flutter test tool/probar_fuentes.dart
// ignore_for_file: avoid_print, invalid_use_of_visible_for_testing_member
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:pulso_financiero/data/countries.dart';
import 'package:pulso_financiero/data/repository.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  test('fuentes en vivo', () async {
    TestWidgetsFlutterBinding.ensureInitialized();
    HttpOverrides.global = null; // Las pruebas bloquean la red por defecto.
    SharedPreferences.setMockInitialValues({});
    final repo = DataRepository();
    var data = await repo.loadCached();
    for (var i = 1; i <= 2; i++) {
      final t = Stopwatch()..start();
      final r = await repo.refreshAll(data);
      data = r.data;
      print('Vuelta $i: ${t.elapsedMilliseconds} ms, fallos: ${r.failures}');
    }
    for (final c in countries) {
      final s = data[c.code]!;
      print(
        '${c.code} tasa ${s.latestPolicyRate!.value} '
        '(${s.latestPolicyRate!.date.toIso8601String().substring(0, 10)}), '
        'último cambio ${s.rateChanges.last.date.toIso8601String().substring(0, 10)}; '
        'inflación ${s.lastYoY!.value} / ${s.lastMoM!.value} '
        '(${s.lastYoY!.date.month}/${s.lastYoY!.date.year}, ${s.inflationSource}); '
        'al día: ${DateTime.now().difference(s.fetchedAt).inMinutes < 5}',
      );
    }
  }, timeout: const Timeout(Duration(minutes: 2)));
}
