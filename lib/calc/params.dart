import 'engine.dart';

/// Cifras oficiales por país que usan las calculadoras.
///
/// Cada valor tiene su fuente y su fecha. Revisar cada enero (o cuando la
/// entidad publique un cambio) y actualizar aquí: las calculadoras las leen
/// de este archivo. Última revisión: 15 de diciembre de 2026.

// ───────────────────────── Colombia ─────────────────────────

/// UVT 2026: $52.374 (DIAN, Resolución 000238 del 15-dic-2025).
const coUvt = 52374.0;

/// Salario mínimo 2026: $1.750.905; auxilio de transporte $249.095
/// (Decreto 0159 del 19-feb-2026, transitorio mientras el Consejo de Estado
/// decide la nulidad del Decreto 1470 de 2025).
const coSmmlv = 1750905.0;
const coAuxTransporte = 249095.0;

/// Tabla de retención en la fuente para salarios (art. 383 del Estatuto
/// Tributario), en UVT: (desde, tasa marginal, impuesto fijo en UVT).
const coRetefuenteUvt = <(double, double, double)>[
  (0, 0, 0),
  (95, 0.19, 0),
  (150, 0.28, 10),
  (360, 0.33, 69),
  (640, 0.35, 162),
  (945, 0.37, 268),
  (2300, 0.39, 770),
];

/// Tarifas de renta de personas naturales residentes (art. 241 ET), anuales,
/// en UVT: (desde, tasa marginal, impuesto fijo en UVT).
const coRentaAnualUvt = <(double, double, double)>[
  (0, 0, 0),
  (1090, 0.19, 0),
  (1700, 0.28, 116),
  (4100, 0.33, 788),
  (8670, 0.35, 2296),
  (18970, 0.37, 5901),
  (31000, 0.39, 10352),
];

/// Impuesto con tabla en UVT (desde, tasa, fijo): base y resultado en UVT.
double uvtTable(double baseUvt, List<(double, double, double)> t) {
  var row = t.first;
  for (final r in t) {
    if (baseUvt > r.$1) row = r;
  }
  return (baseUvt - row.$1) * row.$2 + row.$3;
}

/// Retención a rendimientos financieros de CDT: 4 % (Decreto 1625 de 2016;
/// el Consejo de Estado suspendió los arts. 2 a 8 del Decreto 572 de 2025 el
/// 7-may-2026, así que rigen las tarifas anteriores).
const coReteCdt = 0.04;

/// Gravamen a los movimientos financieros: 4 × 1.000 (art. 872 ET).
const coGmf = 0.004;

/// IVA general 19 % (art. 468 ET).
const coIva = 0.19;

/// Recargos de la Ley 2466 de 2025 vigentes desde el 1-jul-2026.
const coRecargoNocturno = 0.35;
const coRecargoDominical = 0.90; // 100 % desde el 1-jul-2027
const coHoraExtraDiurna = 0.25;
const coHoraExtraNocturna = 0.75;
const coHorasSemana = 42.0; // Jornada máxima desde el 15-jul-2026

const coSources = [
  Source(
    'DIAN, Resolución 000238 de 2025 (UVT 2026)',
    '15-dic-2025',
    'https://normograma.dian.gov.co/dian/compilacion/docs/resolucion_dian_0238_2025.htm',
  ),
  Source(
    'MinTrabajo, Decreto 0159 de 2026 (salario mínimo y auxilio de transporte)',
    '19-feb-2026',
    'https://www.mintrabajo.gov.co',
  ),
];
const coSourcesRete = [
  ...coSources,
  Source(
    'Estatuto Tributario, art. 383 (tabla de retención)',
    'Ley 2277 de 2022',
    'https://www.secretariasenado.gov.co/senado/basedoc/estatuto_tributario_pr015.html',
  ),
];
const coSourcesCdt = [
  Source(
    'DIAN, Comunicado 070 de 2026 (suspensión del Decreto 572 de 2025)',
    '8-may-2026',
    'https://www.dian.gov.co/Prensa/Paginas/NG-Comunicado-de-Prensa-070-2026.aspx',
  ),
];
const coSourcesLaboral = [
  ...coSources,
  Source(
    'Ley 2466 de 2025 (reforma laboral: recargos y jornada)',
    '25-jun-2025',
    'https://www.funcionpublica.gov.co/eva/gestornormativo/norma.php?i=260676',
  ),
];

// ───────────────────────── Estados Unidos ─────────────────────────

/// Impuesto federal 2026 (IRS, Rev. Proc. 2025-32): (desde, tasa).
const usBracketsSingle = <(double, double)>[
  (0, 0.10),
  (12400, 0.12),
  (50400, 0.22),
  (105700, 0.24),
  (201775, 0.32),
  (256225, 0.35),
  (640600, 0.37),
];
const usBracketsJoint = <(double, double)>[
  (0, 0.10),
  (24800, 0.12),
  (100800, 0.22),
  (211400, 0.24),
  (403550, 0.32),
  (512450, 0.35),
  (768700, 0.37),
];
const usStdSingle = 16100.0;
const usStdJoint = 32200.0;

/// Seguridad social: 6,2 % hasta US$184.500 en 2026 (SSA); Medicare 1,45 %
/// + 0,9 % adicional por encima de US$200.000 (soltero).
const usSsWageBase = 184500.0;
const usSsRate = 0.062;
const usMedicare = 0.0145;
const usMedicareExtra = 0.009;
const usMedicareThreshold = 200000.0;

/// Límites de aportes 2026 (IRS, 13-nov-2025).
const us401kLimit = 24500.0;

/// Ganancias de capital a largo plazo 2026 (Rev. Proc. 2025-32): tasa 0 %
/// hasta, 15 % hasta; luego 20 %.
const usLtcgSingle = (49450.0, 545500.0);
const usLtcgJoint = (98900.0, 613700.0);
const usIraLimit = 7500.0;

const usSources = [
  Source(
    'IRS, Rev. Proc. 2025-32 (tabla 2026 y deducción estándar)',
    '9-oct-2025',
    'https://www.irs.gov/newsroom/irs-releases-tax-inflation-adjustments-for-tax-year-2026-including-amendments-from-the-one-big-beautiful-bill',
  ),
  Source(
    'SSA, base salarial de Social Security 2026',
    'oct-2025',
    'https://www.ssa.gov/oact/COLA/cbb.html',
  ),
];
const usSourcesRetiro = [
  Source(
    'IRS, límites 401(k) e IRA 2026',
    '13-nov-2025',
    'https://www.irs.gov/newsroom/401k-limit-increases-to-24500-for-2026-ira-limit-increases-to-7500',
  ),
];

// ───────────────────────── México ─────────────────────────

/// Tarifa mensual ISR 2026 (art. 96 LISR, Anexo 8 RMF 2026, DOF 28-dic-2025):
/// (límite inferior, cuota fija, % sobre excedente).
const mxIsrMensual = <(double, double, double)>[
  (0.01, 0, 0.0192),
  (844.60, 16.22, 0.0640),
  (7168.52, 420.95, 0.1088),
  (12598.03, 1011.68, 0.16),
  (14644.65, 1339.14, 0.1792),
  (17533.65, 1856.84, 0.2136),
  (35362.84, 5665.16, 0.2352),
  (55736.69, 10457.09, 0.30),
  (106410.51, 25659.23, 0.32),
  (141880.67, 37009.69, 0.34),
  (425642.00, 133488.54, 0.35),
];

/// ISR mensual con la tarifa del art. 96.
double mxIsr(double base) {
  var row = mxIsrMensual.first;
  for (final r in mxIsrMensual) {
    if (base >= r.$1) row = r;
  }
  if (base <= 0) return 0;
  return row.$2 + (base - row.$1) * row.$3;
}

/// UMA 2026 (INEGI, vigente desde el 1-feb-2026).
const mxUmaDiaria = 117.31;
const mxUmaMensual = 3566.22;
const mxIva = 0.16;

/// Salario mínimo general 2026 (CONASAMI, vigente desde el 1-ene-2026).
const mxSalarioMinimo = 315.04;
const mxSalarioMinimoFrontera = 440.87;

const mxSources = [
  Source(
    'SAT, Anexo 8 de la RMF 2026 (tarifa mensual art. 96)',
    '28-dic-2025',
    'https://www.sat.gob.mx/minisitio/NormatividadRMFyRGCE/documentos2026/rmf/anexos/Anexo-8-RMF-2026_DOF-28122025.pdf',
  ),
  Source(
    'CONASAMI, salarios mínimos 2026',
    'dic-2025',
    'https://www.gob.mx/conasami',
  ),
  Source(
    'INEGI, valor de la UMA 2026',
    '8-ene-2026',
    'https://www.inegi.org.mx/contenidos/saladeprensa/boletines/2026/uma/uma2026.pdf',
  ),
];

// ───────────────────────── Brasil ─────────────────────────

/// IRPF mensal 2026: tabela progressiva (vigente desde mayo-2025) +
/// redução da Lei 15.270/2025: (base desde, alíquota, parcela a deduzir).
const brIrrf = <(double, double, double)>[
  (0, 0, 0),
  (2428.81, 0.075, 182.16),
  (2826.66, 0.15, 394.16),
  (3751.06, 0.225, 675.49),
  (4664.69, 0.275, 908.73),
];
const brDependente = 189.59;
const brDescontoSimplificado = 607.20;

double brIrrfMensal(double base, double renda) {
  var row = brIrrf.first;
  for (final r in brIrrf) {
    if (base >= r.$1) row = r;
  }
  var tax = base * row.$2 - row.$3;
  if (tax < 0) tax = 0;
  // Redução da Lei 15.270/2025 (sobre os rendimentos tributáveis).
  double red;
  if (renda <= 5000) {
    red = tax; // "até R$ 312,89, de modo que o imposto devido seja zero"
  } else if (renda <= 7350) {
    red = 978.62 - 0.133145 * renda;
  } else {
    red = 0;
  }
  if (red > tax) red = tax;
  if (red < 0) red = 0;
  return tax - red;
}

/// INSS 2026 empregado (Portaria Interministerial MPS/MF 13/2026),
/// progressivo: (até, alíquota).
const brInss = <(double, double)>[
  (1621.00, 0.075),
  (2902.84, 0.09),
  (4354.27, 0.12),
  (8475.55, 0.14),
];
const brSalarioMinimo = 1621.0;

double brInssMensal(double salario) {
  var prev = 0.0, total = 0.0;
  for (final (top, r) in brInss) {
    if (salario <= prev) break;
    total += ((salario < top ? salario : top) - prev) * r;
    prev = top;
  }
  return total;
}

const brSources = [
  Source(
    'Lei 15.270/2025 (redução do IR até R\$ 7.350)',
    '26-nov-2025',
    'https://planalto.gov.br/ccivil_03/_ato2023-2026/2025/lei/l15270.htm',
  ),
  Source(
    'Portaria Interministerial MPS/MF 13/2026 (tabela INSS)',
    'ene-2026',
    'https://www.gov.br/inss',
  ),
];

// ───────────────────────── Chile ─────────────────────────

/// Impuesto Único de Segunda Categoría, tabla mensual de diciembre de 2026
/// (SII): (desde, factor, cantidad a rebajar).
const clIusc = <(double, double, double)>[
  (0, 0, 0),
  (982827.01, 0.04, 39313.08),
  (2184060.01, 0.08, 126675.48),
  (3640100.01, 0.135, 326880.98),
  (5096140.01, 0.23, 811014.28),
  (6552180.01, 0.304, 1295875.60),
  (8736240.01, 0.35, 1697742.64),
  (22568620.01, 0.40, 2826173.64),
];

double clImpuestoUnico(double base) {
  var row = clIusc.first;
  for (final r in clIusc) {
    if (base >= r.$1) row = r;
  }
  final t = base * row.$2 - row.$3;
  return t < 0 ? 0 : t;
}

const clIva = 0.19;

/// Ingreso mínimo mensual: $553.553 desde el 1-may-2026 (Ley 21.830).
const clIngresoMinimo = 553553.0;
const clSources = [
  Source(
    'SII, Impuesto Único de Segunda Categoría, diciembre 2026',
    'dic-2026',
    'https://www.sii.cl/valores_y_fechas/impuesto_2da_categoria/impuesto2026.htm',
  ),
  Source(
    'Ley 21.830 (ingreso mínimo mensual)',
    '22-jun-2026',
    'https://www.bcn.cl/leychile/navegar?idLey=21830',
  ),
];

// ───────────────────────── Perú ─────────────────────────

/// UIT 2026: S/ 5.500 (Decreto Supremo 301-2025-EF).
const peUit = 5500.0;

/// Renta de trabajo (art. 53 LIR), en UIT: (desde, tasa).
const peRentaUit = <(double, double)>[
  (0, 0.08),
  (5, 0.14),
  (20, 0.17),
  (35, 0.20),
  (45, 0.30),
];
const peIgv = 0.18; // 16 % IGV + 2 % IPM
const peOnp = 0.13;
const peEssalud = 0.09;

const peSources = [
  Source(
    'MEF, Decreto Supremo 301-2025-EF (UIT 2026)',
    'dic-2025',
    'https://busquedas.elperuano.pe/dispositivo/NL/2469116-1',
  ),
  Source(
    'Ley del Impuesto a la Renta, art. 53 (tasas de rentas de trabajo)',
    'Ley 30296',
    'https://www.sunat.gob.pe/legislacion/renta/ley/capvii.pdf',
  ),
];

// ───────────────────────── Zona euro ─────────────────────────

/// IVA general por país (Comisión Europea, tasas vigentes en 2026).
const euVat = <(String, double)>[
  ('Alemania', 0.19),
  ('Austria', 0.20),
  ('Bélgica', 0.21),
  ('Bulgaria', 0.20),
  ('Chipre', 0.19),
  ('Croacia', 0.25),
  ('Eslovaquia', 0.23),
  ('Eslovenia', 0.22),
  ('España', 0.21),
  ('Estonia', 0.24),
  ('Finlandia', 0.255),
  ('Francia', 0.20),
  ('Grecia', 0.24),
  ('Irlanda', 0.23),
  ('Italia', 0.22),
  ('Letonia', 0.21),
  ('Lituania', 0.21),
  ('Luxemburgo', 0.17),
  ('Malta', 0.18),
  ('Países Bajos', 0.21),
  ('Portugal', 0.23),
];
const euSources = [
  Source(
    'Comisión Europea, VAT rates in the EU',
    'consultado dic-2026',
    'https://taxation-customs.ec.europa.eu/taxation/vat/vat-directive/vat-rates_en',
  ),
];

/// IVA estándar por país del catálogo, para calculadoras generales.
const vatByCountry = {
  'CO': coIva,
  'MX': mxIva,
  'CL': clIva,
  'PE': peIgv,
  'XM': 0.21,
};
