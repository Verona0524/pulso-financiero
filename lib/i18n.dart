/// Idioma de la app: español (por defecto) o inglés.
///
/// Los textos se escriben en los dos idiomas donde se usan, con [tr]:
/// `tr('Ahorro', 'Savings')`. Al cambiar de idioma, la app se reconstruye
/// completa (ver `PulsoApp`).
enum AppLang {
  es('Español', 'es'),
  en('English', 'en');

  final String label, code;
  const AppLang(this.label, this.code);
}

AppLang appLang = AppLang.es;

bool get isEn => appLang == AppLang.en;

/// Texto en el idioma actual.
String tr(String es, String en) => isEn ? en : es;
