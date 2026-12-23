"""Erzeugt alle Töne des Prototyps in audio/. Aufruf: python3 tools/make_audio.py"""
import wave
from pathlib import Path

import numpy as np

SR = 44100
OUT = Path(__file__).resolve().parent.parent / "audio"
rng = np.random.default_rng(7)


def t(sec):
    return np.arange(int(SR * sec)) / SR


def noise(sec, low):
    """Rauschen mit weicher Tiefpassgrenze in Hz."""
    n = int(SR * sec)
    spec = np.fft.rfft(rng.standard_normal(n))
    f = np.fft.rfftfreq(n, 1 / SR)
    x = np.fft.irfft(spec / (1 + (f / low) ** 2), n)
    return x / np.abs(x).max()


def sweep(f):
    return np.sin(2 * np.pi * np.cumsum(f) / SR)


def save(name, x, gain=0.85):
    x = np.tanh(x * 1.2)
    x = x / np.abs(x).max() * gain
    if name != "hum":
        x[-400:] *= np.linspace(1, 0, 400)
    with wave.open(str(OUT / f"{name}.wav"), "wb") as w:
        w.setnchannels(1)
        w.setsampwidth(2)
        w.setframerate(SR)
        w.writeframes((x * 32767).astype("<i2").tobytes())


OUT.mkdir(exist_ok=True)
x = t(0.35)
save("laser", sweep(260 + 1300 * np.exp(-x * 16)) * np.exp(-x * 13) + 0.35 * noise(0.35, 3000) * np.exp(-x * 45))
x = t(0.9)
save("kanone", sweep(45 + 170 * np.exp(-x * 14)) * np.exp(-x * 5) + 0.8 * noise(0.9, 900) * np.exp(-x * 9))
x = t(1.4)
save("torpedo", noise(1.4, 1300) * np.minimum(1, x * 9) * np.exp(-x * 2.6) + 0.4 * sweep(90 + 60 * x) * np.exp(-x * 2.5))
x = t(3.2)
save("boom", noise(3.2, 260) * np.exp(-x * 1.5) * 1.3 + sweep(28 + 60 * np.exp(-x * 5)) * np.exp(-x * 1.9) + 0.4 * noise(3.2, 2500) * np.exp(-x * 8))
x = t(1.9)
save("hyper", sweep(1500 * np.exp(-x * 5) + 50) * np.exp(-x * 2) * 0.7 + noise(1.9, 700) * np.exp(-((x - 0.12) * 6) ** 2) + sweep(48 + 0 * x) * np.exp(-x * 2))
x = t(0.14)
save("order", (np.sin(2 * np.pi * 880 * x) + 0.4 * np.sin(2 * np.pi * 1320 * x)) * np.exp(-x * 30), 0.5)
x = t(0.42)
save("call", np.sin(2 * np.pi * np.where(x < 0.16, 660, 990) * x) * np.exp(-(x % 0.16) * 11), 0.5)
x = t(1.1)
save("alarm", np.sign(np.sin(2 * np.pi * np.where((x * 3.6) % 1 < 0.5, 440, 330) * x)) * 0.4 * np.exp(-x * 1.2), 0.35)
x = t(0.8)
save("hit", noise(0.8, 380) * np.exp(-x * 7) + sweep(38 + 70 * np.exp(-x * 9)) * np.exp(-x * 6))
# Das Brummen besteht nur aus ganzen Schwingungen und lässt sich nahtlos wiederholen.
x = t(4.0)
hum = sum(a * np.sin(2 * np.pi * f * x + p) for f, a, p in [(42, 1, 0), (63, .5, 1), (84.25, .3, 2), (126, .15, 3), (168.5, .08, 1)])
save("hum", hum * (1 + 0.12 * np.sin(2 * np.pi * 0.5 * x)), 0.6)
