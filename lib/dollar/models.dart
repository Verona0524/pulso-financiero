/// Lectura del dólar que escribe el agente de Jhon (`dolar.json`).
/// Formato: docs/dolar-json.md.
library;

double? _num(Object? v) => v is num ? v.toDouble() : null;

String? _str(Object? v) {
  final s = v is String ? v.trim() : '';
  return s.isEmpty ? null : s;
}

Map<String, dynamic>? _map(Object? v) =>
    v is Map ? v.map((k, v) => MapEntry('$k', v)) : null;

List<String> _strings(Object? v) => [
  if (v is List)
    for (final s in v) ?_str(s),
];

enum Senal {
  comprar('COMPRAR'),
  vender('VENDER'),
  esperar('ESPERAR'),
  sinSenal('SIN SEÑAL');

  final String code;
  const Senal(this.code);

  static Senal? parse(Object? v) =>
      values.where((s) => s.code == v).firstOrNull;
}

/// Un día de la semana analizada.
class DiaDolar {
  final DateTime fecha;
  final double cierre;
  final double? apertura, maximo, minimo, cambio;
  const DiaDolar({
    required this.fecha,
    required this.cierre,
    this.apertura,
    this.maximo,
    this.minimo,
    this.cambio,
  });

  static DiaDolar? parse(Object? v) {
    final j = _map(v);
    final fecha = DateTime.tryParse('${j?['fecha']}');
    final cierre = _num(j?['cierre']);
    if (j == null || fecha == null || cierre == null) return null;
    return DiaDolar(
      fecha: fecha,
      cierre: cierre,
      apertura: _num(j['apertura']),
      maximo: _num(j['maximo']),
      minimo: _num(j['minimo']),
      cambio: _num(j['cambio']),
    );
  }
}

class LecturaDolar {
  /// JSON original, para guardarlo tal cual.
  final Map<String, dynamic> json;
  final DateTime generado;

  /// `true` = cierre de la semana; `false` = lectura del día.
  final bool semanal;
  final DateTime desde, hasta;
  final double cierre;
  final double? apertura, maximo, minimo;
  final ({DateTime fecha, double cambio})? mayorMovimiento;
  final ({double valor, String? hora})? internacional;
  final ({DateTime fecha, double valor})? trm;
  final String? titular, confianza, textoMd, aviso;
  final List<String> resumen, claves;
  final List<({String nombre, Uri? url})> fuentes;
  final Senal? senal;
  final List<DiaDolar> dias;

  const LecturaDolar._({
    required this.json,
    required this.generado,
    required this.semanal,
    required this.desde,
    required this.hasta,
    required this.cierre,
    required this.apertura,
    required this.maximo,
    required this.minimo,
    required this.mayorMovimiento,
    required this.internacional,
    required this.trm,
    required this.titular,
    required this.confianza,
    required this.textoMd,
    required this.aviso,
    required this.resumen,
    required this.claves,
    required this.fuentes,
    required this.senal,
    required this.dias,
  });

  /// Lanza [FormatException] si falta algo obligatorio (version, generado,
  /// periodo o cierre). Lo opcional que venga mal se ignora.
  factory LecturaDolar.fromJson(Map<String, dynamic> j) {
    if (j['version'] != 1) {
      throw FormatException(
        'Versión de dolar.json no soportada: ${j['version']}',
      );
    }
    final generado = DateTime.tryParse('${j['generado']}');
    if (generado == null) throw const FormatException('Falta "generado".');
    final per = _map(j['periodo']);
    final desde = DateTime.tryParse('${per?['desde']}');
    final hasta = DateTime.tryParse('${per?['hasta']}');
    final tipo = per?['tipo'];
    if (desde == null || hasta == null || (tipo != 'semana' && tipo != 'dia')) {
      throw const FormatException('Falta "periodo" (tipo, desde y hasta).');
    }
    final cierre = _num(j['cierre']);
    if (cierre == null) throw const FormatException('Falta "cierre".');

    final mov = _map(j['dia_mayor_movimiento']);
    final movFecha = DateTime.tryParse('${mov?['fecha']}');
    final movCambio = _num(mov?['cambio']);
    final inter = _map(j['referencia_internacional']);
    final interValor = _num(inter?['valor']);
    final trm = _map(j['trm']);
    final trmFecha = DateTime.tryParse('${trm?['fecha']}');
    final trmValor = _num(trm?['valor']);
    final dias = j['dias'], fuentes = j['fuentes'];
    return LecturaDolar._(
      json: j,
      generado: generado,
      semanal: tipo == 'semana',
      desde: desde,
      hasta: hasta,
      cierre: cierre,
      apertura: _num(j['apertura']),
      maximo: _num(j['maximo']),
      minimo: _num(j['minimo']),
      mayorMovimiento: movFecha == null || movCambio == null
          ? null
          : (fecha: movFecha, cambio: movCambio),
      internacional: interValor == null
          ? null
          : (valor: interValor, hora: _str(inter?['hora'])),
      trm: trmFecha == null || trmValor == null
          ? null
          : (fecha: trmFecha, valor: trmValor),
      titular: _str(j['titular']),
      confianza: _str(j['confianza']),
      textoMd: _str(j['texto_md']),
      aviso: _str(j['aviso']),
      resumen: _strings(j['resumen']),
      claves: _strings(j['claves']),
      fuentes: [
        if (fuentes is List)
          for (final f in fuentes)
            if (_str(_map(f)?['nombre']) case final n?)
              (nombre: n, url: Uri.tryParse('${_map(f)?['url']}')),
      ],
      senal: Senal.parse(j['senal']),
      dias: [
        if (dias is List)
          for (final d in dias) ?DiaDolar.parse(d),
      ],
    );
  }

  /// Identifica la lectura: dos descargas de la misma no se duplican.
  String get id => generado.toUtc().toIso8601String();

  /// Variación en pesos entre la apertura y el cierre del periodo.
  double? get cambio => apertura == null ? null : cierre - apertura!;
  double? get cambioPct =>
      apertura == null || apertura == 0 ? null : (cierre / apertura! - 1) * 100;

  /// Hora de Colombia (UTC-5 todo el año), sin importar el dispositivo.
  DateTime get generadoBogota =>
      generado.toUtc().subtract(const Duration(hours: 5));

  /// Una lectura semanal sirve hasta que debería salir la siguiente; la del
  /// día, hasta el día siguiente. Después se avisa que es vieja.
  bool vencida(DateTime ahora) =>
      ahora.difference(generado) >
      (semanal ? const Duration(days: 8) : const Duration(hours: 36));
}
