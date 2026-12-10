# Pulso Financiero

App para iPhone/iPad, Android y macOS con los datos financieros más importantes por país:
inflación mensual y anual, tasas de los bancos centrales y el calendario de sus próximas decisiones.

Países de la v1: Colombia, Estados Unidos, zona euro, México, Brasil, Chile y Perú.

## Pantallas
- **Inicio:** país favorito y lista de los últimos datos publicados.
- **Países:** ficha por país con inflación anual y mensual, tasa vigente, gráficos de 3 años y próxima reunión.
- **Calendario:** fechas oficiales de decisiones de tasas (Fed, BCE y Banco de la República por ahora).
- **Alertas:** novedades desde la última vez que abriste la app y qué países e indicadores seguir.
- **Ajustes:** país favorito y actualización manual.

## Datos
- API pública del Banco de Pagos Internacionales (BIS), sin clave:
  - `WS_CBPOL`: tasas de política monetaria.
  - `WS_LONG_CPI`: IPC (variación anual y el índice para calcular la mensual).
- Los datos se guardan en el dispositivo y se actualizan cada 6 horas o al deslizar hacia abajo.
- Fechas del calendario: `lib/data/calendar_data.dart` (fuentes oficiales anotadas en el archivo).

## Cómo ejecutarla en tu Mac
1. Instala Flutter: https://docs.flutter.dev/get-started/install/macos
2. Instala Xcode (App Store) y Android Studio.
3. En la carpeta del proyecto:
   ```
   flutter pub get
   flutter run -d macos      # app de Mac
   flutter run -d ios        # simulador de iPhone
   flutter run -d android    # emulador o teléfono Android
   ```
4. Pruebas: `flutter test`

## Pendiente
- Notificaciones push reales (requiere un backend con Firebase Cloud Messaging).
- Calendario de Banxico, Copom (Brasil), BCCh y BCRP, y fechas de publicación del IPC.
- Ícono y nombre definitivos, y cuentas de Apple Developer y Google Play para publicar.
