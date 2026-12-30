import { test, beforeEach, afterEach } from 'node:test';
import assert from 'node:assert/strict';
import { readFileSync } from 'node:fs';
import { atender, procesarCola } from '../src/index.js';
import { correoEdicion } from '../src/plantilla.js';
import { d1Falso } from './d1-falso.js';

const BASE = 'https://correo.ejemplo.workers.dev';
const ejemplo = JSON.parse(
  readFileSync(new URL('../../../assets/newsletter/ejemplo.json', import.meta.url), 'utf8'),
);

let env;
let enviados; // cada correo que "salió" hacia Resend
let fetchOriginal;
let resendFalla;

beforeEach(() => {
  env = {
    DB: d1Falso(),
    RESEND_API_KEY: 're_prueba',
    ADMIN_TOKEN: 'clave-admin-de-prueba',
    REMITENTE: 'Pulso <n@ejemplo.com>',
    URL_PUBLICA: BASE,
    LIMITE_DIARIO: '100',
  };
  enviados = [];
  resendFalla = false;
  fetchOriginal = globalThis.fetch;
  globalThis.fetch = async (url, init) => {
    if (String(url) === 'https://api.resend.com/emails/batch') {
      if (resendFalla) return new Response('caído', { status: 500 });
      const lote = JSON.parse(init.body);
      assert.ok(lote.length <= 100, 'Resend acepta máximo 100 por lote');
      enviados.push(...lote);
      return Response.json({ data: lote.map((_, i) => ({ id: `m${i}` })) });
    }
    throw new Error(`fetch inesperado: ${url}`);
  };
});

afterEach(() => {
  globalThis.fetch = fetchOriginal;
});

const pedir = (ruta, { metodo = 'GET', cuerpo, clave } = {}) =>
  atender(
    new Request(BASE + ruta, {
      method: metodo,
      headers: {
        'Content-Type': 'application/json',
        ...(clave ? { Authorization: `Bearer ${clave}` } : {}),
      },
      body: cuerpo === undefined ? undefined : JSON.stringify(cuerpo),
    }),
    env,
  );

const suscribirApp = (email, extra = {}) =>
  pedir('/suscribir', {
    metodo: 'POST',
    cuerpo: {
      email,
      autorizacion_datos: true,
      ley: '1581 de 2012',
      fecha_autorizacion: '2026-12-23T21:00:00Z',
      origen: 'app',
      ...extra,
    },
  });

const tokenDe = (email) =>
  env.DB.raw.prepare('SELECT token FROM suscriptores WHERE email = ?').get(email).token;

async function suscribirYConfirmar(email) {
  await suscribirApp(email);
  const r = await pedir(`/confirmar?t=${tokenDe(email)}`, { metodo: 'POST' });
  assert.equal(r.status, 200);
}

const aprobada = { ...ejemplo, estado: 'APROBADA' };

test('suscribirse manda un correo de confirmación y guarda la autorización', async () => {
  const r = await suscribirApp('Ana@Correo.com ');
  assert.equal(r.status, 202);
  assert.equal(enviados.length, 1);
  assert.deepEqual(enviados[0].to, ['ana@correo.com']);
  assert.match(enviados[0].subject, /Confirma/);
  const fila = env.DB.raw.prepare('SELECT * FROM suscriptores').get();
  assert.equal(fila.estado, 'pendiente');
  assert.equal(fila.ley, '1581 de 2012');
  assert.equal(fila.fecha_autorizacion, '2026-12-23T21:00:00Z');
  assert.match(fila.autorizacion_texto, /Ley 1581/);
  assert.ok(enviados[0].html.includes(`${BASE}/confirmar?t=${fila.token}`));
});

test('sin autorización o con un correo inválido no se guarda nada', async () => {
  assert.equal((await suscribirApp('ana@correo.com', { autorizacion_datos: false })).status, 400);
  assert.equal((await suscribirApp('no-es-correo')).status, 400);
  assert.equal(env.DB.raw.prepare('SELECT COUNT(*) n FROM suscriptores').get().n, 0);
  assert.equal(enviados.length, 0);
});

test('pedir dos veces seguidas no manda dos confirmaciones', async () => {
  await suscribirApp('ana@correo.com');
  await suscribirApp('ana@correo.com');
  assert.equal(enviados.length, 1);
});

test('abrir el enlace (GET) no confirma: hace falta tocar el botón', async () => {
  await suscribirApp('ana@correo.com');
  const t = tokenDe('ana@correo.com');
  const pag = await pedir(`/confirmar?t=${t}`);
  assert.match(await pag.text(), /<form method="post"/);
  assert.equal(env.DB.raw.prepare('SELECT estado FROM suscriptores').get().estado, 'pendiente');
  await pedir(`/confirmar?t=${t}`, { metodo: 'POST' });
  assert.equal(env.DB.raw.prepare('SELECT estado FROM suscriptores').get().estado, 'activo');
});

test('una edición aprobada solo llega a quien confirmó, una sola vez, con enlace de baja', async () => {
  await suscribirYConfirmar('ana@correo.com');
  await suscribirApp('sin.confirmar@correo.com');
  enviados = [];

  const r = await pedir('/enviar', { metodo: 'POST', cuerpo: aprobada, clave: env.ADMIN_TOKEN });
  assert.equal(r.status, 202);
  assert.equal(enviados.length, 1);
  const m = enviados[0];
  assert.deepEqual(m.to, ['ana@correo.com']);
  assert.ok(m.subject.startsWith(ejemplo.titulo));
  const baja = `${BASE}/baja?t=${tokenDe('ana@correo.com')}`;
  assert.equal(m.headers['List-Unsubscribe'], `<${baja}>`);
  assert.equal(m.headers['List-Unsubscribe-Post'], 'List-Unsubscribe=One-Click');
  assert.ok(m.html.includes(baja));
  assert.match(m.html, /No es una recomendación de inversión/);

  // Mandarla otra vez no repite correos.
  await pedir('/enviar', { metodo: 'POST', cuerpo: aprobada, clave: env.ADMIN_TOKEN });
  assert.equal(enviados.length, 1);
});

test('no se envía una edición rechazada ni sin la clave', async () => {
  await suscribirYConfirmar('ana@correo.com');
  enviados = [];
  const sinClave = await pedir('/enviar', { metodo: 'POST', cuerpo: aprobada });
  assert.equal(sinClave.status, 401);
  const malaClave = await pedir('/enviar', { metodo: 'POST', cuerpo: aprobada, clave: 'otra-clave-de-prueba!' });
  assert.equal(malaClave.status, 401);
  const rechazada = await pedir('/enviar', {
    metodo: 'POST',
    cuerpo: { ...ejemplo, estado: 'RECHAZADA' },
    clave: env.ADMIN_TOKEN,
  });
  assert.equal(rechazada.status, 422);
  assert.equal(enviados.length, 0);
});

test('darse de baja borra el correo y no vuelve a recibir nada', async () => {
  await suscribirYConfirmar('ana@correo.com');
  const t = tokenDe('ana@correo.com');
  const r = await pedir(`/baja?t=${t}`, { metodo: 'POST' });
  assert.equal(r.status, 200);
  assert.equal(env.DB.raw.prepare('SELECT COUNT(*) n FROM suscriptores').get().n, 0);
  enviados = [];
  await pedir('/enviar', { metodo: 'POST', cuerpo: aprobada, clave: env.ADMIN_TOKEN });
  assert.equal(enviados.length, 0);
});

test('respeta el cupo diario y sigue al otro día', async () => {
  env.LIMITE_DIARIO = '3';
  for (const n of [1, 2, 3]) await suscribirYConfirmar(`p${n}@correo.com`);
  // Las 3 confirmaciones ya gastaron el cupo de hoy.
  enviados = [];
  const r = await pedir('/enviar', { metodo: 'POST', cuerpo: aprobada, clave: env.ADMIN_TOKEN });
  assert.equal(r.status, 202);
  assert.equal(enviados.length, 0);
  assert.equal(env.DB.raw.prepare('SELECT COUNT(*) n FROM ediciones').get().n, 1);

  // Al otro día (simulado borrando el contador) el disparador programado sigue.
  env.DB.raw.exec('DELETE FROM cupo_diario');
  const res = await procesarCola(env);
  assert.equal(res.enviados, 3);
  assert.equal(new Set(enviados.map((m) => m.to[0])).size, 3);
});

test('si Resend falla no se marca como enviado y se reintenta', async () => {
  await suscribirYConfirmar('ana@correo.com');
  enviados = [];
  resendFalla = true;
  await assert.rejects(pedir('/enviar', { metodo: 'POST', cuerpo: aprobada, clave: env.ADMIN_TOKEN }));
  assert.equal(env.DB.raw.prepare('SELECT COUNT(*) n FROM ediciones').get().n, 1);
  assert.equal(env.DB.raw.prepare('SELECT COUNT(*) n FROM entregas').get().n, 0);
  resendFalla = false;
  await procesarCola(env);
  assert.equal(enviados.length, 1);
});

test('quien se suscribe después de poner la edición en cola espera a la siguiente', async () => {
  await pedir('/enviar', { metodo: 'POST', cuerpo: aprobada, clave: env.ADMIN_TOKEN });
  // La edición se puso en cola hace un minuto.
  env.DB.raw.exec(`UPDATE ediciones SET creada = '${new Date(Date.now() - 60_000).toISOString()}'`);
  await suscribirYConfirmar('nuevo@correo.com');
  enviados = [];
  await procesarCola(env);
  assert.equal(enviados.length, 0);
});

test('estado pide clave y cuenta suscritos', async () => {
  await suscribirYConfirmar('ana@correo.com');
  await suscribirApp('b@correo.com');
  assert.equal((await pedir('/estado')).status, 401);
  const e = await (await pedir('/estado', { clave: env.ADMIN_TOKEN })).json();
  assert.equal(e.activos, 1);
  assert.equal(e.pendientes, 1);
});

test('la plantilla escapa el contenido y no deja enlaces peligrosos', () => {
  const ed = {
    ...aprobada,
    titulo: '<script>alert(1)</script>',
    cierre: 'Hola **mundo** <img src=x onerror=alert(1)>',
  };
  const { html, texto } = correoEdicion(ed, { bajaUrl: 'javascript:alert(1)', appUrl: 'http://inseguro.com' });
  assert.ok(!html.includes('<script>'));
  assert.ok(!html.includes('<img'));
  assert.ok(html.includes('<strong>mundo</strong>'));
  assert.ok(!html.includes('javascript:'));
  assert.ok(!html.includes('http://inseguro.com'));
  assert.ok(texto.includes('Hola mundo'));
});
