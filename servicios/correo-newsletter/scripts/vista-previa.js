// Genera vista-previa.html con el correo de una edición, sin enviar nada.
// Uso: node scripts/vista-previa.js [edicion.json]
import { readFileSync, writeFileSync } from 'node:fs';
import { correoEdicion } from '../src/plantilla.js';

const archivo = process.argv[2] ?? new URL('../../../assets/newsletter/ejemplo.json', import.meta.url);
const ed = JSON.parse(readFileSync(archivo, 'utf8'));
const { asunto, html } = correoEdicion(ed, { bajaUrl: 'https://ejemplo.workers.dev/baja?t=VISTA-PREVIA' });
writeFileSync('vista-previa.html', html);
console.log(`Asunto: ${asunto}\nGuardado en vista-previa.html`);
