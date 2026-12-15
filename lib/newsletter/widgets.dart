import 'package:material_ui/material_ui.dart';

import '../ui/format.dart';
import '../ui/kit.dart';
import '../ui/theme.dart';
import 'legal.dart';
import 'models.dart';

/// Texto con **negrillas** marcadas como en Markdown.
class BoldText extends StatelessWidget {
  final String text;
  final TextStyle? style;
  const BoldText(this.text, {super.key, this.style});

  @override
  Widget build(BuildContext context) {
    final base = style ?? Theme.of(context).textTheme.bodyMedium;
    final parts = text.split('**');
    return Text.rich(
      TextSpan(
        style: base,
        children: [
          for (var i = 0; i < parts.length; i++)
            TextSpan(
              text: parts[i],
              style: i.isOdd
                  ? const TextStyle(fontWeight: FontWeight.w700)
                  : null,
            ),
        ],
      ),
    );
  }
}

/// La advertencia legal fija, tal como está en `conocimiento/advertencia.md`.
class AdvertenciaCard extends StatelessWidget {
  const AdvertenciaCard({super.key});

  @override
  Widget build(BuildContext context) {
    final p = context.pal;
    final t = Theme.of(context).textTheme;
    return Container(
      padding: const EdgeInsets.fromLTRB(16, 14, 16, 14),
      decoration: BoxDecoration(
        color: p.warn.withValues(alpha: 0.10),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: p.warn.withValues(alpha: 0.35)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(advertenciaTitulo, style: t.titleMedium),
          for (final par in advertenciaParrafos) ...[
            const SizedBox(height: 8),
            BoldText(par, style: t.bodySmall?.copyWith(color: p.text)),
          ],
          const SizedBox(height: 10),
          Text(notaNoAsesoria, style: t.bodySmall),
        ],
      ),
    );
  }
}

/// Color de cada etiqueta: verde subvalorada, gris precio justo, rojo
/// sobrevalorada.
Color etiquetaColor(BuildContext context, Etiqueta? e) {
  final p = context.pal;
  return switch (e) {
    Etiqueta.subvalorada => p.up,
    Etiqueta.sobrevalorada => p.down,
    _ => p.muted,
  };
}

class EtiquetaChip extends StatelessWidget {
  final Etiqueta? etiqueta;
  final bool large;
  const EtiquetaChip(this.etiqueta, {super.key, this.large = false});

  @override
  Widget build(BuildContext context) {
    final c = etiquetaColor(context, etiqueta);
    return Container(
      padding: EdgeInsets.symmetric(
        horizontal: large ? 12 : 8,
        vertical: large ? 5 : 3,
      ),
      decoration: BoxDecoration(
        color: c.withValues(alpha: 0.15),
        borderRadius: BorderRadius.circular(99),
        border: Border.all(color: c.withValues(alpha: 0.4)),
      ),
      child: Text(
        (etiqueta?.label ?? 'Sin etiqueta').toUpperCase(),
        style: TextStyle(
          fontFamily: 'Inter',
          fontSize: large ? 12 : 10,
          fontWeight: FontWeight.w700,
          letterSpacing: 0.5,
          color: c,
        ),
      ),
    );
  }
}

String fmtMoney(double? v, [String moneda = 'USD']) {
  if (v == null) return '—';
  final s = fmtNum(v, dec: 2);
  return moneda == 'USD' ? '\$$s' : '$s $moneda';
}

String fmtPctN(double? v, {int dec = 1}) =>
    v == null ? '—' : '${fmtNum(v, dec: dec)} %';

String fmtX(double? v) => v == null ? '—' : '${fmtNum(v, dec: 1)}x';

/// Tarjeta de empresa en la portada: ticker, nombre, precio, cambio y
/// etiqueta con color.
class EmpresaCard extends StatelessWidget {
  final Empresa e;
  final VoidCallback? onTap;
  const EmpresaCard(this.e, {super.key, this.onTap});

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    final p = context.pal;
    final c = etiquetaColor(context, e.etiqueta);
    return PCard(
      onTap: onTap,
      padding: const EdgeInsets.fromLTRB(14, 14, 10, 14),
      child: Row(
        children: [
          SymbolBadge(e.ticker, color: c, size: 44),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Wrap(
                  spacing: 8,
                  runSpacing: 4,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    Text(e.ticker, style: t.titleMedium),
                    EtiquetaChip(e.etiqueta),
                  ],
                ),
                const SizedBox(height: 3),
                Text(
                  e.nombre,
                  style: t.bodySmall,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          Column(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Text(
                fmtMoney(e.precio, e.moneda),
                style: t.titleMedium?.copyWith(fontFeatures: tabular),
              ),
              const SizedBox(height: 4),
              ChangePill(e.cambioPct, compact: true),
            ],
          ),
          Icon(Icons.chevron_right_rounded, color: p.faint),
        ],
      ),
    );
  }
}

/// Lista con viñetas.
class Bullets extends StatelessWidget {
  final List<String> items;
  final Color? color;
  final IconData icon;
  const Bullets(this.items, {super.key, this.color, this.icon = Icons.circle});

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    final c = color ?? context.pal.muted;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        for (final s in items)
          Padding(
            padding: const EdgeInsets.only(bottom: 6),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Padding(
                  padding: EdgeInsets.only(
                    top: icon == Icons.circle ? 7 : 2,
                    right: 10,
                  ),
                  child: Icon(
                    icon,
                    size: icon == Icons.circle ? 6 : 16,
                    color: c,
                  ),
                ),
                Expanded(child: BoldText(s, style: t.bodyMedium)),
              ],
            ),
          ),
      ],
    );
  }
}

/// Tabla de dos columnas (etiqueta / valor).
class KeyValueTable extends StatelessWidget {
  final List<(String, String)> rows;
  const KeyValueTable(this.rows, {super.key});

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    final p = context.pal;
    return Column(
      children: [
        for (var i = 0; i < rows.length; i++) ...[
          if (i > 0) Divider(color: p.border, height: 1),
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 9),
            child: Row(
              children: [
                Expanded(child: Text(rows[i].$1, style: t.bodySmall)),
                Text(
                  rows[i].$2,
                  style: t.titleSmall?.copyWith(fontFeatures: tabular),
                ),
              ],
            ),
          ),
        ],
      ],
    );
  }
}
