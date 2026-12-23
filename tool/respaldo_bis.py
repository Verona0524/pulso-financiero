#!/usr/bin/env python3
"""Genera assets/respaldo/paises.json, los datos de respaldo que van en la app.

Usa las descargas masivas del BIS (otro servidor que su API):
  https://data.bis.org/static/bulk/WS_CBPOL_csv_flat.zip
  https://data.bis.org/static/bulk/WS_LONG_CPI_csv_flat.zip

Uso: python3 -I tool/respaldo_bis.py WS_CBPOL.zip WS_LONG_CPI.zip AAAA-MM-DD salida.json
La fecha es la de publicación de los archivos. Conviene regenerarlo antes de
cada versión nueva.
"""
import csv, io, json, sys, zipfile
from collections import defaultdict

PAISES = ["CO", "US", "XM", "MX", "BR", "CL", "PE"]
cbpol, cpi, fecha, salida = sys.argv[1:5]


def filas(ruta):
    with zipfile.ZipFile(ruta) as z, z.open(z.namelist()[0]) as f:
        r = csv.reader(io.TextIOWrapper(f, "utf-8", newline=""))
        h = {c.split(":")[0]: i for i, c in enumerate(next(r))}
        for x in r:
            pais = x[h["REF_AREA"]].split(":")[0]
            if pais not in PAISES:
                continue
            try:
                v = float(x[h["OBS_VALUE"]])
            except ValueError:
                continue
            if v != v:
                continue
            yield (x[h["FREQ"]].split(":")[0], pais,
                   x[h["UNIT_MEASURE"]].split(":")[0], x[h["TIME_PERIOD"]], v)


def obs(p, v):
    return {"d": (p if len(p) == 10 else p + "-01") + "T00:00:00.000", "v": v}


tasas, precios = defaultdict(list), defaultdict(list)
for fr, p, _, t, v in filas(cbpol):
    tasas[fr, p].append((t, v))
for fr, p, u, t, v in filas(cpi):
    if fr == "M":
        precios[u, p].append((t, v))

out = {}
for p in PAISES:
    mes = sorted(tasas["M", p])[-132:]
    dia = sorted(tasas["D", p])[-2200:]
    anual = sorted(precios["771", p])[-132:]
    ind = sorted(precios["628", p])[-133:]
    if not (mes and dia and anual and ind):
        sys.exit(f"faltan series de {p}")
    # El primer dato va como punto de partida, igual que en la app.
    cambios = dia[:1] + [b for a, b in zip(dia, dia[1:]) if a[1] != b[1]]
    out[p] = {
        "country": p,
        "policyRate": [obs(*x) for x in mes],
        "latestPolicyRate": obs(*dia[-1]),
        "inflationYoY": [obs(*x) for x in anual],
        "inflationMoM": [obs(b[0], round((b[1] / a[1] - 1) * 100, 6))
                         for a, b in zip(ind, ind[1:]) if a[1]],
        "rateChanges": [obs(*x) for x in cambios],
        "inflationSource": "BIS",
        "fetchedAt": fecha + "T00:00:00.000",
    }
    print(p, "tasa", dia[-1], "inflación", anual[-1], "cambios", len(cambios))
with open(salida, "w", encoding="utf-8") as f:
    json.dump(out, f, separators=(",", ":"))
