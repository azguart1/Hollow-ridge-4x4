"""The engines and their A, B, C characters. Firing angles in crank degrees over the two turns of one cycle."""
from engine import bell, lowpass, highpass
import numpy as np
TICK_F = [(1650, 1.0), (2900, 0.9), (4300, 0.8), (780, 0.5), (6900, 0.7)]; TICK_Q = [4, 4, 4, 3, 3]
BASE = dict(cam=[128, 372, 344, 590], cr=8.6, valve=4.5, power=3.2, zc=0.9, dull=900.0, steep=0.05, mute=[5.0, 0.80], mloss=0.42, cross=0.0, wall=0.6, hiss=0.18, duals=False, tail_r=0.6,
    rough_idle=0.05, rough=0.04, uneven=0.05, miss=0.0, pops=0.0, drive=0.30, in_mix=0.35, tick_mix=0.10, fan_mix=0.10, suck=0.5,
    tick_f=TICK_F, tick_q=TICK_Q, throat=[(135, 2.0, 0.8), (260, 2.0, 1.0), (520, 2.5, 0.6)], ex_eq=lambda f: 1.0, eq=lambda f: 1.0,
    ir="own", body=0.8, rush=0.16, edge=3.0, tone_on=[0, 0, -4, -8, -12, -16, -21, -29], tone_off=[0, -1, -6, -11, -16, -20, -25, -33])
def make(**k): d = dict(BASE); d.update(k); return d
def order(o, step): a = [0.0] * len(o); [a.__setitem__(c - 1, i * step) for i, c in enumerate(o)]; return a

# ---- V8, 90 degrees apart, firing order 1-8-4-3-6-5-7-2: each side gets its pulses 180, 90, 180 and 270 degrees apart. That is the burble.
V8 = dict(fire=order([1, 8, 4, 3, 6, 5, 7, 2], 90.0), bank=[0, 1] * 4)
# ---- V6, 120 degrees apart, sides take turns. Pipes of unequal length to the Y give the growl
V6 = dict(fire=order([1, 6, 5, 4, 3, 2], 120.0), bank=[0, 1] * 3)
V6_ODD = dict(fire=[0.0, 630.0, 480.0, 390.0, 240.0, 150.0], bank=[0, 1] * 3)      # 90 and 150 degrees in turn, like the old Buick and Jeep V6
# ---- four in line, 180 degrees apart, one manifold
I4 = dict(fire=order([1, 3, 4, 2], 180.0), bank=[0] * 4)
I6 = dict(fire=order([1, 5, 3, 6, 2, 4], 120.0), bank=[0] * 6)

ENGINES = {
 "v8": {
  "A": make(**V8, prim=[.52, .50, .40, .38, .28, .26, .16, .14], bankl=[1.25, 2.15], chamber=[.55, .55], tail=[1.9, 1.9], mute=[5.5, .74], in_mix=.30, body=.9, tone_on=[1, 1, -4, -9, -13, -17, -22, -30], tone_off=[1, 0, -6, -12, -17, -21, -26, -34], eq=lambda f: bell(f, 130, 3, .7) * lowpass(f, 5200, 1)),
  "B": make(**V8, prim=[.62, .60, .48, .46, .34, .32, .20, .18], bankl=[2.1, 2.35], dull=1300, chamber=[.62, .66], tail=[1.5, 1.6], duals=True, cross=.10, mute=[2.6, .84], mloss=.6, rough_idle=.10, cam=[112, 392, 322, 612],
      power=3.7, pops=0, steep=.07, in_mix=.28, drive=.42, tick_mix=.08, ir="mild_exhaust", body=1.2, tone_on=[2, 1, -3, -7, -11, -15, -20, -28], tone_off=[2, 0, -5, -10, -15, -19, -24, -32], eq=lambda f: bell(f, 52, -4, .4) * bell(f, 110, 3, .6) * bell(f, 320, 4, .7)),
  "C": make(**V8, prim=[.95, .88, .92, .84, .86, .94, .90, .82], bankl=[1.5, 1.7], dull=2200, chamber=[.42, .46], tail=[1.1, 1.2], duals=True, cross=.05, mute=[1.8, .80], mloss=.8, wall=.8, rough_idle=.08, cam=[108, 396, 318, 616],
      power=4.2, pops=.08, steep=.10, hiss=.10, in_mix=.45, drive=.42, tick_mix=.10, ir="minimal_muffling_02", body=1.0, rush=.2, tone_on=[0, 0, -2, -4, -8, -12, -17, -25], tone_off=[1, 0, -4, -8, -12, -16, -21, -29], eq=lambda f: bell(f, 52, -3, .4) * bell(f, 240, 3, .8) * bell(f, 1600, 4, .9)),
 },
 "v6": {
  "A": make(**V6, prim=[.42, .40, .30, .28, .18, .16], bankl=[.95, 1.95], chamber=[.45, .45], tail=[1.7, 1.7], mute=[5.0, .76], in_mix=.34, tone_on=[-1, 1, -3, -8, -12, -16, -21, -29], eq=lambda f: bell(f, 170, 3, .7) * bell(f, 480, 2, .6) * lowpass(f, 5600, 1)),
  "B": make(**V6_ODD, prim=[.42, .40, .30, .28, .18, .16], bankl=[1.1, 1.9], dull=1200, chamber=[.5, .5], tail=[1.5, 1.5], mute=[3.6, .82], mloss=.5, rough_idle=.09, uneven=.08, drive=.42, pops=0, steep=.07, in_mix=.3, tick_mix=.13, tone_on=[1, 1, -3, -8, -12, -16, -21, -29], eq=lambda f: bell(f, 140, 3, .7) * bell(f, 550, 2, .7)),
  "C": make(**V6, prim=[.7, .66, .62, .7, .64, .6], bankl=[1.0, 1.75], dull=2300, chamber=[.40, .40], tail=[1.3, 1.3], mute=[2.2, .78], mloss=.75, wall=.8, power=4.0, pops=.06, steep=.10, hiss=.10, in_mix=.5, drive=.42, ir="minimal_muffling_02", rush=.2, tone_on=[-2, 0, -2, -5, -9, -13, -18, -26], tone_off=[-1, 0, -5, -9, -13, -17, -22, -30], eq=lambda f: bell(f, 260, 3, .8) * bell(f, 1500, 4, .9)),
 },
 "i4": {
  "A": make(**I4, prim=[.40, .30, .26, .36], bankl=[2.3, 2.3], dull=1100, chamber=[.42, .42], tail=[1.4, 1.4], mute=[5.0, .76], uneven=.07, in_mix=.45, tick_mix=.14, tone_on=[-2, 0, -2, -7, -11, -15, -20, -28], eq=lambda f: bell(f, 230, 3, .8) * lowpass(f, 6000, 1)),
  "B": make(**I4, prim=[.34, .22, .18, .30], bankl=[1.2, 1.2], dull=1700, chamber=[.36, .36], tail=[.7, .7], mute=[2.8, .84], mloss=.6, uneven=.16, rough_idle=.10, miss=.05, pops=0, steep=.08, tick_mix=.24, in_mix=.3, drive=.5, tone_on=[0, 0, -2, -5, -9, -13, -19, -28], tone_off=[0, 0, -4, -8, -12, -16, -22, -31], eq=lambda f: bell(f, 170, 3, .7) * bell(f, 900, 3, .8)),
  "C": make(**I4, prim=[.72, .7, .7, .74], bankl=[1.8, 1.8], dull=2500, chamber=[.38, .38], tail=[1.25, 1.25], mute=[2.0, .78], mloss=.8, wall=.85, power=4.0, pops=.06, steep=.11, hiss=.10, in_mix=.6, drive=.45, ir="minimal_muffling_02", rush=.2, tone_on=[-3, 0, -1, -4, -8, -12, -17, -25], eq=lambda f: bell(f, 330, 3, .8) * bell(f, 1900, 4, .9)),
 },
 "i6": {
  "A": make(**I6, prim=[.52, .40, .28, .24, .36, .50], bankl=[2.0, 2.0], chamber=[.5, .5], tail=[1.8, 1.8], mute=[5.0, .76], uneven=.05, in_mix=.40, tick_mix=.15, tone_on=[-1, 1, -3, -8, -12, -16, -21, -29], eq=lambda f: bell(f, 200, 3, .8) * bell(f, 420, 2, .6) * lowpass(f, 5600, 1)),
 },
 "diesel": {      # turns at half the speed the game shows: 415 to 2490 rpm
  "A": make(**I6, unit=1140, diesel=1.0, cr=17.5, burn_deg=38.0, power=2.6, cam=[134, 366, 350, 580], prim=[.7, .55, .4, .35, .5, .68], bankl=[1.6, 1.6], chamber=[.7, .7], tail=[2.4, 2.4], mute=[3.4, .82], mloss=.5, rough_idle=.10, uneven=.10,
      knock=.85, knock_f=[(620, 3.0, .8), (1150, 4.0, 1.0), (1900, 5.0, .9), (2900, 5.0, .6)], in_mix=.35, tick_mix=.16, fan_mix=.22, drive=.5, edge=2.0, tone_on=[2, 0, -4, -5, -8, -11, -18, -28], tone_off=[2, 0, -5, -6, -8, -11, -18, -28], eq=lambda f: bell(f, 90, 4, .7)),
 },
}
