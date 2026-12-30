# Correo de la newsletter

Servicio pequeño que recibe las suscripciones de la app y manda cada edición
**aprobada** por correo. Funciona igual si las ediciones se publican en
Cloudflare o en GitHub Pages: solo necesita la edición en JSON
(el formato de [`docs/newsletter-json.md`](../../docs/newsletter-json.md)).

- **Cloudflare Worker + D1**: recibe a quien se suscribe y guarda su correo con la
  prueba de su autorización (Ley 1581 de 2012: texto aceptado, fecha y origen).
- **Resend**: envía los correos. Cambiar a Amazon SES o Brevo es cambiar solo
  la función `enviarLote` en `src/index.js`.

Nada de esto está creado todavía: no hay cuentas, dominio ni claves.

## Qué hace

| Paso | Cómo |
|---|---|
| Suscribirse | La app hace `POST /suscribir` con el correo y la autorización. Sin la casilla de autorización marcada, no se guarda nada. |
| Doble confirmación | Llega un correo con un botón; abrir el enlace muestra una página con el botón "Confirmar" (así un antivirus que abre enlaces solo no confirma a nadie). Las solicitudes sin confirmar se borran a los 7 días. |
| Enviar una edición | El agente de la newsletter (o GitHub Actions), después de aprobarla, corre `scripts/enviar-edicion.js`. El servicio rechaza ediciones que no digan `APROBADA`. Cada persona la recibe una sola vez. |
| Darse de baja | Cada correo trae "Darme de baja" y la cabecera de baja de un clic que piden Gmail y Yahoo. Al darse de baja **se borra el correo** (derecho de supresión). |
| Cupo diario | Nunca pasa de `LIMITE_DIARIO` correos al día. Lo que falte sale al otro día a las 7:00 a. m. (hora de Bogotá). |

## Costos (precios consultados el 23 de diciembre de 2026)

| Pieza | Gratis | Cuando crezca |
|---|---|---|
| Cloudflare Workers | 100.000 peticiones al día | Plan de pago desde 5 USD/mes |
| Cloudflare D1 | 5 GB y 100.000 filas escritas al día | Incluido en el plan de pago |
| Resend (correos) | 3.000 al mes, máximo 100 al día | Pro: 20 USD/mes por 50.000 correos, sin límite diario |
| Dominio propio (lo exige cualquier servicio serio de correo) | — | ~10-15 USD al año |

En la práctica, con una edición por semana:
- **Hasta unas 90 personas: 0 USD al mes** y la edición sale el mismo día.
- **De 100 a unas 700 personas: sigue en 0 USD**, pero por el tope de 100 correos al día
  la edición tarda varios días en llegarle a todos.
- **Más de eso, o si debe llegar el mismo día: 20 USD al mes** (Resend Pro), que alcanza
  para unas 12.000 personas.

Alternativas evaluadas:
- **Amazon SES**: unos 0,10 USD por cada 1.000 correos; el más barato a gran escala,
  pero la cuenta empieza en modo de prueba y hay que pedirle a AWS que la libere.
- **Brevo** (sin Cloudflare): guarda la lista, tiene formulario con doble confirmación
  y baja incluidos; gratis hasta 300 correos al día con su logo, Starter desde 9 USD/mes.
  Encaja si se publica todo en GitHub y no se quiere ninguna cuenta de Cloudflare,
  pero la app tendría que abrir el formulario de Brevo en vez de enviar el correo ella misma.

## Puesta en marcha (cuando Jhon lo apruebe)

1. Comprar o usar un dominio y verificarlo en Resend (registros DNS SPF y DKIM).
2. Crear la base: `npx wrangler d1 create pulso-newsletter` y pegar el id en `wrangler.toml`;
   luego `npx wrangler d1 execute pulso-newsletter --remote --file=schema.sql`.
3. Guardar las claves: `npx wrangler secret put RESEND_API_KEY` y `npx wrangler secret put ADMIN_TOKEN`.
4. Llenar `URL_PUBLICA`, `REMITENTE` y, si aplica, `FEED_URL` y `APP_URL`; publicar con `npm run deploy`.
5. En la app: Newsletter, ⋯, Modo editor, y en "Dirección de suscripción" poner
   `https://…workers.dev/suscribir` (o dejarla fija en `defaultSubscribeUrl`).
6. Al agente de la newsletter: después de publicar cada edición aprobada,
   `CORREO_URL=… CORREO_ADMIN_TOKEN=… node scripts/enviar-edicion.js salidas/newsletter-AAAA-MM-DD.json`.

Ver cuántos suscritos hay: `curl -H "Authorization: Bearer $ADMIN_TOKEN" https://…workers.dev/estado`.

## Pruebas

`npm test` (Node 22.5 o más nuevo; no instala nada: usa SQLite de Node en lugar de D1
y una imitación de Resend, así que no sale ningún correo).
`npm run vista-previa` genera `vista-previa.html` con el correo de la edición de ejemplo.
