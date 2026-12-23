// Servicio de correo de la newsletter de Pulso Financiero (Cloudflare Worker).
//
//   POST /suscribir      la app manda {email, autorizacion_datos, ley, fecha_autorizacion, origen}
//   GET  /confirmar?t=   página con el botón "Confirmar" (doble confirmación)
//   POST /confirmar?t=   confirma la suscripción
//   GET  /baja?t=        página con el botón "Darme de baja"
//   POST /baja?t=        da de baja y borra el correo (también la baja de un clic, RFC 8058)
//   POST /enviar         (clave ADMIN_TOKEN) pone en cola una edición APROBADA y empieza a enviarla
//   GET  /estado         (clave ADMIN_TOKEN) cuántos suscritos, pendientes y envíos en cola
//
// Cada día, el disparador programado sigue enviando lo que quedó en cola,
// respetando el cupo diario del plan de correo (LIMITE_DIARIO).

import { correoConfirmacion, correoEdicion, escapar } from './plantilla.js';

const AUTORIZACION =
  'Autorizo a Pulso Financiero a tratar mi correo electrónico para enviarme la newsletter, según la Política de tratamiento de datos (Ley 1581 de 2012). Puedo darme de baja cuando quiera.';
const EMAIL_RE = /^[^@\s]+@[^@\s]+\.[^@\s]{2,}$/;
const REENVIO_MIN = 10; // minutos antes de volver a mandar la confirmación
const PENDIENTE_DIAS = 7; // una solicitud sin confirmar se borra después de esto
const EDICION_DIAS = 14; // no se mandan ediciones más viejas que esto
const LOTE = 100; // máximo de correos por llamada al proveedor

export default {
  async fetch(req, env, ctx) {
    try {
      return await atender(req, env, ctx);
    } catch (e) {
      console.error(e);
      return json({ error: 'interno' }, 500);
    }
  },
  async scheduled(_evento, env, ctx) {
    ctx.waitUntil(procesarCola(env));
  },
};

export async function atender(req, env, ctx) {
  const url = new URL(req.url);
  const ruta = url.pathname.replace(/\/+$/, '') || '/';
  if (req.method === 'OPTIONS') return new Response(null, { status: 204, headers: cors() });

  if (ruta === '/suscribir' && req.method === 'POST') return suscribir(req, env, ctx);
  if (ruta === '/confirmar') {
    return req.method === 'POST' ? confirmar(url, env) : paginaBoton(url, 'confirmar');
  }
  if (ruta === '/baja') {
    return req.method === 'POST' ? darDeBaja(url, env) : paginaBoton(url, 'baja');
  }
  if (ruta === '/enviar' && req.method === 'POST') {
    if (!autorizado(req, env)) return json({ error: 'no autorizado' }, 401);
    return encolarEdicion(req, env);
  }
  if (ruta === '/estado' && req.method === 'GET') {
    if (!autorizado(req, env)) return json({ error: 'no autorizado' }, 401);
    return json(await estado(env));
  }
  return json({ error: 'no encontrado' }, 404);
}

// ---------------------------------------------------------------- suscripción

async function suscribir(req, env, ctx) {
  let datos;
  try {
    datos = await req.json();
  } catch {
    return json({ error: 'json' }, 400);
  }
  const email = String(datos?.email ?? '').trim().toLowerCase();
  if (!EMAIL_RE.test(email) || email.length > 254) return json({ error: 'correo' }, 400);
  if (datos.autorizacion_datos !== true) return json({ error: 'autorizacion' }, 400);

  const ahora = new Date().toISOString();
  const fila = await env.DB.prepare('SELECT estado, confirmacion_enviada FROM suscriptores WHERE email = ?')
    .bind(email).first();

  // La respuesta es la misma en todos los casos: no revela si un correo ya está suscrito.
  const ok = json({ ok: true, mensaje: 'Te enviamos un correo para confirmar.' }, 202);
  if (fila?.estado === 'activo') return ok;
  if (fila?.confirmacion_enviada &&
      Date.now() - Date.parse(fila.confirmacion_enviada) < REENVIO_MIN * 60_000) {
    return ok;
  }

  const fechaAut = esFecha(datos.fecha_autorizacion) ? datos.fecha_autorizacion : ahora;
  await env.DB.prepare(
    `INSERT INTO suscriptores (email, estado, token, creado, autorizacion_texto, ley, fecha_autorizacion, origen, confirmacion_enviada)
     VALUES (?, 'pendiente', ?, ?, ?, ?, ?, ?, NULL)
     ON CONFLICT(email) DO UPDATE SET token = excluded.token, creado = excluded.creado,
       autorizacion_texto = excluded.autorizacion_texto, ley = excluded.ley,
       fecha_autorizacion = excluded.fecha_autorizacion, origen = excluded.origen,
       confirmacion_enviada = NULL`,
  ).bind(email, nuevoToken(), ahora, AUTORIZACION, String(datos.ley || '1581 de 2012').slice(0, 40),
    fechaAut, String(datos.origen || 'app').slice(0, 20)).run();

  // El correo de confirmación sale por la misma cola, así respeta el cupo diario.
  const envio = procesarCola(env).catch((e) => console.error(e));
  if (ctx?.waitUntil) ctx.waitUntil(envio);
  else await envio;
  return ok;
}

async function confirmar(url, env) {
  const token = url.searchParams.get('t') || '';
  const fila = token && await env.DB.prepare('SELECT email, estado FROM suscriptores WHERE token = ?')
    .bind(token).first();
  if (!fila) return pagina('Enlace vencido', 'Este enlace ya no sirve. Vuelve a suscribirte desde la app.', 404);
  if (fila.estado !== 'activo') {
    await env.DB.prepare("UPDATE suscriptores SET estado = 'activo', confirmado = ? WHERE token = ?")
      .bind(new Date().toISOString(), token).run();
  }
  return pagina('¡Listo!', 'Tu correo quedó confirmado. Desde la próxima edición te llega la newsletter de Pulso Financiero.');
}

async function darDeBaja(url, env) {
  const token = url.searchParams.get('t') || '';
  const fila = token && await env.DB.prepare('SELECT email FROM suscriptores WHERE token = ?')
    .bind(token).first();
  if (fila) {
    // Ley 1581: revocar la autorización y suprimir el dato. No guardamos el correo.
    await env.DB.batch([
      env.DB.prepare('DELETE FROM entregas WHERE email = ?').bind(fila.email),
      env.DB.prepare('DELETE FROM suscriptores WHERE email = ?').bind(fila.email),
      env.DB.prepare(
        'INSERT INTO bajas_diarias (dia, total) VALUES (?, 1) ON CONFLICT(dia) DO UPDATE SET total = total + 1',
      ).bind(hoy()),
    ]);
  }
  return pagina('Te diste de baja', 'Ya no te enviaremos la newsletter y borramos tu correo. Si cambias de opinión, puedes suscribirte otra vez desde la app.');
}

// -------------------------------------------------------------------- envíos

async function encolarEdicion(req, env) {
  let datos;
  try {
    datos = await req.json();
  } catch {
    return json({ error: 'json' }, 400);
  }
  let ed = datos;
  if (datos && !datos.empresas && datos.fecha) {
    ed = await edicionDelFeed(env, datos.fecha);
    if (!ed) return json({ error: `No encontré la edición ${datos.fecha} en el feed` }, 404);
  }
  const problema = validarEdicion(ed);
  if (problema) return json({ error: problema }, 422);

  await env.DB.prepare('INSERT OR IGNORE INTO ediciones (fecha, titulo, json, creada) VALUES (?, ?, ?, ?)')
    .bind(ed.fecha, ed.titulo, JSON.stringify(ed), new Date().toISOString()).run();
  const r = await procesarCola(env);
  return json({ edicion: ed.fecha, ...r, ...(await estado(env)) }, 202);
}

export function validarEdicion(ed) {
  if (!ed || typeof ed !== 'object') return 'La edición no es un objeto JSON';
  if (!/^\d{4}-\d{2}-\d{2}$/.test(ed.fecha ?? '')) return 'Falta "fecha" (AAAA-MM-DD)';
  if (!ed.titulo) return 'Falta "titulo"';
  if (ed.estado !== 'APROBADA') return 'Solo se envían ediciones con estado APROBADA';
  if (!Array.isArray(ed.empresas) || !ed.empresas.length) return 'Falta "empresas"';
  return null;
}

async function edicionDelFeed(env, fecha) {
  if (!env.FEED_URL) return null;
  const r = await fetch(env.FEED_URL);
  if (!r.ok) return null;
  const feed = await r.json();
  const items = Array.isArray(feed) ? feed : (feed?.ediciones ?? []);
  for (const it of items) {
    if (it && typeof it === 'object' && it.fecha === fecha) return it;
    if (typeof it === 'string' && it.includes(fecha)) {
      const r2 = await fetch(new URL(it, env.FEED_URL));
      if (r2.ok) return r2.json();
    }
  }
  return null;
}

/**
 * Manda lo que esté pendiente, en este orden y sin pasar el cupo del día:
 * 1. correos de confirmación; 2. ediciones en cola, de la más vieja a la más nueva.
 * Una edición solo llega a quien confirmó antes de que se pusiera en cola.
 */
export async function procesarCola(env) {
  const limite = Number(env.LIMITE_DIARIO || 100);
  const base = (env.URL_PUBLICA || '').replace(/\/+$/, '');
  const salida = { confirmaciones: 0, enviados: 0, sinCupo: false };

  const corte = new Date(Date.now() - PENDIENTE_DIAS * 86_400_000).toISOString();
  await env.DB.prepare("DELETE FROM suscriptores WHERE estado = 'pendiente' AND creado < ?").bind(corte).run();

  let cupo = limite - (await usadosHoy(env));
  if (cupo <= 0) return { ...salida, sinCupo: true };

  // 1. Confirmaciones
  const pend = await env.DB.prepare(
    "SELECT email, token FROM suscriptores WHERE estado = 'pendiente' AND confirmacion_enviada IS NULL ORDER BY creado LIMIT ?",
  ).bind(Math.min(cupo, LOTE)).all();
  if (pend.results.length) {
    const msgs = pend.results.map((s) => {
      const c = correoConfirmacion(`${base}/confirmar?t=${s.token}`);
      return { para: s.email, ...c };
    });
    await enviarLote(env, msgs);
    const ahora = new Date().toISOString();
    await env.DB.batch(pend.results.map((s) =>
      env.DB.prepare('UPDATE suscriptores SET confirmacion_enviada = ? WHERE email = ?').bind(ahora, s.email)));
    await sumarUsados(env, msgs.length);
    cupo -= msgs.length;
    salida.confirmaciones = msgs.length;
  }

  // 2. Ediciones
  const desde = new Date(Date.now() - EDICION_DIAS * 86_400_000).toISOString();
  const eds = await env.DB.prepare('SELECT fecha, json, creada FROM ediciones WHERE creada >= ? ORDER BY fecha')
    .bind(desde).all();
  for (const fila of eds.results) {
    const ed = JSON.parse(fila.json);
    while (cupo > 0) {
      const dest = await env.DB.prepare(
        `SELECT s.email, s.token FROM suscriptores s
         WHERE s.estado = 'activo' AND s.confirmado <= ?
           AND NOT EXISTS (SELECT 1 FROM entregas e WHERE e.edicion = ? AND e.email = s.email)
         ORDER BY s.confirmado LIMIT ?`,
      ).bind(fila.creada, fila.fecha, Math.min(cupo, LOTE)).all();
      if (!dest.results.length) break;
      const msgs = dest.results.map((s) => {
        const bajaUrl = `${base}/baja?t=${s.token}`;
        return {
          para: s.email,
          ...correoEdicion(ed, { bajaUrl, appUrl: env.APP_URL }),
          cabeceras: {
            'List-Unsubscribe': `<${bajaUrl}>`,
            'List-Unsubscribe-Post': 'List-Unsubscribe=One-Click',
          },
        };
      });
      await enviarLote(env, msgs);
      const ahora = new Date().toISOString();
      await env.DB.batch(dest.results.map((s) =>
        env.DB.prepare('INSERT OR IGNORE INTO entregas (edicion, email, enviado) VALUES (?, ?, ?)')
          .bind(fila.fecha, s.email, ahora)));
      await sumarUsados(env, msgs.length);
      cupo -= msgs.length;
      salida.enviados += msgs.length;
    }
  }
  if (cupo <= 0) salida.sinCupo = true;
  return salida;
}

/**
 * Proveedor de correo. Hoy: Resend (API de lotes, hasta 100 por llamada).
 * Para cambiar de proveedor (Amazon SES, Brevo…) solo hay que cambiar esta función.
 */
export async function enviarLote(env, msgs) {
  if (!msgs.length) return;
  if (!env.RESEND_API_KEY) throw new Error('Falta RESEND_API_KEY');
  const cuerpo = msgs.map((m) => ({
    from: env.REMITENTE,
    to: [m.para],
    subject: m.asunto,
    html: m.html,
    text: m.texto,
    ...(m.cabeceras ? { headers: m.cabeceras } : {}),
  }));
  const r = await fetch('https://api.resend.com/emails/batch', {
    method: 'POST',
    headers: { Authorization: `Bearer ${env.RESEND_API_KEY}`, 'Content-Type': 'application/json' },
    body: JSON.stringify(cuerpo),
  });
  if (!r.ok) throw new Error(`Resend respondió ${r.status}: ${(await r.text()).slice(0, 300)}`);
}

async function estado(env) {
  const c = await env.DB.prepare(
    "SELECT SUM(estado = 'activo') AS activos, SUM(estado = 'pendiente') AS pendientes FROM suscriptores",
  ).first();
  return {
    activos: c?.activos ?? 0,
    pendientes: c?.pendientes ?? 0,
    usadosHoy: await usadosHoy(env),
    limiteDiario: Number(env.LIMITE_DIARIO || 100),
  };
}

// ------------------------------------------------------------------ utilidades

function hoy() {
  return new Date().toISOString().slice(0, 10);
}

async function usadosHoy(env) {
  const f = await env.DB.prepare('SELECT usados FROM cupo_diario WHERE dia = ?').bind(hoy()).first();
  return f?.usados ?? 0;
}

async function sumarUsados(env, n) {
  await env.DB.prepare(
    'INSERT INTO cupo_diario (dia, usados) VALUES (?, ?) ON CONFLICT(dia) DO UPDATE SET usados = usados + excluded.usados',
  ).bind(hoy(), n).run();
}

function nuevoToken() {
  const b = new Uint8Array(24);
  crypto.getRandomValues(b);
  return Array.from(b, (x) => x.toString(16).padStart(2, '0')).join('');
}

function esFecha(s) {
  return typeof s === 'string' && s.length <= 40 && !Number.isNaN(Date.parse(s));
}

function autorizado(req, env) {
  const h = req.headers.get('Authorization') || '';
  const dado = h.startsWith('Bearer ') ? h.slice(7) : '';
  const esperado = env.ADMIN_TOKEN || '';
  if (!esperado || dado.length !== esperado.length) return false;
  let d = 0;
  for (let i = 0; i < dado.length; i++) d |= dado.charCodeAt(i) ^ esperado.charCodeAt(i);
  return d === 0;
}

function cors() {
  return {
    'Access-Control-Allow-Origin': '*',
    'Access-Control-Allow-Methods': 'POST, GET, OPTIONS',
    'Access-Control-Allow-Headers': 'Content-Type',
  };
}

function json(obj, status = 200) {
  return new Response(JSON.stringify(obj), {
    status,
    headers: { 'Content-Type': 'application/json; charset=utf-8', ...cors() },
  });
}

function pagina(titulo, texto, status = 200, extra = '') {
  return new Response(`<!DOCTYPE html><html lang="es"><head><meta charset="utf-8"><meta name="viewport" content="width=device-width,initial-scale=1"><title>${escapar(titulo)}</title></head>
<body style="margin:0;background:#EFEFEF;font-family:Inter,Helvetica,Arial,sans-serif;color:#111">
<div style="max-width:480px;margin:40px auto;background:#fff;border-radius:28px;padding:28px">
<h1 style="margin:0 0 12px;font-size:24px;font-weight:300">${escapar(titulo)}</h1>
<p style="font-size:15px;line-height:1.5;margin:0">${escapar(texto)}</p>${extra}
</div></body></html>`, { status, headers: { 'Content-Type': 'text/html; charset=utf-8' } });
}

// Los enlaces del correo abren una página con un botón: así los antivirus que
// abren los enlaces solos no confirman ni dan de baja a nadie por error.
function paginaBoton(url, accion) {
  const t = url.searchParams.get('t') || '';
  const conf = accion === 'confirmar';
  const boton = `<form method="post" action="/${accion}?t=${encodeURIComponent(t)}" style="margin-top:20px">
<button type="submit" style="border:0;background:${conf ? '#F26A21' : '#111'};color:#fff;padding:12px 24px;border-radius:24px;font-size:15px;cursor:pointer">${conf ? 'Confirmar suscripción' : 'Darme de baja'}</button></form>`;
  return pagina(
    conf ? 'Confirma tu correo' : '¿Darte de baja?',
    conf
      ? 'Toca el botón para empezar a recibir la newsletter semanal de Pulso Financiero.'
      : 'Si te das de baja, dejamos de enviarte la newsletter y borramos tu correo.',
    200,
    boton,
  );
}
