/// Textos legales fijos de la newsletter. Se muestran tal cual: no dependen
/// de la IA ni del contenido de cada edición.
library;

/// Advertencia de `conocimiento/advertencia.md` (palabra por palabra).
/// Cada línea es un párrafo; lo que va entre ** se muestra en negrilla.
const advertenciaTitulo = '⚠️ Antes de leer';

const advertenciaParrafos = [
  'Este boletín es un **análisis detallado** que preparamos desde la app para '
      'que lo **estudies y lo analices**. Tiene fines **educativos e '
      'informativos**.',
  '**No es una recomendación de inversión**, ni una invitación a comprar o '
      'vender acciones o divisas. Las etiquetas como "barata", "precio justo" '
      'o "sobrevalorada" son el resultado de un análisis, no una instrucción.',
  'Invertir tiene riesgos: puedes ganar o perder dinero, y lo que pasó antes '
      'no garantiza lo que pasará después.',
  '**Recuerda:** antes de comprar o vender cualquier acción, la decisión es '
      '**100 % tuya**. Investiga por tu cuenta y, si lo necesitas, consulta con '
      'un asesor financiero autorizado.',
];

/// Recordatorio corto para el cierre de cada edición.
const recordatorioLegal =
    'Análisis educativo e informativo. No es una recomendación de inversión: '
    'la decisión de comprar o vender es 100 % tuya.';

/// Autorización para el tratamiento de datos (Ley 1581 de 2012).
/// BORRADOR: revisarlo con un abogado antes de lanzar la sección.
const autorizacionDatosCorta =
    'Autorizo a Pulso Financiero a tratar mi correo electrónico para '
    'enviarme la newsletter, según la Política de tratamiento de datos '
    '(Ley 1581 de 2012). Puedo darme de baja cuando quiera.';

const politicaDatos = [
  '**Responsable.** Pulso Financiero (datos de contacto por definir).',
  '**Qué datos.** Solo tu correo electrónico y la fecha en que diste la '
      'autorización.',
  '**Para qué.** Enviarte la newsletter semanal y avisos sobre ella. No '
      'vendemos ni compartimos tu correo con terceros, salvo con el servicio '
      'de envío de correos que usamos para mandarla.',
  '**Tus derechos.** Puedes conocer, actualizar, rectificar y suprimir tus '
      'datos, y revocar esta autorización en cualquier momento con el enlace '
      '"Darme de baja" que trae cada correo.',
  '**Doble confirmación.** Después de suscribirte te llega un correo para '
      'confirmar. Si no lo confirmas, no te enviamos nada.',
];
