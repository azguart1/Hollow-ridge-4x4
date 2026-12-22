"""Demo files to listen to and the page to pick from. Engines were recorded out of the game (CAP folder, one .raw each); the rest is put together here at the game's levels."""
import sys, os, glob, json, base64, subprocess, numpy as np
CAP, OUT = sys.argv[1], sys.argv[2]; here = os.path.dirname(os.path.abspath(__file__)); SFX = os.path.join(here, "..", "..", "sfx"); SR = 44100; r = np.random.default_rng(3); os.makedirs(OUT, exist_ok=True)
NAMES = {k: v["name"] for k, v in json.load(open(os.path.join(here, "..", "..", "data", "sound_sets.json")))["engines"].items()}
def load(f): return np.frombuffer(subprocess.run(["ffmpeg", "-v", "error", "-i", f, "-ac", "1", "-ar", str(SR), "-f", "f32le", "-"], capture_output=True).stdout, np.float32).astype(float)
def mp3(x, path=None, rate="112k"):
    x = np.tanh(np.clip(x, -3, 3) * .8) / .8 * .89; return subprocess.run(["ffmpeg", "-y", "-v", "error", "-f", "f32le", "-ar", str(SR), "-ac", "1", "-i", "-", "-af", "alimiter=limit=0.84:level=0", "-b:a", rate, "-f", "mp3", path or "-"], input=x.astype(np.float32).tobytes(), capture_output=True, check=True).stdout
def edge(x, a=.04, b=.15): x = x.copy(); i, j = int(a * SR), int(b * SR); x[:i] *= np.linspace(0, 1, i); x[-j:] *= np.linspace(1, 0, j); return x
db = lambda d: 10 ** (d / 20); gap = np.zeros(int(1.1 * SR))
class Mix:
    def __init__(s, topic, v, secs): s.t, s.v, s.o, s.last = topic, v, np.zeros(int(secs * SR)), {}
    def f(s, name): return os.path.join(SFX, s.t, s.v, name + ".ogg")
    def loop(s, name, curve, topic=None, pitch=1.0):      # curve: [(second, dB), ...]
        x = load(os.path.join(SFX, topic or s.t, s.v if topic is None else "A", name + "_loop.ogg")); n = len(s.o); i = np.arange(n) * pitch; x = np.interp(i % len(x), np.arange(len(x) + 1), np.r_[x, x[0]]); t = np.arange(n) / SR
        s.o += x * db(np.interp(t, [c[0] for c in curve], [c[1] for c in curve])) * (np.interp(t, [c[0] for c in curve], [float(c[1] > -55) for c in curve])); return s
    def hit(s, name, at, d=0, topic=None, pitch=None):
        fs = sorted(glob.glob(os.path.join(SFX, topic or s.t, s.v if topic is None else "A", name + "_*.ogg"))); fs = [q for q in fs if "_loop" not in q]; k = r.integers(len(fs)); k = (k + 1) % len(fs) if s.last.get(name) == k else k; s.last[name] = k
        x = load(fs[k]); p = pitch or np.exp(r.uniform(-.07, .07)); x = np.interp(np.arange(int(len(x) / p)) * p, np.arange(len(x)), x); i = int(at * SR); m = min(len(x), len(s.o) - i); s.o[i:i + m] += x[:m] * db(d); return s
def mud(v):
    m = Mix("mud", v, 15); m.loop("roll", [(0, -60), (.4, -14), (3.2, -5), (4, -8), (8.8, -20), (9, -60), (11.2, -60), (11.8, -8), (14, -6), (14.8, -60)]); m.loop("spin", [(0, -60), (3.4, -60), (4, -3), (6.3, 1), (6.8, -8), (9.6, -9), (10.6, -2), (11.6, -4), (12.4, -60)])
    for t in np.arange(4, 6.6, .16): m.hit("splat", t + r.random() * .1, r.uniform(-14, -6))
    for t in (7.0, 8.1, 9.3, 10.4): m.hit("suck", t, -4)
    for t in np.arange(10.8, 12.4, .22): m.hit("splat", t + r.random() * .1, r.uniform(-15, -7))
    return m.o
def water(v):
    m = Mix("water", v, 14); m.loop("creek", [(0, -14), (2, -7), (14, -8)]); m.hit("splash", 2.0, -1).hit("splash", 2.35, -8); m.loop("wade", [(0, -60), (2, -60), (2.3, -3), (6, 0), (8, 3), (10.2, -4), (11.5, -14), (12.2, -60)]); m.hit("splash", 6.2, -6).hit("splash", 8.1, -4); return m.o
def wood(v):
    m = Mix("wood", v, 13); m.hit("knock", .2, -3).hit("knock", .9, -6).hit("creak", 1.5, -5).hit("creak", 3.3, -4).hit("crack", 4.9, -2).hit("knock", 6.0, -4).hit("knock", 6.35, -8).hit("crack", 7.0, -3); m.loop("scrape", [(0, -60), (7.6, -60), (8, -4), (9.6, -2), (10.2, -60)]); m.hit("creak", 9.9, -5).hit("crack", 11.6, -1); return m.o
def tires(_):
    m = Mix("tires", "A", 17); m.loop("dirt", [(0, -60), (.4, -10), (3, -4), (3.6, -60)]); m.loop("gravel", [(0, -60), (3.4, -60), (4, -9), (7.4, -2), (8, -60)]); [m.hit("kick", t + r.random() * .15, r.uniform(-14, -5)) for t in np.arange(4.6, 7.6, .25)]; m.loop("rock", [(0, -60), (8, -60), (8.5, -6), (11, -3), (11.5, -60)])
    for t in (8.8, 9.9, 10.7): m.hit("thud", t, -5, "body")
    for t in (12.1, 13.3, 14.4): m.hit("bounce", t, -2).hit("squeak", t + .25, -8)
    m.hit("squeak", 15.5, -6); return m.o
def metal(_):
    m = Mix("body", "A", 21); m.hit("clunk", .3, -4).hit("clunk", 1.1, -7).hit("crash", 2.2, 0).hit("crash", 4.0, -4); m.loop("scrape", [(0, -60), (5.4, -60), (5.7, -4), (7.4, -2), (7.8, -60)]); m.loop("winch", [(0, -60), (8.4, -60), (8.6, -2), (11.4, -2), (11.7, -60)], "gear"); m.hit("chain", 12.3, -3, "gear").hit("ratchet", 13.8, -3, "gear").hit("ramp", 15.3, -1, "gear"); m.loop("rattle", [(0, -60), (16.6, -60), (17, -5), (20.3, 0), (20.9, -60)], "gear"); return m.o
def outside(_):
    m = Mix("outside", "A", 21); m.loop("forest", [(0, -60), (.5, 0), (5, 0), (6, -60)]); m.loop("night", [(0, -60), (5.2, -60), (6, -2), (10, -2), (11, -60)]); m.loop("wind", [(0, -60), (10.2, -60), (11, 0), (15, 0), (16, -60)]); m.loop("rain", [(0, -60), (15.2, -60), (16.5, -2), (20, -1), (20.9, -60)]); return m.o
PARTS = [("Idle", 0, 4.4), ("Low rev", 4.6, 8.9), ("Medium rev", 9.2, 13.4), ("Hard pull", 13.7, 25)]
def engine(k): x = np.fromfile(os.path.join(CAP, k + ".raw"), np.float32).astype(float) * db(7); s = len(x) / 25; return [edge(x[int(a * s):int(b * s)]) for _, a, b in PARTS]
rows = []
def b64(x): return base64.b64encode(mp3(x, rate="88k")).decode()
for i, (n, title, vs, best) in enumerate([("v8", "V8", "ABC", "B"), ("v6", "V6", "ABC", "A"), ("i4", "4 cylinder", "ABC", "A")]):
    o = []; cells = []
    for v in vs: p = engine(n + "_" + v); cells.append((v, NAMES[n + "_" + v], [(PARTS[j][0], b64(p[j])) for j in range(4)])); o += [np.concatenate([q for z in p for q in (z, gap[:int(.4 * SR)])]), gap, gap]
    mp3(np.concatenate(o[:-2]), os.path.join(OUT, "%d_engine_%s_options_A_B_C.mp3" % (i + 1, title.replace(" ", "_"))), "160k"); rows.append((title + " engine", best, cells))
o = []; cells = []
for n, title in (("i6_A", "Jeep straight six"), ("diesel_A", "Army diesel")): p = engine(n); rows.append((title, "A", [("A", NAMES[n], [(PARTS[j][0], b64(p[j])) for j in range(4)])])); o += [np.concatenate([q for z in p for q in (z, gap[:int(.4 * SR)])]), gap, gap]
mp3(np.concatenate(o[:-2]), os.path.join(OUT, "4_engine_straight_6_then_diesel.mp3"), "160k")
SAY = {"mud": {"A": "Real mud", "B": "Deep and heavy", "C": "Wet and sloppy"}, "water": {"A": "Real water", "B": "Bubbly creek", "C": "Big and deep"}, "wood": {"A": "Real wood", "B": "Big old log", "C": "Dry and sharp"}}
for i, (n, f) in enumerate((("mud", mud), ("water", water), ("wood", wood))):
    o = []; cells = []
    for v in "ABC": x = edge(f(v) * db(-3)); cells.append((v, SAY[n][v], [("Play", b64(x))])); o += [x, gap, gap]
    mp3(np.concatenate(o[:-2]), os.path.join(OUT, "%d_%s_options_A_B_C.mp3" % (i + 5, n)), "160k"); rows.append((n.capitalize(), "A", cells))
for i, (file, title, f) in enumerate((("tires_and_old_rubber", "Tires: dirt, gravel, rock, old rubber", tires), ("springs_crash_scrape_winch_chain_strap_ramp_trailer", "Springs, crash, scrape, winch, chain, strap, ramp, trailer", metal), ("forest_night_wind_rain", "Forest, night, wind, rain", outside))): x = edge(f(0) * db(-3)); mp3(x, os.path.join(OUT, "%d_%s.mp3" % (i + 8, file)), "160k"); rows.append((title, "", [("", "", [("Play", b64(x))])]))
html = []; num = 0
for title, best, cells in rows:
    html.append('<section><h2>%s</h2>' % title)
    for v, name, plays in cells:
        html.append('<div class="opt">' + ('<h3>%s. %s%s</h3>' % (v, name, ' <em>Recommended</em>' if v == best and len(cells) > 1 else "") if v and len(cells) > 1 else "") + '<div class="b">')
        for lab, data in plays: html.append('<button data-a="%d">%s</button><script type="text/plain" id="a%d">%s</script>' % (num, lab, num, data)); num += 1
        html.append('</div></div>')
    html.append('</section>')
open(os.path.join(OUT, "Listen_and_pick.html"), "w").write('''<!DOCTYPE html><html lang="en"><head><meta charset="utf-8"><meta name="viewport" content="width=device-width,initial-scale=1"><meta name="color-scheme" content="dark"><title>Hollow Ridge sounds</title><style>
body{background:#14171a;color:#e6e3dc;font:17px/1.45 system-ui,sans-serif;margin:0 auto;max-width:760px;padding:20px 16px 60px}h1{font-size:25px;margin:0 0 6px}h2{font-size:21px;color:#f0a24e;margin:0 0 4px}h3{font-size:17px;font-weight:600;margin:14px 0 8px}
p{margin:0 0 20px;color:#b9b6ae}section{border-top:1px solid #33393f;padding:18px 0 20px}em{font-style:normal;font-size:14px;color:#14171a;background:#8fc27a;border-radius:4px;padding:2px 7px;margin-left:6px}
.b{display:grid;grid-template-columns:repeat(auto-fit,minmax(140px,1fr));gap:10px;margin-top:10px}button{font:600 17px system-ui,sans-serif;color:#e6e3dc;background:#272d33;border:1px solid #454d55;border-radius:8px;min-height:58px;cursor:pointer}button:focus-visible{outline:3px solid #f0a24e}button.on{background:#f0a24e;color:#14171a;border-color:#f0a24e}
</style></head><body><h1>Hollow Ridge sounds</h1><p>Tap to play, tap again to stop. Tell me the letter you like for each one. Headphones or real speakers show the low end best.</p>''' + "".join(html) + '''<script>
let now=null,btn=null;function stop(){if(now)now.pause();if(btn)btn.classList.remove("on");now=btn=null}
document.querySelectorAll("button").forEach(b=>b.onclick=()=>{const same=b===btn;stop();if(same)return;b.s=b.s||new Audio("data:audio/mpeg;base64,"+document.getElementById("a"+b.dataset.a).textContent);b.s.currentTime=0;now=b.s;btn=b;b.classList.add("on");now.onended=stop;now.play()})
</script></body></html>''')
