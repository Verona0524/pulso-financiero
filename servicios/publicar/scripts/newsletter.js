// Newsletter pública.
//   node scripts/newsletter.js edicion.json                        revisa y muestra; no publica
//   node scripts/newsletter.js edicion.json --publicar 2026-12-23  publica esa edición
//        … --publicar 2026-12-23 --audio voz.m4a                 con botón Escuchar
//   node scripts/newsletter.js --retirar 2026-12-23                la quita de internet
// Publicar exige repetir la fecha: es la edición que Jhon aprobó, y ninguna otra.
import { copyFileSync, existsSync, mkdirSync, readdirSync, rmSync, writeFileSync } from 'node:fs';
import { join } from 'node:path';
import { pathToFileURL } from 'node:url';
import { comprobar, correr, datos, esFecha, leerJson, nombreAudio, subir } from './comun.js';

const MAX_EDICIONES = 52;
export const ES_AUDIO = /^audio-\d{4}-\d{2}-\d{2}-[0-9a-f]{8}\.m4a$/;
const CAMPOS = [
  'version', 'fecha', 'estado', 'titulo', 'subtitulo', 'semana_en_3_lineas',
  'dolar', 'empresas', 'leccion', 'cierre',
];
/** Campos de la lectura personal del dólar: nunca salen en lo público. */
const PERSONALES = new Set(['senal', 'confianza', 'texto_md']);

function buscarPersonal(v) {
  if (Array.isArray(v)) return v.map(buscarPersonal).find(Boolean);
  if (v === null || typeof v !== 'object') return undefined;
  for (const [k, x] of Object.entries(v)) {
    const malo = PERSONALES.has(k) ? k : buscarPersonal(x);
    if (malo) return malo;
  }
  return undefined;
}

/** Devuelve la edición solo con los campos públicos, o lanza un error claro. */
export function revisarEdicion(ed) {
  if (ed === null || typeof ed !== 'object' || Array.isArray(ed)) {
    throw new Error('El archivo no es una edición.');
  }
  if (!esFecha(ed.fecha)) throw new Error('Falta "fecha" (AAAA-MM-DD) en la edición.');
  if (ed.estado !== 'APROBADA') {
    throw new Error(`La edición ${ed.fecha} no está APROBADA por el revisor: no se publica.`);
  }
  if (typeof ed.titulo !== 'string' || !ed.titulo.trim()) throw new Error('Falta "titulo".');
  if (!Array.isArray(ed.empresas) || !ed.empresas.length) {
    throw new Error('La edición no trae "empresas".');
  }
  const personal = buscarPersonal(ed);
  if (personal) {
    throw new Error(`Trae "${personal}", que es de la lectura personal del dólar: no se publica.`);
  }
  return Object.fromEntries(CAMPOS.filter((k) => k in ed).map((k) => [k, ed[k]]));
}

/** Lee una edición guardada; conserva su audio solo si el archivo está al lado. */
export function leerGuardada(origen, archivo) {
  const cruda = leerJson(join(origen, archivo));
  const ed = revisarEdicion(cruda);
  if (ES_AUDIO.test(cruda.audio ?? '') && existsSync(join(origen, cruda.audio))) {
    ed.audio = cruda.audio;
  }
  return ed;
}

/** Guarda la edición (y su audio) para publicarla. */
export function guardarEdicion(origen, ed, audio) {
  mkdirSync(origen, { recursive: true, mode: 0o700 });
  const extra = {};
  if (audio) {
    extra.audio = nombreAudio(audio, ed.fecha);
    copyFileSync(audio, join(origen, extra.audio));
  }
  writeFileSync(join(origen, `newsletter-${ed.fecha}.json`), JSON.stringify({ ...ed, ...extra }));
}

/** Copia a [destino] los audios que usan las [ediciones]. */
export function copiarAudios(origen, destino, ediciones) {
  for (const e of ediciones) {
    if (e.audio) copyFileSync(join(origen, e.audio), join(destino, e.audio));
  }
}

/** Reescribe feed.json con las ediciones guardadas, de la más nueva a la más vieja. */
export function armarFeed(origen, publico) {
  const ediciones = readdirSync(origen)
    .filter((f) => /^newsletter-\d{4}-\d{2}-\d{2}\.json$/.test(f))
    .sort()
    .reverse()
    .slice(0, MAX_EDICIONES)
    .map((f) => leerGuardada(origen, f));
  // La carpeta pública se rehace entera: solo sale lo que se escribe aquí.
  rmSync(publico, { recursive: true, force: true });
  mkdirSync(publico, { recursive: true });
  copiarAudios(origen, publico, ediciones);
  writeFileSync(join(publico, 'feed.json'), JSON.stringify({ ediciones }));
  writeFileSync(join(publico, '_headers'), '/feed.json\n  Cache-Control: public, max-age=300\n');
  return ediciones;
}

async function publicar(origen, publico) {
  const ediciones = armarFeed(origen, publico);
  const url = `${subir('newsletter', publico)}/feed.json`;
  const fechas = ediciones.map((e) => e.fecha).join();
  const bien = await comprobar(url, async (r) => {
    if (!r.ok) return false;
    return (await r.json()).ediciones.map((e) => e.fecha).join() === fechas;
  });
  if (!bien) throw new Error(`Se subió, pero ${url} todavía no muestra lo esperado. Revísala.`);
  console.log(`Publicada y comprobada: ${url}`);
  console.log(`Ediciones visibles para todos: ${ediciones.map((e) => e.fecha).join(', ') || 'ninguna'}`);
}

export async function main(args) {
  const origen = join(datos(), 'newsletter', 'ediciones');
  const publico = join(datos(), 'newsletter', 'publico');
  const ruta = (fecha) => join(origen, `newsletter-${fecha}.json`);

  if (args[0] === '--retirar' && args.length === 2) {
    if (!esFecha(args[1]) || !existsSync(ruta(args[1]))) {
      throw new Error(`No hay una edición publicada del ${args[1]}.`);
    }
    rmSync(ruta(args[1]));
    await publicar(origen, publico);
    return;
  }
  const [archivo, opcion, fecha, conAudio, audio] = args;
  if (!archivo || archivo.startsWith('--') || ![1, 3, 5].includes(args.length) ||
      (args.length >= 3 && opcion !== '--publicar') ||
      (args.length === 5 && conAudio !== '--audio')) {
    throw new Error('Uso: node scripts/newsletter.js edicion.json [--publicar AAAA-MM-DD [--audio voz.m4a]]\n' +
      '     node scripts/newsletter.js --retirar AAAA-MM-DD');
  }
  const ed = revisarEdicion(leerJson(archivo));
  console.log(`Edición ${ed.fecha}: ${ed.titulo}`);
  console.log(`Empresas: ${ed.empresas.map((e) => e.ticker ?? e.nombre).join(', ')}`);
  if (args.length === 1) {
    console.log(`Revisada. No se publicó nada. Para publicarla: --publicar ${ed.fecha}`);
    return;
  }
  if (fecha !== ed.fecha) {
    throw new Error(`Pediste publicar la del ${fecha}, pero el archivo es la del ${ed.fecha}.`);
  }
  guardarEdicion(origen, ed, audio);
  await publicar(origen, publico);
}

if (import.meta.url === pathToFileURL(process.argv[1] ?? '').href) correr(main);
