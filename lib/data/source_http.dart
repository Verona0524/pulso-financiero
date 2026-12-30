import 'dart:async';
import 'dart:convert';

import 'package:http/http.dart' as http;

/// Fallo al pedir datos a una fuente.
class SourceException implements Exception {
  final String message;

  /// true si nadie contestó (sin internet, sin DNS, tiempo agotado); false si
  /// la fuente contestó con un error o con algo que no se entiende.
  final bool noResponse;
  const SourceException(this.message, {this.noResponse = false});
  @override
  String toString() => message;
}

/// Tiempo máximo de espera por intento. Corto a propósito: si una fuente no
/// contesta, la app no debe quedarse dando vueltas.
const sourceTimeout = Duration(seconds: 10);

/// Pide [uri] y reintenta una vez los fallos pasajeros (429, 5xx o conexión
/// cortada). Un tiempo agotado no se repite.
Future<http.Response> sourceGet(
  http.Client client,
  Uri uri, {
  bool head = false,
  Map<String, String>? headers,
  Duration timeout = sourceTimeout,
  Duration retryWait = const Duration(seconds: 1),
}) async {
  for (var i = 0; ; i++) {
    final last = i >= 1;
    try {
      final res =
          await (head
                  ? client.head(uri, headers: headers)
                  : client.get(uri, headers: headers))
              .timeout(timeout);
      if (res.statusCode == 200) return res;
      final passing = res.statusCode == 429 || res.statusCode >= 500;
      if (last || !passing) {
        throw SourceException('${uri.host} respondió ${res.statusCode}');
      }
    } on SourceException {
      rethrow;
    } on TimeoutException {
      throw SourceException('${uri.host} no contestó', noResponse: true);
    } catch (e) {
      if (last) throw SourceException('${uri.host}: $e', noResponse: true);
    }
    await Future<void>.delayed(retryWait);
  }
}

Future<String> sourceText(
  http.Client client,
  Uri uri, {
  Map<String, String>? headers,
  Duration timeout = sourceTimeout,
  Duration retryWait = const Duration(seconds: 1),
}) async {
  final res = await sourceGet(
    client,
    uri,
    headers: headers,
    timeout: timeout,
    retryWait: retryWait,
  );
  return utf8.decode(res.bodyBytes, allowMalformed: true);
}
