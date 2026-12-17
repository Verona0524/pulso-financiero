import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

import '../analytics/analytics.dart';
import '../models.dart';
import 'bis_api.dart';
import 'countries.dart';
import 'latest_releases.dart';
import 'official_api.dart';
import 'periods.dart';

/// Descarga los datos y los guarda en caché para usarlos sin conexión.
class DataRepository {
  final BisApi api;
  final OfficialApi official;
  static const _cacheKey = 'snapshots_v2';
  static const maxAge = Duration(hours: 6);

  DataRepository([BisApi? api, OfficialApi? official])
    : api = api ?? BisApi(),
      official = official ?? OfficialApi();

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
      api.policyRateDaily(c.code).catchError((_) => <Observation>[]),
      api.inflationYoY(c.code),
      api.cpiIndex(c.code),
    ]);
    var yoy = results[2];
    var mom = monthOverMonth(results[3]);
    var source = 'BIS';

    // 1) API oficial de la entidad (EE. UU., Brasil, Perú): dato del mismo día.
    try {
      final o = await official.fetch(c.code);
      if (o != null) {
        yoy = mergeMonthly(yoy, o.yoy);
        mom = mergeMonthly(mom, o.mom);
        if (o.yoy.isNotEmpty || o.mom.isNotEmpty) source = o.agency;
      }
    } catch (e) {
      // Si la API oficial falla, se usa el BIS.
      Analytics.sourceError('oficial_${c.code.toLowerCase()}', e);
    }

    // 2) Últimos comunicados oficiales guardados en la app.
    for (final r in latestReleases.where((r) => r.countryCode == c.code)) {
      if (r.yoy != null) {
        yoy = mergeMonthly(yoy, [Observation(r.month, r.yoy!)]);
      }
      if (r.mom != null) {
        mom = mergeMonthly(mom, [Observation(r.month, r.mom!)]);
      }
      if (yoy.isNotEmpty && monthKey(yoy.last.date) == monthKey(r.month)) {
        source = r.agency;
      }
    }

    final daily = results[1];
    return CountrySnapshot(
      country: c,
      policyRate: results[0],
      latestPolicyRate: daily.isEmpty ? null : daily.last,
      inflationYoY: yoy,
      inflationMoM: mom,
      rateChanges: rateChangesFrom(daily),
      inflationSource: source,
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
          Analytics.sourceError('bis_${c.code.toLowerCase()}', e);
        }
      }),
    );
    await _save(next);
    return (next, errors);
  }
}
