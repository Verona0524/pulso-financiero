import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:pulso_financiero/app_state.dart';
import 'package:pulso_financiero/data/bis_api.dart';
import 'package:pulso_financiero/data/repository.dart';
import 'package:pulso_financiero/main.dart';

/// Respuesta CSV de prueba con la forma del formato SDMX-CSV del BIS.
String csv(List<String> periods, List<double> values) {
  final b = StringBuffer('DATAFLOW,FREQ,REF_AREA,TIME_PERIOD,OBS_VALUE\n');
  for (var i = 0; i < periods.length; i++) {
    b.writeln('BIS:WS_X(1.0),M,CO,${periods[i]},${values[i]}');
  }
  return b.toString();
}

http.Client fakeBis() => MockClient((req) async {
      final p = req.url.path;
      if (p.contains('WS_CBPOL/D.')) return http.Response(csv(['2026-12-05'], [9.25]), 200);
      if (p.contains('WS_CBPOL/M.')) {
        return http.Response(csv(['2026-09', '2026-10', '2026-11'], [9.75, 9.5, 9.25]), 200);
      }
      if (p.contains('.771')) {
        return http.Response(csv(['2026-09', '2026-10', '2026-11'], [5.2, 5.1, 5.0]), 200);
      }
      if (p.contains('.628')) {
        return http.Response(csv(['2026-09', '2026-10', '2026-11'], [100, 100.5, 101]), 200);
      }
      return http.Response('', 404);
    });

void main() {
  test('lee CSV SDMX con comillas y ordena por fecha', () {
    const body = 'DATAFLOW,TIME_PERIOD,OBS_VALUE,TITLE\n'
        'X,2026-11,5.1,"Inflación, anual"\n'
        'X,2026-10,5.3,"Inflación, anual"\n';
    final obs = parseSdmxCsv(body);
    expect(obs.length, 2);
    expect(obs.first.date, DateTime(2026, 10));
    expect(obs.last.value, 5.1);
  });

  test('calcula inflación mensual desde el índice', () {
    final mom = monthOverMonth(parseSdmxCsv(csv(['2026-10', '2026-11'], [100, 101])));
    expect(mom.single.value, closeTo(1.0, 1e-9));
  });

  testWidgets('la app muestra datos de Colombia', (tester) async {
    SharedPreferences.setMockInitialValues({});
    final state = AppState(DataRepository(BisApi(fakeBis())));
    await tester.runAsync(() => state.init());
    await tester.pumpWidget(PulsoApp(state: state));
    await tester.pumpAndSettle();
    expect(find.text('Pulso Financiero'), findsOneWidget);
    expect(find.textContaining('Colombia'), findsWidgets);
    expect(find.text('5,00%'), findsWidgets);
    expect(find.text('9,25%'), findsWidgets);
  });
}
