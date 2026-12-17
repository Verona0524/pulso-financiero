import 'package:flutter_test/flutter_test.dart';
import 'package:pulso_financiero/analytics/analytics.dart';

void main() {
  test(
    'sin Firebase configurado la medición queda apagada y no falla',
    () async {
      TestWidgetsFlutterBinding.ensureInitialized();
      await Analytics.init();
      expect(Analytics.enabled, isFalse);
      // Ninguna de estas llamadas debe lanzar errores.
      Analytics.tab(0);
      Analytics.tab(99);
      Analytics.screen('prueba');
      Analytics.event('prueba', {'a': 1});
      Analytics.sourceError('yahoo_acciones', Exception('429'));
    },
  );

  test('hay un nombre fijo por cada pestaña', () {
    expect(Analytics.tabNames, hasLength(8));
    expect(Analytics.tabNames.toSet(), hasLength(8));
  });
}
