import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:pulso_financiero/dollar/dollar_state.dart';
import 'package:pulso_financiero/newsletter/newsletter_state.dart';
import 'package:pulso_financiero/version.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  const pasada = String.fromEnvironment('DOLAR_URL');

  test('la dirección del dólar solo llega a la versión personal', () async {
    SharedPreferences.setMockInitialValues({'dolar.url': ''});
    final pedidas = <Uri>[];
    final s = DollarState(
      client: MockClient((r) async {
        pedidas.add(r.url);
        return http.Response('', 404);
      }),
    );
    await s.init();
    expect(s.url, kPersonal ? pasada : '');
    expect(pedidas, hasLength(kPersonal && pasada.isNotEmpty ? 1 : 0));
  });

  test('sin dirección guardada, la newsletter usa la oficial', () async {
    SharedPreferences.setMockInitialValues({'newsletter.feedUrl': ''});
    final pedidas = <Uri>[];
    final n = NewsletterState(
      client: MockClient((r) async {
        pedidas.add(r.url);
        return http.Response('{"ediciones": []}', 200);
      }),
    );
    await n.init();
    // La versión personal pide además las ediciones por revisar.
    expect(pedidas.map((u) => '$u').toSet(), {
      NewsletterState.defaultFeedUrl,
      if (NewsletterState.defaultPrivateUrl.isNotEmpty)
        NewsletterState.defaultPrivateUrl,
    });
  });
}
