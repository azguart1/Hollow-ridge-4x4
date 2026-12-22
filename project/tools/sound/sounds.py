"""Everything that is not an engine. make(name) gives {file name: sound}. Names ending in _loop go round for ever; _1, _2, ... are takes of one short sound."""
import numpy as np
from foley import *
MUD = ["25-CC0-mud-sfx/mud_%02d.ogg" % i for i in (2, 3, 4, 5, 6, 8, 10, 12, 13, 14, 16, 17, 18, 19, 20, 23, 25)]
SLOP = ["40-cc0-water-splash-slime-sfx/slime_%02d.ogg" % i for i in (2, 3, 4, 8, 9, 10, 13, 15, 16)]
SPL = ["40-cc0-water-splash-slime-sfx/splash_%02d.ogg" % i for i in (2, 3, 5, 7, 8, 11, 12, 13, 14)]
WL = ["100-cc0-sfx-2/sfx100v2_loop_water_01.ogg", "100-cc0-sfx-2/sfx100v2_loop_water_02.ogg", "100-cc0-sfx-2/sfx100v2_loop_water_03.ogg", "40-cc0-water-splash-slime-sfx/loop_water_01.ogg", "40-cc0-water-splash-slime-sfx/loop_water_03.ogg"]
WM = "100-CC0-wood-metal-SFX/"; BFH = "75-cc0-breaking-falling-hit-sfx/bfh1_"; RPG = "80-CC0-RPG-SFX/"; S2 = "100-cc0-sfx-2/sfx100v2_"
STONE = [RPG + "stones_%02d.ogg" % i for i in (1, 2, 3, 4)] + [S2 + "stones_%02d.ogg" % i for i in (1, 2, 3)] + [BFH + "rock_falling_%02d.ogg" % i for i in range(1, 10)]
WOODF = [0, 62.5, 125, 250, 395, 560, 790]
def n_(s): return int(s * SR)
def texture(r, n, names, lo=.9, hi=1.1, size=1.0):      # one long water sound out of overlapping pieces, so nobody hears it repeat
    o = np.zeros(n); step = n_(size) // 2; k = max(2, round(n / step)); step = n / k
    for i in range(k):
        x = pitch(rec(names[r.integers(len(names))]), r.uniform(lo, hi)); m = int(step * 2)
        if len(x) < m: x = np.tile(x, m // len(x) + 1)
        a = r.integers(len(x) - m + 1); put(o, unit(x[a:a + m]) * np.sin(np.pi * np.arange(m) / m), i * step)
    return unit(o)
def lay(n, *parts):      # parts: (sound, start in seconds, gain)
    o = np.zeros(n)
    for x, at, g in parts: put(o, x, n_(at), g, wrap=False)
    return o
def ping(r, names, lo, hi): return pitch(rec(names[r.integers(len(names))]), r.uniform(lo, hi))
def wood_ring(x, k=1.0, wet=1.0):      # the log's own tones
    f = fr(len(x) + 6000); H = .15 + 0j
    for f0, q, g in ((62.5, 3, .5), (125, 4, .9), (250, 6, 1), (395, 7, .9), (560, 8, .7), (790, 9, .6), (1350, 9, .4), (2300, 8, .25)):
        f0 *= k; H = H + wet * g * (1j * f * f0 / q) / (f0 * f0 - f * f + 1j * f * f0 / q)
    return np.fft.irfft(np.fft.rfft(np.concatenate([x, np.zeros(6000)])) * H, len(x) + 6000)
def creak(r, secs, a, b, k, depth=.5): return unit(wood_ring(stick_slip(r, secs, lambda u: a + (b - a) * np.sin(np.pi * min(1, u * 1.15)) ** 1.5, depth), k)) * 1.0
def shape_(x, d0=.05, d1=.4): n = len(x); u = np.arange(n) / n; return x * np.minimum(1, u / d0) * np.minimum(1, (1 - u) / d1)

def mud(v):
    r = np.random.default_rng({"A": 11, "B": 12, "C": 13}[v]); o = {}; n = n_(5.0); w = slow(r, n, 2.2, .25, 1.0)
    lug = .55 + .45 * np.sin(2 * np.pi * np.arange(n) * 65 / n) ** 2      # tread blocks coming round, 13 a second
    if v == "A":
        o["roll_loop"] = eq(unit(scatter(r, n, MUD, 7, .62, 1.0, .5, 1, w)) + .35 * unit(noise(r, n, -.6) * w ** 2) , lp(5200, 1), hp(70), bell(260, 3))
        o["spin_loop"] = eq(unit(scatter(r, n, MUD + SLOP, 34, .75, 1.35, .6)) * (.6 + .4 * lug) + .30 * unit(eq(noise(r, n), hp(700), lp(5000, 1)) * lug * slow(r, n, 9, .3, 1)) + .4 * unit(eq(noise(r, n, -.3), lp(240)) * lug), hp(60), lp(8000, 1))
    elif v == "B":
        o["roll_loop"] = eq(unit(scatter(r, n, MUD, 5, .38, .62, .5, 1, w)) + .5 * unit(bubbles(r, n, 16, 5, 16, 1.5, w)) + .4 * unit(eq(noise(r, n, -.5), lp(200)) * w ** 2), lp(1900, 1), hp(45), bell(140, 4))
        o["spin_loop"] = eq(unit(scatter(r, n, MUD, 24, .42, .75, .6)) + .5 * unit(bubbles(r, n, 40, 4, 14, 1.6)) + .6 * unit(eq(noise(r, n, -.4), lp(260)) * lug ** 2) + .15 * unit(eq(noise(r, n), hp(500), lp(2500)) * lug), hp(45), lp(3200, 1), bell(120, 4))
    else:
        o["roll_loop"] = eq(unit(scatter(r, n, SLOP + SPL, 8, .7, 1.1, .5, 1, w)) + .45 * unit(bubbles(r, n, 60, 1.2, 7, 1.8, w)) + .25 * unit(scatter(r, n, MUD, 4, .7, 1)), hp(90), lp(8500, 1))
        o["spin_loop"] = eq(unit(scatter(r, n, SLOP + SPL, 38, .8, 1.4, .6)) + .4 * unit(bubbles(r, n, 120, 1, 6, 1.9)) + .4 * unit(eq(noise(r, n), hp(900), lp(6500, 1)) * lug * slow(r, n, 8, .2, 1)), hp(90), lp(10000, 1))
    k = {"A": .72, "B": .45, "C": .85}[v]; src = MUD if v != "C" else SLOP + MUD[:6]
    for i in range(4):      # the boot coming out: a slow pull that gets busier, then the pop
        m = n_(1.05); u = np.arange(m) / m; pull = scatter(r, m, src, 16, k * .75, k * 1.05, .5, 1, u ** 1.6) * (u < .74); R = {"A": 11, "B": 17, "C": 8}[v] * r.uniform(.8, 1.2)
        o["suck_%d" % (i + 1)] = shape_(lay(m, (unit(pull), 0, .55), (pitch(bubble(R, 1, .35), .8), .72, 3.4), (ping(r, src, k * .8, k), .73, 2.6), (bubble(R * .6, 1, .3), .79 + r.random() * .05, 1.6)), .15, .15)
    for i in range(5):      # a clod hitting the wheel arch
        m = n_(.5); f0 = {"A": 150, "B": 95, "C": 190}[v] * r.uniform(.85, 1.2)
        o["splat_%d" % (i + 1)] = fade(lay(m, (ping(r, src, k * .8, k * 1.3), .004, 1.1), (modes(m, [f0, f0 * 1.62, f0 * 2.7], [.045, .03, .02], [1, .5, .25], r, .04), 0, .75), (ping(r, src, k, k * 1.4), .05 + r.random() * .06, .5)), .001, .1)
    return o

def water(v):
    r = np.random.default_rng({"A": 21, "B": 22, "C": 23}[v]); o = {}; n = n_(6.0); w = slow(r, n, 1.6, .35, 1.0)
    if v == "A":
        o["wade_loop"] = eq(.8 * texture(r, n, WL[:3], .85, 1.05) * w + unit(scatter(r, n, SPL, 8, .55, .95, .5, 1, w)) + .25 * unit(eq(noise(r, n), hp(500), lp(5000, 1)) * w ** 2), hp(80), lp(9000, 1))
        o["creek_loop"] = eq(texture(r, n, WL, .95, 1.15, 1.4) + .35 * texture(r, n, WL[3:], 1, 1.2), hp(150), lp(9000, 1))
    elif v == "B":
        o["wade_loop"] = eq(unit(bubbles(r, n, 300, .9, 9, 1.8, w)) + .5 * unit(eq(noise(r, n, -.2), hp(350), lp(3800, 1)) * w ** 2) + .4 * unit(eq(noise(r, n, -.4), lp(320), hp(60)) * slow(r, n, 2.4) ** 2), hp(70), lp(8000, 1))
        o["creek_loop"] = eq(unit(bubbles(r, n, 420, .7, 6, 1.9)) + .22 * unit(eq(noise(r, n, -.2), hp(500), lp(4500, 1)) * slow(r, n, 3, .5, 1)), hp(200), lp(9000, 1))
    else:
        o["wade_loop"] = eq(.7 * texture(r, n, WL[:3], .5, .68) * w + unit(scatter(r, n, SPL, 6, .36, .6, .6, 1, w)) + .45 * unit(eq(noise(r, n, -.3), lp(420), hp(50)) * slow(r, n, 1.7) ** 2) + .3 * unit(eq(noise(r, n), hp(900), lp(7000, 1)) * slow(r, n, 2, 0, 1) ** 3), hp(50), lp(7000, 1), bell(170, 3))
        o["creek_loop"] = eq(texture(r, n, WL[:3], .7, .9, 1.4) + .3 * unit(bubbles(r, n, 160, 1.5, 9, 1.7)), hp(100), lp(7000, 1))
    k = {"A": .75, "B": .8, "C": .5}[v]
    for i in range(4):      # nose into the water: the slap, the sheet of spray, then bubbles
        m = n_(1.5 if v != "C" else 1.9); t = np.arange(m) / SR
        spray = noise(r, m) * np.minimum(1, t / .03) * np.exp(-t / .22); spray = pad_eq(spray, hp(600), lp(6000, 1))[:m]; slap = burst(r, n_(.12), .02, -.5) * 1.0; bub = bubbles(r, m, 160, 1, 10, 1.7, np.exp(-t / .4) * (t > .08))
        real = lay(m, (ping(r, SPL, k * .8, k), .01, 1), (ping(r, SPL, k, k * 1.3), .07 + r.random() * .1, .8), (ping(r, SPL, k * .9, k * 1.2), .22 + r.random() * .15, .6)); low = modes(m, [70 * r.uniform(.9, 1.1)], [.07], [1]) * np.minimum(1, t / .004)
        g = {"A": (.28, .5, .12, 1.0, .35), "B": (.5, .6, .5, 0, .4), "C": (.4, .5, .12, 1.0, .8)}[v]
        o["splash_%d" % (i + 1)] = fade(lay(m, (unit(spray), 0, g[0]), (slap / np.abs(slap).max(), 0, g[1]), (unit(bub), 0, g[2]), (real, 0, g[3]), (low, 0, g[4])), .001, .5)
    return o

def wood(v):
    r = np.random.default_rng({"A": 31, "B": 32, "C": 33}[v]); o = {}; k = {"A": 1.0, "B": .62, "C": 1.5}[v]
    snaps = [WM + "wood_breaking_01.ogg", WM + "wood_breaking_02.ogg", BFH + "wood_breaking_03.ogg", BFH + "wood_breaking_04.ogg", BFH + "wood_breaking_01.ogg", WM + "wood_cracking_03.ogg", WM + "wood_cracking_02.ogg", WM + "wood_cracking_04.ogg"]
    hits = [WM + "wood_hit_%02d.ogg" % i for i in (3, 4, 5, 7, 8, 9)] + [WM + "wood_hammer_01.ogg", WM + "wood_hammer_02.ogg", WM + "wood_slam_04.ogg", WM + "wood_misc_06.ogg", BFH + "wood_hit_01.ogg", BFH + "wood_hit_02.ogg"]
    for i in range(4):      # weight settling on the log
        s = {"A": 1.1, "B": 1.7, "C": .8}[v] * r.uniform(.85, 1.2); a, b = {"A": (22, 95), "B": (11, 46), "C": (45, 190)}[v]; c = creak(r, s, a * r.uniform(.8, 1.2), b * r.uniform(.8, 1.2), k * r.uniform(.9, 1.1), .45)
        m = len(c); u = np.arange(m) / m; c = c * np.sin(np.pi * np.minimum(1, u * 1.05)) ** .6
        extra = [(ping(r, [WM + "wood_squeak_01.ogg", WM + "wood_squeak_02.ogg"], .45, .7), s * r.uniform(.2, .5), 1.6)] if v == "A" else []
        o["creak_%d" % (i + 1)] = shape_(lay(m, (c, 0, 1), *extra), .05, .3)
    for i in range(4):      # fibres letting go: small ticks, the snap, splinters
        m = n_({"A": .75, "B": 1.05, "C": .5}[v]); p = {"A": .85, "B": .55, "C": 1.15}[v]; parts = []; at = .02
        for q in range(r.integers(2, 5)): parts.append((ping(r, snaps[4:], p, p * 1.4), at, r.uniform(.12, .3))); at += r.uniform(.025, .07)
        parts += [(ping(r, snaps[:4], p * .8, p), at, 1.1), (unit(wood_ring(np.r_[1.0, np.zeros(n_(.25))], k * r.uniform(.8, 1.1)))[:n_(.3)], at, .22 if v != "B" else .42), (burst(r, n_(.02), .003, 0), at, .22)]
        for q in range(r.integers(2, 6)): at += r.uniform(.03, .1); parts.append((ping(r, snaps[4:], p, p * 1.6), min(at, m / SR - .16), r.uniform(.08, .25)))
        o["crack_%d" % (i + 1)] = fade(lay(m, *parts), .002, .15)
    for i in range(5):      # tire bumping a log
        m = n_({"A": .4, "B": .6, "C": .28}[v]); f0 = {"A": 118, "B": 74, "C": 210}[v] * r.uniform(.88, 1.14); body = modes(m, [f0, f0 * 2.1, f0 * 3.4, f0 * 5.2, f0 * 7.7], np.array([.075, .05, .03, .018, .012]) * (1.4 if v == "B" else 1), [1, .7, .45, .3, .2], r, .03)
        o["knock_%d" % (i + 1)] = fade(lay(m, (body, 0, .55 if v == "A" else .9), (ping(r, hits, k * .72, k * .95), 0, .9 if v == "A" else .4), (burst(r, n_(.03), .004, -.2), 0, .15)), .0008, .12)
    n = n_(4.0); w = slow(r, n, 3, .3, 1)
    o["scrape_loop"] = eq(unit(scatter(r, n, [WM + "wood_squeak_01.ogg", WM + "wood_squeak_02.ogg", WM + "wood_falling_03.ogg", WM + "wood_falling_05.ogg", BFH + "wood_falling_01.ogg"], 9, .4 * k ** .5, .8 * k ** .5, .5, 1, w)) + .55 * unit(eq(noise(r, n, -.3), hp(150), lp(2600, 1)) * w * slow(r, n, 40, .2, 1)), bell(250 * k, 5, .5), bell(560 * k, 4, .4), hp(70), lp(6000, 1))
    return o

def tires():
    r = np.random.default_rng(41); o = {}; n = n_(5.0)
    grit = np.zeros(n)
    for q in range(n // SR * 900): j = r.integers(60, 420); put(grit, burst(r, j, j / SR / 4, .2), r.random() * n, np.exp(r.normal() * .9) * .3)
    o["gravel_loop"] = eq(unit(grit) + .75 * unit(scatter(r, n, STONE, 26, .7, 1.4, .7)) + .35 * unit(eq(noise(r, n, -.5), lp(260))) * slow(r, n, 5, .6, 1), hp(70), lp(9000, 1), bell(1300, -2, 1))
    o["dirt_loop"] = eq(unit(noise(r, n, -.55) * slow(r, n, 14, .45, 1)) + .3 * unit(grit) + .22 * unit(scatter(r, n, STONE, 5, .5, .9, .6)), hp(45), lp(2600, 1), bell(180, 3))
    o["rock_loop"] = eq(unit(noise(r, n, -.3) * slow(r, n, 22, .3, 1) ** 1.5) + .6 * unit(scatter(r, n, STONE, 12, .4, .75, .6)) + .35 * unit(eq(noise(r, n, -.4), lp(160)) * slow(r, n, 7) ** 2), hp(50), lp(4200, 1), bell(420, 2))
    for i in range(6):      # a stone thrown into the wheel arch
        m = n_(.22); f0 = r.uniform(420, 900); o["kick_%d" % (i + 1)] = fade(lay(m, (modes(m, [f0, f0 * 1.71, f0 * 2.63, f0 * 3.9], [.035, .025, .018, .012], [1, .7, .5, .4], r, .05), 0, .5), (ping(r, STONE, .8, 1.3)[:m], .001, .7), (burst(r, 200, .001, .3), 0, .5)), .0006, .08)
    for i in range(4):      # rubber on rubber
        s = r.uniform(.22, .5); m = n_(s); u = np.arange(m) / m; f0 = r.uniform(330, 620); f = f0 * (1 + .18 * np.sin(np.pi * u) - .1 * u + .012 * slow(r, m, 60, -1, 1)); ph = 2 * np.pi * np.cumsum(f) / SR
        saw = sum(np.sin(ph * h) / h ** 1.1 * (1 if h % 2 else .6) for h in range(1, 12)); am = .55 + .45 * slow(r, m, 45, 0, 1); x = saw * am + .5 * eq(noise(r, m), hp(700), lp(3500)) * am
        o["squeak_%d" % (i + 1)] = shape_(pad_eq(x, bell(900, 5, .5), lp(3800, 1), hp(220))[:m], .15, .45)
    for i in range(4):      # an old tire taking the weight: hollow, no ring
        m = n_(.45); f0 = r.uniform(58, 82); t = np.arange(m) / SR; o["bounce_%d" % (i + 1)] = fade(lay(m, (np.sin(2 * np.pi * (f0 * t + 6 * (1 - np.exp(-t / .03)) * .35)) * np.exp(-t / .075), 0, 1), (modes(m, [f0 * 3.1, f0 * 4.7], [.03, .02], [.5, .3], r, .05), 0, .7), (pad_eq(burst(r, n_(.12), .025, -.4), lp(900))[:n_(.12)], 0, .8 / 3)), .002, .15)
    return o

def body():
    r = np.random.default_rng(51); o = {}; sheet = [WM + "metal_sheet_%02d.ogg" % i for i in range(1, 7)]; slam = [WM + "metal_slam_01.ogg", WM + "metal_close_01.ogg", WM + "metal_hit_01.ogg", WM + "metal_hit_03.ogg", BFH + "metal_falling_01.ogg", BFH + "metal_falling_02.ogg"]
    for i in range(4):      # slap, body panel, low thump, bits
        m = n_(1.1); t = np.arange(m) / SR; f0 = r.uniform(60, 78); parts = [(np.sin(2 * np.pi * (f0 * t + 3 * (1 - np.exp(-t / .02)))) * np.exp(-t / .09), 0, 1.0), (ping(r, sheet, .5, .72), .002, .8), (ping(r, slam, .55, .8), .012, .7), (burst(r, n_(.05), .008, -.2), 0, .22)]
        for q in range(r.integers(4, 8)): parts.append((ping(r, sheet[:2] + slam[2:4] + STONE[:4], .8, 1.4), r.uniform(.12, .6), r.uniform(.05, .2)))
        o["crash_%d" % (i + 1)] = fade(soft(lay(m, *parts), 1.3), .0008, .3)
    for i in range(4):      # springs and shock absorbers bottoming out
        m = n_(.35); f0 = r.uniform(88, 125); o["clunk_%d" % (i + 1)] = fade(lay(m, (modes(m, [f0, f0 * 2.3, f0 * 4.1, f0 * 7.2], [.05, .035, .02, .012], [1, .6, .4, .25], r, .04), 0, .8), (ping(r, slam[:4], .5, .75), 0, .35), (modes(m, [f0 * 1.3], [.04], [1]), .055 + r.random() * .02, .35)), .001, .1)
    for i in range(4):      # tire meets rock
        m = n_(.4); t = np.arange(m) / SR; f0 = r.uniform(62, 90); o["thud_%d" % (i + 1)] = fade(lay(m, (np.sin(2 * np.pi * (f0 * t + 2.4 * (1 - np.exp(-t / .018)))) * np.exp(-t / .07), 0, 1), (ping(r, [BFH + "rock_hit_01.ogg", BFH + "rock_falling_01.ogg", BFH + "rock_falling_02.ogg"], .55, .85), .002, .5), (pad_eq(burst(r, n_(.1), .02, -.4), lp(1200))[:n_(.1)], 0, .2)), .001, .14)
    n = n_(4.0); w = slow(r, n, 9, .25, 1); x = noise(r, n) * w * slow(r, n, 60, .3, 1); f = fr(n); H = 0
    for f0 in (310, 530, 870, 1240, 1900, 2750, 3900): H = H + (1j * f * f0 / 9) / (f0 * f0 - f * f + 1j * f * f0 / 9)
    o["scrape_loop"] = eq(unit(np.fft.irfft(np.fft.rfft(x) * H, n)) + .5 * unit(eq(x, hp(300), lp(4500, 1))) + .5 * unit(scatter(r, n, STONE, 14, .5, .9, .6)) + .3 * unit(eq(noise(r, n, -.4), lp(220)) * w), hp(70), lp(6500, 1), bell(3000, -3))
    return o

def gear():      # winch, trailer, straps
    r = np.random.default_rng(61); o = {}; n = n_(4.0); t = np.arange(n) / SR; q = lambda f: round(f * 4) / 4; wob = 1 + .0 * t; ph = 2 * np.pi * q(118) * t + .5 * np.sin(2 * np.pi * q(3.5) * t)
    motor = sum(np.sin(ph * h + h) * a for h, a in ((1, .8), (2, 1), (3, .5), (4, .6), (6, .35), (8, .25), (11, .3), (22, .16))); whine = np.sin(ph * 11.5 / 1 * 1.0) * 0; load = slow(r, n, 1.2, .8, 1)
    clicks = np.zeros(n)
    for i in range(int(4 * 9)): put(clicks, modes(n_(.05), [1250, 2100, 3300], [.008, .006, .004], [1, .7, .5], r, .02), (i + r.normal() * .03) * n / 36, np.exp(r.normal() * .25))
    o["winch_loop"] = eq(unit(motor * load) + .35 * unit(clicks) + .3 * unit(eq(noise(r, n, -.2), hp(400), lp(3500, 1)) * (.7 + .3 * np.sin(ph))) , hp(90), lp(5500, 1))
    n = n_(5.0); ch = [RPG + "chain_%02d.ogg" % i for i in (1, 2, 3)]; tap = np.zeros(n)
    for i in range(46): f0 = r.uniform(260, 700); put(tap, modes(n_(.12), [f0, f0 * 2.2, f0 * 3.7], [.02, .014, .009], [1, .6, .5], r, .05), r.random() * n, np.exp(r.normal() * .8))
    o["rattle_loop"] = eq(unit(tap) + .32 * unit(scatter(r, n, ch, 5, .55, .9, .7)) + .35 * unit(eq(noise(r, n, -.5), lp(300)) * slow(r, n, 6) ** 2), hp(60), lp(6000, 1))
    for i in range(3): m = n_(1.0); o["chain_%d" % (i + 1)] = fade(pad_eq(lay(m, *[(ping(r, ch, .5, .85), .02 + j * .13 + r.random() * .05, r.uniform(.5, 1)) for j in range(5)]), lp(6500, 1), hp(150))[:m], .002, .2)
    big = [WM + "metal_slam_01.ogg", WM + "metal_sheet_03.ogg", WM + "metal_sheet_06.ogg"]
    for i in range(2): m = n_(1.2); f0 = 86 * r.uniform(.9, 1.1); o["ramp_%d" % (i + 1)] = fade(lay(m, (modes(m, [f0, f0 * 2.4, f0 * 3.9, f0 * 6.3], [.12, .1, .07, .05], [1, .6, .5, .3], r, .02), 0, .9), (ping(r, big, .5, .65), .003, .9), (ping(r, big, .7, .9), .16, .35), (ping(r, ch, .6, .8), .1, .2)), .001, .4)
    for i in range(2):      # ratchet strap: clack, clack, clack
        m = n_(1.15); parts = []
        for j in range(6): at = .03 + j * .17 + r.normal() * .008; parts += [(modes(n_(.07), [980, 1720, 2650, 4100], [.010, .008, .006, .004], [1, .8, .6, .4], r, .03), at, .8), (modes(n_(.07), [720, 1450, 2300], [.009, .007, .005], [1, .7, .5], r, .03), at + .055, .45), (burst(r, 300, .002, .1), at, .15)]
        o["ratchet_%d" % (i + 1)] = fade(lay(m, *parts), .001, .15)
    return o

def outside():
    r = np.random.default_rng(71); o = {}; n = n_(8.0)
    drops = np.zeros(n)
    for i in range(8 * 420): j = r.integers(80, 500); put(drops, burst(r, j, j / SR / 5, .1), r.random() * n, np.exp(r.normal() * 1.0) * .25)
    o["rain_loop"] = eq(unit(noise(r, n, -.25)) + .7 * unit(drops) + .3 * unit(bubbles(r, n, 260, .5, 2.2, 2.2)), hp(250), lp(7500, 1), bell(3000, -2, 1))
    g = slow(r, n, .9, .15, 1) ; g2 = slow(r, n, .6, .1, 1); o["wind_loop"] = eq(unit(eq(noise(r, n, -.5), lp(420), hp(60)) * g) + .5 * unit(eq(noise(r, n, -.2), hp(500), lp(2200)) * g2 ** 2), hp(50), lp(4000, 1))
    leaves = unit(eq(noise(r, n, 0), hp(1500), lp(6500, 1)) * slow(r, n, 1.1, .1, 1) ** 2); birds = np.zeros(n)
    kinds = [(3100, 900, .07, 6, .11), (4300, -1300, .05, 9, .075), (2350, 420, .16, 3, .24), (5200, 700, .035, 12, .055)]
    for i in range(15):
        f0, d, L, k, gap = kinds[r.integers(4)]; f0 *= r.uniform(.94, 1.07); at = r.random() * 8; far = r.uniform(.12, 1)
        for j in range(r.integers(max(2, k // 2), k + 1)): m = n_(L * r.uniform(.85, 1.1)); u = np.arange(m) / m; f = f0 + d * np.sin(np.pi * u) + 160 * np.sin(2 * np.pi * u * 4); put(birds, np.sin(2 * np.pi * np.cumsum(f) / SR) * np.sin(np.pi * u) ** 1.5, (at + j * gap) * SR, far * r.uniform(.6, 1))
    ir = np.zeros(n); m = n_(.7); ir[0] = 1; ir[n_(.02):n_(.02) + m] += noise(r, m) * np.exp(-np.arange(m) / SR / .16) * .02; birds = np.fft.irfft(np.fft.rfft(birds) * np.fft.rfft(ir), n)
    o["forest_loop"] = eq(.55 * leaves + 1.0 * unit(birds) + .35 * o["wind_loop"] / o["wind_loop"].std(), hp(120), lp(8000, 1))
    c = np.zeros(n)
    for f0, rate, g_ in ((4150, 2.25, 1), (4480, 1.875, .6), (3890, 2.625, .4)):
        for i in range(int(8 * rate)):
            for j in range(3): m = n_(.022); u = np.arange(m) / m; put(c, np.sin(2 * np.pi * f0 * np.arange(m) / SR) * np.sin(np.pi * u), (i / rate + j * .036 + r.normal() * .001) * SR, g_)
    o["night_loop"] = eq(unit(c) * .7 + .5 * o["wind_loop"] / o["wind_loop"].std() + .15 * leaves, hp(120), lp(7000, 1))
    return o
SETS = {"mud": (mud, "ABC"), "water": (water, "ABC"), "wood": (wood, "ABC"), "tires": (lambda v: tires(), "A"), "body": (lambda v: body(), "A"), "gear": (lambda v: gear(), "A"), "outside": (lambda v: outside(), "A")}
