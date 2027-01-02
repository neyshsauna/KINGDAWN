# Kampfklänge selbst erzeugen (CC0): Hieb (Luftzischen), Treffer (dumpf mit Schnitt), Schild (Holz/Metall). Aufruf im Ordner godot/: python3 tools/klaenge_kampf.py
import numpy as np
from scipy.signal import butter, sosfilt
from scipy.io import wavfile
R = 44100
def band(x, lo, hi): return sosfilt(butter(2, [lo, hi], 'bandpass', fs=R, output='sos'), x)
def out(n, x, spitze=0.8):
    x = x / np.abs(x).max() * spitze; f = min(300, len(x) // 4); x[-f:] *= np.linspace(1, 0, f)
    wavfile.write('assets/sound/%s.wav' % n, R, (x * 32767).astype(np.int16))
for i in range(3):   # Hieb: Rauschen, dessen Tonhöhe mit der Klinge steigt und fällt
    g = np.random.default_rng(i); d = 0.24 + 0.03 * i; n = int(R * d); t = np.linspace(0, 1, n); w = g.standard_normal(n); x = np.zeros(n)
    for m, (lo, hi) in zip((0.25, 0.42, 0.55, 0.72), ((260, 620), (500, 1200), (900 + 120 * i, 2300), (420, 1000))): x += band(w, lo, hi) * np.exp(-((t - m) / 0.16) ** 2)
    out('hieb%d' % (i + 1), x, 0.7)
for i in range(2):   # Treffer: tiefer Schlag, kurzer Schnitt
    g = np.random.default_rng(10 + i); n = int(R * 0.26); t = np.arange(n) / R; f = 120 - 25 * i
    x = np.sin(2 * np.pi * (f * t + 55 * (1 - np.exp(-t * 30)) / 30)) * np.exp(-t * 20) + 0.55 * band(g.standard_normal(n), 300, 1400) * np.exp(-t * 38) * 3 + 0.25 * band(g.standard_normal(n), 2500, 7000) * np.exp(-t * 60) * 3
    out('treffer%d' % (i + 1), np.tanh(x * 1.4))
for i in range(2):   # Schild: Holzschlag mit Eisenrand (unharmonische Teiltöne)
    g = np.random.default_rng(20 + i); n = int(R * 0.42); t = np.arange(n) / R; x = 0.9 * np.sin(2 * np.pi * (165 + 20 * i) * t) * np.exp(-t * 26) + 1.6 * band(g.standard_normal(n), 400, 2200) * np.exp(-t * 55)
    for f, a, k in ((742, .30, 15), (1187, .24, 17), (1913, .16, 21), (2870, .10, 27), (4130, .06, 34)): x += a * np.sin(2 * np.pi * f * (1 + 0.03 * i) * t) * np.exp(-t * k)
    out('schild%d' % (i + 1), np.tanh(x))
