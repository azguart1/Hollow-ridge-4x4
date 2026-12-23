"""The page to listen to and pick from. Engines are recorded out of the game first (tools/sound/record.gd), one stereo .raw each; the ground sounds are put together here at the game's levels.
python3 tools/sound/demo.py RECORDINGS OLD_SFX OUT.html      RECORDINGS holds v8_A.raw, v8_B.raw, v8_C.raw, v6_A.raw, i6_A.raw, i4_A.raw, diesel_A.raw and v8_old.raw; OLD_SFX is the sfx folder of the version before"""
import sys, os, glob, base64, subprocess, numpy as np
CAP, OLD, OUT = sys.argv[1:4]; SFX = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "..", "sfx"); SR = 44100; r = np.random.default_rng(3); db = lambda d: 10 ** (d / 20)
def load(f): return np.frombuffer(subprocess.run(["ffmpeg", "-v", "error", "-i", f, "-ac", "1", "-ar", str(SR), "-f", "f32le", "-"], capture_output=True, check=True).stdout, np.float32).astype(float)
def mp3(x, rate="128k"):
    x = np.clip(x, -.97, .97).astype(np.float32); ch = 1 if x.ndim == 1 else 2
    return base64.b64encode(subprocess.run(["ffmpeg", "-v", "error", "-f", "f32le", "-ar", str(SR), "-ac", str(ch), "-i", "-", "-b:a", rate if ch == 2 else "96k", "-f", "mp3", "-"], input=x.tobytes(), capture_output=True, check=True).stdout).decode()
def edge(x, a=.03, b=.12): x = x.copy(); i, j = int(a * SR), int(b * SR); u, w = np.linspace(0, 1, i), np.linspace(1, 0, j); x[:i] *= u if x.ndim == 1 else u[:, None]; x[-j:] *= w if x.ndim == 1 else w[:, None]; return x
PARTS = [("Idle", 2.0, 5.0), ("Medium", 5.6, 9.9), ("Hard pull", 10.0, 15.9), ("12 second drive", 16.8, 28.9)]
def engine(k, parts=PARTS):      # the recorder stops at 29.6 seconds; its start waits for loading, so count from the end
    x = np.fromfile(os.path.join(CAP, k + ".raw"), np.float32).reshape(-1, 2).astype(float) * db(6); x = np.concatenate([np.zeros((max(0, int(29.6 * SR) - len(x)), 2)), x]); return [(nm, mp3(edge(x[int(a * SR):int(b * SR)]))) for nm, a, b in parts]
class Mix:
    def __init__(s, secs, root=SFX): s.o = np.zeros(int(secs * SR)); s.root = root; s.last = {}
    def loop(s, name, curve, pitch=1.0):      # curve: [(second, dB), ...]
        x = load(os.path.join(s.root, name + "_loop.ogg")); n = len(s.o); i = np.arange(n) * pitch; x = np.interp(i % len(x), np.arange(len(x) + 1), np.r_[x, x[0]]); t = np.arange(n) / SR; s.o += x * np.interp(t, [c[0] for c in curve], [db(c[1]) if c[1] > -55 else 0 for c in curve]); return s
    def hit(s, name, at, d=0.0):
        fs = sorted(q for q in glob.glob(os.path.join(s.root, name + "_*.ogg")) if "_loop" not in q); k = r.integers(len(fs)); k = (k + 1) % len(fs) if s.last.get(name) == k else k; s.last[name] = k; x = load(fs[k]); i = int(at * SR); m = min(len(x), len(s.o) - i); s.o[i:i + m] += x[:m] * db(d); return s
    def out(s, g=3): return [("Play", mp3(edge(s.o * db(g))))]
def ground(g, slow, hits=()):      # crawl, then faster, then the wheels spin
    m = Mix(11.5); a, b = (("_slow", "_roll") if slow else ("_roll", "_roll"))
    if slow: m.loop("tires/A/" + g + a, [(0, -60), (.3, -6), (3.6, -5), (5, -14), (5.6, -60)], .93); m.loop("tires/A/" + g + b, [(0, -60), (3.4, -60), (5, -3), (7.4, -1), (7.9, -60)])
    else: m.loop("tires/A/" + g + b, [(0, -60), (.3, -9), (3.6, -8), (5, -2), (7.4, 0), (7.9, -60)], .97)
    m.loop("tires/A/" + g + "_slip", [(0, -60), (7.9, -60), (8.3, -1), (10.6, 0), (11.3, -60)])
    for name, at, d in hits: m.hit(name, at, d)
    return m.out()
rows = []
rows.append(("The K10's V8", "Pick a letter. B is in the game now.", [("A", "Stock farm truck: calm and deep", engine("v8_A"), ""), ("B", "Dual pipes: deep, with a burble", engine("v8_B"), "In the game now"), ("C", "Open pipes: loud and sharp", engine("v8_C"), "")]))
rows.append(("Old and new", "The same drive through the old game and the new one, at the same volume.", [("", "Old V8 (0.15): boxed in, with little clicks", engine("v8_old"), ""), ("", "New V8 (B)", engine("v8_B"), "")]))
D = PARTS[3:]; rows.append(("The other engines", "Cleaned up the same way. 12 second drive each.", [("", n, engine(k, D), "") for k, n in (("v6_A", "V6: Homesteader"), ("i6_A", "Straight six: the Jeeps"), ("diesel_A", "Army diesel: Old Mule"), ("i4_A", "Small four: The Tiller"))]))
mud = Mix(12).loop("mud/A/roll", [(0, -60), (.4, -8), (4.5, -3), (5, -60)]).loop("mud/A/spin", [(0, -60), (4.4, -60), (5, -4), (8, -1), (8.5, -60)])
for t in np.arange(5, 8.2, .28): mud.hit("mud/A/splat", t + r.random() * .1, r.uniform(-15, -8))
for t in (8.8, 9.9, 11.0 - .1): mud.hit("mud/A/suck", t, -6)
drops = [("tires/A/drop", t, d) for t, d in ((1.3, -9), (2.9, -6), (4.4, -8), (5.9, -5))]; tires = [("tires/A/bounce", t, d) for t, d in ((.6, -6), (2.0, -4), (3.5, -7), (4.9, -3), (6.4, -4))] + [("tires/A/rub", t, d) for t, d in ((1.0, -7), (2.4, -5), (4.0, -7), (5.5, -4))]
pebbles = [("tires/A/kick", t + r.random() * .2, r.uniform(-22, -13)) for t in np.arange(3.5, 11, .33)]; logs = [("wood/A/knock", t, d) for t, d in ((.8, -8), (2.7, -10), (4.6, -7), (6.2, -6))]
rows.append(("Tires, by ground", "First slow, then faster, then the wheels spin. No engine, so you hear only the tires.", [("", "Solid rock", ground("rock", True, drops), ""), ("", "Loose gravel", ground("gravel", True, pebbles), ""), ("", "Packed dirt", ground("dirt", False), ""), ("", "Grass and forest floor", ground("grass", False), ""), ("", "Mud: through it, spinning, stuck", mud.out(), ""), ("", "On old tires", ground("rubber", False, tires), ""), ("", "Over logs", ground("wood", False, logs), "")]))
old = Mix(8, OLD).loop("tires/A/rock", [(0, -60), (.3, -6), (7.5, -2), (8, -60)]); [old.hit("body/A/thud", t, -5) for t in (1.3, 2.9, 4.4, 5.9)]; sq = Mix(6, OLD); [sq.hit("tires/A/squeak", t, -6).hit("tires/A/bounce", t + .1, -3) for t in (.4, 1.7, 3.0, 4.4)]
rows.append(("Old tire sounds", "Gone from the game. Here only to compare.", [("", "Old rock: the mining sound", old.out(), ""), ("", "Old tires: the squeaky toy", sq.out(), "")]))
html = []; num = 0
for title, about, cells in rows:
    html.append('<section><h2>%s</h2><p>%s</p>' % (title, about))
    for v, name, plays, tag in cells:
        html.append('<div class="opt"><h3>%s%s%s</h3><div class="b">' % ('<b>%s</b> ' % v if v else "", name, " <em>%s</em>" % tag if tag else ""))
        for lab, data in plays: html.append('<button data-a="%d" aria-label="%s: %s">%s</button><script type="text/plain" id="a%d">%s</script>' % (num, name, lab, lab, num, data)); num += 1
        html.append('</div></div>')
    html.append('</section>')
os.makedirs(os.path.dirname(os.path.abspath(OUT)), exist_ok=True)
open(OUT, "w").write('''<!DOCTYPE html><html lang="en"><head><meta charset="utf-8"><meta name="viewport" content="width=device-width,initial-scale=1"><meta name="color-scheme" content="dark"><title>Hollow Ridge 0.16 sounds</title><style>
body{background:#14171a;color:#e6e3dc;font:18px/1.45 system-ui,sans-serif;margin:0 auto;max-width:820px;padding:20px 16px 60px}h1{font-size:26px;margin:0 0 6px}h2{font-size:22px;color:#f0a24e;margin:0 0 2px}h3{font-size:18px;font-weight:600;margin:18px 0 8px}h3 b{color:#f0a24e;font-size:22px;margin-right:4px}
p{margin:0 0 8px;color:#b9b6ae}section{border-top:1px solid #33393f;padding:20px 0 22px;margin-top:14px}em{font-style:normal;font-size:14px;color:#14171a;background:#8fc27a;border-radius:4px;padding:2px 7px;margin-left:6px;white-space:nowrap}
.b{display:grid;grid-template-columns:repeat(auto-fit,minmax(150px,1fr));gap:10px}button{font:600 19px system-ui,sans-serif;color:#e6e3dc;background:#272d33;border:1px solid #454d55;border-radius:10px;min-height:70px;cursor:pointer}button:focus-visible{outline:3px solid #f0a24e}button.on{background:#f0a24e;color:#14171a;border-color:#f0a24e}
</style></head><body><h1>Hollow Ridge 0.16 sounds</h1><p>Tap to play, tap again to stop. Good speakers or headphones show the low end best.</p>''' + "".join(html) + '''<script>
let now=null,btn=null;function stop(){if(now)now.pause();if(btn)btn.classList.remove("on");now=btn=null}
document.querySelectorAll("button").forEach(b=>b.onclick=()=>{const same=b===btn;stop();if(same)return;b.s=b.s||new Audio("data:audio/mpeg;base64,"+document.getElementById("a"+b.dataset.a).textContent);b.s.currentTime=0;now=b.s;btn=b;b.classList.add("on");now.onended=stop;now.play()})
</script></body></html>''')
print(OUT, "%.1f MB" % (os.path.getsize(OUT) / 1e6))
