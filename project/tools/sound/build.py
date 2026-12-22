"""Makes every file in sfx/. Run: python3 tools/sound/build.py [engines] [sounds]    Needs numpy, numba and ffmpeg, and for "sounds" the CC0 recordings (CC0_DIR)."""
import sys, os, json, subprocess, tempfile, numpy as np, scipy.io.wavfile as W
from scipy.signal import resample_poly
here = os.path.dirname(os.path.abspath(__file__)); ROOT = os.path.join(here, "..", "..", "sfx"); what = sys.argv[1:] or ["engines", "sounds"]
def kw(x, sr):      # loudness as the ear hears it, about the same as LUFS for a steady sound
    f = np.fft.rfftfreq(len(x), 1 / sr); H = (1 / np.sqrt(1 + (38 / np.maximum(f, 1e-3)) ** 4)) * (1 + .585 * f ** 4 / (f ** 4 + 1500 ** 4)); return 20 * np.log10(np.sqrt((np.fft.irfft(np.fft.rfft(x) * H, len(x)) ** 2).mean()) + 1e-9) - .691
def peak(x): y = np.concatenate([x[-64:], x, x[:64]]); return np.abs(resample_poly(y, 4, 1)).max()      # between the samples too
def wav(path, x, sr): os.makedirs(os.path.dirname(path), exist_ok=True); W.write(path, sr, np.round(np.clip(x, -1, 1) * 32767).astype(np.int16))
def ogg(path, x, sr, q=5):
    os.makedirs(os.path.dirname(path), exist_ok=True); subprocess.run(["ffmpeg", "-y", "-v", "error", "-f", "f32le", "-ar", str(sr), "-ac", "1", "-i", "-", "-map_metadata", "-1", "-fflags", "+bitexact", "-flags:a", "+bitexact", "-c:a", "libvorbis", "-q:a", str(q), path], input=x.astype(np.float32).tobytes(), check=True)
LOOP = -20.0; TOP = 10 ** (-3 / 20)
def level(x, sr, loop): g = 10 ** ((LOOP - kw(x, sr)) / 20) if loop else TOP / peak(x); return x * min(g, TOP / peak(x))
if "engines" in what:
    import engine as E, engines as G
    info = {}
    def cut(y, cyc): return np.fft.rfft(y)[::cyc][:49]                      # the average turn, first 48 tones
    al = lambda a, b: float(np.real((a * np.conj(b)).sum()) / np.sqrt((abs(a) ** 2).sum() * (abs(b) ** 2).sum()))
    def best(a, refs):      # turn a loop so its pulses land on its neighbours' pulses: no doubling and no cancelling in the fades
        k = np.arange(len(a)); t = np.linspace(0, 1, 1441)[:-1]; sc = [sum(al(a * np.exp(-2j * np.pi * k * u), r) for r in refs) for u in t]; i = int(np.argmax(sc)); return t[i]
    for n in G.ENGINES:
        for v, e in G.ENGINES[n].items():
            unit_ = e.get("unit", E.UNIT); got = {}; sp = {}
            for i, m in enumerate(E.BANDS):
                for load in (0, 1):
                    y, rpm, cyc = E.render(e, m, float(load)); y = level(y, E.SR, True); refs = [sp[q] for q in ((i - 1, load), (i, 0)) if q in sp]
                    if refs: y = np.roll(y, int(round(best(cut(y, cyc), refs) * unit_ * m)))
                    sp[i, load] = cut(y, cyc); wav(os.path.join(ROOT, "engine", n, v, "%s_%d.wav" % ("on" if load else "off", i + 1)), np.r_[y, y[:1]], E.SR)      # the first sample once more at the end: Godot plays the loop end point too
            r2 = lambda x: round(float(np.clip(x, -.3, .95)), 2)
            info.setdefault(n, {})[v] = {"unit": unit_, "alike_off": [r2(al(sp[i, 0], sp[i + 1, 0])) for i in range(5)], "alike_on": [r2(al(sp[i, 1], sp[i + 1, 1])) for i in range(5)], "alike_load": [r2(al(sp[i, 0], sp[i, 1])) for i in range(6)]}
            print(n, v, info[n][v], flush=True)
    json.dump(info, open(os.path.join(tempfile.gettempdir(), "hollow_engine_info.json"), "w"), indent=1)
if "sounds" in what:
    import sounds as S
    for n, (f, vs) in S.SETS.items():
        for v in vs:
            for k, x in f(v).items(): x = x - x.mean() * (1 if k.endswith("_loop") else 0); loop = k.endswith("_loop"); ogg(os.path.join(ROOT, n, v, k + ".ogg"), level(x, S.SR, loop), S.SR, 5 if loop else 6)
            print(n, v, "done", flush=True)
