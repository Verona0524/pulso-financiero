import 'package:material_ui/material_ui.dart' show ChangeNotifier, ThemeMode;
import 'package:shared_preferences/shared_preferences.dart';

import 'analytics/analytics.dart';
import 'i18n.dart';
import 'ui/format.dart';

import 'data/countries.dart';
import 'data/repository.dart';
import 'models.dart';

/// Una novedad: un dato nuevo que el usuario aún no ha visto.
class NewsItem {
  final Country country;
  final String title;
  final String detail;
  final DateTime date;
  final bool isRate;
  NewsItem(this.country, this.title, this.detail, this.date, this.isRate);
}

class AppState extends ChangeNotifier {
  final DataRepository repo;
  AppState([DataRepository? repo]) : repo = repo ?? DataRepository();

  Map<String, CountrySnapshot> data = {};
  bool loading = false;

  /// Datos que no se pudieron actualizar la última vez.
  List<SourceFailure> errors = [];

  /// Ninguna fuente contestó: no hay internet.
  bool offline = false;

  /// Fecha de los datos más viejos que se están mostrando.
  DateTime? get dataDate => data.isEmpty
      ? null
      : data.values
            .map((s) => s.fetchedAt)
            .reduce((a, b) => a.isBefore(b) ? a : b);

  /// Título del aviso cuando algo no se pudo actualizar. Solo habla de
  /// internet si de verdad no contestó ninguna fuente.
  String get errorTitle {
    if (offline) return tr('Sin conexión a internet', 'No internet connection');
    final n = {for (final f in errors) _sourceName(f)}.length;
    return n == 1
        ? tr('Una fuente no responde', 'One source isn\'t responding')
        : tr('Algunas fuentes no responden', 'Some sources aren\'t responding');
  }

  /// Detalle del aviso: qué se está mostrando y de qué fecha, sin mensajes
  /// técnicos (esos quedan en [errors]).
  String get errorNote {
    if (data.isEmpty) {
      return tr(
        'Todavía no hay datos guardados. Prueba más tarde.',
        'There\'s no saved data yet. Try again later.',
      );
    }
    final everything = countries.every(
      (c) => errors.any((f) => f.country.code == c.code),
    );
    if (offline || everything) {
      final d = dataDate!;
      return tr(
        'Ves los datos guardados del ${d.day} de ${monthLong(d)} de ${d.year}.',
        'Showing data saved on ${monthLong(d)} ${d.day}, ${d.year}.',
      );
    }
    // Se nombran hasta dos fuentes; si son más, solo se cuentan.
    final names = {for (final f in errors) _sourceName(f)}.toList();
    final list = names.length <= 2
        ? names.join(tr(' y ', ' and '))
        : tr(
            '${names.length} datos sin actualizar',
            '${names.length} figures not updated',
          );
    DateTime? oldest;
    for (final f in errors) {
      final s = data[f.country.code];
      final d = f.isRate ? s?.latestPolicyRate?.date : s?.fetchedAt;
      if (d != null && (oldest == null || d.isBefore(oldest))) oldest = d;
    }
    final since = oldest == null
        ? ''
        : tr(
            ' Último dato: ${oldest.day} de ${monthLong(oldest)}.',
            ' Latest data: ${monthLong(oldest)} ${oldest.day}.',
          );
    return tr(
      '$list.$since Lo demás está al día.',
      '$list.$since Everything else is up to date.',
    );
  }

  static String _sourceName(SourceFailure f) => f.isRate
      ? f.country.centralBank
      : tr('Inflación de ${f.country.name}', '${f.country.name} inflation');

  String favorite = 'CO';
  Set<String> alertCountries = {for (final c in countries) c.code};
  bool alertRates = true;
  bool alertInflation = true;
  ThemeMode? themeMode; // null = claro por defecto

  /// Idioma elegido; null = aún no lo eligió (primera vez que abre la app).
  AppLang? lang;
  Map<String, String> _seen = {}; // clave -> último periodo visto
  List<NewsItem> unseen = [];

  Future<void> init() async {
    final prefs = await SharedPreferences.getInstance();
    favorite = prefs.getString('favorite') ?? 'CO';
    alertCountries =
        (prefs.getStringList('alertCountries') ?? alertCountries.toList())
            .toSet();
    alertRates = prefs.getBool('alertRates') ?? true;
    alertInflation = prefs.getBool('alertInflation') ?? true;
    final lg = prefs.getString('lang');
    lang = AppLang.values.where((l) => l.name == lg).firstOrNull;
    appLang = lang ?? AppLang.es;
    final tm = prefs.getString('themeMode');
    themeMode = ThemeMode.values.where((m) => m.name == tm).firstOrNull;
    final seen = prefs.getStringList('seen') ?? [];
    _seen = {
      for (final s in seen)
        if (s.contains('=')) s.split('=')[0]: s.split('=')[1],
    };
    data = await repo.loadCached();
    notifyListeners();
    final stale =
        data.isEmpty ||
        data.values.any(
          (s) => DateTime.now().difference(s.fetchedAt) > DataRepository.maxAge,
        );
    if (stale) await refresh();
    _computeUnseen();
  }

  Future<void> refresh() async {
    if (loading) return;
    loading = true;
    notifyListeners();
    try {
      final r = await repo.refreshAll(data);
      data = r.data;
      errors = r.failures;
      offline = r.offline;
    } catch (e) {
      // Un fallo de la propia app: se registra y siguen los datos que había.
      Analytics.sourceError('actualizar', e);
    } finally {
      loading = false;
    }
    _computeUnseen();
    notifyListeners();
  }

  /// Lista de datos recientes de todos los países, del más nuevo al más viejo.
  List<NewsItem> get latestNews {
    final items = <NewsItem>[];
    for (final c in countries) {
      final s = data[c.code];
      if (s == null) continue;
      final yoy = s.lastYoY;
      if (yoy != null) {
        final mom = s.lastMoM;
        final prev = s.prevYoY;
        final parts = <String>[
          '${tr('Anual', 'Annual')}: ${fmtPct(yoy.value)}',
          if (mom != null && sameMonth(mom.date, yoy.date))
            '${tr('Mensual', 'Monthly')}: ${fmtPct(mom.value)}',
          if (prev != null)
            // Si el mes anterior no se publicó, dice de qué mes es el dato.
            '${sameMonth(prev.date, DateTime(yoy.date.year, yoy.date.month - 1)) ? tr('Mes anterior', 'Previous month') : monthName(prev.date)}: ${fmtPct(prev.value)}',
        ];
        items.add(
          NewsItem(
            c,
            tr(
              'Inflación de ${monthName(yoy.date)}',
              '${monthName(yoy.date)} inflation',
            ),
            parts.join(' · '),
            yoy.date,
            false,
          ),
        );
      }
      final rate = s.currentRate;
      final prevRate = s.previousRate;
      if (rate != null) {
        String title;
        DateTime date = rate.date;
        if (prevRate != null) {
          final diff = rate.value - prevRate.value;
          title = diff > 0
              ? tr(
                  'Subió la ${c.rateName.toLowerCase()}',
                  '${c.rateName} went up',
                )
              : tr(
                  'Bajó la ${c.rateName.toLowerCase()}',
                  '${c.rateName} went down',
                );
          // Fecha del último cambio: primer mes con el valor actual.
          final idx = s.policyRate.lastIndexWhere((o) => o.value != rate.value);
          if (idx >= 0 && idx + 1 < s.policyRate.length) {
            date = s.policyRate[idx + 1].date;
          }
        } else {
          title = tr('${c.rateName} sin cambios', '${c.rateName} unchanged');
        }
        items.add(
          NewsItem(
            c,
            title,
            '${tr('Vigente', 'Current')}: ${fmtPct(rate.value)}'
            '${prevRate != null ? ' (${tr('antes', 'before')} ${fmtPct(prevRate.value)})' : ''}',
            date,
            true,
          ),
        );
      }
    }
    items.sort((a, b) => b.date.compareTo(a.date));
    return items;
  }

  void _computeUnseen() {
    unseen = [];
    for (final c in countries) {
      if (!alertCountries.contains(c.code)) continue;
      final s = data[c.code];
      if (s == null) continue;
      final yoy = s.lastYoY;
      if (alertInflation && yoy != null) {
        final key = '${c.code}.cpi';
        final period = yoy.date.toIso8601String().substring(0, 7);
        if (_seen.containsKey(key) && _seen[key] != period) {
          unseen.add(
            NewsItem(
              c,
              tr('Nuevo dato de inflación', 'New inflation figure'),
              '${monthName(yoy.date)}: ${fmtPct(yoy.value)}',
              yoy.date,
              false,
            ),
          );
        }
        _seen.putIfAbsent(key, () => period);
      }
      final rate = s.currentRate;
      if (alertRates && rate != null) {
        final key = '${c.code}.rate';
        final v = rate.value.toStringAsFixed(2);
        if (_seen.containsKey(key) && _seen[key] != v) {
          unseen.add(
            NewsItem(
              c,
              tr(
                'Cambio en ${c.rateName.toLowerCase()}',
                '${c.rateName} changed',
              ),
              '${tr('Ahora', 'Now')}: ${fmtPct(rate.value)}',
              rate.date,
              true,
            ),
          );
        }
        _seen.putIfAbsent(key, () => v);
      }
    }
    _persistSeen();
  }

  /// Marca las novedades como vistas.
  Future<void> markAllSeen() async {
    for (final c in countries) {
      final s = data[c.code];
      if (s == null) continue;
      if (s.lastYoY != null) {
        _seen['${c.code}.cpi'] = s.lastYoY!.date.toIso8601String().substring(
          0,
          7,
        );
      }
      if (s.currentRate != null) {
        _seen['${c.code}.rate'] = s.currentRate!.value.toStringAsFixed(2);
      }
    }
    unseen = [];
    await _persistSeen();
    notifyListeners();
  }

  Future<void> _persistSeen() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setStringList('seen', [
      for (final e in _seen.entries) '${e.key}=${e.value}',
    ]);
  }

  Future<void> setLang(AppLang l) async {
    lang = l;
    appLang = l;
    (await SharedPreferences.getInstance()).setString('lang', l.name);
    _computeUnseen();
    notifyListeners();
  }

  Future<void> setThemeMode(ThemeMode m) async {
    themeMode = m;
    (await SharedPreferences.getInstance()).setString('themeMode', m.name);
    notifyListeners();
  }

  Future<void> setFavorite(String code) async {
    favorite = code;
    (await SharedPreferences.getInstance()).setString('favorite', code);
    notifyListeners();
  }

  Future<void> toggleAlertCountry(String code, bool on) async {
    on ? alertCountries.add(code) : alertCountries.remove(code);
    (await SharedPreferences.getInstance()).setStringList(
      'alertCountries',
      alertCountries.toList(),
    );
    notifyListeners();
  }

  Future<void> setAlertTypes({bool? rates, bool? inflation}) async {
    final prefs = await SharedPreferences.getInstance();
    if (rates != null) {
      alertRates = rates;
      prefs.setBool('alertRates', rates);
    }
    if (inflation != null) {
      alertInflation = inflation;
      prefs.setBool('alertInflation', inflation);
    }
    notifyListeners();
  }
}

String monthName(DateTime d) => monthYear(d);
String shortDate(DateTime d) => '${d.day} ${monthShort(d)} ${d.year}';
bool sameMonth(DateTime a, DateTime b) =>
    a.year == b.year && a.month == b.month;
String fmtPct(double v) =>
    '${isEn ? v.toStringAsFixed(2) : v.toStringAsFixed(2).replaceAll('.', ',')}%';
