"""Lee una edición en voz alta y guarda el audio. Gratis y sin internet.

  python leer.py edicion.json salida.m4a --modelo CARPETA [--voz clara|serena]
  python leer.py edicion.json --texto        muestra lo que diría, sin audio
"""
import argparse
import json
import subprocess
import sys
import tempfile
from pathlib import Path

from guion import guion

# Voces de Supertonic 3 (número de hablante, velocidad).
VOCES = {"clara": (4, 1.0), "serena": (8, 1.0)}
PAUSA = 0.45


def cargar(modelo):
    import sherpa_onnx as s
    m = Path(modelo)
    f = {k: str(m / v) for k, v in dict(
        duration_predictor="duration_predictor.int8.onnx", text_encoder="text_encoder.int8.onnx",
        vector_estimator="vector_estimator.int8.onnx", vocoder="vocoder.int8.onnx",
        tts_json="tts.json", unicode_indexer="unicode_indexer.bin", voice_style="voice.bin").items()}
    faltan = [x for x in f.values() if not Path(x).exists()]
    if faltan:
        sys.exit("Faltan archivos del modelo: " + ", ".join(faltan))
    return s.OfflineTts(s.OfflineTtsConfig(model=s.OfflineTtsModelConfig(
        supertonic=s.OfflineTtsSupertonicModelConfig(**f), num_threads=4)))


def leer(tts, parrafos, voz):
    import numpy as np
    import sherpa_onnx as s
    sid, velocidad = VOCES[voz]
    trozos = []
    for p in parrafos:
        g = s.GenerationConfig()
        g.sid, g.speed, g.num_steps, g.extra = sid, velocidad, 16, {"lang": "es"}
        a = tts.generate(p, g)
        if not len(a.samples):
            sys.exit(f"La voz no pudo leer: {p}")
        trozos += [np.array(a.samples, dtype="f4"), np.zeros(int(a.sample_rate * PAUSA), dtype="f4")]
    return np.concatenate(trozos), tts.sample_rate


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("edicion")
    ap.add_argument("salida", nargs="?")
    ap.add_argument("--modelo")
    ap.add_argument("--voz", choices=VOCES, default="clara")
    ap.add_argument("--texto", action="store_true")
    o = ap.parse_args()
    parrafos = guion(json.loads(Path(o.edicion).read_text("utf8")))
    if o.texto:
        print("\n".join(parrafos))
        return
    if not o.salida or not o.modelo:
        ap.error("faltan la salida y --modelo")
    import soundfile as sf
    x, sr = leer(cargar(o.modelo), parrafos, o.voz)
    with tempfile.TemporaryDirectory() as t:
        wav = f"{t}/a.wav"
        sf.write(wav, x, sr)
        subprocess.run(["ffmpeg", "-loglevel", "error", "-y", "-i", wav, "-af", "loudnorm=I=-16:TP=-1.5",
                        "-ar", "44100", "-ac", "1", "-c:a", "aac", "-b:a", "64k",
                        "-movflags", "+faststart", o.salida], check=True)
    print(f"{o.salida}: {len(x) / sr / 60:.1f} minutos")


if __name__ == "__main__":
    main()
