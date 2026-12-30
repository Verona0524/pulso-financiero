# Pulso Financiero

App para iPhone/iPad, Android y macOS con los datos financieros más importantes por país:
inflación mensual y anual, tasas de los bancos centrales y el calendario de sus próximas decisiones.

Países de la v1: Colombia, Estados Unidos, zona euro, México, Brasil, Chile y Perú.

## Dos versiones
El mismo código da dos apps (`lib/version.dart`):

| Versión | Qué lleva | Cómo se corre o compila |
|---|---|---|
| **Pública** (la oficial, para las tiendas) | Newsletter y todo lo demás, **sin** el apartado Dólar | `flutter run` / `flutter build …` |
| **Personal** (la de Jhon) | Todo lo anterior **más** el apartado Dólar | Agregar `--dart-define=VERSION=personal` |

La pública es la que sale por defecto, para que el apartado Dólar nunca llegue a las tiendas por descuido.
Las dos usan el mismo identificador de app: en un mismo teléfono, instalar una reemplaza a la otra.

## Pantallas
- **Inicio:** dólar en vivo y dos tarjetas que cada usuario llena con lo que quiera (botón ⇄): inflación anual, inflación mensual o tasa de interés de cualquier país, o un precio del mercado. También trae país favorito y los últimos datos publicados. Tocar un dato abre su detalle; a Mercados solo lleva «Ver todo». Ajustes en el ícono ⚙️.
- **Mercados** (se actualiza cada 10 segundos mientras la app está abierta):
  - Resumen: Bitcoin (BTC/USD), dólar en Colombia (USD/COP), TRM oficial y Bitcoin en pesos.
  - Acciones: botón "+" y buscador de cualquier acción de Yahoo Finance (también de fuera de EE. UU., en su moneda) y una lista de hasta 10 en vivo, sin clave (por defecto Apple, Microsoft, Nvidia, Amazon, Tesla y Ecopetrol).
  - Forex: EUR/USD, GBP/USD, USD/JPY, USD/CHF, USD/CAD, AUD/USD, USD/CNY y pares de América Latina.
- **Países:** ficha por país con inflación anual y mensual, tasa vigente, gráficos de 3 años y próxima reunión.
- **Calendario:** fechas oficiales de decisiones de tasas (Fed, BCE y Banco de la República por ahora).
- **Newsletter:** edición de la semana (el dólar en el mundo y 3 empresas con etiqueta de color), detalle de cada empresa con gráficas (52 semanas, ingresos y caja libre, 3 escenarios contra el precio), archivo con buscador y "la última vez estaba en…", suscripción por correo con autorización de datos (Ley 1581) y la advertencia legal fija. Modo editor para importar la edición aprobada por los agentes, verla en vista previa y publicarla. Formato: [`docs/newsletter-json.md`](docs/newsletter-json.md).
- **Dólar** (solo versión personal): USD/COP en vivo con gráfica de 24 horas, semana y mes, TRM, y la lectura del agente (señal, resumen, cifras, claves y lecturas anteriores). Formato: [`docs/dolar-json.md`](docs/dolar-json.md).
- **Alertas:** novedades desde la última vez que abriste la app y qué países e indicadores seguir.
- **Ajustes:** país favorito y actualización manual.

## Diseño
- Modo oscuro por defecto (también claro y "según el sistema", en Ajustes).
- Tipografía Inter (licencia OFL, en `assets/fonts`), cifras de ancho fijo.
- Colores y componentes en `lib/ui/` (`theme.dart`, `kit.dart`).
- Capturas en `test/screens/shots/`. Para regenerarlas: `flutter test test/screens --update-goldens`.

## Datos
- Tasas de política monetaria, de cada banco central y sin clave (`lib/data/rates_api.dart`): Fed de Nueva York, BCE, Banxico, BCB (Brasil), BCRP (Perú), Banco Central de Chile (se lee de su página de indicadores) y Banco de la República (servicio SDMX).
- Inflación:
  - Archivo de precios del Banco de Pagos Internacionales (BIS) en data.bis.org, menos de 1 MB; solo se descarga cuando hay publicación nueva (`lib/data/bis_prices.dart`).
  - Encima, la entidad de cada país donde hay servicio sin clave (`lib/data/official_api.dart`): BLS, BCE, Banxico, BCB y BCRP. Colombia y Chile dependen del archivo del BIS y de `lib/data/latest_releases.dart`.
- Si una fuente falla, las demás se actualizan igual y la app dice cuál falló. "Sin conexión a internet" solo sale cuando no contesta ninguna.
- Precios en vivo:
  - Coinbase (sin clave): Bitcoin y tasas de cambio de referencia para forex y USD/COP.
  - Yahoo Finance (sin clave): USD/COP (precio, cambio frente al cierre anterior y gráficas; Coinbase y la TRM quedan de respaldo), acciones de cualquier bolsa, buscador, estados financieros, dividendos y noticias. No es una API oficial: puede limitar consultas o cambiar sin aviso.
  - Coinbase Exchange (sin clave): velas de 1 hora de Bitcoin.
  - datos.gov.co (sin clave): TRM oficial de la Superintendencia Financiera.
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
- Newsletter: definir dónde se aloja el feed público. El envío por correo (suscripción con doble confirmación, envío de cada edición aprobada y baja) ya está escrito en [`servicios/correo-newsletter`](servicios/correo-newsletter/README.md); falta crear las cuentas (Cloudflare y Resend) y un dominio.
- Para producción con muchos usuarios, conviene un proveedor de datos con licencia (o un servidor propio que cachee) en lugar de Yahoo Finance.
- Notificaciones push reales (requiere un backend con Firebase Cloud Messaging).
- Calendario de Banxico, Copom (Brasil), BCCh y BCRP, y fechas de publicación del IPC.
- Ícono y nombre definitivos, y cuentas de Apple Developer y Google Play para publicar.
