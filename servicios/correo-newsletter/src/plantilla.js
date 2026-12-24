// Convierte una edición (el mismo JSON que lee la app, ver
// docs/newsletter-json.md) en el correo HTML y en texto plano.
// Todo el contenido se escapa: el texto viene de la IA y no se confía en él.

export const ADVERTENCIA = [
  'Este boletín es un **análisis detallado** que preparamos desde la app para que lo **estudies y lo analices**. Tiene fines **educativos e informativos**.',
  '**No es una recomendación de inversión**, ni una invitación a comprar o vender acciones o divisas. Las etiquetas como "barata", "precio justo" o "sobrevalorada" son el resultado de un análisis, no una instrucción.',
  'Invertir tiene riesgos: puedes ganar o perder dinero, y lo que pasó antes no garantiza lo que pasará después.',
  '**Recuerda:** antes de comprar o vender cualquier acción, la decisión es **100 % tuya**. Investiga por tu cuenta y, si lo necesitas, consulta con un asesor financiero autorizado.',
];

export const NOTA_NO_ASESORIA =
  'Pulso Financiero no es una entidad vigilada por la Superintendencia Financiera de Colombia ni presta asesoría de inversión. Nada de lo que publicamos es una recomendación profesional en los términos del Decreto 2555 de 2010: no tiene en cuenta tu perfil de riesgo, tus objetivos ni tu situación financiera.';

const NARANJA = '#F26A21';
const ETIQUETAS = {
  SUBVALORADA: { texto: 'Subvalorada', color: '#1E8E5A' },
  PRECIO_JUSTO: { texto: 'Precio justo', color: '#8A8A8A' },
  SOBREVALORADA: { texto: 'Sobrevalorada', color: '#C0392B' },
};
const MESES = ['enero', 'febrero', 'marzo', 'abril', 'mayo', 'junio', 'julio',
  'agosto', 'septiembre', 'octubre', 'noviembre', 'diciembre'];

export function escapar(s) {
  return String(s ?? '')
    .replace(/&/g, '&amp;')
    .replace(/</g, '&lt;')
    .replace(/>/g, '&gt;')
    .replace(/"/g, '&quot;')
    .replace(/'/g, '&#39;');
}

/** Escapa y convierte **negrilla** en <strong>. */
export function negrilla(s) {
  return escapar(s).replace(/\*\*(.+?)\*\*/g, '<strong>$1</strong>');
}

function sinMarcas(s) {
  return String(s ?? '').replace(/\*\*(.+?)\*\*/g, '$1');
}

export function fechaLarga(iso) {
  const m = /^(\d{4})-(\d{2})-(\d{2})$/.exec(String(iso ?? ''));
  if (!m) return String(iso ?? '');
  return `${Number(m[3])} de ${MESES[Number(m[2]) - 1]} de ${m[1]}`;
}

function num(n, dec = 2) {
  if (typeof n !== 'number' || !Number.isFinite(n)) return '';
  return n.toLocaleString('es-CO', { minimumFractionDigits: dec, maximumFractionDigits: dec });
}

function pct(n) {
  if (typeof n !== 'number' || !Number.isFinite(n)) return '';
  return `${n > 0 ? '+' : n < 0 ? '−' : ''}${num(Math.abs(n), 1)} %`;
}

function colorCambio(n) {
  return typeof n === 'number' && n < 0 ? '#C0392B' : '#1E8E5A';
}

/** Un enlace solo se acepta si es https (evita javascript: y similares). */
function urlSegura(u) {
  try {
    const x = new URL(u);
    return x.protocol === 'https:' ? x.toString() : null;
  } catch {
    return null;
  }
}

function lista(items) {
  if (!Array.isArray(items) || !items.length) return '';
  return `<ul style="margin:6px 0 0 18px;padding:0">${items
    .map((t) => `<li style="margin:0 0 4px">${negrilla(t)}</li>`)
    .join('')}</ul>`;
}

function bloque(titulo, cuerpo) {
  return `<tr><td style="padding:20px 24px 0">
<h2 style="margin:0 0 8px;font-size:18px;font-weight:600;color:#111">${escapar(titulo)}</h2>
${cuerpo}
</td></tr>`;
}

function empresaHtml(e) {
  const et = ETIQUETAS[e.etiqueta] ?? null;
  const chip = et
    ? `<span style="display:inline-block;padding:2px 10px;border-radius:12px;background:${et.color};color:#fff;font-size:12px">${et.texto}</span>`
    : '';
  const moneda = escapar(e.moneda || 'USD');
  const escenarios = Array.isArray(e.valoracion?.escenarios)
    ? `<table role="presentation" cellpadding="0" cellspacing="0" style="margin-top:8px;font-size:13px;border-collapse:collapse">${e.valoracion.escenarios
        .map((s) => `<tr><td style="padding:2px 12px 2px 0;color:#555;text-transform:capitalize">${escapar(s.nombre)}</td><td style="padding:2px 0"><strong>${moneda} ${num(s.valor)}</strong></td></tr>`)
        .join('')}</table>`
    : '';
  return `<div style="border:1px solid #E6E6E6;border-radius:16px;padding:16px;margin:0 0 12px">
<div style="font-size:13px;color:#777">${escapar(e.ticker)} · ${escapar(e.mercado || '')}</div>
<div style="font-size:17px;font-weight:600;color:#111;margin:2px 0 6px">${escapar(e.nombre || e.ticker)} ${chip}</div>
<div style="font-size:15px">${moneda} ${num(e.precio)} <span style="color:${colorCambio(e.cambio_pct)}">${pct(e.cambio_pct)}</span></div>
${e.que_paso ? `<p style="margin:10px 0 0;font-size:14px;line-height:1.5">${negrilla(e.que_paso)}</p>` : ''}
${Array.isArray(e.lo_bueno) && e.lo_bueno.length ? `<div style="margin-top:10px;font-size:14px"><strong>Lo bueno</strong>${lista(e.lo_bueno)}</div>` : ''}
${Array.isArray(e.lo_que_preocupa) && e.lo_que_preocupa.length ? `<div style="margin-top:8px;font-size:14px"><strong>Lo que preocupa</strong>${lista(e.lo_que_preocupa)}</div>` : ''}
${escenarios}
</div>`;
}

/**
 * @param {object} ed edición
 * @param {{bajaUrl: string, appUrl?: string}} opc
 * @returns {{asunto: string, html: string, texto: string}}
 */
export function correoEdicion(ed, opc) {
  const baja = urlSegura(opc.bajaUrl);
  const app = opc.appUrl ? urlSegura(opc.appUrl) : null;
  const asunto = `${ed.titulo} · Pulso Financiero`;
  const filas = [];

  filas.push(`<tr><td style="padding:24px 24px 0">
<div style="font-size:12px;letter-spacing:.08em;text-transform:uppercase;color:${NARANJA};font-weight:600">Pulso Financiero · ${escapar(fechaLarga(ed.fecha))}</div>
<h1 style="margin:8px 0 4px;font-size:26px;font-weight:300;color:#111">${escapar(ed.titulo)}</h1>
${ed.subtitulo ? `<div style="font-size:15px;color:#555">${escapar(ed.subtitulo)}</div>` : ''}
</td></tr>`);

  if (Array.isArray(ed.semana_en_3_lineas) && ed.semana_en_3_lineas.length) {
    filas.push(bloque('La semana en 3 líneas', lista(ed.semana_en_3_lineas)));
  }

  if (ed.dolar) {
    const ind = Array.isArray(ed.dolar.indicadores) && ed.dolar.indicadores.length
      ? `<table role="presentation" cellpadding="0" cellspacing="0" width="100%" style="margin-top:10px;font-size:13px;border-collapse:collapse">${ed.dolar.indicadores
          .map((i) => `<tr><td style="padding:4px 0;border-bottom:1px solid #F0F0F0">${escapar(i.nombre)}</td><td style="padding:4px 0;border-bottom:1px solid #F0F0F0;text-align:right">${escapar(typeof i.valor === 'number' ? num(i.valor) : i.valor)}</td><td style="padding:4px 0 4px 10px;border-bottom:1px solid #F0F0F0;text-align:right;color:${colorCambio(i.cambio_pct)}">${pct(i.cambio_pct)}</td></tr>`)
          .join('')}</table>`
      : '';
    filas.push(bloque('El dólar en el mundo', `${ed.dolar.resumen ? `<p style="margin:0;font-size:14px;line-height:1.5">${negrilla(ed.dolar.resumen)}</p>` : ''}
${ed.dolar.que_significa ? `<p style="margin:10px 0 0;font-size:14px;line-height:1.5"><strong>Qué significa para ti:</strong> ${negrilla(ed.dolar.que_significa)}</p>` : ''}${ind}`));
  }

  if (Array.isArray(ed.empresas) && ed.empresas.length) {
    filas.push(bloque('Las empresas de la semana', ed.empresas.map(empresaHtml).join('')));
  }

  if (ed.leccion?.texto) {
    filas.push(bloque(ed.leccion.titulo || 'La lección de la semana',
      `<p style="margin:0;font-size:14px;line-height:1.5">${negrilla(ed.leccion.texto)}</p>`));
  }

  if (ed.cierre) {
    filas.push(`<tr><td style="padding:16px 24px 0"><p style="margin:0;font-size:14px;line-height:1.5">${negrilla(ed.cierre)}</p></td></tr>`);
  }

  if (app) {
    filas.push(`<tr><td style="padding:20px 24px 0"><a href="${escapar(app)}" style="display:inline-block;background:#111;color:#fff;text-decoration:none;padding:10px 20px;border-radius:22px;font-size:14px">Ver las gráficas en la app</a></td></tr>`);
  }

  filas.push(`<tr><td style="padding:24px 24px 0">
<div style="background:#FFF4EC;border-radius:16px;padding:14px 16px;font-size:12px;line-height:1.5;color:#444">
<div style="font-weight:600;margin-bottom:6px">⚠️ Antes de decidir</div>
${ADVERTENCIA.map((p) => `<p style="margin:0 0 6px">${negrilla(p)}</p>`).join('')}
<p style="margin:0">${escapar(NOTA_NO_ASESORIA)}</p>
</div></td></tr>`);

  filas.push(`<tr><td style="padding:16px 24px 24px;font-size:11px;line-height:1.5;color:#888">
Recibes este correo porque te suscribiste a la newsletter de Pulso Financiero y confirmaste tu dirección. Tratamos tu correo según la Ley 1581 de 2012 solo para enviarte la newsletter.
${baja ? `<a href="${escapar(baja)}" style="color:#888">Darme de baja</a> y borrar mi correo.` : ''}
</td></tr>`);

  const html = `<!DOCTYPE html><html lang="es"><head><meta charset="utf-8"><meta name="viewport" content="width=device-width,initial-scale=1"><title>${escapar(asunto)}</title></head>
<body style="margin:0;padding:0;background:#EFEFEF;font-family:Inter,Helvetica,Arial,sans-serif;color:#111">
<table role="presentation" width="100%" cellpadding="0" cellspacing="0" style="background:#EFEFEF"><tr><td align="center" style="padding:16px 8px">
<table role="presentation" width="100%" cellpadding="0" cellspacing="0" style="max-width:600px;background:#fff;border-radius:28px">
${filas.join('\n')}
</table></td></tr></table></body></html>`;

  const t = [];
  t.push(`PULSO FINANCIERO · ${fechaLarga(ed.fecha)}`, '', ed.titulo);
  if (ed.subtitulo) t.push(ed.subtitulo);
  if (Array.isArray(ed.semana_en_3_lineas)) {
    t.push('', 'LA SEMANA EN 3 LÍNEAS', ...ed.semana_en_3_lineas.map((l) => `- ${sinMarcas(l)}`));
  }
  if (ed.dolar) {
    t.push('', 'EL DÓLAR EN EL MUNDO', sinMarcas(ed.dolar.resumen));
    if (ed.dolar.que_significa) t.push(`Qué significa para ti: ${sinMarcas(ed.dolar.que_significa)}`);
  }
  for (const e of ed.empresas ?? []) {
    t.push('', `${e.ticker} · ${e.nombre || ''} · ${ETIQUETAS[e.etiqueta]?.texto ?? ''}`,
      `${e.moneda || 'USD'} ${num(e.precio)} ${pct(e.cambio_pct)}`);
    if (e.que_paso) t.push(sinMarcas(e.que_paso));
  }
  if (ed.leccion?.texto) t.push('', (ed.leccion.titulo || 'La lección de la semana').toUpperCase(), sinMarcas(ed.leccion.texto));
  if (ed.cierre) t.push('', sinMarcas(ed.cierre));
  t.push('', '---', ...ADVERTENCIA.map(sinMarcas), NOTA_NO_ASESORIA);
  if (baja) t.push('', `Darme de baja y borrar mi correo: ${baja}`);

  return { asunto, html, texto: t.join('\n') };
}

/** Correo de doble confirmación. */
export function correoConfirmacion(confirmarUrl) {
  const url = urlSegura(confirmarUrl);
  const asunto = 'Confirma tu suscripción a Pulso Financiero';
  const html = `<!DOCTYPE html><html lang="es"><head><meta charset="utf-8"><title>${escapar(asunto)}</title></head>
<body style="margin:0;background:#EFEFEF;font-family:Inter,Helvetica,Arial,sans-serif;color:#111">
<table role="presentation" width="100%" cellpadding="0" cellspacing="0"><tr><td align="center" style="padding:24px 8px">
<table role="presentation" width="100%" cellpadding="0" cellspacing="0" style="max-width:520px;background:#fff;border-radius:28px"><tr><td style="padding:28px">
<h1 style="margin:0 0 12px;font-size:22px;font-weight:300">Confirma tu correo</h1>
<p style="font-size:15px;line-height:1.5;margin:0 0 20px">Pediste recibir la newsletter semanal de Pulso Financiero. Para empezar a recibirla, confirma que este correo es tuyo.</p>
<a href="${escapar(url)}" style="display:inline-block;background:${NARANJA};color:#fff;text-decoration:none;padding:12px 24px;border-radius:24px;font-size:15px">Confirmar suscripción</a>
<p style="font-size:12px;line-height:1.5;color:#888;margin:24px 0 0">Si no fuiste tú, ignora este correo: sin tu confirmación no te enviamos nada y borramos la solicitud. Tratamos tu correo según la Ley 1581 de 2012.</p>
</td></tr></table></td></tr></table></body></html>`;
  const texto = `Confirma tu correo\n\nPediste recibir la newsletter semanal de Pulso Financiero. Para empezar a recibirla, abre este enlace:\n${url}\n\nSi no fuiste tú, ignora este correo: sin tu confirmación no te enviamos nada.`;
  return { asunto, html, texto };
}
