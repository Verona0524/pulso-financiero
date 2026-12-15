import 'dart:math' as math;

import 'engine.dart';

/// Simula el pago de varias deudas; devuelve (meses, intereses).
(int, double) _payoff(
  List<(double, double, double)> debts,
  double extra, {
  required bool avalanche,
}) {
  final bal = [for (final d in debts) d.$1];
  final rate = [for (final d in debts) eaToPeriodic(d.$2, 12)];
  final min = [for (final d in debts) d.$3];
  final order = List.generate(debts.length, (k) => k)
    ..sort(
      (a, b) =>
          avalanche ? rate[b].compareTo(rate[a]) : bal[a].compareTo(bal[b]),
    );
  var months = 0;
  var interest = 0.0;
  while (bal.any((b) => b > 0.005) && months < 1200) {
    months++;
    var pool = extra;
    for (var k = 0; k < bal.length; k++) {
      if (bal[k] <= 0) {
        pool += min[k];
        continue;
      }
      final it = bal[k] * rate[k];
      interest += it;
      bal[k] += it;
      final pay = math.min(bal[k], min[k]);
      bal[k] -= pay;
      pool += min[k] - pay;
    }
    for (final k in order) {
      if (pool <= 0) break;
      if (bal[k] > 0) {
        final pay = math.min(bal[k], pool);
        bal[k] -= pay;
        pool -= pay;
      }
    }
  }
  return (months, interest);
}

/// Finanzas personales, deudas, negocio, empresa, conversiones, economía y cripto.
final personalCalcs = <Calc>[
  // ───────────── Finanzas personales ─────────────
  Calc(
    'presupuesto-50-30-20',
    'Presupuesto 50/30/20',
    'Reparte tu ingreso entre necesidades, gustos y ahorro',
    Cat.personal,
    [
      money('ingreso', 'Ingreso neto mensual', 3000),
      pct('nec', 'Necesidades', 50),
      pct('gus', 'Gustos', 30),
    ],
    (v) {
      final ah = 1 - v.r('nec') - v.r('gus');
      return Out(
        'Ahorro e inversión',
        v.m(v['ingreso'] * ah),
        rows: [
          ('Necesidades', v.m(v['ingreso'] * v.r('nec'))),
          ('Gustos', v.m(v['ingreso'] * v.r('gus'))),
          ('Porcentaje de ahorro', v.p(ah, dec: 0)),
        ],
      );
    },
    keywords: 'presupuesto 50 30 20 budget gastos',
  ),
  Calc(
    'patrimonio-neto',
    'Patrimonio neto',
    'Lo que tienes menos lo que debes',
    Cat.personal,
    [
      money('efectivo', 'Efectivo y ahorros', 5000),
      money('inversiones', 'Inversiones', 10000),
      money('bienes', 'Vivienda, vehículos y otros', 80000),
      money('hipoteca', 'Hipoteca', 50000),
      money('otras', 'Otras deudas', 4000),
    ],
    (v) {
      final a = v['efectivo'] + v['inversiones'] + v['bienes'];
      final p = v['hipoteca'] + v['otras'];
      return Out(
        'Patrimonio neto',
        v.m(a - p),
        rows: [
          ('Activos', v.m(a)),
          ('Pasivos', v.m(p)),
          ('Endeudamiento', v.p(p / a)),
        ],
      );
    },
    keywords: 'net worth patrimonio activos pasivos',
  ),
  Calc(
    'horas-de-trabajo',
    'Precio en horas de trabajo',
    'Cuántas horas tienes que trabajar para pagar algo',
    Cat.personal,
    [
      money('precio', 'Precio', 800),
      money('ingreso', 'Ingreso neto mensual', 2500),
      number('horas', 'Horas trabajadas al mes', 176, suffix: 'h'),
    ],
    (v) {
      final h = v['precio'] / (v['ingreso'] / v['horas']);
      return Out(
        'Horas de trabajo',
        v.n(h, dec: 1),
        rows: [
          ('Días de 8 horas', v.n(h / 8, dec: 1)),
          ('Tu ingreso por hora', v.m(v['ingreso'] / v['horas'])),
        ],
      );
    },
    keywords: 'horas trabajo precio real compra',
  ),
  Calc(
    'gastos-hormiga',
    'Gastos hormiga',
    'Lo que cuesta un gasto pequeño de todos los días',
    Cat.personal,
    [
      money('gasto', 'Gasto', 4),
      number('veces', 'Veces por semana', 5),
      pct('tasa', 'Rentabilidad si lo inviertes', 8),
      years('anios', 'Años', 10),
    ],
    (v) {
      final mes = v['gasto'] * v['veces'] * 52 / 12;
      final n = (v['anios'] * 12).round();
      return Out(
        'Al año',
        v.m(mes * 12),
        rows: [
          ('Al mes', v.m(mes)),
          (
            'Si lo inviertes por ${v.n(v['anios'], dec: 0)} años',
            v.m(fv(eaToPeriodic(v.r('tasa'), 12), n, mes)),
          ),
        ],
      );
    },
    keywords: 'gasto hormiga cafe latte factor',
  ),
  Calc(
    'suscripciones',
    'Costo de tus suscripciones',
    'Suma lo que pagas cada mes en servicios',
    Cat.personal,
    [
      money('s1', 'Streaming de video', 15),
      money('s2', 'Música', 10),
      money('s3', 'Nube y apps', 5),
      money('s4', 'Gimnasio', 30),
      money('s5', 'Otras', 10),
    ],
    (v) {
      final t = v['s1'] + v['s2'] + v['s3'] + v['s4'] + v['s5'];
      return Out(
        'Al año',
        v.m(t * 12),
        rows: [('Al mes', v.m(t)), ('En 5 años', v.m(t * 60))],
      );
    },
    keywords: 'suscripciones netflix spotify servicios',
  ),
  Calc(
    'dividir-cuenta',
    'Dividir la cuenta y propina',
    'Cuánto paga cada persona',
    Cat.personal,
    [
      money('total', 'Total de la cuenta', 120),
      pct('propina', 'Propina', 10),
      int_('personas', 'Personas', 4),
    ],
    (v) {
      final t = v['total'] * (1 + v.r('propina'));
      return Out(
        'Cada persona',
        v.m(t / math.max(1, v.i('personas'))),
        rows: [
          ('Propina', v.m(v['total'] * v.r('propina'))),
          ('Total con propina', v.m(t)),
        ],
      );
    },
    keywords: 'propina dividir cuenta restaurante tip',
  ),
  Calc(
    'descuento',
    'Precio con descuento',
    'Precio final y cuánto ahorras',
    Cat.personal,
    [
      money('precio', 'Precio', 100),
      pct('d1', 'Descuento', 20),
      pct('d2', 'Descuento adicional', 0),
    ],
    (v) {
      final f = v['precio'] * (1 - v.r('d1')) * (1 - v.r('d2'));
      return Out(
        'Precio final',
        v.m(f),
        rows: [
          ('Ahorro', v.m(v['precio'] - f)),
          ('Descuento total equivalente', v.p(1 - f / v['precio'])),
        ],
      );
    },
    keywords: 'descuento rebaja oferta black friday',
  ),
  Calc(
    'precio-unitario',
    'Comparar precio por unidad',
    'Qué presentación sale más barata',
    Cat.personal,
    [
      money('pa', 'Precio A', 5),
      number('qa', 'Cantidad A', 500, suffix: 'g/ml/u'),
      money('pb', 'Precio B', 8.5),
      number('qb', 'Cantidad B', 1000, suffix: 'g/ml/u'),
    ],
    (v) {
      final a = v['pa'] / v['qa'], b = v['pb'] / v['qb'];
      return Out(
        a <= b ? 'Más barata: A' : 'Más barata: B',
        v.p((a - b).abs() / math.max(a, b)),
        rows: [
          ('A por unidad', v.n(a, dec: 4)),
          ('B por unidad', v.n(b, dec: 4)),
        ],
        note: 'La cifra grande es cuánto más barata es por unidad.',
      );
    },
    keywords: 'precio unitario supermercado comparar',
  ),
  Calc(
    'aumento-salarial',
    'Aumento de sueldo',
    'Porcentaje de aumento y si le gana a la inflación',
    Cat.personal,
    [
      money('antes', 'Sueldo anterior', 2000),
      money('ahora', 'Sueldo nuevo', 2150),
      pct('inf', 'Inflación del año', 5),
    ],
    (v) {
      final a = v['ahora'] / v['antes'] - 1;
      return Out(
        'Aumento',
        v.p(a),
        rows: [
          ('Aumento real', v.p((1 + a) / (1 + v.r('inf')) - 1)),
          ('Diferencia mensual', v.m(v['ahora'] - v['antes'])),
        ],
      );
    },
    keywords: 'aumento salario porcentaje raise',
  ),
  Calc(
    'contado-o-cuotas',
    '¿Contado con descuento o a cuotas?',
    'Si te conviene pagar de una vez o diferir',
    Cat.personal,
    [
      money('precio', 'Precio', 1000),
      pct('desc', 'Descuento por pagar de contado', 5),
      int_('cuotas', 'Número de cuotas sin interés', 6),
      pct('tasa', 'Rentabilidad de tu dinero (E.A.)', 9),
    ],
    (v) {
      final i = eaToPeriodic(v.r('tasa'), 12);
      final cuotasVp = pvAnnuity(i, v.i('cuotas'), v['precio'] / v.i('cuotas'));
      final contado = v['precio'] * (1 - v.r('desc'));
      return Out(
        contado <= cuotasVp ? 'Conviene: contado' : 'Conviene: cuotas',
        v.m((contado - cuotasVp).abs()),
        rows: [
          ('Contado', v.m(contado)),
          ('Cuotas en valor de hoy', v.m(cuotasVp)),
        ],
      );
    },
    keywords: 'contado cuotas sin interes msi diferir',
  ),
  Calc(
    'salario-por-hora',
    'De salario a pago por hora',
    'Convierte un sueldo mensual o anual en tarifa por hora',
    Cat.personal,
    [
      money('salario', 'Salario', 3000),
      choice('per', 'Periodo', const ['Mensual', 'Anual']),
      number('horas', 'Horas por semana', 42, suffix: 'h'),
    ],
    (v) {
      final anual = v.i('per') == 0 ? v['salario'] * 12 : v['salario'];
      final h = anual / (v['horas'] * 52);
      return Out(
        'Por hora',
        v.m(h),
        rows: [
          ('Por día (8 h)', v.m(h * 8)),
          ('Por semana', v.m(anual / 52)),
          ('Mensual', v.m(anual / 12)),
          ('Anual', v.m(anual)),
        ],
      );
    },
    keywords: 'salario hora tarifa hourly wage',
  ),
  Calc(
    'hora-a-salario',
    'De pago por hora a salario',
    'Cuánto suma tu tarifa por hora al mes y al año',
    Cat.personal,
    [
      money('tarifa', 'Pago por hora', 15),
      number('horas', 'Horas por semana', 40, suffix: 'h'),
      number('semanas', 'Semanas trabajadas al año', 50),
    ],
    (v) {
      final a = v['tarifa'] * v['horas'] * v['semanas'];
      return Out(
        'Al año',
        v.m(a),
        rows: [
          ('Al mes', v.m(a / 12)),
          ('A la semana', v.m(v['tarifa'] * v['horas'])),
        ],
      );
    },
    keywords: 'hourly to salary sueldo anual',
  ),
  Calc(
    'endeudamiento-personal',
    'Nivel de endeudamiento',
    'Qué parte de tu ingreso se va en deudas',
    Cat.personal,
    [
      money('deudas', 'Cuotas de deudas al mes', 900),
      money('ingreso', 'Ingreso bruto mensual', 3000),
    ],
    (v) {
      final r = v['deudas'] / v['ingreso'];
      final s = r <= 0.3
          ? 'Saludable'
          : r <= 0.4
          ? 'Al límite'
          : 'Alto';
      return Out('Endeudamiento', v.p(r), rows: [('Diagnóstico', s)]);
    },
    keywords: 'dti debt to income endeudamiento',
  ),
  Calc(
    'tasa-de-ahorro',
    'Tasa de ahorro',
    'Qué porcentaje de tu ingreso ahorras',
    Cat.personal,
    [
      money('ingreso', 'Ingreso neto mensual', 3000),
      money('gastos', 'Gastos mensuales', 2400),
    ],
    (v) {
      final s = (v['ingreso'] - v['gastos']) / v['ingreso'];
      return Out(
        'Tasa de ahorro',
        v.p(s),
        rows: [
          ('Ahorro al mes', v.m(v['ingreso'] - v['gastos'])),
          ('Meses de vida que ahorras por año', v.n(12 * s / (1 - s), dec: 1)),
        ],
      );
    },
    keywords: 'savings rate ahorro porcentaje',
  ),
  Calc(
    'patrimonio-esperado',
    'Patrimonio esperado para tu edad',
    'Regla de "El millonario de al lado"',
    Cat.personal,
    [
      int_('edad', 'Edad', 35, suffix: 'años'),
      money('ingreso', 'Ingreso anual', 40000),
      money('patrimonio', 'Patrimonio actual', 60000),
    ],
    (v) {
      final e = v.i('edad') * v['ingreso'] / 10;
      return Out(
        'Patrimonio esperado',
        v.m(e),
        rows: [
          ('Tu patrimonio vs. esperado', v.p(v['patrimonio'] / e)),
          (
            'Nivel',
            v['patrimonio'] >= 2 * e
                ? 'Acumulador prodigioso'
                : v['patrimonio'] >= e
                ? 'Por encima'
                : v['patrimonio'] >= e / 2
                ? 'Promedio'
                : 'Por debajo',
          ),
        ],
      );
    },
    keywords: 'millonario de al lado patrimonio edad',
  ),
  Calc(
    'costo-oportunidad',
    'Costo de oportunidad',
    'Lo que dejarías de ganar si gastas hoy en vez de invertir',
    Cat.personal,
    [
      money('monto', 'Monto', 2000),
      pct('tasa', 'Rentabilidad anual', 8),
      years('anios', 'Años', 15),
    ],
    (v) {
      final f = v['monto'] * pw(1 + v.r('tasa'), v['anios']);
      return Out(
        'Valdría',
        v.m(f),
        rows: [('Dejas de ganar', v.m(f - v['monto']))],
      );
    },
    keywords: 'costo de oportunidad gastar invertir',
  ),
  Calc(
    'gastos-pareja',
    'Dividir gastos en pareja',
    'Proporcional a lo que gana cada uno',
    Cat.personal,
    [
      money('a', 'Ingreso persona 1', 3000),
      money('b', 'Ingreso persona 2', 2000),
      money('gastos', 'Gastos compartidos', 2000),
    ],
    (v) {
      final t = v['a'] + v['b'];
      return Out(
        'Persona 1 aporta',
        v.m(v['gastos'] * v['a'] / t),
        rows: [
          ('Persona 2 aporta', v.m(v['gastos'] * v['b'] / t)),
          (
            'Proporción',
            '${v.p(v['a'] / t, dec: 0)} / ${v.p(v['b'] / t, dec: 0)}',
          ),
        ],
      );
    },
    keywords: 'pareja dividir gastos proporcional',
  ),
  Calc(
    'seguro-vida',
    'Seguro de vida necesario',
    'Método DIME: deudas, ingreso, hipoteca y educación',
    Cat.personal,
    [
      money('deudas', 'Deudas (sin hipoteca)', 10000),
      money('ingreso', 'Ingreso anual', 30000),
      years('anios', 'Años a cubrir', 10),
      money('hipoteca', 'Saldo de hipoteca', 80000),
      money('educacion', 'Educación de los hijos', 40000),
      money('ahorros', 'Ahorros y seguros actuales', 20000),
    ],
    (v) {
      final t =
          v['deudas'] +
          v['ingreso'] * v['anios'] +
          v['hipoteca'] +
          v['educacion'] -
          v['ahorros'];
      return Out('Cobertura sugerida', v.m(math.max(0, t)));
    },
    keywords: 'seguro de vida dime cobertura',
  ),
  Calc(
    'costo-mascota',
    'Costo de una mascota',
    'Gasto mensual y a lo largo de su vida',
    Cat.personal,
    [
      money('comida', 'Comida al mes', 40),
      money('vet', 'Veterinario al año', 200),
      money('otros', 'Otros al mes (aseo, juguetes)', 20),
      years('vida', 'Años de vida esperados', 13),
    ],
    (v) {
      final mes = v['comida'] + v['otros'] + v['vet'] / 12;
      return Out(
        'Al mes',
        v.m(mes),
        rows: [
          ('Al año', v.m(mes * 12)),
          ('En toda su vida', v.m(mes * 12 * v['vida'])),
        ],
      );
    },
    keywords: 'mascota perro gato',
  ),
  Calc(
    'ahorro-vacaciones',
    'Ahorro para un viaje',
    'Cuánto apartar cada mes para tus vacaciones',
    Cat.personal,
    [
      money('tiquetes', 'Tiquetes', 600),
      money('hotel', 'Alojamiento por noche', 80),
      int_('noches', 'Noches', 7),
      money('diario', 'Gasto diario', 60),
      int_('meses', 'Meses para el viaje', 8),
    ],
    (v) {
      final t =
          v['tiquetes'] +
          v['hotel'] * v.i('noches') +
          v['diario'] * (v.i('noches') + 1);
      return Out(
        'Ahorro mensual',
        v.m(t / math.max(1, v.i('meses'))),
        rows: [('Costo del viaje', v.m(t))],
      );
    },
    keywords: 'viaje vacaciones ahorrar',
  ),

  // ───────────── Tarjetas y deudas ─────────────
  Calc(
    'pagar-tarjeta',
    'Pagar la tarjeta de crédito',
    'Cuánto tardas y cuánto pagas de intereses',
    Cat.deudas,
    [
      money('saldo', 'Saldo', 3000),
      pct('tasa', 'Tasa efectiva anual', 28),
      money('pago', 'Pago mensual', 200),
    ],
    (v) {
      final i = eaToPeriodic(v.r('tasa'), 12);
      final n = nper(i, v['pago'], v['saldo']);
      if (!n.isFinite) {
        return Out(
          'Tiempo',
          'Nunca',
          note:
              'El pago no cubre los intereses (${v.m(v['saldo'] * i)} al mes).',
        );
      }
      return Out(
        'Tiempo',
        v.t(n),
        rows: [
          ('Intereses totales', v.m(v['pago'] * n - v['saldo'])),
          ('Total pagado', v.m(v['pago'] * n)),
        ],
      );
    },
    keywords: 'tarjeta de credito pagar deuda credit card payoff',
  ),
  Calc(
    'pago-minimo',
    'Pagar solo el mínimo',
    'Lo que cuesta pagar solo el mínimo de la tarjeta',
    Cat.deudas,
    [
      money('saldo', 'Saldo', 3000),
      pct('tasa', 'Tasa efectiva anual', 28),
      pct('minimo', 'Pago mínimo (% del saldo)', 4),
      money('piso', 'Pago mínimo fijo', 20),
    ],
    (v) {
      final i = eaToPeriodic(v.r('tasa'), 12);
      var s = v['saldo'], m = 0, intTot = 0.0;
      while (s > 0.01 && m < 1200) {
        final it = s * i;
        intTot += it;
        s += it;
        s -= math.min(s, math.max(v['piso'], s * v.r('minimo')));
        m++;
      }
      return Out(
        'Tiempo',
        m >= 1200 ? 'Más de 100 años' : v.t(m.toDouble()),
        rows: [
          ('Intereses totales', v.m(intTot)),
          (
            'Primer pago mínimo',
            v.m(math.max(v['piso'], v['saldo'] * (1 + i) * v.r('minimo'))),
          ),
        ],
      );
    },
    keywords: 'pago minimo tarjeta trampa',
  ),
  Calc(
    'compra-a-cuotas',
    'Compra con tarjeta a cuotas',
    'Cuota e intereses de diferir una compra',
    Cat.deudas,
    [
      money('compra', 'Valor de la compra', 500),
      int_('cuotas', 'Cuotas', 12),
      pct('tasa', 'Tasa efectiva anual', 28),
    ],
    (v) {
      final c = pmt(eaToPeriodic(v.r('tasa'), 12), v.i('cuotas'), v['compra']);
      return Out(
        'Cuota mensual',
        v.m(c),
        rows: [
          ('Intereses', v.m(c * v.i('cuotas') - v['compra'])),
          ('Sobrecosto', v.p(c * v.i('cuotas') / v['compra'] - 1)),
        ],
      );
    },
    keywords: 'diferir cuotas tarjeta compra',
  ),
  Calc(
    'avalancha-bola-nieve',
    'Avalancha vs. bola de nieve',
    'Qué método de pago de deudas te sale mejor',
    Cat.deudas,
    [
      money('s1', 'Deuda 1: saldo', 2000),
      pct('t1', 'Deuda 1: tasa E.A.', 30),
      money('m1', 'Deuda 1: pago mínimo', 80),
      money('s2', 'Deuda 2: saldo', 6000),
      pct('t2', 'Deuda 2: tasa E.A.', 18),
      money('m2', 'Deuda 2: pago mínimo', 150),
      money('s3', 'Deuda 3: saldo', 1000),
      pct('t3', 'Deuda 3: tasa E.A.', 24),
      money('m3', 'Deuda 3: pago mínimo', 50),
      money('extra', 'Pago extra al mes', 200),
    ],
    (v) {
      final d = [
        for (final k in [1, 2, 3]) (v['s$k'], v.r('t$k'), v['m$k']),
      ];
      final av = _payoff(d, v['extra'], avalanche: true);
      final bn = _payoff(d, v['extra'], avalanche: false);
      return Out(
        'Ahorro con avalancha',
        v.m(bn.$2 - av.$2),
        rows: [
          ('Avalancha: tiempo', v.t(av.$1.toDouble())),
          ('Avalancha: intereses', v.m(av.$2)),
          ('Bola de nieve: tiempo', v.t(bn.$1.toDouble())),
          ('Bola de nieve: intereses', v.m(bn.$2)),
        ],
        note: 'Avalancha paga primero la tasa más alta; bola de nieve, el saldo más pequeño.',
      );
    },
    keywords: 'avalanche snowball bola de nieve salir de deudas',
  ),
  Calc(
    'consolidar-deudas',
    'Unificar deudas',
    'Si te conviene juntar tus deudas en un solo crédito',
    Cat.deudas,
    [
      money('s1', 'Deuda 1: saldo', 3000),
      money('c1', 'Deuda 1: cuota', 150),
      money('s2', 'Deuda 2: saldo', 5000),
      money('c2', 'Deuda 2: cuota', 220),
      pct('tasa', 'Tasa del nuevo crédito (E.A.)', 16),
      months('n', 'Plazo nuevo', 36),
    ],
    (v) {
      final total = v['s1'] + v['s2'];
      final c = pmt(eaToPeriodic(v.r('tasa'), 12), v.i('n'), total);
      return Out(
        'Nueva cuota única',
        v.m(c),
        rows: [
          ('Cuotas actuales', v.m(v['c1'] + v['c2'])),
          ('Diferencia mensual', v.m(v['c1'] + v['c2'] - c)),
          ('Total a pagar nuevo crédito', v.m(c * v.i('n'))),
        ],
      );
    },
    keywords: 'consolidar unificar deudas',
  ),
  Calc(
    'avance-efectivo',
    'Avance en efectivo',
    'Costo real de sacar plata de la tarjeta',
    Cat.deudas,
    [
      money('monto', 'Monto', 300),
      money('comision', 'Comisión por avance', 5),
      pct('tasa', 'Tasa efectiva anual', 30),
      int_('cuotas', 'Cuotas', 6),
    ],
    (v) {
      final c = pmt(eaToPeriodic(v.r('tasa'), 12), v.i('cuotas'), v['monto']);
      final real = rate(v.i('cuotas'), c, v['monto'] - v['comision']);
      return Out(
        'Costo efectivo anual',
        v.p(periodicToEa(real, 12)),
        rows: [
          ('Cuota', v.m(c)),
          ('Costo total', v.m(c * v.i('cuotas') - v['monto'] + v['comision'])),
        ],
      );
    },
    keywords: 'avance efectivo cash advance tarjeta',
  ),
  Calc(
    'transferencia-saldo',
    'Traslado de saldo con tasa promocional',
    'Si te conviene pasar tu deuda a otra tarjeta',
    Cat.deudas,
    [
      money('saldo', 'Saldo', 4000),
      pct('actual', 'Tasa actual (E.A.)', 28),
      pct('promo', 'Tasa promocional (E.A.)', 0),
      months('meses', 'Meses de promoción', 12),
      pct('comision', 'Comisión del traslado', 3),
      money('pago', 'Pago mensual', 300),
    ],
    (v) {
      double cost(double ea, double fee, int promo, double after) {
        var s = v['saldo'] * (1 + fee), it = 0.0;
        for (var k = 0; k < 600 && s > 0.01; k++) {
          final i = eaToPeriodic(k < promo ? ea : after, 12);
          it += s * i;
          s = s * (1 + i) - math.min(s * (1 + i), v['pago']);
        }
        return it + v['saldo'] * fee;
      }

      final a = cost(v.r('actual'), 0, 0, v.r('actual'));
      final b = cost(
        v.r('promo'),
        v.r('comision'),
        v.i('meses'),
        v.r('actual'),
      );
      return Out(
        b < a ? 'Ahorras' : 'No conviene',
        v.m((a - b).abs()),
        rows: [('Costo sin trasladar', v.m(a)), ('Costo trasladando', v.m(b))],
      );
    },
    keywords: 'balance transfer traslado saldo promocional',
  ),
  Calc(
    'fecha-libre-deudas',
    'Fecha en que quedas libre de deudas',
    'Cuándo terminas de pagar al ritmo actual',
    Cat.deudas,
    [
      money('saldo', 'Deuda total', 8000),
      pct('tasa', 'Tasa promedio (E.A.)', 22),
      money('pago', 'Pago mensual total', 400),
    ],
    (v) {
      final n = nper(eaToPeriodic(v.r('tasa'), 12), v['pago'], v['saldo']);
      if (!n.isFinite) {
        return const Out(
          'Libre de deudas',
          'Nunca',
          note: 'El pago no alcanza a cubrir los intereses.',
        );
      }
      final d = DateTime.now();
      final f = DateTime(d.year, d.month + n.ceil());
      const mes = [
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
      return Out(
        'Libre de deudas en',
        '${mes[f.month - 1]} ${f.year}',
        rows: [
          ('Tiempo', v.t(n)),
          ('Intereses', v.m(v['pago'] * n - v['saldo'])),
        ],
      );
    },
    keywords: 'libre de deudas debt free fecha',
  ),

  // ───────────── Negocio ─────────────
  Calc(
    'margen-ganancia',
    'Margen de ganancia',
    'Margen y markup a partir del costo y el precio',
    Cat.negocio,
    [money('costo', 'Costo', 60), money('precio', 'Precio de venta', 100)],
    (v) => Out(
      'Margen',
      v.p((v['precio'] - v['costo']) / v['precio']),
      rows: [
        ('Markup', v.p((v['precio'] - v['costo']) / v['costo'])),
        ('Ganancia por unidad', v.m(v['precio'] - v['costo'])),
      ],
    ),
    keywords: 'margen markup ganancia utilidad',
  ),
  Calc(
    'precio-por-margen',
    'Precio para un margen deseado',
    'A cuánto vender para ganar un % sobre el precio',
    Cat.negocio,
    [money('costo', 'Costo', 60), pct('margen', 'Margen deseado', 40)],
    (v) {
      final p = v['costo'] / (1 - v.r('margen'));
      return Out(
        'Precio de venta',
        v.m(p),
        rows: [
          ('Ganancia', v.m(p - v['costo'])),
          ('Markup equivalente', v.p(p / v['costo'] - 1)),
        ],
      );
    },
    keywords: 'fijar precio margen pricing',
  ),
  Calc(
    'precio-por-markup',
    'Precio con markup',
    'Precio sumando un % sobre el costo',
    Cat.negocio,
    [money('costo', 'Costo', 60), pct('markup', 'Markup', 50)],
    (v) {
      final p = v['costo'] * (1 + v.r('markup'));
      return Out(
        'Precio de venta',
        v.m(p),
        rows: [('Margen equivalente', v.p(1 - v['costo'] / p))],
      );
    },
    keywords: 'markup recargo precio',
  ),
  Calc(
    'punto-equilibrio',
    'Punto de equilibrio',
    'Cuántas unidades vender para no perder',
    Cat.negocio,
    [
      money('fijos', 'Costos fijos al mes', 5000),
      money('precio', 'Precio por unidad', 25),
      money('variable', 'Costo variable por unidad', 10),
      number('ventas', 'Unidades que vendes', 450),
    ],
    (v) {
      final mc = v['precio'] - v['variable'];
      final q = v['fijos'] / mc;
      return Out(
        'Unidades de equilibrio',
        v.n(q.ceilToDouble(), dec: 0),
        rows: [
          ('Ventas de equilibrio', v.m(q * v['precio'])),
          ('Margen de contribución', v.p(mc / v['precio'])),
          ('Ganancia con tus ventas', v.m(v['ventas'] * mc - v['fijos'])),
        ],
      );
    },
    keywords: 'break even punto de equilibrio',
  ),
  Calc(
    'impuesto-ventas',
    'Agregar o quitar impuesto (IVA)',
    'Precio con o sin IVA, IGV o sales tax',
    Cat.negocio,
    [
      money('valor', 'Valor', 100),
      pct('tasa', 'Tasa del impuesto', 19),
      choice('modo', 'El valor', const [
        'No incluye el impuesto',
        'Ya incluye el impuesto',
      ]),
    ],
    (v) {
      final t = v.r('tasa');
      final base = v.i('modo') == 0 ? v['valor'] : v['valor'] / (1 + t);
      return Out(
        'Total con impuesto',
        v.m(base * (1 + t)),
        rows: [('Base sin impuesto', v.m(base)), ('Impuesto', v.m(base * t))],
      );
    },
    keywords: 'iva igv sales tax vat impuesto ventas quitar agregar',
  ),
  Calc(
    'comision-ventas',
    'Comisión por ventas',
    'Comisión fija o por tramos',
    Cat.negocio,
    [
      money('ventas', 'Ventas del periodo', 20000),
      pct('base', 'Comisión base', 3),
      money('meta', 'Meta para bono', 15000),
      pct('bono', 'Comisión sobre lo que pase la meta', 2),
    ],
    (v) {
      final c =
          v['ventas'] * v.r('base') +
          math.max(0, v['ventas'] - v['meta']) * v.r('bono');
      return Out(
        'Comisión',
        v.m(c),
        rows: [('Tasa efectiva', v.p(c / v['ventas']))],
      );
    },
    keywords: 'comision ventas vendedor',
  ),
  Calc(
    'utilidad-neta',
    'Utilidad neta',
    'Lo que queda tras costos, gastos e impuestos',
    Cat.negocio,
    [
      money('ingresos', 'Ingresos', 100000),
      money('costo', 'Costo de ventas', 55000),
      money('gastos', 'Gastos operativos', 25000),
      money('intereses', 'Intereses', 3000),
      pct('imp', 'Tasa de impuesto', 35),
    ],
    (v) {
      final bruta = v['ingresos'] - v['costo'];
      final op = bruta - v['gastos'];
      final ai = op - v['intereses'];
      final neta = ai > 0 ? ai * (1 - v.r('imp')) : ai;
      return Out(
        'Utilidad neta',
        v.m(neta),
        rows: [
          ('Margen bruto', v.p(bruta / v['ingresos'])),
          ('Margen operativo', v.p(op / v['ingresos'])),
          ('Margen neto', v.p(neta / v['ingresos'])),
        ],
      );
    },
    keywords: 'utilidad neta estado de resultados margen',
  ),
  Calc(
    'roas',
    'Retorno de la publicidad (ROAS)',
    'Cuánto vendes por cada peso en anuncios',
    Cat.negocio,
    [
      money('gasto', 'Gasto en anuncios', 1000),
      money('ventas', 'Ventas atribuidas', 4500),
      pct('margen', 'Margen bruto', 40),
    ],
    (v) {
      final roas = v['ventas'] / v['gasto'];
      return Out(
        'ROAS',
        '${v.n(roas, dec: 2)}x',
        rows: [
          (
            'ROI de la campaña',
            v.p((v['ventas'] * v.r('margen') - v['gasto']) / v['gasto']),
          ),
          ('ROAS mínimo para no perder', '${v.n(1 / v.r('margen'), dec: 2)}x'),
        ],
      );
    },
    keywords: 'roas marketing anuncios publicidad',
  ),
  Calc(
    'ltv-cac',
    'Valor del cliente (LTV) y costo de adquisición (CAC)',
    'Si cada cliente deja más de lo que cuesta conseguirlo',
    Cat.negocio,
    [
      money('marketing', 'Gasto en marketing y ventas', 5000),
      number('nuevos', 'Clientes nuevos', 100),
      money('ticket', 'Compra promedio', 40),
      number('frecuencia', 'Compras al año', 6),
      pct('margen', 'Margen bruto', 50),
      years('vida', 'Años como cliente', 2),
    ],
    (v) {
      final cac = v['marketing'] / v['nuevos'];
      final ltv = v['ticket'] * v['frecuencia'] * v.r('margen') * v['vida'];
      return Out(
        'LTV / CAC',
        v.n(ltv / cac, dec: 1),
        rows: [
          ('LTV', v.m(ltv)),
          ('CAC', v.m(cac)),
          (
            'Meses para recuperar el CAC',
            v.n(
              cac / (v['ticket'] * v['frecuencia'] * v.r('margen') / 12),
              dec: 1,
            ),
          ),
        ],
        note: 'Una relación de 3 o más se considera sana.',
      );
    },
    keywords: 'ltv cac unit economics cliente',
  ),
  Calc(
    'churn',
    'Tasa de abandono (churn)',
    'Qué porcentaje de clientes pierdes',
    Cat.negocio,
    [
      number('inicio', 'Clientes al inicio', 1000),
      number('perdidos', 'Clientes perdidos', 50),
    ],
    (v) {
      final c = v['perdidos'] / v['inicio'];
      return Out(
        'Churn del periodo',
        v.p(c),
        rows: [
          ('Retención', v.p(1 - c)),
          ('Vida promedio del cliente (periodos)', v.n(1 / c, dec: 1)),
          ('Churn anual si es mensual', v.p(1 - pw(1 - c, 12))),
        ],
      );
    },
    keywords: 'churn retencion suscriptores',
  ),
  Calc(
    'rotacion-inventario',
    'Rotación de inventario',
    'Cuántas veces vendes tu inventario al año',
    Cat.negocio,
    [
      money('costo', 'Costo de ventas anual', 120000),
      money('inv', 'Inventario promedio', 20000),
    ],
    (v) {
      final r = v['costo'] / v['inv'];
      return Out(
        'Rotación',
        '${v.n(r, dec: 1)} veces',
        rows: [('Días de inventario', v.n(365 / r, dec: 0))],
      );
    },
    keywords: 'inventario rotacion stock dias',
  ),
  Calc(
    'tarifa-freelance',
    'Tarifa por hora de freelance',
    'Cuánto cobrar para ganar lo que quieres',
    Cat.negocio,
    [
      money('meta', 'Ingreso neto anual deseado', 40000),
      money('gastos', 'Gastos del negocio al año', 5000),
      pct('imp', 'Impuestos y aportes', 25),
      number('semanas', 'Semanas de trabajo al año', 46),
      number('horas', 'Horas facturables por semana', 25, suffix: 'h'),
    ],
    (v) {
      final bruto = v['meta'] / (1 - v.r('imp')) + v['gastos'];
      final h = bruto / (v['semanas'] * v['horas']);
      return Out(
        'Tarifa por hora',
        v.m(h),
        rows: [
          ('Facturación anual necesaria', v.m(bruto)),
          ('Por día (6 h facturables)', v.m(h * 6)),
        ],
      );
    },
    keywords: 'freelance independiente tarifa cobrar hora',
  ),
  Calc(
    'costo-producto',
    'Costo unitario de un producto',
    'Materiales, mano de obra y gastos indirectos',
    Cat.negocio,
    [
      money('mat', 'Materiales por unidad', 8),
      number('min', 'Minutos de trabajo por unidad', 20, suffix: 'min'),
      money('hora', 'Costo de la hora de trabajo', 6),
      money('indirectos', 'Gastos indirectos al mes', 1500),
      number('unidades', 'Unidades al mes', 500),
      pct('margen', 'Margen deseado', 40),
    ],
    (v) {
      final c =
          v['mat'] +
          v['min'] / 60 * v['hora'] +
          v['indirectos'] / v['unidades'];
      return Out(
        'Costo por unidad',
        v.m(c),
        rows: [('Precio sugerido', v.m(c / (1 - v.r('margen'))))],
      );
    },
    keywords: 'costeo costo producto emprendimiento',
  ),
  Calc(
    'crecimiento-ventas',
    'Crecimiento de ventas',
    'Variación entre dos periodos',
    Cat.negocio,
    [
      money('antes', 'Ventas periodo anterior', 80000),
      money('ahora', 'Ventas periodo actual', 92000),
    ],
    (v) => Out(
      'Crecimiento',
      v.p(v['ahora'] / v['antes'] - 1),
      rows: [('Diferencia', v.m(v['ahora'] - v['antes']))],
    ),
    keywords: 'crecimiento ventas variacion',
  ),
  Calc(
    'runway',
    'Runway: meses de caja',
    'Cuánto aguanta tu empresa con la caja actual',
    Cat.negocio,
    [
      money('caja', 'Caja disponible', 120000),
      money('gastos', 'Gastos mensuales', 25000),
      money('ingresos', 'Ingresos mensuales', 10000),
    ],
    (v) {
      final quema = v['gastos'] - v['ingresos'];
      return Out(
        'Meses de caja',
        quema <= 0 ? 'Rentable' : v.n(v['caja'] / quema, dec: 1),
        rows: [('Quema neta mensual', v.m(quema))],
      );
    },
    keywords: 'runway burn rate startup caja',
  ),
  Calc(
    'dilucion',
    'Dilución en una ronda de inversión',
    'Qué porcentaje queda para cada parte',
    Cat.negocio,
    [
      money('pre', 'Valoración pre-money', 2000000),
      money('inversion', 'Inversión', 500000),
      pct('tuyo', 'Tu participación antes', 60),
    ],
    (v) {
      final post = v['pre'] + v['inversion'];
      final inv = v['inversion'] / post;
      return Out(
        'Tu participación después',
        v.p(v.r('tuyo') * (1 - inv)),
        rows: [
          ('Post-money', v.m(post)),
          ('Inversionista', v.p(inv)),
          ('Valor de tu parte', v.m(post * v.r('tuyo') * (1 - inv))),
        ],
      );
    },
    keywords: 'dilucion startup ronda pre money post money equity',
  ),
  Calc(
    'valor-negocio-multiplo',
    'Valor de un negocio por múltiplo',
    'Valoración rápida por EBITDA',
    Cat.negocio,
    [
      money('ebitda', 'EBITDA anual', 200000),
      number('mult', 'Múltiplo', 6, suffix: 'x'),
      money('deuda', 'Deuda', 300000),
      money('caja', 'Caja', 50000),
    ],
    (v) {
      final ev = v['ebitda'] * v['mult'];
      return Out(
        'Valor del patrimonio',
        v.m(ev - v['deuda'] + v['caja']),
        rows: [('Valor empresa (EV)', v.m(ev))],
      );
    },
    keywords: 'valoracion empresa ebitda multiplo vender negocio',
  ),
  Calc(
    'descuento-pronto-pago',
    'Costo del descuento por pronto pago',
    'Si te conviene pagar antes (por ejemplo 2/10 neto 30)',
    Cat.negocio,
    [
      pct('desc', 'Descuento', 2),
      int_('dias', 'Días para el descuento', 10, suffix: 'días'),
      int_('neto', 'Plazo normal', 30, suffix: 'días'),
    ],
    (v) {
      final d = v.r('desc'), per = v.i('neto') - v.i('dias');
      return Out(
        'Tasa efectiva anual',
        v.p(pw(1 + d / (1 - d), 365 / per) - 1),
        note: 'Si es mayor que tu costo de financiación, conviene tomar el descuento.',
      );
    },
    keywords: 'pronto pago descuento proveedores 2/10 net 30',
  ),
  Calc(
    'factoring',
    'Factoring',
    'Cuánto recibes al vender una factura y su costo',
    Cat.negocio,
    [
      money('factura', 'Valor de la factura', 10000),
      int_('dias', 'Días al vencimiento', 60, suffix: 'días'),
      pct('tasa', 'Tasa de descuento mensual', 1.8),
      pct('comision', 'Comisión', 0.5),
    ],
    (v) {
      final desc = v['factura'] * v.r('tasa') * v.i('dias') / 30;
      final recibes = v['factura'] - desc - v['factura'] * v.r('comision');
      return Out(
        'Recibes hoy',
        v.m(recibes),
        rows: [
          ('Costo total', v.m(v['factura'] - recibes)),
          (
            'Costo efectivo anual',
            v.p(pw(v['factura'] / recibes, 365 / v.i('dias')) - 1),
          ),
        ],
      );
    },
    keywords: 'factoring factura descuento liquidez confirming',
  ),

  // ───────────── Empresas y proyectos ─────────────
  Calc(
    'vpn',
    'Valor presente neto (VPN / VAN)',
    'Si un proyecto crea valor',
    Cat.empresa,
    [
      money('inv', 'Inversión inicial', 10000),
      money('f1', 'Flujo año 1', 3000),
      money('f2', 'Flujo año 2', 3500),
      money('f3', 'Flujo año 3', 4000),
      money('f4', 'Flujo año 4', 4000),
      money('f5', 'Flujo año 5', 4000),
      pct('tasa', 'Tasa de descuento', 12),
    ],
    (v) {
      final fl = [-v['inv'], v['f1'], v['f2'], v['f3'], v['f4'], v['f5']];
      final n = npv(v.r('tasa'), fl);
      return Out(
        'VPN',
        v.m(n),
        rows: [
          ('TIR', v.p(irr(fl))),
          ('Índice de rentabilidad', v.n((n + v['inv']) / v['inv'], dec: 2)),
          ('Decisión', n >= 0 ? 'Aceptar' : 'Rechazar'),
        ],
      );
    },
    keywords: 'vpn van npv valor presente neto proyecto',
  ),
  Calc(
    'tir',
    'Tasa interna de retorno (TIR)',
    'La rentabilidad de un proyecto',
    Cat.empresa,
    [
      money('inv', 'Inversión inicial', 10000),
      money('f1', 'Flujo 1', 2500),
      money('f2', 'Flujo 2', 3000),
      money('f3', 'Flujo 3', 3500),
      money('f4', 'Flujo 4', 4000),
      money('f5', 'Flujo 5', 4500),
      choice('per', 'Los flujos son', const ['Anuales', 'Mensuales']),
    ],
    (v) {
      final r = irr([-v['inv'], v['f1'], v['f2'], v['f3'], v['f4'], v['f5']]);
      return v.i('per') == 0
          ? Out('TIR anual', v.p(r))
          : Out(
              'TIR mensual',
              v.p(r),
              rows: [('Efectiva anual', v.p(periodicToEa(r, 12)))],
            );
    },
    keywords: 'tir irr tasa interna retorno',
  ),
  Calc(
    'payback',
    'Periodo de recuperación',
    'En cuánto tiempo recuperas la inversión',
    Cat.empresa,
    [
      money('inv', 'Inversión', 20000),
      money('flujo', 'Flujo anual', 5000),
      pct('tasa', 'Tasa de descuento (para el descontado)', 10),
    ],
    (v) {
      final simple = v['inv'] / v['flujo'];
      final r = v.r('tasa');
      final x = 1 - v['inv'] * r / v['flujo'];
      final desc = x <= 0 ? double.infinity : -math.log(x) / math.log(1 + r);
      return Out(
        'Recuperación simple',
        '${v.n(simple, dec: 1)} años',
        rows: [
          (
            'Recuperación descontada',
            desc.isFinite ? '${v.n(desc, dec: 1)} años' : 'No se recupera',
          ),
        ],
      );
    },
    keywords: 'payback periodo recuperacion inversion',
  ),
  Calc(
    'wacc',
    'Costo promedio de capital (WACC)',
    'Tasa mínima que debe rendir la empresa',
    Cat.empresa,
    [
      money('e', 'Patrimonio (valor de mercado)', 600000),
      money('d', 'Deuda', 400000),
      pct('ke', 'Costo del patrimonio', 14),
      pct('kd', 'Costo de la deuda', 10),
      pct('t', 'Tasa de impuesto', 35),
    ],
    (v) {
      final tot = v['e'] + v['d'];
      final w =
          v['e'] / tot * v.r('ke') + v['d'] / tot * v.r('kd') * (1 - v.r('t'));
      return Out(
        'WACC',
        v.p(w),
        rows: [('Peso de la deuda', v.p(v['d'] / tot))],
      );
    },
    keywords: 'wacc costo de capital ponderado',
  ),
  Calc(
    'costo-anual-equivalente',
    'Costo anual equivalente',
    'Compara equipos con vidas útiles distintas',
    Cat.empresa,
    [
      money('costo', 'Precio del equipo', 30000),
      money('mant', 'Mantenimiento anual', 2000),
      money('salvamento', 'Valor de salvamento', 5000),
      years('vida', 'Vida útil', 6),
      pct('tasa', 'Tasa de descuento', 10),
    ],
    (v) {
      final r = v.r('tasa'), n = v['vida'];
      final cae =
          pmt(r, n, v['costo']) -
          v['salvamento'] * r / (pw(1 + r, n) - 1) +
          v['mant'];
      return Out('Costo anual equivalente', v.m(cae));
    },
    keywords: 'cae caue equivalent annual cost',
  ),
  Calc(
    'arrendar-o-comprar-equipo',
    '¿Arrendar o comprar un equipo?',
    'Compara el costo en valor presente',
    Cat.empresa,
    [
      money('precio', 'Precio de compra', 50000),
      money('residual', 'Valor al final', 10000),
      money('canon', 'Canon mensual de arriendo', 1300),
      months('n', 'Meses', 48),
      pct('tasa', 'Costo de capital (E.A.)', 12),
    ],
    (v) {
      final i = eaToPeriodic(v.r('tasa'), 12);
      final comprar = v['precio'] - v['residual'] / pw(1 + i, v.i('n'));
      final arrendar = pvAnnuity(i, v.i('n'), v['canon']);
      return Out(
        comprar <= arrendar ? 'Conviene comprar' : 'Conviene arrendar',
        v.m((comprar - arrendar).abs()),
        rows: [
          ('Costo de comprar (VP)', v.m(comprar)),
          ('Costo de arrendar (VP)', v.m(arrendar)),
        ],
      );
    },
    keywords: 'arrendar comprar equipo maquinaria renting leasing',
  ),
  Calc(
    'tir-modificada',
    'TIR modificada (TIRM)',
    'TIR con reinversión a una tasa realista',
    Cat.empresa,
    [
      money('inv', 'Inversión', 10000),
      money('f1', 'Flujo 1', 3000),
      money('f2', 'Flujo 2', 4000),
      money('f3', 'Flujo 3', 5000),
      pct('reinv', 'Tasa de reinversión', 8),
    ],
    (v) {
      final fvs =
          v['f1'] * pw(1 + v.r('reinv'), 2) +
          v['f2'] * (1 + v.r('reinv')) +
          v['f3'];
      return Out(
        'TIRM',
        v.p(pw(fvs / v['inv'], 1 / 3) - 1),
        rows: [
          ('TIR', v.p(irr([-v['inv'], v['f1'], v['f2'], v['f3']]))),
        ],
      );
    },
    keywords: 'mirr tirm tir modificada',
  ),
  Calc(
    'depreciacion-linea-recta',
    'Depreciación en línea recta',
    'Gasto anual por depreciación de un activo',
    Cat.empresa,
    [
      money('costo', 'Costo del activo', 20000),
      money('residual', 'Valor residual', 2000),
      years('vida', 'Vida útil', 5),
    ],
    (v) {
      final d = (v['costo'] - v['residual']) / v['vida'];
      return Out(
        'Depreciación anual',
        v.m(d),
        rows: [('Mensual', v.m(d / 12)), ('Tasa', v.p(d / v['costo']))],
      );
    },
    keywords: 'depreciacion linea recta activos contabilidad',
  ),
  Calc(
    'depreciacion-saldo-decreciente',
    'Depreciación por saldo decreciente doble',
    'Más depreciación los primeros años',
    Cat.empresa,
    [
      money('costo', 'Costo del activo', 20000),
      years('vida', 'Vida útil', 5),
      int_('anio', 'Año a consultar', 1),
    ],
    (v) {
      final r = 2 / v['vida'];
      final inicio = v['costo'] * pw(1 - r, v.i('anio') - 1);
      return Out(
        'Depreciación del año',
        v.m(inicio * r),
        rows: [('Valor en libros al final del año', v.m(inicio * (1 - r)))],
      );
    },
    keywords: 'depreciacion acelerada saldo decreciente doble',
  ),
  Calc(
    'depreciacion-suma-digitos',
    'Depreciación por suma de dígitos',
    'Método acelerado por suma de los años',
    Cat.empresa,
    [
      money('costo', 'Costo del activo', 20000),
      money('residual', 'Valor residual', 2000),
      int_('vida', 'Vida útil (años)', 5),
      int_('anio', 'Año a consultar', 1),
    ],
    (v) {
      final n = v.i('vida'), s = n * (n + 1) / 2;
      final d = (v['costo'] - v['residual']) * (n - v.i('anio') + 1) / s;
      return Out('Depreciación del año', v.m(d));
    },
    keywords: 'suma de digitos depreciacion',
  ),
  Calc(
    'razon-corriente',
    'Liquidez: razón corriente y prueba ácida',
    'Si la empresa puede pagar sus deudas de corto plazo',
    Cat.empresa,
    [
      money('ac', 'Activo corriente', 80000),
      money('inv', 'Inventarios', 30000),
      money('pc', 'Pasivo corriente', 50000),
    ],
    (v) => Out(
      'Razón corriente',
      v.n(v['ac'] / v['pc'], dec: 2),
      rows: [
        ('Prueba ácida', v.n((v['ac'] - v['inv']) / v['pc'], dec: 2)),
        ('Capital de trabajo', v.m(v['ac'] - v['pc'])),
      ],
    ),
    keywords: 'liquidez razon corriente prueba acida capital de trabajo',
  ),
  Calc(
    'rentabilidad-roe-roa',
    'ROE y ROA',
    'Rentabilidad sobre patrimonio y activos',
    Cat.empresa,
    [
      money('utilidad', 'Utilidad neta', 50000),
      money('patrimonio', 'Patrimonio', 300000),
      money('activos', 'Activos totales', 700000),
      money('ventas', 'Ventas', 900000),
    ],
    (v) => Out(
      'ROE',
      v.p(v['utilidad'] / v['patrimonio']),
      rows: [
        ('ROA', v.p(v['utilidad'] / v['activos'])),
        ('Margen neto', v.p(v['utilidad'] / v['ventas'])),
        ('Rotación de activos', v.n(v['ventas'] / v['activos'], dec: 2)),
        ('Apalancamiento', v.n(v['activos'] / v['patrimonio'], dec: 2)),
      ],
    ),
    keywords: 'roe roa dupont rentabilidad patrimonio',
  ),
  Calc(
    'endeudamiento-empresa',
    'Endeudamiento de la empresa',
    'Deuda frente a activos, patrimonio y EBITDA',
    Cat.empresa,
    [
      money('pasivos', 'Pasivos totales', 400000),
      money('activos', 'Activos totales', 700000),
      money('deuda', 'Deuda financiera', 250000),
      money('ebitda', 'EBITDA anual', 120000),
      money('intereses', 'Gasto de intereses anual', 25000),
    ],
    (v) => Out(
      'Endeudamiento',
      v.p(v['pasivos'] / v['activos']),
      rows: [
        (
          'Deuda / patrimonio',
          v.n(v['pasivos'] / (v['activos'] - v['pasivos']), dec: 2),
        ),
        ('Deuda / EBITDA', v.n(v['deuda'] / v['ebitda'], dec: 2)),
        ('Cobertura de intereses', v.n(v['ebitda'] / v['intereses'], dec: 1)),
      ],
    ),
    keywords: 'endeudamiento apalancamiento deuda ebitda cobertura',
  ),
  Calc(
    'ciclo-efectivo',
    'Ciclo de conversión del efectivo',
    'Días entre pagar a proveedores y cobrar a clientes',
    Cat.empresa,
    [
      money('ventas', 'Ventas anuales', 900000),
      money('costo', 'Costo de ventas anual', 600000),
      money('cxc', 'Cuentas por cobrar', 90000),
      money('inv', 'Inventario', 70000),
      money('cxp', 'Cuentas por pagar', 60000),
    ],
    (v) {
      final dso = v['cxc'] / v['ventas'] * 365;
      final dio = v['inv'] / v['costo'] * 365;
      final dpo = v['cxp'] / v['costo'] * 365;
      return Out(
        'Ciclo de efectivo',
        '${v.n(dio + dso - dpo, dec: 0)} días',
        rows: [
          ('Días de cartera', v.n(dso, dec: 0)),
          ('Días de inventario', v.n(dio, dec: 0)),
          ('Días de proveedores', v.n(dpo, dec: 0)),
        ],
      );
    },
    keywords: 'ciclo efectivo dso dio dpo cartera',
  ),
  Calc(
    'ebitda',
    'EBITDA y margen EBITDA',
    'Utilidad operativa antes de depreciaciones',
    Cat.empresa,
    [
      money('operativa', 'Utilidad operativa', 80000),
      money('da', 'Depreciaciones y amortizaciones', 20000),
      money('ventas', 'Ventas', 600000),
    ],
    (v) {
      final e = v['operativa'] + v['da'];
      return Out(
        'EBITDA',
        v.m(e),
        rows: [('Margen EBITDA', v.p(e / v['ventas']))],
      );
    },
    keywords: 'ebitda margen',
  ),
  Calc(
    'z-altman',
    'Z de Altman',
    'Riesgo de quiebra de una empresa',
    Cat.empresa,
    [
      money('ct', 'Capital de trabajo', 100000),
      money('ur', 'Utilidades retenidas', 150000),
      money('ebit', 'EBIT', 80000),
      money('mercado', 'Valor de mercado del patrimonio', 500000),
      money('ventas', 'Ventas', 900000),
      money('activos', 'Activos totales', 800000),
      money('pasivos', 'Pasivos totales', 400000),
    ],
    (v) {
      final a = v['activos'];
      final z =
          1.2 * v['ct'] / a +
          1.4 * v['ur'] / a +
          3.3 * v['ebit'] / a +
          0.6 * v['mercado'] / v['pasivos'] +
          1.0 * v['ventas'] / a;
      return Out(
        'Z-score',
        v.n(z, dec: 2),
        rows: [
          (
            'Zona',
            z > 2.99
                ? 'Segura'
                : z > 1.81
                ? 'Gris'
                : 'Riesgo',
          ),
        ],
      );
    },
    keywords: 'altman z score quiebra',
  ),

  // ───────────── Tasas y conversiones ─────────────
  Calc(
    'nominal-a-efectiva',
    'De tasa nominal a efectiva',
    'Según cada cuánto capitaliza',
    Cat.conversion,
    [
      pct('tasa', 'Tasa nominal anual', 12),
      choice('cap', 'Capitalización', _capOpts, initial: 1),
    ],
    (v) {
      final n = _capN[v.i('cap')];
      return Out(
        'Efectiva anual',
        v.p(pw(1 + v.r('tasa') / n, n) - 1),
        rows: [('Tasa por periodo', v.p(v.r('tasa') / n, dec: 4))],
      );
    },
    keywords: 'nominal efectiva ea nmv ntv convertir',
  ),
  Calc(
    'efectiva-a-nominal',
    'De tasa efectiva a nominal',
    'E.A. a nominal mes, trimestre o semestre vencido',
    Cat.conversion,
    [
      pct('ea', 'Tasa efectiva anual', 12),
      choice('cap', 'Capitalización', _capOpts, initial: 1),
    ],
    (v) {
      final n = _capN[v.i('cap')];
      final i = eaToPeriodic(v.r('ea'), n);
      return Out(
        'Nominal anual',
        v.p(i * n),
        rows: [('Tasa por periodo', v.p(i, dec: 4))],
      );
    },
    keywords: 'efectiva nominal convertir',
  ),
  Calc(
    'anticipada-vencida',
    'Tasa anticipada a vencida',
    'Convierte intereses cobrados por adelantado',
    Cat.conversion,
    [
      pct('ant', 'Tasa nominal anticipada', 12),
      choice('cap', 'Periodo', const [
        'Mensual',
        'Trimestral',
        'Semestral',
        'Anual',
      ]),
    ],
    (v) {
      final n = [12, 4, 2, 1][v.i('cap')];
      final ia = v.r('ant') / n;
      final iv = ia / (1 - ia);
      return Out(
        'Efectiva anual',
        v.p(periodicToEa(iv, n)),
        rows: [
          ('Tasa vencida del periodo', v.p(iv, dec: 4)),
          ('Nominal vencida', v.p(iv * n)),
        ],
      );
    },
    keywords: 'anticipada vencida ma ta tasa',
  ),
  Calc(
    'tasa-equivalente-dias',
    'Tasa equivalente para cualquier plazo',
    'Cuánto rinde una E.A. en un número de días',
    Cat.conversion,
    [
      pct('ea', 'Tasa efectiva anual', 10),
      int_('dias', 'Días', 90, suffix: 'días'),
    ],
    (v) => Out(
      'Tasa del plazo',
      v.p(pw(1 + v.r('ea'), v.i('dias') / 365) - 1, dec: 4),
      rows: [('Diaria', v.p(eaToPeriodic(v.r('ea'), 365), dec: 5))],
    ),
    keywords: 'equivalente dias plazo tasa periodica',
  ),
  Calc(
    'apr-apy',
    'APR a APY',
    'Tasa nominal anual a rendimiento efectivo',
    Cat.conversion,
    [
      pct('apr', 'APR', 5),
      choice('cap', 'Capitalización', _capOpts, initial: 1),
    ],
    (v) {
      final n = _capN[v.i('cap')];
      return Out('APY', v.p(pw(1 + v.r('apr') / n, n) - 1));
    },
    keywords: 'apr apy tae tin',
  ),
  Calc(
    'mensual-a-anual',
    'Tasa mensual a anual',
    'Simple y compuesta',
    Cat.conversion,
    [pct('m', 'Tasa mensual', 2)],
    (v) => Out(
      'Efectiva anual',
      v.p(periodicToEa(v.r('m'), 12)),
      rows: [('Anual simple (×12)', v.p(v.r('m') * 12))],
    ),
    keywords: 'mensual anual tasa',
  ),
  Calc(
    'interes-continuo',
    'Capitalización continua',
    'Crecimiento con interés continuo',
    Cat.conversion,
    [
      money('capital', 'Capital', 1000),
      pct('tasa', 'Tasa anual', 6),
      years('anios', 'Años', 10),
    ],
    (v) => Out(
      'Valor final',
      v.m(v['capital'] * math.exp(v.r('tasa') * v['anios'])),
      rows: [('Efectiva anual', v.p(math.exp(v.r('tasa')) - 1))],
    ),
    keywords: 'continua exponencial e',
  ),
  Calc(
    'tin-tae',
    'TIN a TAE con comisiones',
    'Tasa anual equivalente de un préstamo con comisión',
    Cat.conversion,
    [
      money('monto', 'Importe', 10000),
      pct('tin', 'TIN', 7),
      months('n', 'Plazo', 48),
      pct('com', 'Comisión de apertura', 1.5),
    ],
    (v) {
      final c = pmt(v.r('tin') / 12, v.i('n'), v['monto']);
      final r = rate(v.i('n'), c, v['monto'] * (1 - v.r('com')));
      return Out(
        'TAE',
        v.p(periodicToEa(r, 12)),
        rows: [
          ('Cuota', v.m(c)),
          ('TAE sin comisión', v.p(periodicToEa(v.r('tin') / 12, 12))),
        ],
      );
    },
    countries: {'XM'},
    keywords: 'tin tae españa europa prestamo',
  ),
  Calc(
    'tasa-mas-spread',
    'Tasa de referencia más margen',
    'IBR, SOFR, TIIE o Euríbor + spread',
    Cat.conversion,
    [
      pct('ref', 'Tasa de referencia (nominal)', 9),
      pct('spread', 'Margen o spread', 4),
      choice('cap', 'Capitalización', _capOpts, initial: 1),
    ],
    (v) {
      final n = _capN[v.i('cap')];
      final nom = v.r('ref') + v.r('spread');
      return Out(
        'Efectiva anual',
        v.p(pw(1 + nom / n, n) - 1),
        rows: [('Nominal total', v.p(nom))],
      );
    },
    keywords: 'ibr sofr tiie euribor spread margen variable',
  ),
  Calc(
    'cambio-porcentual',
    'Cambio porcentual',
    'Variación entre dos valores',
    Cat.conversion,
    [number('a', 'Valor inicial', 80), number('b', 'Valor final', 100)],
    (v) => Out(
      'Variación',
      v.p(v['b'] / v['a'] - 1),
      rows: [
        ('Diferencia', v.n(v['b'] - v['a'])),
        ('El inicial es el ... del final', v.p(v['a'] / v['b'])),
      ],
    ),
    keywords: 'porcentaje variacion cambio aumento disminucion',
  ),
  Calc(
    'porcentaje-de',
    'Porcentaje de un número',
    'Cuánto es el X % de un valor',
    Cat.conversion,
    [pct('p', 'Porcentaje', 15), number('x', 'Valor', 2000)],
    (v) => Out(
      'Resultado',
      v.n(v.r('p') * v['x']),
      rows: [
        ('Valor más el %', v.n(v['x'] * (1 + v.r('p')))),
        ('Valor menos el %', v.n(v['x'] * (1 - v.r('p')))),
      ],
    ),
    keywords: 'porcentaje calcular por ciento',
  ),
  Calc(
    'puntos-basicos',
    'Puntos básicos',
    'Convierte puntos básicos y porcentajes',
    Cat.conversion,
    [
      number('pb', 'Puntos básicos', 25, suffix: 'pb'),
      pct('tasa', 'Tasa actual', 9.25),
    ],
    (v) => Out(
      'En porcentaje',
      v.p(v['pb'] / 10000),
      rows: [
        ('Nueva tasa si sube', v.p(v.r('tasa') + v['pb'] / 10000)),
        ('Nueva tasa si baja', v.p(v.r('tasa') - v['pb'] / 10000)),
      ],
    ),
    keywords: 'puntos basicos pb bps',
  ),
  Calc(
    'descuento-racional-comercial',
    'Descuento comercial vs. racional',
    'Valor hoy de un pago futuro con dos métodos',
    Cat.conversion,
    [
      money('vf', 'Valor futuro', 10000),
      pct('tasa', 'Tasa anual', 12),
      int_('dias', 'Días', 90, suffix: 'días'),
    ],
    (v) {
      final t = v.i('dias') / 360;
      return Out(
        'Descuento comercial',
        v.m(v['vf'] * (1 - v.r('tasa') * t)),
        rows: [('Descuento racional', v.m(v['vf'] / (1 + v.r('tasa') * t)))],
      );
    },
    keywords: 'descuento comercial racional bancario',
  ),

  // ───────────── Inflación y economía ─────────────
  Calc(
    'tasa-real',
    'Tasa real (ecuación de Fisher)',
    'Rentabilidad descontando la inflación',
    Cat.economia,
    [pct('nom', 'Tasa nominal', 10), pct('inf', 'Inflación', 5)],
    (v) => Out(
      'Tasa real',
      v.p((1 + v.r('nom')) / (1 + v.r('inf')) - 1),
      rows: [('Aproximación simple', v.p(v.r('nom') - v.r('inf')))],
    ),
    keywords: 'fisher tasa real inflacion',
  ),
  Calc(
    'poder-adquisitivo-futuro',
    'Poder de compra futuro',
    'Cuánto valdrá tu dinero con la inflación',
    Cat.economia,
    [
      money('monto', 'Monto', 1000),
      pct('inf', 'Inflación anual', 5),
      years('anios', 'Años', 10),
    ],
    (v) {
      final f = pw(1 + v.r('inf'), v['anios']);
      return Out(
        'Poder de compra',
        v.m(v['monto'] / f),
        rows: [
          ('Pérdida', v.p(1 - 1 / f)),
          ('Necesitarás para comprar lo mismo', v.m(v['monto'] * f)),
        ],
      );
    },
    keywords: 'poder adquisitivo inflacion futuro',
  ),
  Calc(
    'inflacion-mensual-anual',
    'Inflación mensual a anual',
    'Convierte una inflación mensual a anual y al revés',
    Cat.economia,
    [pct('m', 'Inflación mensual', 0.4)],
    (v) => Out('Anual equivalente', v.p(periodicToEa(v.r('m'), 12))),
    keywords: 'inflacion mensual anualizada',
  ),
  Calc(
    'inflacion-anual-mensual',
    'Inflación anual a mensual',
    'Inflación mensual promedio de una tasa anual',
    Cat.economia,
    [pct('a', 'Inflación anual', 5)],
    (v) => Out('Mensual promedio', v.p(eaToPeriodic(v.r('a'), 12), dec: 3)),
    keywords: 'inflacion mensual promedio',
  ),
  Calc(
    'precio-futuro',
    'Precio en el futuro',
    'Cuánto costará algo con la inflación',
    Cat.economia,
    [
      money('precio', 'Precio hoy', 100),
      pct('inf', 'Inflación anual', 5),
      years('anios', 'Años', 5),
    ],
    (v) =>
        Out('Precio futuro', v.m(v['precio'] * pw(1 + v.r('inf'), v['anios']))),
    keywords: 'precio futuro inflacion costo de vida',
  ),
  Calc(
    'ajuste-salario-ipc',
    'Ajustar salario por inflación',
    'Aumento necesario para no perder poder adquisitivo',
    Cat.economia,
    [
      money('salario', 'Salario actual', 2000),
      pct('inf', 'Inflación del periodo', 5.3),
    ],
    (v) => Out(
      'Salario ajustado',
      v.m(v['salario'] * (1 + v.r('inf'))),
      rows: [('Aumento', v.m(v['salario'] * v.r('inf')))],
    ),
    keywords: 'ipc indexar salario inflacion ajuste',
  ),
  Calc(
    'devaluacion',
    'Devaluación o apreciación',
    'Cuánto cambió una moneda frente a otra',
    Cat.economia,
    [
      number('antes', 'Tipo de cambio anterior', 4000),
      number('ahora', 'Tipo de cambio actual', 4300),
    ],
    (v) => Out(
      'Devaluación de la moneda local',
      v.p(v['ahora'] / v['antes'] - 1),
      rows: [
        ('Revaluación de la extranjera', v.p(1 - v['antes'] / v['ahora'])),
      ],
    ),
    keywords: 'devaluacion revaluacion tipo de cambio dolar',
  ),
  Calc(
    'forward-paridad',
    'Tipo de cambio a plazo (forward)',
    'Paridad de tasas de interés',
    Cat.economia,
    [
      number('spot', 'Tipo de cambio hoy', 4000),
      pct('local', 'Tasa local anual', 9),
      pct('ext', 'Tasa extranjera anual', 4),
      int_('dias', 'Días', 180, suffix: 'días'),
    ],
    (v) {
      final t = v.i('dias') / 365;
      final f = v['spot'] * pw(1 + v.r('local'), t) / pw(1 + v.r('ext'), t);
      return Out(
        'Forward',
        v.n(f),
        rows: [
          ('Puntos forward', v.n(f - v['spot'])),
          ('Devaluación implícita anual', v.p(pw(f / v['spot'], 1 / t) - 1)),
        ],
      );
    },
    keywords: 'forward paridad tasas cobertura dolar',
  ),
  Calc(
    'paridad-poder-compra',
    'Paridad del poder de compra',
    'Tipo de cambio esperado por diferencia de inflación',
    Cat.economia,
    [
      number('spot', 'Tipo de cambio hoy', 4000),
      pct('inflocal', 'Inflación local', 5),
      pct('infext', 'Inflación extranjera', 2.5),
      years('anios', 'Años', 1),
    ],
    (v) => Out(
      'Tipo de cambio esperado',
      v.n(
        v['spot'] * pw((1 + v.r('inflocal')) / (1 + v.r('infext')), v['anios']),
      ),
    ),
    keywords: 'ppa ppp paridad poder adquisitivo',
  ),
  Calc(
    'unidades-indexadas',
    'Convertir UVR, UF, UDI o UVT',
    'De unidades indexadas a moneda y al revés',
    Cat.economia,
    [
      number('unidades', 'Cantidad de unidades', 100),
      money('valor', 'Valor de la unidad hoy', 400),
      money('monto', 'Monto en moneda a convertir', 10000),
    ],
    (v) => Out(
      'Equivale a',
      v.m(v['unidades'] * v['valor']),
      rows: [('Monto en unidades', v.n(v['monto'] / v['valor'], dec: 4))],
      note: 'Consulta el valor oficial del día: UVR (Banco de la República), UF (Banco Central de Chile), UDI (Banxico).',
    ),
    keywords: 'uvr uf udi uvt uit uma unidades indexadas',
  ),
  Calc(
    'regla-70-inflacion',
    'En cuánto se duplican los precios',
    'Años para que el costo de vida se duplique',
    Cat.economia,
    [pct('inf', 'Inflación anual', 5)],
    (v) => Out('Años', v.n(math.log(2) / math.log(1 + v.r('inf')), dec: 1)),
    keywords: 'regla 70 precios duplicar inflacion',
  ),
  Calc(
    'crecimiento-pib',
    'Crecimiento real de la economía',
    'PIB real a partir del nominal y el deflactor',
    Cat.economia,
    [
      pct('nom', 'Crecimiento del PIB nominal', 9),
      pct('defl', 'Deflactor (inflación)', 5.5),
    ],
    (v) =>
        Out('Crecimiento real', v.p((1 + v.r('nom')) / (1 + v.r('defl')) - 1)),
    keywords: 'pib gdp crecimiento real nominal',
  ),

  // ───────────── Cripto y divisas ─────────────
  Calc(
    'cambio-divisa-comision',
    'Cambio de divisa con comisión',
    'Lo que realmente recibes al cambiar dinero',
    Cat.cripto,
    [
      money('monto', 'Monto a cambiar', 1000),
      number('tasa', 'Tipo de cambio de mercado', 4000),
      pct('spread', 'Margen de la casa de cambio', 2.5),
      money('fija', 'Comisión fija', 0),
    ],
    (v) {
      final rec = (v['monto'] - v['fija']) * v['tasa'] * (1 - v.r('spread'));
      return Out(
        'Recibes',
        v.n(rec),
        rows: [
          ('Tipo de cambio efectivo', v.n(rec / v['monto'])),
          ('Costo total', v.n(v['monto'] * v['tasa'] - rec)),
        ],
      );
    },
    keywords: 'cambio divisa casa de cambio spread dolares euros',
  ),
  Calc(
    'remesa',
    'Costo de enviar dinero al exterior',
    'Compara servicios de remesas',
    Cat.cripto,
    [
      money('envio', 'Monto enviado', 500),
      money('fija', 'Comisión fija', 5),
      number('ofrecida', 'Tipo de cambio ofrecido', 3950),
      number('real', 'Tipo de cambio de mercado', 4050),
    ],
    (v) {
      final rec = (v['envio'] - v['fija']) * v['ofrecida'];
      final ideal = v['envio'] * v['real'];
      return Out(
        'Llega',
        v.n(rec, dec: 0),
        rows: [
          ('Costo total', v.p(1 - rec / ideal)),
          ('Pierdes', v.n(ideal - rec, dec: 0)),
        ],
      );
    },
    keywords: 'remesa giro envio exterior western union wise',
  ),
  Calc(
    'compra-internacional-tarjeta',
    'Compra internacional con tarjeta',
    'Cuánto te cobran en moneda local',
    Cat.cripto,
    [
      money('compra', 'Valor en moneda extranjera', 100),
      number('trm', 'Tipo de cambio', 4000),
      pct('com', 'Comisión internacional', 3),
      number('fija', 'Cargo fijo en moneda local', 0),
    ],
    (v) {
      final t = v['compra'] * v['trm'] * (1 + v.r('com')) + v['fija'];
      return Out(
        'Te cobran',
        v.n(t, dec: 0),
        rows: [('Sobrecosto', v.n(t - v['compra'] * v['trm'], dec: 0))],
      );
    },
    keywords: 'compra internacional tarjeta amazon dolares trm',
  ),
  Calc(
    'ganancia-cripto',
    'Ganancia en cripto',
    'Resultado de tu inversión en bitcoin u otra cripto',
    Cat.cripto,
    [
      money('inv', 'Monto invertido', 1000),
      money('compra', 'Precio de compra', 60000),
      money('actual', 'Precio actual', 90000),
      pct('com', 'Comisiones (compra + venta)', 1),
    ],
    (v) {
      final q = v['inv'] * (1 - v.r('com') / 2) / v['compra'];
      final val = q * v['actual'] * (1 - v.r('com') / 2);
      return Out(
        'Ganancia',
        v.m(val - v['inv']),
        rows: [
          ('Unidades', v.n(q, dec: 8)),
          ('Valor actual', v.m(val)),
          ('Rentabilidad', v.p(val / v['inv'] - 1)),
        ],
      );
    },
    keywords: 'bitcoin btc ethereum cripto ganancia',
  ),
  Calc(
    'staking',
    'Rendimiento de staking',
    'Recompensas con interés compuesto',
    Cat.cripto,
    [
      money('monto', 'Monto', 1000),
      pct('apr', 'APR', 6),
      choice('cap', 'Capitalización', const ['Diaria', 'Semanal', 'Mensual']),
      int_('dias', 'Días', 365, suffix: 'días'),
    ],
    (v) {
      final n = [365, 52, 12][v.i('cap')];
      final f = v['monto'] * pw(1 + v.r('apr') / n, n * v.i('dias') / 365);
      return Out(
        'Recompensas',
        v.m(f - v['monto']),
        rows: [
          ('APY', v.p(pw(1 + v.r('apr') / n, n) - 1)),
          ('Saldo final', v.m(f)),
        ],
      );
    },
    keywords: 'staking apr apy defi rendimiento',
  ),
  Calc(
    'precio-liquidacion',
    'Precio de liquidación con apalancamiento',
    'A qué precio te liquidan una posición',
    Cat.cripto,
    [
      money('entrada', 'Precio de entrada', 90000),
      number('lev', 'Apalancamiento', 10, suffix: 'x'),
      choice('lado', 'Posición', const ['Larga (long)', 'Corta (short)']),
      pct('mm', 'Margen de mantenimiento', 0.5),
    ],
    (v) {
      final m = 1 / v['lev'] - v.r('mm');
      final p = v.i('lado') == 0
          ? v['entrada'] * (1 - m)
          : v['entrada'] * (1 + m);
      return Out(
        'Precio de liquidación',
        v.m(p),
        rows: [('Movimiento que te liquida', v.p(m))],
      );
    },
    keywords: 'liquidacion futuros apalancamiento long short',
  ),
  Calc(
    'perdida-impermanente',
    'Pérdida impermanente',
    'Costo de dar liquidez en un pool 50/50',
    Cat.cripto,
    [pct('cambio', 'Cambio de precio de un activo', 100)],
    (v) {
      final r = 1 + v.r('cambio');
      return Out('Pérdida impermanente', v.p(1 - 2 * math.sqrt(r) / (1 + r)));
    },
    keywords: 'impermanent loss liquidez amm defi',
  ),
  Calc(
    'valor-pip',
    'Valor del pip en forex',
    'Cuánto vale cada pip de una operación',
    Cat.cripto,
    [
      number('lotes', 'Lotes', 1),
      number('tam', 'Unidades por lote', 100000),
      choice('pip', 'Tamaño del pip', const ['0,0001', '0,01 (pares con JPY)']),
      number('precio', 'Precio del par', 1.08),
    ],
    (v) {
      final pip = v.i('pip') == 0 ? 0.0001 : 0.01;
      final vq = v['lotes'] * v['tam'] * pip;
      return Out(
        'Valor del pip (moneda cotizada)',
        v.n(vq, dec: 2),
        rows: [('En moneda base', v.n(vq / v['precio'], dec: 2))],
      );
    },
    keywords: 'pip forex lote valor',
  ),
  Calc(
    'margen-forex',
    'Margen requerido en forex',
    'Garantía necesaria para abrir una posición',
    Cat.cripto,
    [
      number('lotes', 'Lotes', 1),
      number('tam', 'Unidades por lote', 100000),
      number('precio', 'Precio', 1.08),
      number('lev', 'Apalancamiento', 30, suffix: 'x'),
    ],
    (v) {
      final nocional = v['lotes'] * v['tam'] * v['precio'];
      return Out(
        'Margen requerido',
        v.n(nocional / v['lev']),
        rows: [('Valor nocional', v.n(nocional))],
      );
    },
    keywords: 'margen forex apalancamiento',
  ),
  Calc(
    'satoshis',
    'Bitcoin a satoshis',
    'Convierte BTC, satoshis y moneda',
    Cat.cripto,
    [
      number('btc', 'Cantidad de BTC', 0.01),
      money('precio', 'Precio de 1 BTC', 90000),
    ],
    (v) => Out(
      'Satoshis',
      v.n(v['btc'] * 1e8, dec: 0),
      rows: [
        ('Valor', v.m(v['btc'] * v['precio'])),
        ('Valor de 1.000 sats', v.m(v['precio'] / 1e5)),
      ],
    ),
    keywords: 'satoshis sats bitcoin convertir',
  ),
  Calc(
    'cripto-dca',
    'Compra periódica de cripto',
    'Cuánto acumulas comprando cada mes',
    Cat.cripto,
    [
      money('aporte', 'Compra mensual', 100),
      money('p1', 'Precio promedio de compra', 70000),
      money('p2', 'Precio actual', 90000),
      months('n', 'Meses', 24),
    ],
    (v) {
      final q = v['aporte'] * v.i('n') / v['p1'];
      return Out(
        'Valor actual',
        v.m(q * v['p2']),
        rows: [
          ('Invertido', v.m(v['aporte'] * v.i('n'))),
          ('Unidades', v.n(q, dec: 8)),
        ],
      );
    },
    keywords: 'dca cripto bitcoin compra recurrente',
  ),
];

const _capOpts = [
  'Diaria',
  'Mensual',
  'Bimestral',
  'Trimestral',
  'Semestral',
  'Anual',
];
const _capN = [365, 12, 6, 4, 2, 1];
