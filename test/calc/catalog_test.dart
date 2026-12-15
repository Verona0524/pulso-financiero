import 'package:flutter_test/flutter_test.dart';
import 'package:pulso_financiero/calc/catalog.dart';
import 'package:pulso_financiero/calc/catalog_paises.dart';
import 'package:pulso_financiero/calc/params.dart';

Out run(String id, [Map<String, double> over = const {}]) {
  final c = allCalcs.firstWhere((c) => c.id == id);
  return c.compute(V({...c.defaults, ...over}));
}

bool bad(String s) => s.contains('NaN') || s.contains('Infinity');

void main() {
  test('ids únicos y cada calculadora calcula con sus valores iniciales', () {
    final ids = <String>{};
    for (final c in allCalcs) {
      expect(ids.add(c.id), isTrue, reason: 'id repetido ${c.id}');
      for (final country in currencyScale.keys) {
        final scale = c.countries.isEmpty ? currencyScale[country]! : 1.0;
        final vals = {
          for (final f in c.inputs)
            f.id: f.kind == Kind.money ? f.value * scale : f.value,
        };
        final out = c.compute(V(vals, sym: currencySymbol[country]!));
        expect(out.value, isNot('—'), reason: '${c.id} en $country');
        expect(bad(out.value), isFalse, reason: c.id);
        for (final r in out.rows) {
          expect(bad(r.$2) || r.$2 == '—', isFalse, reason: '${c.id}: ${r.$1}');
        }
      }
    }
    // ignore: avoid_print
    print('Calculadoras del motor: ${allCalcs.length}');
  });

  test('matemática financiera', () {
    // Cuota de 10.000 a 1 % mensual por 12 meses = 888,49.
    expect(pmt(0.01, 12, 10000), closeTo(888.49, 0.01));
    expect(fv(0.01, 12, 100), closeTo(1268.25, 0.01));
    expect(eaToPeriodic(0.12682503, 12), closeTo(0.01, 1e-6));
    expect(nper(0.01, 888.49, 10000), closeTo(12, 0.01));
    expect(rate(12, 888.49, 10000), closeTo(0.01, 1e-5));
    expect(irr([-100, 60, 60]), closeTo(0.1307, 1e-4));
    expect(npv(0.1, [-100, 60, 60]), closeTo(4.13, 0.01));
    expect(normCdf(0), closeTo(0.5, 1e-6));
    expect(normCdf(1.96), closeTo(0.975, 1e-3));
  });

  test('cifras oficiales por país', () {
    // EE. UU. 2026, soltero, ingreso gravable 50.000.
    expect(
      progressive(50000, usBracketsSingle),
      closeTo(1240 + 37600 * 0.12, 0.01),
    );
    // México: sueldo de 10.000.
    expect(mxIsr(10000), closeTo(420.95 + (10000 - 7168.52) * 0.1088, 0.01));
    // Brasil: até R$ 5.000 o IR é zero.
    expect(brIrrfMensal(5000 - brDescontoSimplificado, 5000), 0);
    // R$ 7.350 ou mais: sem redução.
    expect(
      brIrrfMensal(8000 - 607.20, 8000),
      closeTo((8000 - 607.20) * 0.275 - 908.73, 0.01),
    );
    // Brasil: INSS de R$ 1.621 = 7,5 %.
    expect(brInssMensal(1621), closeTo(121.575, 0.01));
    // Chile: exento bajo 13,5 UTM.
    expect(clImpuestoUnico(900000), 0);
    expect(clImpuestoUnico(1500000), closeTo(1500000 * 0.04 - 39313.08, 0.01));
    // Colombia: base de 200 UVT → 10 + (200 − 150) × 28 % = 24 UVT.
    expect(uvtTable(200, coRetefuenteUvt), closeTo(24, 1e-9));
    // Salario mínimo: no tiene retención.
    expect(coRetencion(coSmmlv, coSmmlv * 0.08), 0);
  });

  test('calculadoras concretas', () {
    expect(run('regla-72', {'tasa': 8}).value, '9,0');
    expect(
      run('margen-ganancia', {'costo': 60, 'precio': 100}).value,
      '40,00 %',
    );
    // Prima de un semestre completo con salario mínimo: (salario + auxilio) / 2.
    expect(run('co-prima').value, r'$1.000.000');
    expect(run('co-declarar-renta', {'patrimonio': 300000000}).value, 'Sí');
    expect(run('co-declarar-renta').value, 'No');
  });

  test('búsqueda sin tildes y filtro por país', () {
    expect(searchCalcs('hipoteca').any((c) => c.id == 'hipoteca'), isTrue);
    expect(searchCalcs('cesantias').any((c) => c.id == 'co-cesantias'), isTrue);
    expect(
      searchCalcs('', country: 'MX').any((c) => c.id == 'co-prima'),
      isFalse,
    );
    expect(
      searchCalcs('', country: 'MX').any((c) => c.id == 'mx-aguinaldo'),
      isTrue,
    );
  });
}
