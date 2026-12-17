# Monitoreo de visitas y errores

La app ya trae **Firebase Analytics** (visitas y uso) y **Firebase Crashlytics**
(cierres y errores). Las dos son gratis. Quedan **apagadas** hasta que el
proyecto tenga su configuración de Firebase: sin ella la app funciona igual.

## Activarlo (una sola vez, unos 15 minutos)

1. Entra a <https://console.firebase.google.com> con tu cuenta de Google y crea
   un proyecto llamado `pulso-financiero`. Acepta Google Analytics cuando lo
   pregunte (plan Spark, gratis).
2. En el Mac, dentro de la carpeta de la app:

   ```sh
   dart pub global activate flutterfire_cli
   firebase login            # requiere Firebase CLI: npm install -g firebase-tools
   flutterfire configure --project=pulso-financiero --platforms=android,ios,macos
   ```

   Esto descarga `google-services.json` (Android) y `GoogleService-Info.plist`
   (iOS y Mac), los agrega a los proyectos y añade los plugins de Gradle.
3. Abre la app con `flutter run -d macos`. En la consola de Firebase,
   **Analytics → Tiempo real** debe mostrar 1 usuario en unos minutos.

Mientras se corre en modo desarrollo, Crashlytics no envía errores (para no
mezclar pruebas con datos reales). En la versión publicada sí.

## Qué se ve en Firebase

| Pregunta | Dónde |
| --- | --- |
| ¿Cuántas personas hay en la app ahora? | Analytics → Tiempo real (últimos 30 min) |
| Usuarios por día, semana y mes | Analytics → Dashboard |
| Descargas e instalaciones nuevas | evento `first_open` |
| Pestañas más usadas | evento `screen_view`, parámetro `screen_name` |
| Países y plataformas (iOS, Android, Mac) | Analytics → Usuarios |
| Fuentes de datos que fallan (Yahoo, Coinbase, BIS…) | evento `fuente_error`, parámetro `fuente` |
| Cierres inesperados | Crashlytics |

## Cuándo activar el servidor propio

Ver el análisis de arquitectura. Señales para empezar la Fase 1 (recolector +
CDN):

- Más de ~1.000 usuarios en tiempo real, o
- `fuente_error` con `yahoo_acciones` o `coinbase` creciendo día a día, o
- Más de ~20.000 usuarios activos al día.

## Privacidad (para las fichas de App Store y Google Play)

- No se envían datos personales: ni correo, ni metas de ahorro, ni montos.
- Sin anuncios ni identificador de publicidad (en Android se quita el permiso
  `AD_ID`; en todas las plataformas el consentimiento de anuncios va apagado).
- En la ficha de Apple marcar: *Datos de uso → Interacción con el producto* y
  *Diagnóstico → Datos de fallos*, no vinculados a la identidad, sin rastreo.
- En Google Play (Seguridad de los datos): *Actividad en la app* y
  *Diagnóstico y fallos*, recopilados, no compartidos.
- Agregar a la política de privacidad que la app usa Firebase Analytics y
  Crashlytics de Google.
