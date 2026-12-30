// Pone en cola una edición APROBADA para enviarla por correo a los suscritos.
// Lo corre el agente de la newsletter (o GitHub Actions) después de publicarla.
//
//   CORREO_URL=https://pulso-newsletter-correo.xxx.workers.dev \
//   CORREO_ADMIN_TOKEN=... node scripts/enviar-edicion.js salidas/newsletter-2026-12-26.json
import { readFileSync } from 'node:fs';

const [archivo] = process.argv.slice(2);
const url = process.env.CORREO_URL;
const clave = process.env.CORREO_ADMIN_TOKEN;
if (!archivo || !url || !clave) {
  console.error('Uso: CORREO_URL=… CORREO_ADMIN_TOKEN=… node scripts/enviar-edicion.js edicion.json');
  process.exit(2);
}
const ed = JSON.parse(readFileSync(archivo, 'utf8'));
if (ed.estado !== 'APROBADA') {
  console.error(`La edición ${ed.fecha} no está APROBADA: no se envía.`);
  process.exit(1);
}
const r = await fetch(`${url.replace(/\/+$/, '')}/enviar`, {
  method: 'POST',
  headers: { Authorization: `Bearer ${clave}`, 'Content-Type': 'application/json' },
  body: JSON.stringify(ed),
});
const cuerpo = await r.text();
console.log(r.status, cuerpo);
process.exit(r.ok ? 0 : 1);
