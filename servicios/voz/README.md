# Voz de la newsletter

Lee una edición en voz alta con [Supertonic 3](https://github.com/supertone-inc/supertonic),
una voz neuronal gratuita que corre sin internet ni cuentas. El orden es el de la
app: las tres empresas, el dólar corto, la lección y el cierre.

```sh
python3 -m venv v && v/bin/pip install sherpa-onnx soundfile num2words   # y tener ffmpeg
curl -LO https://github.com/k2-fsa/sherpa-onnx/releases/download/tts-models/sherpa-onnx-supertonic-3-tts-int8-2026-05-11.tar.bz2
tar xjf sherpa-onnx-supertonic-3-tts-int8-2026-05-11.tar.bz2

v/bin/python leer.py edicion.json --texto                 # muestra lo que va a decir
v/bin/python leer.py edicion.json voz.m4a --modelo sherpa-onnx-supertonic-3-tts-int8-2026-05-11 --voz clara
```

Voces: `clara` (mujer) y `serena` (hombre). Ocho minutos de audio tardan unos cuatro
en grabarse. Si la edición cambia, hay que volver a grabarla.

Para que la app la reproduzca, se publica con `servicios/publicar`:
`para-revisar.js … --audio voz.m4a` (solo Jhon) o
`newsletter.js … --publicar FECHA --audio voz.m4a` (todos).
