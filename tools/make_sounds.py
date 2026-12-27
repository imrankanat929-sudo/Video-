"""Синтезирует звуки открытия яйца в sounds/*.ogg. Все звуки созданы с нуля, чужих записей нет.
   pip install numpy; python3 tools/make_sounds.py"""
import pathlib, subprocess, wave
import numpy as np
SR = 44100
rng = np.random.default_rng(4)
OUT = pathlib.Path(__file__).parent.parent / "sounds"
t_ = lambda d: np.arange(int(SR * d)) / SR
def put(buf, x, at, g=1.0):
    i = int(at * SR); x = x[: len(buf) - i]; buf[i:i + len(x)] += x * g
def band(x, lo, hi):
    f = np.fft.rfft(x); q = np.fft.rfftfreq(len(x), 1 / SR)
    return np.fft.irfft(f / (1 + (lo / np.maximum(q, 1)) ** 4) / (1 + (q / hi) ** 4), len(x))
def reverb(x, d=1.2, wet=.25):
    n = t_(d); ir = band(rng.standard_normal(len(n)) * np.exp(-n * 5.5 / d), 200, 5500); ir /= np.sqrt((ir ** 2).sum())
    m = len(x) + len(ir); y = np.fft.irfft(np.fft.rfft(x, m) * np.fft.rfft(ir, m), m)
    y[: len(x)] += x / max(wet, 1e-6) * 1.0; return y * wet
def modes(f, parts, d):  # ударный тон: сумма затухающих мод
    t = t_(d); return sum(a * np.sin(2 * np.pi * f * r * t) * np.exp(-t / k) for r, a, k in parts) * np.minimum(1, t * 900)
marimba = lambda f, d=1.2: modes(f, [(1, 1, .32), (3.93, .22, .09), (9.6, .05, .03)], d)
bell = lambda f, d=2.2: modes(f, [(1, .8, .7), (2.0, .25, .5), (2.76, .22, .35), (5.4, .08, .16)], d)
def pad(freqs, d, a=.25):  # мягкие струнные
    t = t_(d); y = 0
    for f in freqs:
        for det in (-.004, 0, .004):
            p = f * (1 + det) * t + .02 * np.sin(2 * np.pi * 5 * t)
            y = y + sum(np.sin(2 * np.pi * p * h) / h ** 1.6 for h in range(1, 7))
    return y / len(freqs) / 5 * np.minimum(1, t / a) * np.minimum(1, (d - t) / .5)
def thump(f0, f1, d, k): t = t_(d); return np.sin(2 * np.pi * (f1 * t + (f0 - f1) * k * (1 - np.exp(-t / k)))) * np.exp(-t / (d / 4))
def crunch(d, n, lo=900, hi=6500):  # скорлупа: россыпь коротких хрупких щелчков
    y = np.zeros(int(SR * (d + .1)))
    for at in np.sort(rng.random(n) ** 1.7 * d):
        L = int(SR * rng.uniform(.003, .014)); g = rng.standard_normal(L) * np.exp(-np.arange(L) / (L / 4))
        put(y, g, at, rng.uniform(.3, 1) * (1 - at / d * .6))
        put(y, modes(rng.uniform(1400, 3600), [(1, .35, .008), (1.7, .2, .005)], .05), at, .7)
    return band(y, lo, hi)
def whoosh(d, up=True):
    n = int(SR * d); x = rng.standard_normal(n); y = np.zeros(n); W = 2048
    for i in range(0, n - W, W // 2):
        k = i / n; c = 350 * 7 ** (k if up else 1 - k); y[i:i + W] += band(x[i:i + W], c * .6, c * 1.6) * np.hanning(W)
    k = np.linspace(0, 1, n); return y * (k ** 1.6 if up else (1 - k) ** 1.5 * np.minimum(1, k * 30))
N = {n: 440 * 2 ** ((i - 9) / 12) for i, n in enumerate("C C# D D# E F F# G G# A A# B".split())}
hz = lambda s: N[s[:-1]] * 2.0 ** (int(s[-1]) - 4)
def save(name, y, peak=.8):
    y = np.tanh(y / np.abs(y).max() * 1.15); y *= peak / np.abs(y).max(); y[-900:] *= np.linspace(1, 0, 900)
    p = OUT / f"{name}.wav"
    with wave.open(str(p), "wb") as w: w.setnchannels(1); w.setsampwidth(2); w.setframerate(SR); w.writeframes((y * 32767).astype("<i2").tobytes())
    subprocess.run(["ffmpeg", "-y", "-loglevel", "error", "-i", p, "-c:a", "libvorbis", "-q:a", "6", p.with_suffix(".ogg")], check=True); p.unlink()
def buf(d): return np.zeros(int(SR * d))
def main():
    OUT.mkdir(exist_ok=True)
    b = buf(.8); put(b, thump(150, 58, .35, .04), 0); put(b, band(rng.standard_normal(6000) * np.exp(-np.arange(6000) / 900), 200, 1800), 0, .35)
    put(b, crunch(.12, 9, 1500, 5000), .02, .25); put(b, thump(170, 80, .2, .03), .3, .4); save("drop", b)          # упало в солому
    b = buf(.4)
    for at, g in ((0, 1), (.1, .55)): put(b, modes(235, [(1, 1, .035), (2.4, .55, .022), (4.3, .25, .012)], .25), at, g); put(b, thump(120, 80, .15, .03), at, .5 * g)
    save("shake", reverb(b, .4, .5))                                                                                  # тук-тук изнутри
    save("crack", reverb(crunch(.24, 26), .35, .6), .7)                                                               # трещина
    b = buf(1.1); put(b, whoosh(.9), 0, 2)
    for i, n in enumerate("C5 E5 G5 B5 C6 E6 G6 B6 C7".split()): put(b, bell(hz(n), .7), .05 + i * .09, .05 + i * .022)
    put(b, pad([hz("C3"), hz("G3")], .95, .7), 0, .8); save("charge", reverb(b, .8, .4), .7)                          # набирает силу
    b = buf(1.2); put(b, thump(190, 44, .6, .05), 0, 1); put(b, crunch(.4, 60), 0, 1.1); put(b, whoosh(.5, False), 0, 1.3)
    for i in range(9): put(b, bell(rng.uniform(1800, 4200), .5), .08 + i * .045, .06)
    save("burst", reverb(b, .9, .45), .85)                                                                            # лопнуло
    b = buf(1.25)
    for i, at in enumerate((0, .35, .7)): put(b, thump(95 + i * 12, 62 + i * 8, .5, .04), at, .8 + i * .15); put(b, marimba(hz(("C3", "D#3", "F#3")[i])), at, .5)
    put(b, pad([hz("C3"), hz("D#3"), hz("F#3")], 1.2, .8), 0, .5); save("suspense", reverb(b, .8, .45), .75)          # кто там?
    b = buf(2)
    for i, n in enumerate("C5 E5 G5 C6".split()): put(b, marimba(hz(n)), i * .09, .8); put(b, bell(hz(n)), i * .09, .18)
    for n in "E5 G5 C6".split(): put(b, marimba(hz(n)), .45, .45); put(b, bell(hz(n) * 2), .45, .1)
    put(b, pad([hz("C4"), hz("E4"), hz("G4")], 1.6, .1), .4, .5); save("reveal", reverb(b, 1.1, .3))                  # обычное
    b = buf(3)
    for i, n in enumerate("G4 C5 E5 G5 A5 B5 C6 E6".split()): put(b, marimba(hz(n)), i * .075, .7); put(b, bell(hz(n) * 2), i * .075, .1)
    for ch, at, d in (("F3 A3 C4 F4", .6, .6), ("G3 B3 D4 G4", 1, .6), ("C3 G3 C4 E4 G4", 1.4, 1.5)):
        put(b, pad([hz(n) for n in ch.split()], d, .05), at, 1.3); put(b, thump(130, 60, .4, .04), at, .6)
        for n in ch.split()[-3:]: put(b, bell(hz(n) * 2), at, .2)
    for i in range(12): put(b, bell(hz(("C7", "E7", "G6", "B6")[i % 4]), .6), 1.45 + i * .07, .05)
    save("epic", reverb(b, 1.4, .32))                                                                                 # легендарное
    b = buf(4); put(b, thump(80, 34, 1.4, .1), 0, 1.2); put(b, pad([hz("C3"), hz("D#3"), hz("G3")], 1.4, .5), 0, 1)
    for i, n in enumerate("C5 D#5 G5 B5 D6 G6".split()): put(b, bell(hz(n)), .2 + i * .15, .25)
    put(b, whoosh(.6), .8, 1.5); put(b, thump(120, 40, 1, .08), 1.4, 1.4)
    put(b, pad([hz(n) for n in "G#2 G#3 C4 D#4 G4".split()], 1.1, .04), 1.4, 1.5); put(b, pad([hz(n) for n in "C3 G3 C4 E4 G4 B4".split()], 1.7, .1), 2.2, 1.6)
    for i, n in enumerate("G5 C6 E6 G6 B6 C7".split()): put(b, bell(hz(n)), 2.2 + i * .08, .22)
    save("secret", reverb(b, 1.8, .34))                                                                               # секретное
if __name__ == "__main__": main()
