import 'dart:math' as math;

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../app_state.dart';
import '../calc/calc_page.dart';
import '../calc/catalog.dart' show Calc, Cat, allCalcs, fold, searchCalcs;
import '../data/countries.dart';
import '../data/periods.dart';
import '../market_state.dart';
import '../models.dart';
import '../ui/format.dart';
import '../ui/kit.dart';
import '../ui/theme.dart';
import '../i18n.dart';

/// Catálogo de calculadoras: destacadas + motor genérico con buscador,
/// filtro por país y categorías.
class CalculatorsScreen extends StatefulWidget {
  final AppState state;
  final MarketState market;
  const CalculatorsScreen({
    super.key,
    required this.state,
    required this.market,
  });

  @override
  State<CalculatorsScreen> createState() => _CalculatorsScreenState();
}

class _CalculatorsScreenState extends State<CalculatorsScreen> {
  final search = TextEditingController();
  String? country;
  Cat? cat;

  @override
  void dispose() {
    search.dispose();
    super.dispose();
  }

  List<(IconData, Color, String, String, Widget Function())> _featured(
    Palette p,
  ) => [
    (
      Icons.savings_rounded,
      p.accent,
      tr('CDT e interés compuesto', 'CDs and compound interest'),
      tr(
        'Cuánto rinde tu dinero, con aportes y retención',
        'How much your money earns, with deposits and withholding',
      ),
      () => CdtCalculator(state: widget.state),
    ),
    (
      Icons.account_balance_rounded,
      p.info,
      tr('Crédito y cuota', 'Loan and payment'),
      tr(
        'Cuota mensual, intereses y tabla de pagos',
        'Monthly payment, interest and schedule',
      ),
      () => const LoanCalculator(),
    ),
    (
      Icons.currency_exchange_rounded,
      p.warn,
      tr('Conversor de divisas', 'Currency converter'),
      tr(
        'Con las tasas en vivo de la pestaña Mercados',
        'With live rates from the Markets tab',
      ),
      () => FxCalculator(market: widget.market),
    ),
    (
      Icons.trending_up_rounded,
      p.down,
      tr('Inflación y poder adquisitivo', 'Inflation and purchasing power'),
      tr(
        'Cuánto vale hoy un monto del pasado',
        'What a past amount is worth today',
      ),
      () => InflationCalculator(state: widget.state),
    ),
    (
      Icons.percent_rounded,
      p.accent,
      tr('Conversor de tasas', 'Rate converter'),
      tr(
        'E.A., nominal mes vencido y mensual',
        'Effective annual, nominal and monthly',
      ),
      () => const RateConverter(),
    ),
    (
      Icons.flag_rounded,
      p.info,
      tr('Meta de ahorro', 'Savings goal'),
      tr(
        'Cuánto ahorrar cada mes para llegar a tu meta',
        'How much to save each month to reach your goal',
      ),
      () => const SavingsGoalCalculator(),
    ),
  ];

  void _open(Widget page) =>
      Navigator.of(context).push(MaterialPageRoute(builder: (_) => page));

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    final p = context.pal;
    final wide = MediaQuery.sizeOf(context).width >= 700;
    final q = search.text.trim();
    final featured = [
      for (final f in _featured(p))
        if (q.isEmpty || fold('${f.$3} ${f.$4}').contains(fold(q))) f,
    ];
    final results = searchCalcs(q, country: country, cat: cat);
    final total = allCalcs.length + 6;
    final showFeatured = cat == null && featured.isNotEmpty;

    // Agrupa por categoría, en el orden del enum.
    // Con búsqueda, una sola lista por relevancia.
    final groups = <String, List<Calc>>{};
    if (q.isNotEmpty) {
      if (results.isNotEmpty) groups[tr('Resultados', 'Results')] = results;
    } else {
      for (final c in Cat.values) {
        final l = results.where((r) => r.cat == c).toList();
        if (l.isNotEmpty) groups[c.label] = l;
      }
    }
    final perCat = {
      for (final c in Cat.values)
        c: searchCalcs('', country: country, cat: c).length,
    };

    final items = <Widget>[
      Padding(
        padding: const EdgeInsets.fromLTRB(4, 0, 4, 12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(tr('Calculadoras', 'Calculators'), style: t.headlineLarge),
            const SizedBox(height: 4),
            Text(
              tr(
                '$total calculadoras financieras para 7 países',
                '$total financial calculators for 7 countries',
              ),
              style: t.bodySmall,
            ),
          ],
        ),
      ),
      TextField(
        controller: search,
        onChanged: (_) => setState(() {}),
        decoration: InputDecoration(
          hintText: tr(
            'Buscar: hipoteca, CDT, prima, ISR, IVA…',
            'Search: mortgage, CD, bonus, tax, VAT…',
          ),
          prefixIcon: const Icon(Icons.search_rounded),
          suffixIcon: q.isEmpty
              ? null
              : IconButton(
                  icon: const Icon(Icons.close_rounded),
                  onPressed: () => setState(search.clear),
                ),
          isDense: true,
        ),
      ),
      const SizedBox(height: 12),
      SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        child: Row(
          children: [
            Padding(
              padding: const EdgeInsets.only(right: 6),
              child: Pill(
                label: tr('Todos los países', 'All countries'),
                selected: country == null,
                onTap: () => setState(() => country = null),
              ),
            ),
            for (final c in countries)
              Padding(
                padding: const EdgeInsets.only(right: 6),
                child: Pill(
                  label: '${c.flag} ${c.name}',
                  selected: country == c.code,
                  onTap: () => setState(() => country = c.code),
                ),
              ),
          ],
        ),
      ),
      const SizedBox(height: 8),
      SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        child: Row(
          children: [
            Padding(
              padding: const EdgeInsets.only(right: 6),
              child: Pill(
                label: tr('Todas', 'All'),
                selected: cat == null,
                onTap: () => setState(() => cat = null),
              ),
            ),
            for (final c in Cat.values)
              if (perCat[c]! > 0)
                Padding(
                  padding: const EdgeInsets.only(right: 6),
                  child: Pill(
                    label: '${c.label} · ${perCat[c]}',
                    selected: cat == c,
                    onTap: () => setState(() => cat = cat == c ? null : c),
                  ),
                ),
          ],
        ),
      ),
      const SizedBox(height: 16),
      if (showFeatured) ...[
        _sectionTitle(t, tr('Destacadas', 'Featured')),
        GridView.count(
          crossAxisCount: wide ? 3 : 2,
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          mainAxisSpacing: 12,
          crossAxisSpacing: 12,
          childAspectRatio: wide ? 1.7 : 1.15,
          children: [
            for (final it in featured)
              PCard(
                padding: const EdgeInsets.all(14),
                onTap: () => _open(it.$5()),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Container(
                      width: 38,
                      height: 38,
                      decoration: BoxDecoration(
                        color: it.$2.withValues(alpha: 0.14),
                        borderRadius: BorderRadius.circular(11),
                      ),
                      child: Icon(it.$1, color: it.$2, size: 20),
                    ),
                    const Spacer(),
                    Text(it.$3, style: t.titleSmall, maxLines: 2),
                    const SizedBox(height: 2),
                    Text(
                      it.$4,
                      style: t.bodySmall,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ],
                ),
              ),
          ],
        ),
        const SizedBox(height: 20),
      ],
      if (results.isEmpty && featured.isEmpty)
        Padding(
          padding: const EdgeInsets.symmetric(vertical: 40),
          child: Text(
            tr(
              'No hay calculadoras para "$q". Prueba con otra palabra.',
              'No calculators for "$q". Try another word.',
            ),
            style: t.bodyMedium,
            textAlign: TextAlign.center,
          ),
        ),
      for (final g in groups.entries) ...[
        _sectionTitle(t, '${g.key} · ${g.value.length}'),
        PCard(
          padding: EdgeInsets.zero,
          child: Column(
            children: [
              for (var i = 0; i < g.value.length; i++) ...[
                if (i > 0) Divider(height: 1, color: p.border),
                _row(t, p, g.value[i]),
              ],
            ],
          ),
        ),
        const SizedBox(height: 20),
      ],
      Text(
        tr(
          'Resultados de referencia. No son asesoría financiera: confirma '
              'las condiciones exactas con tu banco o tu contador.',
          'Reference results. Not financial advice: confirm the exact '
              'terms with your bank or accountant.',
        ),
        style: t.bodySmall?.copyWith(color: p.faint),
        textAlign: TextAlign.center,
      ),
    ];

    return Scaffold(
      body: SafeArea(
        bottom: false,
        child: ContentWidth(
          max: 900,
          child: ListView.builder(
            padding: const EdgeInsets.fromLTRB(16, 16, 16, 32),
            itemCount: items.length,
            itemBuilder: (_, i) => items[i],
          ),
        ),
      ),
    );
  }

  Widget _sectionTitle(TextTheme t, String s) => Padding(
    padding: const EdgeInsets.fromLTRB(4, 0, 4, 10),
    child: Text(s.toUpperCase(), style: t.labelSmall),
  );

  Widget _row(TextTheme t, Palette p, Calc c) {
    final flags = [
      for (final k in c.countries)
        countries.firstWhere((x) => x.code == k).flag,
    ].join(' ');
    return InkWell(
      onTap: () => _open(CalcPage(calc: c, country: country)),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
        child: Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    flags.isEmpty ? c.title : '$flags  ${c.title}',
                    style: t.titleSmall,
                  ),
                  const SizedBox(height: 2),
                  Text(
                    c.subtitle,
                    style: t.bodySmall,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                  ),
                ],
              ),
            ),
            Icon(Icons.chevron_right_rounded, color: p.faint),
          ],
        ),
      ),
    );
  }
}

// ───────────────────────── Fórmulas ─────────────────────────

/// Tasa mensual efectiva a partir de una tasa efectiva anual (en %).
double monthlyFromEa(double ea) => math.pow(1 + ea / 100, 1 / 12) - 1;

/// Cuota fija mensual (sistema francés).
double loanPayment(double amount, double ea, int months) {
  final i = monthlyFromEa(ea);
  if (months <= 0) return 0;
  if (i == 0) return amount / months;
  return amount * i / (1 - math.pow(1 + i, -months));
}

/// Valor final de una inversión con aportes mensuales al final de cada mes.
double futureValue(double initial, double monthly, double ea, int months) {
  final i = monthlyFromEa(ea);
  final g = math.pow(1 + i, months).toDouble();
  final contrib = i == 0 ? monthly * months : monthly * (g - 1) / i;
  return initial * g + contrib;
}

/// Aporte mensual necesario para llegar a [goal].
double monthlyForGoal(double goal, double initial, double ea, int months) {
  final i = monthlyFromEa(ea);
  if (months <= 0) return 0;
  final g = math.pow(1 + i, months).toDouble();
  final rest = goal - initial * g;
  if (rest <= 0) return 0;
  return i == 0 ? rest / months : rest * i / (g - 1);
}

/// Lee números escritos en formato colombiano (1.000.000,5).
double? parseMoney(String s) {
  final clean = s.replaceAll(RegExp(r'[^0-9,]'), '').replaceAll(',', '.');
  return double.tryParse(clean);
}

double? parseRate(String s) => double.tryParse(
  s.replaceAll(' ', '').replaceAll('%', '').replaceAll(',', '.'),
);

String money(double v, {String symbol = '\$'}) =>
    '$symbol${fmtNum(v, dec: v.abs() >= 100 ? 0 : 2)}';

// ───────────────────────── Componentes ─────────────────────────

/// Pone puntos de miles mientras se escribe (1.000.000).
class ThousandsFormatter extends TextInputFormatter {
  @override
  TextEditingValue formatEditUpdate(
    TextEditingValue oldValue,
    TextEditingValue newValue,
  ) {
    var raw = newValue.text.replaceAll(RegExp(r'[^0-9,]'), '');
    final parts = raw.split(',');
    var intPart = parts.first.replaceFirst(RegExp(r'^0+(?=\d)'), '');
    intPart = intPart.replaceAllMapped(
      RegExp(r'(\d)(?=(\d{3})+$)'),
      (m) => '${m[1]}.',
    );
    raw = parts.length > 1
        ? '$intPart,${parts.sublist(1).join().substring(0, math.min(2, parts.sublist(1).join().length))}'
        : intPart;
    return TextEditingValue(
      text: raw,
      selection: TextSelection.collapsed(offset: raw.length),
    );
  }
}

class _Field extends StatelessWidget {
  final String label;
  final TextEditingController controller;
  final bool isMoney;
  final String? suffix;
  final String? prefix;
  final ValueChanged<String> onChanged;
  const _Field({
    required this.label,
    required this.controller,
    required this.onChanged,
    this.isMoney = false,
    this.suffix,
    this.prefix,
  });

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(label, style: t.labelMedium),
          const SizedBox(height: 6),
          TextField(
            controller: controller,
            onChanged: onChanged,
            keyboardType: const TextInputType.numberWithOptions(decimal: true),
            inputFormatters: isMoney ? [ThousandsFormatter()] : null,
            style: t.titleMedium?.copyWith(fontFeatures: tabular),
            decoration: InputDecoration(
              prefixText: prefix,
              suffixText: suffix,
              isDense: true,
              contentPadding: const EdgeInsets.symmetric(
                horizontal: 14,
                vertical: 14,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// Resultado grande y filas de detalle.
class _Result extends StatelessWidget {
  final String label;
  final String value;
  final List<(String, String)> rows;
  final String? note;
  const _Result({
    required this.label,
    required this.value,
    this.rows = const [],
    this.note,
  });

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    final p = context.pal;
    return PCard(
      padding: const EdgeInsets.all(18),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(label.toUpperCase(), style: t.labelSmall),
          const SizedBox(height: 6),
          FittedBox(
            fit: BoxFit.scaleDown,
            alignment: Alignment.centerLeft,
            child: Text(
              value,
              style: t.displaySmall?.copyWith(
                color: p.accent,
                fontFeatures: tabular,
              ),
            ),
          ),
          if (rows.isNotEmpty) ...[
            const SizedBox(height: 12),
            for (final r in rows)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 5),
                child: Row(
                  children: [
                    Expanded(child: Text(r.$1, style: t.bodyMedium)),
                    Text(
                      r.$2,
                      style: t.titleSmall?.copyWith(fontFeatures: tabular),
                    ),
                  ],
                ),
              ),
          ],
          if (note != null) ...[
            const SizedBox(height: 8),
            Text(note!, style: t.bodySmall),
          ],
        ],
      ),
    );
  }
}

class _CalcPage extends StatelessWidget {
  final String title;
  final String subtitle;
  final List<Widget> inputs;
  final List<Widget> results;
  const _CalcPage({
    required this.title,
    required this.subtitle,
    required this.inputs,
    required this.results,
  });

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    final wide = MediaQuery.sizeOf(context).width >= 800;
    final form = PCard(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 4),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: inputs,
      ),
    );
    final out = Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (final r in results) ...[r, const SizedBox(height: 12)],
      ],
    );
    return Scaffold(
      appBar: AppBar(),
      body: ContentWidth(
        max: 980,
        child: ListView(
          padding: const EdgeInsets.fromLTRB(20, 0, 20, 40),
          children: [
            Text(title, style: t.headlineMedium),
            const SizedBox(height: 4),
            Text(subtitle, style: t.bodySmall),
            const SizedBox(height: 16),
            if (wide)
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(child: form),
                  const SizedBox(width: 16),
                  Expanded(child: out),
                ],
              )
            else ...[
              form,
              const SizedBox(height: 16),
              out,
            ],
          ],
        ),
      ),
    );
  }
}

TextEditingController _c(String v) => TextEditingController(text: v);

// ───────────────────────── CDT ─────────────────────────

class CdtCalculator extends StatefulWidget {
  final AppState state;
  const CdtCalculator({super.key, required this.state});
  @override
  State<CdtCalculator> createState() => _CdtCalculatorState();
}

class _CdtCalculatorState extends State<CdtCalculator> {
  final capital = _c('10.000.000');
  final rate = _c('9,5');
  final months = _c('12');
  final monthly = _c('0');
  bool retention = true;

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    final p = context.pal;
    final c = parseMoney(capital.text) ?? 0;
    final ea = parseRate(rate.text) ?? 0;
    final n = int.tryParse(months.text.trim()) ?? 0;
    final a = parseMoney(monthly.text) ?? 0;
    final fv = futureValue(c, a, ea, n);
    final invested = c + a * n;
    final interest = fv - invested;
    final tax = retention && interest > 0 ? interest * 0.04 : 0.0;
    final net = fv - tax;
    final infl = widget.state.data['CO']?.lastYoY;
    final real = infl == null
        ? null
        : ((1 + ea / 100) / (1 + infl.value / 100) - 1) * 100;
    void upd(String _) => setState(() {});

    return _CalcPage(
      title: tr('CDT e interés compuesto', 'CDs and compound interest'),
      subtitle:
          'La tasa es efectiva anual (E.A.), como la anuncian los bancos.',
      inputs: [
        _Field(
          label: 'Monto inicial',
          controller: capital,
          isMoney: true,
          prefix: '\$ ',
          onChanged: upd,
        ),
        _Field(
          label: 'Tasa efectiva anual',
          controller: rate,
          suffix: '% E.A.',
          onChanged: upd,
        ),
        _Field(
          label: 'Plazo',
          controller: months,
          suffix: 'meses',
          onChanged: upd,
        ),
        _Field(
          label: 'Aporte mensual (opcional)',
          controller: monthly,
          isMoney: true,
          prefix: '\$ ',
          onChanged: upd,
        ),
        SwitchListTile(
          contentPadding: EdgeInsets.zero,
          value: retention,
          activeThumbColor: Colors.white,
          activeTrackColor: p.accent,
          onChanged: (v) => setState(() => retention = v),
          title: Text('Descontar retención en la fuente', style: t.bodyMedium),
          subtitle: Text(
            '4% sobre los intereses (Colombia)',
            style: t.bodySmall,
          ),
        ),
      ],
      results: [
        _Result(
          label: 'Recibes al final',
          value: money(net),
          rows: [
            ('Total invertido', money(invested)),
            ('Intereses ganados', money(interest)),
            if (retention) ('Retención (4%)', '-${money(tax)}'),
            ('Tasa mensual equivalente', fmtPct(monthlyFromEa(ea) * 100)),
          ],
        ),
        if (real != null)
          _Result(
            label: 'Rentabilidad real',
            value: fmtPct(real),
            note:
                'Tu tasa descontando la inflación anual de Colombia '
                '(${fmtPct(infl!.value)}, ${monthName(infl.date).toLowerCase()}). '
                '${real >= 0 ? 'Le ganas a la inflación.' : 'La inflación se come tu rendimiento.'}',
          ),
      ],
    );
  }
}

// ───────────────────────── Crédito ─────────────────────────

class LoanCalculator extends StatefulWidget {
  const LoanCalculator({super.key});
  @override
  State<LoanCalculator> createState() => _LoanCalculatorState();
}

class _LoanCalculatorState extends State<LoanCalculator> {
  final amount = _c('50.000.000');
  final rate = _c('18');
  final months = _c('60');
  bool showTable = false;

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    final p = context.pal;
    final a = parseMoney(amount.text) ?? 0;
    final ea = parseRate(rate.text) ?? 0;
    final n = (int.tryParse(months.text.trim()) ?? 0).clamp(0, 600);
    final pay = loanPayment(a, ea, n);
    final total = pay * n;
    final i = monthlyFromEa(ea);
    void upd(String _) => setState(() {});

    final rows = <(int, double, double, double)>[];
    var bal = a;
    for (var k = 1; k <= n; k++) {
      final int_ = bal * i;
      final cap = pay - int_;
      bal = math.max(0, bal - cap);
      rows.add((k, int_, cap, bal));
    }

    return _CalcPage(
      title: tr('Crédito y cuota', 'Loan and payment'),
      subtitle:
          'Cuota fija mensual (sistema francés). Sin seguros ni comisiones.',
      inputs: [
        _Field(
          label: 'Monto del crédito',
          controller: amount,
          isMoney: true,
          prefix: '\$ ',
          onChanged: upd,
        ),
        _Field(
          label: 'Tasa efectiva anual',
          controller: rate,
          suffix: '% E.A.',
          onChanged: upd,
        ),
        _Field(
          label: 'Plazo',
          controller: months,
          suffix: 'meses',
          onChanged: upd,
        ),
      ],
      results: [
        _Result(
          label: 'Cuota mensual',
          value: money(pay),
          rows: [
            ('Total a pagar', money(total)),
            ('Total intereses', money(total - a)),
            ('Tasa mes vencido', fmtPct(i * 100)),
          ],
        ),
        PCard(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Expanded(child: Text('Tabla de pagos', style: t.titleSmall)),
                  TextButton(
                    onPressed: () => setState(() => showTable = !showTable),
                    child: Text(showTable ? 'Ocultar' : 'Ver todo'),
                  ),
                ],
              ),
              const SizedBox(height: 6),
              _AmRow('Mes', 'Interés', 'Capital', 'Saldo', header: true),
              for (final r in rows.take(showTable ? rows.length : 6))
                _AmRow(
                  '${r.$1}',
                  fmtNum(r.$2, dec: 0),
                  fmtNum(r.$3, dec: 0),
                  fmtNum(r.$4, dec: 0),
                ),
              if (!showTable && rows.length > 6)
                Padding(
                  padding: const EdgeInsets.only(top: 6),
                  child: Text(
                    '… ${rows.length - 6} meses más',
                    style: t.bodySmall?.copyWith(color: p.faint),
                  ),
                ),
            ],
          ),
        ),
      ],
    );
  }
}

class _AmRow extends StatelessWidget {
  final String a, b, c, d;
  final bool header;
  const _AmRow(this.a, this.b, this.c, this.d, {this.header = false});
  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    final p = context.pal;
    final st = header
        ? t.labelSmall
        : t.bodySmall?.copyWith(color: p.text, fontFeatures: tabular);
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 6),
      decoration: BoxDecoration(
        border: header ? null : Border(top: BorderSide(color: p.border)),
      ),
      child: Row(
        children: [
          SizedBox(width: 36, child: Text(a, style: st)),
          for (final x in [b, c, d])
            Expanded(
              child: Text(x, style: st, textAlign: TextAlign.right),
            ),
        ],
      ),
    );
  }
}

// ───────────────────────── Divisas ─────────────────────────

const currencyNames = {
  'USD': 'Dólar estadounidense',
  'COP': 'Peso colombiano',
  'EUR': 'Euro',
  'MXN': 'Peso mexicano',
  'BRL': 'Real brasileño',
  'CLP': 'Peso chileno',
  'PEN': 'Sol peruano',
  'ARS': 'Peso argentino',
  'GBP': 'Libra esterlina',
  'JPY': 'Yen japonés',
  'CHF': 'Franco suizo',
  'CAD': 'Dólar canadiense',
  'AUD': 'Dólar australiano',
  'CNY': 'Yuan chino',
};

class FxCalculator extends StatefulWidget {
  final MarketState market;
  const FxCalculator({super.key, required this.market});
  @override
  State<FxCalculator> createState() => _FxCalculatorState();
}

class _FxCalculatorState extends State<FxCalculator> {
  final amount = _c('100');
  String from = 'USD';
  String to = 'COP';

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: widget.market,
      builder: (context, _) {
        final t = Theme.of(context).textTheme;
        final p = context.pal;
        final rates = {'USD': 1.0, ...widget.market.fxRates};
        final codes = currencyNames.keys
            .where((c) => rates[c] != null && rates[c]! > 0)
            .toList();
        final a = parseMoney(amount.text) ?? 0;
        final rFrom = rates[from];
        final rTo = rates[to];
        final ok = rFrom != null && rTo != null && rFrom > 0;
        final unit = ok ? rTo / rFrom : 0.0;
        final result = a * unit;

        Widget picker(String value, ValueChanged<String> onChanged) =>
            DropdownButtonFormField<String>(
              initialValue: codes.contains(value) ? value : null,
              isExpanded: true,
              decoration: const InputDecoration(
                isDense: true,
                contentPadding: EdgeInsets.symmetric(
                  horizontal: 14,
                  vertical: 12,
                ),
              ),
              items: [
                for (final c in codes)
                  DropdownMenuItem(
                    value: c,
                    child: Text(
                      '$c · ${currencyNames[c]}',
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
              ],
              onChanged: (v) => v == null ? null : onChanged(v),
            );

        return _CalcPage(
          title: tr('Conversor de divisas', 'Currency converter'),
          subtitle: 'Usa las tasas en vivo que se actualizan cada 10 segundos.',
          inputs: [
            _Field(
              label: 'Monto',
              controller: amount,
              isMoney: true,
              onChanged: (_) => setState(() {}),
            ),
            Text('De', style: t.labelMedium),
            const SizedBox(height: 6),
            picker(from, (v) => setState(() => from = v)),
            Center(
              child: IconButton(
                tooltip: 'Invertir',
                onPressed: () => setState(() {
                  final x = from;
                  from = to;
                  to = x;
                }),
                icon: Icon(Icons.swap_vert_rounded, color: p.accent),
              ),
            ),
            Text('A', style: t.labelMedium),
            const SizedBox(height: 6),
            picker(to, (v) => setState(() => to = v)),
            const SizedBox(height: 16),
          ],
          results: [
            if (!ok)
              _Result(
                label: 'Resultado',
                value: '—',
                note: codes.length <= 1
                    ? 'Cargando tasas en vivo… revisa tu conexión.'
                    : 'Elige las dos monedas.',
              )
            else
              _Result(
                label: 'Equivale a',
                value:
                    '${fmtNum(result, dec: result.abs() >= 100 ? 0 : 2)} $to',
                rows: [
                  ('1 $from', '${fmtPrice(unit)} $to'),
                  ('1 $to', '${fmtPrice(1 / unit)} $from'),
                ],
                note:
                    'Tasa de mercado (Coinbase). Tu banco o casa de cambio '
                    'aplica su propio margen.',
              ),
          ],
        );
      },
    );
  }
}

// ───────────────────────── Inflación ─────────────────────────

class InflationCalculator extends StatefulWidget {
  final AppState state;
  const InflationCalculator({super.key, required this.state});
  @override
  State<InflationCalculator> createState() => _InflationCalculatorState();
}

class _InflationCalculatorState extends State<InflationCalculator> {
  final amount = _c('1.000.000');
  String country = 'CO';
  DateTime? start;

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    final s = widget.state.data[country];
    final mom = s?.inflationMoM ?? const <Observation>[];
    final months = [for (final o in mom) monthKey(o.date)];
    final a = parseMoney(amount.text) ?? 0;
    DateTime? from = start;
    if (months.length >= 2) {
      final def = months[math.max(0, months.length - 61)];
      if (from == null || !months.contains(from) || from == months.last) {
        from = def;
      }
    }
    double? factor;
    if (from != null) {
      var f = 1.0;
      for (final o in mom) {
        if (o.date.isAfter(from)) f *= 1 + o.value / 100;
      }
      factor = f;
    }
    final end = months.isEmpty ? null : months.last;

    return _CalcPage(
      title: tr(
        'Inflación y poder adquisitivo',
        'Inflation and purchasing power',
      ),
      subtitle: 'Con los datos oficiales de inflación que ya tiene la app.',
      inputs: [
        Text('País', style: t.labelMedium),
        const SizedBox(height: 6),
        DropdownButtonFormField<String>(
          initialValue: country,
          isExpanded: true,
          decoration: const InputDecoration(
            isDense: true,
            contentPadding: EdgeInsets.symmetric(horizontal: 14, vertical: 12),
          ),
          items: [
            for (final c in countries)
              DropdownMenuItem(value: c.code, child: Text(c.name)),
          ],
          onChanged: (v) => setState(() {
            country = v ?? country;
            start = null;
          }),
        ),
        const SizedBox(height: 12),
        _Field(
          label: 'Monto',
          controller: amount,
          isMoney: true,
          prefix: '\$ ',
          onChanged: (_) => setState(() {}),
        ),
        Text('Desde', style: t.labelMedium),
        const SizedBox(height: 6),
        if (months.length >= 2)
          DropdownButtonFormField<DateTime>(
            key: ValueKey(country),
            initialValue: from,
            isExpanded: true,
            menuMaxHeight: 360,
            decoration: const InputDecoration(
              isDense: true,
              contentPadding: EdgeInsets.symmetric(
                horizontal: 14,
                vertical: 12,
              ),
            ),
            items: [
              for (final m in months.reversed.skip(1))
                DropdownMenuItem(value: m, child: Text(cap(monthName(m)))),
            ],
            onChanged: (v) => setState(() => start = v),
          )
        else
          Text('Sin datos de inflación para este país.', style: t.bodySmall),
        const SizedBox(height: 16),
      ],
      results: [
        if (factor != null && end != null) ...[
          _Result(
            label: 'Equivale hoy a',
            value: money(a * factor),
            rows: [
              ('Inflación acumulada', fmtPct((factor - 1) * 100)),
              ('Poder de compra perdido', fmtPct((1 - 1 / factor) * 100)),
            ],
            note:
                '${money(a)} de ${monthName(from!).toLowerCase()} compran lo mismo '
                'que ${money(a * factor)} en ${monthName(end).toLowerCase()}. '
                'Dicho al revés: hoy ${money(a)} solo compran lo que '
                '${money(a / factor)} compraban entonces.',
          ),
        ],
      ],
    );
  }
}

// ───────────────────────── Tasas ─────────────────────────

class RateConverter extends StatefulWidget {
  const RateConverter({super.key});
  @override
  State<RateConverter> createState() => _RateConverterState();
}

class _RateConverterState extends State<RateConverter> {
  final rate = _c('12');
  int kind = 0; // 0 E.A., 1 N.A.M.V., 2 mensual

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    final r = (parseRate(rate.text) ?? 0) / 100;
    final double monthly = switch (kind) {
      0 => math.pow(1 + r, 1 / 12) - 1,
      1 => r / 12,
      _ => r,
    };
    final ea = math.pow(1 + monthly, 12) - 1;
    final daily = math.pow(1 + ea, 1 / 365) - 1;
    final quarterly = math.pow(1 + monthly, 3) - 1;

    return _CalcPage(
      title: tr('Conversor de tasas', 'Rate converter'),
      subtitle:
          'Convierte entre tasa efectiva anual, nominal anual mes vencido '
          'y tasa mensual.',
      inputs: [
        Text('Tengo una tasa…', style: t.labelMedium),
        const SizedBox(height: 6),
        Segmented(
          labels: const ['E.A.', 'N.A.M.V.', 'Mensual'],
          index: kind,
          onChanged: (i) => setState(() => kind = i),
        ),
        const SizedBox(height: 12),
        _Field(
          label: 'Valor de la tasa',
          controller: rate,
          suffix: '%',
          onChanged: (_) => setState(() {}),
        ),
      ],
      results: [
        _Result(
          label: 'Efectiva anual (E.A.)',
          value: fmtPct(ea * 100),
          rows: [
            ('Nominal anual mes vencido', fmtPct(monthly * 12 * 100)),
            ('Mensual efectiva', fmtPct(monthly * 100)),
            ('Trimestral efectiva', fmtPct(quarterly * 100)),
            (
              'Diaria efectiva',
              '${(daily * 100).toStringAsFixed(4).replaceAll('.', ',')}%',
            ),
          ],
          note:
              'Los bancos en Colombia anuncian el ahorro y los CDT en E.A., y '
              'las tarjetas de crédito en E.A. y mensual vencida.',
        ),
      ],
    );
  }
}

// ───────────────────────── Meta de ahorro ─────────────────────────

class SavingsGoalCalculator extends StatefulWidget {
  const SavingsGoalCalculator({super.key});
  @override
  State<SavingsGoalCalculator> createState() => _SavingsGoalCalculatorState();
}

class _SavingsGoalCalculatorState extends State<SavingsGoalCalculator> {
  final goal = _c('20.000.000');
  final initial = _c('2.000.000');
  final rate = _c('9');
  final months = _c('24');

  @override
  Widget build(BuildContext context) {
    final g = parseMoney(goal.text) ?? 0;
    final i0 = parseMoney(initial.text) ?? 0;
    final ea = parseRate(rate.text) ?? 0;
    final n = int.tryParse(months.text.trim()) ?? 0;
    final pm = monthlyForGoal(g, i0, ea, n);
    final put = i0 + pm * n;
    void upd(String _) => setState(() {});

    return _CalcPage(
      title: tr('Meta de ahorro', 'Savings goal'),
      subtitle:
          'Cuánto ahorrar cada mes en una cuenta o fondo que paga interés.',
      inputs: [
        _Field(
          label: 'Meta',
          controller: goal,
          isMoney: true,
          prefix: '\$ ',
          onChanged: upd,
        ),
        _Field(
          label: 'Ya tengo ahorrado',
          controller: initial,
          isMoney: true,
          prefix: '\$ ',
          onChanged: upd,
        ),
        _Field(
          label: 'Rentabilidad',
          controller: rate,
          suffix: '% E.A.',
          onChanged: upd,
        ),
        _Field(
          label: 'Plazo',
          controller: months,
          suffix: 'meses',
          onChanged: upd,
        ),
      ],
      results: [
        _Result(
          label: 'Ahorra cada mes',
          value: money(pm),
          rows: [
            ('Pondrás de tu bolsillo', money(put)),
            ('Intereses que ganarás', money(math.max(0, g - put))),
          ],
          note: pm == 0 && n > 0
              ? 'Con lo que ya tienes y los intereses llegas a la meta sin aportes.'
              : null,
        ),
      ],
    );
  }
}
