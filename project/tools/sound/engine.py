"""Engine sounds from a small gas-flow model. Every cylinder breathes: fuel burns, the exhaust valve opens, the gas runs down real-length pipes,
bounces at the joints, goes through a muffler and out of the tailpipe. Everything repeats exactly after the loop's length, so loops have no seam."""
import os, numpy as np, scipy.io.wavfile as W, warnings
from numba import njit

SR = 47250            # sample rate of the loops: high enough that pitching them never eats the top end
OS = 2                # simulated at twice that
FS = SR * OS
C = 500.0             # speed of sound in hot exhaust gas, m/s
UNIT = 630            # samples of one engine cycle (two turns) in the fastest loop; the others are whole multiples, so all loops can run in step
BANDS = [12, 8, 6, 4, 3, 2]      # -> 750, 1125, 1500, 2250, 3000, 4500 rpm for a petrol engine
def rpm_of(m, unit=UNIT): return SR * 120.0 / (unit * m)

@njit(cache=True, fastmath=True)
def _lift(a, opens, closes):      # valve opening 0..1 at crank angle a (degrees, 0..720)
    d = (a - opens) % 720.0; w = (closes - opens) % 720.0
    if d >= w: return 0.0
    s = np.sin(np.pi * d / w); return min(1.0, 1.35 * s ** 1.4)

@njit(cache=True, fastmath=True)
def _flow(pa, pb):                # gas through a hole from pressure pa to pb (atm), choked when the difference is big
    if abs(pa - pb) < 0.006: return (pa - pb) * 30.5      # nearly still: keep it calm
    if pa >= pb:
        r = pb / pa
        if r < 0.528: return 0.685 * pa
        return pa * np.sqrt(max(0.0, 7.0 * (r ** 1.4286 - r ** 1.7143)))
    r = pa / pb
    if r < 0.528: return -0.685 * pb
    return -pb * np.sqrt(max(0.0, 7.0 * (r ** 1.4286 - r ** 1.7143)))

@njit(cache=True, fastmath=True)
def _read(buf, w, d):             # delay line, d samples back, in between samples too
    n = len(buf); p = w - d; i = int(np.floor(p)); f = p - i
    return buf[i % n] * (1 - f) + buf[(i + 1) % n] * f

@njit(cache=True, fastmath=True)
def _run(L, cyc, fire, bank, prim, blen, taill, chamb, volc, load, manif, burn, late, noise, noise2, cam, cr, valve, zc, steep, mute, mloss, cross, wallk, hiss, burn_deg, two_pipes, tail_r, warm):
    nc = len(fire); gam = 1.33
    N = 4096
    f1 = np.zeros((nc, N)); b1 = np.zeros((nc, N))         # exhaust ports to the collector and back
    f2 = np.zeros((2, N)); b2 = np.zeros((2, N))           # one pipe for each side
    f3 = np.zeros((2, N)); b3 = np.zeros((2, N))           # muffler chamber
    f4 = np.zeros((2, N)); b4 = np.zeros((2, N))           # tailpipe
    lp = np.zeros((8, max(nc, 2)))
    P = np.ones(nc); ex = np.zeros((2, L)); inn = np.zeros(L); prs = np.zeros((nc,)); knock = np.zeros((nc, L))
    dl = 720.0 * cyc / L; w = 0
    burnt = np.zeros(nc)
    tot = int(L * warm)
    start = (L - tot % L) % L
    for n in range(tot + L):
        k = (n + start) % L; rec = n >= tot; ang = k * dl
        for c in range(nc):
            a0 = ang - fire[c]; a = a0 % 720.0; cy = int(np.floor(a0 / 720.0)) % cyc      # 0 is the top of the burning stroke
            th = a * np.pi / 180.0
            V = 1.0 / (cr - 1.0) + 0.5 * (1 - np.cos(th)); th2 = (a + dl) * np.pi / 180.0; dV = 0.5 * (np.cos(th) - np.cos(th2))
            P[c] = P[c] * (V / (V + dV)) ** gam
            q = burn[c, cy]; bd = burn_deg
            if a < bd: P[c] += q * (np.pi * 0.5 / bd * np.sin(np.pi * a / bd)) * dl / V
            lt = late[c, cy]
            if lt > 0 and 150.0 < a < 190.0: P[c] += lt * dl / 40.0 / V
            le = _lift(a, cam[0], cam[1]); li = _lift(a, cam[2], cam[3])
            pm = _read(b1[c], w, prim[c]); lp[0, c] += 0.62 * (pm - lp[0, c]); pm = lp[0, c]
            u = 0.0
            if le > 0:
                lo = -1.5; hi = 3.0                  # the flow both the valve and the pipe agree on
                for it in range(16):
                    u = 0.5 * (lo + hi); pp = max(0.05, 1.0 + 2.0 * pm + zc * u)
                    if le * _flow(P[c], pp) > u: lo = u
                    else: hi = u
                pn = P[c] - gam * u * valve * dl / 180.0 / V
                P[c] = max(pn, min(P[c], pp)) if u > 0 else min(pn, max(P[c], pp))      # never past level
                u += u * min(abs(u), 1.5) * hiss * 0.10 * noise[(k * 1 + c * 7919) % L]
            f1[c, w % N] = 0.92 * (pm + zc * u)
            if li > 0:
                ui = li * 1.15 * _flow(manif, P[c]); pn = P[c] + gam * ui * valve * dl / 180.0 / V; P[c] = min(pn, max(P[c], manif)) if ui > 0 else max(pn, min(P[c], manif))
                if rec: inn[k] += ui
            if rec: knock[c, k] = P[c]
        # each side: ports meet in the collector
        for s in range(2):
            yo = 1.6; ys = 0.0; acc = 0.0
            for c in range(nc):
                if bank[c] == s:
                    # louder waves run a little faster, so their fronts get steep: the rasp of a hard pull
                    g = _read(f1[c], w, prim[c] * 1.0); g = _read(f1[c], w, max(2.0, prim[c] * (1.0 - steep * min(max(g, -0.5), 1.2))))
                    lp[1, c] += 0.8 * (g - lp[1, c]); prs[c] = lp[1, c]; acc += 2 * prs[c]; ys += 1.0
            if ys == 0: continue
            g = _read(b2[s], w, blen[s]); lp[2, s] += 0.5 * (g - lp[2, s]); back = lp[2, s] * 0.96
            pj = (acc + 2 * yo * back) / (ys + yo)
            for c in range(nc):
                if bank[c] == s: b1[c, w % N] = pj - prs[c]
            f2[s, w % N] = pj - back
        # both sides into one muffler, or one muffler each with a small link between
        a0_ = 0.0; a1_ = 0.0
        g = _read(f2[0], w, blen[0]); g = _read(f2[0], w, max(2.0, blen[0] * (1 - steep * 0.5 * min(max(g, -0.5), 1.0)))); lp[3, 0] += wallk * (g - lp[3, 0]); a0_ = lp[3, 0] * 0.95
        g = _read(f2[1], w, blen[1]); g = _read(f2[1], w, max(2.0, blen[1] * (1 - steep * 0.5 * min(max(g, -0.5), 1.0)))); lp[3, 1] += wallk * (g - lp[3, 1]); a1_ = lp[3, 1] * 0.95
        for s in range(2):
            if two_pipes == 0 and s == 1: continue
            m_in = (a0_ if s == 0 else a1_) if two_pipes else 0.0
            yc = mute[0]              # how much wider the chamber is than the pipe
            bk = _read(b3[s], w, chamb[s]); lp[4, s] += mloss * (bk - lp[4, s]); bk = lp[4, s] * mute[1]
            if two_pipes:
                m_in = m_in * (1 - cross) + (a1_ if s == 0 else a0_) * cross
                pj = 2 * (m_in + yc * bk) / (1 + yc); b2[s, w % N] = (pj - m_in)
            else:
                pj = 2 * (a0_ + a1_ + yc * bk) / (2 + yc); b2[0, w % N] = pj - a0_; b2[1, w % N] = pj - a1_
            f3[s, w % N] = pj - bk
            g = _read(f3[s], w, chamb[s]); lp[5, s] += mloss * (g - lp[5, s]); g = lp[5, s] * mute[1]
            bt = _read(b4[s], w, taill[s]); pj = 2 * (yc * g + bt) / (1 + yc); b3[s, w % N] = pj - g; f4[s, w % N] = pj - bt
            g = _read(f4[s], w, taill[s]); g = _read(f4[s], w, max(2.0, taill[s] * (1 - steep * 0.5 * min(max(g, -0.5), 1.0))))
            lp[6, s] += 0.55 * (g - lp[6, s]); b4[s, w % N] = -tail_r * lp[6, s]
            out = g + tail_r * lp[6, s]
            if rec: ex[s, k] = out + hiss * 0.07 * out * min(abs(out), 1.0) * noise2[(k + s * 5077) % L]
        w += 1
    return ex, inn, knock

def circ(x, H): return np.fft.irfft(np.fft.rfft(x) * H, len(x))
def freqs(n, sr=FS): return np.fft.rfftfreq(n, 1.0 / sr)
def bell(f, f0, db, oct_): return 10 ** (db / 20 * np.exp(-0.5 * (np.log2(np.maximum(f, 1) / f0) / oct_) ** 2))
def lowpass(f, fc, n=2): return 1 / np.sqrt(1 + (f / fc) ** (2 * n))
def highpass(f, fc, n=2): return 1 / np.sqrt(1 + (fc / np.maximum(f, 1e-3)) ** (2 * n))
def reso(f, f0, q): return 1j * f * f0 / q / (f0 * f0 - f * f + 1j * f * f0 / q)

def colored(rng, n, tilt):         # looping noise; tilt -1 is pink-ish in amplitude per octave terms
    f = freqs(n); S = rng.normal(size=len(f)) + 1j * rng.normal(size=len(f)); S *= np.maximum(f, 20) ** tilt; S[0] = 0; x = np.fft.irfft(S, n); return x / x.std()

def outdoors(n, seed=5, wet=0.22):  # ground bounce and a short soft tail from trees and banks
    r = np.random.default_rng(seed); ir = np.zeros(n); ir[0] = 1; ir[int(0.0031 * FS)] += 0.30; ir[int(0.0072 * FS)] -= 0.12
    m = int(0.16 * FS); t = np.arange(m) / FS; tail = r.normal(size=m) * np.exp(-t / 0.035); ir[int(.009 * FS):int(.009 * FS) + m] += wet * tail / np.sqrt((tail ** 2).sum())
    return np.fft.rfft(ir)
_ir = {}
def pipes(n, name):      # what the pipes, the muffler and the body do to the pulses. "own": many small resonances made here; else a file in ir/ (engine-sim, MIT)
    if (n, name) not in _ir:
        ir = np.zeros(n)
        if name == "own":
            r = np.random.default_rng(9); t = np.arange(int(.09 * FS)) / FS
            for f0 in np.geomspace(75, 9000, 90) * np.exp(r.normal(size=90) * .03): ir[:len(t)] += r.normal() * np.sin(2 * np.pi * f0 * t + r.random() * 6.3) * np.exp(-t / (.9 / f0 ** .75)) * (f0 / 300) ** .35
        else:
            with warnings.catch_warnings(): warnings.simplefilter("ignore"); sr, x = W.read(os.path.join(os.path.dirname(os.path.abspath(__file__)), "ir", name + ".wav"))
            x = x.astype(float); x = np.interp(np.arange(int(len(x) * FS / sr)) * sr / FS, np.arange(len(x)), x); ir[:len(x)] = x
        H = np.fft.rfft(ir); _ir[n, name] = H / np.sqrt((abs(H[(freqs(n) > 60) & (freqs(n) < 2000)]) ** 2).mean())
    return _ir[n, name]
TONE = [100, 200, 400, 800, 1600, 3200, 6400, 12800]      # how loud each octave should be, dB. Measured on real V8 recordings: the old loops had too much at 250-500 and next to nothing above 1000
def balance(x, fire, tone, edge, reach=13.0, how=0.9):      # pull a loop toward that balance, gently: octave-wide corrections only
    f = freqs(len(x)); P = np.abs(np.fft.rfft(x)) ** 2; c = np.geomspace(24, 18000, 40); have = np.array([10 * np.log10(P[(f > a / 1.42) & (f < a * 1.42)].sum() + 1e-9) for a in c])
    want = np.interp(np.log(c), np.log(TONE), tone); low = c < fire; want[low] = np.interp(np.log(fire), np.log(TONE), tone) - edge * np.log2(fire / c[low]); want[c < 34] -= 12 * np.log2(34 / c[c < 34])
    w = 10 ** (want / 10); d = want - have; d -= (d * w).sum() / w.sum(); g = np.clip(d * how, -reach, reach); return circ(x, 10 ** (np.interp(np.log(np.maximum(f, 1)), np.log(c), g) / 20) * highpass(f, 24, 2))

def ticks(rng, n, cyc, angles, jitter, freqs_, qs, level_var, hard=1.0):   # little knocks at fixed crank angles, ringing in the metal
    x = np.zeros(n)
    for a in angles:
        for c in range(cyc):
            p = ((a + 720 * c + rng.normal() * jitter) / (720.0 * cyc) * n) % n; g = np.exp(rng.normal() * level_var); i = int(p); fr = p - i
            x[i % n] += g * (1 - fr); x[(i + 1) % n] += g * fr
    f = freqs(n); H = sum(reso(f, f0 * 1.0, q) * a_ for (f0, a_), q in zip(freqs_, qs)); return circ(x, H * lowpass(f, 9000 * hard, 1))

def render(e, m, load, seconds=None, seed=1, parts=False):
    """One loop. e: the engine's numbers, m: length of a cycle in UNITs, load: 0 foot off, 1 full throttle."""
    seconds = seconds or (4.4 if m >= 12 else 2.8 if m >= 6 else 1.8)
    rng = np.random.default_rng(seed * 1000 + m * 10 + int(load * 5)); unit = e.get("unit", UNIT); rpm = rpm_of(m, unit)
    cyc = max(4, int(round(seconds * SR / (unit * m)))); L = unit * m * cyc * OS
    nc = len(e["fire"]); idle = m >= 12; low = min(1.0, max(0.0, (rpm_of(m) - 700) / 2500))
    v = e["rough_idle"] * (1 - low) ** 1.5 + e.get("rough", 0.04) if load < 0.5 else e.get("rough", 0.04) + 0.03
    fuel = load if load > 0.5 else (0.25 if m >= 8 else 0.16 - 0.08 * low)
    diesel = e.get("diesel", 0.0)
    burn = e["power"] * fuel * np.exp(rng.normal(size=(nc, cyc)) * v) * np.exp(rng.normal(size=nc) * e.get("uneven", 0.05))[:, None]
    if load < 0.5 and e["miss"] > 0: burn *= np.where(rng.random((nc, cyc)) < e["miss"] * (1 if m >= 8 else 0.6), 0.25, 1.0)
    late = np.where(rng.random((nc, cyc)) < e["pops"] * (low if load < 0.5 else 0), rng.uniform(0.35, 1.0, (nc, cyc)) * e["power"] * 0.55, 0.0)
    manif = 1.0 if diesel else (0.95 if load > 0.5 else 0.36 + 0.08 * (1 - low))
    s = lambda metres: np.maximum(3.0, np.array(metres, float) / C * FS)
    ex, inn, pr = _run(L, cyc, np.array(e["fire"], float), np.array(e["bank"], np.int64), s(e["prim"]), s(e["bankl"]), s(e["tail"]), s(e["chamber"]), 0.0, load, manif, burn, late,
        colored(rng, L, -0.15), colored(rng, L, 0.0), np.array(e["cam"], float), e["cr"], e["valve"] * 3000.0 / rpm, e["zc"], e["steep"] * (1.6 if load > 0.5 else 1.0), np.array(e["mute"], float), e["mloss"], e["cross"], e["wall"], e["hiss"] * (3.0 if load > 0.5 else 1.0),
        e.get("burn_deg", 55.0), int(e["duals"]), e["tail_r"], 1.0 if cyc > 12 else 2.0)
    f = freqs(L); o = np.zeros(L)
    e1 = ex[0] + (0.8 * np.roll(ex[1], int(.0021 * FS)) if e["duals"] else 0); rms = lambda x: np.sqrt((x ** 2).mean()) + 1e-9
    dif = np.minimum(f / 160.0, 1.0) ** 0.8 * lowpass(f, e["dull"] * (2.4 + 0.8 * low if load > 0.5 else 1.4 + 0.5 * low), 1.0)              # a small opening sends out high notes better than low ones
    E_ = circ(e1 - e1.mean(), dif * e["ex_eq"](f)); E_ = E_ / rms(E_) + e["body"] * (lambda y: y / rms(y))(circ(E_, pipes(L, e["ir"])))
    push = np.abs(circ(e1 - e1.mean(), lowpass(f, 900, 1))) ** 1.2; rush = circ(push * colored(rng, L, 0.0), highpass(f, 700, 1) * lowpass(f, 9000, 1))      # gas rushing out: hiss that comes and goes with the pulses, never single clicks
    E_ = E_ / rms(E_) + e["rush"] * (1.3 if load > .5 else .8) * rush / rms(rush)
    I_ = circ(inn - inn.mean(), highpass(f, 90, 2) * (sum(reso(f, a, q) * g for a, q, g in e["throat"])) * lowpass(f, 5000, 1))
    nz = np.maximum(inn, 0) ** 1.3 * colored(rng, L, 0.0); nz = circ(nz, reso(f, 900, 0.6) * lowpass(f, 9000, 1)); I_ = I_ / (np.sqrt((I_ ** 2).mean()) + 1e-9) + e["suck"] * nz / (np.sqrt((nz ** 2).mean()) + 1e-9)
    ang0 = np.array(e["fire"], float)
    M_ = ticks(rng, L, cyc, list(ang0 + 372) + list(ang0 + 235) + list(ang0 + 128) + list(ang0 + 580), 1.2, e["tick_f"], e["tick_q"], 0.18)
    fan = circ(colored(rng, L, -0.5), reso(f, 420, 0.6) * lowpass(f, 2500, 1)) * (rpm / 3000.0) ** 1.5
    K_ = 0
    if diesel:
        K_ = np.zeros(L); K0 = np.zeros(L)
        for c in range(nc):
            for y in range(cyc):
                p = ((ang0[c] + 720 * y + 3 + rng.normal() * 0.7) / (720.0 * cyc) * L) % L; K0[int(p)] += np.exp(rng.normal() * 0.35) * np.exp(0.18 * np.sin(c * 2.4))
        K_ = circ(K0, sum(reso(f, a, q) * g for a, q, g in e["knock_f"]) * lowpass(f, 5200, 2)); K_ = K_ / K_.std() * e["knock"] * (1.0 if load < 0.5 else 1.25)
    base = rms(E_)
    mixd = {"exhaust": E_, "intake": I_ / rms(I_) * base * e["in_mix"] * (1.0 if load > 0.5 else 0.28), "ticks": M_ / rms(M_) * base * e["tick_mix"] * (0.55 if load > 0.5 else 1.0),
        "fan": fan / rms(fan) * base * e["fan_mix"] * (0.4 + low), "knock": K_ * base if diesel else np.zeros(L)}
    x = sum(mixd.values()); x = circ(x, outdoors(L) * e["eq"](f)); fire = rpm / 120.0 * nc; tone = np.array(e["tone_on" if load > .5 else "tone_off"], float); x = balance(x, fire, tone, e["edge"]); x /= rms(x)
    dr = e["drive"] * (1.0 if load > 0.5 else 0.55); x = np.tanh(x * dr) / dr                      # a hint of overload, like a microphone near a loud pipe
    X = np.fft.rfft(x); X[0] = 0; n2 = L // OS; Y = X[:n2 // 2 + 1] * (freqs(L)[:n2 // 2 + 1] < SR * 0.47); y = np.fft.irfft(Y, n2) / OS
    return (y, rpm, cyc, mixd) if parts else (y, rpm, cyc)
