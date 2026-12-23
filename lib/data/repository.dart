import 'dart:convert';

import 'package:flutter/services.dart' show rootBundle;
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

  /// Datos de respaldo que vienen dentro de la app (tool/respaldo_bis.py).
  static const _backupAsset = 'assets/respaldo/paises.json';

  /// Lo último que se descargó. Si falta un país, o si el respaldo de la app
  /// es más nuevo, usa el respaldo: así nunca queda la pantalla vacía.
  Future<Map<String, CountrySnapshot>> loadCached() async {
    final prefs = await SharedPreferences.getInstance();
    final saved = _decode(prefs.getString(_cacheKey));
    var backup = <String, CountrySnapshot>{};
    try {
      backup = _decode(await rootBundle.loadString(_backupAsset));
    } catch (_) {
      // Sin respaldo, la app sigue con lo que haya guardado.
    }
    return {
      for (final c in countries)
        if (_newest(saved[c.code], backup[c.code]) case final s?)
          c.code: identical(s, backup[c.code]) ? _withReleases(s) : s,
    };
  }

  static CountrySnapshot? _newest(CountrySnapshot? a, CountrySnapshot? b) {
    if (a == null || b == null) return a ?? b;
    return b.fetchedAt.isAfter(a.fetchedAt) ? b : a;
  }

  /// Agrega al respaldo los comunicados oficiales que trae la app.
  static CountrySnapshot _withReleases(CountrySnapshot s) {
    final (yoy, mom, source) = _mergeReleases(
      s.country.code,
      s.inflationYoY,
      s.inflationMoM,
      s.inflationSource,
    );
    return CountrySnapshot(
      country: s.country,
      policyRate: s.policyRate,
      latestPolicyRate: s.latestPolicyRate,
      inflationYoY: yoy,
      inflationMoM: mom,
      rateChanges: s.rateChanges,
      inflationSource: source,
      fetchedAt: s.fetchedAt,
    );
  }

  static Map<String, CountrySnapshot> _decode(String? raw) {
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

  /// Descarga un país. Si una serie falla, conserva la de [prev]; si no hay
  /// de dónde sacarla, lanza el error. En [failed] anota qué series fallaron.
  Future<CountrySnapshot> fetchCountry(
    Country c, {
    CountrySnapshot? prev,
    List<Object>? failed,
  }) async {
    Future<List<Observation>?> tryGet(Future<List<Observation>> f) async {
      try {
        return await f;
      } catch (e) {
        if (prev == null) rethrow;
        failed?.add(e);
        return null;
      }
    }

    final results = await Future.wait([
      tryGet(api.policyRateMonthly(c.code)),
      api
          .policyRateDaily(c.code)
          .then<List<Observation>?>((l) => l)
          .catchError((_) => null),
      tryGet(api.inflationYoY(c.code)),
      tryGet(api.cpiIndex(c.code)),
    ]);
    final index = results[3];
    var yoy = results[2] ?? prev!.inflationYoY;
    var mom = index == null ? prev!.inflationMoM : monthOverMonth(index);
    var source = results[2] == null ? prev!.inflationSource : 'BIS';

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
    (yoy, mom, source) = _mergeReleases(c.code, yoy, mom, source);

    final rates = results[0] ?? prev!.policyRate;
    // Sin la serie diaria se conserva la anterior, salvo que la mensual ya
    // traiga un mes más nuevo.
    final oldDay = prev?.latestPolicyRate;
    final keepDaily =
        results[1] == null &&
        oldDay != null &&
        (rates.isEmpty ||
            !monthKey(rates.last.date).isAfter(monthKey(oldDay.date)));
    final daily = results[1] ?? const <Observation>[];
    return CountrySnapshot(
      country: c,
      policyRate: rates,
      latestPolicyRate: keepDaily
          ? oldDay
          : (daily.isEmpty ? null : daily.last),
      inflationYoY: yoy,
      inflationMoM: mom,
      rateChanges: keepDaily ? prev!.rateChanges : rateChangesFrom(daily),
      inflationSource: source,
      // Si algo quedó sin actualizar, conserva la fecha de los datos viejos.
      fetchedAt: results[0] == null || results[2] == null || index == null
          ? prev!.fetchedAt
          : DateTime.now(),
    );
  }

  static (List<Observation>, List<Observation>, String) _mergeReleases(
    String code,
    List<Observation> yoy,
    List<Observation> mom,
    String source,
  ) {
    for (final r in latestReleases.where((r) => r.countryCode == code)) {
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
    return (yoy, mom, source);
  }

  /// Actualiza todos los países. Si alguno falla, conserva el dato en caché.
  Future<(Map<String, CountrySnapshot>, List<String>)> refreshAll(
    Map<String, CountrySnapshot> current,
  ) async {
    final next = Map<String, CountrySnapshot>.from(current);
    final errors = <String>[];
    api.reset();
    await Future.wait(
      countries.map((c) async {
        try {
          final failed = <Object>[];
          next[c.code] = await fetchCountry(
            c,
            prev: current[c.code],
            failed: failed,
          );
          if (failed.isNotEmpty) {
            errors.add('${c.name}: ${failed.first}');
            Analytics.sourceError('bis_${c.code.toLowerCase()}', failed.first);
          }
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
