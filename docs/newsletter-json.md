# Formato JSON de cada edición de la newsletter

La app dibuja las tarjetas y las gráficas a partir de un archivo
`salidas/newsletter-AAAA-MM-DD.json` que debe generar `newsletter.ts`
(en `~/mis-agentes`) **solo cuando el revisor aprueba la edición**,
junto al `.md` y al `.html`.

Ejemplo completo (empresas y cifras **ficticias**): [`assets/newsletter/ejemplo.json`](../assets/newsletter/ejemplo.json).

## Campos

Claves en español y snake_case. Las cifras van como números (no texto), con punto decimal.
Los porcentajes van en puntos porcentuales (`-6.8` = −6,8 %).

| Campo | Tipo | Notas |
|---|---|---|
| `version` | número | `1` |
| `fecha` | `"AAAA-MM-DD"` | **Obligatorio.** Identifica la edición (una por semana). |
| `estado` | `"APROBADA"` / `"RECHAZADA"` | Lo que dijo el revisor. La app no deja publicar las rechazadas. |
| `titulo`, `subtitulo` | texto | `titulo` es obligatorio. |
| `semana_en_3_lineas` | lista de 3 textos | |
| `dolar.resumen`, `dolar.que_significa` | texto | "El dólar en el mundo" y "Qué significa para ti". |
| `dolar.indicadores[]` | `{nombre, valor, cambio_pct, nota?}` | DXY, euro, yen, monedas de LatAm, petróleo, bono a 10 años, VIX. |
| `empresas[]` | lista de 3 | **Obligatorio.** Ver abajo. |
| `leccion` | `{titulo, texto}` | "La lección de la semana". |
| `cierre` | texto | |

### Cada empresa

| Campo | Tipo | Notas |
|---|---|---|
| `ticker`, `nombre`, `mercado`, `moneda` | texto | `moneda` por defecto `USD`. |
| `etiqueta` | `SUBVALORADA` / `PRECIO_JUSTO` / `SOBREVALORADA` | La app la compara con la regla fija y avisa en el editor si no cuadra. |
| `precio`, `cambio_pct`, `caida_desde_maximo_pct` | número | |
| `per_futuro`, `ev_ebitda` | número | |
| `margen_bruto_pct`, `margen_operativo_pct`, `margen_neto_pct` | número | |
| `rango_52s` | `{min, max}` | |
| `que_hace`, `que_paso`, `calculo_al_reves` | texto | Admite `**negrilla**`. |
| `lo_bueno`, `lo_que_preocupa`, `cifras_a_vigilar` | listas de texto | |
| `valoracion.tasa_descuento_pct` | número | |
| `valoracion.escenarios[]` | `{nombre: "pesimista"/"base"/"optimista", valor, supuestos}` | `valor` = valor por acción. |
| `crecimiento_implicito_pct` | número | Resultado del cálculo al revés. |
| `historia[]` | `{anio, ingresos, utilidad_operativa, utilidad_neta, caja_libre, capex, deuda, recompras}` | 7 años, en millones. Gráfica de ingresos y caja libre, y tabla con la utilidad operativa y la neta. `utilidad` (ediciones anteriores) se lee como utilidad **operativa**, nunca como neta. |
| `precios_52s[]` | `{fecha: "AAAA-MM-DD", cierre}` | Cierres semanales o diarios. Gráfica de 52 semanas. |

## Cómo generarlo en `newsletter.ts` (propuesta)

Los números salen del análisis que calcula el código (no de la IA), así que el JSON
se arma con esos mismos objetos, sin volver a pedirle nada al modelo:

```ts
import { writeFileSync } from "node:fs";

// `analisis` es lo que produce `npm run mercados`; `textos` son las
// explicaciones que escribió la IA para cada empresa (ya revisadas).
function edicionJson(fecha: string, aprobada: boolean, analisis: any, textos: any) {
  return {
    version: 1,
    fecha,
    estado: aprobada ? "APROBADA" : "RECHAZADA",
    titulo: textos.titulo,
    subtitulo: textos.subtitulo,
    semana_en_3_lineas: textos.semana,
    dolar: {
      resumen: textos.dolar.resumen,
      que_significa: textos.dolar.queSignifica,
      indicadores: analisis.dolar.indicadores.map((i: any) => ({
        nombre: i.nombre, valor: i.valor, cambio_pct: i.cambioPct,
      })),
    },
    empresas: analisis.empresas.map((e: any, k: number) => ({
      ticker: e.ticker, nombre: e.nombre, mercado: e.mercado, moneda: e.moneda,
      etiqueta: e.etiqueta, // la de la regla fija
      precio: e.precio, cambio_pct: e.cambioPct,
      caida_desde_maximo_pct: e.caidaDesdeMaximo,
      per_futuro: e.perFuturo, ev_ebitda: e.evEbitda,
      margen_bruto_pct: e.margenBruto, margen_operativo_pct: e.margenOperativo,
      margen_neto_pct: e.margenNeto,
      rango_52s: { min: e.min52, max: e.max52 },
      que_hace: textos.empresas[k].queHace,
      que_paso: textos.empresas[k].quePaso,
      lo_bueno: textos.empresas[k].loBueno,
      lo_que_preocupa: textos.empresas[k].loQuePreocupa,
      valoracion: {
        tasa_descuento_pct: e.tasaDescuento,
        escenarios: e.escenarios.map((s: any) => ({
          nombre: s.nombre, valor: s.valorPorAccion, supuestos: s.supuestos,
        })),
      },
      calculo_al_reves: textos.empresas[k].calculoAlReves,
      crecimiento_implicito_pct: e.crecimientoImplicito,
      cifras_a_vigilar: textos.empresas[k].cifrasAVigilar,
      historia: e.historia, // [{anio, ingresos, utilidad_operativa, utilidad_neta, caja_libre, capex, deuda, recompras}]
      precios_52s: e.precios52s.map((p: any) => ({ fecha: p.date.slice(0, 10), cierre: p.close })),
    })),
    leccion: { titulo: textos.leccion.titulo, texto: textos.leccion.texto },
    cierre: textos.cierre,
  };
}

// Solo si el revisor la aprobó:
// writeFileSync(`salidas/newsletter-${fecha}.json`, JSON.stringify(edicionJson(...), null, 2));
```

Los nombres de la derecha (`e.perFuturo`, `textos.empresas[k].queHace`…) son ilustrativos:
hay que ajustarlos a como se llamen en el código real de los agentes.

## Cómo llega a la app

1. **Importar (hoy):** en la app, Newsletter → `⋯` → activar **Modo editor** → ícono de editor →
   pegar el JSON → **Importar** → **Vista previa** → **Publicar**.
   Nada se publica solo, y las ediciones `RECHAZADA` no se pueden publicar.
2. **Para todos los usuarios:** el editor tiene **Copiar feed.json**. Ese archivo se sube a una
   dirección pública (Cloudflare, con [`servicios/publicar`](../servicios/publicar/README.md)) y esa dirección se escribe en
   "Dirección del feed público". La app de cada persona lee ahí las ediciones.
   El feed puede traer las ediciones completas o solo los nombres de archivo:

   ```json
   { "ediciones": ["newsletter-2026-12-11.json", "newsletter-2026-12-04.json"] }
   ```
3. **Suscripciones:** el formulario envía `POST {email, autorizacion_datos, ley, fecha_autorizacion, origen}`
   a la dirección de "Servicio de suscripción". Ese servicio (Brevo, Resend, Mailchimp…) es el que
   manda el correo de doble confirmación y pone el enlace de baja. Mientras no haya dirección,
   la app dice que las suscripciones abren pronto.

## Campos agregados

- `audio` (opcional): audio `.m4a` de la edición. En el feed puede ser el nombre del
  archivo, que se busca junto al feed, o una dirección https. Con él aparece el botón
  "Escuchar". Lo ponen los guiones de `servicios/publicar`, no el agente.
- Por empresa: `roto_o_ruido` (texto), `riesgos` (lista) y `numeros_limpios` (lista,
  opcional, va debajo de "Cuánto vale").
