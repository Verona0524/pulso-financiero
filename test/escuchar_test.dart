import 'dart:async';
import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:material_ui/material_ui.dart';
import 'package:pulso_financiero/newsletter/escuchar.dart';
import 'package:pulso_financiero/newsletter/narrador.dart';
import 'package:pulso_financiero/newsletter/newsletter_state.dart';
import 'package:pulso_financiero/ui/theme.dart';
import 'package:shared_preferences/shared_preferences.dart';

class MotorFalso implements MotorAudio {
  final pos = StreamController<Duration>.broadcast(sync: true);
  final son = StreamController<bool>.broadcast(sync: true);
  final fin = StreamController<void>.broadcast(sync: true);
  bool falla = false;
  final abiertos = <String>[];
  double v = 1;

  @override
  Future<Duration?> abrir(String url) async {
    if (falla) throw Exception('sin internet');
    abiertos.add(url);
    return const Duration(minutes: 8);
  }

  @override
  void reproducir() => son.add(true);
  @override
  Future<void> pausar() async => son.add(false);
  @override
  Future<void> irA(Duration d) async => pos.add(d);
  @override
  Future<void> velocidad(double x) async => v = x;
  @override
  Stream<Duration> get posicion => pos.stream;
  @override
  Stream<bool> get sonando => son.stream;
  @override
  Stream<void> get termino => fin.stream;
}

Map<String, dynamic> edicion(String fecha, {String? audio}) => {
  'fecha': fecha,
  'estado': 'APROBADA',
  'titulo': 'Edición $fecha',
  'audio': ?audio,
  'empresas': [
    {
      'ticker': 'BCO',
      'nombre': 'Brinks',
      'roto_o_ruido': 'Es ruido',
      'riesgos': ['Uno', 'Dos'],
      'numeros_limpios': ['Limpio'],
    },
  ],
};

const feed = NewsletterState.defaultFeedUrl;
const dolar = 'https://dolar.ejemplo.dev/clave/historial.json';

void main() {
  setUp(() => SharedPreferences.setMockInitialValues({}));

  test('narrador: empieza, pausa, salta, cambia velocidad y termina', () async {
    final m = MotorFalso();
    final n = Narrador(motor: () => m);
    await n.alternar('https://a.co/1.m4a');
    expect(n.sonando, isTrue);
    expect(n.duracion.inMinutes, 8);
    await n.saltar(Narrador.salto);
    expect(n.posicion.inSeconds, 15);
    await n.saltar(const Duration(seconds: -40));
    expect(n.posicion, Duration.zero);
    await n.saltar(const Duration(hours: 1));
    expect(n.posicion, n.duracion);
    await n.cambiarVelocidad();
    expect(m.v, 1.25);
    await n.alternar('https://a.co/1.m4a');
    expect(n.sonando, isFalse);
    expect(m.abiertos, hasLength(1), reason: 'pausar no vuelve a bajar');
    await n.alternar('https://a.co/1.m4a');
    m.fin.add(null);
    await pumpEventQueue();
    expect(n.sonando, isFalse);
    expect(n.posicion, Duration.zero);
  });

  testWidgets('sin internet avisa y deja reintentar', (tester) async {
    final m = MotorFalso()..falla = true;
    await tester.pumpWidget(
      MaterialApp(
        theme: buildTheme(Brightness.light),
        home: Scaffold(
          body: EscucharCard(
            url: 'https://a.co/1.m4a',
            narrador: Narrador(motor: () => m),
          ),
        ),
      ),
    );
    await tester.tap(find.byTooltip('Escuchar'));
    await tester.pump();
    await tester.pump();
    expect(find.textContaining('reintentar'), findsOneWidget);
    m.falla = false;
    await tester.tap(find.byTooltip('Escuchar'));
    await tester.pump();
    await tester.pump();
    expect(find.byTooltip('Pausar'), findsOneWidget);
    expect(find.text('0:00 / 8:00'), findsOneWidget);
  });

  test('la edición sin publicar llega solo por la dirección secreta', () async {
    final pedidas = <String>[];
    final client = MockClient((r) async {
      pedidas.add('${r.url}');
      final e = '${r.url}' == feed
          ? [edicion('2026-12-23')]
          : [edicion('2026-12-29', audio: 'voz-29.m4a')];
      return http.Response.bytes(utf8.encode(jsonEncode(e)), 200);
    });
    final s = NewsletterState(
      client: client,
      privateUrl: NewsletterState.privadaDesde(dolar),
    );
    await s.init();
    expect(pedidas, contains('https://dolar.ejemplo.dev/clave/ediciones.json'));
    expect(s.actual!.id, '2026-12-29');
    expect(s.actual!.audio, 'https://dolar.ejemplo.dev/clave/voz-29.m4a');
    expect(s.actual!.empresas.first.rotoORuido, 'Es ruido');
    expect(s.actual!.empresas.first.riesgos, ['Uno', 'Dos']);
    expect(s.actual!.empresas.first.numerosLimpios, ['Limpio']);
    expect(s.esPrivada(s.actual!), isTrue);
    expect(s.esPrivada(s.publicadas.last), isFalse);
    // Lo que se exporta para publicar no lleva ni la edición ni la clave.
    expect(s.exportarFeed(), isNot(contains('2026-12-29')));
    expect(s.exportarFeed(), isNot(contains('clave')));
  });

  test('la versión pública no pide ninguna dirección secreta', () async {
    final pedidas = <String>[];
    final s = NewsletterState(
      client: MockClient((r) async {
        pedidas.add('${r.url}');
        return http.Response('[]', 200);
      }),
    );
    await s.init();
    if (NewsletterState.defaultPrivateUrl.isEmpty) expect(pedidas, [feed]);
  });

  test('solo se acepta audio por https', () async {
    final s = NewsletterState(
      client: MockClient(
        (r) async => http.Response.bytes(
          utf8.encode(
            jsonEncode([edicion('2026-12-23', audio: 'http://x.co/a.m4a')]),
          ),
          200,
        ),
      ),
    );
    await s.init();
    expect(s.actual!.audio, isNull);
  });
}
