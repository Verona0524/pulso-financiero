/// Versiones de la app.
///
/// Hay dos, con el mismo código:
///  - **Pública** (la oficial, para las tiendas): es la que sale por defecto.
///  - **Personal** (la de Jhon): agrega el apartado Dólar con las lecturas de
///    su agente. Se pide a propósito al compilar:
///    `flutter run --dart-define=VERSION=personal`.
///
/// Es una constante de compilación: en la versión pública el compilador
/// descarta el apartado Dólar, así que ni siquiera va dentro de la app.
library;

const kPersonal = String.fromEnvironment('VERSION') == 'personal';
