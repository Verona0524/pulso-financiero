# Formato de `dolar.json` (solo versión personal)

Lectura del dólar en Colombia que escribe el agente en `salidas/dolar/dolar.json`.
Va **aparte** de la newsletter pública: no se incluye en `newsletter-AAAA-MM-DD.json`
ni en el feed público, y la versión pública de la app no la lee.

Números sin formato, con punto decimal, en pesos por dólar. Fechas `"AAAA-MM-DD"`.

| Campo | Tipo | Notas |
|---|---|---|
| `version` | número | **Obligatorio.** `1`. |
| `generado` | fecha y hora ISO con zona | **Obligatorio.** Ej. `2026-12-18T14:05:00-05:00`. Identifica la lectura. |
| `periodo` | `{tipo: "semana"/"dia", desde, hasta}` | **Obligatorio.** La semana va del lunes 8:00 a. m. al último día hábil 1:00 p. m. |
| `cierre` | número | **Obligatorio.** Cierre oficial de la 1:00 p. m.; en `"dia"`, el precio del momento. |
| `apertura`, `maximo`, `minimo` | número o `null` | Solo en la semana. |
| `dia_mayor_movimiento` | `{fecha, cambio}` | `cambio` en pesos, con signo. |
| `referencia_internacional` | `{valor, hora}` | `hora` es texto libre. |
| `trm` | `{fecha, valor}` | |
| `titular` | texto | |
| `senal` | `COMPRAR` / `VENDER` / `ESPERAR` / `SIN SEÑAL` | |
| `confianza` | `baja` / `media` / `alta` | |
| `resumen` | lista de párrafos | Admite `**negrilla**`. |
| `claves` | lista de textos | Hasta 8. |
| `dias` | `[{fecha, apertura, cierre, maximo, minimo, cambio}]` | |
| `texto_md` | Markdown | Lectura completa: títulos, viñetas y negrillas. |
| `fuentes` | `[{nombre, url}]` | |
| `aviso` | texto | Si falta, la app muestra su propio aviso de que no es una recomendación. |

La app también acepta una lista de lecturas (`historial.json`). Guarda en el
dispositivo las últimas 60. Marca como vieja una lectura semanal de más de 8 días
o una del día de más de 36 horas.

## Cómo llega a la app

La versión personal se compila con la dirección puesta (`DOLAR_URL`, ver el README de
`servicios/publicar`). También se puede cambiar en el apartado Dólar, con el botón de enlace: se escribe la dirección `https` donde el
agente publica el archivo, o se copia el archivo y se pega. Se publica en Cloudflare, en un
proyecto aparte y detrás de un enlace con clave: ver [`servicios/publicar`](../servicios/publicar/README.md).
