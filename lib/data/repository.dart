import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

import '../models.dart';
import 'bis_api.dart';
import 'countries.dart';

/// Descarga los datos y los guarda en caché para usarlos sin conexión.
class DataRepository {
  final BisApi api;
  static const _cacheKey = 'snapshots_v1';
  static const maxAge = Duration(hours: 6);

  DataRepository([BisApi? api]) : api = api ?? BisApi();

  Future<Map<String, CountrySnapshot>> loadCached() async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(_cacheKey);
    if (raw == null) return {};
    try {
      final map = jsonDecode(raw) as Map<String, dynamic>;
      return {
        for (final e in map.entries)
          e.key: CountrySnapshot.fromJson(
            e.value as Map<String, dynamic>,
            countryByCode(e.key),
          ),
      };
    } catch (_) {
      return {};
    }
  }

  /// Guarda la caché. Si falla, los datos se siguen mostrando igual.
  Future<void> _save(Map<String, CountrySnapshot> data) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(
        _cacheKey,
        jsonEncode({for (final e in data.entries) e.key: e.value.toJson()}),
      );
    } catch (_) {
      // Un valor raro no debe impedir ver los datos.
    }
  }

  Future<CountrySnapshot> fetchCountry(Country c) async {
    final results = await Future.wait([
      api.policyRateMonthly(c.code),
      api
          .policyRateLatest(c.code)
          .then((o) => o == null ? <Observation>[] : [o]),
      api.inflationYoY(c.code),
      api.cpiIndex(c.code),
    ]);
    return CountrySnapshot(
      country: c,
      policyRate: results[0],
      latestPolicyRate: results[1].isEmpty ? null : results[1].first,
      inflationYoY: results[2],
      inflationMoM: monthOverMonth(results[3]),
      fetchedAt: DateTime.now(),
    );
  }

  /// Actualiza todos los países. Si alguno falla, conserva el dato en caché.
  Future<(Map<String, CountrySnapshot>, List<String>)> refreshAll(
    Map<String, CountrySnapshot> current,
  ) async {
    final next = Map<String, CountrySnapshot>.from(current);
    final errors = <String>[];
    await Future.wait(
      countries.map((c) async {
        try {
          next[c.code] = await fetchCountry(c);
        } catch (e) {
          errors.add('${c.name}: $e');
        }
      }),
    );
    await _save(next);
    return (next, errors);
  }
}
