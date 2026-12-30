// Lecturas del dólar, solo para Jhon.
//   node scripts/dolar.js dolar.json               revisa; no publica
//   node scripts/dolar.js dolar.json --publicar    la publica detrás del enlace secreto
//   node scripts/dolar.js --copiar-enlace          copia el enlace al portapapeles (Mac)
//   node scripts/dolar.js --para-la-app            deja el archivo para compilar la versión personal
//   node scripts/dolar.js --cambiar-clave          el enlace anterior deja de servir
// La clave se crea en el Mac, nunca se muestra en pantalla y no entra al repositorio.
import { spawnSync } from 'node:child_process';
import { randomBytes } from 'node:crypto';
import { chmodSync, existsSync, mkdirSync, readFileSync, readdirSync, rmSync, writeFileSync } from 'node:fs';
import { join } from 'node:path';
import { pathToFileURL } from 'node:url';
import { copiarAudios, leerGuardada } from './newsletter.js';
import { comprobar, correr, datos, esFecha, leerJson, subir } from './comun.js';

const MAX_LECTURAS = 60;

/** Exige lo mismo que la app: version, generado, periodo y cierre. */
export function revisarLectura(l) {
  if (l === null || typeof l !== 'object' || Array.isArray(l)) {
    throw new Error('El archivo no es una lectura del dólar.');
  }
  if (l.version !== 1) throw new Error('La lectura debe ser "version": 1.');
  if (typeof l.generado !== 'string' || Number.isNaN(Date.parse(l.generado)) ||
      !/(Z|[+-]\d{2}:\d{2})$/.test(l.generado)) {
    throw new Error('Falta "generado" (fecha y hora con zona).');
  }
  const p = l.periodo;
  if (!['semana', 'dia'].includes(p?.tipo) || !esFecha(p.desde) || !esFecha(p.hasta)) {
    throw new Error('Falta "periodo" (tipo, desde y hasta).');
  }
  if (typeof l.cierre !== 'number' || !Number.isFinite(l.cierre)) {
    throw new Error('Falta "cierre".');
  }
  return l;
}

/** Une la lectura al historial, sin repetir y de la más nueva a la más vieja. */
export function unir(historial, lectura) {
  return [lectura, ...historial.filter((x) => x.generado !== lectura.generado)]
    .sort((a, b) => Date.parse(b.generado) - Date.parse(a.generado))
    .slice(0, MAX_LECTURAS);
}

function guardarPrivado(archivo, texto) {
  writeFileSync(archivo, texto, { mode: 0o600 });
  chmodSync(archivo, 0o600);
}

/** Ediciones que Jhon revisa antes de publicarlas (scripts/para-revisar.js). */
export function armarPrivado(base, historial) {
  const privado = join(base, 'privado');
  const origen = join(base, 'ediciones');
  const ediciones = (existsSync(origen) ? readdirSync(origen) : [])
    .filter((f) => /^newsletter-\d{4}-\d{2}-\d{2}\.json$/.test(f))
    .sort()
    .reverse()
    .map((f) => leerGuardada(origen, f));
  rmSync(privado, { recursive: true, force: true });
  mkdirSync(privado, { recursive: true, mode: 0o700 });
  writeFileSync(join(privado, 'dolar.json'), JSON.stringify(historial[0]));
  writeFileSync(join(privado, 'historial.json'), JSON.stringify(historial));
  writeFileSync(join(privado, 'ediciones.json'), JSON.stringify({ ediciones }));
  copiarAudios(origen, privado, ediciones);
  return ediciones;
}

export async function publicar(base, historial) {
  // Las dos carpetas van separadas: la clave no puede subirse como archivo.
  const ediciones = armarPrivado(base, historial);
  const privado = join(base, 'privado');
  const claveArchivo = join(base, 'clave.json');
  if (!existsSync(claveArchivo)) {
    guardarPrivado(claveArchivo, JSON.stringify({ CLAVE: randomBytes(32).toString('base64url') }));
  }
  const { CLAVE } = leerJson(claveArchivo);
  const url = subir('dolar', privado, ['--secrets-file', claveArchivo]);
  const enlace = `${url}/${CLAVE}/historial.json`;
  guardarPrivado(join(base, 'enlace.txt'), enlace);

  const bien = await comprobar(enlace, async (r) =>
    r.ok && (await r.json())[0]?.generado === historial[0].generado);
  if (!bien) throw new Error('Se subió, pero el enlace todavía no entrega la lectura. Revísalo.');
  const secreta = (f) => `${url}/${CLAVE}/${f}`;
  if (!(await comprobar(secreta('ediciones.json'), async (r) =>
    r.ok && (await r.json()).ediciones.length === ediciones.length))) {
    throw new Error('Se subió, pero las ediciones para revisar no se ven todavía.');
  }
  const audios = ediciones.map((e) => e.audio).filter(Boolean);
  for (const a of audios) {
    if (!(await comprobar(secreta(a), (r) => r.ok && r.headers.get('content-type') === 'audio/mp4'))) {
      throw new Error('Se subió, pero el audio no se puede bajar todavía.');
    }
  }
  for (const ruta of ['dolar.json', 'historial.json', 'clave-equivocada/dolar.json',
    'ediciones.json', 'clave-equivocada/ediciones.json', ...audios]) {
    if (!(await comprobar(`${url}/${ruta}`, (r) => r.status === 404, { intentos: 2 }))) {
      throw new Error('ATENCIÓN: sin la clave no respondió "No existe". Revísalo antes de usarlo.');
    }
  }
  console.log('Publicada y comprobada: con el enlace se ve, sin la clave no.');
}

function copiarEnlace(base) {
  const archivo = join(base, 'enlace.txt');
  if (!existsSync(archivo)) throw new Error('Todavía no hay enlace: primero hay que publicar.');
  const r = spawnSync('sh', ['-c', 'pbcopy < "$1"', 'sh', archivo]);
  if (r.status !== 0) throw new Error(`No se pudo copiar. El enlace está en ${archivo}`);
  console.log('Enlace copiado. Pégalo en la app: Dólar, botón de enlace.');
}

/** Archivo para `flutter build --dart-define-from-file=…`: la app sale con el enlace puesto. */
function prepararApp(base) {
  const archivo = join(base, 'enlace.txt');
  if (!existsSync(archivo)) throw new Error('Todavía no hay enlace: primero hay que publicar.');
  const DOLAR_URL = readFileSync(archivo, 'utf8').trim();
  const salida = join(base, 'app.json');
  guardarPrivado(salida, JSON.stringify({ VERSION: 'personal', DOLAR_URL }));
  console.log(`Listo. Compila la versión personal con: --dart-define-from-file=${salida}`);
}

export async function main(args) {
  const base = join(datos(), 'dolar');
  const guardado = join(base, 'historial.json');
  const historial = existsSync(guardado) ? leerJson(guardado) : [];
  const [primero, opcion] = args;

  if (args.length === 1 && primero === '--copiar-enlace') return copiarEnlace(base);
  if (args.length === 1 && primero === '--para-la-app') return prepararApp(base);
  if (args.length === 1 && primero === '--cambiar-clave') {
    if (!historial.length) throw new Error('Todavía no hay nada publicado.');
    rmSync(join(base, 'clave.json'), { force: true });
    await publicar(base, historial);
    console.log('El enlace anterior ya no sirve. Copia el nuevo con --copiar-enlace.');
    return;
  }
  if (!primero || primero.startsWith('--') || args.length > 2 ||
      (args.length === 2 && opcion !== '--publicar')) {
    throw new Error('Uso: node scripts/dolar.js dolar.json [--publicar] | --copiar-enlace | --para-la-app | --cambiar-clave');
  }
  const lectura = revisarLectura(leerJson(primero));
  console.log(`Lectura del ${lectura.generado}`);
  if (args.length === 1) {
    console.log('Revisada. No se publicó nada.');
    return;
  }
  const nuevo = unir(historial, lectura);
  mkdirSync(base, { recursive: true, mode: 0o700 });
  guardarPrivado(guardado, JSON.stringify(nuevo));
  await publicar(base, nuevo);
}

if (import.meta.url === pathToFileURL(process.argv[1] ?? '').href) correr(main);
