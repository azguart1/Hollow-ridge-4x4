"""Mud, water, wood, tires, metal, weather. Built from two things: small CC0 recordings (see sfx/CREDITS.md) scattered as grains, and simple physical models:
bubbles that ring at 3 / radius Hz, wood that sticks and slips, struck bodies that ring in a few modes. Loops wrap round, so they have no seam."""
import numpy as np, subprocess, os, glob
SR = 44100
REC = os.environ.get("CC0_DIR", "/home/claude/lavenderdotpet/cc0-public-domain-sounds")
_c = {}
def rec(name):      # a recording, mono, trimmed, loudest point 1
    if name not in _c:
        r = subprocess.run(["ffmpeg", "-v", "error", "-i", os.path.join(REC, name), "-ac", "1", "-ar", str(SR), "-f", "f32le", "-"], capture_output=True).stdout
        x = np.frombuffer(r, np.float32).astype(float); x = x - x.mean(); m = np.abs(x).max(); on = np.where(np.abs(x) > m * .012)[0]; x = x[max(0, on[0] - 60):on[-1] + 1].copy()
        k = min(300, len(x) // 4); x[-k:] *= np.linspace(1, 0, k); x[:40] *= np.linspace(0, 1, 40); _c[name] = x / m
    return _c[name]
def fr(n): return np.fft.rfftfreq(n, 1.0 / SR)
def eq(x, *g):      # circular filter: product of gain curves
    H = 1.0
    for q in g: H = H * q(fr(len(x)))
    return np.fft.irfft(np.fft.rfft(x) * H, len(x))
def pad_eq(x, *g): n = len(x); return eq(np.concatenate([x, np.zeros(n // 2 + 4000)]), *g)[:n + 2000]
lp = lambda fc, n=2: lambda f: 1 / np.sqrt(1 + (f / fc) ** (2 * n))
hp = lambda fc, n=2: lambda f: 1 / np.sqrt(1 + (fc / np.maximum(f, 1e-3)) ** (2 * n))
bell = lambda f0, db, w=.7: lambda f: 10 ** (db / 20 * np.exp(-.5 * (np.log2(np.maximum(f, 1) / f0) / w) ** 2))
def noise(r, n, tilt=0.0): f = fr(n); S = (r.normal(size=len(f)) + 1j * r.normal(size=len(f))) * np.maximum(f, 25) ** tilt; S[0] = 0; x = np.fft.irfft(S, n); return x / x.std()
def slow(r, n, hz, lo=0.0, hi=1.0):      # a slow random wander that also loops
    k = max(3, int(n / SR * hz)); p = r.random(k); t = np.arange(n) / n * k; i = t.astype(int); u = t - i; u = u * u * (3 - 2 * u); return lo + (hi - lo) * (p[i % k] * (1 - u) + p[(i + 1) % k] * u)
def pitch(x, k): n = int(len(x) / k); return np.interp(np.arange(n) * k, np.arange(len(x)), x)
def put(o, x, at, g=1.0, wrap=True):
    i = int(at); n = len(o)
    if wrap: np.add.at(o, (i + np.arange(len(x))) % n, x * g)
    else: m = min(len(x), n - i); o[i:i + m] += x[:m] * g if m > 0 else 0
    return o
def scatter(r, n, names, rate, lo=.8, hi=1.25, gain=.6, power=1.0, shape=None):      # many takes thrown over a loop, never the same one twice running
    o = np.zeros(n); last = -1; cnt = int(rate * n / SR)
    for k in range(cnt):
        i = r.integers(len(names)); i = (i + 1) % len(names) if i == last and len(names) > 1 else i; last = i
        at = (k + r.random()) / cnt * n; w = 1.0 if shape is None else shape[int(at) % n]; put(o, pitch(rec(names[i]), np.exp(r.uniform(np.log(lo), np.log(hi)))), at, np.exp(r.normal() * gain) * w ** power)
    return o
def bubble(r_mm, amp=1.0, rise=.1, sr=SR):      # one air bubble in water
    f0 = 3000.0 / r_mm; d = 0.13 / (r_mm * .001) * .1 * .0144 * 7 + 0.0072 * (f0 * 1e-3) ** 1.5 * 40 + 14; T = min(.12, 6.0 / d); t = np.arange(int(T * sr)) / sr
    y = amp * np.sin(2 * np.pi * f0 * (t + rise * d * t * t * .5)) * np.exp(-d * t); y[:8] *= np.linspace(0, 1, 8)[:len(y[:8])]; return y
def bubbles(r, n, rate, lo=1.0, hi=9.0, alpha=1.9, shape=None, rise=.12):
    o = np.zeros(n)
    for k in range(int(rate * n / SR)):
        at = r.random() * n; u = r.random(); a = 1 - alpha; R = (lo ** a + u * (hi ** a - lo ** a)) ** (1 / a); w = 1.0 if shape is None else shape[int(at)]
        put(o, bubble(R, R / 6 * np.exp(r.normal() * .7), r.uniform(0, rise) if r.random() < .5 else 0), at, w)
    return o
def modes(n, fs, ds, gs, r=None, spread=0.0):      # something struck: a few tones dying away
    t = np.arange(n) / SR; o = np.zeros(n)
    for f, d, g in zip(fs, ds, gs): f = f * (1 + (r.normal() * spread if r is not None else 0)); o += g * np.sin(2 * np.pi * f * t) * np.exp(-t / d)
    return o
def burst(r, n, d, tilt=-.3, attack=.001): t = np.arange(n) / SR; return noise(r, n, tilt) * np.exp(-t / d) * np.minimum(1, t / attack)
def stick_slip(r, secs, rate, depth=.5):      # creaking: friction lets go in small jumps, faster when it moves faster
    n = int(secs * SR); o = np.zeros(n); at = 0.0; last = 0.0
    while at < n - 400:
        u = at / n; f = rate(u) * np.exp(r.normal() * depth * .35); gap = SR / f; a = np.sqrt(min(1.0, gap / SR / .03)) * np.exp(r.normal() * .25)
        i = int(at); k = np.arange(min(90, n - i)); o[i:i + len(k)] += a * np.exp(-k / 9.0) * (1 - k / 14.0); at += gap
    return o
def fade(x, a=.004, b=.03): x = x.copy(); i = int(a * SR); j = int(b * SR); x[:i] *= np.linspace(0, 1, i) ** 2; x[-j:] *= np.linspace(1, 0, j) ** 1.5; return x
def unit(x): return x / (np.sqrt((x ** 2).mean()) + 1e-12)
def soft(x, k=1.0): return np.tanh(x * k) / k
