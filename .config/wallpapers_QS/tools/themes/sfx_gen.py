#!/usr/bin/env python3
"""Звуки робочого столу під кожну тему — справжні тембри, синтезовані з нуля (numpy/scipy).

  ~/.local/share/parallax-venv/bin/python sfx_gen.py [тема …] [подія …]   → sounds/<тема>/<подія>.ogg

Кожна тема — свій інструмент, акорд і простір:
  nothing    — маримба й сухий «гліф», маленька кімната
  sky        — арфа й челеста, світла зала
  neon       — електропіаніно й скло, відлуння ліворуч-праворуч
  mountains  — фетрове піаніно й калімба, великий простір
  synthwave  — теплий аналоговий синт із хорусом
  aurora     — скляні дзвони й повітряний хор

Події: короткі дотики (volume, notify, …), «theme» — підпис теми, коли її вмикаєш,
«welcome» — вітання після входу, «intro» — звук фільму завантаження (10 с, тональність теми).
"""
import os, subprocess, sys
os.environ.setdefault("OPENBLAS_NUM_THREADS", "1")
import numpy as np
from scipy.signal import butter, sosfilt, fftconvolve

SR = 48000
OUT = os.environ.get("SFX_OUT") or os.path.expanduser("~/.config/wallpapers_QS/sounds")
TAU = 2 * np.pi
M = lambda n: 440.0 * 2 ** ((n - 69) / 12)
T = lambda d: np.arange(int(SR * d)) / SR


# ── основа ─────────────────────────────────────────────────────────
def filt(x, f, kind="low", order=2):
    f = np.clip(np.asarray(f, float), 15, SR * .45)
    return sosfilt(butter(order, f / (SR / 2), kind, output="sos"), x, axis=0)

lp = lambda x, f, o=2: filt(x, f, "low", o)
hp = lambda x, f, o=2: filt(x, f, "high", o)
bp = lambda x, a, b, o=1: filt(x, [a, b], "band", o)


def sweep(x, f0, f1, curve=1.0, steps=48, kind="low"):
    """фільтр, що пливе: шматки з плавним переходом"""
    n, h = len(x), len(x) // steps + 1
    out = np.zeros_like(x); w = np.zeros(n)
    for k in range(steps + 1):
        a, b = max(0, (k - 1) * h), min(n, (k + 1) * h)
        if a >= n: break
        f = f0 * (f1 / f0) ** ((k / steps) ** curve); p = max(0, a - 2400)
        y = (lp(x[p:b], f) if kind == "low" else bp(x[p:b], f * .7, f * 1.5))[a - p:]
        g = np.clip(1 - np.abs(np.arange(a, b) - k * h) / h, 0, 1)
        out[a:b] += y * (g[:, None] if x.ndim == 2 else g); w[a:b] += g
    return out / np.maximum(w, 1e-3)[(...,) + ((None,) if x.ndim == 2 else ())]


def fade(x, a=.002, r=.03):
    n = len(x); e = np.ones(n)
    k = min(n, max(1, int(SR * a))); e[:k] = np.sin(np.linspace(0, np.pi / 2, k)) ** 2
    k = min(n, max(1, int(SR * r))); e[-k:] *= np.cos(np.linspace(0, np.pi / 2, k)) ** 2
    return x * (e[:, None] if x.ndim == 2 else e)


st = lambda x: x if x.ndim == 2 else np.stack([x, x], 1)


def pan(x, p):
    if x.ndim == 2: return x
    a = (np.clip(p, -1, 1) + 1) * np.pi / 4
    d = int(abs(p) * .00035 * SR)                                        # вуха чують і різницю в часі — звук стає об'ємним
    l, r = (np.concatenate([np.zeros(d), x]), np.concatenate([x, np.zeros(d)])) if p > 0 else (np.concatenate([x, np.zeros(d)]), np.concatenate([np.zeros(d), x]))
    return np.stack([l * np.cos(a), r * np.sin(a)], 1) * 1.414


def score(parts):
    parts = [(int(SR * s), pan(x, p)) for s, x, p in parts]
    out = np.zeros((max(i + len(x) for i, x in parts), 2))
    for i, x in parts: out[i:i + len(x)] += x
    return out


_IR = {}
def hall(x, size=1.8, mix=.25, bright=6000, pre=.018):
    """зала: шість смуг, верх згасає швидше за низ; лівий і правий канали незалежні; хвіст м'яко наростає — без «відра»"""
    x = st(x); key = (size, bright)
    if key not in _IR:
        r = np.random.default_rng(17); n = int(SR * size * 1.3); t = np.arange(n) / SR; ir = np.zeros((n, 2))
        for a, b, k, g in ((160, 400, 1.0, .8), (400, 900, 1.0, 1.), (900, 2000, .85, .9), (2000, 4200, .62, .7), (4200, 8000, .40, .45), (8000, 14000, .25, .22)):
            if a > bright: break
            ir += bp(r.standard_normal((n, 2)), a, min(b, bright * 1.4), 1) * (np.exp(-6.9 * t / (size * k)) * g)[:, None]
        ir *= (1 - np.exp(-t / (.012 + size * .012)))[:, None]
        _IR[key] = ir / np.sqrt((ir ** 2).sum(0))
    ir, d = _IR[key], int(SR * pre)
    wet = np.stack([fftconvolve(x[:, c] * .8 + x[:, 1 - c] * .2, ir[:, c]) for c in (0, 1)], 1)
    out = np.zeros((len(wet) + d, 2)); out[:len(x)] = x * (1 - mix * .45); out[d:] += wet * mix
    return out


def echo(x, d=.3, g=.35, n=4, cut=3200):
    x = st(x); k = int(SR * d); out = np.concatenate([x, np.zeros((k * n, 2))]); e = x
    for i in range(1, n + 1):
        e = hp(lp(e[:, ::-1] if i > 1 else np.stack([e.mean(1) * 1.25, e.mean(1) * .35], 1), cut / i ** .5), 180) * g
        out[k * i:k * i + len(e)] += e
    return out


def chorus(x, depth=.0022, rate=.55, mix=.5):
    """хорус старих синтезаторів: дві копії, що плавають у часі назустріч"""
    x = st(x); n = len(x); t = np.arange(n); out = x * (1 - mix * .4)
    for c, ph in ((0, 0.), (1, np.pi / 2)):
        for q in (0, np.pi):
            d = (.007 + depth * np.sin(TAU * rate * t / SR + ph + q)) * SR
            out[:, c] += np.interp(t - d, t, x[:, c], left=0) * mix * .6
    return out


# ── інструменти ────────────────────────────────────────────────────
def partials(f, d, spec, v=1., drift=0.):
    t = T(d); s = np.zeros_like(t); r = np.random.default_rng(int(f * 10) % 9973)
    for k, a, tau in spec:
        if f * k > 16000: continue
        s += a * np.sin(TAU * f * k * (1 + r.uniform(-1, 1) * drift) * t + r.uniform(0, TAU) * (k > 1.01)) * np.exp(-t / tau)
    return s * v


def piano(f, d=2.4, v=.8):                    # фетрове піаніно: три струни, негармонійні обертони, м'який молоточок
    B, base = .00045, 2.1 * (262 / f) ** .5; out = np.zeros((int(SR * d), 2))
    for s, det in enumerate((-.00045, .0001, .0005)):
        spec = [(k * (1 + B * k * k) ** .5, (1 / k ** 1.55) * np.exp(-k * (1.05 - v * .62) * .33) * abs(np.sin(np.pi * k * .13)) * 3, base / (1 + .38 * (k - 1))) for k in range(1, 15)]
        p = partials(f * (1 + det), d, spec, 1, .0002); out[:, 0] += p * (.9 - .25 * s); out[:, 1] += p * (.4 + .25 * s)
    n = len(out); t = T(d); r = np.random.default_rng(int(f))
    thump = bp(r.standard_normal(n), 90, 420) * np.exp(-t / .018) * .9 + lp(r.standard_normal(n), 1800) * np.exp(-t / .006) * .25
    out = out * (.75 + .25 * np.exp(-t / .12))[:, None] + thump[:, None] * .35
    return fade(lp(out, 1500 + 3600 * v), .004, min(.35, d * .3)) * v * .62


def rhodes(f, d=1.8, v=.7):                   # електропіаніно: язичок-камертон + стерео-тремоло
    t = T(d); i1 = 1.5 * v * np.exp(-t / .45); tine = np.sin(TAU * f * 14 * t) * np.exp(-t / .055) * .22 * v
    s = np.sin(TAU * f * t + i1 * np.sin(TAU * f * t + .2) + tine) + .35 * np.sin(TAU * f * 1.0018 * t + .4 * i1 * np.sin(TAU * f * 2 * t))
    s = lp(np.tanh(s * .9), 4200) * np.exp(-t / (1.0 * (330 / f) ** .4)); w = .22 * np.sin(TAU * 4.6 * t)
    return fade(np.stack([s * (1 + w), s * (1 - w)], 1), .003, min(.3, d * .3)) * v * .75


def harp(f, d=2.0, v=.8):                     # щипок струни (Карплус–Стронг): жива нота, що сама темнішає
    n = int(SR * d); P = SR / f; N = int(P); w = P - N; r = np.random.default_rng(int(f * 3))
    e = lp(r.uniform(-1, 1, N), 1600 + 4200 * v); e -= e.mean(); e /= np.abs(e).max() + 1e-9
    e = e - np.roll(e, int(N * .28)) * .7                                # де щипнули струну
    y = np.zeros(n + N + 2); y[2:N + 2] = e; g = .9985 if f > 300 else .9993
    for a in range(N + 2, n + N + 2, N):
        i = np.arange(a, min(a + N, n + N + 2)); y[i] = g * ((1 - w) * y[i - N] + w * y[i - N - 1])
    t = T(d); return fade(lp(y[2:n + 2], 6500) * np.exp(-t / (d * .55)) + .35 * np.sin(TAU * f * t) * np.exp(-t / (d * .3)), .002, min(.4, d * .35)) * v * .8


def celesta(f, d=1.8, v=.6):
    return fade(partials(f, d, [(1, 1, .75), (2, .16, .4), (3.0, .22, .22), (4.02, .05, .15), (6.3, .05, .05)], v), .003, .2) * .7


def kalimba(f, d=1.4, v=.7):
    t = T(d); r = np.random.default_rng(int(f)); th = bp(r.standard_normal(len(t)), 700, 2600) * np.exp(-t / .004) * .5
    return fade(partials(f, d, [(1, 1, .5), (2.0, .10, .3), (5.42, .14, .06), (8.9, .04, .025)], v) + th * v * .5, .002, .2) * .85


def marimba(f, d=.8, v=.8):
    t = T(d); r = np.random.default_rng(int(f)); k = lp(r.standard_normal(len(t)), 1400) * np.exp(-t / .005) * .5
    return fade(partials(f, d, [(1, 1, .24 * (440 / f) ** .5), (3.96, .22, .045), (9.3, .06, .015)], v) + k * v * .6, .002, .1)


def glyph(f, d=.09, v=.6):                    # чистий короткий «світловий» сигнал із заокругленими краями
    t = T(d + .05); g = np.clip(t / .004, 0, 1) * np.clip((d + .04 - t) / .035, 0, 1)
    return (np.sin(TAU * f * t) + .10 * np.sin(TAU * f * 2 * t) + .05 * np.sin(TAU * f * 3 * t)) * g ** 1.5 * v * .75


def glass(f, d=3.0, v=.6):                    # скляний дзвін: биття близьких обертонів, як у співочої чаші
    s = [(1, 1, 1.4), (1.0021, .7, 1.4), (2.005, .20, .8), (2.76, .16, .5), (2.768, .12, .5), (5.4, .05, .15)]
    a, b = partials(f, d, s, v), partials(f * 1.0006, d, s, v); return fade(np.stack([a, b], 1), .010, .5) * .5


def saws(f, t, det, K=22):
    s = np.zeros_like(t)
    for k in range(1, min(K, int(9000 / f)) + 1): s += np.sin(TAU * f * k * (1 + det) * t + k * det * 900) / k
    return s


def analog(f, d=.8, v=.7, cut=3200, dec=.22): # аналоговий щипок: дві пилки, фільтр закривається, хорус
    t = T(d); s = saws(f, t, -.0016) + saws(f, t, .0019) + .6 * np.sin(TAU * f / 2 * t)
    lo, hi = lp(s, 500 + f * .8), lp(s, cut); e = np.exp(-t / (dec * .55)); s = lo * (1 - e) + hi * e
    return fade(chorus(np.tanh(s * .55) * np.exp(-t / dec / 1.6)), .003, min(.2, d * .3)) * v * .55


def pad(notes, d=4.0, v=.5, cut=1600, a=.8, r=1.6, det=.0032, sw=.0):
    """широкий теплий акорд: сім голосів на ноту, розкладених у просторі"""
    t = T(d); out = np.zeros((len(t), 2)); g = np.random.default_rng(3)
    for n in notes:
        f = M(n)
        for k in range(5):
            s = np.zeros_like(t); w = 1 + g.uniform(-1, 1) * det; ph = g.uniform(0, TAU, 14); lfo = .0012 * np.sin(TAU * g.uniform(.15, .4) * t + g.uniform(0, 6)); pt = np.cumsum(1 + lfo) / SR
            for h in range(1, min(13, int(5000 / f)) + 1): s += np.sin(TAU * f * w * h * pt + ph[h]) / h ** 1.15
            q = (k - 2) / 2 * .85; out[:, 0] += s * np.sqrt((1 - q) / 2); out[:, 1] += s * np.sqrt((1 + q) / 2)
    out = sweep(out, cut * (.4 if sw else .8), cut * (1 + sw), 1.) if sw else lp(out, cut)
    e = np.clip(t / a, 0, 1); e = e * e * (3 - 2 * e); q = np.clip((d - t) / r, 0, 1); return out * (e * q * q * (3 - 2 * q))[:, None] * v / (len(notes) * 5) ** .75


def choir(notes, d=4., v=.5, a=.9, r=1.6):    # повітряне «а-а»: пад крізь голосові форманти
    p = pad(notes, d, 1., 6000, a, r, .004)
    return (bp(p, 520, 900) * 1.1 + bp(p, 1000, 1350) * .7 + bp(p, 2500, 3100) * .25 + lp(p, 320) * .5) * v * 1.3


def boom(f=41, d=2.2, v=1., drop=1.4):
    t = T(d); ph = TAU * np.cumsum(f * (1 + drop * np.exp(-t / .055))) / SR; r = np.random.default_rng(9)
    s = np.tanh(1.5 * np.sin(ph)) * np.exp(-t / (d * .3)) + .35 * lp(r.standard_normal(len(t)), 500) * np.exp(-t / .16)
    return fade(s, .004, .3) * v


def air(d, f0, f1, v=.4, curve=1., seed=4, a=.3, r=.3):  # подих, що пливе вгору або вниз
    x = np.random.default_rng(seed).standard_normal((int(SR * d), 2)); return fade(sweep(x, f0, f1, curve, kind="band"), a, r) * v


def shimmer(f, n=9, d=1.6, v=.2, inst=None, scale=(0, 4, 7, 11, 14), seed=5): # розсип іскор угорі
    g = np.random.default_rng(seed); p = []
    for i in range(n): p.append((d * (i / n) ** .8 + g.uniform(0, .05), (inst or celesta)(f * 2 ** ((scale[g.integers(len(scale))] + 12 * g.integers(0, 2)) / 12), 1.6, v * g.uniform(.5, 1)), g.uniform(-.95, .95)))
    return score(p)


# ── теми ───────────────────────────────────────────────────────────
#  голос — головний інструмент; спів — другий, для верху; лад — ступені; акорд — пад; простір; відлуння
class Theme:
    def __init__(s, root, scale, chord, chord2, lead, top, bed, room, ech, bright=6000):
        s.root, s.scale, s.chord, s.chord2, s.lead, s.top, s.bed, s.room, s.ech, s.bright = root, scale, chord, chord2, lead, top, bed, room, ech, bright
    def n(s, deg, o=0):
        k, q = divmod(deg, len(s.scale)); return M(s.root + s.scale[q] + 12 * (k + o))
    def space(s, x, k=1.):
        if s.ech and k > .5: x = echo(x, *s.ech)
        return hall(x, s.room[0], s.room[1] * k, s.bright)

MAJ, LYD, MIN = [0, 2, 4, 7, 9], [0, 2, 4, 6, 7, 9, 11], [0, 3, 5, 7, 10]
THEMES = {
    "nothing":   Theme(76, MAJ, (52, 59, 64, 68, 71), (57, 64, 68, 71), lambda f, d, v: marimba(f, max(d, .5), v), lambda f, d, v: glyph(f, .07, v * .55),
                       lambda n, d, v, **k: pad(n, d, v * .8, 900, **k), (.55, .14), None, 7000),
    "sky":       Theme(74, LYD, (50, 57, 62, 66, 69, 73), (55, 62, 66, 69, 74), harp, celesta, lambda n, d, v, **k: pad(n, d, v, 1500, **k), (2.2, .34), None, 7000),
    "neon":      Theme(69, MIN, (45, 52, 57, 60, 64, 67, 71), (41, 53, 57, 60, 64, 67), rhodes, lambda f, d, v: glass(f, max(d, 1.2), v * .8),
                       lambda n, d, v, **k: chorus(pad(n, d, v, 1900, **k)), (1.4, .24), (.21, .30, 4), 6500),
    "mountains": Theme(74, MAJ, (38, 50, 57, 62, 66, 69), (43, 55, 59, 62, 69), piano, kalimba, lambda n, d, v, **k: pad(n, d, v, 1100, **k), (2.9, .36), (.36, .20, 3), 4600),
    "synthwave": Theme(74, MIN, (38, 50, 53, 57, 60, 64), (34, 53, 58, 62, 65), lambda f, d, v: analog(f, max(d, .7), v), lambda f, d, v: rhodes(f, max(d, 1.), v * .8),
                       lambda n, d, v, **k: chorus(pad(n, d, v * 1.05, 2300, **k), mix=.6), (1.6, .26), (.24, .32, 4), 6000),
    "aurora":    Theme(79, LYD, (43, 55, 59, 62, 66, 69), (45, 57, 61, 64, 69), glass, celesta, lambda n, d, v, **k: choir(n, d, v, **k) + pad(n, d, v * .5, 900, **k), (3.6, .44), None, 5200),
}

#  дотики: (ступінь, октава, старт, тривалість, сила)
EVENTS = {
    "volume":   [(2, 0, 0, .16, .9)],
    "notify":   [(2, 0, 0, 1.0, .62), (4, 0, .11, 1.5, .8)],
    "error":    [(1, -1, 0, .7, .8), (0, -1, .13, 1.1, .75)],
    "critical": [(3, -1, 0, .6, .85), (1, -1, .12, .6, .8), (3, -1, .42, .6, .9), (1, -1, .54, 1.2, .85)],
    "lock":     [(5, 0, 0, .8, .62), (3, 0, .09, .9, .6), (0, 0, .19, 1.7, .72)],
    "unlock":   [(0, 0, 0, .8, .6), (2, 0, .08, .9, .64), (3, 0, .16, 1.0, .68), (5, 0, .26, 1.9, .78)],
    "plug":     [(0, 0, 0, .7, .7), (3, 0, .08, 1.3, .8)],
    "unplug":   [(3, 0, 0, .7, .7), (0, 0, .09, 1.3, .7)],
    "usb-in":   [(2, 0, 0, .6, .7), (5, 0, .08, 1.2, .8)],
    "usb-out":  [(5, 0, 0, .6, .7), (2, 0, .09, 1.2, .7)],
}


def touch(th, name):
    p, notes = [], EVENTS[name]
    for i, (g, o, s, d, v) in enumerate(notes):
        q = 0 if len(notes) == 1 else -.4 + .8 * i / (len(notes) - 1); f = th.n(g, o)
        p.append((s, th.lead(f, d, v), q))
        if name in ("notify", "unlock", "plug", "usb-in") and i == len(notes) - 1: p.append((s + .02, th.top(f * 2, 1.2, v * .28), -q))       # іскра зверху
    if name in ("lock", "unlock"): p.append((0, th.bed([x for x in th.chord[1:5]], 1.9, .34, a=.12, r=1.4), 0))
    if name == "critical": p.append((0, boom(55, .5, .3, .4), 0)); p.append((.42, boom(55, .5, .3, .4), 0))
    x = score(p)
    return hall(fade(x[:int(SR * .2)], .001, .08), .3, .06) if name == "volume" else th.space(x, .55 if name in ("error", "critical") else .8)


def shot(th):                                                       # шторка камери з дзеркалом — і нота теми
    g = np.random.default_rng(2)
    def snap(v, lo, hi, tau):
        t = T(.09); return (bp(g.standard_normal(len(t)), lo, hi) * np.exp(-t / tau) + .45 * np.sin(TAU * 170 * t) * np.exp(-t / .012)) * v
    return hall(score([(0, snap(.8, 1500, 6500, .006), -.2), (.028, snap(.35, 2500, 8000, .004), .1), (.085, snap(1., 900, 4200, .009), .25),
                       (.10, th.lead(th.n(3), .8, .34), -.1), (.17, th.top(th.n(5, 1), 1., .20), .3)]), max(.5, th.room[0] * .6), th.room[1] * .6, th.bright)


def game(th, on):
    p = [(0, boom(49 if on else 44, 1.1, .5 if on else .35, 1.2 if on else .5), 0), (0, air(.55, *((400, 5200) if on else (4200, 300)), .10, a=.25 if on else .02, r=.12), 0)]
    seq = [(0, -1, 0), (2, -1, .07), (3, -1, .14), (5, -1, .21), (0, 1, .30)] if on else [(5, 0, 0), (3, 0, .10), (0, 0, .21)]
    for i, (g, o, s) in enumerate(seq): p.append((s, th.lead(th.n(g, o), 1.3, .55 + .06 * i * (1 if on else -1)), -.5 + i * .25))
    if on: p.append((.30, th.bed(th.chord[:4], 1.6, .5, a=.03, r=1.3), 0))
    return th.space(score(p), .7)


#  мелодії: (ступінь, октава, коли, сила) — кожна тема має свою
TUNE = {
    "nothing":   [(0, 0, 0, .7), (0, 0, .16, .5), (3, 0, .32, .75), (2, 0, .64, .6), (4, 0, .80, .7), (5, 0, 1.12, .85), (3, 1, 1.60, .5), (5, 1, 1.76, .5)],
    "sky":       [(0, -1, 0, .6), (2, -1, .13, .6), (4, -1, .26, .65), (6, -1, .39, .7), (1, 0, .52, .7), (4, 0, .72, .8), (3, 0, 1.24, .7), (4, 0, 1.44, .7), (6, 0, 1.76, .85)],
    "neon":      [(0, 0, 0, .7), (3, 0, .21, .6), (4, 0, .42, .65), (3, 0, .84, .6), (2, 0, 1.05, .6), (4, 0, 1.26, .75), (5, 0, 1.68, .8)],
    "mountains": [(0, 0, 0, .62), (2, 0, .40, .58), (4, 0, .80, .66), (3, 0, 1.30, .6), (5, 0, 1.70, .74), (4, 0, 2.10, .5)],
    "synthwave": [(0, 0, 0, .75), (3, -1, .24, .6), (0, 0, .48, .65), (2, 0, .72, .75), (3, 0, 1.08, .75), (4, 0, 1.44, .8), (5, 0, 1.92, .85)],
    "aurora":    [(0, 0, 0, .6), (4, -1, .45, .6), (2, 0, .90, .62), (3, 0, 1.45, .6), (4, 0, 1.95, .7)],
}


def tune(th, name, bass=True):
    p = []; seq = TUNE[name]; e = seq[-1][2]
    for i, (g, o, s, v) in enumerate(seq):
        last = i == len(seq) - 1; q = .55 * np.sin(i * 2.1); p.append((s + (.006 * np.sin(i * 7) if s else 0), th.lead(th.n(g, o), 3.2 if last else 1.9, v), q))
        if i % 2 == 0 or last: p.append((s + .012, th.top(th.n(g, o + 1), 1.8, v * .26), -q))
    p += [(0, th.bed(th.chord, e * .62 + 1.2, .8, a=.35, r=1.1), 0), (e * .62, th.bed(th.chord2, 3.0, .75, a=.6, r=2.1), 0)]
    if bass: p += [(0, fade(partials(M(th.chord[0]), 2.2, [(1, 1, 1.1), (2, .25, .5)], .34), .05, .6), 0), (e * .62 + .1, fade(partials(M(th.chord2[0]), 2.8, [(1, 1, 1.3), (2, .25, .5)], .32), .08, .8), 0)]
    return p, e


def welcome(th, name):
    p, e = tune(th, name); p.append((e, shimmer(th.n(0, 1), 10, 1.5, .10, scale=[x for x in th.scale]), 0)); p.append((0, air(1.4, 300, 2600, .035, a=1., r=.35), 0))
    return th.space(score(p))


def intro(th, name):
    """звук фільму: 0–3.4 політ до діри · 3.45 провал · 3.5–4.95 гіперстрибок · 5.0 вихід · 5.9 мелодія-вітання · ≈6.9 сходить сонце"""
    r = M(th.chord[0]); r = r / 2 if r > 75 else r; p = []
    t = T(3.40); dr = sum(np.sin(TAU * r * k * (1 + e) * t + k) / k ** 1.3 for k in (1, 2, 3, 4) for e in (-.002, .0025)) * np.clip(t / .5, 0, 1)
    dr = sweep(np.tanh(dr * .6), 120, 1500, 2.2) * (.30 + .5 * (t / 3.4) ** 2); p.append((0, fade(dr, .2, .05), 0))
    f = r * 4 * 2 ** (2.0 * (t / 3.4) ** 2.6); ph = TAU * np.cumsum(f) / SR                                             # тон, що закручується вгору
    ris = (np.sin(ph) + .6 * np.sin(ph * 1.5 + 1) + .4 * np.sin(ph * 2.004)) * (t / 3.4) ** 3.2 * .16; trm = 1 + .35 * np.sin(TAU * np.cumsum(3 + 15 * (t / 3.4) ** 2) / SR)
    p.append((0, fade(np.stack([ris * trm, ris * (2 - trm)], 1), .01, .04), 0)); p.append((0, air(3.40, 180, 5200, .34, 1.8, a=2.9, r=.04), 0))
    p.append((.15, th.bed(th.chord[:5], 3.2, .55, a=1.6, r=.25), 0))
    for i, (g, s) in enumerate(((0, .35), (3, 1.05), (2, 1.75), (4, 2.35), (5, 2.75), (6, 3.0))): p.append((s, th.top(th.n(g), 1.8, .20 + .03 * i), -.8 + i * .32))
    A = hall(score(p), max(2.4, th.room[0]), .34, th.bright); A = A[:int(SR * 5)]
    k = int(SR * 3.37); A[k:] *= np.exp(-np.arange(len(A) - k) / SR / .10)[:, None]                                       # усе засмоктує — коротка тиша
    q = [(3.45, boom(36, 1.6, .85, 2.0), 0), (3.44, air(1.62, 500, 7000, .42, 1.3, 8, a=.05, r=.10), 0), (3.47, air(1.55, 6000, 700, .16, 1., 12, a=.3, r=.3), 0)]
    for i in range(16): q.append((3.52 + i * .09, th.lead(th.n(i % 5 + (i // 5) * 1, -1 + i // 6), .7, .26 + .018 * i), .8 * np.sin(i * 1.9)))
    q += [(5.00, boom(33, 3.0, 1.0, 1.7), 0), (4.99, air(2.4, 7000, 350, .22, .7, 21, a=.015, r=1.6), 0), (5.0, th.bed(th.chord, 3.2, 1.25, a=.05, r=2.2), 0), (5.0, shimmer(th.n(0, 1), 14, 1.4, .13, scale=th.scale), 0)]
    m, e = tune(th, name); q += [(s + 5.9, x, pn) for s, x, pn in m]
    q += [(6.55, air(1.1, 400, 4200, .07, 1., 31, a=.95, r=.5), 0), (7.3, shimmer(th.n(0, 1), 12, 2.2, .12, scale=th.scale, seed=8), 0), (5.9 + e, th.bed([x + 12 for x in th.chord2[1:]], 4., .4, a=1.2, r=2.6), 0)]
    B = hall(echo(score(q), *th.ech) if th.ech else score(q), max(2.6, th.room[0]), max(.30, th.room[1]), max(6500, th.bright))
    n = min(int(SR * 13.5), max(len(A), len(B))); out = np.zeros((n, 2)); out[:min(n, len(A))] += A[:n]; out[:min(n, len(B))] += B[:n]
    return fade(out, .01, 2.6)


# ── зведення ───────────────────────────────────────────────────────
LOUD = {"volume": .050, "notify": .090, "error": .095, "critical": .125, "lock": .080, "unlock": .085, "screenshot": .085, "theme": .105, "welcome": .110, "intro": .150, "game-on": .110, "game-off": .090}
def master(x, name):
    x = hp(x, 28); x = x - .18 * hp(x, 7500, 1)                                                                          # зрізати гул, трохи пригладити верх
    m = hp(x.mean(1), 110) ** 2; w = int(SR * (.4 if len(x) > SR * 2 else .1)); e = np.sqrt(np.convolve(m, np.ones(w) / w, "valid").max() if len(m) > w else m.sum() / w)
    x = x * LOUD.get(name, .085) / (e + 1e-9)
    pk = .80; a = np.abs(x).max(1); g = np.minimum(1, pk / np.maximum(a, 1e-9))                                           # обмежувач із заглядом наперед — без хрипу
    if g.min() < 1:
        from scipy.ndimage import minimum_filter1d, uniform_filter1d
        g = uniform_filter1d(minimum_filter1d(g, int(SR * .012)), int(SR * .012)); x = x * g[:, None]
    nz = np.where(np.abs(x).max(1) > 4e-4)[0]; return np.clip(fade(x[:nz[-1] + 1], .001, min(.12, len(x) / SR * .2)), -.89, .89)


def render(name, th, only=None):
    os.makedirs(os.path.join(OUT, name), exist_ok=True); rep = []
    for ev in only or list(EVENTS) + ["screenshot", "game-on", "game-off", "theme", "welcome", "intro"]:
        x = (touch(th, ev) if ev in EVENTS else shot(th) if ev == "screenshot" else game(th, ev == "game-on") if ev.startswith("game") else intro(th, name) if ev == "intro" else welcome(th, name) if ev == "welcome"
             else th.space(score(tune(th, name)[0])))
        x = master(x, ev)
        subprocess.run(["ffmpeg", "-v", "error", "-y", "-f", "f32le", "-ar", str(SR), "-ac", "2", "-i", "-", "-map_metadata", "-1", "-c:a", "libvorbis", "-q:a", "6", os.path.join(OUT, name, ev + ".ogg")], input=x.astype("<f4").tobytes(), check=True)
        rep.append("%s %.1f с" % (ev, len(x) / SR))
    return name + ": " + ", ".join(rep)


ONLY = [a for a in sys.argv[1:] if a not in THEMES]                    # можна назвати лише потрібні події
def _job(n): return render(n, THEMES[n], ONLY)


if __name__ == "__main__":
    from multiprocessing import Pool
    with Pool(3) as p:
        for r in p.imap_unordered(_job, [a for a in sys.argv[1:] if a in THEMES] or list(THEMES)): print(r, flush=True)
