// Una edición solo para Jhon, en su dirección secreta: la ve y la oye en su app
// antes de decidir si se publica. No toca la newsletter pública.
//   node scripts/para-revisar.js edicion.json [--audio voz.m4a]
//   node scripts/para-revisar.js --quitar 2026-12-29
import { existsSync, rmSync } from 'node:fs';
import { join } from 'node:path';
import { pathToFileURL } from 'node:url';
import { correr, datos, esFecha, leerJson } from './comun.js';
import { publicar } from './dolar.js';
import { guardarEdicion, revisarEdicion } from './newsletter.js';

export async function main(args) {
  const base = join(datos(), 'dolar');
  const origen = join(base, 'ediciones');
  const guardado = join(base, 'historial.json');
  if (!existsSync(guardado)) throw new Error('Primero hay que publicar una lectura del dólar.');

  const [archivo, opcion, audio] = args;
  if (args.length === 2 && archivo === '--quitar') {
    const ruta = join(origen, `newsletter-${opcion}.json`);
    if (!esFecha(opcion) || !existsSync(ruta)) throw new Error(`No hay una edición del ${opcion}.`);
    rmSync(ruta);
  } else if (archivo && !archivo.startsWith('--') &&
      (args.length === 1 || (args.length === 3 && opcion === '--audio'))) {
    const ed = revisarEdicion(leerJson(archivo));
    guardarEdicion(origen, ed, audio);
    console.log(`Para revisar: ${ed.fecha}, ${ed.titulo}${audio ? ' (con audio)' : ''}`);
  } else {
    throw new Error('Uso: node scripts/para-revisar.js edicion.json [--audio voz.m4a] | --quitar AAAA-MM-DD');
  }
  await publicar(base, leerJson(guardado));
}

if (import.meta.url === pathToFileURL(process.argv[1] ?? '').href) correr(main);
