import 'dart:convert';

import 'package:http/http.dart' as http;
import 'package:material_ui/material_ui.dart' show ChangeNotifier;
import 'package:shared_preferences/shared_preferences.dart';

import '../version.dart';
import 'models.dart';

/// Estado del apartado Dólar (solo versión personal).
///
/// Las lecturas las escribe el agente de Jhon en `dolar.json`. La app las
/// descarga de [url] o se importan pegando el JSON, y guarda las últimas
/// [maxLecturas] en el dispositivo. No se mezclan con la newsletter.
class DollarState extends ChangeNotifier {
  final http.Client _http;
  final DateTime Function() clock;
  DollarState({http.Client? client, DateTime Function()? clock})
    : _http = client ?? http.Client(),
      clock = clock ?? DateTime.now;

  static const _kLecturas = 'dolar.lecturas';
  static const _kUrl = 'dolar.url';
  static const maxLecturas = 60;

  /// Dirección de las lecturas. Es secreta: no va en el código, se pasa al
  /// compilar la versión personal (`DOLAR_URL`, ver docs/dolar-json.md). La
  /// versión pública la ignora aunque se la pasen.
  static const defaultUrl = kPersonal
      ? String.fromEnvironment('DOLAR_URL')
      : '';

  /// De la más nueva a la más vieja.
  List<LecturaDolar> lecturas = [];
  String url = defaultUrl;
  bool loading = false;
  String? error;
  DateTime? _checked;

  LecturaDolar? get actual => lecturas.firstOrNull;

  Future<void> init() async {
    final prefs = await SharedPreferences.getInstance();
    // Sin dirección propia (o borrada) se usa la que trae la app.
    final saved = prefs.getString(_kUrl) ?? '';
    url = saved.isEmpty ? defaultUrl : saved;
    for (final s in prefs.getStringList(_kLecturas) ?? const <String>[]) {
      try {
        _add(LecturaDolar.fromJson(jsonDecode(s) as Map<String, dynamic>));
      } catch (_) {
        // Una lectura guardada dañada no tumba las demás.
      }
    }
    notifyListeners();
    await refresh();
  }

  void _add(LecturaDolar l) {
    lecturas = [l, ...lecturas.where((x) => x.id != l.id)]
      ..sort((a, b) => b.generado.compareTo(a.generado));
    if (lecturas.length > maxLecturas) {
      lecturas = lecturas.sublist(0, maxLecturas);
    }
  }

  /// Acepta una lectura (`dolar.json`) o una lista (`historial.json`).
  List<LecturaDolar> _parse(String text) {
    final Object? j;
    try {
      j = jsonDecode(text.trim());
    } on FormatException {
      throw const FormatException(
        'El texto no es un JSON válido. Copia el archivo dolar.json completo.',
      );
    }
    final items = j is List ? j : [j];
    if (items.isEmpty) throw const FormatException('No hay lecturas.');
    return [
      for (final it in items)
        if (it is Map)
          LecturaDolar.fromJson(it.map((k, v) => MapEntry('$k', v)))
        else
          throw const FormatException('Se esperaba una lectura del dólar.'),
    ];
  }

  Future<void> _save(List<LecturaDolar> nuevas) async {
    nuevas.forEach(_add);
    final prefs = await SharedPreferences.getInstance();
    await prefs.setStringList(_kLecturas, [
      for (final l in lecturas) jsonEncode(l.json),
    ]);
  }

  /// Importa el JSON pegado. Lanza [FormatException] si no sirve.
  Future<void> importar(String text) async {
    await _save(_parse(text));
    notifyListeners();
  }

  /// Cambia la dirección; vacía la quita. Lanza [FormatException] si no es
  /// una dirección https.
  Future<void> setUrl(String value) async {
    final v = value.trim();
    final u = Uri.tryParse(v);
    if (v.isNotEmpty && (u == null || u.scheme != 'https' || u.host.isEmpty)) {
      throw const FormatException('La dirección debe empezar por https://');
    }
    url = v;
    (await SharedPreferences.getInstance()).setString(_kUrl, v);
    notifyListeners();
    await refresh();
  }

  /// Al volver a la app: busca una lectura nueva como mucho cada 30 minutos.
  Future<void> refreshIfStale() async {
    final c = _checked;
    if (c != null && clock().difference(c).inMinutes < 30) return;
    await refresh();
  }

  Future<void> refresh() async {
    if (url.isEmpty || loading) return;
    loading = true;
    error = null;
    _checked = clock();
    notifyListeners();
    try {
      final res = await _http
          .get(Uri.parse(url))
          .timeout(const Duration(seconds: 20));
      if (res.statusCode != 200) {
        throw FormatException('La dirección respondió ${res.statusCode}.');
      }
      await _save(_parse(utf8.decode(res.bodyBytes)));
    } on FormatException catch (e) {
      error = e.message;
    } catch (_) {
      error = 'Sin conexión con la dirección de las lecturas.';
    } finally {
      loading = false;
      notifyListeners();
    }
  }
}
