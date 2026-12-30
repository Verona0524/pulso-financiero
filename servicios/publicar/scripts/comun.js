import { spawnSync } from 'node:child_process';
import { createHash } from 'node:crypto';
import { existsSync, readFileSync, statSync } from 'node:fs';
import { homedir } from 'node:os';
import { join, resolve } from 'node:path';
import { fileURLToPath } from 'node:url';

const WRANGLER = 'wrangler@4.177.0';

/** Dónde quedan los archivos que se publican; fuera del repositorio. */
export const datos = () => resolve(process.env.PULSO_DATOS ?? join(homedir(), 'pulso-publicacion'));

export const leerJson = (archivo) => JSON.parse(readFileSync(archivo, 'utf8'));

export const esFecha = (s) => {
  if (typeof s !== 'string' || !/^\d{4}-\d{2}-\d{2}$/.test(s)) return false;
  const d = new Date(`${s}T00:00:00Z`);
  return !Number.isNaN(d.getTime()) && d.toISOString().startsWith(s);
};

const MAX_AUDIO = 24 * 1024 * 1024; // Cloudflare acepta archivos de hasta 25 MB.

/** Revisa un audio .m4a y devuelve el nombre con el que se publica. */
export function nombreAudio(archivo, fecha) {
  if (!existsSync(archivo)) throw new Error(`No existe el audio ${archivo}.`);
  if (statSync(archivo).size > MAX_AUDIO) throw new Error('El audio pesa más de 24 MB.');
  const bytes = readFileSync(archivo);
  if (bytes.toString('latin1', 4, 8) !== 'ftyp') throw new Error('El audio debe ser .m4a.');
  // La huella cambia si se vuelve a grabar: así la app no usa uno viejo guardado.
  const huella = createHash('sha256').update(bytes).digest('hex').slice(0, 8);
  return `audio-${fecha}-${huella}.m4a`;
}

/** Sube [carpeta] al proyecto [proyecto] y devuelve su dirección. */
export function subir(proyecto, carpeta, extra = []) {
  const config = fileURLToPath(new URL(`../${proyecto}/wrangler.jsonc`, import.meta.url));
  const r = spawnSync(
    'npx',
    ['--yes', WRANGLER, 'deploy', '--config', config, '--assets', carpeta, ...extra],
    { encoding: 'utf8', stdio: ['inherit', 'pipe', 'inherit'] },
  );
  if (r.status !== 0) {
    console.error(r.stdout ?? '');
    throw new Error('Cloudflare no aceptó la publicación (detalle arriba).');
  }
  const url = r.stdout.match(/https:\/\/[a-z0-9.-]+\.workers\.dev/)?.[0];
  if (!url) throw new Error('Se subió, pero Cloudflare no devolvió la dirección. Revísala en el panel.');
  return url;
}

/** Pide [url] hasta que cumpla [sirve]; recién subido puede tardar un poco. */
export async function comprobar(url, sirve, { intentos = 6, espera = 5000 } = {}) {
  for (let i = 0; i < intentos; i++) {
    if (i) await new Promise((ok) => setTimeout(ok, espera));
    try {
      if (await sirve(await fetch(url, { cache: 'no-store' }))) return true;
    } catch {
      // Sin respuesta todavía: se reintenta.
    }
  }
  return false;
}

/** Ejecuta [fn] y muestra los errores sin volcado técnico. */
export async function correr(fn) {
  try {
    await fn(process.argv.slice(2));
  } catch (e) {
    console.error(e.message);
    process.exitCode = 1;
  }
}
