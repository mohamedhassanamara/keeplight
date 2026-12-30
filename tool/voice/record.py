"""Records the guide's lines as clips. Needed only when a line in
assets/content/en/voice.json changes. The model stays on this computer and is
not part of the app.

  uv venv env --python 3.12 && VIRTUAL_ENV=env uv pip install kokoro-onnx soundfile
  env/bin/python tool/voice/record.py <kokoro-v1.0.onnx> <voices-v1.0.bin> [line ...]

Model: Kokoro-82M v1.0 (Apache 2.0), https://huggingface.co/hexgrad/Kokoro-82M
Files: https://github.com/thewh1teagle/kokoro-onnx/releases (MIT)
"""
import json, pathlib, subprocess, sys, tempfile
import numpy as np, soundfile as sf
from kokoro_onnx import Kokoro

ROOT = pathlib.Path(__file__).resolve().parents[2]
VOICE, SPEED = "af_heart", 0.84
LOUDNESS = 0.10  # the same average level for every line

model = Kokoro(sys.argv[1], sys.argv[2])
lines = json.loads((ROOT / "assets/content/en/voice.json").read_text())
only = sys.argv[3:] or lines
out = ROOT / "assets/voice"
total = 0
for name in only:
    a, rate = model.create(lines[name], voice=VOICE, speed=SPEED, lang="en-us")
    frame = rate // 100
    level = np.sqrt(np.mean(a[: len(a) // frame * frame].reshape(-1, frame) ** 2, axis=1))
    loud = np.where(level > 0.004)[0]
    a = a[max(0, (loud[0] - 3) * frame) : min(len(a), (loud[-1] + 12) * frame)]
    voiced = level[level > 0.02]
    a = a * min(LOUDNESS / np.sqrt(np.mean(voiced**2)), 0.89 / np.abs(a).max())
    a[: rate // 200] *= np.linspace(0, 1, rate // 200)
    tail = rate * 6 // 100
    a[-tail:] *= np.linspace(1, 0, tail) ** 2
    with tempfile.NamedTemporaryFile(suffix=".wav") as wav:
        sf.write(wav.name, a, rate, subtype="PCM_16")
        subprocess.run(["afconvert", "-f", "m4af", "-d", "aac", "-b", "56000", "-q", "127",
                        wav.name, str(out / f"{name}.m4a")], check=True)
    total += len(a) / rate
    print(f"{len(a) / rate:4.2f} s  peak {np.abs(a).max():.2f}  {name}: {lines[name]}")
print(f"{total:.0f} s in all")
