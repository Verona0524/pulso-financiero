import 'dart:convert';

import 'package:flutter/services.dart' show rootBundle;
import 'package:shared_preferences/shared_preferences.dart';

import '../analytics/analytics.dart';
import '../models.dart';
import 'bis_prices.dart';
import 'countries.dart';
import 'latest_releases.dart';
import 'official_api.dart';
import 'periods.dart';
import 'rates_api.dart';
import 'sdmx.dart';
import 'source_http.dart';

/// Un dato que no se pudo actualizar: qué país, qué dato y qué fuente falló.
class SourceFailure {
  final Country country;
  final bool isRate;

  /// true si la fuente ni siquiera contestó.
  final bool noResponse;
  final String detail;
  const SourceFailure(
    this.country, {
    required this.isRate,
    required this.noResponse,
    this.detail = '',
  });

  @override
  String toString() =>
      '${country.code} ${isRate ? 'tasa' : 'inflación'}: $detail';
}

/// Resultado de actualizar todos los países.
typedef Refreshed = ({
  Map<String, CountrySnapshot> data,
  List<SourceFailure> failures,

  /// Ninguna fuente contestó: lo más probable es que no haya internet.
  bool offline,
});

/// Descarga los datos y los guarda en caché para usarlos sin conexión.
///
/// Cada dato tiene su propia fuente, así que si una falla las demás siguen:
///  - tasas: cada banco central ([RatesApi]);
///  - inflación: el archivo del BIS ([BisPrices]) y, encima, la entidad de
///    cada país ([OfficialApi]) y los comunicados que trae la app.
class DataRepository {
  final RatesApi rates;
  final OfficialApi official;
  final BisPrices prices;
  final DateTime Function() clock;
  static const _cacheKey = 'snapshots_v2';
  static const _pricesKey = 'bis_precios_version';
  static const maxAge = Duration(hours: 6);

  DataRepository({
    RatesApi? rates,
    OfficialApi? official,
    BisPrices? prices,
    this.clock = DateTime.now,
  }) : rates = rates ?? RatesApi(),
       official = official ?? OfficialApi(),
       prices = prices ?? BisPrices();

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
          c.code: identical(s, backup[c.code]) ? withReleases(s) : s,
    };
  }

  static CountrySnapshot? _newest(CountrySnapshot? a, CountrySnapshot? b) {
    if (a == null || b == null) return a ?? b;
    return b.fetchedAt.isAfter(a.fetchedAt) ? b : a;
  }

  /// Agrega al respaldo los comunicados oficiales que trae la app.
  static CountrySnapshot withReleases(CountrySnapshot s) {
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

  /// Actualiza un país a partir de [prev]. Lo que falle conserva el dato
  /// anterior y queda anotado en [failures].
  ///
  /// [download] trae los precios del archivo del BIS: null si no hay una
  /// publicación nueva, o el fallo al pedirlo.
  Future<CountrySnapshot> fetchCountry(
    Country c, {
    CountrySnapshot? prev,
    required Future<(PriceFile?, SourceException?)> download,
    required List<SourceFailure> failures,
    void Function()? onResponse,
  }) async {
    final cc = c.code.toLowerCase();
    final now = clock();
    final today = DateTime(now.year, now.month, now.day);

    Future<List<Observation>?> getRates() async {
      // Unos días de más, por si la última consulta cayó en festivo.
      final last = prev?.latestPolicyRate?.date;
      final from = last == null
          ? DateTime(today.year - 6, today.month)
          : DateTime(last.year, last.month, last.day - 10);
      try {
        final l = await rates.daily(c.code, from, today);
        onResponse?.call();
        return l;
      } on SourceException catch (e) {
        if (!e.noResponse) onResponse?.call();
        Analytics.sourceError('tasa_$cc', e);
        failures.add(
          SourceFailure(
            c,
            isRate: true,
            noResponse: e.noResponse,
            detail: '$e',
          ),
        );
        return null;
      }
    }

    SourceException? officialError;
    Future<OfficialSeries?> getOfficial() async {
      try {
        final o = await official.fetch(c.code, now: now);
        if (o != null) onResponse?.call();
        return o;
      } on SourceException catch (e) {
        if (!e.noResponse) onResponse?.call();
        Analytics.sourceError('oficial_$cc', e);
        officialError = e;
        return null;
      }
    }

    final (daily, o, (prices, fileError)) = await (
      getRates(),
      getOfficial(),
      download,
    ).wait;
    final file = prices?.data[c.code];

    // Inflación: archivo del BIS, entidad oficial y comunicados de la app.
    var yoy = file?.yoy ?? prev?.inflationYoY ?? const <Observation>[];
    var mom = file == null
        ? prev?.inflationMoM ?? const <Observation>[]
        : monthOverMonth(file.index);
    var source = file == null ? prev?.inflationSource ?? '' : 'BIS';
    if (o != null) {
      List<Observation> add(List<Observation> base, List<Observation> extra) =>
          mergeMonthly(base, [
            for (final x in extra)
              if (!o.onlyNew ||
                  base.isEmpty ||
                  monthKey(x.date).isAfter(monthKey(base.last.date)))
                x,
          ]);
      yoy = add(yoy, o.yoy);
      mom = add(mom, o.mom);
      source = o.agency;
    }
    (yoy, mom, source) = _mergeReleases(c.code, yoy, mom, source);
    // Basta una de las dos fuentes de inflación para estar al día.
    if (fileError != null && o == null) {
      failures.add(
        SourceFailure(
          c,
          isRate: false,
          noResponse:
              fileError.noResponse && (officialError?.noResponse ?? true),
          detail: '${officialError ?? fileError}',
        ),
      );
    }

    final r = daily == null
        ? (
            monthly: prev?.policyRate ?? const <Observation>[],
            latest: prev?.latestPolicyRate,
            changes: prev?.rateChanges ?? const <Observation>[],
          )
        : mergeRates(prev, daily, today);
    final upToDate = daily != null && (fileError == null || o != null);
    return CountrySnapshot(
      country: c,
      policyRate: r.monthly,
      latestPolicyRate: r.latest,
      inflationYoY: yoy,
      inflationMoM: mom,
      rateChanges: r.changes,
      inflationSource: source,
      // Si algo quedó sin actualizar, conserva la fecha de los datos viejos.
      fetchedAt: upToDate || prev == null ? now : prev.fetchedAt,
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

  /// Actualiza todos los países. Lo que falle conserva el dato guardado.
  Future<Refreshed> refreshAll(Map<String, CountrySnapshot> current) async {
    final next = Map<String, CountrySnapshot>.from(current);
    final failures = <SourceFailure>[];
    var answered = false;
    void onResponse() => answered = true;

    final prefs = await SharedPreferences.getInstance();
    Future<(PriceFile?, SourceException?)> getFile() async {
      try {
        final file = await prices.fetch(
          // Sin datos guardados se baja siempre.
          known: prefs.getString(_cacheKey) == null
              ? null
              : prefs.getString(_pricesKey),
        );
        onResponse();
        return (file, null);
      } catch (e) {
        final error = e is SourceException ? e : SourceException('$e');
        if (!error.noResponse) onResponse();
        Analytics.sourceError('bis_precios', e);
        return (null, error);
      }
    }

    final download = getFile();
    await Future.wait(
      countries.map((c) async {
        next[c.code] = await fetchCountry(
          c,
          prev: current[c.code],
          download: download,
          failures: failures,
          onResponse: onResponse,
        );
      }),
    );
    await _save(next);
    final (file, _) = await download;
    if (file != null) await prefs.setString(_pricesKey, file.version);
    return (
      data: next,
      failures: failures,
      offline: !answered && failures.isNotEmpty,
    );
  }
}
