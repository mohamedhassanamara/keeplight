"""Makes every sound of the app from sine waves and noise. No samples.
  python tool/make_sounds.py        (needs numpy, and afconvert from macOS)
"""
import pathlib, subprocess, tempfile, wave
import numpy as np

RATE = 44100
OUT = pathlib.Path(__file__).resolve().parents[1] / "assets/sounds"
rng = np.random.default_rng(7)


def t(s): return np.arange(int(s * RATE)) / RATE


def bell(f, s, decay=3.0, bright=.35, attack=.006):
    """A soft glass bell: a fundamental with two quiet partials."""
    x = t(s)
    a = np.minimum(x / attack, 1)
    return a * (np.sin(2 * np.pi * f * x) * np.exp(-decay * x)
                + bright * np.sin(2 * np.pi * f * 2.004 * x) * np.exp(-decay * 1.9 * x)
                + bright * .3 * np.sin(2 * np.pi * f * 3.01 * x) * np.exp(-decay * 3.2 * x))


def pad(fs, s, rise=.7):
    """A warm chord that swells and fades."""
    x = t(s)
    e = np.minimum(x / rise, 1) ** 1.5 * np.minimum((s - x) / (s * .55), 1) ** 1.6
    return e * sum(np.sin(2 * np.pi * f * d * x + p) for f in fs for d, p in ((.9985, 0), (1.0015, 1.3))) / (2 * len(fs))


def noise(n, lo, hi, loop=False):
    """Noise between two frequencies, shaped in the spectrum so it can loop."""
    f = np.fft.rfftfreq(n, 1 / RATE)
    s = np.fft.rfft(rng.standard_normal(n))
    s *= 1 / (1 + (lo / np.maximum(f, 1)) ** 4) / (1 + (f / hi) ** 3)
    y = np.fft.irfft(s, n)
    return y / np.abs(y).max()


def put(y, at, x, gain=1.0):
    i = int(at * RATE)
    n = min(len(x), len(y) - i)
    y[i:i + n] += gain * x[:n]


def room(y, amount=.25):
    """A few soft reflections."""
    z = y.copy()
    for d, g in ((.031, .5), (.053, .4), (.089, .3), (.137, .22), (.211, .14)):
        k = int(d * RATE)
        z[k:] += amount * g * y[:-k]
    return z


def save(name, y, peak, bits=80000):
    y = y / np.abs(y).max() * peak
    n = int(.02 * RATE)
    if name != "wind":
        y[-n:] *= np.linspace(1, 0, n)
    with tempfile.NamedTemporaryFile(suffix=".wav") as f:
        with wave.open(f.name, "wb") as w:
            w.setnchannels(1); w.setsampwidth(2); w.setframerate(RATE)
            w.writeframes((y * 32767).astype("<i2").tobytes())
        subprocess.run(["afconvert", "-f", "m4af", "-d", "aac", "-b", str(bits), f.name, str(OUT / f"{name}.m4a")], check=True)
    print(name, f"{len(y) / RATE:.2f} s")


# D major pentatonic, low and warm.
D3, A3, D4, E4, FS4, A4, B4, D5, E5, FS5, A5 = 146.8, 220, 293.7, 329.6, 370, 440, 493.9, 587.3, 659.3, 740, 880

y = np.zeros(int(.12 * RATE)); put(y, 0, bell(330, .12, 48, .2, .002)); save("tap", y, .16)
y = np.zeros(int(.5 * RATE)); put(y, 0, bell(A4, .5, 11, .2, .02)); save("soft", y, .2)
y = np.zeros(int(1.6 * RATE)); put(y, 0, bell(FS4, 1.4, 4)); put(y, .11, bell(A4, 1.4, 4), .8); save("done", room(y), .34)
y = np.zeros(int(.9 * RATE)); put(y, 0, bell(B4 * 2, .5, 12, .5), .5); put(y, .07, bell(E5 * 2, .8, 8, .5), .6); save("coin", room(y), .2)

y = np.zeros(int(3.2 * RATE))
put(y, 0, bell(D5, 3, 1.7)); put(y, .16, bell(FS5, 2.8, 1.9), .6); put(y, .3, bell(A5, 2.6, 2.2), .35); put(y, 0, pad([D3, A3], 3), .5)
save("lantern", room(y), .4)

# The storm breaks: the wind is held back, then opens into light.
n = int(6.5 * RATE); x = t(6.5); y = np.zeros(n)
hush = np.interp(x, [0, .5, .9, 1.5, 3.4, 6.5], [.5, .16, .05, .75, .2, 0])
y += noise(n, 160, 700) * hush * .9
put(y, .95, pad([D3, A3, D4, FS4], 5.4, 1.1), 1.1)
for i, f in enumerate((D4, A4, D5, FS5)): put(y, 1.15 + i * .2, bell(f, 4, 1.3), .4 - .05 * i)
save("storm", room(y), .55)

y = np.zeros(int(4.6 * RATE)); put(y, 0, pad([D3, A3, E4], 4.4, .9), .9)
for i, f in enumerate((A4, D5, E5, A5)): put(y, .35 + i * .19, bell(f, 3.4, 1.7), .5)
save("place", room(y), .48)

y = np.zeros(int(6 * RATE)); put(y, 0, pad([D3, A3, D4], 5.8, 1.4), 1)
for i, f in enumerate((D4, FS4, A4, D5)): put(y, .5 + i * .17, bell(f, 3.8, 1.5), .5)
for f in (D5, FS5, A5): put(y, 1.5, bell(f, 4, 1.1), .4)
save("rank", room(y), .52)

# Wind that loops without a seam: periodic noise with a periodic swell.
s = 16; n = s * RATE; x = t(s)
swell = .62 + .24 * np.sin(2 * np.pi * x * 2 / s) + .14 * np.sin(2 * np.pi * x * 5 / s + 1)
save("wind", noise(n, 90, 420) * swell + .16 * noise(n, 900, 3200) * swell ** 2, .5, 64000)
