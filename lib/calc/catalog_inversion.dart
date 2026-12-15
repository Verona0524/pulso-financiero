import 'dart:math' as math;

import 'engine.dart';

const _freq = ['Diaria', 'Mensual', 'Trimestral', 'Semestral', 'Anual'];
const _freqN = [365, 12, 4, 2, 1];

/// Ahorro, inversión, bonos y jubilación.
final inversionCalcs = <Calc>[
  // ───────────── Ahorro ─────────────
  Calc(
    'interes-compuesto',
    'Interés compuesto',
    'Cuánto crece tu dinero con aportes y capitalización',
    Cat.ahorro,
    [
      money('capital', 'Capital inicial', 1000),
      money('aporte', 'Aporte mensual', 100),
      pct('tasa', 'Tasa nominal anual', 8),
      choice('cap', 'Capitalización', _freq, initial: 1),
      years('anios', 'Años', 10),
    ],
    (v) {
      final k = _freqN[v.i('cap')];
      final ea = pw(1 + v.r('tasa') / k, k) - 1;
      final i = eaToPeriodic(ea, 12), n = (v['anios'] * 12).round();
      final f = fv(i, n, v['aporte'], v['capital']);
      final puesto = v['capital'] + v['aporte'] * n;
      return Out(
        'Valor final',
        v.m(f),
        rows: [
          ('Total aportado', v.m(puesto)),
          ('Intereses ganados', v.m(f - puesto)),
          ('Tasa efectiva anual', v.p(ea)),
        ],
      );
    },
    keywords: 'compound interest crecimiento ahorro capitalizacion',
  ),
  Calc(
    'interes-simple',
    'Interés simple',
    'Intereses sin capitalizar por días o meses',
    Cat.ahorro,
    [
      money('capital', 'Capital', 1000),
      pct('tasa', 'Tasa anual', 10),
      int_('dias', 'Días', 180, suffix: 'días'),
      choice('base', 'Año base', const ['365 días', '360 días']),
    ],
    (v) {
      final base = v.i('base') == 0 ? 365 : 360;
      final i = v['capital'] * v.r('tasa') * v.i('dias') / base;
      return Out('Intereses', v.m(i), rows: [('Total', v.m(v['capital'] + i))]);
    },
    keywords: 'simple interest interes simple',
  ),
  Calc(
    'tiempo-meta-ahorro',
    'Tiempo para llegar a tu meta',
    'Cuántos meses ahorrando para lograrlo',
    Cat.ahorro,
    [
      money('meta', 'Meta', 20000),
      money('actual', 'Ya ahorrado', 2000),
      money('aporte', 'Aporte mensual', 300),
      pct('tasa', 'Rentabilidad anual (E.A.)', 8),
    ],
    (v) {
      final n = nperSave(
        eaToPeriodic(v.r('tasa'), 12),
        v['aporte'],
        v['actual'],
        v['meta'],
      );
      return Out(
        'Tiempo',
        n.isFinite ? v.t(n) : 'No se alcanza',
        rows: [
          (
            'Aportarás en total',
            n.isFinite ? v.m(v['aporte'] * n.ceil()) : '—',
          ),
        ],
      );
    },
    keywords: 'meta objetivo cuanto tiempo ahorrar',
  ),
  Calc(
    'fondo-emergencia',
    'Fondo de emergencia',
    'Cuánto deberías tener guardado para imprevistos',
    Cat.ahorro,
    [
      money('gastos', 'Gastos mensuales', 1500),
      choice('meses', 'Meses de respaldo', const [
        '3',
        '6',
        '9',
        '12',
      ], initial: 1),
      money('actual', 'Ya ahorrado', 2000),
      money('aporte', 'Aporte mensual', 300),
    ],
    (v) {
      final meta = v['gastos'] * [3, 6, 9, 12][v.i('meses')];
      final falta = math.max(0.0, meta - v['actual']);
      return Out(
        'Meta del fondo',
        v.m(meta),
        rows: [
          ('Te falta', v.m(falta)),
          (
            'Tiempo para completarlo',
            v['aporte'] > 0 ? v.t(falta / v['aporte']) : '—',
          ),
          ('Avance', v.p(math.min(1, v['actual'] / meta))),
        ],
      );
    },
    keywords: 'emergencia imprevistos colchon',
  ),
  Calc(
    'regla-72',
    'Regla del 72',
    'En cuántos años se duplica tu dinero',
    Cat.ahorro,
    [pct('tasa', 'Rentabilidad anual', 8)],
    (v) => Out(
      'Años para duplicar',
      v.n(math.log(2) / math.log(1 + v.r('tasa')), dec: 1),
      rows: [
        ('Con la regla del 72', v.n(72 / v['tasa'], dec: 1)),
        (
          'Años para triplicar',
          v.n(math.log(3) / math.log(1 + v.r('tasa')), dec: 1),
        ),
      ],
    ),
    keywords: 'duplicar doblar dinero regla 72 69 70',
  ),
  Calc(
    'valor-futuro',
    'Valor futuro',
    'Cuánto valdrá hoy un monto dentro de unos años',
    Cat.ahorro,
    [
      money('vp', 'Monto hoy', 1000),
      pct('tasa', 'Tasa anual (E.A.)', 8),
      years('anios', 'Años', 10),
    ],
    (v) => Out('Valor futuro', v.m(v['vp'] * pw(1 + v.r('tasa'), v['anios']))),
    keywords: 'future value vf',
  ),
  Calc(
    'valor-presente',
    'Valor presente',
    'Cuánto vale hoy un monto que recibirás en el futuro',
    Cat.ahorro,
    [
      money('vf', 'Monto futuro', 10000),
      pct('tasa', 'Tasa de descuento anual', 8),
      years('anios', 'Años', 5),
    ],
    (v) {
      final p = v['vf'] / pw(1 + v.r('tasa'), v['anios']);
      return Out(
        'Valor presente',
        v.m(p),
        rows: [('Descuento', v.m(v['vf'] - p))],
      );
    },
    keywords: 'present value vp descontar',
  ),
  Calc(
    'ahorro-aporte-creciente',
    'Ahorro con aporte que crece',
    'Aportas más cada año (por ejemplo, con tu aumento de sueldo)',
    Cat.ahorro,
    [
      money('aporte', 'Aporte mensual inicial', 200),
      pct('crece', 'Aumento anual del aporte', 5),
      pct('tasa', 'Rentabilidad anual (E.A.)', 8),
      years('anios', 'Años', 20),
    ],
    (v) {
      final i = eaToPeriodic(v.r('tasa'), 12);
      var saldo = 0.0, a = v['aporte'], total = 0.0;
      for (var k = 0; k < (v['anios'] * 12).round(); k++) {
        if (k > 0 && k % 12 == 0) a *= 1 + v.r('crece');
        saldo = saldo * (1 + i) + a;
        total += a;
      }
      return Out(
        'Valor final',
        v.m(saldo),
        rows: [
          ('Total aportado', v.m(total)),
          ('Rendimientos', v.m(saldo - total)),
          ('Aporte del último año', v.m(a)),
        ],
      );
    },
    keywords: 'aporte creciente escalonado',
  ),
  Calc(
    'cuenta-ahorros-neta',
    'Rendimiento neto de una cuenta de ahorros',
    'Intereses menos cuota de manejo',
    Cat.ahorro,
    [
      money('saldo', 'Saldo promedio', 5000),
      pct('tasa', 'Tasa anual (E.A.)', 4),
      money('cuota', 'Cuota de manejo mensual', 3),
      pct('retencion', 'Retención sobre intereses', 0),
    ],
    (v) {
      final int_ = v['saldo'] * v.r('tasa') * (1 - v.r('retencion'));
      final neto = int_ - v['cuota'] * 12;
      return Out(
        'Ganancia neta al año',
        v.m(neto),
        rows: [
          ('Intereses', v.m(int_)),
          ('Cuotas de manejo', v.m(v['cuota'] * 12)),
          ('Rentabilidad neta', v.p(neto / v['saldo'])),
        ],
      );
    },
    keywords: 'cuenta de ahorros banco digital neobanco cuota manejo',
  ),
  Calc(
    'interes-capitalizacion-diaria',
    'Ahorro con interés diario',
    'Para cuentas y bolsillos que pagan cada día',
    Cat.ahorro,
    [
      money('saldo', 'Saldo', 5000),
      pct('tasa', 'Tasa efectiva anual', 9),
      int_('dias', 'Días', 30, suffix: 'días'),
    ],
    (v) {
      final i = eaToPeriodic(v.r('tasa'), 365);
      final f = v['saldo'] * pw(1 + i, v.i('dias'));
      return Out(
        'Intereses',
        v.m(f - v['saldo']),
        rows: [('Por día (hoy)', v.m(v['saldo'] * i)), ('Saldo final', v.m(f))],
      );
    },
    keywords: 'diario bolsillo nequi nu cajita apy',
  ),
  Calc(
    'comparar-ahorros',
    'Comparar dos opciones de ahorro',
    'Cuál rinde más después de impuestos y comisiones',
    Cat.ahorro,
    [
      money('monto', 'Monto', 10000),
      pct('ta', 'Tasa A (E.A.)', 9),
      pct('ca', 'Comisión anual A', 0),
      pct('tb', 'Tasa B (E.A.)', 10),
      pct('cb', 'Comisión anual B', 0.5),
      pct('imp', 'Impuesto sobre la ganancia', 4),
      years('anios', 'Años', 3),
    ],
    (v) {
      double res(double t, double c) {
        final g = v['monto'] * pw(1 + t - c, v['anios']) - v['monto'];
        return v['monto'] + g * (1 - v.r('imp'));
      }

      final a = res(v.r('ta'), v.r('ca')), b = res(v.r('tb'), v.r('cb'));
      return Out(
        a >= b ? 'Rinde más: A' : 'Rinde más: B',
        v.m((a - b).abs()),
        rows: [('Final A', v.m(a)), ('Final B', v.m(b))],
      );
    },
    keywords: 'comparar cdt fondo cuenta rendimiento',
  ),

  // ───────────── Inversión ─────────────
  Calc(
    'roi',
    'Retorno de la inversión (ROI)',
    'Ganancia total y anualizada',
    Cat.inversion,
    [
      money('inicial', 'Inversión', 1000),
      money('final', 'Valor final', 1500),
      years('anios', 'Años', 3),
    ],
    (v) => Out(
      'ROI',
      v.p(v['final'] / v['inicial'] - 1),
      rows: [
        ('Ganancia', v.m(v['final'] - v['inicial'])),
        ('Anualizado', v.p(pw(v['final'] / v['inicial'], 1 / v['anios']) - 1)),
      ],
    ),
    keywords: 'roi rentabilidad retorno ganancia',
  ),
  Calc(
    'cagr',
    'Crecimiento anual compuesto (CAGR)',
    'La tasa anual que lleva un valor inicial al final',
    Cat.inversion,
    [
      money('inicial', 'Valor inicial', 1000),
      money('final', 'Valor final', 2000),
      years('anios', 'Años', 7),
    ],
    (v) => Out(
      'CAGR',
      v.p(pw(v['final'] / v['inicial'], 1 / v['anios']) - 1),
      rows: [('Crecimiento total', v.p(v['final'] / v['inicial'] - 1))],
    ),
    keywords: 'cagr tasa crecimiento compuesto anual',
  ),
  Calc(
    'ganancia-acciones',
    'Ganancia en acciones',
    'Resultado de comprar y vender, con dividendos y comisiones',
    Cat.inversion,
    [
      number('cantidad', 'Número de acciones', 100),
      money('compra', 'Precio de compra', 50),
      money('venta', 'Precio de venta', 62),
      money('div', 'Dividendos recibidos (total)', 80),
      money('comision', 'Comisiones (total)', 10),
    ],
    (v) {
      final costo = v['cantidad'] * v['compra'];
      final g =
          v['cantidad'] * (v['venta'] - v['compra']) + v['div'] - v['comision'];
      return Out(
        'Ganancia neta',
        v.m(g),
        rows: [
          ('Rentabilidad', v.p(g / costo)),
          ('Invertido', v.m(costo)),
          ('Valor de venta', v.m(v['cantidad'] * v['venta'])),
        ],
      );
    },
    keywords: 'acciones bolsa stock profit ganancia perdida',
  ),
  Calc(
    'precio-promedio',
    'Precio promedio de compra',
    'Promedia varias compras de una acción o cripto',
    Cat.inversion,
    [
      money('p1', 'Precio compra 1', 100),
      number('q1', 'Cantidad 1', 10),
      money('p2', 'Precio compra 2', 80),
      number('q2', 'Cantidad 2', 15),
      money('p3', 'Precio compra 3', 90),
      number('q3', 'Cantidad 3', 0),
      money('actual', 'Precio actual', 95),
    ],
    (v) {
      final q = v['q1'] + v['q2'] + v['q3'];
      final c = v['p1'] * v['q1'] + v['p2'] * v['q2'] + v['p3'] * v['q3'];
      final avg = c / q;
      return Out(
        'Precio promedio',
        v.m(avg),
        rows: [
          ('Cantidad total', v.n(q, dec: 4)),
          ('Invertido', v.m(c)),
          ('Ganancia actual', v.m((v['actual'] - avg) * q)),
          ('Rentabilidad', v.p(v['actual'] / avg - 1)),
        ],
      );
    },
    keywords: 'promediar dca costo promedio average cost',
  ),
  Calc(
    'dividend-yield',
    'Rentabilidad por dividendo',
    'Cuánto paga una acción en dividendos frente a su precio',
    Cat.inversion,
    [
      money('div', 'Dividendo anual por acción', 2.5),
      money('precio', 'Precio de la acción', 60),
      number('cantidad', 'Acciones que tienes', 100),
    ],
    (v) => Out(
      'Dividend yield',
      v.p(v['div'] / v['precio']),
      rows: [
        ('Dividendos al año', v.m(v['div'] * v['cantidad'])),
        ('Al mes (promedio)', v.m(v['div'] * v['cantidad'] / 12)),
      ],
    ),
    keywords: 'dividendos yield rentabilidad dividendo',
  ),
  Calc(
    'reinversion-dividendos',
    'Reinversión de dividendos',
    'Crecimiento al reinvertir los dividendos',
    Cat.inversion,
    [
      money('inicial', 'Inversión inicial', 10000),
      money('aporte', 'Aporte anual', 1200),
      pct('yield', 'Rentabilidad por dividendo', 4),
      pct('crece', 'Valorización anual del precio', 5),
      years('anios', 'Años', 15),
    ],
    (v) {
      var s = v['inicial'], sin = v['inicial'], divs = 0.0;
      for (var k = 0; k < v['anios'].round(); k++) {
        final d = s * v.r('yield');
        divs += sin * v.r('yield');
        s = (s + d) * (1 + v.r('crece')) + v['aporte'];
        sin = sin * (1 + v.r('crece')) + v['aporte'];
      }
      return Out(
        'Valor reinvirtiendo',
        v.m(s),
        rows: [
          ('Valor sin reinvertir', v.m(sin)),
          ('Dividendos cobrados sin reinvertir', v.m(divs)),
          ('Ingreso anual por dividendos al final', v.m(s * v.r('yield'))),
        ],
      );
    },
    keywords: 'drip reinvertir dividendos',
  ),
  Calc(
    'per',
    'PER (precio/utilidad)',
    'Cuántos años de utilidades pagas por la acción',
    Cat.inversion,
    [
      money('precio', 'Precio de la acción', 120),
      money('eps', 'Utilidad por acción (anual)', 6),
      pct('g', 'Crecimiento esperado de utilidades', 10),
    ],
    (v) {
      final per = v['precio'] / v['eps'];
      return Out(
        'PER',
        v.n(per, dec: 1),
        rows: [
          ('Rentabilidad por utilidades', v.p(v['eps'] / v['precio'])),
          ('PEG', v.n(per / v['g'], dec: 2)),
        ],
        note: 'Un PEG cercano a 1 sugiere un precio acorde al crecimiento.',
      );
    },
    keywords: 'per pe ratio peg valoracion multiplo earnings yield',
  ),
  Calc(
    'modelo-gordon',
    'Valor de una acción por dividendos (Gordon)',
    'Precio justo según dividendos que crecen',
    Cat.inversion,
    [
      money('div', 'Dividendo del próximo año', 3),
      pct('k', 'Rentabilidad exigida', 9),
      pct('g', 'Crecimiento perpetuo del dividendo', 4),
    ],
    (v) => v['k'] <= v['g']
        ? const Out(
            'Valor',
            '—',
            note: 'La rentabilidad exigida debe ser mayor que el crecimiento.',
          )
        : Out('Valor justo', v.m(v['div'] / (v.r('k') - v.r('g')))),
    keywords: 'gordon ddm dividendos descontados valor intrinseco',
  ),
  Calc(
    'dcf-simple',
    'Valor por flujos descontados (DCF)',
    'Valor intrínseco por acción en 5 años + perpetuidad',
    Cat.inversion,
    [
      money('fcf', 'Flujo de caja libre actual (millones)', 100),
      pct('g', 'Crecimiento años 1 a 5', 10),
      pct('gt', 'Crecimiento a perpetuidad', 3),
      pct('k', 'Tasa de descuento', 10),
      money('deuda', 'Deuda neta (millones)', 200),
      number('acciones', 'Acciones en circulación (millones)', 50),
      money('precio', 'Precio actual', 30),
    ],
    (v) {
      var f = v['fcf'], vp = 0.0;
      for (var t = 1; t <= 5; t++) {
        f *= 1 + v.r('g');
        vp += f / pw(1 + v.r('k'), t);
      }
      final terminal = f * (1 + v.r('gt')) / (v.r('k') - v.r('gt'));
      final ev = vp + terminal / pw(1 + v.r('k'), 5);
      final porAccion = (ev - v['deuda']) / v['acciones'];
      return Out(
        'Valor por acción',
        v.m(porAccion),
        rows: [
          ('Valor de la empresa', v.m(ev)),
          ('Margen de seguridad', v.p(1 - v['precio'] / porAccion)),
        ],
      );
    },
    keywords: 'dcf flujo descontado valor intrinseco valoracion',
  ),
  Calc(
    'numero-graham',
    'Número de Graham',
    'Precio máximo de una acción según Benjamin Graham',
    Cat.inversion,
    [
      money('eps', 'Utilidad por acción', 5),
      money('bvps', 'Valor en libros por acción', 30),
      money('precio', 'Precio actual', 50),
    ],
    (v) {
      final g = math.sqrt(22.5 * v['eps'] * v['bvps']);
      return Out(
        'Número de Graham',
        v.m(g),
        rows: [('Precio vs. Graham', v.p(v['precio'] / g - 1))],
      );
    },
    keywords: 'graham value investing valor',
  ),
  Calc(
    'recuperar-perdida',
    'Recuperar una pérdida',
    'Qué ganancia necesitas para volver a donde estabas',
    Cat.inversion,
    [pct('perdida', 'Pérdida', 30)],
    (v) => Out('Ganancia necesaria', v.p(1 / (1 - v.r('perdida')) - 1)),
    keywords: 'drawdown perdida recuperar',
  ),
  Calc(
    'tamano-posicion',
    'Tamaño de posición',
    'Cuántas acciones comprar arriesgando un % de tu capital',
    Cat.inversion,
    [
      money('capital', 'Capital', 10000),
      pct('riesgo', 'Riesgo por operación', 1),
      money('entrada', 'Precio de entrada', 50),
      money('stop', 'Stop loss', 47),
    ],
    (v) {
      final porAccion = (v['entrada'] - v['stop']).abs();
      final q = (v['capital'] * v.r('riesgo') / porAccion).floorToDouble();
      return Out(
        'Acciones a comprar',
        v.n(q, dec: 0),
        rows: [
          ('Valor de la posición', v.m(q * v['entrada'])),
          ('Pérdida máxima', v.m(q * porAccion)),
        ],
      );
    },
    keywords: 'position sizing riesgo stop loss trading',
  ),
  Calc(
    'riesgo-beneficio',
    'Relación riesgo/beneficio',
    'Cuánto puedes ganar por cada peso que arriesgas',
    Cat.inversion,
    [
      money('entrada', 'Entrada', 100),
      money('stop', 'Stop loss', 95),
      money('objetivo', 'Objetivo', 115),
    ],
    (v) {
      final r =
          (v['objetivo'] - v['entrada']).abs() /
          (v['entrada'] - v['stop']).abs();
      return Out(
        'Relación',
        '1 : ${v.n(r, dec: 2)}',
        rows: [('Acierto mínimo para no perder', v.p(1 / (1 + r)))],
      );
    },
    keywords: 'risk reward ratio trading',
  ),
  Calc(
    'apalancamiento',
    'Apalancamiento',
    'Ganancia o pérdida sobre tu capital con margen',
    Cat.inversion,
    [
      money('capital', 'Capital propio', 1000),
      number('lev', 'Apalancamiento', 5, suffix: 'x'),
      pct('mov', 'Movimiento del precio', 3),
    ],
    (v) {
      final g = v['capital'] * v['lev'] * v.r('mov');
      return Out(
        'Resultado',
        v.m(g),
        rows: [
          ('Posición total', v.m(v['capital'] * v['lev'])),
          ('Sobre tu capital', v.p(g / v['capital'])),
          ('Caída que liquida tu capital', v.p(1 / v['lev'])),
        ],
      );
    },
    keywords: 'margen leverage apalancamiento',
  ),
  Calc(
    'costo-comisiones-fondo',
    'Impacto de las comisiones de un fondo',
    'Cuánto te cuesta la comisión anual a largo plazo',
    Cat.inversion,
    [
      money('inicial', 'Inversión', 10000),
      money('aporte', 'Aporte mensual', 200),
      pct('ret', 'Rentabilidad anual bruta', 8),
      pct('com', 'Comisión anual', 1.5),
      years('anios', 'Años', 20),
    ],
    (v) {
      final n = (v['anios'] * 12).round();
      final a = fv(eaToPeriodic(v.r('ret'), 12), n, v['aporte'], v['inicial']);
      final b = fv(
        eaToPeriodic(v.r('ret') - v.r('com'), 12),
        n,
        v['aporte'],
        v['inicial'],
      );
      return Out(
        'Te cuesta la comisión',
        v.m(a - b),
        rows: [
          ('Sin comisión', v.m(a)),
          ('Con comisión', v.m(b)),
          ('Porcentaje perdido', v.p((a - b) / a)),
        ],
      );
    },
    keywords: 'expense ratio ter comision fondo etf administracion',
  ),
  Calc(
    'rentabilidad-real-neta',
    'Rentabilidad real después de impuestos',
    'Lo que de verdad ganas tras inflación e impuestos',
    Cat.inversion,
    [
      pct('ret', 'Rentabilidad nominal', 10),
      pct('imp', 'Impuesto sobre la ganancia', 10),
      pct('inf', 'Inflación', 5),
    ],
    (v) {
      final neta = v.r('ret') * (1 - v.r('imp'));
      return Out(
        'Rentabilidad real neta',
        v.p((1 + neta) / (1 + v.r('inf')) - 1),
        rows: [
          ('Después de impuestos', v.p(neta)),
          (
            'Real antes de impuestos',
            v.p((1 + v.r('ret')) / (1 + v.r('inf')) - 1),
          ),
        ],
      );
    },
    keywords: 'real neta inflacion impuestos',
  ),
  Calc(
    'sharpe',
    'Índice de Sharpe',
    'Rentabilidad extra por unidad de riesgo',
    Cat.inversion,
    [
      pct('ret', 'Rentabilidad anual', 12),
      pct('rf', 'Tasa libre de riesgo', 4),
      pct('vol', 'Volatilidad anual', 15),
    ],
    (v) => Out(
      'Sharpe',
      v.n((v['ret'] - v['rf']) / v['vol'], dec: 2),
      note: 'Mayor que 1 suele considerarse bueno.',
    ),
    keywords: 'sharpe ratio riesgo volatilidad',
  ),
  Calc(
    'capm',
    'Costo del patrimonio (CAPM)',
    'Rentabilidad exigida según el riesgo de mercado',
    Cat.inversion,
    [
      pct('rf', 'Tasa libre de riesgo', 4.2),
      number('beta', 'Beta', 1.1),
      pct('prima', 'Prima de riesgo de mercado', 5.5),
      pct('pais', 'Riesgo país', 0),
    ],
    (v) => Out(
      'Rentabilidad exigida',
      v.p(v.r('rf') + v['beta'] * v.r('prima') + v.r('pais')),
    ),
    keywords: 'capm beta costo de capital ke riesgo pais',
  ),
  Calc(
    'black-scholes',
    'Precio de una opción (Black-Scholes)',
    'Valor teórico de un call y un put europeos',
    Cat.inversion,
    [
      money('s', 'Precio de la acción', 100),
      money('k', 'Precio de ejercicio', 105),
      number('dias', 'Días al vencimiento', 60, suffix: 'días'),
      pct('r', 'Tasa libre de riesgo', 4),
      pct('vol', 'Volatilidad anual', 25),
    ],
    (v) {
      final t = v['dias'] / 365,
          s = v['s'],
          k = v['k'],
          r = v.r('r'),
          sg = v.r('vol');
      final d1 =
          (math.log(s / k) + (r + sg * sg / 2) * t) / (sg * math.sqrt(t));
      final d2 = d1 - sg * math.sqrt(t);
      final call = s * normCdf(d1) - k * math.exp(-r * t) * normCdf(d2);
      final put = k * math.exp(-r * t) * normCdf(-d2) - s * normCdf(-d1);
      return Out(
        'Call',
        v.m(call),
        rows: [('Put', v.m(put)), ('Delta del call', v.n(normCdf(d1), dec: 3))],
      );
    },
    keywords: 'opciones options call put black scholes derivados',
  ),
  Calc(
    'ganancia-opcion',
    'Ganancia de una opción al vencimiento',
    'Resultado de comprar un call o un put',
    Cat.inversion,
    [
      choice('tipo', 'Tipo', const ['Call', 'Put']),
      money('strike', 'Precio de ejercicio', 100),
      money('prima', 'Prima pagada por acción', 4),
      money('final', 'Precio al vencimiento', 110),
      int_('contratos', 'Contratos (100 acciones)', 1),
    ],
    (v) {
      final intr = v.i('tipo') == 0
          ? math.max(0.0, v['final'] - v['strike'])
          : math.max(0.0, v['strike'] - v['final']);
      final g = (intr - v['prima']) * 100 * v.i('contratos');
      return Out(
        'Resultado',
        v.m(g),
        rows: [
          (
            'Punto de equilibrio',
            v.m(
              v.i('tipo') == 0
                  ? v['strike'] + v['prima']
                  : v['strike'] - v['prima'],
            ),
          ),
          (
            'Rentabilidad sobre la prima',
            v.p(g / (v['prima'] * 100 * v.i('contratos'))),
          ),
        ],
      );
    },
    keywords: 'opcion call put payoff vencimiento',
  ),
  Calc(
    'volatilidad-anual',
    'Volatilidad anualizada',
    'Convierte la volatilidad diaria o mensual a anual',
    Cat.inversion,
    [
      pct('vol', 'Volatilidad del periodo', 1.2),
      choice('per', 'Periodo', const [
        'Diaria (252 días)',
        'Semanal',
        'Mensual',
      ]),
    ],
    (v) => Out(
      'Volatilidad anual',
      v.p(v.r('vol') * math.sqrt([252, 52, 12][v.i('per')])),
    ),
    keywords: 'volatilidad desviacion estandar riesgo',
  ),
  Calc(
    'portafolio-ponderado',
    'Rentabilidad de un portafolio',
    'Rentabilidad promedio ponderada de tus activos',
    Cat.inversion,
    [
      money('a', 'Valor activo 1', 5000),
      pct('ra', 'Rentabilidad 1', 10),
      money('b', 'Valor activo 2', 3000),
      pct('rb', 'Rentabilidad 2', 5),
      money('c', 'Valor activo 3', 2000),
      pct('rc', 'Rentabilidad 3', -2),
    ],
    (v) {
      final t = v['a'] + v['b'] + v['c'];
      final r =
          (v['a'] * v.r('ra') + v['b'] * v.r('rb') + v['c'] * v.r('rc')) / t;
      return Out(
        'Rentabilidad del portafolio',
        v.p(r),
        rows: [
          ('Ganancia', v.m(t * r)),
          ('Peso activo 1', v.p(v['a'] / t)),
          ('Peso activo 2', v.p(v['b'] / t)),
          ('Peso activo 3', v.p(v['c'] / t)),
        ],
      );
    },
    keywords: 'portafolio cartera ponderado diversificacion',
  ),
  Calc(
    'rebalanceo',
    'Rebalanceo de portafolio',
    'Cuánto mover para volver a tu mezcla objetivo',
    Cat.inversion,
    [
      money('acc', 'Valor en acciones', 7000),
      money('bonos', 'Valor en renta fija', 3000),
      pct('obj', 'Objetivo en acciones', 60),
    ],
    (v) {
      final t = v['acc'] + v['bonos'];
      final mov = v['acc'] - t * v.r('obj');
      return Out(
        mov >= 0 ? 'Vende acciones' : 'Compra acciones',
        v.m(mov.abs()),
        rows: [
          ('Acciones hoy', v.p(v['acc'] / t)),
          ('Objetivo', v.m(t * v.r('obj'))),
        ],
      );
    },
    keywords: 'rebalancear asignacion activos 60 40',
  ),
  Calc(
    'split-acciones',
    'División de acciones (split)',
    'Acciones y precio después de un split',
    Cat.inversion,
    [
      number('acciones', 'Acciones que tienes', 10),
      money('precio', 'Precio antes', 900),
      number('ratio', 'Proporción (por cada acción)', 4),
    ],
    (v) => Out(
      'Acciones nuevas',
      v.n(v['acciones'] * v['ratio'], dec: 0),
      rows: [
        ('Precio después', v.m(v['precio'] / v['ratio'])),
        ('Valor (no cambia)', v.m(v['acciones'] * v['precio'])),
      ],
    ),
    keywords: 'split desdoblamiento',
  ),
  Calc(
    'rentabilidad-anualizada-dias',
    'Rentabilidad anualizada por días',
    'Lleva una ganancia de pocos días a tasa anual',
    Cat.inversion,
    [
      money('compra', 'Valor inicial', 1000),
      money('venta', 'Valor final', 1030),
      int_('dias', 'Días', 45, suffix: 'días'),
    ],
    (v) => Out(
      'Anualizada',
      v.p(pw(v['venta'] / v['compra'], 365 / v.i('dias')) - 1),
      rows: [('En el periodo', v.p(v['venta'] / v['compra'] - 1))],
    ),
    keywords: 'anualizar rentabilidad dias',
  ),
  Calc(
    'inversion-periodica',
    'Inversión periódica (DCA)',
    'Cuánto acumulas invirtiendo lo mismo cada mes',
    Cat.inversion,
    [
      money('aporte', 'Aporte mensual', 300),
      pct('tasa', 'Rentabilidad anual esperada', 9),
      years('anios', 'Años', 25),
    ],
    (v) {
      final n = (v['anios'] * 12).round();
      final f = fv(eaToPeriodic(v.r('tasa'), 12), n, v['aporte']);
      return Out(
        'Valor final',
        v.m(f),
        rows: [
          ('Total aportado', v.m(v['aporte'] * n)),
          ('Rendimientos', v.m(f - v['aporte'] * n)),
        ],
      );
    },
    keywords: 'dca promediar invertir cada mes etf indice',
  ),

  // ───────────── Bonos ─────────────
  Calc(
    'precio-bono',
    'Precio de un bono',
    'Valor de un bono según su cupón y la tasa de mercado',
    Cat.bonos,
    [
      money('nominal', 'Valor nominal', 1000),
      pct('cupon', 'Cupón anual', 7),
      pct('tir', 'Rendimiento exigido (TIR)', 9),
      years('anios', 'Años al vencimiento', 5),
      choice('f', 'Pagos al año', const ['1', '2', '4', '12']),
    ],
    (v) {
      final f = [1, 2, 4, 12][v.i('f')];
      final n = (v['anios'] * f).round();
      final y = eaToPeriodic(v.r('tir'), f);
      final c = v['nominal'] * v.r('cupon') / f;
      final p = pvAnnuity(y, n, c) + v['nominal'] / pw(1 + y, n);
      return Out(
        'Precio',
        v.m(p),
        rows: [
          ('Precio (% del nominal)', v.p(p / v['nominal'])),
          ('Cupón por periodo', v.m(c)),
        ],
        note: 'La TIR se toma como efectiva anual.',
      );
    },
    keywords: 'bono precio cupon tes treasury renta fija',
  ),
  Calc(
    'tir-bono',
    'Rendimiento al vencimiento de un bono (TIR)',
    'La rentabilidad anual si compras a un precio y lo mantienes',
    Cat.bonos,
    [
      money('precio', 'Precio de compra', 950),
      money('nominal', 'Valor nominal', 1000),
      pct('cupon', 'Cupón anual', 6),
      years('anios', 'Años al vencimiento', 4),
      choice('f', 'Pagos al año', const ['1', '2', '4', '12']),
    ],
    (v) {
      final f = [1, 2, 4, 12][v.i('f')];
      final n = (v['anios'] * f).round();
      final c = v['nominal'] * v.r('cupon') / f;
      final flows = [
        -v['precio'],
        for (var t = 1; t <= n; t++) c + (t == n ? v['nominal'] : 0),
      ];
      final y = irr(flows);
      return Out(
        'TIR (E.A.)',
        v.p(periodicToEa(y, f)),
        rows: [
          ('Rendimiento corriente', v.p(c * f / v['precio'])),
          ('Nominal anual', v.p(y * f)),
        ],
      );
    },
    keywords: 'ytm yield to maturity tir bono',
  ),
  Calc(
    'rendimiento-corriente',
    'Rendimiento corriente de un bono',
    'Cupón anual frente al precio',
    Cat.bonos,
    [
      money('precio', 'Precio', 980),
      money('nominal', 'Nominal', 1000),
      pct('cupon', 'Cupón anual', 5),
    ],
    (v) => Out(
      'Rendimiento corriente',
      v.p(v['nominal'] * v.r('cupon') / v['precio']),
    ),
    keywords: 'current yield cupon',
  ),
  Calc(
    'duracion-bono',
    'Duración de un bono',
    'Duración de Macaulay y modificada: sensibilidad a tasas',
    Cat.bonos,
    [
      money('nominal', 'Nominal', 1000),
      pct('cupon', 'Cupón anual', 6),
      pct('tir', 'TIR', 8),
      years('anios', 'Años', 7),
      choice('f', 'Pagos al año', const ['1', '2']),
    ],
    (v) {
      final f = [1, 2][v.i('f')];
      final n = (v['anios'] * f).round();
      final y = v.r('tir') / f, c = v['nominal'] * v.r('cupon') / f;
      var p = 0.0, w = 0.0;
      for (var t = 1; t <= n; t++) {
        final cf = c + (t == n ? v['nominal'] : 0);
        final d = cf / pw(1 + y, t);
        p += d;
        w += t * d;
      }
      final mac = w / p / f;
      final mod = mac / (1 + y);
      return Out(
        'Duración modificada',
        v.n(mod, dec: 2),
        rows: [
          ('Duración de Macaulay (años)', v.n(mac, dec: 2)),
          ('Precio', v.m(p)),
          ('Cambio de precio si la tasa sube 1 %', v.p(-mod / 100)),
        ],
      );
    },
    keywords: 'duration duracion macaulay modificada sensibilidad',
  ),
  Calc(
    'bono-cupon-cero',
    'Bono cupón cero',
    'Precio de un título que paga todo al final',
    Cat.bonos,
    [
      money('nominal', 'Valor nominal', 1000),
      pct('tasa', 'Rendimiento anual', 8),
      years('anios', 'Años', 3),
    ],
    (v) {
      final p = v['nominal'] / pw(1 + v.r('tasa'), v['anios']);
      return Out(
        'Precio',
        v.m(p),
        rows: [('Descuento', v.m(v['nominal'] - p))],
      );
    },
    keywords: 'cupon cero zero coupon descuento',
  ),
  Calc(
    'titulo-descuento',
    'Letras y títulos al descuento',
    'Precio y rendimiento de letras, Cetes o T-bills',
    Cat.bonos,
    [
      money('nominal', 'Valor nominal', 10000),
      pct('desc', 'Tasa de descuento anual', 7),
      int_('dias', 'Días al vencimiento', 91, suffix: 'días'),
      choice('base', 'Año base', const ['360 días', '365 días']),
    ],
    (v) {
      final b = v.i('base') == 0 ? 360 : 365;
      final p = v['nominal'] * (1 - v.r('desc') * v.i('dias') / b);
      final rend = (v['nominal'] / p - 1) * b / v.i('dias');
      return Out(
        'Precio',
        v.m(p),
        rows: [
          ('Ganancia', v.m(v['nominal'] - p)),
          ('Rendimiento simple anual', v.p(rend)),
          (
            'Rendimiento efectivo anual',
            v.p(pw(v['nominal'] / p, 365 / v.i('dias')) - 1),
          ),
        ],
      );
    },
    keywords: 'cetes t-bill letras tesoro descuento',
  ),
  Calc(
    'interes-corrido',
    'Interés corrido de un bono',
    'Intereses acumulados desde el último cupón',
    Cat.bonos,
    [
      money('nominal', 'Nominal', 100000),
      pct('cupon', 'Cupón anual', 7),
      int_('dias', 'Días desde el último cupón', 90, suffix: 'días'),
      int_('periodo', 'Días del periodo', 365, suffix: 'días'),
      choice('f', 'Pagos al año', const ['1', '2', '4']),
    ],
    (v) {
      final f = [1, 2, 4][v.i('f')];
      final ic = v['nominal'] * v.r('cupon') / f * v.i('dias') / v.i('periodo');
      return Out('Interés corrido', v.m(ic));
    },
    keywords: 'accrued interest corrido precio sucio limpio',
  ),
  Calc(
    'cdb-brasil',
    'CDB, LCI e LCA',
    'Rendimento líquido com IR regressivo',
    Cat.bonos,
    [
      money('valor', 'Valor aplicado', 10000),
      pct('cdi', 'CDI anual', 14.9),
      pct('perc', '% do CDI', 100),
      int_('dias', 'Prazo', 365, suffix: 'dias'),
      choice('tipo', 'Tipo', const ['CDB (com IR)', 'LCI/LCA (isento)']),
    ],
    (v) {
      final a = v.r('cdi') * v.r('perc');
      final bruto = v['valor'] * (pw(1 + a, v.i('dias') / 365) - 1);
      final d = v.i('dias');
      final ir = v.i('tipo') == 1
          ? 0.0
          : (d <= 180
                ? 0.225
                : d <= 360
                ? 0.20
                : d <= 720
                ? 0.175
                : 0.15);
      final liq = bruto * (1 - ir);
      return Out(
        'Rendimento líquido',
        v.m(liq),
        rows: [
          ('Rendimento bruto', v.m(bruto)),
          ('Alíquota de IR', v.p(ir, dec: 1)),
          ('Valor final', v.m(v['valor'] + liq)),
        ],
        note: 'IR regressivo: 22,5 % até 180 dias, 20 % até 360, 17,5 % até 720, 15 % acima. Para IOF, prazo abaixo de 30 dias tem cobrança extra.',
      );
    },
    countries: {'BR'},
    keywords: 'cdb lci lca cdi renda fixa brasil',
  ),
  Calc(
    'poupanca-vs-cdb',
    'Poupança vs. CDB',
    'Qual rende mais no mesmo prazo',
    Cat.bonos,
    [
      money('valor', 'Valor', 10000),
      pct('selic', 'Selic anual', 15),
      pct('tr', 'TR mensal', 0.17),
      pct('cdi', 'CDI anual', 14.9),
      pct('perc', 'CDB: % do CDI', 100),
      int_('meses', 'Meses', 12, suffix: 'meses'),
    ],
    (v) {
      final m = v.i('meses');
      final pm = v['selic'] > 8.5
          ? 0.005 + v.r('tr')
          : 0.7 * eaToPeriodic(v.r('selic'), 12) + v.r('tr');
      final poup = v['valor'] * (pw(1 + pm, m) - 1);
      final dias = m * 30;
      final ir = dias <= 180
          ? 0.225
          : dias <= 360
          ? 0.20
          : dias <= 720
          ? 0.175
          : 0.15;
      final cdb =
          v['valor'] *
          (pw(1 + v.r('cdi') * v.r('perc'), m / 12) - 1) *
          (1 - ir);
      return Out(
        poup >= cdb ? 'Rende mais: Poupança' : 'Rende mais: CDB',
        v.m((poup - cdb).abs()),
        rows: [('Poupança (isenta)', v.m(poup)), ('CDB líquido', v.m(cdb))],
        note: 'Regra da poupança: 0,5 % ao mês + TR com Selic acima de 8,5 %; senão 70 % da Selic + TR.',
      );
    },
    countries: {'BR'},
    keywords: 'poupanca cdb comparar brasil',
  ),
  Calc(
    'rendimiento-neto-titulo',
    'Rendimiento neto de un título',
    'Tasa después de la retención o el impuesto',
    Cat.bonos,
    [
      pct('tasa', 'Tasa bruta anual', 10),
      pct('imp', 'Retención o impuesto', 4),
    ],
    (v) => Out('Tasa neta', v.p(v.r('tasa') * (1 - v.r('imp')))),
    keywords: 'neto despues de impuestos retencion tes',
  ),

  // ───────────── Jubilación ─────────────
  Calc(
    'ahorro-retiro',
    'Ahorro para el retiro',
    'Cuánto tendrás al jubilarte y la renta que te da',
    Cat.retiro,
    [
      int_('edad', 'Edad actual', 30, suffix: 'años'),
      int_('retiro', 'Edad de retiro', 62, suffix: 'años'),
      money('actual', 'Ahorro actual', 5000),
      money('aporte', 'Aporte mensual', 300),
      pct('tasa', 'Rentabilidad anual', 7),
      pct('inf', 'Inflación esperada', 4),
    ],
    (v) {
      final n = (v.i('retiro') - v.i('edad')) * 12;
      final f = fv(eaToPeriodic(v.r('tasa'), 12), n, v['aporte'], v['actual']);
      final real = f / pw(1 + v.r('inf'), n / 12);
      return Out(
        'Saldo al retiro',
        v.m(f),
        rows: [
          ('En dinero de hoy', v.m(real)),
          ('Retiro mensual (regla del 4 %)', v.m(f * 0.04 / 12)),
          ('Total aportado', v.m(v['actual'] + v['aporte'] * n)),
        ],
      );
    },
    keywords: 'jubilacion retiro pension ahorro vejez',
  ),
  Calc(
    'capital-para-retiro',
    '¿Cuánto necesito para jubilarme?',
    'Capital necesario para vivir de tus ahorros',
    Cat.retiro,
    [
      money('gasto', 'Gasto mensual deseado (de hoy)', 1500),
      money('pension', 'Pensión u otros ingresos mensuales', 400),
      years('anios', 'Años de retiro', 25),
      pct('tasa', 'Rentabilidad en el retiro', 5),
      pct('inf', 'Inflación', 3.5),
    ],
    (v) {
      final real = (1 + v.r('tasa')) / (1 + v.r('inf')) - 1;
      final need = math.max(0.0, v['gasto'] - v['pension']);
      final c = pvAnnuity(
        eaToPeriodic(real, 12),
        (v['anios'] * 12).round(),
        need,
      );
      return Out(
        'Capital necesario (de hoy)',
        v.m(c),
        rows: [
          ('Rentabilidad real', v.p(real)),
          ('Con la regla del 4 %', v.m(need * 12 / 0.04)),
        ],
      );
    },
    keywords: 'cuanto necesito jubilarme retiro capital',
  ),
  Calc(
    'regla-4',
    'Regla del 4 %',
    'Cuánto puedes retirar cada año de tus ahorros',
    Cat.retiro,
    [
      money('capital', 'Capital ahorrado', 500000),
      pct('tasa', 'Tasa de retiro', 4),
    ],
    (v) => Out(
      'Retiro mensual',
      v.m(v['capital'] * v.r('tasa') / 12),
      rows: [('Retiro anual', v.m(v['capital'] * v.r('tasa')))],
    ),
    keywords: 'regla 4 safe withdrawal rate swr',
  ),
  Calc(
    'cuanto-dura-ahorro',
    '¿Cuánto duran mis ahorros?',
    'Meses que alcanza tu dinero retirando cada mes',
    Cat.retiro,
    [
      money('capital', 'Ahorros', 100000),
      money('retiro', 'Retiro mensual', 1200),
      pct('tasa', 'Rentabilidad anual', 5),
    ],
    (v) {
      final n = nper(eaToPeriodic(v.r('tasa'), 12), v['retiro'], v['capital']);
      return Out(
        'Duración',
        n.isFinite ? v.t(n) : 'Para siempre',
        note: n.isFinite ? null : 'La rentabilidad cubre el retiro.',
      );
    },
    keywords: 'duracion ahorros retiro cuanto dura',
  ),
  Calc(
    'renta-vitalicia',
    'Renta mensual de un capital',
    'Pago mensual fijo que da tu capital durante unos años',
    Cat.retiro,
    [
      money('capital', 'Capital', 200000),
      pct('tasa', 'Rentabilidad anual', 5),
      years('anios', 'Años', 20),
    ],
    (v) => Out(
      'Pago mensual',
      v.m(
        pmt(
          eaToPeriodic(v.r('tasa'), 12),
          (v['anios'] * 12).round(),
          v['capital'],
        ),
      ),
    ),
    keywords: 'anualidad renta vitalicia retiro programado',
  ),
  Calc(
    'numero-fire',
    'Número FIRE',
    'Independencia financiera: cuánto necesitas y en cuánto llegas',
    Cat.retiro,
    [
      money('gasto', 'Gasto anual', 24000),
      pct('swr', 'Tasa de retiro segura', 4),
      money('actual', 'Patrimonio invertido', 50000),
      money('ahorro', 'Ahorro mensual', 1000),
      pct('tasa', 'Rentabilidad real anual', 5),
    ],
    (v) {
      final meta = v['gasto'] / v.r('swr');
      final n = nperSave(
        eaToPeriodic(v.r('tasa'), 12),
        v['ahorro'],
        v['actual'],
        meta,
      );
      return Out(
        'Número FIRE',
        v.m(meta),
        rows: [
          ('Tiempo para lograrlo', n.isFinite ? v.t(n) : '—'),
          ('Avance', v.p(math.min(1, v['actual'] / meta))),
        ],
      );
    },
    keywords: 'fire independencia financiera retiro anticipado',
  ),
  Calc(
    'coast-fire',
    'Coast FIRE',
    'Cuánto necesitas hoy para dejar de ahorrar y aun así retirarte',
    Cat.retiro,
    [
      int_('edad', 'Edad actual', 30, suffix: 'años'),
      int_('retiro', 'Edad de retiro', 60, suffix: 'años'),
      money('meta', 'Meta al retiro', 600000),
      pct('tasa', 'Rentabilidad real anual', 5),
      money('actual', 'Invertido hoy', 80000),
    ],
    (v) {
      final need = v['meta'] / pw(1 + v.r('tasa'), v.i('retiro') - v.i('edad'));
      return Out(
        'Necesitas hoy',
        v.m(need),
        rows: [
          (
            v['actual'] >= need ? 'Ya lo lograste' : 'Te falta',
            v.m((need - v['actual']).abs()),
          ),
        ],
      );
    },
    keywords: 'coast fire',
  ),
  Calc(
    'costo-esperar',
    'El costo de empezar tarde',
    'Cuánto pierdes por esperar unos años para ahorrar',
    Cat.retiro,
    [
      money('aporte', 'Aporte mensual', 200),
      pct('tasa', 'Rentabilidad anual', 8),
      years('anios', 'Años hasta el retiro', 35),
      years('espera', 'Años de espera', 5),
    ],
    (v) {
      final i = eaToPeriodic(v.r('tasa'), 12);
      final a = fv(i, (v['anios'] * 12).round(), v['aporte']);
      final b = fv(i, ((v['anios'] - v['espera']) * 12).round(), v['aporte']);
      return Out(
        'Pierdes',
        v.m(a - b),
        rows: [('Si empiezas hoy', v.m(a)), ('Si esperas', v.m(b))],
      );
    },
    keywords: 'empezar tarde esperar costo oportunidad',
  ),
  Calc(
    'pension-capitalizacion',
    'Pensión por ahorro individual',
    'Proyección de una cuenta individual (AFP, Afore o fondo privado)',
    Cat.retiro,
    [
      money('salario', 'Salario mensual', 1500),
      pct('aporte', 'Aporte a la cuenta', 10),
      money('saldo', 'Saldo actual', 10000),
      pct('tasa', 'Rentabilidad anual neta', 5),
      pct('sube', 'Aumento real del salario', 1),
      years('anios', 'Años hasta pensionarte', 30),
      years('vida', 'Años de pensión', 22),
    ],
    (v) {
      final i = eaToPeriodic(v.r('tasa'), 12);
      var s = v['saldo'], sal = v['salario'];
      for (var k = 0; k < (v['anios'] * 12).round(); k++) {
        if (k > 0 && k % 12 == 0) sal *= 1 + v.r('sube');
        s = s * (1 + i) + sal * v.r('aporte');
      }
      final p = pmt(i, (v['vida'] * 12).round(), s);
      return Out(
        'Pensión mensual estimada',
        v.m(p),
        rows: [
          ('Saldo al pensionarte', v.m(s)),
          ('Tasa de reemplazo', v.p(p / sal)),
        ],
        note: 'En valores de hoy si la rentabilidad es real. Es una proyección, no el cálculo oficial de tu fondo.',
      );
    },
    keywords: 'afp afore pension fondo privado capitalizacion individual',
  ),
  Calc(
    'aporte-voluntario-pension',
    'Aporte voluntario a pensión',
    'Cuánto suma aportar un extra cada mes',
    Cat.retiro,
    [
      money('aporte', 'Aporte voluntario mensual', 100),
      pct('tasa', 'Rentabilidad anual', 6),
      years('anios', 'Años', 20),
      pct('beneficio', 'Ahorro de impuestos (tu tasa marginal)', 19),
    ],
    (v) {
      final n = (v['anios'] * 12).round();
      final f = fv(eaToPeriodic(v.r('tasa'), 12), n, v['aporte']);
      return Out(
        'Valor acumulado',
        v.m(f),
        rows: [
          ('Aportado', v.m(v['aporte'] * n)),
          (
            'Ahorro de impuestos estimado al año',
            v.m(v['aporte'] * 12 * v.r('beneficio')),
          ),
        ],
      );
    },
    keywords: 'pension voluntaria afc ppr previdencia privada apv',
  ),
];
