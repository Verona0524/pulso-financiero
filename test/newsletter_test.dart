import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:pulso_financiero/newsletter/models.dart';
import 'package:pulso_financiero/newsletter/newsletter_state.dart';
import 'package:pulso_financiero/screens/newsletter_company_screen.dart';
import 'package:pulso_financiero/screens/newsletter_screen.dart';
import 'package:pulso_financiero/ui/theme.dart';

final ejemploText = File('assets/newsletter/ejemplo.json').readAsStringSync();
Map<String, dynamic> ejemplo() =>
    jsonDecode(ejemploText) as Map<String, dynamic>;

/// Edición anterior: misma estructura, otra fecha y otro precio de ANDC.
Map<String, dynamic> anterior() {
  final j = ejemplo();
  j['fecha'] = '2026-11-20';
  j['titulo'] = 'EJEMPLO: semana de bancos centrales';
  final andc = (j['empresas'] as List).first as Map<String, dynamic>;
  andc['precio'] = 47.1;
  andc['etiqueta'] = 'PRECIO_JUSTO';
  return j;
}

void main() {
  group('regla de la etiqueta', () {
    Etiqueta? r(double precio) => Etiqueta.fromRule(
      precio: precio,
      pesimista: 80,
      base: 100,
      optimista: 120,
    );
    test('15 % o más por debajo del base es subvalorada', () {
      expect(r(85), Etiqueta.subvalorada);
      expect(r(86), Etiqueta.precioJusto);
    });
    test('15 % o más por encima del base es sobrevalorada', () {
      expect(r(115), Etiqueta.sobrevalorada);
      expect(r(114), Etiqueta.precioJusto);
    });
    test('fuera del rango de escenarios manda el pesimista/optimista', () {
      expect(
        Etiqueta.fromRule(precio: 95, pesimista: 96, base: 100, optimista: 105),
        Etiqueta.subvalorada,
      );
      expect(
        Etiqueta.fromRule(
          precio: 106,
          pesimista: 96,
          base: 100,
          optimista: 105,
        ),
        Etiqueta.sobrevalorada,
      );
    });
  });

  test('distingue utilidad operativa y neta, también en ediciones viejas', () {
    final nueva = AnioFinanciero.fromJson({
      'anio': 2025,
      'utilidad': 186,
      'utilidad_operativa': 186,
      'utilidad_neta': 174,
    });
    expect(nueva.utilidadOperativa, 186);
    expect(nueva.utilidadNeta, 174);
    // Al importarla y guardarla no se pierde ninguna.
    final guardada = AnioFinanciero.fromJson(nueva.toJson());
    expect(guardada.utilidadOperativa, 186);
    expect(guardada.utilidadNeta, 174);

    final vieja = AnioFinanciero.fromJson({'anio': 2019, 'utilidad': 93});
    expect(vieja.utilidadOperativa, 93);
    expect(vieja.utilidadNeta, isNull);
  });

  testWidgets('el detalle rotula cada utilidad', (tester) async {
    Future<void> abrir(Map<String, dynamic> j) async {
      final ed = Edicion.fromJson(j);
      tester.view.physicalSize = const Size(390, 3400) * 2;
      tester.view.devicePixelRatio = 2;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(
        MaterialApp(
          key: UniqueKey(),
          theme: buildTheme(Brightness.light),
          home: NewsletterCompanyScreen(
            edicion: ed,
            empresa: ed.empresas.first,
          ),
        ),
      );
      await tester.pump(const Duration(seconds: 1));
    }

    await abrir(ejemplo()); // solo trae `utilidad`
    expect(find.textContaining('Utilidad operativa · 2019'), findsOneWidget);
    expect(find.textContaining('Utilidad neta'), findsNothing);

    final j = ejemplo();
    final h = ((j['empresas'] as List).first as Map)['historia'] as List;
    for (final y in h) {
      (y as Map)['utilidad_neta'] = 100 + (y['anio'] as int) - 2019;
    }
    await abrir(j);
    expect(find.textContaining('Utilidad operativa · 2019'), findsOneWidget);
    expect(find.text('Utilidad neta · 2019 a 2025'), findsOneWidget);
    expect(find.text('de 100 a 106'), findsOneWidget);
  });

  test('el ejemplo se lee completo y pasa las revisiones', () {
    final e = Edicion.fromJson(ejemplo());
    expect(e.id, '2026-12-11');
    expect(e.empresas, hasLength(3));
    expect(e.empresas.map((c) => c.etiqueta), [
      Etiqueta.subvalorada,
      Etiqueta.precioJusto,
      Etiqueta.sobrevalorada,
    ]);
    expect(e.empresas.first.historia, hasLength(7));
    expect(e.empresas.first.precios52s, hasLength(52));
    expect(e.revisar(), isEmpty);
    // Ida y vuelta por JSON sin perder datos.
    final again = Edicion.fromJson(e.toJson());
    expect(again.empresas[2].escenario('optim')?.valor, 55);
  });

  test('avisa si la etiqueta no cuadra con la regla', () {
    final j = ejemplo();
    ((j['empresas'] as List).first as Map)['etiqueta'] = 'SOBREVALORADA';
    final problemas = Edicion.fromJson(j).revisar();
    expect(problemas.single, contains('ANDC'));
  });

  test('una edición rechazada nunca se publica', () async {
    SharedPreferences.setMockInitialValues({});
    final s = NewsletterState(
      client: MockClient((_) async => http.Response('', 404)),
    );
    await s.init();
    final j = ejemplo()..['estado'] = 'RECHAZADA';
    final e = await s.importar(jsonEncode(j));
    expect(e.aprobada, isFalse);
    expect(() => s.publicar(e), throwsStateError);
    expect(s.publicadas, isEmpty);
    expect(s.borradores, hasLength(1));
  });

  test('importar avisa en español si el JSON está mal', () async {
    SharedPreferences.setMockInitialValues({});
    final s = NewsletterState(
      client: MockClient((_) async => http.Response('', 404)),
    );
    await s.init();
    expect(() => s.importar('no es json'), throwsFormatException);
    expect(() => s.importar('{"titulo":"x"}'), throwsFormatException);
  });

  test('lee el feed público, el archivo y la aparición anterior', () async {
    SharedPreferences.setMockInitialValues({
      'newsletter.feedUrl': 'https://ejemplo.test/feed.json',
    });
    final client = MockClient((req) async {
      if (req.url.path.endsWith('feed.json')) {
        return http.Response(
          jsonEncode({
            'ediciones': [
              ejemplo(),
              'newsletter-2026-11-20.json',
              {...anterior(), 'fecha': '2026-11-27', 'publicada': false},
            ],
          }),
          200,
          headers: {'content-type': 'application/json; charset=utf-8'},
        );
      }
      if (req.url.path.endsWith('newsletter-2026-11-20.json')) {
        return http.Response.bytes(utf8.encode(jsonEncode(anterior())), 200);
      }
      return http.Response('', 404);
    });
    final s = NewsletterState(client: client);
    await s.init();
    expect(s.error, isNull);
    // La del 27 de noviembre no está publicada: no aparece.
    expect(s.publicadas.map((e) => e.id), ['2026-12-11', '2026-11-20']);
    expect(s.actual!.id, '2026-12-11');
    expect(s.archivo().single.id, '2026-11-20');
    expect(s.archivo('andina'), hasLength(1));
    expect(s.archivo('NMBS'), hasLength(1));
    expect(s.archivo('noviembre'), hasLength(1));
    expect(s.archivo('xyz'), isEmpty);
    final a = s.aparicionAnterior('ANDC', DateTime(2026, 12, 11))!;
    expect(a.empresa.precio, 47.1);
    expect(a.empresa.etiqueta, Etiqueta.precioJusto);
    expect(s.aparicionAnterior('ANDC', DateTime(2026, 11, 20)), isNull);
  });

  group('suscripción', () {
    test('valida correo, autorización y servicio', () async {
      SharedPreferences.setMockInitialValues({});
      final s = NewsletterState(
        client: MockClient((_) async => http.Response('', 404)),
      );
      await s.init();
      expect(
        await s.suscribir('malo', autoriza: true),
        SuscripcionResultado.correoInvalido,
      );
      expect(
        await s.suscribir('a@b.co', autoriza: false),
        SuscripcionResultado.sinAutorizacion,
      );
      expect(
        await s.suscribir('a@b.co', autoriza: true),
        SuscripcionResultado.servicioNoConfigurado,
      );
    });

    test('envía el correo y la autorización al servicio', () async {
      SharedPreferences.setMockInitialValues({
        'newsletter.subscribeUrl': 'https://correo.test/suscribir',
      });
      Map<String, dynamic>? sent;
      final s = NewsletterState(
        client: MockClient((req) async {
          if (req.method == 'POST') {
            sent = jsonDecode(req.body) as Map<String, dynamic>;
            return http.Response('{}', 201);
          }
          return http.Response('', 404);
        }),
      );
      await s.init();
      expect(
        await s.suscribir(' Ana@Correo.co ', autoriza: true),
        SuscripcionResultado.enviada,
      );
      expect(sent!['email'], 'ana@correo.co');
      expect(sent!['autorizacion_datos'], isTrue);
      expect(s.subscribedEmail, 'ana@correo.co');
    });
  });

  testWidgets('la sección muestra la advertencia, 3 empresas y su detalle', (
    tester,
  ) async {
    SharedPreferences.setMockInitialValues({});
    final s = NewsletterState(
      client: MockClient((_) async => http.Response('', 404)),
    );
    await tester.runAsync(() async {
      await s.init();
      await s.publicar(await s.importar(jsonEncode(anterior())));
      await s.publicar(await s.importar(ejemploText));
    });
    tester.view.physicalSize = const Size(390, 2400) * 2;
    tester.view.devicePixelRatio = 2;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      MaterialApp(
        theme: buildTheme(Brightness.dark),
        home: NewsletterScreen(news: s),
      ),
    );
    await tester.pump();
    // La advertencia va al final de la edición.
    await tester.scrollUntilVisible(
      find.text('⚠️ Antes de leer'),
      600,
      scrollable: find.byType(Scrollable).first,
    );
    expect(find.text('⚠️ Antes de leer'), findsOneWidget);
    await tester.drag(find.byType(ListView).first, const Offset(0, 20000));
    await tester.pumpAndSettle();
    expect(find.text('EJEMPLO: el dólar se toma un respiro'), findsOneWidget);
    for (final t in ['ANDC', 'NMBS', 'ORBV']) {
      expect(find.textContaining('· $t'), findsOneWidget);
    }
    expect(find.text('SUBVALORADA'), findsOneWidget);
    expect(find.text('PRECIO JUSTO'), findsOneWidget);
    expect(find.text('SOBREVALORADA'), findsOneWidget);

    await tester.ensureVisible(find.textContaining('· ANDC'));
    await tester.pumpAndSettle();
    await tester.tap(find.textContaining('· ANDC'));
    await tester.pumpAndSettle();
    expect(find.text('Andina Café Co.'), findsOneWidget);
    expect(find.textContaining('La última vez'), findsOneWidget);
    expect(find.textContaining('\$47,10'), findsOneWidget);
    expect(find.text('Cuánto vale'), findsOneWidget);

    await tester.pageBack();
    await tester.pumpAndSettle();
    await tester.drag(find.byType(ListView).first, const Offset(0, 3000));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Archivo'));
    await tester.pumpAndSettle();
    expect(find.text('EJEMPLO: semana de bancos centrales'), findsOneWidget);
  });
}
