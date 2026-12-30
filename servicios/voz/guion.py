"""Convierte una edición de la newsletter en el texto que lee la voz.

Orden: las tres empresas, el dólar corto, la lección y el cierre. Solo usa lo
que trae la edición; aquí no se agrega ningún dato.
"""
import re

from num2words import num2words

MESES = ("enero febrero marzo abril mayo junio julio agosto septiembre octubre "
         "noviembre diciembre").split()
ORDEN = ("La primera", "La segunda", "La tercera")

# Cómo se dicen los nombres que la voz leería mal.
DICCION = [
    (r"\bBrink's\b", "Brinks"),
    (r"\bThe Brinks Company\b", "Brinks"),
    (r"\bNetworks\b", "Nétuorks"),
    (r"\bPBF\b", "pe be efe"),
    (r"\bNCR\b", "ene ce erre"),
    (r"\bGuruFocus\b", "Gurú Focus"),
    (r"\bBarron's\b", "Bárrons"),
    (r"\bEE\. ?UU\.", "Estados Unidos"),
    (r"\bFed\b", "Reserva Federal"),
    (r"\bS&P\b", "ese and pi"),
    (r",? Inc\.?", ""),
]


def _numero(m):
    signo, entero, dec = m.group(1), m.group(2).replace(".", ""), m.group(3)
    t = num2words(int(entero), lang="es")
    if dec:
        # "5,06" se dice "cinco coma cero seis".
        ceros = len(dec) - len(dec.lstrip("0"))
        resto = dec.lstrip("0")
        t += " coma" + " cero" * ceros
        if resto:
            t += " " + num2words(int(resto), lang="es")
    return ("menos " if signo else "") + t


def _apocope(t):
    """"veintiuno pesos" se dice "veintiún pesos"; "un millones" no aparece."""
    sig = r"(?= (?:mil|millones|dólares|pesos|años|puntos)\b)"
    t = re.sub(r"\bveintiuno" + sig, "veintiún", t)
    return re.sub(r"\buno" + sig, "un", t)


def hablar(texto):
    """Quita marcas y símbolos, y escribe los números como se dicen."""
    t = str(texto or "").replace("**", "")
    t = re.sub(r"[\U0001F000-\U0001FAFF\u2600-\u27BF\uFE0F]", "", t)
    for patron, dicho in DICCION:
        t = re.sub(patron, dicho, t)
    t = t.replace("\u00a0", " ").replace("\u202f", " ")
    t = re.sub(r"\$ ?([\d.,]*\d)", r"\1 pesos", t)
    # Un punto entre cifras separa miles solo si le siguen tres; si no, es decimal.
    t = re.sub(r"(?<![\d.])(\d+)\.(\d{1,2}|\d{4,})(?![\d.,])", r"\1,\2", t)
    t = re.sub(r"([-−–](?=\d))?(\d{1,3}(?:\.\d{3})+|\d+)(?:,(\d+))?", _numero, t)
    t = re.sub(r"\s*%", " por ciento", t)
    t = _apocope(t)
    return re.sub(r"\s+", " ", t).strip()


def _punto(t):
    t = t.strip()
    return t if not t or t[-1] in ".!?…" else t + "."


def _fuentes(t):
    """"149 dólares (Reuters)" se dice "149 dólares, según Reuters"."""
    return re.sub(r"\s*\(([^()]*)\)", r", según \1", t)


def _sin_parentesis(t):
    return re.sub(r"\s*\([^()]*\)", "", t)


def _frases(lista):
    return " ".join(_punto(x) for x in lista or [])


def _precio(v):
    return f"{v:.2f}".replace(".", ",") if v % 1 else str(int(v))


def _empresa(e, i, total):
    orden = ORDEN[i] if total <= len(ORDEN) else "Otra"
    nombre = re.sub(r"^The | Company$|, Inc\.?$| Inc\.?$", "", e["nombre"]).strip()
    yield f"{orden} empresa es {nombre}."
    if e.get("que_hace"):
        yield _punto(_sin_parentesis(e["que_hace"]))
    if e.get("que_paso"):
        yield "¿Qué pasó? " + _punto(_fuentes(e["que_paso"]))
    if e.get("roto_o_ruido"):
        yield "¿Está roto o es ruido? " + _punto(_sin_parentesis(e["roto_o_ruido"]))
    if e.get("lo_bueno"):
        yield "Lo bueno. " + _frases(e["lo_bueno"])
    if e.get("lo_que_preocupa"):
        yield "Lo que preocupa. " + _frases(e["lo_que_preocupa"])
    esc = {x["nombre"]: x.get("valor") for x in (e.get("valoracion") or {}).get("escenarios", [])}
    moneda = "dólares" if e.get("moneda", "USD") == "USD" else e["moneda"]
    if e.get("precio") and esc.get("base") and esc.get("optimista"):
        t = (f"¿Cuánto vale? Cotiza a {_precio(e['precio'])} {moneda}. El escenario base da "
             f"{_precio(esc['base'])}, y el optimista, {_precio(esc['optimista'])}.")
        if e.get("etiqueta"):
            t += f" Por eso la marcamos como {e['etiqueta'].lower()}."
        yield t
    if e.get("calculo_al_reves"):
        yield _punto(e["calculo_al_reves"])
    if e.get("riesgos"):
        yield "Los riesgos. " + _frases(e["riesgos"])
    if e.get("cifras_a_vigilar"):
        yield "Qué vigilar. " + _frases(e["cifras_a_vigilar"])


def guion(ed):
    """Lista de párrafos listos para la voz."""
    a, m, d = (int(x) for x in ed["fecha"].split("-"))
    p = [f"Esta es la newsletter de Pulso Financiero, del {d} de {MESES[m - 1]} de {a}.",
         _punto(ed["titulo"])]
    empresas = ed["empresas"]
    for i, e in enumerate(empresas):
        p += _empresa(e, i, len(empresas))
    dolar = ed.get("dolar") or {}
    if dolar.get("resumen"):
        p.append("Ahora, el dólar en pocas palabras. " + _punto(_sin_parentesis(dolar["resumen"])))
        if dolar.get("que_significa"):
            p.append(_punto(_sin_parentesis(dolar["que_significa"])))
    lec = ed.get("leccion") or {}
    if lec.get("texto"):
        p.append("La lección de la semana. " + _punto(lec.get("titulo", "")))
        p.append(_punto(lec["texto"]))
    if ed.get("cierre"):
        p.append(_punto(ed["cierre"]).replace("Gracias por leer", "Gracias por escuchar"))
    p.append("Recuerda: esto es información para aprender, no una recomendación de compra o venta.")
    return [hablar(x) for x in p]
