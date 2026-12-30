# Publicar en Cloudflare (plan gratis)

Dos proyectos **separados**, cada uno con su carpeta, su dirección y su configuración:

| | `pulso-newsletter` | `pulso-dolar` |
|---|---|---|
| Qué sube | `feed.json`: las ediciones aprobadas (hasta 52) | `dolar.json` e `historial.json` (hasta 60 lecturas) |
| Quién lo ve | **Cualquiera** en internet; lo leen las dos versiones de la app | Solo quien tenga el enlace con la clave. Sin ella responde 404 |
| Quién lo publica | Después de que Jhon apruebe esa edición | El agente del dólar, con cada lectura |

El correo de la newsletter es otro servicio
([`correo-newsletter`](../correo-newsletter/README.md)) y no hace falta para esto.

El enlace del dólar funciona como una clave: quien lo reciba puede ver las lecturas.
Si se escapa, `--cambiar-clave` lo inutiliza y crea otro.

## Primera vez (en el Mac, con Node 22.19 o más nuevo)

1. Jhon crea la cuenta gratis y confirma el correo.
2. En el panel, Workers & Pages, se escoge el nombre de la cuenta en `workers.dev`.
   **Ese nombre se ve en las dos direcciones**: conviene uno de la app, no el nombre ni el correo de Jhon.
3. `npx wrangler@4.177.0 login` abre el navegador; Jhon entra y autoriza.

## Newsletter

```sh
node scripts/newsletter.js ~/Downloads/newsletter-ultima.json                         # revisa, no publica
node scripts/newsletter.js ~/Downloads/newsletter-ultima.json --publicar 2026-12-23   # publica esa edición
node scripts/newsletter.js --retirar 2026-12-23                                       # la quita de internet
```

`APROBADA` en el archivo es la revisión automática. Aparte de eso, `--publicar` se corre
solo cuando Jhon dijo que sí a esa edición; por eso exige repetir la fecha.
Retirarla la quita de la dirección, no de los teléfonos que no se han vuelto a conectar.

La dirección, `https://pulso-newsletter.pulso-financiero.workers.dev/feed.json`, ya viene
puesta en las dos versiones de la app (`defaultFeedUrl`, `lib/newsletter/newsletter_state.dart`).

## Dólar (solo versión personal)

```sh
node scripts/dolar.js salidas/dolar/dolar.json              # revisa, no publica
node scripts/dolar.js salidas/dolar/dolar.json --publicar   # publica detrás del enlace
node scripts/dolar.js --copiar-enlace                       # al portapapeles, para pegarlo en la app
node scripts/dolar.js --para-la-app                         # archivo para compilar la app con el enlace puesto
node scripts/dolar.js --cambiar-clave                       # el enlace anterior deja de servir
```

La clave se crea sola en el Mac, no se muestra en pantalla y queda en
`~/pulso-publicacion/dolar/` (nunca en el repositorio). El enlace **no** se pone en el
código: la versión personal lo recibe al compilar, con
`flutter build ios --dart-define-from-file=$HOME/pulso-publicacion/dolar/app.json`
(ese archivo ya trae `VERSION=personal`), o se pega en la app, en Dólar, botón de enlace.

## Límites del plan gratis (consultados el 23 de diciembre de 2026)

- Newsletter: las descargas de archivos son [gratis y sin límite](https://developers.cloudflare.com/workers/static-assets/billing-and-limitations/).
- Dólar: hasta [100.000 consultas al día](https://developers.cloudflare.com/workers/platform/limits/); lo usa una sola persona.
- Las direcciones `workers.dev` son para proyectos personales, según
  [Cloudflare](https://developers.cloudflare.com/workers/configuration/routing/workers-dev/).
  Antes de lanzar la app pública conviene ponerle un dominio propio a la newsletter.

Para borrar todo: `npx wrangler@4.177.0 delete --name pulso-newsletter` (o `pulso-dolar`).

## Pruebas

`npm test` no instala ni publica nada.

## Edición para revisar (solo Jhon)

```sh
node scripts/para-revisar.js edicion.json --audio voz.m4a   # en su dirección secreta
node scripts/para-revisar.js --quitar 2026-12-29
```

Sale en su versión de la app con el aviso "Solo tú la ves". No entra al feed público:
publicarla sigue siendo `newsletter.js … --publicar FECHA`. El audio se graba con
[`servicios/voz`](../voz/README.md).
