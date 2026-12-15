import 'dart:math' as math;

import 'engine.dart';
import 'params.dart';

String _uvt(double pesos) => '${fmtNumUvt(pesos / coUvt)} UVT';
String fmtNumUvt(double x) => x.toStringAsFixed(1).replaceAll('.', ',');

/// Aportes del trabajador en Colombia: (salud, pensión, fondo de solidaridad).
(double, double, double) _coAportes(double ibc) {
  final base = ibc.clamp(coSmmlv, 25 * coSmmlv).toDouble();
  final s = base / coSmmlv;
  final fsp = s < 4
      ? 0.0
      : s < 16
      ? 0.01
      : s < 17
      ? 0.012
      : s < 18
      ? 0.014
      : s < 19
      ? 0.016
      : s < 20
      ? 0.018
      : 0.02;
  return (base * 0.04, base * 0.04, base * fsp);
}

/// Retención en la fuente mensual por salarios (procedimiento 1, simplificado).
double coRetencion(
  double ingreso,
  double incr, {
  double deducciones = 0,
  double exentas = 0,
}) {
  final neto = math.max(0.0, ingreso - incr);
  final sub = math.max(0.0, neto - deducciones - exentas);
  final exenta25 = math.min(sub * 0.25, 790 / 12 * coUvt);
  final limite = math.min(neto * 0.40, 1340 / 12 * coUvt);
  final beneficios = math.min(deducciones + exentas + exenta25, limite);
  final base = math.max(0.0, neto - beneficios);
  return uvtTable(base / coUvt, coRetefuenteUvt) * coUvt;
}

/// IVA con la tasa de un país.
Calc _iva(
  String id,
  String country,
  String nombre,
  double tasa,
  List<Source> src,
) => Calc(
  id,
  '$nombre: agregar o quitar',
  'Precio con y sin $nombre (${pctLabel(tasa)} %)',
  Cat.impuestos,
  [
    money('valor', 'Valor', 100000),
    choice('modo', 'El valor', const [
      'No incluye el impuesto',
      'Ya incluye el impuesto',
    ]),
  ],
  (v) {
    final base = v.i('modo') == 0 ? v['valor'] : v['valor'] / (1 + tasa);
    return Out(
      'Total con $nombre',
      v.m(base * (1 + tasa)),
      rows: [('Base', v.m(base)), (nombre, v.m(base * tasa))],
    );
  },
  countries: {country},
  keywords: 'iva igv impuesto ventas $nombre',
  sources: src,
);

/// Calculadoras con reglas y cifras de cada país.
final paisesCalcs = <Calc>[
  // ═════════════ Colombia ═════════════
  Calc(
    'co-salario-neto',
    'Salario neto en Colombia',
    'Lo que te llega: salud, pensión, solidaridad y retención',
    Cat.laboral,
    [
      money('salario', 'Salario mensual', 6000000),
      money('otros', 'Otros pagos salariales (horas extra, comisiones)', 0),
      money('dep', 'Dependientes: deducción mensual (hasta 10 %)', 0),
      money('prepagada', 'Medicina prepagada mensual', 0),
      money('vivienda', 'Intereses de crédito de vivienda al mes', 0),
      money('afc', 'Aportes voluntarios AFC o pensión', 0),
    ],
    (v) {
      final s = v['salario'] + v['otros'];
      final aux = v['salario'] <= 2 * coSmmlv ? coAuxTransporte : 0.0;
      final (sal, pen, fsp) = _coAportes(s);
      final ded =
          math.min(v['dep'], math.min(s * 0.1, 32 * coUvt)) +
          math.min(v['prepagada'], 16 * coUvt) +
          math.min(v['vivienda'], 100 * coUvt);
      final exentas = math.min(v['afc'], s * 0.3);
      final rete = coRetencion(
        s,
        sal + pen + fsp,
        deducciones: ded,
        exentas: exentas,
      );
      final neto = s + aux - sal - pen - fsp - rete - v['afc'];
      return Out(
        'Salario neto',
        v.m(neto),
        rows: [
          if (aux > 0) ('Auxilio de transporte', v.m(aux)),
          ('Salud (4 %)', v.m(sal)),
          ('Pensión (4 %)', v.m(pen)),
          if (fsp > 0) ('Fondo de solidaridad', v.m(fsp)),
          ('Retención en la fuente', v.m(rete)),
          if (v['afc'] > 0) ('Aporte voluntario', v.m(v['afc'])),
        ],
        note: 'Retención por procedimiento 1 con renta exenta del 25 % y límite del 40 %. Tu empleador puede usar el procedimiento 2.',
      );
    },
    countries: {'CO'},
    keywords: 'salario neto nomina colombia descuentos salud pension retencion sueldo',
    sources: coSourcesRete,
  ),
  Calc(
    'co-costo-empleado',
    'Costo de un empleado en Colombia',
    'Salario más prestaciones, seguridad social y parafiscales',
    Cat.laboral,
    [
      money('salario', 'Salario mensual', coSmmlv),
      choice('exonerada', 'Empresa exonerada de salud, SENA e ICBF', const [
        'Sí (persona jurídica, salario < 10 SMMLV)',
        'No',
      ]),
      choice('arl', 'Riesgo ARL', const [
        'I (0,522 %)',
        'II (1,044 %)',
        'III (2,436 %)',
        'IV (4,35 %)',
        'V (6,96 %)',
      ]),
    ],
    (v) {
      final s = v['salario'];
      final aux = s <= 2 * coSmmlv ? coAuxTransporte : 0.0;
      final exo = v.i('exonerada') == 0 && s < 10 * coSmmlv;
      final arl = [0.00522, 0.01044, 0.02436, 0.0435, 0.0696][v.i('arl')];
      final ss = s * (0.12 + arl + (exo ? 0 : 0.085));
      final para = s * (0.04 + (exo ? 0 : 0.05));
      final prest = (s + aux) * (0.0833 + 0.0833 + 0.01) + s * 0.0417;
      final total = s + aux + ss + para + prest;
      return Out(
        'Costo mensual total',
        v.m(total),
        rows: [
          ('Salario + auxilio', v.m(s + aux)),
          ('Seguridad social (pensión, ARL${exo ? '' : ', salud'})', v.m(ss)),
          ('Caja de compensación${exo ? '' : ', SENA e ICBF'}', v.m(para)),
          (
            'Prestaciones (prima, cesantías, intereses, vacaciones)',
            v.m(prest),
          ),
          ('Factor sobre el salario', '${v.n(total / s, dec: 2)}x'),
          ('Costo anual', v.m(total * 12)),
        ],
      );
    },
    countries: {'CO'},
    keywords: 'costo empleado nomina empleador prestaciones parafiscales colombia contratar',
    sources: coSources,
  ),
  Calc(
    'co-prima',
    'Prima de servicios',
    'Lo que te pagan en junio y diciembre',
    Cat.laboral,
    [
      money('salario', 'Salario mensual', coSmmlv),
      int_('dias', 'Días trabajados en el semestre', 180, suffix: 'días'),
    ],
    (v) {
      final aux = v['salario'] <= 2 * coSmmlv ? coAuxTransporte : 0.0;
      return Out(
        'Prima',
        v.m((v['salario'] + aux) * v.i('dias') / 360),
        rows: [if (aux > 0) ('Incluye auxilio de transporte', v.m(aux))],
      );
    },
    countries: {'CO'},
    keywords: 'prima de servicios junio diciembre',
    sources: coSources,
  ),
  Calc(
    'co-cesantias',
    'Cesantías e intereses',
    'Cesantías del año y sus intereses del 12 %',
    Cat.laboral,
    [
      money('salario', 'Salario mensual', coSmmlv),
      int_('dias', 'Días trabajados en el año', 360, suffix: 'días'),
    ],
    (v) {
      final aux = v['salario'] <= 2 * coSmmlv ? coAuxTransporte : 0.0;
      final c = (v['salario'] + aux) * v.i('dias') / 360;
      final i = c * v.i('dias') * 0.12 / 360;
      return Out(
        'Cesantías',
        v.m(c),
        rows: [('Intereses sobre cesantías', v.m(i)), ('Total', v.m(c + i))],
      );
    },
    countries: {'CO'},
    keywords: 'cesantias intereses fondo febrero enero',
    sources: coSources,
  ),
  Calc(
    'co-vacaciones',
    'Vacaciones',
    'Días acumulados y su valor',
    Cat.laboral,
    [
      money('salario', 'Salario mensual', coSmmlv),
      int_('dias', 'Días trabajados sin vacaciones', 360, suffix: 'días'),
    ],
    (v) {
      final d = v.i('dias') * 15 / 360;
      return Out(
        'Valor de las vacaciones',
        v.m(v['salario'] * v.i('dias') / 720),
        rows: [('Días hábiles acumulados', v.n(d, dec: 1))],
      );
    },
    countries: {'CO'},
    keywords: 'vacaciones dias habiles compensadas',
    sources: coSources,
  ),
  Calc(
    'co-liquidacion',
    'Liquidación de contrato',
    'Prima, cesantías, intereses y vacaciones al terminar',
    Cat.laboral,
    [
      money('salario', 'Salario mensual', 2500000),
      int_('anio', 'Días trabajados en el año', 200, suffix: 'días'),
      int_('semestre', 'Días trabajados en el semestre', 20, suffix: 'días'),
      int_('vac', 'Días trabajados sin vacaciones', 200, suffix: 'días'),
      money('pendiente', 'Salario pendiente', 0),
    ],
    (v) {
      final aux = v['salario'] <= 2 * coSmmlv ? coAuxTransporte : 0.0;
      final base = v['salario'] + aux;
      final ces = base * v.i('anio') / 360;
      final intc = ces * v.i('anio') * 0.12 / 360;
      final prima = base * v.i('semestre') / 360;
      final vac = v['salario'] * v.i('vac') / 720;
      return Out(
        'Total liquidación',
        v.m(ces + intc + prima + vac + v['pendiente']),
        rows: [
          ('Cesantías', v.m(ces)),
          ('Intereses de cesantías', v.m(intc)),
          ('Prima', v.m(prima)),
          ('Vacaciones', v.m(vac)),
          if (v['pendiente'] > 0) ('Salario pendiente', v.m(v['pendiente'])),
        ],
        note: 'No incluye indemnización: usa la calculadora de despido sin justa causa.',
      );
    },
    countries: {'CO'},
    keywords: 'liquidacion renuncia terminacion contrato finiquito',
    sources: coSources,
  ),
  Calc(
    'co-indemnizacion',
    'Indemnización por despido sin justa causa',
    'Artículo 64 del Código Sustantivo del Trabajo',
    Cat.laboral,
    [
      money('salario', 'Salario mensual', 3000000),
      choice('tipo', 'Contrato', const [
        'Término indefinido',
        'Término fijo',
        'Obra o labor',
      ]),
      years('anios', 'Tiempo trabajado (indefinido)', 3),
      months('faltan', 'Meses que faltaban (fijo u obra)', 4),
    ],
    (v) {
      final dia = v['salario'] / 30;
      double ind;
      if (v.i('tipo') == 0) {
        final alto = v['salario'] >= 10 * coSmmlv;
        final a = v['anios'];
        ind =
            (alto ? 20 : 30) * dia +
            math.max(0, a - 1) * (alto ? 15 : 20) * dia;
      } else {
        ind = v['salario'] * v.i('faltan');
        if (v.i('tipo') == 2) ind = math.max(ind, 15 * dia);
      }
      return Out(
        'Indemnización',
        v.m(ind),
        rows: [('Equivale a días de salario', v.n(ind / dia, dec: 1))],
      );
    },
    countries: {'CO'},
    keywords: 'indemnizacion despido sin justa causa articulo 64',
    sources: coSourcesLaboral,
  ),
  Calc(
    'co-horas-extra',
    'Horas extra y recargos',
    'Con los recargos de la reforma laboral vigentes',
    Cat.laboral,
    [
      money('salario', 'Salario mensual', coSmmlv),
      number('hed', 'Horas extra diurnas', 10, suffix: 'h'),
      number('hen', 'Horas extra nocturnas', 0, suffix: 'h'),
      number('rn', 'Horas ordinarias nocturnas', 0, suffix: 'h'),
      number('dom', 'Horas en domingo o festivo', 8, suffix: 'h'),
    ],
    (v) {
      final h = v['salario'] / (coHorasSemana * 5);
      final hed = v['hed'] * h * (1 + coHoraExtraDiurna);
      final hen = v['hen'] * h * (1 + coHoraExtraNocturna);
      final rn = v['rn'] * h * coRecargoNocturno;
      final dom = v['dom'] * h * (1 + coRecargoDominical);
      return Out(
        'Total a recibir',
        v.m(hed + hen + rn + dom),
        rows: [
          ('Valor hora ordinaria', v.m(h)),
          ('Extras diurnas (+25 %)', v.m(hed)),
          ('Extras nocturnas (+75 %)', v.m(hen)),
          ('Recargo nocturno (35 %)', v.m(rn)),
          ('Dominical o festivo (+90 %)', v.m(dom)),
        ],
        note: 'Jornada de 42 horas semanales desde el 15 de julio de 2026. El recargo dominical sube a 100 % el 1 de julio de 2027.',
      );
    },
    countries: {'CO'},
    keywords: 'horas extra recargo nocturno dominical festivo reforma laboral',
    sources: coSourcesLaboral,
  ),
  Calc(
    'co-retencion-salarios',
    'Retención en la fuente por salarios',
    'Tabla del artículo 383 del Estatuto Tributario',
    Cat.impuestos,
    [money('base', 'Base gravable mensual (ya depurada)', 8000000)],
    (v) {
      final uvt = v['base'] / coUvt;
      final r = uvtTable(uvt, coRetefuenteUvt) * coUvt;
      return Out(
        'Retención mensual',
        v.m(r),
        rows: [
          ('Base en UVT', _uvt(v['base'])),
          (
            'Tarifa marginal',
            v.p(
              coRetefuenteUvt
                  .lastWhere(
                    (t) => uvt > t.$1,
                    orElse: () => coRetefuenteUvt.first,
                  )
                  .$2,
              dec: 0,
            ),
          ),
          ('Tarifa efectiva', v.p(r / v['base'])),
        ],
        note: 'Para calcular desde el salario bruto usa "Salario neto en Colombia".',
      );
    },
    countries: {'CO'},
    keywords: 'retencion en la fuente salarios articulo 383 dian',
    sources: coSourcesRete,
  ),
  Calc(
    'co-declarar-renta',
    '¿Debo declarar renta?',
    'Topes por el año gravable 2026 (se declara en 2027)',
    Cat.impuestos,
    [
      money('patrimonio', 'Patrimonio bruto al 31 de diciembre', 150000000),
      money('ingresos', 'Ingresos brutos del año', 60000000),
      money('tarjeta', 'Consumos con tarjeta de crédito', 20000000),
      money('compras', 'Compras y consumos totales', 50000000),
      money('consignaciones', 'Consignaciones e inversiones', 40000000),
    ],
    (v) {
      final checks = <(String, double, double)>[
        ('Patrimonio', v['patrimonio'], 4500 * coUvt),
        ('Ingresos', v['ingresos'], 1400 * coUvt),
        ('Tarjeta de crédito', v['tarjeta'], 1400 * coUvt),
        ('Compras y consumos', v['compras'], 1400 * coUvt),
        ('Consignaciones', v['consignaciones'], 1400 * coUvt),
      ];
      final si = checks
          .where((c) => c.$1 == 'Ingresos' ? c.$2 >= c.$3 : c.$2 > c.$3)
          .toList();
      return Out(
        si.isEmpty ? 'No estás obligado' : 'Sí debes declarar',
        si.isEmpty ? 'No' : 'Sí',
        rows: [
          for (final c in checks)
            (
              '${c.$1} (tope ${v.m(c.$3)})',
              c.$2 > c.$3 || (c.$1 == 'Ingresos' && c.$2 >= c.$3)
                  ? 'Supera'
                  : 'No supera',
            ),
        ],
      );
    },
    countries: {'CO'},
    keywords: 'declarar renta topes obligado declaracion dian 2027',
    sources: coSources,
  ),
  Calc(
    'co-impuesto-renta',
    'Impuesto de renta de personas',
    'Tarifa del artículo 241 sobre la renta líquida gravable',
    Cat.impuestos,
    [money('renta', 'Renta líquida gravable anual', 120000000)],
    (v) {
      final t = uvtTable(v['renta'] / coUvt, coRentaAnualUvt) * coUvt;
      return Out(
        'Impuesto de renta',
        v.m(t),
        rows: [
          ('Base en UVT', _uvt(v['renta'])),
          ('Tarifa efectiva', v.p(t / v['renta'])),
        ],
      );
    },
    countries: {'CO'},
    keywords: 'impuesto renta personas naturales articulo 241 declaracion',
    sources: coSources,
  ),
  Calc(
    'co-gmf',
    '4 × 1.000 (GMF)',
    'Gravamen a los movimientos financieros',
    Cat.impuestos,
    [
      money('monto', 'Monto del retiro o transferencia', 5000000),
      choice('exenta', '¿Cuenta marcada como exenta?', const ['No', 'Sí']),
      money('usado', 'Ya movido este mes en la cuenta exenta', 0),
    ],
    (v) {
      final tope = 350 * coUvt;
      final libre = v.i('exenta') == 1 ? math.max(0.0, tope - v['usado']) : 0.0;
      final gravado = math.max(0.0, v['monto'] - libre);
      return Out(
        'Impuesto',
        v.m(gravado * coGmf),
        rows: [
          ('Exento este mes (350 UVT)', v.m(tope)),
          ('Monto gravado', v.m(gravado)),
        ],
      );
    },
    countries: {'CO'},
    keywords: 'gmf 4x1000 cuatro por mil gravamen movimientos financieros',
    sources: coSources,
  ),
  _iva('co-iva', 'CO', 'IVA', coIva, coSources),
  Calc(
    'co-retencion-conceptos',
    'Retención en la fuente por concepto',
    'Compras, servicios, honorarios y arriendos',
    Cat.impuestos,
    [
      money('valor', 'Valor del pago (antes de IVA)', 2000000),
      choice('concepto', 'Concepto', const [
        'Compras generales (2,5 %)',
        'Servicios generales (4 %)',
        'Honorarios persona natural (10 %)',
        'Honorarios persona jurídica (11 %)',
        'Arrendamiento de inmuebles (3,5 %)',
        'Arrendamiento de muebles (4 %)',
        'Transporte de carga (1 %)',
        'Restaurantes y hoteles (3,5 %)',
      ]),
    ],
    (v) {
      const t = [
        (0.025, 27.0),
        (0.04, 4.0),
        (0.10, 0.0),
        (0.11, 0.0),
        (0.035, 27.0),
        (0.04, 0.0),
        (0.01, 4.0),
        (0.035, 4.0),
      ];
      final (tasa, base) = t[v.i('concepto')];
      final aplica = v['valor'] >= base * coUvt;
      return Out(
        'Retención',
        v.m(aplica ? v['valor'] * tasa : 0),
        rows: [
          ('Base mínima', v.m(base * coUvt)),
          ('Valor a pagar', v.m(v['valor'] - (aplica ? v['valor'] * tasa : 0))),
        ],
        note: 'Tarifas del Decreto 1625 de 2016 para declarantes de renta, vigentes tras la suspensión del Decreto 572 de 2025.',
      );
    },
    countries: {'CO'},
    keywords: 'retencion fuente compras servicios honorarios arriendo',
    sources: [...coSources, ...coSourcesCdt],
  ),
  Calc(
    'co-ganancia-ocasional',
    'Ganancia ocasional',
    'Venta de bienes poseídos más de 2 años, herencias y premios',
    Cat.impuestos,
    [
      money('ganancia', 'Ganancia', 50000000),
      choice('tipo', 'Tipo', const [
        'Venta de activo, herencia o donación (15 %)',
        'Lotería, rifa o apuesta (20 %)',
      ]),
    ],
    (v) {
      final t = v.i('tipo') == 0 ? 0.15 : 0.20;
      final exento = v.i('tipo') == 1 && v['ganancia'] <= 48 * coUvt;
      return Out(
        'Impuesto',
        v.m(exento ? 0 : v['ganancia'] * t),
        rows: [('Te queda', v.m(v['ganancia'] * (exento ? 1 : 1 - t)))],
      );
    },
    countries: {'CO'},
    keywords: 'ganancia ocasional herencia loteria venta casa',
    sources: coSources,
  ),
  Calc(
    'co-independiente',
    'Seguridad social de independientes',
    'Salud, pensión y ARL sobre el 40 % de tus ingresos',
    Cat.laboral,
    [
      money('ingresos', 'Ingresos mensuales', 6000000),
      choice('arl', 'Afiliado a ARL (riesgo I)', const ['Sí', 'No']),
    ],
    (v) {
      final ibc = math
          .max(coSmmlv, v['ingresos'] * 0.4)
          .clamp(coSmmlv, 25 * coSmmlv)
          .toDouble();
      final salud = ibc * 0.125, pension = ibc * 0.16;
      final fsp = ibc >= 4 * coSmmlv ? ibc * 0.01 : 0.0;
      final arl = v.i('arl') == 0 ? ibc * 0.00522 : 0.0;
      return Out(
        'Total a pagar',
        v.m(salud + pension + fsp + arl),
        rows: [
          ('Ingreso base de cotización', v.m(ibc)),
          ('Salud (12,5 %)', v.m(salud)),
          ('Pensión (16 %)', v.m(pension)),
          if (fsp > 0) ('Fondo de solidaridad', v.m(fsp)),
          if (arl > 0) ('ARL', v.m(arl)),
        ],
      );
    },
    countries: {'CO'},
    keywords: 'independiente pila contratista prestacion de servicios aportes',
    sources: coSources,
  ),
  Calc(
    'co-salario-integral',
    'Salario integral',
    'Base de aportes del 70 % y mínimo de 13 salarios',
    Cat.laboral,
    [money('salario', 'Salario integral mensual', 25000000)],
    (v) {
      final minimo = 13 * coSmmlv;
      final ibc = v['salario'] * 0.7;
      final (sal, pen, fsp) = _coAportes(ibc);
      return Out(
        'Base de aportes (70 %)',
        v.m(ibc),
        rows: [
          ('Mínimo legal (13 SMMLV)', v.m(minimo)),
          ('Cumple el mínimo', v['salario'] >= minimo ? 'Sí' : 'No'),
          ('Salud + pensión + solidaridad', v.m(sal + pen + fsp)),
        ],
      );
    },
    countries: {'CO'},
    keywords: 'salario integral factor prestacional',
    sources: coSources,
  ),
  Calc(
    'co-uvt',
    'Convertir UVT a pesos',
    'Valor de la UVT 2026: \$52.374',
    Cat.impuestos,
    [number('uvt', 'UVT', 100), money('pesos', 'Pesos a convertir', 1000000)],
    (v) => Out(
      'En pesos',
      v.m(v['uvt'] * coUvt),
      rows: [('Pesos en UVT', _uvt(v['pesos']))],
    ),
    countries: {'CO'},
    keywords: 'uvt dian unidad valor tributario',
    sources: coSources,
  ),
  Calc(
    'co-cdt-neto',
    'CDT con retención y GMF',
    'Rendimiento neto de un CDT en Colombia',
    Cat.ahorro,
    [
      money('monto', 'Monto', 10000000),
      pct('tasa', 'Tasa E.A.', 9.5),
      int_('dias', 'Plazo', 180, suffix: 'días'),
      choice('gmf', '¿Pagas 4 × 1.000 al retirar?', const ['No', 'Sí']),
    ],
    (v) {
      final int_ = v['monto'] * (pw(1 + v.r('tasa'), v.i('dias') / 365) - 1);
      final rete = int_ * coReteCdt;
      final gmf = v.i('gmf') == 1 ? (v['monto'] + int_ - rete) * coGmf : 0.0;
      final neto = int_ - rete - gmf;
      return Out(
        'Ganancia neta',
        v.m(neto),
        rows: [
          ('Intereses', v.m(int_)),
          ('Retención (4 %)', v.m(rete)),
          if (gmf > 0) ('4 × 1.000', v.m(gmf)),
          (
            'Rentabilidad neta E.A.',
            v.p(pw(1 + neto / v['monto'], 365 / v.i('dias')) - 1),
          ),
        ],
      );
    },
    countries: {'CO'},
    keywords: 'cdt neto retencion colombia deposito a termino',
    sources: coSourcesCdt,
  ),

  // ═════════════ Estados Unidos ═════════════
  Calc(
    'us-federal-tax',
    'Impuesto federal sobre la renta (EE. UU.)',
    'Tabla 2026 con la deducción estándar',
    Cat.impuestos,
    [
      money('ingreso', 'Ingreso bruto anual', 85000),
      choice('estado', 'Estado civil para declarar', const [
        'Soltero',
        'Casado, declaración conjunta',
      ]),
      money('otras', 'Otras deducciones antes de impuestos (401k, HSA)', 0),
    ],
    (v) {
      final joint = v.i('estado') == 1;
      final std = joint ? usStdJoint : usStdSingle;
      final b = joint ? usBracketsJoint : usBracketsSingle;
      final base = math.max(0.0, v['ingreso'] - v['otras'] - std);
      final t = progressive(base, b);
      return Out(
        'Impuesto federal',
        v.m(t),
        rows: [
          ('Deducción estándar', v.m(std)),
          ('Ingreso gravable', v.m(base)),
          ('Tasa marginal', v.p(marginal(base, b), dec: 0)),
          ('Tasa efectiva', v.p(t / v['ingreso'])),
        ],
      );
    },
    countries: {'US'},
    keywords: 'federal income tax irs brackets usa estados unidos',
    sources: usSources,
  ),
  Calc(
    'us-paycheck',
    'Pago neto en EE. UU.',
    'Federal, Social Security, Medicare, estatal y 401(k)',
    Cat.laboral,
    [
      money('salario', 'Salario anual', 85000),
      choice('estado', 'Estado civil', const ['Soltero', 'Casado, conjunta']),
      pct('k', 'Aporte al 401(k)', 6),
      pct('estatal', 'Impuesto estatal aproximado', 4),
      choice('freq', 'Frecuencia de pago', const [
        'Mensual',
        'Quincenal (24)',
        'Cada 2 semanas (26)',
        'Semanal',
      ]),
    ],
    (v) {
      final s = v['salario'];
      final joint = v.i('estado') == 1;
      final k = math.min(s * v.r('k'), us401kLimit);
      final base = math.max(0.0, s - k - (joint ? usStdJoint : usStdSingle));
      final fed = progressive(base, joint ? usBracketsJoint : usBracketsSingle);
      final ss = math.min(s, usSsWageBase) * usSsRate;
      final med =
          s * usMedicare +
          math.max(0, s - usMedicareThreshold) * usMedicareExtra;
      final st = (s - k) * v.r('estatal');
      final neto = s - k - fed - ss - med - st;
      final p = [12, 24, 26, 52][v.i('freq')];
      return Out(
        'Pago neto',
        v.m(neto / p),
        rows: [
          ('Neto anual', v.m(neto)),
          ('Federal', v.m(fed / p)),
          ('Social Security', v.m(ss / p)),
          ('Medicare', v.m(med / p)),
          ('Estatal', v.m(st / p)),
          ('401(k)', v.m(k / p)),
        ],
      );
    },
    countries: {'US'},
    keywords: 'paycheck take home salario neto usa fica',
    sources: usSources,
  ),
  Calc(
    'us-self-employment',
    'Impuesto de trabajador independiente (EE. UU.)',
    'Self-employment tax: Social Security y Medicare',
    Cat.impuestos,
    [money('neto', 'Ganancia neta del negocio', 60000)],
    (v) {
      final base = v['neto'] * 0.9235;
      final ss = math.min(base, usSsWageBase) * 0.124;
      final med =
          base * 0.029 +
          math.max(0, base - usMedicareThreshold) * usMedicareExtra;
      return Out(
        'Self-employment tax',
        v.m(ss + med),
        rows: [
          ('Deducible (la mitad)', v.m((ss + med) / 2)),
          ('Tasa efectiva', v.p((ss + med) / v['neto'])),
        ],
      );
    },
    countries: {'US'},
    keywords: 'self employment tax 1099 freelance usa',
    sources: usSources,
  ),
  Calc(
    'us-capital-gains',
    'Impuesto a ganancias de capital (EE. UU.)',
    'Largo plazo: 0 %, 15 % o 20 % según tu ingreso',
    Cat.impuestos,
    [
      money('ingreso', 'Ingreso gravable ordinario', 70000),
      money('ganancia', 'Ganancia de capital a largo plazo', 20000),
      choice('estado', 'Estado civil', const ['Soltero', 'Casado, conjunta']),
    ],
    (v) {
      final (t0, t15) = v.i('estado') == 1 ? usLtcgJoint : usLtcgSingle;
      final ini = v['ingreso'], fin = ini + v['ganancia'];
      double tramo(double a, double b) =>
          math.max(0, math.min(fin, b) - math.max(ini, a));
      final t = tramo(t0, t15) * 0.15 + tramo(t15, double.infinity) * 0.20;
      return Out(
        'Impuesto',
        v.m(t),
        rows: [('Tasa efectiva sobre la ganancia', v.p(t / v['ganancia']))],
        note: 'No incluye el impuesto de 3,8 % sobre ingreso neto de inversión (NIIT).',
      );
    },
    countries: {'US'},
    keywords: 'capital gains ltcg acciones venta usa',
    sources: usSources,
  ),
  Calc(
    'us-401k',
    '401(k) con aporte del empleador',
    'Tu aporte, el match y el límite de 2026',
    Cat.retiro,
    [
      money('salario', 'Salario anual', 85000),
      pct('aporte', 'Tu aporte', 6),
      pct('match', 'El empleador iguala', 50),
      pct('tope', 'Hasta este % del salario', 6),
      pct('tasa', 'Rentabilidad anual', 7),
      years('anios', 'Años', 25),
    ],
    (v) {
      final tuyo = math.min(v['salario'] * v.r('aporte'), us401kLimit);
      final emp = math.min(tuyo, v['salario'] * v.r('tope')) * v.r('match');
      final total = tuyo + emp;
      return Out(
        'Aporte anual total',
        v.m(total),
        rows: [
          ('Tu aporte', v.m(tuyo)),
          ('Aporte del empleador', v.m(emp)),
          ('Límite 2026', v.m(us401kLimit)),
          (
            'Saldo en ${v.n(v['anios'], dec: 0)} años',
            v.m(
              fv(
                eaToPeriodic(v.r('tasa'), 12),
                (v['anios'] * 12).round(),
                total / 12,
              ),
            ),
          ),
        ],
      );
    },
    countries: {'US'},
    keywords: '401k match retiro empleador',
    sources: usSourcesRetiro,
  ),
  Calc(
    'us-roth-vs-traditional',
    'Roth vs. tradicional',
    'Qué cuenta de retiro te deja más dinero',
    Cat.retiro,
    [
      money('aporte', 'Aporte anual antes de impuestos', 7500),
      pct('hoy', 'Tu tasa de impuesto hoy', 22),
      pct('retiro', 'Tasa de impuesto en el retiro', 15),
      pct('tasa', 'Rentabilidad anual', 7),
      years('anios', 'Años', 30),
    ],
    (v) {
      final g =
          (pw(1 + v.r('tasa'), v['anios']) - 1) /
          v.r('tasa') *
          (1 + v.r('tasa'));
      final trad = v['aporte'] * g * (1 - v.r('retiro'));
      final roth = v['aporte'] * (1 - v.r('hoy')) * g;
      return Out(
        roth >= trad ? 'Conviene Roth' : 'Conviene tradicional',
        v.m((roth - trad).abs()),
        rows: [('Tradicional (neto)', v.m(trad)), ('Roth', v.m(roth))],
      );
    },
    countries: {'US'},
    keywords: 'roth ira traditional 401k retiro impuestos',
    sources: usSourcesRetiro,
  ),
  Calc(
    'us-sales-tax',
    'Sales tax (EE. UU.)',
    'Precio final con el impuesto de tu estado y ciudad',
    Cat.impuestos,
    [
      money('precio', 'Precio', 100),
      pct('estado', 'Impuesto estatal', 6),
      pct('local', 'Impuesto local', 2),
    ],
    (v) {
      final t = v.r('estado') + v.r('local');
      return Out(
        'Total',
        v.m(v['precio'] * (1 + t)),
        rows: [('Impuesto', v.m(v['precio'] * t)), ('Tasa combinada', v.p(t))],
      );
    },
    countries: {'US'},
    keywords: 'sales tax usa impuesto ventas',
  ),

  // ═════════════ México ═════════════
  Calc(
    'mx-isr-sueldo',
    'ISR de tu sueldo (México)',
    'Retención mensual con la tarifa del artículo 96',
    Cat.impuestos,
    [money('sueldo', 'Sueldo mensual gravable', 25000)],
    (v) {
      final isr = mxIsr(v['sueldo']);
      return Out(
        'ISR mensual',
        v.m(isr),
        rows: [
          ('Sueldo después de ISR', v.m(v['sueldo'] - isr)),
          ('Tasa efectiva', v.p(isr / v['sueldo'])),
        ],
        note: 'No incluye el subsidio para el empleo ni las cuotas del IMSS.',
      );
    },
    countries: {'MX'},
    keywords: 'isr sueldo salario mexico sat retencion nomina',
    sources: mxSources,
  ),
  Calc(
    'mx-aguinaldo',
    'Aguinaldo (México)',
    'Mínimo de 15 días y su parte exenta de ISR',
    Cat.laboral,
    [
      money('diario', 'Salario diario', 600),
      int_('dias', 'Días de aguinaldo', 15, suffix: 'días'),
      int_('trabajados', 'Días trabajados en el año', 365, suffix: 'días'),
    ],
    (v) {
      final a = v['diario'] * v.i('dias') * v.i('trabajados') / 365;
      final exento = 30 * mxUmaDiaria;
      return Out(
        'Aguinaldo',
        v.m(a),
        rows: [
          ('Exento de ISR (30 UMA)', v.m(math.min(a, exento))),
          ('Gravado', v.m(math.max(0, a - exento))),
        ],
      );
    },
    countries: {'MX'},
    keywords: 'aguinaldo mexico diciembre',
    sources: mxSources,
  ),
  Calc(
    'mx-vacaciones',
    'Vacaciones y prima vacacional (México)',
    'Días según antigüedad (vacaciones dignas)',
    Cat.laboral,
    [
      money('diario', 'Salario diario', 600),
      int_('anios', 'Años de antigüedad', 3),
    ],
    (v) {
      final a = math.max(1, v.i('anios'));
      final d = a <= 5 ? 10 + 2 * a : 20 + 2 * ((a - 1) ~/ 5);
      return Out(
        'Prima vacacional (25 %)',
        v.m(v['diario'] * d * 0.25),
        rows: [
          ('Días de vacaciones', '$d'),
          ('Pago de vacaciones', v.m(v['diario'] * d)),
        ],
      );
    },
    countries: {'MX'},
    keywords: 'vacaciones dignas prima vacacional mexico',
    sources: mxSources,
  ),
  Calc(
    'mx-finiquito',
    'Finiquito (México)',
    'Aguinaldo, vacaciones y prima proporcionales',
    Cat.laboral,
    [
      money('diario', 'Salario diario', 600),
      int_('dias', 'Días trabajados en el año', 180, suffix: 'días'),
      int_('anios', 'Años de antigüedad', 2),
      money('pendiente', 'Salarios pendientes', 0),
    ],
    (v) {
      final a = math.max(1, v.i('anios') + 1);
      final dv = a <= 5 ? 10 + 2 * a : 20 + 2 * ((a - 1) ~/ 5);
      final f = v.i('dias') / 365;
      final ag = v['diario'] * 15 * f,
          vac = v['diario'] * dv * f,
          prima = vac * 0.25;
      return Out(
        'Finiquito',
        v.m(ag + vac + prima + v['pendiente']),
        rows: [
          ('Aguinaldo proporcional', v.m(ag)),
          ('Vacaciones proporcionales', v.m(vac)),
          ('Prima vacacional', v.m(prima)),
        ],
      );
    },
    countries: {'MX'},
    keywords: 'finiquito renuncia mexico',
    sources: mxSources,
  ),
  Calc(
    'mx-liquidacion',
    'Liquidación por despido injustificado (México)',
    '3 meses, 20 días por año y prima de antigüedad',
    Cat.laboral,
    [
      money('diario', 'Salario diario integrado', 700),
      years('anios', 'Años trabajados', 4),
      choice('veinte', '¿Incluir 20 días por año?', const [
        'Sí (si no te reinstalan)',
        'No',
      ]),
    ],
    (v) {
      final tres = v['diario'] * 90;
      final veinte = v.i('veinte') == 0 ? v['diario'] * 20 * v['anios'] : 0.0;
      final prima =
          math.min(v['diario'], 2 * mxSalarioMinimo) * 12 * v['anios'];
      return Out(
        'Indemnización',
        v.m(tres + veinte + prima),
        rows: [
          ('3 meses', v.m(tres)),
          ('20 días por año', v.m(veinte)),
          ('Prima de antigüedad', v.m(prima)),
        ],
        note: 'Además te corresponde el finiquito.',
      );
    },
    countries: {'MX'},
    keywords: 'liquidacion despido injustificado indemnizacion mexico',
    sources: mxSources,
  ),
  Calc(
    'mx-ptu',
    'Reparto de utilidades (PTU)',
    'Tu parte según días trabajados y salario',
    Cat.laboral,
    [
      money('monto', 'PTU total a repartir', 500000),
      int_('tusDias', 'Tus días trabajados', 365, suffix: 'días'),
      int_('dias', 'Días de todos los trabajadores', 18250, suffix: 'días'),
      money('tuSalario', 'Tu salario anual', 120000),
      money('salarios', 'Salarios de todos', 6000000),
    ],
    (v) {
      final a = v['monto'] / 2 * v.i('tusDias') / v.i('dias');
      final b = v['monto'] / 2 * v['tuSalario'] / v['salarios'];
      return Out(
        'Tu PTU',
        v.m(a + b),
        rows: [
          ('Por días', v.m(a)),
          ('Por salario', v.m(b)),
          ('Exento (15 UMA)', v.m(15 * mxUmaDiaria)),
        ],
      );
    },
    countries: {'MX'},
    keywords: 'ptu utilidades reparto mexico',
    sources: mxSources,
  ),
  _iva('mx-iva', 'MX', 'IVA', mxIva, mxSources),
  Calc(
    'mx-uma',
    'Convertir UMA a pesos',
    'UMA 2026: \$117,31 diaria',
    Cat.impuestos,
    [
      number('uma', 'Número de UMA', 30),
      choice('tipo', 'Tipo', const ['Diaria', 'Mensual']),
    ],
    (v) => Out(
      'En pesos',
      v.m(v['uma'] * (v.i('tipo') == 0 ? mxUmaDiaria : mxUmaMensual)),
    ),
    countries: {'MX'},
    keywords: 'uma unidad de medida actualizacion multas',
    sources: mxSources,
  ),
  Calc(
    'mx-salario-minimo',
    'Salario mínimo (México)',
    'Diario, mensual y anual en 2026',
    Cat.laboral,
    [
      choice('zona', 'Zona', const [
        'Resto del país',
        'Zona libre de la frontera norte',
      ]),
    ],
    (v) {
      final d = v.i('zona') == 0 ? mxSalarioMinimo : mxSalarioMinimoFrontera;
      return Out(
        'Diario',
        v.m(d),
        rows: [('Mensual (30,4 días)', v.m(d * 30.4)), ('Anual', v.m(d * 365))],
      );
    },
    countries: {'MX'},
    keywords: 'salario minimo mexico conasami',
    sources: mxSources,
  ),

  // ═════════════ Brasil ═════════════
  Calc(
    'br-salario-liquido',
    'Salário líquido (Brasil)',
    'INSS, IRRF com a isenção até R\$ 5.000 e redução até R\$ 7.350',
    Cat.laboral,
    [
      money('bruto', 'Salário bruto', 6000),
      int_('dep', 'Dependentes', 0),
      money('outros', 'Outros descontos (pensão, plano)', 0),
    ],
    (v) {
      final inss = brInssMensal(v['bruto']);
      final deducoes = inss + v.i('dep') * brDependente;
      final base = v['bruto'] - math.max(deducoes, brDescontoSimplificado);
      final ir = brIrrfMensal(math.max(0, base), v['bruto']);
      return Out(
        'Salário líquido',
        v.m(v['bruto'] - inss - ir - v['outros']),
        rows: [
          ('INSS', v.m(inss)),
          ('IRRF', v.m(ir)),
          ('Base do IR', v.m(base)),
          ('Alíquota efetiva', v.p((inss + ir) / v['bruto'])),
        ],
      );
    },
    countries: {'BR'},
    keywords: 'salario liquido clt inss irrf brasil',
    sources: brSources,
  ),
  Calc(
    'br-decimo-terceiro',
    '13º salário',
    'Valor bruto e descontos',
    Cat.laboral,
    [
      money('salario', 'Salário', 4000),
      int_('meses', 'Meses trabalhados no ano', 12),
    ],
    (v) {
      final b = v['salario'] * v.i('meses').clamp(0, 12) / 12;
      final inss = brInssMensal(b);
      final ir = brIrrfMensal(math.max(0, b - inss), b);
      return Out(
        '13º líquido',
        v.m(b - inss - ir),
        rows: [
          ('Bruto', v.m(b)),
          ('INSS', v.m(inss)),
          ('IRRF', v.m(ir)),
          ('1ª parcela (novembro)', v.m(b / 2)),
        ],
      );
    },
    countries: {'BR'},
    keywords: 'decimo terceiro 13 salario brasil',
    sources: brSources,
  ),
  Calc(
    'br-ferias',
    'Férias (Brasil)',
    'Férias com 1/3 constitucional',
    Cat.laboral,
    [
      money('salario', 'Salário', 4000),
      int_('dias', 'Dias de férias', 30, suffix: 'dias'),
      choice('abono', 'Vender 10 dias (abono)?', const ['Não', 'Sim']),
    ],
    (v) {
      final d = v.i('dias') - (v.i('abono') == 1 ? 10 : 0);
      final ferias = v['salario'] / 30 * d * 4 / 3;
      final abono = v.i('abono') == 1 ? v['salario'] / 30 * 10 * 4 / 3 : 0.0;
      final inss = brInssMensal(ferias);
      final ir = brIrrfMensal(math.max(0, ferias - inss), ferias);
      return Out(
        'Férias líquidas',
        v.m(ferias - inss - ir + abono),
        rows: [
          ('Férias + 1/3', v.m(ferias)),
          if (abono > 0) ('Abono (isento)', v.m(abono)),
          ('INSS', v.m(inss)),
          ('IRRF', v.m(ir)),
        ],
      );
    },
    countries: {'BR'},
    keywords: 'ferias terco abono brasil',
    sources: brSources,
  ),
  Calc(
    'br-rescisao',
    'Rescisão sem justa causa (Brasil)',
    'Saldo, aviso prévio, 13º, férias e multa do FGTS',
    Cat.laboral,
    [
      money('salario', 'Salário', 4000),
      int_('diasMes', 'Dias trabalhados no mês', 15, suffix: 'dias'),
      int_('anos', 'Anos completos de empresa', 3),
      int_('meses13', 'Meses para o 13º', 6),
      int_('mesesFerias', 'Meses de férias proporcionais', 6),
      money('fgts', 'Saldo do FGTS', 15000),
    ],
    (v) {
      final dia = v['salario'] / 30;
      final saldo = dia * v.i('diasMes');
      final aviso = dia * math.min(90, 30 + 3 * v.i('anos'));
      final dec = v['salario'] * v.i('meses13') / 12;
      final fer = v['salario'] * v.i('mesesFerias') / 12 * 4 / 3;
      final multa = v['fgts'] * 0.4;
      return Out(
        'Total bruto',
        v.m(saldo + aviso + dec + fer + multa),
        rows: [
          ('Saldo de salário', v.m(saldo)),
          ('Aviso prévio indenizado', v.m(aviso)),
          ('13º proporcional', v.m(dec)),
          ('Férias proporcionais + 1/3', v.m(fer)),
          ('Multa de 40 % do FGTS', v.m(multa)),
          ('Saque do FGTS', v.m(v['fgts'])),
        ],
      );
    },
    countries: {'BR'},
    keywords: 'rescisao demissao sem justa causa fgts aviso previo',
    sources: brSources,
  ),
  Calc(
    'br-fgts',
    'FGTS',
    'Depósito mensal de 8 % e saldo estimado',
    Cat.laboral,
    [
      money('salario', 'Salário', 4000),
      money('saldo', 'Saldo atual', 5000),
      months('meses', 'Meses', 24),
    ],
    (v) {
      final dep = v['salario'] * 0.08;
      return Out(
        'Saldo estimado',
        v.m(fv(eaToPeriodic(0.03, 12), v.i('meses'), dep, v['saldo'])),
        rows: [('Depósito mensal', v.m(dep))],
        note: 'Rendimento de 3 % ao ano + TR (TR não incluída).',
      );
    },
    countries: {'BR'},
    keywords: 'fgts deposito brasil',
    sources: brSources,
  ),
  Calc(
    'br-custo-clt',
    'Custo de um funcionário CLT',
    'Encargos para empresas do lucro presumido ou real',
    Cat.laboral,
    [
      money('salario', 'Salário', 4000),
      pct('rat', 'RAT/SAT', 2),
      pct('terceiros', 'Terceiros (Sistema S)', 5.8),
    ],
    (v) {
      final s = v['salario'];
      final prov = s / 12 + s / 12 * 4 / 3; // 13º + férias com 1/3
      final encargos =
          (s + prov) * (0.20 + v.r('rat') + v.r('terceiros') + 0.08);
      final total = s + prov + encargos;
      return Out(
        'Custo mensal',
        v.m(total),
        rows: [
          ('13º e férias (provisão)', v.m(prov)),
          ('INSS patronal, RAT, terceiros e FGTS', v.m(encargos)),
          ('Fator', '${v.n(total / s, dec: 2)}x'),
        ],
        note: 'No Simples Nacional os encargos são menores.',
      );
    },
    countries: {'BR'},
    keywords: 'custo funcionario clt encargos brasil',
    sources: brSources,
  ),

  // ═════════════ Chile ═════════════
  Calc(
    'cl-sueldo-liquido',
    'Sueldo líquido (Chile)',
    'AFP, salud, seguro de cesantía e impuesto único',
    Cat.laboral,
    [
      money('bruto', 'Sueldo bruto imponible', 1500000),
      pct('comision', 'Comisión de tu AFP', 1.27),
      pct('salud', 'Salud (Fonasa 7 % o tu plan Isapre)', 7),
      choice('contrato', 'Contrato', const [
        'Indefinido (0,6 % cesantía)',
        'Plazo fijo (sin descuento)',
      ]),
    ],
    (v) {
      final b = v['bruto'];
      final afp = b * (0.10 + v.r('comision'));
      final salud = b * v.r('salud');
      final ces = v.i('contrato') == 0 ? b * 0.006 : 0.0;
      final trib = b - afp - salud - ces;
      final imp = clImpuestoUnico(trib);
      return Out(
        'Sueldo líquido',
        v.m(trib - imp),
        rows: [
          ('AFP', v.m(afp)),
          ('Salud', v.m(salud)),
          ('Seguro de cesantía', v.m(ces)),
          ('Impuesto único', v.m(imp)),
        ],
        note: 'No aplica el tope imponible para sueldos muy altos.',
      );
    },
    countries: {'CL'},
    keywords: 'sueldo liquido chile afp fonasa isapre impuesto unico',
    sources: clSources,
  ),
  Calc(
    'cl-impuesto-unico',
    'Impuesto único de segunda categoría',
    'Tabla mensual del SII',
    Cat.impuestos,
    [money('base', 'Renta tributable mensual', 2500000)],
    (v) {
      final t = clImpuestoUnico(v['base']);
      return Out(
        'Impuesto',
        v.m(t),
        rows: [('Tasa efectiva', v.p(t / v['base']))],
      );
    },
    countries: {'CL'},
    keywords: 'impuesto unico segunda categoria sii chile',
    sources: clSources,
  ),
  Calc(
    'cl-gratificacion',
    'Gratificación legal (Chile)',
    '25 % del sueldo con tope de 4,75 ingresos mínimos al año',
    Cat.laboral,
    [money('sueldo', 'Sueldo mensual', 900000)],
    (v) {
      final tope = 4.75 * clIngresoMinimo / 12;
      return Out(
        'Gratificación mensual',
        v.m(math.min(v['sueldo'] * 0.25, tope)),
        rows: [('Tope mensual', v.m(tope))],
      );
    },
    countries: {'CL'},
    keywords: 'gratificacion legal articulo 50 chile',
    sources: clSources,
  ),
  Calc(
    'cl-indemnizacion',
    'Indemnización por años de servicio (Chile)',
    'Un mes por año, máximo 11, con tope de 90 UF',
    Cat.laboral,
    [
      money('sueldo', 'Última remuneración mensual', 1500000),
      int_('anios', 'Años trabajados', 5),
      money('uf', 'Valor de la UF', 40000),
      choice('aviso', '¿Te avisaron con 30 días?', const ['Sí', 'No']),
    ],
    (v) {
      final base = math.min(v['sueldo'], 90 * v['uf']);
      final ind = base * math.min(11, v.i('anios'));
      final aviso = v.i('aviso') == 1 ? base : 0.0;
      return Out(
        'Total',
        v.m(ind + aviso),
        rows: [
          ('Por años de servicio', v.m(ind)),
          ('Mes de aviso', v.m(aviso)),
        ],
      );
    },
    countries: {'CL'},
    keywords: 'indemnizacion anos de servicio despido chile',
    sources: clSources,
  ),
  Calc(
    'cl-vacaciones',
    'Vacaciones proporcionales (Chile)',
    '1,25 días hábiles por mes trabajado',
    Cat.laboral,
    [
      money('sueldo', 'Sueldo mensual', 1000000),
      number('meses', 'Meses sin tomar vacaciones', 8),
    ],
    (v) {
      final d = v['meses'] * 1.25;
      return Out(
        'Valor',
        v.m(v['sueldo'] / 30 * d),
        rows: [('Días hábiles', v.n(d, dec: 2))],
      );
    },
    countries: {'CL'},
    keywords: 'vacaciones proporcionales feriado chile',
    sources: clSources,
  ),
  _iva('cl-iva', 'CL', 'IVA', clIva, clSources),

  // ═════════════ Perú ═════════════
  Calc(
    'pe-renta-quinta',
    'Renta de quinta categoría (Perú)',
    'Impuesto anual y retención mensual',
    Cat.impuestos,
    [
      money('sueldo', 'Sueldo mensual', 6000),
      choice('grat', '¿Recibes gratificaciones de julio y diciembre?', const [
        'Sí',
        'No',
      ]),
      money('otros', 'Otros ingresos del año (bonos)', 0),
    ],
    (v) {
      final grat = v.i('grat') == 0 ? 2 * v['sueldo'] * 1.09 : 0.0;
      final anual = 12 * v['sueldo'] + grat + v['otros'];
      final neta = math.max(0.0, anual - 7 * peUit);
      final imp = progressive(neta / peUit, peRentaUit) * peUit;
      return Out(
        'Impuesto anual',
        v.m(imp),
        rows: [
          ('Retención mensual aprox.', v.m(imp / 12)),
          ('Ingreso anual', v.m(anual)),
          ('Deducción de 7 UIT', v.m(7 * peUit)),
          ('Tasa efectiva', v.p(imp / anual)),
        ],
      );
    },
    countries: {'PE'},
    keywords: 'renta quinta categoria sunat peru impuesto',
    sources: peSources,
  ),
  Calc(
    'pe-sueldo-neto',
    'Sueldo neto (Perú)',
    'ONP o AFP y renta de quinta',
    Cat.laboral,
    [
      money('sueldo', 'Sueldo bruto', 4000),
      choice('sistema', 'Sistema de pensiones', const ['AFP', 'ONP (13 %)']),
      pct('comision', 'AFP: comisión sobre sueldo', 0),
      pct('prima', 'AFP: prima de seguro', 1.37),
    ],
    (v) {
      final s = v['sueldo'];
      final pen = v.i('sistema') == 1
          ? s * peOnp
          : s * (0.10 + v.r('comision') + v.r('prima'));
      final anual = 12 * s + 2 * s * 1.09;
      final imp =
          progressive(math.max(0.0, anual - 7 * peUit) / peUit, peRentaUit) *
          peUit /
          12;
      return Out(
        'Sueldo neto',
        v.m(s - pen - imp),
        rows: [('Pensión', v.m(pen)), ('Renta de quinta (promedio)', v.m(imp))],
      );
    },
    countries: {'PE'},
    keywords: 'sueldo neto peru afp onp',
    sources: peSources,
  ),
  Calc(
    'pe-cts',
    'CTS (Perú)',
    'Compensación por tiempo de servicios del semestre',
    Cat.laboral,
    [
      money('sueldo', 'Sueldo', 3000),
      int_('meses', 'Meses trabajados en el semestre', 6),
      int_('dias', 'Días adicionales', 0, suffix: 'días'),
    ],
    (v) {
      final rc = v['sueldo'] + v['sueldo'] / 6; // + 1/6 de la gratificación
      final cts = rc / 12 * v.i('meses') + rc / 360 * v.i('dias');
      return Out(
        'CTS del semestre',
        v.m(cts),
        rows: [('Remuneración computable', v.m(rc))],
      );
    },
    countries: {'PE'},
    keywords: 'cts compensacion tiempo servicios mayo noviembre peru',
    sources: peSources,
  ),
  Calc(
    'pe-gratificacion',
    'Gratificación (Perú)',
    'Julio y diciembre, más la bonificación del 9 %',
    Cat.laboral,
    [
      money('sueldo', 'Sueldo', 3000),
      int_('meses', 'Meses completos en el semestre', 6),
      choice('salud', 'Seguro de salud', const [
        'EsSalud (bonificación 9 %)',
        'EPS (bonificación 6,75 %)',
      ]),
    ],
    (v) {
      final g = v['sueldo'] * v.i('meses').clamp(0, 6) / 6;
      final b = g * (v.i('salud') == 0 ? 0.09 : 0.0675);
      return Out(
        'Total',
        v.m(g + b),
        rows: [
          ('Gratificación', v.m(g)),
          ('Bonificación extraordinaria', v.m(b)),
        ],
      );
    },
    countries: {'PE'},
    keywords: 'gratificacion julio diciembre peru bonificacion',
    sources: peSources,
  ),
  Calc(
    'pe-vacaciones-truncas',
    'Vacaciones truncas (Perú)',
    'Vacaciones proporcionales al cesar',
    Cat.laboral,
    [
      money('sueldo', 'Sueldo', 3000),
      int_('meses', 'Meses', 7),
      int_('dias', 'Días', 10, suffix: 'días'),
    ],
    (v) => Out(
      'Vacaciones truncas',
      v.m(v['sueldo'] / 12 * v.i('meses') + v['sueldo'] / 360 * v.i('dias')),
    ),
    countries: {'PE'},
    keywords: 'vacaciones truncas liquidacion peru',
    sources: peSources,
  ),
  Calc(
    'pe-costo-empleador',
    'Costo de un trabajador (Perú)',
    'EsSalud, CTS, gratificaciones y vacaciones',
    Cat.laboral,
    [money('sueldo', 'Sueldo', 3000)],
    (v) {
      final s = v['sueldo'];
      final anual = 12 * s + 2 * s * 1.09 + s * 7 / 6 + s + 12 * s * peEssalud;
      return Out(
        'Costo mensual promedio',
        v.m(anual / 12),
        rows: [
          ('Costo anual', v.m(anual)),
          ('EsSalud mensual', v.m(s * peEssalud)),
          ('Factor', '${v.n(anual / 12 / s, dec: 2)}x'),
        ],
      );
    },
    countries: {'PE'},
    keywords: 'costo trabajador empleador peru essalud planilla',
    sources: peSources,
  ),
  _iva('pe-igv', 'PE', 'IGV', peIgv, peSources),
  Calc(
    'pe-uit',
    'Convertir UIT a soles',
    'UIT 2026: S/ 5.500',
    Cat.impuestos,
    [number('uit', 'Número de UIT', 7)],
    (v) => Out('En soles', v.m(v['uit'] * peUit)),
    countries: {'PE'},
    keywords: 'uit unidad impositiva tributaria',
    sources: peSources,
  ),

  // ═════════════ Zona euro ═════════════
  Calc(
    'eu-iva',
    'IVA en la zona euro',
    'Precio con y sin IVA según el país',
    Cat.impuestos,
    [
      money('valor', 'Valor', 100),
      choice('pais', 'País', [
        for (final c in euVat) '${c.$1} (${pctLabel(c.$2)} %)',
      ], initial: 8),
      choice('modo', 'El valor', const ['No incluye IVA', 'Ya incluye IVA']),
    ],
    (v) {
      final t = euVat[v.i('pais')].$2;
      final base = v.i('modo') == 0 ? v['valor'] : v['valor'] / (1 + t);
      return Out(
        'Total con IVA',
        v.m(base * (1 + t)),
        rows: [('Base', v.m(base)), ('IVA', v.m(base * t))],
      );
    },
    countries: {'XM'},
    keywords: 'iva vat europa españa alemania francia italia',
    sources: euSources,
  ),
];
