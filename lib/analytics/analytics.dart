import 'dart:async';

import 'package:firebase_analytics/firebase_analytics.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_crashlytics/firebase_crashlytics.dart';
import 'package:flutter/foundation.dart';

/// Medición de uso (Firebase Analytics) y errores (Firebase Crashlytics).
///
/// Queda **apagada** mientras el proyecto no tenga configuración de Firebase
/// (`flutterfire configure`, ver docs/monitoreo.md): en ese caso todos los
/// métodos no hacen nada y la app funciona igual que antes.
///
/// Qué se mide:
///  - Automático (Firebase): usuarios activos (en tiempo real, por día, semana
///    y mes), sesiones, tiempo de uso, país, plataforma, versión de la app y
///    primera apertura (instalaciones).
///  - `screen_view` por pestaña (Inicio, Mercados, Países…).
///  - `fuente_error`: una fuente de datos externa falló (una vez por fuente y
///    sesión), para saber cuándo Yahoo, Coinbase, etc. empiezan a bloquear.
///  - Cierres inesperados y errores no controlados (Crashlytics).
///
/// No se envía nada personal: ni correo, ni metas de ahorro, ni montos.
class Analytics {
  Analytics._();

  static FirebaseAnalytics? _fa;
  static final Set<String> _reportedSources = {};

  /// `true` si Firebase quedó configurado y se está midiendo.
  static bool get enabled => _fa != null;

  /// Arranca Firebase si el proyecto tiene su configuración. Nunca lanza
  /// errores: si falta la configuración, la medición queda apagada.
  static Future<void> init() async {
    try {
      await Firebase.initializeApp();
      final fa = FirebaseAnalytics.instance;
      // Sin anuncios: no se usan los datos para personalizar publicidad.
      await fa.setConsent(
        adStorageConsentGranted: false,
        adUserDataConsentGranted: false,
        adPersonalizationSignalsConsentGranted: false,
        analyticsStorageConsentGranted: true,
      );
      _fa = fa;

      final crash = FirebaseCrashlytics.instance;
      // En modo desarrollo no se envían errores, para no mezclar pruebas con
      // los datos reales de los usuarios.
      await crash.setCrashlyticsCollectionEnabled(!kDebugMode);
      FlutterError.onError = crash.recordFlutterFatalError;
      PlatformDispatcher.instance.onError = (error, stack) {
        crash.recordError(error, stack, fatal: true);
        return true;
      };
    } catch (e) {
      _fa = null;
      debugPrint('Medición apagada (Firebase sin configurar): $e');
    }
  }

  /// Nombres fijos de las pestañas (no cambian con el idioma de la app).
  static const tabNames = [
    'inicio',
    'mercados',
    'paises',
    'calendario',
    'calculadoras',
    'ahorro',
    'newsletter',
    'alertas',
    'dolar', // solo versión personal
  ];

  /// Registra que el usuario abrió una pestaña.
  static void tab(int index) {
    if (index < 0 || index >= tabNames.length) return;
    screen(tabNames[index]);
  }

  /// Registra una pantalla vista.
  static void screen(String name) {
    _send(() => _fa!.logScreenView(screenName: name, screenClass: name));
  }

  /// Registra un evento propio (nombre en minúsculas y con `_`, máx. 40).
  static void event(String name, [Map<String, Object>? params]) {
    _send(() => _fa!.logEvent(name: name, parameters: params));
  }

  /// Una fuente de datos externa falló. Se avisa una sola vez por fuente en
  /// cada sesión para no inflar los conteos (los precios se piden cada 10 s).
  static void sourceError(String source, Object error) {
    if (!enabled || !_reportedSources.add(source)) return;
    final msg = error.toString();
    event('fuente_error', {
      'fuente': source,
      'detalle': msg.length > 100 ? msg.substring(0, 100) : msg,
    });
  }

  static void _send(Future<void> Function() call) {
    if (!enabled) return;
    unawaited(call().catchError((Object _) {}));
  }
}
