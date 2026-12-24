-- Base de datos D1 del servicio de correo de la newsletter.
-- Crear con: npx wrangler d1 execute pulso-newsletter --remote --file=schema.sql

-- Una fila por persona suscrita. Solo guardamos el correo y la prueba de su
-- autorización (Ley 1581 de 2012). Al darse de baja, la fila se borra.
CREATE TABLE IF NOT EXISTS suscriptores (
  email TEXT PRIMARY KEY,
  estado TEXT NOT NULL CHECK (estado IN ('pendiente', 'activo')),
  token TEXT NOT NULL UNIQUE,           -- enlace de confirmación y de baja
  creado TEXT NOT NULL,                 -- cuándo llegó la solicitud
  confirmado TEXT,                      -- cuándo confirmó el correo
  autorizacion_texto TEXT NOT NULL,     -- texto que aceptó
  ley TEXT NOT NULL,
  fecha_autorizacion TEXT NOT NULL,
  origen TEXT NOT NULL,
  confirmacion_enviada TEXT             -- NULL = falta mandar el correo de confirmación
);

-- Ediciones aprobadas que se mandaron a enviar.
CREATE TABLE IF NOT EXISTS ediciones (
  fecha TEXT PRIMARY KEY,
  titulo TEXT NOT NULL,
  json TEXT NOT NULL,
  creada TEXT NOT NULL
);

-- Qué edición ya recibió cada persona (evita correos repetidos).
CREATE TABLE IF NOT EXISTS entregas (
  edicion TEXT NOT NULL,
  email TEXT NOT NULL,
  enviado TEXT NOT NULL,
  PRIMARY KEY (edicion, email)
);

-- Correos enviados por día, para no pasar el cupo del plan de correo.
CREATE TABLE IF NOT EXISTS cupo_diario (
  dia TEXT PRIMARY KEY,
  usados INTEGER NOT NULL
);

-- Bajas por día, sin datos personales (solo el número).
CREATE TABLE IF NOT EXISTS bajas_diarias (
  dia TEXT PRIMARY KEY,
  total INTEGER NOT NULL
);
