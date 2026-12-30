// Entrega las lecturas del dólar solo a quien trae la clave en la dirección:
//   https://pulso-dolar.<cuenta>.workers.dev/<CLAVE>/dolar.json
// En la misma dirección van las ediciones que revisa antes de publicarlas, con su audio.
// Todo lo demás responde 404, sin decir si la clave o el archivo están mal.
const ARCHIVOS = new Set(['dolar.json', 'historial.json', 'ediciones.json']);
const AUDIO = /^audio-\d{4}-\d{2}-\d{2}-[0-9a-f]{8}\.m4a$/;

const huella = async (texto) =>
  new Uint8Array(await crypto.subtle.digest('SHA-256', new TextEncoder().encode(texto)));

/** Compara sin que el tiempo de respuesta dé pistas de la clave. */
async function iguales(a, b) {
  const [x, y] = await Promise.all([huella(a), huella(b)]);
  let dif = 0;
  for (let i = 0; i < x.length; i++) dif |= x[i] ^ y[i];
  return dif === 0;
}

const noExiste = () =>
  new Response('No existe', { status: 404, headers: { 'Cache-Control': 'no-store' } });

export default {
  async fetch(req, env) {
    // Sin clave configurada (o muy corta) no se entrega nada.
    if (!env.CLAVE || env.CLAVE.length < 32) return noExiste();
    if (req.method !== 'GET' && req.method !== 'HEAD') return noExiste();
    const url = new URL(req.url);
    const [clave, archivo, ...resto] = url.pathname.slice(1).split('/');
    const valida = await iguales(clave, env.CLAVE);
    const esAudio = AUDIO.test(archivo ?? '');
    if (!valida || resto.length || !(esAudio || ARCHIVOS.has(archivo))) return noExiste();

    const r = await env.ASSETS.fetch(new URL(`/${archivo}`, url.origin));
    if (r.status !== 200) return noExiste();
    return new Response(r.body, {
      headers: {
        'Content-Type': esAudio ? 'audio/mp4' : 'application/json; charset=utf-8',
        'Cache-Control': 'private, no-store',
        'X-Robots-Tag': 'noindex',
      },
    });
  },
};
