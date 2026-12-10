import 'package:material_ui/material_ui.dart' show ChangeNotifier, ThemeMode;
import 'package:shared_preferences/shared_preferences.dart';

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
  List<String> errors = [];
  String favorite = 'CO';
  Set<String> alertCountries = {for (final c in countries) c.code};
  bool alertRates = true;
  bool alertInflation = true;
  ThemeMode? themeMode; // null = oscuro por defecto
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
      final (next, errs) = await repo.refreshAll(data);
      data = next;
      errors = errs;
    } catch (e) {
      errors = ['$e'];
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
          'Anual: ${fmtPct(yoy.value)}',
          if (mom != null && sameMonth(mom.date, yoy.date))
            'Mensual: ${fmtPct(mom.value)}',
          if (prev != null) 'Mes anterior: ${fmtPct(prev.value)}',
        ];
        items.add(
          NewsItem(
            c,
            'Inflación de ${monthName(yoy.date)}',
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
              ? 'Subió la ${c.rateName.toLowerCase()}'
              : 'Bajó la ${c.rateName.toLowerCase()}';
          // Fecha del último cambio: primer mes con el valor actual.
          final idx = s.policyRate.lastIndexWhere((o) => o.value != rate.value);
          if (idx >= 0 && idx + 1 < s.policyRate.length) {
            date = s.policyRate[idx + 1].date;
          }
        } else {
          title = '${c.rateName} sin cambios';
        }
        items.add(
          NewsItem(
            c,
            title,
            'Vigente: ${fmtPct(rate.value)}'
            '${prevRate != null ? ' (antes ${fmtPct(prevRate.value)})' : ''}',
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
              'Nuevo dato de inflación',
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
              'Cambio en ${c.rateName.toLowerCase()}',
              'Ahora: ${fmtPct(rate.value)}',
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

const _months = [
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

String monthName(DateTime d) => '${_months[d.month - 1]} ${d.year}';
String shortDate(DateTime d) =>
    '${d.day} ${_months[d.month - 1].substring(0, 3)} ${d.year}';
bool sameMonth(DateTime a, DateTime b) =>
    a.year == b.year && a.month == b.month;
String fmtPct(double v) => '${v.toStringAsFixed(2).replaceAll('.', ',')}%';
