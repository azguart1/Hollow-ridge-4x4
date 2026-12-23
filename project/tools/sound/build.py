"""Makes every file in sfx/. Run: python3 tools/sound/build.py [engines [v8_B ...]] [sounds]    Needs numpy, numba and ffmpeg, and for "sounds" the CC0 recordings (CC0_DIR)."""
import sys, os, json, subprocess, numpy as np, scipy.io.wavfile as W
from scipy.signal import resample_poly
here = os.path.dirname(os.path.abspath(__file__)); ROOT = os.path.join(here, "..", "..", "sfx"); what = [a for a in sys.argv[1:] if a in ("engines", "sounds")] or ["engines", "sounds"]
def kw(x, sr):      # loudness as the ear hears it, about the same as LUFS for a steady sound
    f = np.fft.rfftfreq(len(x), 1 / sr); H = (1 / np.sqrt(1 + (38 / np.maximum(f, 1e-3)) ** 4)) * (1 + .585 * f ** 4 / (f ** 4 + 1500 ** 4)); return 20 * np.log10(np.sqrt((np.fft.irfft(np.fft.rfft(x) * H, len(x)) ** 2).mean()) + 1e-9) - .691
def peak(x): y = np.concatenate([x[-64:], x, x[:64]]); return np.abs(resample_poly(y, 4, 1)).max()      # between the samples too
def wav(path, x, sr): os.makedirs(os.path.dirname(path), exist_ok=True); W.write(path, sr, np.round(np.clip(x, -1, 1) * 32767).astype(np.int16))
def ogg(path, x, sr, q=5):
    os.makedirs(os.path.dirname(path), exist_ok=True); subprocess.run(["ffmpeg", "-y", "-v", "error", "-f", "f32le", "-ar", str(sr), "-ac", "1", "-i", "-", "-map_metadata", "-1", "-fflags", "+bitexact", "-flags:a", "+bitexact", "-c:a", "libvorbis", "-q:a", str(q), path], input=x.astype(np.float32).tobytes(), check=True)
LOOP = -20.0; TOP = 10 ** (-3 / 20)
def quiet(x, sr):      # start a loop at its softest spot: Ogg is a hair off at both ends, and there nobody hears it
    n = int(.012 * sr); e = np.fft.irfft(np.fft.rfft(np.abs(np.diff(np.r_[x, x[:1]], 1)) * 9 + np.abs(x)) * np.fft.rfft(np.r_[np.ones(n), np.zeros(len(x) - n)]), len(x)); return np.roll(x, -(int(e.argmin()) - n // 2))
def level(x, sr, loop): g = 10 ** ((LOOP - kw(x, sr)) / 20) if loop else TOP / peak(x); return x * min(g, TOP / peak(x))
if "engines" in what:
    import engine as E, engines as G
    info = {}
    def cut(y, cyc): return np.fft.rfft(y)[::cyc][:49]                      # the average turn, first 48 tones
    al = lambda a, b: float(np.real((a * np.conj(b)).sum()) / np.sqrt((abs(a) ** 2).sum() * (abs(b) ** 2).sum()))
    def best(a, refs):      # turn a loop so its pulses land on its neighbours' pulses: no doubling and no cancelling in the fades
        k = np.arange(len(a)); t = np.linspace(0, 1, 1441)[:-1]; sc = [sum(al(a * np.exp(-2j * np.pi * k * u), r) for r in refs) for u in t]; i = int(np.argmax(sc)); return t[i]
    def match(y, cyc, ref, upto=64):      # give every tone the same phase as in the engine's middle loop: then fades neither double nor thin out. Nobody hears the phase itself
        Y = np.fft.rfft(y); own = np.fft.rfft(y)[::cyc][:upto + 1]
        for k in range(1, upto + 1): a, b = int((k - .5) * cyc) + 1, int((k + .5) * cyc) + 1; Y[a:b] *= np.exp(1j * (np.angle(ref[k]) - np.angle(own[k])))
        return np.fft.irfft(Y, len(y))
    only = [a for a in sys.argv[1:] if "_" in a]      # "v8_B" makes just that one
    old = json.load(open(os.path.join(here, "..", "..", "data", "sound_sets.json")))["engines"]
    for n in G.ENGINES:
        for v, e in G.ENGINES[n].items():
            if only and "%s_%s" % (n, v) not in only: continue
            unit_ = e.get("unit", E.UNIT); sp = {}; ref = None
            for i, load in [(3, 1)] + [(i, l) for i in range(6) for l in (0, 1) if (i, l) != (3, 1)]:
                m = E.BANDS[i]; y, rpm, cyc = E.render(e, m, float(load))
                if ref is None: ref = np.fft.rfft(y)[::cyc]
                else: y = np.roll(y, int(round(best(cut(y, cyc), [ref[:49]]) * unit_ * m))); y = match(y, cyc, ref)
                y = level(y, E.SR, True); sp[i, load] = cut(y, cyc)
                wav(os.path.join(ROOT, "engine", n, v, "%s_%d.wav" % ("on" if load else "off", i + 1)), np.r_[y, y[:1]], E.SR)      # the first sample once more at the end: Godot plays the loop end point too
            r2 = lambda x: round(float(np.clip(x, -.3, .95)), 2)
            info["%s_%s" % (n, v)] = {"name": old["%s_%s" % (n, v)]["name"], "unit": unit_, "alike_off": [r2(al(sp[i, 0], sp[i + 1, 0])) for i in range(5)], "alike_on": [r2(al(sp[i, 1], sp[i + 1, 1])) for i in range(5)], "alike_load": [r2(al(sp[i, 0], sp[i, 1])) for i in range(6)]}
            print(n, v, info["%s_%s" % (n, v)], flush=True)
    f = os.path.join(here, "..", "..", "data", "sound_sets.json"); d = json.load(open(f)); d["engines"].update(info)
    open(f, "w").write('{\n  "engines": {\n' + ",\n".join('    %s: %s' % (json.dumps(k), json.dumps(x)) for k, x in d["engines"].items()) + '\n  },\n  "topics": %s\n}\n' % json.dumps(d["topics"]))
if "sounds" in what:
    import sounds as S
    just = [a for a in sys.argv[1:] if a in S.SETS]      # "sounds tires" makes just those
    for n, (f, vs) in S.SETS.items():
        if just and n not in just: continue
        for v in vs:
            for k, x in f(v).items(): x = x - x.mean() * (1 if k.endswith("_loop") else 0); loop = k.endswith("_loop"); x = quiet(x, S.SR) if loop else x; ogg(os.path.join(ROOT, n, v, k + ".ogg"), level(x, S.SR, loop), S.SR, 5 if loop else 6)
            print(n, v, "done", flush=True)
