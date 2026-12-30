/// Modelo de una edición de la newsletter de acciones.
///
/// La edición llega como un archivo `newsletter-AAAA-MM-DD.json` que generan
/// los agentes en la Mac (ver `docs/newsletter-json.md`). Las claves están en
/// español y en snake_case. Todo campo es opcional salvo `fecha`, `titulo` y
/// `empresas`, para que una edición incompleta se pueda ver igual.
library;

/// Etiqueta de valoración de una empresa.
enum Etiqueta {
  subvalorada('SUBVALORADA', 'Subvalorada'),
  precioJusto('PRECIO_JUSTO', 'Precio justo'),
  sobrevalorada('SOBREVALORADA', 'Sobrevalorada');

  final String code;
  final String label;
  const Etiqueta(this.code, this.label);

  static Etiqueta? parse(Object? v) {
    final s = '$v'
        .toUpperCase()
        .replaceAll(' ', '_')
        .replaceAll('Á', 'A')
        .replaceAll('É', 'E');
    for (final e in values) {
      if (s == e.code) return e;
    }
    if (s.contains('SUB') || s.contains('BARATA')) return subvalorada;
    if (s.contains('SOBRE') || s.contains('CARA')) return sobrevalorada;
    if (s.contains('JUSTO')) return precioJusto;
    return null;
  }

  /// La regla fija del analista (no depende de la IA):
  /// - SUBVALORADA si el precio está 15 % o más por debajo del escenario
  ///   base, o por debajo del pesimista.
  /// - SOBREVALORADA si está 15 % o más por encima del base, o por encima del
  ///   optimista.
  /// - PRECIO JUSTO en cualquier otro caso.
  static Etiqueta? fromRule({
    required double? precio,
    required double? pesimista,
    required double? base,
    required double? optimista,
  }) {
    if (precio == null || base == null || base <= 0) return null;
    if (precio <= base * 0.85 || (pesimista != null && precio < pesimista)) {
      return subvalorada;
    }
    if (precio >= base * 1.15 || (optimista != null && precio > optimista)) {
      return sobrevalorada;
    }
    return precioJusto;
  }
}

double? _d(Object? v) {
  if (v == null) return null;
  if (v is num) return v.toDouble();
  final s = '$v'.trim().replaceAll('%', '').replaceAll(r'$', '');
  if (s.isEmpty) return null;
  return double.tryParse(s);
}

String? _s(Object? v) {
  if (v == null) return null;
  final s = '$v'.trim();
  return s.isEmpty ? null : s;
}

/// Solo direcciones https completas; cualquier otra cosa se ignora.
String? _https(Object? v) {
  final u = Uri.tryParse(_s(v) ?? '');
  return u != null && u.isScheme('https') && u.host.isNotEmpty ? '$u' : null;
}

List<String> _list(Object? v) {
  if (v is List) return [for (final x in v) ?_s(x)];
  final s = _s(v);
  return s == null ? const [] : [s];
}

Map<String, dynamic> _map(Object? v) =>
    v is Map ? v.map((k, val) => MapEntry('$k', val)) : const {};

DateTime? _date(Object? v) {
  final s = _s(v);
  return s == null ? null : DateTime.tryParse(s);
}

/// Un indicador del bloque "El dólar en el mundo" (DXY, euro, petróleo...).
class Indicador {
  final String nombre;
  final double? valor;
  final double? cambioPct;
  final String? nota;
  const Indicador(this.nombre, {this.valor, this.cambioPct, this.nota});

  factory Indicador.fromJson(Map<String, dynamic> j) => Indicador(
    _s(j['nombre']) ?? '',
    valor: _d(j['valor']),
    cambioPct: _d(j['cambio_pct']),
    nota: _s(j['nota']),
  );

  Map<String, dynamic> toJson() => {
    'nombre': nombre,
    'valor': ?valor,
    'cambio_pct': ?cambioPct,
    'nota': ?nota,
  };
}

class BloqueDolar {
  final String resumen;
  final String queSignifica;
  final List<Indicador> indicadores;
  const BloqueDolar({
    this.resumen = '',
    this.queSignifica = '',
    this.indicadores = const [],
  });

  factory BloqueDolar.fromJson(Map<String, dynamic> j) => BloqueDolar(
    resumen: _s(j['resumen']) ?? '',
    queSignifica: _s(j['que_significa']) ?? '',
    indicadores: [
      for (final i in (j['indicadores'] as List? ?? const []))
        Indicador.fromJson(_map(i)),
    ],
  );

  Map<String, dynamic> toJson() => {
    'resumen': resumen,
    'que_significa': queSignifica,
    'indicadores': [for (final i in indicadores) i.toJson()],
  };
}

/// Uno de los 3 escenarios de valoración.
class Escenario {
  final String nombre; // pesimista, base u optimista
  final double? valor; // valor por acción
  final String? supuestos;
  const Escenario(this.nombre, this.valor, [this.supuestos]);

  factory Escenario.fromJson(Map<String, dynamic> j) =>
      Escenario(_s(j['nombre']) ?? '', _d(j['valor']), _s(j['supuestos']));

  Map<String, dynamic> toJson() => {
    'nombre': nombre,
    'valor': ?valor,
    'supuestos': ?supuestos,
  };
}

/// Un año de historia financiera (cifras en millones de la moneda).
class AnioFinanciero {
  final int anio;
  final double? ingresos, cajaLibre, capex, deuda, recompras;

  /// Lo que deja el negocio antes de intereses e impuestos. En las ediciones
  /// anteriores venía como `utilidad`.
  final double? utilidadOperativa;

  /// Lo que queda después de intereses e impuestos.
  final double? utilidadNeta;
  const AnioFinanciero(
    this.anio, {
    this.ingresos,
    this.utilidadOperativa,
    this.utilidadNeta,
    this.cajaLibre,
    this.capex,
    this.deuda,
    this.recompras,
  });

  factory AnioFinanciero.fromJson(Map<String, dynamic> j) => AnioFinanciero(
    (_d(j['anio']) ?? 0).toInt(),
    ingresos: _d(j['ingresos']),
    utilidadOperativa: _d(j['utilidad_operativa']) ?? _d(j['utilidad']),
    utilidadNeta: _d(j['utilidad_neta']),
    cajaLibre: _d(j['caja_libre']),
    capex: _d(j['capex']),
    deuda: _d(j['deuda']),
    recompras: _d(j['recompras']),
  );

  Map<String, dynamic> toJson() => {
    'anio': anio,
    'ingresos': ?ingresos,
    'utilidad_operativa': ?utilidadOperativa,
    'utilidad_neta': ?utilidadNeta,
    'caja_libre': ?cajaLibre,
    'capex': ?capex,
    'deuda': ?deuda,
    'recompras': ?recompras,
  };
}

class PuntoPrecio {
  final DateTime fecha;
  final double cierre;
  const PuntoPrecio(this.fecha, this.cierre);
}

/// Una de las 3 empresas de la semana.
class Empresa {
  final String ticker;
  final String nombre;
  final String? mercado;
  final String moneda;
  final Etiqueta? etiqueta;

  // Tabla de datos
  final double? precio;
  final double? cambioPct;
  final double? caidaDesdeMaximoPct;
  final double? perFuturo;
  final double? evEbitda;
  final double? margenBrutoPct;
  final double? margenOperativoPct;
  final double? margenNetoPct;
  final double? min52s;
  final double? max52s;

  // Texto
  final String queHace;
  final String quePaso;

  /// ¿El negocio está roto o es ruido pasajero?
  final String rotoORuido;
  final List<String> riesgos;

  /// Aclaraciones bajo la tabla de valor (opcional).
  final List<String> numerosLimpios;
  final List<String> loBueno;
  final List<String> loQuePreocupa;

  // Cuánto vale
  final double? tasaDescuentoPct;
  final List<Escenario> escenarios;
  final String calculoAlReves;
  final double? crecimientoImplicitoPct;
  final List<String> cifrasAVigilar;

  // Gráficas
  final List<AnioFinanciero> historia;
  final List<PuntoPrecio> precios52s;

  const Empresa({
    required this.ticker,
    required this.nombre,
    this.mercado,
    this.moneda = 'USD',
    this.etiqueta,
    this.precio,
    this.cambioPct,
    this.caidaDesdeMaximoPct,
    this.perFuturo,
    this.evEbitda,
    this.margenBrutoPct,
    this.margenOperativoPct,
    this.margenNetoPct,
    this.min52s,
    this.max52s,
    this.queHace = '',
    this.quePaso = '',
    this.rotoORuido = '',
    this.riesgos = const [],
    this.numerosLimpios = const [],
    this.loBueno = const [],
    this.loQuePreocupa = const [],
    this.tasaDescuentoPct,
    this.escenarios = const [],
    this.calculoAlReves = '',
    this.crecimientoImplicitoPct,
    this.cifrasAVigilar = const [],
    this.historia = const [],
    this.precios52s = const [],
  });

  Escenario? escenario(String nombre) => escenarios
      .where((e) => e.nombre.toLowerCase().startsWith(nombre))
      .firstOrNull;

  /// La etiqueta que da la regla fija con los números de la edición.
  Etiqueta? get etiquetaSegunRegla => Etiqueta.fromRule(
    precio: precio,
    pesimista: escenario('pesim')?.valor,
    base: escenario('base')?.valor,
    optimista: escenario('optim')?.valor,
  );

  factory Empresa.fromJson(Map<String, dynamic> j) {
    final rango = _map(j['rango_52s']);
    final val = _map(j['valoracion']);
    return Empresa(
      ticker: (_s(j['ticker']) ?? '').toUpperCase(),
      nombre: _s(j['nombre']) ?? _s(j['ticker']) ?? '',
      mercado: _s(j['mercado']),
      moneda: _s(j['moneda']) ?? 'USD',
      etiqueta: Etiqueta.parse(j['etiqueta']),
      precio: _d(j['precio']),
      cambioPct: _d(j['cambio_pct']),
      caidaDesdeMaximoPct: _d(j['caida_desde_maximo_pct']),
      perFuturo: _d(j['per_futuro']),
      evEbitda: _d(j['ev_ebitda']),
      margenBrutoPct: _d(j['margen_bruto_pct']),
      margenOperativoPct: _d(j['margen_operativo_pct']),
      margenNetoPct: _d(j['margen_neto_pct']),
      min52s: _d(rango['min']),
      max52s: _d(rango['max']),
      queHace: _s(j['que_hace']) ?? '',
      quePaso: _s(j['que_paso']) ?? '',
      rotoORuido: _s(j['roto_o_ruido']) ?? '',
      riesgos: _list(j['riesgos']),
      numerosLimpios: _list(j['numeros_limpios']),
      loBueno: _list(j['lo_bueno']),
      loQuePreocupa: _list(j['lo_que_preocupa']),
      tasaDescuentoPct: _d(val['tasa_descuento_pct']),
      escenarios: [
        for (final e in (val['escenarios'] as List? ?? const []))
          Escenario.fromJson(_map(e)),
      ],
      calculoAlReves: _s(j['calculo_al_reves']) ?? '',
      crecimientoImplicitoPct: _d(j['crecimiento_implicito_pct']),
      cifrasAVigilar: _list(j['cifras_a_vigilar']),
      historia: [
        for (final h in (j['historia'] as List? ?? const []))
          AnioFinanciero.fromJson(_map(h)),
      ]..sort((a, b) => a.anio.compareTo(b.anio)),
      precios52s: [
        for (final p in (j['precios_52s'] as List? ?? const []))
          if (_date(_map(p)['fecha']) != null && _d(_map(p)['cierre']) != null)
            PuntoPrecio(_date(_map(p)['fecha'])!, _d(_map(p)['cierre'])!),
      ]..sort((a, b) => a.fecha.compareTo(b.fecha)),
    );
  }

  Map<String, dynamic> toJson() => {
    'ticker': ticker,
    'nombre': nombre,
    'mercado': ?mercado,
    'moneda': moneda,
    'etiqueta': ?etiqueta?.code,
    'precio': ?precio,
    'cambio_pct': ?cambioPct,
    'caida_desde_maximo_pct': ?caidaDesdeMaximoPct,
    'per_futuro': ?perFuturo,
    'ev_ebitda': ?evEbitda,
    'margen_bruto_pct': ?margenBrutoPct,
    'margen_operativo_pct': ?margenOperativoPct,
    'margen_neto_pct': ?margenNetoPct,
    if (min52s != null || max52s != null)
      'rango_52s': {'min': ?min52s, 'max': ?max52s},
    'que_hace': queHace,
    'que_paso': quePaso,
    if (rotoORuido.isNotEmpty) 'roto_o_ruido': rotoORuido,
    if (riesgos.isNotEmpty) 'riesgos': riesgos,
    if (numerosLimpios.isNotEmpty) 'numeros_limpios': numerosLimpios,
    'lo_bueno': loBueno,
    'lo_que_preocupa': loQuePreocupa,
    'valoracion': {
      'tasa_descuento_pct': ?tasaDescuentoPct,
      'escenarios': [for (final e in escenarios) e.toJson()],
    },
    'calculo_al_reves': calculoAlReves,
    'crecimiento_implicito_pct': ?crecimientoImplicitoPct,
    'cifras_a_vigilar': cifrasAVigilar,
    'historia': [for (final h in historia) h.toJson()],
    'precios_52s': [
      for (final p in precios52s)
        {
          'fecha': p.fecha.toIso8601String().substring(0, 10),
          'cierre': p.cierre,
        },
    ],
  };
}

/// Una edición completa de la newsletter.
class Edicion {
  final DateTime fecha;

  /// Estado que dio el revisor: solo "APROBADA" se puede publicar.
  final String estado;
  final String titulo;
  final String subtitulo;
  final List<String> semanaEn3Lineas;
  final BloqueDolar dolar;
  final List<Empresa> empresas;
  final String leccionTitulo;
  final String leccionTexto;
  final String cierre;

  /// Dirección https del audio con la edición leída, si ya se grabó.
  final String? audio;

  /// `true` cuando Jhon dio "Publicar" (o viene así en el feed público).
  final bool publicada;
  final DateTime? publicadaEn;

  const Edicion({
    required this.fecha,
    this.estado = 'APROBADA',
    required this.titulo,
    this.subtitulo = '',
    this.semanaEn3Lineas = const [],
    this.dolar = const BloqueDolar(),
    this.empresas = const [],
    this.leccionTitulo = '',
    this.leccionTexto = '',
    this.cierre = '',
    this.audio,
    this.publicada = false,
    this.publicadaEn,
  });

  /// Identificador estable: la fecha de la edición (una por semana).
  String get id => fecha.toIso8601String().substring(0, 10);

  bool get aprobada => estado.toUpperCase().startsWith('APROBADA');

  Edicion copyWith({bool? publicada, DateTime? publicadaEn}) => Edicion(
    fecha: fecha,
    estado: estado,
    titulo: titulo,
    subtitulo: subtitulo,
    semanaEn3Lineas: semanaEn3Lineas,
    dolar: dolar,
    empresas: empresas,
    leccionTitulo: leccionTitulo,
    leccionTexto: leccionTexto,
    cierre: cierre,
    audio: audio,
    publicada: publicada ?? this.publicada,
    publicadaEn: publicadaEn ?? this.publicadaEn,
  );

  /// Lee una edición. Lanza [FormatException] con un mensaje en español si
  /// falta algo indispensable.
  factory Edicion.fromJson(Map<String, dynamic> j) {
    final fecha = _date(j['fecha']);
    if (fecha == null) {
      throw const FormatException('Falta "fecha" (AAAA-MM-DD) en la edición.');
    }
    final titulo = _s(j['titulo']);
    if (titulo == null) {
      throw const FormatException('Falta "titulo" en la edición.');
    }
    final empresas = [
      for (final e in (j['empresas'] as List? ?? const []))
        Empresa.fromJson(_map(e)),
    ];
    if (empresas.isEmpty) {
      throw const FormatException('La edición no trae "empresas".');
    }
    final leccion = _map(j['leccion']);
    return Edicion(
      fecha: fecha,
      estado: (_s(j['estado']) ?? 'APROBADA').toUpperCase(),
      titulo: titulo,
      subtitulo: _s(j['subtitulo']) ?? '',
      semanaEn3Lineas: _list(j['semana_en_3_lineas']),
      dolar: BloqueDolar.fromJson(_map(j['dolar'])),
      empresas: empresas,
      leccionTitulo: _s(leccion['titulo']) ?? '',
      leccionTexto: _s(leccion['texto']) ?? '',
      cierre: _s(j['cierre']) ?? '',
      audio: _https(j['audio']),
      publicada: j['publicada'] == true,
      publicadaEn: _date(j['publicada_en']),
    );
  }

  Map<String, dynamic> toJson() => {
    'version': 1,
    'fecha': id,
    'estado': estado,
    'titulo': titulo,
    'subtitulo': subtitulo,
    'semana_en_3_lineas': semanaEn3Lineas,
    'dolar': dolar.toJson(),
    'empresas': [for (final e in empresas) e.toJson()],
    'leccion': {'titulo': leccionTitulo, 'texto': leccionTexto},
    'cierre': cierre,
    'audio': ?audio,
    'publicada': publicada,
    if (publicadaEn != null) 'publicada_en': publicadaEn!.toIso8601String(),
  };

  /// Revisiones que la app hace antes de dejar publicar. Devuelve una lista
  /// de problemas; vacía si todo está bien.
  List<String> revisar() {
    final out = <String>[];
    if (!aprobada) {
      out.add(
        'El revisor no aprobó esta edición (estado: $estado). '
        'Las ediciones rechazadas nunca se publican.',
      );
    }
    if (empresas.length != 3) {
      out.add('La edición trae ${empresas.length} empresas; se esperan 3.');
    }
    for (final e in empresas) {
      if (e.ticker.isEmpty) out.add('Una empresa no tiene ticker.');
      if (e.etiqueta == null) out.add('${e.ticker}: falta la etiqueta.');
      final regla = e.etiquetaSegunRegla;
      if (regla != null && e.etiqueta != null && regla != e.etiqueta) {
        out.add(
          '${e.ticker}: la etiqueta dice "${e.etiqueta!.label}", pero con el '
          'precio y el escenario base la regla da "${regla.label}".',
        );
      }
    }
    return out;
  }
}
