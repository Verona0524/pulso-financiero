import 'dart:async';
import 'dart:io';

import 'package:audio_session/audio_session.dart';
import 'package:http/http.dart' as http;
import 'package:just_audio/just_audio.dart';
import 'package:material_ui/material_ui.dart' show ChangeNotifier;
import 'package:path_provider/path_provider.dart';

/// Lo mínimo que la app necesita de un reproductor.
abstract class MotorAudio {
  /// Deja listo el audio de [url] y devuelve cuánto dura.
  Future<Duration?> abrir(String url);
  void reproducir();
  Future<void> pausar();
  Future<void> irA(Duration d);
  Future<void> velocidad(double v);
  Stream<Duration> get posicion;
  Stream<bool> get sonando;
  Stream<void> get termino;
}

/// Baja el audio una vez, lo guarda en el teléfono y lo reproduce desde ahí:
/// así se puede volver a oír sin internet.
class MotorJustAudio implements MotorAudio {
  final _player = AudioPlayer();

  @override
  Future<Duration?> abrir(String url) async {
    // Modo voz: suena aunque el iPhone esté en silencio y se pausa con llamadas.
    final sesion = await AudioSession.instance;
    await sesion.configure(const AudioSessionConfiguration.speech());
    final archivo = await _bajar(Uri.parse(url));
    return _player.setFilePath(archivo.path);
  }

  Future<File> _bajar(Uri url) async {
    final base = await getApplicationCacheDirectory();
    final carpeta = Directory('${base.path}/newsletter-audio');
    // Cada grabación tiene un nombre distinto, así que una guardada sirve.
    final archivo = File('${carpeta.path}/${url.pathSegments.last}');
    if (await archivo.exists()) return archivo;
    final res = await http.get(url).timeout(const Duration(seconds: 90));
    if (res.statusCode != 200 || res.bodyBytes.isEmpty) {
      throw HttpException('El audio respondió ${res.statusCode}');
    }
    if (await carpeta.exists()) await carpeta.delete(recursive: true);
    await carpeta.create(recursive: true);
    final parcial = File('${archivo.path}.parcial');
    await parcial.writeAsBytes(res.bodyBytes, flush: true);
    return parcial.rename(archivo.path);
  }

  @override
  void reproducir() => unawaited(_player.play());
  @override
  Future<void> pausar() => _player.pause();
  @override
  Future<void> irA(Duration d) => _player.seek(d);
  @override
  Future<void> velocidad(double v) => _player.setSpeed(v);
  @override
  Stream<Duration> get posicion => _player.positionStream;
  @override
  Stream<bool> get sonando => _player.playingStream;
  @override
  Stream<void> get termino => _player.processingStateStream.where(
    (s) => s == ProcessingState.completed,
  );
}

/// Lee una edición a la vez. Vive fuera de la pantalla para que siga sonando
/// al cambiar de pestaña.
class Narrador extends ChangeNotifier {
  static final instance = Narrador();

  final MotorAudio Function() _crear;
  Narrador({MotorAudio Function()? motor})
    : _crear = motor ?? MotorJustAudio.new;

  static const velocidades = [1.0, 1.25, 1.5, 0.85];
  static const salto = Duration(seconds: 15);

  MotorAudio? _motor;
  String? _url;
  bool cargando = false;
  bool sonando = false;
  bool error = false;
  Duration posicion = Duration.zero;
  Duration duracion = Duration.zero;
  double velocidad = 1;

  bool es(String url) => _url == url;

  MotorAudio _listo() {
    final hay = _motor;
    if (hay != null) return hay;
    final m = _motor = _crear();
    m.posicion.listen((d) {
      posicion = d > duracion ? duracion : d;
      notifyListeners();
    });
    m.sonando.listen((b) {
      sonando = b;
      notifyListeners();
    });
    m.termino.listen((_) async {
      await m.pausar();
      await m.irA(Duration.zero);
    });
    return m;
  }

  /// Empieza, pausa o continúa el audio de [url].
  Future<void> alternar(String url) async {
    if (cargando) return;
    final m = _listo();
    if (es(url) && !error) {
      sonando ? await m.pausar() : m.reproducir();
      return;
    }
    _url = url;
    cargando = true;
    error = false;
    posicion = duracion = Duration.zero;
    notifyListeners();
    try {
      if (sonando) await m.pausar();
      duracion = await m.abrir(url) ?? Duration.zero;
      await m.velocidad(velocidad);
      m.reproducir();
    } catch (_) {
      error = true;
    } finally {
      cargando = false;
      notifyListeners();
    }
  }

  Future<void> irA(Duration d) async {
    final tope = d < Duration.zero
        ? Duration.zero
        : (d > duracion ? duracion : d);
    await _motor?.irA(tope);
  }

  Future<void> saltar(Duration d) => irA(posicion + d);

  Future<void> cambiarVelocidad() async {
    final i = velocidades.indexOf(velocidad);
    velocidad = velocidades[(i + 1) % velocidades.length];
    notifyListeners();
    await _motor?.velocidad(velocidad);
  }
}
