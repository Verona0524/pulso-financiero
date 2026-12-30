import '../i18n.dart';
import '../models.dart';
import '../app_state.dart';
import 'countries.dart';
import 'periods.dart';

/// Meses cuya inflación nunca publicó la entidad oficial. No son errores de
/// descarga: la app los muestra como "no publicado" y explica por qué.
///
/// EE. UU., octubre de 2025: el BLS no recogió precios por el cierre del
/// gobierno. Por eso tampoco hay variación anual de octubre de 2026.
/// https://www.bls.gov/cpi/notices/2026/12m-changes-202610.htm
final _unpublished = <String, Set<DateTime>>{
  'US': {DateTime(2025, 10)},
};

bool isUnpublished(String cc, int year, int month) =>
    _unpublished[cc]?.contains(DateTime(year, month)) ?? false;

/// Falta la variación anual porque el mes, o el mismo mes del año anterior,
/// no se publicó.
bool lacksAnnual(String cc, int year, int month) =>
    isUnpublished(cc, year, month) || isUnpublished(cc, year - 1, month);

/// El mes anterior no se publicó: la variación "mensual" que sale del índice
/// abarca en realidad dos meses.
bool spansTwoMonths(String cc, int year, int month) {
  final prev = DateTime(year, month - 1);
  return isUnpublished(cc, prev.year, prev.month);
}

/// Explicación para el usuario, o null si ese mes no tiene nada raro.
String? gapNote(String cc, int year, int month) {
  final name = countryByCode(cc).name;
  if (isUnpublished(cc, year, month)) {
    final m = monthName(DateTime(year, month));
    return tr(
      '$name no publicó la inflación de ${m.toLowerCase()}: el cierre del '
          'gobierno impidió recoger los precios.',
      '$name did not publish $m inflation: the government shutdown prevented '
          'price collection.',
    );
  }
  if (isUnpublished(cc, year - 1, month)) {
    final m = monthName(DateTime(year, month));
    final base = monthName(DateTime(year - 1, month));
    return tr(
      'No hay inflación anual de ${m.toLowerCase()}: se compara con '
          '${base.toLowerCase()}, que $name no publicó por el cierre del '
          'gobierno.',
      'There is no annual figure for $m: it is compared with $base, which '
          '$name did not publish because of the government shutdown.',
    );
  }
  if (spansTwoMonths(cc, year, month)) {
    final from = monthName(DateTime(year, month - 2));
    final to = monthName(DateTime(year, month));
    return tr(
      'La variación mensual abarca dos meses, de ${from.toLowerCase()} a '
          '${to.toLowerCase()}, porque el mes intermedio no se publicó.',
      'The monthly change covers two months, $from to $to, because the month '
          'in between was not published.',
    );
  }
  return null;
}

/// Explicaciones de los meses de [data] y de los huecos entre ellos.
List<String> gapNotesIn(String cc, List<Observation> data) {
  if (data.isEmpty) return const [];
  final out = <String>[];
  final end = data.last.date;
  for (
    var d = monthKey(data.first.date);
    !d.isAfter(end);
    d = DateTime(d.year, d.month + 1)
  ) {
    if (valueAt(data, d.year, d.month) != null) continue;
    if (gapNote(cc, d.year, d.month) case final n?) out.add(n);
  }
  return out;
}
