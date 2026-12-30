import { test, beforeEach, afterEach } from 'node:test';
import assert from 'node:assert/strict';
import { spawnSync } from 'node:child_process';
import {
  chmodSync, existsSync, mkdirSync, mkdtempSync, readFileSync, readdirSync, rmSync, statSync, writeFileSync,
} from 'node:fs';
import { tmpdir } from 'node:os';
import { join } from 'node:path';
import { fileURLToPath } from 'node:url';
import worker from '../dolar/src/index.js';
import { armarFeed, revisarEdicion } from '../scripts/newsletter.js';
import { revisarLectura, unir } from '../scripts/dolar.js';

const guion = (n) => fileURLToPath(new URL(`../scripts/${n}.js`, import.meta.url));
const ejemplo = JSON.parse(
  readFileSync(new URL('../../../assets/newsletter/ejemplo.json', import.meta.url), 'utf8'),
);
const lectura = {
  version: 1,
  generado: '2026-12-18T14:05:00-05:00',
  periodo: { tipo: 'semana', desde: '2026-12-14', hasta: '2026-12-18' },
  cierre: 3488.99,
  senal: 'ESPERAR',
};

let dir;
beforeEach(() => { dir = mkdtempSync(join(tmpdir(), 'pulso-')); });
afterEach(() => rmSync(dir, { recursive: true, force: true }));

/** Corre un guion con un `npx` falso que anota sus argumentos y falla: nada sale a internet. */
function correr(nombre, ...args) {
  const bin = join(dir, 'bin');
  mkdirSync(bin, { recursive: true });
  writeFileSync(join(bin, 'npx'), `#!/bin/sh\necho "$@" > "${dir}/npx.txt"\nexit 1\n`);
  chmodSync(join(bin, 'npx'), 0o755);
  return spawnSync(process.execPath, [guion(nombre), ...args], {
    encoding: 'utf8',
    env: { ...process.env, PATH: `${bin}:${process.env.PATH}`, PULSO_DATOS: join(dir, 'datos') },
  });
}
const archivo = (nombre, contenido) => {
  const f = join(dir, nombre);
  writeFileSync(f, JSON.stringify(contenido));
  return f;
};
const subio = () => existsSync(join(dir, 'npx.txt'));

test('la edición de ejemplo pasa y solo salen los campos públicos', () => {
  const ed = revisarEdicion({ ...ejemplo, notas_internas: 'no debe salir' });
  assert.equal(ed.fecha, ejemplo.fecha);
  assert.ok(!('notas_internas' in ed));
});

test('no pasa una edición sin aprobar, incompleta ni con datos personales del dólar', () => {
  assert.throws(() => revisarEdicion({ ...ejemplo, estado: 'RECHAZADA' }), /no está APROBADA/);
  assert.throws(() => revisarEdicion({ ...ejemplo, fecha: '2026-13-40' }), /fecha/);
  assert.throws(() => revisarEdicion({ ...ejemplo, empresas: [] }), /empresas/);
  assert.throws(
    () => revisarEdicion({ ...ejemplo, dolar: { ...ejemplo.dolar, senal: 'COMPRAR' } }),
    /lectura personal/,
  );
  assert.throws(() => revisarEdicion(lectura));
});

test('el feed va de la más nueva a la más vieja y no arrastra otros archivos', () => {
  const origen = join(dir, 'ediciones');
  const publico = join(dir, 'publico');
  mkdirSync(origen);
  mkdirSync(publico);
  writeFileSync(join(publico, 'viejo.json'), '{}');
  writeFileSync(join(origen, 'dolar.json'), JSON.stringify(lectura));
  for (const fecha of ['2026-12-11', '2026-12-23']) {
    writeFileSync(join(origen, `newsletter-${fecha}.json`), JSON.stringify({ ...ejemplo, fecha }));
  }
  armarFeed(origen, publico);
  assert.deepEqual(readdirSync(publico).sort(), ['_headers', 'feed.json']);
  const feed = JSON.parse(readFileSync(join(publico, 'feed.json'), 'utf8'));
  assert.deepEqual(feed.ediciones.map((e) => e.fecha), ['2026-12-23', '2026-12-11']);
});

test('sin --publicar no se guarda ni se sube nada', () => {
  const n = correr('newsletter', archivo('e.json', ejemplo));
  const d = correr('dolar', archivo('d.json', lectura));
  assert.equal(n.status, 0, n.stderr);
  assert.equal(d.status, 0, d.stderr);
  assert.ok(!subio());
  assert.ok(!existsSync(join(dir, 'datos')));
});

test('publicar exige la fecha exacta de la edición aprobada', () => {
  const r = correr('newsletter', archivo('e.json', ejemplo), '--publicar', '2026-12-23');
  assert.equal(r.status, 1);
  assert.match(r.stderr, /el archivo es la del 2026-12-11/);
  assert.ok(!subio());
});

test('la newsletter sube solo su carpeta pública', () => {
  correr('newsletter', archivo('e.json', ejemplo), '--publicar', ejemplo.fecha);
  const orden = readFileSync(join(dir, 'npx.txt'), 'utf8');
  assert.match(orden, /newsletter\/wrangler\.jsonc --assets .*\/newsletter\/publico/);
  assert.doesNotMatch(orden, /dolar|secrets/);
});

test('la clave del dólar no se muestra ni entra en la carpeta que se sube', () => {
  const r = correr('dolar', archivo('d.json', lectura), '--publicar');
  const base = join(dir, 'datos', 'dolar');
  const { CLAVE } = JSON.parse(readFileSync(join(base, 'clave.json'), 'utf8'));
  assert.ok(CLAVE.length >= 43);
  assert.equal(statSync(join(base, 'clave.json')).mode & 0o777, 0o600);
  assert.ok(!(r.stdout + r.stderr).includes(CLAVE));
  assert.ok(!readFileSync(join(dir, 'npx.txt'), 'utf8').includes(CLAVE));
  assert.deepEqual(readdirSync(join(base, 'privado')).sort(),
    ['dolar.json', 'ediciones.json', 'historial.json']);
});

test('el archivo para compilar la app lleva el enlace, privado y sin mostrarlo', () => {
  const base = join(dir, 'datos', 'dolar');
  mkdirSync(base, { recursive: true });
  assert.equal(correr('dolar', '--para-la-app').status, 1);
  const enlace = 'https://pulso-dolar.x.workers.dev/SECRETO/historial.json';
  writeFileSync(join(base, 'enlace.txt'), enlace);
  const r = correr('dolar', '--para-la-app');
  assert.equal(r.status, 0, r.stderr);
  assert.ok(!r.stdout.includes('SECRETO'));
  const app = join(base, 'app.json');
  assert.deepEqual(JSON.parse(readFileSync(app, 'utf8')), { VERSION: 'personal', DOLAR_URL: enlace });
  assert.equal(statSync(app).mode & 0o777, 0o600);
});

test('el historial no repite lecturas y pone primero la más nueva', () => {
  const vieja = { ...lectura, generado: '2026-12-11T14:05:00-05:00' };
  const h = unir(unir([lectura], vieja), { ...lectura, cierre: 1 });
  assert.deepEqual(h.map((x) => x.generado), [lectura.generado, vieja.generado]);
  assert.equal(h[0].cierre, 1);
  assert.throws(() => revisarLectura({ ...lectura, cierre: undefined }), /cierre/);
});

test('el dólar solo se entrega con la clave correcta', async () => {
  const CLAVE = 'k'.repeat(43);
  const env = { CLAVE, ASSETS: { fetch: async () => Response.json(lectura) } };
  const pedir = async (ruta, e = env, init) =>
    (await worker.fetch(new Request(`https://d.ejemplo.workers.dev${ruta}`, init), e)).status;
  assert.equal(await pedir(`/${CLAVE}/dolar.json`), 200);
  assert.equal(await pedir(`/${CLAVE}/historial.json`), 200);
  for (const ruta of ['/', '/dolar.json', '/mala/dolar.json', `/${CLAVE}`, `/${CLAVE}/otro.json`,
    `/${CLAVE}/x/dolar.json`, `/dolar.json?clave=${CLAVE}`]) {
    assert.equal(await pedir(ruta), 404, ruta);
  }
  assert.equal(await pedir(`/${CLAVE}/dolar.json`, env, { method: 'POST' }), 404);
  assert.equal(await pedir('/undefined/dolar.json', { ...env, CLAVE: undefined }), 404);
  assert.equal(await pedir('//dolar.json', { ...env, CLAVE: '' }), 404);
});

test('la edición para revisar lleva su audio y no entra al feed público', async () => {
  const { mkdtempSync, writeFileSync: w, readdirSync: ls, readFileSync: rd } = await import('node:fs');
  const { tmpdir } = await import('node:os');
  const { join: j } = await import('node:path');
  const { guardarEdicion, armarFeed: feed } = await import('../scripts/newsletter.js');
  const { armarPrivado } = await import('../scripts/dolar.js');
  const base = mkdtempSync(j(tmpdir(), 'pulso-'));
  const voz = j(base, 'voz.m4a');
  w(voz, Buffer.from('\0\0\0\x20ftypM4A audio'));
  const ed = (fecha) => ({ fecha, estado: 'APROBADA', titulo: 'T', empresas: [{ ticker: 'BCO' }] });
  guardarEdicion(j(base, 'ediciones'), ed('2026-12-29'), voz);
  const [e] = armarPrivado(base, [{ generado: 'x' }]);
  assert.match(e.audio, /^audio-2026-12-29-[0-9a-f]{8}\.m4a$/);
  assert.deepEqual(ls(j(base, 'privado')).sort(),
    [e.audio, 'dolar.json', 'ediciones.json', 'historial.json'].sort());
  guardarEdicion(j(base, 'pub'), ed('2026-12-23'));
  feed(j(base, 'pub'), j(base, 'publico'));
  const publico = rd(j(base, 'publico', 'feed.json'), 'utf8');
  assert.ok(!publico.includes('2026-12-29'));
  assert.ok(!publico.includes('audio'));
  w(voz, 'esto no es audio');
  assert.throws(() => guardarEdicion(j(base, 'pub'), ed('2026-12-23'), voz), /m4a/);
});
