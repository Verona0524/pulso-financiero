import 'package:material_ui/material_ui.dart';

import '../data/countries.dart';
import '../screens/calculators_screen.dart'
    show ThousandsFormatter, parseMoney, parseRate;
import '../ui/format.dart';
import '../ui/kit.dart';
import '../ui/theme.dart';
import 'catalog.dart';

/// Pantalla genérica: dibuja el formulario de una [Calc] y su resultado.
class CalcPage extends StatefulWidget {
  final Calc calc;

  /// País elegido en el catálogo (define la moneda de las calculadoras
  /// generales).
  final String? country;
  const CalcPage({super.key, required this.calc, this.country});

  @override
  State<CalcPage> createState() => _CalcPageState();
}

class _CalcPageState extends State<CalcPage> {
  late String country;
  final ctrl = <String, TextEditingController>{};
  final choices = <String, int>{};

  Calc get calc => widget.calc;
  bool get local => calc.countries.isNotEmpty;

  @override
  void initState() {
    super.initState();
    country = local ? calc.countries.first : (widget.country ?? 'CO');
    _reset();
  }

  /// Escribe los valores iniciales en los campos.
  void _reset() {
    final scale = local ? 1.0 : (currencyScale[country] ?? 1);
    for (final f in calc.inputs) {
      if (f.kind == Kind.choice) {
        choices[f.id] = f.value.round();
        continue;
      }
      final v = f.kind == Kind.money ? f.value * scale : f.value;
      final text = switch (f.kind) {
        Kind.money => fmtNum(v, dec: v == v.roundToDouble() ? 0 : 2),
        Kind.integer => v.round().toString(),
        _ => _plain(v),
      };
      (ctrl[f.id] ??= TextEditingController()).text = text;
    }
  }

  static String _plain(double v) {
    var s = v.toString();
    if (s.endsWith('.0')) s = s.substring(0, s.length - 2);
    return s.replaceAll('.', ',');
  }

  @override
  void dispose() {
    for (final c in ctrl.values) {
      c.dispose();
    }
    super.dispose();
  }

  Map<String, double> _values() => {
    for (final f in calc.inputs)
      f.id: switch (f.kind) {
        Kind.choice => (choices[f.id] ?? 0).toDouble(),
        Kind.money => parseMoney(ctrl[f.id]!.text) ?? 0,
        _ => parseRate(ctrl[f.id]!.text) ?? 0,
      },
  };

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    final p = context.pal;
    final wide = MediaQuery.sizeOf(context).width >= 800;
    Out out;
    try {
      out = calc.compute(V(_values(), sym: currencySymbol[country] ?? '\$'));
    } catch (_) {
      out = const Out('Resultado', '—', note: 'Revisa los datos.');
    }

    final form = PCard(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 4),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (!local) ...[
            Text('Moneda', style: t.labelMedium),
            const SizedBox(height: 6),
            SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: Row(
                children: [
                  for (final c in countries)
                    Padding(
                      padding: const EdgeInsets.only(right: 6),
                      child: Pill(
                        label: '${c.flag} ${currencyCode[c.code]}',
                        selected: c.code == country,
                        onTap: () => setState(() {
                          country = c.code;
                          _reset();
                        }),
                      ),
                    ),
                ],
              ),
            ),
            const SizedBox(height: 14),
          ],
          for (final f in calc.inputs) _input(f),
        ],
      ),
    );

    final result = PCard(
      padding: const EdgeInsets.all(18),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(out.label.toUpperCase(), style: t.labelSmall),
          const SizedBox(height: 6),
          FittedBox(
            fit: BoxFit.scaleDown,
            alignment: Alignment.centerLeft,
            child: Text(
              out.value,
              style: t.displaySmall?.copyWith(
                color: p.accent,
                fontFeatures: tabular,
              ),
            ),
          ),
          if (out.rows.isNotEmpty) ...[
            const SizedBox(height: 12),
            for (final r in out.rows)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 5),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(child: Text(r.$1, style: t.bodyMedium)),
                    const SizedBox(width: 12),
                    Text(
                      r.$2,
                      style: t.titleSmall?.copyWith(fontFeatures: tabular),
                    ),
                  ],
                ),
              ),
          ],
          if (out.note != null) ...[
            const SizedBox(height: 8),
            Text(out.note!, style: t.bodySmall),
          ],
        ],
      ),
    );

    final notes = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (calc.note != null) ...[
          Text(calc.note!, style: t.bodySmall),
          const SizedBox(height: 8),
        ],
        if (calc.sources.isNotEmpty) ...[
          Text('FUENTES OFICIALES', style: t.labelSmall),
          const SizedBox(height: 6),
          for (final s in calc.sources)
            Padding(
              padding: const EdgeInsets.only(bottom: 6),
              child: SelectableText(
                '${s.name} · ${s.date}\n${s.url}',
                style: t.bodySmall,
              ),
            ),
          const SizedBox(height: 4),
        ],
        Text(
          'Resultado de referencia. No es asesoría financiera ni tributaria.',
          style: t.bodySmall?.copyWith(color: p.faint),
        ),
      ],
    );

    return Scaffold(
      appBar: AppBar(),
      body: ContentWidth(
        max: 980,
        child: ListView(
          padding: const EdgeInsets.fromLTRB(20, 0, 20, 40),
          children: [
            Text(calc.title, style: t.headlineMedium),
            const SizedBox(height: 4),
            Text('${calc.subtitle} · ${calc.cat.label}', style: t.bodySmall),
            const SizedBox(height: 16),
            if (wide)
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(child: form),
                  const SizedBox(width: 16),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [result, const SizedBox(height: 16), notes],
                    ),
                  ),
                ],
              )
            else ...[
              result,
              const SizedBox(height: 16),
              form,
              const SizedBox(height: 16),
              notes,
            ],
          ],
        ),
      ),
    );
  }

  Widget _input(In f) {
    final t = Theme.of(context).textTheme;
    Widget field;
    if (f.kind == Kind.choice) {
      final sel = choices[f.id] ?? 0;
      final short =
          f.options.length <= 3 && f.options.every((o) => o.length <= 14);
      field = short
          ? Segmented(
              labels: f.options,
              index: sel,
              onChanged: (i) => setState(() => choices[f.id] = i),
            )
          : DropdownButtonFormField<int>(
              initialValue: sel,
              isExpanded: true,
              decoration: const InputDecoration(
                isDense: true,
                contentPadding: EdgeInsets.symmetric(
                  horizontal: 14,
                  vertical: 12,
                ),
              ),
              items: [
                for (var i = 0; i < f.options.length; i++)
                  DropdownMenuItem(
                    value: i,
                    child: Text(f.options[i], overflow: TextOverflow.ellipsis),
                  ),
              ],
              onChanged: (i) => setState(() => choices[f.id] = i ?? 0),
            );
    } else {
      final sym = currencySymbol[country] ?? '\$';
      field = TextField(
        controller: ctrl[f.id],
        onChanged: (_) => setState(() {}),
        keyboardType: TextInputType.numberWithOptions(
          decimal: f.kind != Kind.integer,
          signed: f.kind == Kind.percent || f.kind == Kind.number,
        ),
        inputFormatters: f.kind == Kind.money ? [ThousandsFormatter()] : null,
        style: t.titleMedium?.copyWith(fontFeatures: tabular),
        decoration: InputDecoration(
          prefixText: f.kind == Kind.money ? sym : null,
          suffixText: f.suffix,
          isDense: true,
          contentPadding: const EdgeInsets.symmetric(
            horizontal: 14,
            vertical: 14,
          ),
        ),
      );
    }
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(f.label, style: t.labelMedium),
          const SizedBox(height: 6),
          field,
          if (f.help != null) ...[
            const SizedBox(height: 4),
            Text(f.help!, style: t.bodySmall),
          ],
        ],
      ),
    );
  }
}

/// Chip redondeado, compartido con el catálogo.
class Pill extends StatelessWidget {
  final String label;
  final bool selected;
  final VoidCallback onTap;
  const Pill({
    super.key,
    required this.label,
    required this.selected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    final p = context.pal;
    return GestureDetector(
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 160),
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
        decoration: BoxDecoration(
          color: selected ? p.text : p.surface,
          borderRadius: BorderRadius.circular(99),
          border: Border.all(color: selected ? p.text : p.border),
        ),
        child: Text(
          label,
          style: t.labelLarge?.copyWith(color: selected ? p.bg : p.text),
        ),
      ),
    );
  }
}
