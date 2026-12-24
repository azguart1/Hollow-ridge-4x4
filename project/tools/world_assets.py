"""Makes the ground pictures up close: turf, soil, crag, litter, gravel. Alpha is height, so one can grow over the next. And two pictures of plain noise.
Run it in the project folder: python3 tools/world_assets.py. Needs numpy, scipy, pillow. Everything is made from scratch."""
import numpy as np
from PIL import Image
from scipy import ndimage as nd
from scipy.spatial import cKDTree
n = 512
def tn(sig, seed, m=n):
    v = nd.gaussian_filter(np.random.default_rng(seed).standard_normal((m, m)), sig, mode='wrap'); return (v - v.mean()) / v.std()
def fbm(sig, seed, m=n, octaves=4):
    v = sum(tn(sig / 2 ** k, seed + k, m) * .55 ** k for k in range(octaves)); return v / v.std()
def unit(v): return np.clip((v - np.percentile(v, 1)) / (np.percentile(v, 99) - np.percentile(v, 1)), 0, 1)
def ramp(h, stops):
    x = [s[0] for s in stops]; return np.stack([np.interp(h, x, [s[1][c] for s in stops]) for c in range(3)], -1)
def cells(count, seed, squash=1.0, m=n):
    """Voronoi stones: distance to the nearest middle, to the edge, and a number for each stone. Wraps around."""
    r = np.random.default_rng(seed); p = r.random((count, 2)) * m; q = np.concatenate([p + [a * m, b * m] for a in (-1, 0, 1) for b in (-1, 0, 1)]); t = r.random(count)
    y, x = np.mgrid[0:m, 0:m]; warp = tn(9, seed + 50, m) * 2.2; at = np.stack([(y + warp).ravel(), (x + tn(9, seed + 51, m) * 2.2).ravel()], -1)
    d, i = cKDTree(q * [1, squash]).query(at * [1, squash], k=2); return d[:, 0].reshape(m, m), (d[:, 1] - d[:, 0]).reshape(m, m), t[i[:, 0] % count].reshape(m, m)
def light(h, strong):
    """Soft light from the top left, so small shapes read without a normal map."""
    gx = np.roll(h, -1, 1) - np.roll(h, 1, 1); gy = np.roll(h, -1, 0) - np.roll(h, 1, 0); return 1 + np.clip(-(gx + gy) * strong, -.35, .35)
def save(name, col, h):
    o = np.concatenate([col, (np.clip(h, 0, 1) * 255)[..., None]], -1); Image.fromarray(o.clip(0, 255).astype('u1')).save(f'tex/{name}.png'); c = col.reshape(-1, 3).mean(0); print(name, c.round())
def strokes(count, seed, long, wide, lean=0.0, spread=3.2, curl=.3):
    """Many short strokes on top of each other: grass blades, needles. Gives height and a number for each stroke."""
    r = np.random.default_rng(seed); h = np.zeros((n, n)); t = np.zeros((n, n))
    for k in range(count):
        a = lean + (r.random() - .5) * spread; L = long * (.6 + .8 * r.random()); x, y = r.random(2) * n; top = .25 + .75 * k / count; tone = r.random(); bend = (r.random() - .5) * curl
        s = np.arange(0, L, .7); aa = a + bend * s / L * 2; px = x + np.cumsum(np.cos(aa)) * .7; py = y + np.cumsum(np.sin(aa)) * .7; w = wide * (1 - (s / L) ** 1.6)
        for o in np.arange(-wide, wide + .5, .7):
            on = np.abs(o) <= w; ix = (px - np.sin(aa) * o)[on].astype(int) % n; iy = (py + np.cos(aa) * o)[on].astype(int) % n; h[iy, ix] = top * (.6 + .4 * s[on] / L); t[iy, ix] = tone
    return h, t

# turf: short blades over darker roots, clover here and there
h, t = strokes(9000, 1, 26, 1.7); soft = nd.gaussian_filter(h, .7, mode='wrap'); big = unit(tn(34, 3)); hh = soft * .8 + big * .2
c = ramp(soft, [(0, (38, 42, 22)), (.35, (58, 66, 32)), (.7, (80, 90, 44)), (1, (104, 110, 58))]) * (.86 + .28 * t[..., None]); c = c * (1 - .16 * big[..., None]) + np.array([30, 24, 4]) * (unit(tn(22, 5))[..., None] ** 2) * .55; save('turf', nd.gaussian_filter(c, (.5, .5, 0), mode='wrap'), hh)

# soil: packed earth with small stones pressed into it
base = unit(fbm(40, 11)); fine = unit(fbm(5, 21)); d, e, s = cells(900, 31); peb = np.clip(e / 5.5, 0, 1) * (s > .87) * np.clip(1.25 - d / 11, 0, 1); d2, e2, s2 = cells(5000, 33); grit = np.clip(e2 / 2.6, 0, 1) * (s2 > .82) * .5; up = np.maximum(peb, grit); hh = base * .35 + fine * .2 + up * .5; crack = np.exp(-(tn(13, 41) / .045) ** 2) * unit(tn(40, 42)) * .5
c = ramp(base * .6 + fine * .4, [(0, (100, 76, 51)), (.5, (128, 100, 69)), (1, (150, 121, 87))]); stone = ramp(s, [(0, (112, 92, 70)), (.87, (118, 97, 74)), (1, (146, 125, 100))]); k = np.clip(up * 1.6, 0, 1)[..., None]; c = c * (1 - k) + stone * k
c *= (light(nd.gaussian_filter(hh, .8, mode='wrap'), 1.3) * (1 - crack * .35))[..., None]; save('soil', c, hh)

# crag: layers of stone, broken by cracks
warp = fbm(60, 61) * 16; y, x = np.mgrid[0:n, 0:n]; lay = np.sin((y + warp) * 2 * np.pi / 64) * .5 + np.sin((y + warp * 1.4) * 2 * np.pi / 25.6 + 1) * .3; d, e, s = cells(46, 71, .55); d2, e2, s2 = cells(240, 73, .6); gap = np.clip(1 - e / 3.2, 0, 1); gap2 = np.clip(1 - e2 / 1.8, 0, 1) * (unit(tn(30, 75)) > .45); hh = unit(lay * .35 + s * 1.1 + s2 * .35 + fbm(12, 81) * .16) * (1 - gap * .38) * (1 - gap2 * .22)
c = ramp(hh, [(0, (52, 47, 43)), (.35, (86, 79, 72)), (.7, (110, 103, 94)), (1, (138, 130, 119))]) * (.94 + .06 * tn(1.2, 85))[..., None] * light(nd.gaussian_filter(hh, 1.1, mode='wrap'), 1.3)[..., None]; c = c * (1 - .16 * unit(tn(40, 87))[..., None]) + np.array([10, 7, 2]) * unit(tn(28, 88))[..., None]; save('crag', c, hh)

# litter: needles, small leaves and twigs on dark earth
h, t = strokes(7000, 91, 15, .8, 0, 6.3, .15); lh, lt = strokes(420, 93, 13, 4.2, 0, 6.3, .5); tw, _ = strokes(34, 95, 90, 1.6, 0, 6.3, .35); lh = np.where(lt > .45, lh, 0); base = unit(fbm(30, 97))
c = ramp(h, [(0, (45, 34, 24)), (.4, (78, 58, 38)), (1, (108, 80, 50))]) * (.84 + .3 * t[..., None]) * (.86 + .2 * base[..., None]); lf = ramp(lt, [(.45, (92, 78, 40)), (.7, (118, 82, 42)), (1, (136, 104, 54))]); k = (lh > 0)[..., None]; c = np.where(k, lf * (.75 + .35 * lh[..., None]), c); c = np.where((tw > 0)[..., None], np.array([72, 58, 46.]) * (.8 + .4 * tw[..., None]), c); save('litter', nd.gaussian_filter(c, (.6, .6, 0), mode='wrap'), np.clip(h * .5 + lh * .4 + tw * .5 + base * .2, 0, 1))

# gravel: round stones of three sizes
hh = np.zeros((n, n)); tone = np.zeros((n, n))
for count, seed, size in ((2600, 101, 6.5), (700, 103, 13), (150, 105, 26)):
    d, e, s = cells(count, seed); dome = np.clip(e / (size * .55), 0, 1) ** .6 * (s > (0 if count == 2600 else .62)) * (.45 + .55 * (count < 800)); on = dome > hh; hh = np.where(on, dome, hh); tone = np.where(on, (s * 7.13 + count) % 1, tone)
c = ramp(tone, [(0, (96, 89, 80)), (.4, (120, 111, 98)), (.75, (138, 126, 108)), (1, (152, 143, 130))]) * np.interp(hh, [0, .35, 1], [.42, .85, 1.05])[..., None] * light(nd.gaussian_filter(hh, 1.0, mode='wrap'), .8)[..., None]; save('gravel', c, hh)

# noise for clouds, wind and colour over wide ground: four kinds in one picture
m = 256; a = [unit(fbm(38, 201, m, 5)), unit(fbm(20, 211, m, 4)), unit(fbm(9, 221, m, 3)), unit(1 - np.abs(fbm(26, 231, m, 4)))]; Image.fromarray((np.stack(a, -1) * 255).astype('u1')).save('tex/noise.png')
# ripples: slope in red and green, height in blue
h = unit(fbm(11, 241, m, 3)); gx = (np.roll(h, -1, 1) - np.roll(h, 1, 1)); gy = (np.roll(h, -1, 0) - np.roll(h, 1, 0)); s = np.percentile(np.abs(gx), 99.7); Image.fromarray((np.stack([.5 + .5 * np.clip(gx / s, -1, 1), .5 + .5 * np.clip(gy / s, -1, 1), h], -1) * 255).round().astype('u1')).save('tex/ripple.png')
