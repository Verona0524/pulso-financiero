import 'dart:math' as math;

import 'engine.dart';

/// Créditos, vivienda y vehículo.
final creditoCalcs = <Calc>[
  // ───────────── Créditos y préstamos ─────────────
  Calc(
    'cuota-credito',
    'Cuota de un crédito',
    'Cuota fija mensual, intereses y total a pagar',
    Cat.credito,
    [
      money('monto', 'Monto del préstamo', 10000),
      pct('tasa', 'Tasa anual', 18),
      rateType(),
      months('n', 'Plazo', 36),
    ],
    (v) {
      final i = v.monthly('tasa'), n = v.i('n');
      final c = pmt(i, n, v['monto']);
      return Out(
        'Cuota mensual',
        v.m(c),
        rows: [
          ('Total a pagar', v.m(c * n)),
          ('Total de intereses', v.m(c * n - v['monto'])),
          ('Tasa mensual', v.p(i, dec: 3)),
        ],
      );
    },
    keywords: 'prestamo cuota fija sistema frances libre inversion consumo',
  ),
  Calc(
    'plazo-credito',
    'Plazo para pagar un crédito',
    'Cuántos meses tardas pagando una cuota que tú eliges',
    Cat.credito,
    [
      money('monto', 'Monto del préstamo', 10000),
      pct('tasa', 'Tasa anual', 18),
      rateType(),
      money('cuota', 'Cuota que puedes pagar', 500),
    ],
    (v) {
      final i = v.monthly('tasa');
      final n = nper(i, v['cuota'], v['monto']);
      if (!n.isFinite) {
        return Out(
          'Plazo',
          'No alcanza',
          note:
              'La cuota no cubre ni los intereses del mes (${v.m(v['monto'] * i)}).',
        );
      }
      return Out(
        'Plazo',
        v.t(n),
        rows: [
          ('Número de cuotas', v.n(n.ceilToDouble(), dec: 0)),
          ('Intereses totales', v.m(v['cuota'] * n - v['monto'])),
        ],
      );
    },
    keywords: 'cuantos meses tiempo pagar deuda',
  ),
  Calc(
    'monto-maximo-credito',
    'Monto máximo que te pueden prestar',
    'Según la cuota que puedes pagar cada mes',
    Cat.credito,
    [
      money('cuota', 'Cuota mensual disponible', 500),
      pct('tasa', 'Tasa anual', 18),
      rateType(),
      months('n', 'Plazo', 60),
    ],
    (v) {
      final p = pvAnnuity(v.monthly('tasa'), v.i('n'), v['cuota']);
      return Out(
        'Monto máximo',
        v.m(p),
        rows: [
          ('Total pagado', v.m(v['cuota'] * v.i('n'))),
          ('Intereses', v.m(v['cuota'] * v.i('n') - p)),
        ],
      );
    },
    keywords: 'capacidad de endeudamiento cuanto me prestan',
  ),
  Calc(
    'tasa-implicita-credito',
    'Tasa real de un crédito',
    'Descubre la tasa que te cobran a partir de la cuota',
    Cat.credito,
    [
      money('monto', 'Monto recibido', 10000),
      money('cuota', 'Cuota mensual', 400),
      months('n', 'Número de cuotas', 36),
    ],
    (v) {
      final i = rate(v.i('n'), v['cuota'], v['monto']);
      return Out(
        'Tasa efectiva anual',
        v.p(periodicToEa(i, 12)),
        rows: [
          ('Tasa mensual', v.p(i, dec: 3)),
          ('Nominal anual', v.p(i * 12)),
          ('Intereses totales', v.m(v['cuota'] * v.i('n') - v['monto'])),
        ],
      );
    },
    keywords: 'tasa oculta costo real cuanto me cobran interes efectivo',
  ),
  Calc(
    'abono-capital',
    'Abono extra a capital',
    'Cuánto ahorras si abonas: menos plazo o menos cuota',
    Cat.credito,
    [
      money('monto', 'Monto original', 20000),
      pct('tasa', 'Tasa anual', 16),
      rateType(),
      months('n', 'Plazo total', 60),
      int_('k', 'Cuotas ya pagadas', 12),
      money('abono', 'Abono extra', 3000),
    ],
    (v) {
      final i = v.monthly('tasa'), n = v.i('n'), k = v.i('k').clamp(0, n);
      final c = pmt(i, n, v['monto']);
      final saldo = balanceAfter(i, n, v['monto'], k);
      final restante = n - k;
      final nuevo = math.max(0.0, saldo - v['abono']);
      final nPlazo = nper(i, c, nuevo);
      final cuotaNueva = pmt(i, restante, nuevo);
      final intSin = c * restante - saldo;
      final intPlazo = c * nPlazo - nuevo;
      final intCuota = cuotaNueva * restante - nuevo;
      return Out(
        'Ahorro reduciendo plazo',
        v.m(intSin - intPlazo),
        rows: [
          ('Saldo antes del abono', v.m(saldo)),
          ('Nuevo plazo restante', v.t(nPlazo)),
          (
            'Meses que te ahorras',
            v.n(restante - nPlazo.ceil().toDouble(), dec: 0),
          ),
          ('Si prefieres bajar la cuota', v.m(cuotaNueva)),
          ('Ahorro bajando la cuota', v.m(intSin - intCuota)),
        ],
      );
    },
    keywords: 'prepago abonar pago anticipado reducir plazo cuota',
  ),
  Calc(
    'saldo-credito',
    'Saldo pendiente de un crédito',
    'Cuánto debes después de pagar varias cuotas',
    Cat.credito,
    [
      money('monto', 'Monto original', 20000),
      pct('tasa', 'Tasa anual', 16),
      rateType(),
      months('n', 'Plazo total', 60),
      int_('k', 'Cuotas pagadas', 24),
    ],
    (v) {
      final i = v.monthly('tasa'), n = v.i('n'), k = v.i('k').clamp(0, n);
      final c = pmt(i, n, v['monto']);
      final s = balanceAfter(i, n, v['monto'], k);
      return Out(
        'Saldo pendiente',
        v.m(s),
        rows: [
          ('Cuota', v.m(c)),
          ('Capital pagado', v.m(v['monto'] - s)),
          ('Intereses pagados', v.m(c * k - (v['monto'] - s))),
          ('Cuotas que faltan', '${n - k}'),
        ],
      );
    },
    keywords: 'cuanto debo deuda restante amortizacion',
  ),
  Calc(
    'credito-abono-constante',
    'Crédito con abono constante a capital',
    'Sistema alemán: la cuota baja cada mes',
    Cat.credito,
    [
      money('monto', 'Monto del préstamo', 10000),
      pct('tasa', 'Tasa anual', 18),
      rateType(),
      months('n', 'Plazo', 36),
    ],
    (v) {
      final i = v.monthly('tasa'), n = v.i('n'), P = v['monto'];
      if (n <= 0) return const Out('Primera cuota', '—');
      final a = P / n;
      final interes = i * P * (n + 1) / 2;
      return Out(
        'Primera cuota',
        v.m(a + P * i),
        rows: [
          ('Última cuota', v.m(a + a * i)),
          ('Abono fijo a capital', v.m(a)),
          ('Total de intereses', v.m(interes)),
          ('Ahorro frente a cuota fija', v.m(pmt(i, n, P) * n - P - interes)),
        ],
      );
    },
    keywords: 'aleman amortizacion constante cuota decreciente',
  ),
  Calc(
    'interes-simple-prestamo',
    'Préstamo con interés simple',
    'Interés sobre el capital inicial, sin capitalizar',
    Cat.credito,
    [
      money('monto', 'Capital', 1000),
      pct('tasa', 'Tasa mensual', 2),
      months('n', 'Plazo', 6),
    ],
    (v) {
      final interes = v['monto'] * v.r('tasa') * v.i('n');
      return Out(
        'Total a devolver',
        v.m(v['monto'] + interes),
        rows: [
          ('Intereses', v.m(interes)),
          ('Equivale a E.A.', v.p(periodicToEa(v.r('tasa'), 12))),
        ],
      );
    },
    keywords: 'prestamo personal informal gota a gota amigo',
  ),
  Calc(
    'costo-total-credito',
    'Costo total del crédito (con seguros y comisiones)',
    'Tasa efectiva real incluyendo cargos (similar al CAT o TAE)',
    Cat.credito,
    [
      money('monto', 'Monto del préstamo', 10000),
      pct('tasa', 'Tasa anual', 18),
      rateType(),
      months('n', 'Plazo', 36),
      money('seguro', 'Seguro u otros cargos mensuales', 8),
      money('comision', 'Comisión de apertura (al inicio)', 150),
    ],
    (v) {
      final i = v.monthly('tasa'), n = v.i('n');
      final c = pmt(i, n, v['monto']) + v['seguro'];
      final real = rate(n, c, v['monto'] - v['comision']);
      return Out(
        'Costo efectivo anual',
        v.p(periodicToEa(real, 12)),
        rows: [
          ('Cuota total', v.m(c)),
          ('Tasa anunciada (E.A.)', v.p(periodicToEa(i, 12))),
          (
            'Costo total (intereses + cargos)',
            v.m(c * n - v['monto'] + v['comision']),
          ),
        ],
        note:
            'Incluye seguros y comisiones para comparar ofertas entre bancos.',
      );
    },
    keywords: 'cat tae costo anual total seguro comision apertura comparar',
  ),
  Calc(
    'credito-pago-final',
    'Crédito con pago final (globo)',
    'Cuota más baja dejando un saldo al final',
    Cat.credito,
    [
      money('monto', 'Monto', 20000),
      pct('tasa', 'Tasa anual', 14),
      rateType(),
      months('n', 'Plazo', 48),
      pct('globo', 'Pago final (% del monto)', 30),
    ],
    (v) {
      final i = v.monthly('tasa'), n = v.i('n');
      final b = v['monto'] * v.r('globo');
      final c = pmt(i, n, v['monto'], -b);
      return Out(
        'Cuota mensual',
        v.m(c),
        rows: [
          ('Pago final', v.m(b)),
          ('Cuota sin pago final', v.m(pmt(i, n, v['monto']))),
          ('Total de intereses', v.m(c * n + b - v['monto'])),
        ],
      );
    },
    keywords: 'balloon globo cuota residual',
  ),
  Calc(
    'credito-periodo-gracia',
    'Crédito con periodo de gracia',
    'Meses pagando solo intereses antes de la cuota completa',
    Cat.credito,
    [
      money('monto', 'Monto', 10000),
      pct('tasa', 'Tasa anual', 16),
      rateType(),
      months('g', 'Meses de gracia', 6),
      months('n', 'Plazo después de la gracia', 36),
    ],
    (v) {
      final i = v.monthly('tasa');
      final c = pmt(i, v.i('n'), v['monto']);
      final ig = v['monto'] * i;
      return Out(
        'Cuota después de la gracia',
        v.m(c),
        rows: [
          ('Pago en la gracia (solo intereses)', v.m(ig)),
          ('Intereses totales', v.m(ig * v.i('g') + c * v.i('n') - v['monto'])),
        ],
      );
    },
    keywords: 'gracia solo intereses carencia',
  ),
  Calc(
    'credito-estudiantil',
    'Crédito educativo',
    'Intereses que se suman mientras estudias y cuota al graduarte',
    Cat.credito,
    [
      money('monto', 'Monto prestado', 8000),
      pct('tasa', 'Tasa anual', 12),
      rateType(),
      years('estudio', 'Años de estudio (sin pagar)', 4),
      months('n', 'Plazo para pagar', 60),
    ],
    (v) {
      final i = v.monthly('tasa');
      final saldo = v['monto'] * pw(1 + i, (v['estudio'] * 12).round());
      final c = pmt(i, v.i('n'), saldo);
      return Out(
        'Cuota al graduarte',
        v.m(c),
        rows: [
          ('Saldo al terminar de estudiar', v.m(saldo)),
          ('Total pagado', v.m(c * v.i('n'))),
        ],
      );
    },
    keywords: 'icetex estudiantil universidad educacion student loan',
  ),
  Calc(
    'comparar-creditos',
    'Comparar dos créditos',
    'Cuál sale más barato según tasa y plazo',
    Cat.credito,
    [
      money('monto', 'Monto', 10000),
      pct('ta', 'Tasa anual opción A', 16),
      months('na', 'Plazo opción A', 36),
      pct('tb', 'Tasa anual opción B', 14),
      months('nb', 'Plazo opción B', 60),
      rateType(),
    ],
    (v) {
      final ca = pmt(v.monthly('ta'), v.i('na'), v['monto']);
      final cb = pmt(v.monthly('tb'), v.i('nb'), v['monto']);
      final ta = ca * v.i('na'), tb = cb * v.i('nb');
      return Out(
        ta <= tb ? 'Más barata: opción A' : 'Más barata: opción B',
        v.m((ta - tb).abs()),
        rows: [
          ('Cuota A', v.m(ca)),
          ('Total A', v.m(ta)),
          ('Cuota B', v.m(cb)),
          ('Total B', v.m(tb)),
        ],
        note: 'La cifra grande es la diferencia en el total pagado.',
      );
    },
    keywords: 'comparar ofertas bancos cual conviene',
  ),
  Calc(
    'refinanciar-credito',
    'Refinanciar o comprar cartera',
    'Si te conviene pasar tu deuda a otra tasa',
    Cat.credito,
    [
      money('saldo', 'Saldo actual', 15000),
      pct('t1', 'Tasa anual actual', 24),
      months('n1', 'Plazo restante', 36),
      pct('t2', 'Nueva tasa anual', 16),
      months('n2', 'Nuevo plazo', 36),
      money('costo', 'Costos del cambio', 200),
      rateType(),
    ],
    (v) {
      final c1 = pmt(v.monthly('t1'), v.i('n1'), v['saldo']);
      final c2 = pmt(v.monthly('t2'), v.i('n2'), v['saldo']);
      final ahorro = c1 * v.i('n1') - c2 * v.i('n2') - v['costo'];
      return Out(
        ahorro >= 0 ? 'Ahorro total' : 'Pierdes',
        v.m(ahorro.abs()),
        rows: [
          ('Cuota actual', v.m(c1)),
          ('Nueva cuota', v.m(c2)),
          ('Diferencia mensual', v.m(c1 - c2)),
        ],
      );
    },
    keywords: 'compra de cartera refinanciacion consolidar portabilidad',
  ),
  Calc(
    'capacidad-endeudamiento',
    'Capacidad de endeudamiento',
    'Cuota y monto máximos según tus ingresos',
    Cat.credito,
    [
      money('ingreso', 'Ingreso mensual', 3000),
      pct('limite', 'Porcentaje máximo para deudas', 30),
      money('otras', 'Cuotas que ya pagas', 200),
      pct('tasa', 'Tasa anual', 18),
      rateType(),
      months('n', 'Plazo', 60),
    ],
    (v) {
      final cuota = math.max(0.0, v['ingreso'] * v.r('limite') - v['otras']);
      return Out(
        'Monto máximo',
        v.m(pvAnnuity(v.monthly('tasa'), v.i('n'), cuota)),
        rows: [('Cuota máxima nueva', v.m(cuota))],
        note: 'Muchos bancos usan entre 30 % y 40 % del ingreso.',
      );
    },
    keywords: 'cuanto puedo pedir prestado ingreso nomina libranza',
  ),
  Calc(
    'interes-por-dias',
    'Intereses por días',
    'Intereses de un saldo durante unos días',
    Cat.credito,
    [
      money('saldo', 'Saldo', 1000),
      pct('tasa', 'Tasa efectiva anual', 25),
      int_('dias', 'Días', 45, suffix: 'días'),
    ],
    (v) {
      final i = pw(1 + v.r('tasa'), v.i('dias') / 365) - 1;
      return Out(
        'Intereses',
        v.m(v['saldo'] * i),
        rows: [
          ('Tasa diaria', v.p(eaToPeriodic(v.r('tasa'), 365), dec: 4)),
          ('Saldo final', v.m(v['saldo'] * (1 + i))),
        ],
      );
    },
    keywords: 'interes diario mora dias',
  ),
  Calc(
    'leasing-financiero',
    'Leasing financiero',
    'Canon mensual con opción de compra al final',
    Cat.credito,
    [
      money('valor', 'Valor del activo', 50000),
      pct('opcion', 'Opción de compra (%)', 10),
      pct('tasa', 'Tasa anual', 14),
      rateType(),
      months('n', 'Plazo', 60),
    ],
    (v) {
      final i = v.monthly('tasa');
      final c = pmt(i, v.i('n'), v['valor'], -v['valor'] * v.r('opcion'));
      return Out(
        'Canon mensual',
        v.m(c),
        rows: [
          ('Opción de compra', v.m(v['valor'] * v.r('opcion'))),
          ('Total pagado', v.m(c * v.i('n') + v['valor'] * v.r('opcion'))),
        ],
      );
    },
    keywords: 'leasing canon opcion de compra arrendamiento financiero',
  ),
  Calc(
    'cuota-creciente',
    'Crédito con cuota creciente',
    'La cuota sube un porcentaje cada año',
    Cat.credito,
    [
      money('monto', 'Monto', 50000),
      pct('tasa', 'Tasa anual', 13),
      rateType(),
      years('anios', 'Plazo', 15),
      pct('g', 'Aumento anual de la cuota', 4),
    ],
    (v) {
      final i = v.monthly('tasa'), n = (v['anios'] * 12).round();
      final gm = eaToPeriodic(v.r('g'), 12);
      // Gradiente geométrico mensual equivalente.
      final c1 = (i - gm).abs() < 1e-12
          ? v['monto'] * (1 + i) / n
          : v['monto'] * (i - gm) / (1 - pw((1 + gm) / (1 + i), n));
      return Out(
        'Primera cuota',
        v.m(c1),
        rows: [
          ('Última cuota', v.m(c1 * pw(1 + gm, n - 1))),
          ('Cuota fija equivalente', v.m(pmt(i, n, v['monto']))),
        ],
      );
    },
    keywords: 'gradiente geometrico cuota crece',
  ),

  // ───────────── Vivienda ─────────────
  Calc(
    'hipoteca',
    'Crédito hipotecario',
    'Cuota de vivienda según precio, cuota inicial y plazo',
    Cat.vivienda,
    [
      money('precio', 'Precio de la vivienda', 150000),
      pct('inicial', 'Cuota inicial', 30),
      pct('tasa', 'Tasa anual', 12),
      rateType(),
      years('anios', 'Plazo', 20),
    ],
    (v) {
      final prestamo = v['precio'] * (1 - v.r('inicial'));
      final n = (v['anios'] * 12).round();
      final c = pmt(v.monthly('tasa'), n, prestamo);
      return Out(
        'Cuota mensual',
        v.m(c),
        rows: [
          ('Valor del préstamo', v.m(prestamo)),
          ('Cuota inicial', v.m(v['precio'] - prestamo)),
          ('Total de intereses', v.m(c * n - prestamo)),
          ('Ingreso para que la cuota sea el 30 %', v.m(c / 0.3)),
        ],
      );
    },
    keywords: 'hipoteca vivienda casa apartamento mortgage credito hipotecario',
  ),
  Calc(
    'vivienda-asequible',
    '¿Qué vivienda puedo comprar?',
    'Precio máximo según tu ingreso y tu ahorro',
    Cat.vivienda,
    [
      money('ingreso', 'Ingreso mensual del hogar', 4000),
      pct('limite', 'Parte del ingreso para la cuota', 30),
      money('ahorro', 'Ahorro para cuota inicial', 30000),
      pct('tasa', 'Tasa anual', 12),
      rateType(),
      years('anios', 'Plazo', 20),
    ],
    (v) {
      final prestamo = pvAnnuity(
        v.monthly('tasa'),
        (v['anios'] * 12).round(),
        v['ingreso'] * v.r('limite'),
      );
      return Out(
        'Precio máximo',
        v.m(prestamo + v['ahorro']),
        rows: [
          ('Préstamo posible', v.m(prestamo)),
          ('Cuota mensual', v.m(v['ingreso'] * v.r('limite'))),
          (
            'Cuota inicial como % del precio',
            v.p(v['ahorro'] / (prestamo + v['ahorro'])),
          ),
        ],
      );
    },
    keywords: 'cuanta casa puedo comprar affordability',
  ),
  Calc(
    'hipoteca-gastos',
    'Costo mensual total de la vivienda',
    'Cuota más predial, seguros y administración',
    Cat.vivienda,
    [
      money('cuota', 'Cuota del crédito', 1200),
      money('predial', 'Impuesto predial anual', 900),
      money('seguro', 'Seguros anuales', 500),
      money('admin', 'Administración mensual', 150),
      money('servicios', 'Servicios mensuales', 120),
    ],
    (v) {
      final total =
          v['cuota'] +
          v['predial'] / 12 +
          v['seguro'] / 12 +
          v['admin'] +
          v['servicios'];
      return Out(
        'Costo mensual',
        v.m(total),
        rows: [
          ('Costo anual', v.m(total * 12)),
          ('Gastos además de la cuota', v.m(total - v['cuota'])),
        ],
      );
    },
    keywords: 'piti predial impuesto propiedad seguro administracion',
  ),
  Calc(
    'arrendar-o-comprar',
    '¿Arrendar o comprar?',
    'Compara tu patrimonio en ambos casos',
    Cat.vivienda,
    [
      money('precio', 'Precio de la vivienda', 150000),
      pct('inicial', 'Cuota inicial', 30),
      pct('tasa', 'Tasa del crédito (E.A.)', 12),
      years('anios', 'Plazo del crédito', 20),
      money('arriendo', 'Arriendo mensual equivalente', 800),
      pct('subeArriendo', 'Aumento anual del arriendo', 5),
      pct('valoriza', 'Valorización anual', 5),
      pct('renta', 'Rentabilidad si inviertes', 8),
      pct('gastos', 'Gastos anuales del propietario (% del precio)', 1.5),
      years('horizonte', 'Horizonte', 10),
    ],
    (v) {
      final n = (v['anios'] * 12).round(), h = (v['horizonte'] * 12).round();
      final i = eaToPeriodic(v.r('tasa'), 12),
          ri = eaToPeriodic(v.r('renta'), 12);
      final prestamo = v['precio'] * (1 - v.r('inicial'));
      final cuota = pmt(i, n, prestamo);
      var inv =
          v['precio'] *
          v.r('inicial'); // El inquilino invierte la cuota inicial
      var arriendo = v['arriendo'];
      for (var k = 0; k < h; k++) {
        if (k > 0 && k % 12 == 0) arriendo *= 1 + v.r('subeArriendo');
        final costoDueno =
            (k < n ? cuota : 0) + v['precio'] * v.r('gastos') / 12;
        inv = inv * (1 + ri) + (costoDueno - arriendo);
      }
      final valor = v['precio'] * pw(1 + v.r('valoriza'), v['horizonte']);
      final saldo = h >= n ? 0.0 : balanceAfter(i, n, prestamo, h);
      final comprar = valor - saldo;
      final mejor = comprar >= inv ? 'Comprar' : 'Arrendar e invertir';
      return Out(
        'Conviene: $mejor',
        v.m((comprar - inv).abs()),
        rows: [
          ('Patrimonio si compras', v.m(comprar)),
          ('Patrimonio si arriendas', v.m(inv)),
          ('Cuota del crédito', v.m(cuota)),
        ],
        note: 'Supone que quien arrienda invierte la cuota inicial y la diferencia mensual.',
      );
    },
    keywords: 'arriendo alquiler rentar comprar casa vs',
  ),
  Calc(
    'rentabilidad-arriendo',
    'Rentabilidad de un inmueble en arriendo',
    'Rentabilidad bruta y neta de alquilar una propiedad',
    Cat.vivienda,
    [
      money('precio', 'Precio de compra', 120000),
      money('arriendo', 'Arriendo mensual', 700),
      money('gastos', 'Gastos anuales (predial, admin, mantenimiento)', 1800),
      pct('vacancia', 'Vacancia (meses sin arrendar)', 5),
    ],
    (v) {
      final bruto = v['arriendo'] * 12;
      final neto = bruto * (1 - v.r('vacancia')) - v['gastos'];
      return Out(
        'Rentabilidad neta anual',
        v.p(neto / v['precio']),
        rows: [
          ('Rentabilidad bruta', v.p(bruto / v['precio'])),
          ('Ingreso neto anual', v.m(neto)),
          ('Años para recuperar', v.n(v['precio'] / neto, dec: 1)),
          ('Relación precio/arriendo', v.n(v['precio'] / bruto, dec: 1)),
        ],
      );
    },
    keywords: 'cap rate yield alquiler inversion inmobiliaria renta',
  ),
  Calc(
    'ahorro-cuota-inicial',
    'Ahorro para la cuota inicial',
    'Cuánto ahorrar al mes para la entrada de tu vivienda',
    Cat.vivienda,
    [
      money('precio', 'Precio de la vivienda', 150000),
      pct('inicial', 'Cuota inicial', 30),
      money('actual', 'Ya ahorrado', 10000),
      pct('tasa', 'Rentabilidad anual del ahorro', 8),
      months('n', 'En cuántos meses', 36),
    ],
    (v) {
      final meta = v['precio'] * v.r('inicial');
      final i = eaToPeriodic(v.r('tasa'), 12);
      final c = math.max(0.0, pmt(i, v.i('n'), -v['actual'], meta));
      return Out(
        'Ahorro mensual',
        v.m(c),
        rows: [('Meta de cuota inicial', v.m(meta))],
      );
    },
    keywords: 'entrada enganche pie cuota inicial ahorrar',
  ),
  Calc(
    'valorizacion-inmueble',
    'Valorización de un inmueble',
    'Cuánto valdrá tu propiedad en unos años',
    Cat.vivienda,
    [
      money('precio', 'Valor actual', 150000),
      pct('tasa', 'Valorización anual', 5),
      years('anios', 'Años', 10),
    ],
    (v) {
      final f = v['precio'] * pw(1 + v.r('tasa'), v['anios']);
      return Out(
        'Valor futuro',
        v.m(f),
        rows: [('Ganancia', v.m(f - v['precio']))],
      );
    },
    keywords: 'plusvalia valor futuro casa apreciacion',
  ),
  Calc(
    'hipoteca-pago-extra',
    'Hipoteca con pago extra mensual',
    'Cuántos años e intereses te ahorras pagando un poco más',
    Cat.vivienda,
    [
      money('monto', 'Saldo del crédito', 100000),
      pct('tasa', 'Tasa anual', 12),
      rateType(),
      years('anios', 'Plazo restante', 20),
      money('extra', 'Pago extra mensual', 100),
    ],
    (v) {
      final i = v.monthly('tasa'), n = (v['anios'] * 12).round();
      final c = pmt(i, n, v['monto']);
      final n2 = nper(i, c + v['extra'], v['monto']);
      return Out(
        'Intereses ahorrados',
        v.m(c * n - (c + v['extra']) * n2),
        rows: [
          ('Cuota normal', v.m(c)),
          ('Nuevo plazo', v.t(n2)),
          ('Tiempo ahorrado', v.t(n - n2)),
        ],
      );
    },
    keywords: 'prepago hipoteca pagar mas rapido',
  ),
  Calc(
    'hipoteca-quincenal',
    'Pagar la hipoteca cada quincena',
    'Ahorro de pagar media cuota cada dos semanas',
    Cat.vivienda,
    [
      money('monto', 'Saldo del crédito', 100000),
      pct('tasa', 'Tasa anual', 12),
      rateType(),
      years('anios', 'Plazo', 20),
    ],
    (v) {
      final i = v.monthly('tasa'), n = (v['anios'] * 12).round();
      final c = pmt(i, n, v['monto']);
      // 26 medias cuotas al año = 13 cuotas: equivale a 1/12 de cuota extra al mes.
      final n2 = nper(i, c * 13 / 12, v['monto']);
      return Out(
        'Intereses ahorrados',
        v.m(c * n - c * 13 / 12 * n2),
        rows: [('Pago quincenal', v.m(c / 2)), ('Nuevo plazo', v.t(n2))],
      );
    },
    keywords: 'biweekly quincenal dos semanas',
  ),
  Calc(
    'euribor-hipoteca',
    'Hipoteca variable (Euríbor + diferencial)',
    'Cuota de una hipoteca a tipo variable y cuánto cambia si sube el Euríbor',
    Cat.vivienda,
    [
      money('monto', 'Capital pendiente', 150000),
      pct('euribor', 'Euríbor 12 meses', 2.2),
      pct('dif', 'Diferencial', 0.9),
      years('anios', 'Plazo', 25),
      pct('sube', 'Subida del Euríbor a simular', 1),
    ],
    (v) {
      final n = (v['anios'] * 12).round();
      final tin = v.r('euribor') + v.r('dif');
      final c = pmt(tin / 12, n, v['monto']);
      final c2 = pmt((tin + v.r('sube')) / 12, n, v['monto']);
      return Out(
        'Cuota mensual',
        v.m(c),
        rows: [
          ('Tipo aplicado (TIN)', v.p(tin)),
          ('Cuota si sube el Euríbor', v.m(c2)),
          ('Diferencia mensual', v.m(c2 - c)),
        ],
      );
    },
    countries: {'XM'},
    keywords: 'euribor hipoteca variable diferencial tin españa',
  ),
  Calc(
    'credito-uvr',
    'Crédito de vivienda en UVR',
    'Cuota inicial en pesos y cómo crece con la inflación',
    Cat.vivienda,
    [
      money('monto', 'Monto del préstamo', 200000000),
      pct('tasa', 'Tasa sobre UVR (E.A.)', 7.5),
      pct('inflacion', 'Inflación esperada anual', 5),
      years('anios', 'Plazo', 15),
    ],
    (v) {
      final n = (v['anios'] * 12).round();
      final c = pmt(eaToPeriodic(v.r('tasa'), 12), n, v['monto']);
      final f = 1 + v.r('inflacion');
      return Out(
        'Primera cuota',
        v.m(c),
        rows: [
          ('Cuota en 5 años', v.m(c * pw(f, 5))),
          ('Última cuota', v.m(c * pw(f, v['anios']))),
          ('Tasa total equivalente en pesos', v.p((1 + v.r('tasa')) * f - 1)),
        ],
        note: 'La cuota en UVR es fija; en pesos sube con la inflación (la UVR la publica el Banco de la República).',
      );
    },
    countries: {'CO'},
    keywords: 'uvr vivienda pesos inflacion colombia hipoteca',
  ),
  Calc(
    'precio-por-metro',
    'Precio por metro cuadrado',
    'Compara inmuebles por su precio por m²',
    Cat.vivienda,
    [
      money('precioA', 'Precio inmueble A', 120000),
      number('areaA', 'Área A', 70, suffix: 'm²'),
      money('precioB', 'Precio inmueble B', 150000),
      number('areaB', 'Área B', 95, suffix: 'm²'),
    ],
    (v) {
      final a = v['precioA'] / v['areaA'], b = v['precioB'] / v['areaB'];
      return Out(
        a <= b ? 'A es más barato por m²' : 'B es más barato por m²',
        v.m((a - b).abs()),
        rows: [('Precio por m² A', v.m(a)), ('Precio por m² B', v.m(b))],
      );
    },
    keywords: 'metro cuadrado m2 comparar inmuebles',
  ),
  Calc(
    'remodelacion-retorno',
    'Retorno de una remodelación',
    'Si la mejora sube el valor o el arriendo lo suficiente',
    Cat.vivienda,
    [
      money('costo', 'Costo de la remodelación', 10000),
      money('valor', 'Aumento del valor del inmueble', 12000),
      money('arriendo', 'Aumento del arriendo mensual', 80),
    ],
    (v) => Out(
      'Retorno sobre el valor',
      v.p((v['valor'] - v['costo']) / v['costo']),
      rows: [
        ('Ganancia en valor', v.m(v['valor'] - v['costo'])),
        (
          'Rentabilidad anual por arriendo',
          v.p(v['arriendo'] * 12 / v['costo']),
        ),
        (
          'Meses para recuperar con el arriendo',
          v.n(v['costo'] / v['arriendo'], dec: 0),
        ),
      ],
    ),
    keywords: 'remodelar reforma mejoras roi',
  ),

  // ───────────── Vehículo ─────────────
  Calc(
    'credito-vehiculo',
    'Crédito de vehículo',
    'Cuota de carro o moto según cuota inicial y plazo',
    Cat.auto,
    [
      money('precio', 'Precio del vehículo', 25000),
      money('inicial', 'Cuota inicial', 5000),
      pct('tasa', 'Tasa anual', 15),
      rateType(),
      months('n', 'Plazo', 60),
    ],
    (v) {
      final p = math.max(0.0, v['precio'] - v['inicial']);
      final c = pmt(v.monthly('tasa'), v.i('n'), p);
      return Out(
        'Cuota mensual',
        v.m(c),
        rows: [
          ('Monto financiado', v.m(p)),
          ('Total de intereses', v.m(c * v.i('n') - p)),
          ('Costo total del vehículo', v.m(c * v.i('n') + v['inicial'])),
        ],
      );
    },
    keywords: 'carro auto moto vehiculo credito auto loan',
  ),
  Calc(
    'renting-vehiculo',
    'Renting o arrendamiento de vehículo',
    'Cuota mensual cuando devuelves el carro al final',
    Cat.auto,
    [
      money('precio', 'Precio del vehículo', 25000),
      pct('residual', 'Valor residual al final', 45),
      pct('tasa', 'Tasa anual', 12),
      months('n', 'Plazo', 36),
    ],
    (v) {
      final i = v.r('tasa') / 12, res = v['precio'] * v.r('residual');
      final c = pmt(i, v.i('n'), v['precio'], -res);
      return Out(
        'Cuota mensual',
        v.m(c),
        rows: [
          ('Valor residual', v.m(res)),
          ('Total pagado', v.m(c * v.i('n'))),
        ],
      );
    },
    keywords: 'lease leasing renting arrendamiento carro',
  ),
  Calc(
    'costo-carro-mensual',
    'Costo mensual de tener carro',
    'Combustible, seguro, mantenimiento y parqueadero',
    Cat.auto,
    [
      number('km', 'Kilómetros al mes', 1000, suffix: 'km'),
      number('rendimiento', 'Rendimiento', 12, suffix: 'km/L'),
      money('combustible', 'Precio del litro', 1.2),
      money('seguro', 'Seguro anual', 900),
      money('mant', 'Mantenimiento anual', 600),
      money('parqueo', 'Parqueadero y peajes al mes', 80),
      money('impuesto', 'Impuesto anual', 300),
    ],
    (v) {
      final gas = v['km'] / v['rendimiento'] * v['combustible'];
      final total =
          gas + (v['seguro'] + v['mant'] + v['impuesto']) / 12 + v['parqueo'];
      return Out(
        'Costo mensual',
        v.m(total),
        rows: [
          ('Combustible', v.m(gas)),
          ('Costo por kilómetro', v.m(total / v['km'])),
          ('Costo anual', v.m(total * 12)),
        ],
      );
    },
    keywords: 'gasolina combustible seguro mantenimiento carro costo',
  ),
  Calc(
    'depreciacion-vehiculo',
    'Depreciación de un vehículo',
    'Cuánto vale tu carro con el tiempo',
    Cat.auto,
    [
      money('precio', 'Precio de compra', 25000),
      pct('tasa', 'Depreciación anual', 15),
      years('anios', 'Años', 5),
    ],
    (v) {
      final f = v['precio'] * pw(1 - v.r('tasa'), v['anios']);
      return Out(
        'Valor estimado',
        v.m(f),
        rows: [('Pérdida de valor', v.m(v['precio'] - f))],
      );
    },
    keywords: 'depreciacion carro valor reventa',
  ),
  Calc(
    'carro-asequible',
    '¿Qué carro puedo comprar?',
    'Precio máximo según tu ingreso',
    Cat.auto,
    [
      money('ingreso', 'Ingreso mensual', 3000),
      pct('limite', 'Parte del ingreso para la cuota', 12),
      money('inicial', 'Cuota inicial', 4000),
      pct('tasa', 'Tasa anual', 15),
      rateType(),
      months('n', 'Plazo', 60),
    ],
    (v) {
      final p = pvAnnuity(
        v.monthly('tasa'),
        v.i('n'),
        v['ingreso'] * v.r('limite'),
      );
      return Out(
        'Precio máximo',
        v.m(p + v['inicial']),
        rows: [
          ('Cuota', v.m(v['ingreso'] * v.r('limite'))),
          ('Monto financiado', v.m(p)),
        ],
      );
    },
    keywords: 'cuanto carro puedo comprar regla 20 4 10',
  ),
  Calc(
    'costo-viaje',
    'Costo de combustible de un viaje',
    'Según distancia y consumo',
    Cat.auto,
    [
      number('km', 'Distancia', 300, suffix: 'km'),
      number('consumo', 'Consumo', 8, suffix: 'L/100 km'),
      money('precio', 'Precio del litro', 1.2),
      int_('personas', 'Personas que comparten', 1),
    ],
    (v) {
      final c = v['km'] * v['consumo'] / 100 * v['precio'];
      return Out(
        'Costo del combustible',
        v.m(c),
        rows: [
          ('Litros', v.n(v['km'] * v['consumo'] / 100, dec: 1)),
          ('Por persona', v.m(c / math.max(1, v.i('personas')))),
        ],
      );
    },
    keywords: 'gasolina viaje ruta consumo',
  ),
  Calc(
    'electrico-vs-gasolina',
    'Carro eléctrico vs. gasolina',
    'Ahorro anual y en cuánto recuperas la diferencia de precio',
    Cat.auto,
    [
      number('km', 'Kilómetros al año', 12000, suffix: 'km'),
      number('consumoG', 'Consumo gasolina', 8, suffix: 'L/100 km'),
      money('precioG', 'Precio del litro', 1.2),
      number('consumoE', 'Consumo eléctrico', 16, suffix: 'kWh/100 km'),
      money('precioE', 'Precio del kWh', 0.2),
      money('dif', 'Diferencia de precio del carro', 8000),
    ],
    (v) {
      final g = v['km'] * v['consumoG'] / 100 * v['precioG'];
      final e = v['km'] * v['consumoE'] / 100 * v['precioE'];
      return Out(
        'Ahorro anual',
        v.m(g - e),
        rows: [
          ('Gasto gasolina', v.m(g)),
          ('Gasto electricidad', v.m(e)),
          (
            'Años para recuperar',
            g > e ? v.n(v['dif'] / (g - e), dec: 1) : 'No se recupera',
          ),
        ],
      );
    },
    keywords: 'electrico ev hibrido ahorro gasolina',
  ),
];
