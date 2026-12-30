import 'dart:convert';

import 'package:http/http.dart' as http;
import 'package:material_ui/material_ui.dart' show ChangeNotifier;
import 'package:shared_preferences/shared_preferences.dart';

import '../version.dart';
import 'models.dart';

/// Resultado de un intento de suscripción.
enum SuscripcionResultado {
  enviada, // el servicio recibió el correo y mandará la confirmación
  correoInvalido,
  sinAutorizacion,
  servicioNoConfigurado,
  error,
}

/// Una aparición anterior de una empresa en el archivo.
class AparicionAnterior {
  final Edicion edicion;
  final Empresa empresa;
  const AparicionAnterior(this.edicion, this.empresa);
}

/// Estado de la sección Newsletter.
///
/// Las ediciones salen de dos lugares:
/// 1. El **feed público** (`feedUrl`): un JSON en internet con las ediciones
///    ya publicadas. Es lo que ven todos los usuarios.
/// 2. Las **ediciones importadas** en el modo editor del dispositivo de Jhon.
///    Quedan como borrador hasta que él da "Publicar".
///
/// Solo se muestran al público las ediciones APROBADAS por el revisor y
/// publicadas. Las rechazadas no se pueden publicar.
class NewsletterState extends ChangeNotifier {
  final http.Client _http;
  NewsletterState({http.Client? client, String? privateUrl})
    : _http = client ?? http.Client(),
      privateUrl = privateUrl ?? defaultPrivateUrl;

  static const _kLocal = 'newsletter.local';
  static const _kFeedCache = 'newsletter.feedCache';
  static const _kPrivCache = 'newsletter.privCache';
  static const _kFeedUrl = 'newsletter.feedUrl';
  static const _kSubUrl = 'newsletter.subscribeUrl';
  static const _kEditor = 'newsletter.editor';
  static const _kSubscribed = 'newsletter.subscribedEmail';

  /// Dirección por defecto del feed público (servicios/publicar); se puede
  /// cambiar en el modo editor.
  static const defaultFeedUrl =
      'https://pulso-newsletter.pulso-financiero.workers.dev/feed.json';

  /// Endpoint de suscripción por defecto (servicio de correo con doble
  /// confirmación). Vacío hasta elegir el servicio.
  static const defaultSubscribeUrl = '';

  /// Ediciones que Jhon revisa en su versión antes de publicarlas. Van en la
  /// misma dirección secreta que sus lecturas del dólar; en la versión pública
  /// queda vacía y no se pide nada.
  static final defaultPrivateUrl = privadaDesde(
    kPersonal ? const String.fromEnvironment('DOLAR_URL') : '',
  );

  static String privadaDesde(String dolarUrl) => dolarUrl.isEmpty
      ? ''
      : '${Uri.parse(dolarUrl).resolve('ediciones.json')}';

  final String privateUrl;
  List<Edicion> _privadas = [];

  List<Edicion> _local = [];
  List<Edicion> _feed = [];
  String feedUrl = defaultFeedUrl;
  String subscribeUrl = defaultSubscribeUrl;
  bool editorMode = false;
  bool loading = false;
  String? error;
  String? subscribedEmail;

  Future<void> init() async {
    final prefs = await SharedPreferences.getInstance();
    // Vacía (o borrada en el editor) vuelve a la dirección oficial.
    final savedFeed = prefs.getString(_kFeedUrl) ?? '';
    feedUrl = savedFeed.isEmpty ? defaultFeedUrl : savedFeed;
    subscribeUrl = prefs.getString(_kSubUrl) ?? defaultSubscribeUrl;
    editorMode = prefs.getBool(_kEditor) ?? false;
    subscribedEmail = prefs.getString(_kSubscribed);
    _local = _decodeList(prefs.getStringList(_kLocal) ?? const []);
    final priv = privateUrl.isEmpty ? null : prefs.getString(_kPrivCache);
    if (priv != null) {
      try {
        _privadas = await _parseFeed(jsonDecode(priv), fetchLinks: false);
      } catch (_) {}
    }
    final cache = prefs.getString(_kFeedCache);
    if (cache != null) {
      try {
        _feed = await _parseFeed(jsonDecode(cache), fetchLinks: false);
      } catch (_) {}
    }
    notifyListeners();
    await refresh();
  }

  List<Edicion> _decodeList(List<String> raw) => [
    for (final s in raw) ?_tryParse(s),
  ];

  Edicion? _tryParse(String s) {
    try {
      return Edicion.fromJson(jsonDecode(s) as Map<String, dynamic>);
    } catch (_) {
      return null;
    }
  }

  /// `true` si solo la ve Jhon: está en su dirección secreta y no publicada.
  bool esPrivada(Edicion e) =>
      _privadas.any((x) => x.id == e.id) &&
      ![
        ..._feed,
        ..._local,
      ].any((x) => x.id == e.id && x.aprobada && x.publicada);

  /// Ediciones que muestra la app, de la más nueva a la más vieja. Si una ya
  /// se publicó, manda la publicada.
  List<Edicion> get publicadas {
    final byId = <String, Edicion>{
      for (final e in _privadas)
        if (e.aprobada) e.id: e,
    };
    for (final e in _feed) {
      if (e.aprobada && e.publicada) byId[e.id] = e;
    }
    for (final e in _local) {
      if (e.aprobada && e.publicada) byId[e.id] = e;
    }
    return byId.values.toList()..sort((a, b) => b.fecha.compareTo(a.fecha));
  }

  /// Borradores importados que aún no se publican (solo modo editor).
  List<Edicion> get borradores =>
      _local.where((e) => !e.publicada).toList()
        ..sort((a, b) => b.fecha.compareTo(a.fecha));

  /// Ediciones publicadas desde este dispositivo (para exportarlas al feed).
  List<Edicion> get publicadasLocales =>
      _local.where((e) => e.publicada).toList()
        ..sort((a, b) => b.fecha.compareTo(a.fecha));

  Edicion? get actual => publicadas.firstOrNull;

  /// Archivo: todas menos la actual, filtradas por empresa o fecha.
  List<Edicion> archivo([String query = '']) {
    final all = publicadas.skip(1);
    final q = _norm(query);
    if (q.isEmpty) return all.toList();
    return all.where((e) {
      final hay = [
        e.id,
        e.titulo,
        _fechaTexto(e.fecha),
        for (final c in e.empresas) ...[c.ticker, c.nombre],
      ].map(_norm).join(' ');
      return q.split(' ').every(hay.contains);
    }).toList();
  }

  /// La última vez que [ticker] apareció en una edición anterior a [antesDe].
  AparicionAnterior? aparicionAnterior(String ticker, DateTime antesDe) {
    for (final e in publicadas) {
      if (!e.fecha.isBefore(antesDe)) continue;
      final c = e.empresas.where((c) => c.ticker == ticker).firstOrNull;
      if (c != null) return AparicionAnterior(e, c);
    }
    return null;
  }

  Future<void> _refreshPrivadas() async {
    if (privateUrl.isEmpty) return;
    try {
      final url = Uri.parse(privateUrl);
      final res = await _http.get(url).timeout(const Duration(seconds: 20));
      // 404: todavía no hay ninguna para revisar.
      if (res.statusCode != 200) return;
      _privadas = await _parseFeed(
        jsonDecode(utf8.decode(res.bodyBytes)),
        base: url,
      );
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(
        _kPrivCache,
        jsonEncode([for (final e in _privadas) e.toJson()]),
      );
      notifyListeners();
    } catch (_) {
      // Quedan las guardadas; el error visible es el del feed público.
    }
  }

  Future<void> refresh() async {
    await Future.wait([_refreshPrivadas(), _refreshFeed()]);
  }

  Future<void> _refreshFeed() async {
    final url = feedUrl.trim();
    if (url.isEmpty) return;
    loading = true;
    error = null;
    notifyListeners();
    try {
      final res = await _http
          .get(Uri.parse(url))
          .timeout(const Duration(seconds: 20));
      if (res.statusCode != 200) {
        throw Exception('El feed respondió ${res.statusCode}');
      }
      final body = utf8.decode(res.bodyBytes);
      final decoded = jsonDecode(body);
      _feed = await _parseFeed(decoded, base: Uri.parse(url));
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(
        _kFeedCache,
        jsonEncode({
          'ediciones': [for (final e in _feed) e.toJson()],
        }),
      );
    } catch (e) {
      error = 'No se pudo descargar la newsletter: $e';
    } finally {
      loading = false;
      notifyListeners();
    }
  }

  /// Acepta tres formas de feed:
  /// - `{"ediciones": [ {edición}, ... ]}`
  /// - `{"ediciones": ["newsletter-2026-12-12.json", ...]}` (enlaces)
  /// - `[ ... ]` con cualquiera de las dos anteriores.
  /// En un feed público, una edición sin `"publicada"` cuenta como publicada.
  Future<List<Edicion>> _parseFeed(
    Object? decoded, {
    Uri? base,
    bool fetchLinks = true,
  }) async {
    final items = decoded is Map
        ? (decoded['ediciones'] as List? ?? const [])
        : (decoded is List ? decoded : const []);
    final out = <Edicion>[];
    for (final it in items) {
      try {
        Map<String, dynamic>? m;
        if (it is Map) {
          m = it.map((k, v) => MapEntry('$k', v));
        } else if (it is String && fetchLinks) {
          final u = base == null ? Uri.parse(it) : base.resolve(it);
          final r = await _http.get(u).timeout(const Duration(seconds: 20));
          if (r.statusCode == 200) {
            m = jsonDecode(utf8.decode(r.bodyBytes)) as Map<String, dynamic>;
          }
        }
        if (m == null) continue;
        m.putIfAbsent('publicada', () => true);
        // El audio puede venir como nombre de archivo, junto al feed.
        final audio = m['audio'];
        if (base != null && audio is String && audio.isNotEmpty) {
          m['audio'] = '${base.resolve(audio)}';
        }
        out.add(Edicion.fromJson(m));
      } catch (_) {
        // Una edición dañada no tumba el resto del feed.
      }
    }
    return out;
  }

  /// Importa una edición (JSON pegado o leído de un archivo) como borrador.
  /// Lanza [FormatException] si el texto no es una edición válida.
  Future<Edicion> importar(String jsonText) async {
    final Object? decoded;
    try {
      decoded = jsonDecode(jsonText.trim());
    } catch (_) {
      throw const FormatException(
        'El texto no es un JSON válido. Copia el archivo '
        'newsletter-AAAA-MM-DD.json completo.',
      );
    }
    if (decoded is! Map) {
      throw const FormatException('Se esperaba un objeto JSON con la edición.');
    }
    final e = Edicion.fromJson(decoded.map((k, v) => MapEntry('$k', v)))
        .copyWith(publicada: false);
    _local.removeWhere((x) => x.id == e.id);
    _local.add(e);
    await _saveLocal();
    notifyListeners();
    return e;
  }

  /// "Publicar": solo si el revisor la aprobó y pasa las revisiones.
  Future<void> publicar(Edicion e) async {
    if (!e.aprobada) {
      throw StateError(
        'El revisor no aprobó esta edición (estado: ${e.estado}). '
        'Las ediciones rechazadas nunca se publican.',
      );
    }
    final i = _local.indexWhere((x) => x.id == e.id);
    final pub = e.copyWith(publicada: true, publicadaEn: DateTime.now());
    if (i >= 0) {
      _local[i] = pub;
    } else {
      _local.add(pub);
    }
    await _saveLocal();
    notifyListeners();
  }

  Future<void> despublicar(Edicion e) async {
    final i = _local.indexWhere((x) => x.id == e.id);
    if (i < 0) return;
    _local[i] = Edicion.fromJson({..._local[i].toJson(), 'publicada': false});
    await _saveLocal();
    notifyListeners();
  }

  Future<void> eliminar(Edicion e) async {
    _local.removeWhere((x) => x.id == e.id);
    await _saveLocal();
    notifyListeners();
  }

  /// JSON del feed con las ediciones publicadas desde este dispositivo, listo
  /// para subir a la dirección pública.
  String exportarFeed() => const JsonEncoder.withIndent('  ').convert({
    'ediciones': [
      for (final e in publicadas)
        if (!esPrivada(e)) e.toJson(),
    ],
  });

  Future<void> _saveLocal() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setStringList(_kLocal, [
      for (final e in _local) jsonEncode(e.toJson()),
    ]);
  }

  Future<void> setEditorMode(bool on) async {
    editorMode = on;
    (await SharedPreferences.getInstance()).setBool(_kEditor, on);
    notifyListeners();
  }

  Future<void> setUrls({String? feed, String? subscribe}) async {
    final prefs = await SharedPreferences.getInstance();
    if (feed != null) {
      feedUrl = feed.trim();
      await prefs.setString(_kFeedUrl, feedUrl);
    }
    if (subscribe != null) {
      subscribeUrl = subscribe.trim();
      await prefs.setString(_kSubUrl, subscribeUrl);
    }
    notifyListeners();
    if (feed != null) await refresh();
  }

  static final _emailRe = RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]{2,}$');
  static bool correoValido(String s) => _emailRe.hasMatch(s.trim());

  /// Envía la suscripción al servicio de correo. Ese servicio manda el correo
  /// de confirmación (doble opt-in) y pone el enlace de baja en cada envío.
  Future<SuscripcionResultado> suscribir(
    String email, {
    required bool autoriza,
  }) async {
    final mail = email.trim().toLowerCase();
    if (!correoValido(mail)) return SuscripcionResultado.correoInvalido;
    if (!autoriza) return SuscripcionResultado.sinAutorizacion;
    if (subscribeUrl.trim().isEmpty) {
      return SuscripcionResultado.servicioNoConfigurado;
    }
    try {
      final res = await _http
          .post(
            Uri.parse(subscribeUrl.trim()),
            headers: {'Content-Type': 'application/json'},
            body: jsonEncode({
              'email': mail,
              'autorizacion_datos': true,
              'ley': '1581 de 2012',
              'fecha_autorizacion': DateTime.now().toUtc().toIso8601String(),
              'origen': 'app',
            }),
          )
          .timeout(const Duration(seconds: 20));
      if (res.statusCode < 200 || res.statusCode >= 300) {
        return SuscripcionResultado.error;
      }
      subscribedEmail = mail;
      (await SharedPreferences.getInstance()).setString(_kSubscribed, mail);
      notifyListeners();
      return SuscripcionResultado.enviada;
    } catch (_) {
      return SuscripcionResultado.error;
    }
  }
}

const _mesesLargos = [
  'enero',
  'febrero',
  'marzo',
  'abril',
  'mayo',
  'junio',
  'julio',
  'agosto',
  'septiembre',
  'octubre',
  'noviembre',
  'diciembre',
];

String _fechaTexto(DateTime d) =>
    '${d.day} de ${_mesesLargos[d.month - 1]} de ${d.year}';

/// "12 de diciembre de 2026".
String fechaEdicion(DateTime d) => _fechaTexto(d);

String _norm(String s) => s
    .toLowerCase()
    .replaceAll('á', 'a')
    .replaceAll('é', 'e')
    .replaceAll('í', 'i')
    .replaceAll('ó', 'o')
    .replaceAll('ú', 'u')
    .trim();
