#!/usr/bin/env python3
"""Звуки робочого столу під кожну тему — справжні тембри, синтезовані з нуля (numpy/scipy).

  ~/.local/share/parallax-venv/bin/python sfx_gen.py [тема …] [подія …]   → sounds/<тема>/<подія>.ogg

Кожна тема — свій інструмент, акорд і простір:
  nothing    — кишеньковий синтезатор: сухі 8-бітні сигнали, клац реле, ритм-машинка; поруч пишеться світло Glyph (sounds/nothing/glyph.json)
  sky        — арфа й челеста, світла зала; легіт і пташки
  neon       — електропіаніно й скло, відлуння ліворуч-праворуч; неонова трубка вмикається й гасне, дощ
  mountains  — теплий синт із живою шириною імпульсу (настрій «Pulsewidth» Aphex Twin), нічний вітер, сова
  synthwave  — теплий аналоговий синт із хорусом; касета розганяється й зупиняється, ігровий автомат
  reflux     — бар «Пандемоніум»: фортепіано під сурдину, контрабас, дзенькіт чарок, корок, дзвіночок

Події: короткі дотики (notify, …; гучність — окремо, sfx_volume.py), «theme» — підпис теми, коли її вмикаєш,
«welcome» — вітання після входу, «toy», «toy2» — предмет теми на столі, «intro» — звук фільму завантаження (10 с, тональність теми).
"""
import json, os, subprocess, sys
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


def crush(x, bits=7, hold=3, cut=8500):       # старий цифровий звук: менше бітів і відліків, верх пригладжено, щоб не різало
    m = np.abs(x).max() + 1e-9; q = 2 ** (bits - 1); y = np.round(x / m * q) / q; k = np.arange(len(y)) // hold * hold
    return lp(y[k], cut) * m


def po(f, d=.09, v=.7, duty=.25, bend=0., tau=None):  # кишеньковий синтезатор: коротка прямокутна хвиля, суха й зерниста
    d = min(d, .5); t = T(d + .02); ph = np.cumsum(f * 2 ** (bend * t / d / 12)) / SR
    s = np.where(ph % 1 < duty, 1., -1.) - (2 * duty - 1); e = np.exp(-t / (tau or d * .55)) * np.clip(t / .0015, 0, 1) * np.clip((d + .02 - t) / .02, 0, 1)
    return (crush(lp(s, min(7000, f * 7)) * e, 6, 3, 6500) * .55 + np.sin(TAU * ph) * e * .55) * v


def relay(v=.6, f=1750):                      # клац реле / світлодіода, що засвітився
    t = T(.03); n = np.random.default_rng(int(f)).standard_normal(len(t))
    return (bp(n, f * .7, f * 2.2) * np.exp(-t / .0016) + .5 * np.sin(TAU * f * .5 * t) * np.exp(-t / .004)) * v


def drum(kind, v=.7):                         # ритм-машинка в кишені
    r = np.random.default_rng(3)
    if kind == "kick": t = T(.16); return crush(np.sin(TAU * np.cumsum(52 + 130 * np.exp(-t / .016)) / SR) * np.exp(-t / .055), 6, 3, 5000) * v
    if kind == "snare": t = T(.13); return crush((bp(r.standard_normal(len(t)), 900, 5200) * .8 + np.sin(TAU * 210 * t) * .5) * np.exp(-t / .035), 5, 4, 7000) * v * .8
    t = T(.04); return crush(hp(r.standard_normal(len(t)), 5000), 5, 3, 11000) * np.exp(-t / .009) * v * .35


def pwm(f, d=1.6, v=.7, cut=1300, rate=.7):   # пилка-імпульс, ширина якого повільно дихає; плівка трохи пливе
    d = max(d, .9); t = T(d); wow = 1 + .0016 * np.sin(TAU * .55 * t + f); out = np.zeros((len(t), 2))
    for c, (det, ph0) in enumerate(((.9985, 0.), (1.0015, 1.9))):
        ph = np.cumsum(f * det * wow) / SR; w = .5 + .34 * np.sin(TAU * rate * t + ph0)
        s = np.zeros_like(t)
        for k in range(1, min(26, int(7000 / f)) + 1): s += (np.sin(TAU * k * ph) - np.sin(TAU * k * (ph - w))) / k
        e = np.exp(-t / .16); y = lp(s, cut * .55, 2) * (1 - e) + lp(s, cut * 1.7, 2) * e
        out[:, c] = np.tanh(y * .5) + .35 * np.sin(TAU * f / 2 * t * det)
    return fade(out * (np.exp(-t / (d * .42)))[:, None], .012, min(.35, d * .3)) * v * .6


def pwpad(notes, d=4., v=.5, a=.6, r=1.6, cut=900, **k):
    t = T(d); out = np.zeros((len(t), 2)); q = np.clip(t / a, 0, 1); q = q * q * (3 - 2 * q); z = np.clip((d - t) / r, 0, 1)
    for i, n in enumerate(notes):
        f = M(n)
        for c, det in enumerate((.9978, 1.0022)):
            ph = np.cumsum(f * det * (1 + .0018 * np.sin(TAU * .4 * t + i + c * 2))) / SR; w = .5 + .36 * np.sin(TAU * (.21 + .05 * i) * t + i * 1.3 + c)
            for h in range(1, min(12, int(4000 / f)) + 1): out[:, c] += (np.sin(TAU * h * ph) - np.sin(TAU * h * (ph - w))) / h
    return lp(out, cut) * (q * z * z * (3 - 2 * z))[:, None] * v / len(notes) ** .75 * .5


# ── світ кожної теми: те, що чути навколо ─────────────────────────
def bird(f=3000, v=.10, seed=1):              # пташка: два-три м'які пересвисти
    g = np.random.default_rng(seed); p = []; s = 0.
    for i in range(int(g.integers(2, 4))):
        d = g.uniform(.06, .11); t = T(d); up = f * (1 + g.uniform(-.12, .15)) * (1 + .22 * np.sin(np.pi * t / d) * (1 if g.random() > .4 else -1))
        p.append((s, np.sin(TAU * np.cumsum(up) / SR) * np.sin(np.pi * t / d) ** 1.5 * v, g.uniform(-.7, .7))); s += d + g.uniform(.03, .07)
    return score(p)


def owl(v=.3, f=370):                         # сова вдалині: «ху-хуу»
    def hoo(d):
        t = T(d); e = np.sin(np.pi * np.clip(t / d, 0, 1)) ** 1.3; b = bp(np.random.default_rng(8).standard_normal(len(t)), f * .8, f * 1.4) * .12
        return (np.sin(TAU * np.cumsum(f * (1 - .07 * t / d)) / SR) + .12 * np.sin(TAU * 2 * f * t) + b) * e * v
    return score([(0, hoo(.16), -.35), (.25, hoo(.42), -.3)])


def tube(d=.9, on=True, v=.16):               # неонова трубка: блимнула, загула — або згасла з клацанням реле
    t = T(d); s = lp(np.sign(np.sin(TAU * 100 * t)) * .5 + saws(200, t, .001, 14) * .4, 2600) + .25 * bp(np.random.default_rng(6).standard_normal(len(t)), 3000, 6000)
    g = np.zeros_like(t)
    for a, b, l in (((0, .035, .9), (.09, .12, .6), (.17, .23, .8), (.27, d, .55)) if on else ((0, .20, .6), (.23, .27, .5))): g[int(a * SR):int(b * SR)] = l
    g = lp(g, 90, 1); g *= np.clip((d - t) / (d * .6), 0, 1) if on else np.exp(-t / .2)
    return score([(0, s * g * v, -.2), (0 if on else .235, relay(v * 1.8, 1100), .1)])


def zap(v=.25):                               # коротке електричне «дзз»
    t = T(.16); s = np.sign(np.sin(TAU * np.cumsum(140 * np.exp(-t / .09) + 60) / SR)) * (np.random.default_rng(2).random(len(t)) > .3)
    return lp(hp(s, 200), 3000) * np.exp(-t / .05) * v


def rain(d, v=.05):
    x = np.random.default_rng(14).standard_normal((int(SR * d), 2)); y = bp(x, 1200, 6500) * .5
    r = np.random.default_rng(15)
    for _ in range(int(d * 26)):
        i = int(r.integers(0, max(1, len(y) - 700))); k = np.arange(600) / SR; y[i:i + 600, int(r.integers(0, 2))] += np.sin(TAU * r.uniform(1400, 3200) * k) * np.exp(-k / .0035) * r.uniform(.3, 1.1)
    return fade(y, min(.5, d * .3), min(1.2, d * .45)) * v


def tape(x, on=True, d=.55):                  # касета: мотор розганяється або зупиняється, і звук пливе разом із ним
    x = st(x); n = len(x); t = np.arange(n) / SR; sp = np.clip(t / d, 0, 1) ** .7 if on else np.clip(1 - (t - .12) / d, 0, 1) ** 1.2
    pos = np.cumsum(sp); return fade(np.stack([np.interp(pos, np.arange(n), x[:, c], right=0) for c in (0, 1)], 1) * np.clip(sp * 2.5, 0, 1)[:, None], .003, .03)


def coin(f=1320, v=.22):                      # ігровий автомат
    return score([(0, po(f, .06, v, .5), -.2), (.06, po(f * 1.335, .30, v, .5, tau=.10), .2)])


def swish(up=True, d=1.6, v=.18, notes=(55, 62, 66)): # сяйво пропливло: повітря й голоси ковзають вгору чи вниз
    k = 1 if up else -1; t = T(d); e = np.sin(np.pi * t / d) ** 1.6; out = np.zeros((len(t), 2))
    for i, n in enumerate(notes):
        ph = np.cumsum(M(n + 12) * 2 ** (k * 5 * (t / d) ** 1.2 / 12)) / SR
        for c in (0, 1): out[:, c] += np.sin(TAU * ph + i + c * .9) * (1 + .3 * np.sin(TAU * .9 * t + i * 2 + c * 1.6))
    return (out * e[:, None] / len(notes) + air(d, *((350, 2400) if up else (2400, 350)), .5, a=d * .45, r=d * .45)[:len(t)] * .8) * v


def clink(f=2350, v=.5):                      # чарка об чарку: негармонійні обертони тонкого скла
    x = partials(f, .9, [(1, 1, .24), (1.013, .5, .20), (2.32, .5, .13), (4.25, .28, .06), (6.1, .15, .03)], v)
    return score([(0, fade(x, .0008, .3), -.25), (.034, fade(partials(f * 1.19, .7, [(1, 1, .18), (2.29, .45, .10), (4.1, .2, .05)], v * .55), .0008, .3), .3)])


def pour(d=.8, v=.3):                         # наливають: бульбашки біжать дедалі вище — чарка повниться
    r = np.random.default_rng(12); p = []; s = 0.
    while s < d:
        k = s / d; f = 420 + 620 * k + r.uniform(-90, 130); t = T(.05); p.append((s, np.sin(TAU * np.cumsum(f * (1 + .55 * t / .05)) / SR) * np.exp(-t / .014) * np.clip(t / .002, 0, 1) * r.uniform(.4, 1.) * v, r.uniform(-.4, .4))); s += r.uniform(.018, .05)
    return score(p)


def gulp(v=.6):                               # ковток
    def g(a, b, d): t = T(d); return fade(np.sin(TAU * np.cumsum(a + (b - a) * (t / d) ** .6) / SR) * np.sin(np.pi * t / d) ** .7, .004, .02) * v
    return score([(0, g(150, 330, .10), 0), (.15, g(140, 290, .11), 0)])


def cork(v=.7):                               # корок вилетів
    t = T(.12); g = np.random.default_rng(5); return (np.sin(TAU * np.cumsum(300 + 700 * np.exp(-t / .012)) / SR) * np.exp(-t / .020) + bp(g.standard_normal(len(t)), 700, 4000) * np.exp(-t / .010) * .35) * np.clip(t / .001, 0, 1) * v


def cowbell(f=1180, v=.3):                    # дзвіночок на банті Femme
    return fade(partials(f, 1.3, [(1, 1, .42), (1.504, .55, .30), (2.61, .35, .16), (3.98, .18, .08)], v), .001, .4)


# ── теми ───────────────────────────────────────────────────────────
#  голос — головний інструмент; спів — другий, для верху; лад — ступені; акорд — пад; простір; відлуння
class Theme:
    name = ""
    def __init__(s, root, scale, chord, chord2, lead, top, bed, room, ech, bright=6000):
        s.root, s.scale, s.chord, s.chord2, s.lead, s.top, s.bed, s.room, s.ech, s.bright = root, scale, chord, chord2, lead, top, bed, room, ech, bright
    def n(s, deg, o=0):
        k, q = divmod(deg, len(s.scale)); return M(s.root + s.scale[q] + 12 * (k + o))
    def space(s, x, k=1.):
        if s.ech and k > .5: x = echo(x, *s.ech)
        return hall(x, s.room[0], s.room[1] * k, s.bright)

MAJ, LYD, MIN = [0, 2, 4, 7, 9], [0, 2, 4, 6, 7, 9, 11], [0, 3, 5, 7, 10]
THEMES = {
    "nothing":   Theme(76, MAJ, (52, 59, 64, 68, 71), (57, 64, 68, 71), lambda f, d, v: po(f, min(max(d * .12, .07), .22), v), lambda f, d, v: glyph(f, .05, v * .7),
                       lambda n, d, v, **k: crush(pad(n, d, v * .5, 1100, **k), 8, 2, 5000), (.30, .07), None, 7000),
    "sky":       Theme(74, LYD, (50, 57, 62, 66, 69, 73), (55, 62, 66, 69, 74), harp, celesta, lambda n, d, v, **k: pad(n, d, v, 1500, **k), (2.2, .34), None, 7000),
    "neon":      Theme(69, MIN, (45, 52, 57, 60, 64, 67, 71), (41, 53, 57, 60, 64, 67), rhodes, lambda f, d, v: glass(f, max(d, 1.2), v * .8),
                       lambda n, d, v, **k: chorus(pad(n, d, v, 1900, **k)), (1.4, .24), (.21, .30, 4), 6500),
    "mountains": Theme(66, MAJ, (42, 54, 58, 61, 65, 68), (47, 54, 58, 63, 66), pwm, lambda f, d, v: glass(f, max(d, 1.2), v * .7), lambda n, d, v, **k: pwpad(n, d, v * 1.1, a=k.get("a", .8), r=k.get("r", 1.6)), (2.4, .30), (.33, .24, 4), 4200),
    "synthwave": Theme(74, MIN, (38, 50, 53, 57, 60, 64), (34, 53, 58, 62, 65), lambda f, d, v: analog(f, max(d, .7), v), lambda f, d, v: rhodes(f, max(d, 1.), v * .8),
                       lambda n, d, v, **k: chorus(pad(n, d, v * 1.05, 2300, **k), mix=.6), (1.6, .26), (.24, .32, 4), 6000),
    "reflux":    Theme(76, [0, 2, 3, 7, 9, 10], (40, 52, 55, 59, 62, 66), (45, 55, 60, 64, 66, 71), lambda f, d, v: piano(f, max(d, 1.1), v), lambda f, d, v: glass(f, max(d, 1.), v * .7),
                       lambda n, d, v, **k: chorus(pad(n, d, v * .9, 1000, **k), mix=.4), (1.5, .27), None, 4800),
}

for _n, _t in THEMES.items(): _t.name = _n

#  дотики: (ступінь, октава, старт, тривалість, сила)
EVENTS = {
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


def around(th, name):                                               # подія чує свій світ
    w = {
        ("sky", "notify"): [(.30, bird(3100, .075, 1), 0)], ("sky", "unlock"): [(0, air(1.3, 350, 2400, .05, a=.7, r=.5), 0), (.42, bird(2900, .085, 3), 0), (.86, bird(3500, .05, 6), 0)],
        ("sky", "lock"): [(0, air(1.7, 1900, 260, .07, a=.2, r=1.2), 0)], ("sky", "error"): [(0, air(.8, 900, 240, .10, a=.05, r=.6), 0)],
        ("neon", "unlock"): [(0, tube(1.1, True, .15), 0)], ("neon", "lock"): [(0, tube(.5, False, .17), 0)], ("neon", "error"): [(0, zap(.22), -.3), (.13, zap(.14), .3)], ("neon", "notify"): [(0, relay(.12, 1500), 0)],
        ("mountains", "lock"): [(0, air(2.0, 900, 220, .09, a=.4, r=1.3), 0)], ("mountains", "unlock"): [(0, air(1.7, 240, 900, .06, a=.9, r=.7), 0), (.75, owl(.07), 0)], ("mountains", "error"): [(0, owl(.42, 294), 0)],
        ("synthwave", "notify"): [(.24, coin(th.n(5), .10), 0)], ("synthwave", "error"): [(.05, po(th.n(0, -1), .4, .22, .5, -7, .2), 0)],
        ("reflux", "notify"): [(.02, clink(2350, .16), 0)], ("reflux", "unlock"): [(0, cork(.55), 0), (.10, pour(.7, .20), 0), (.86, clink(2500, .16), 0)], ("reflux", "lock"): [(.22, cowbell(1180, .16), 0)], ("reflux", "error"): [(0, clink(1500, .22), 0)],
    }
    return w.get((th.name, name), [])


# ── Nothing: свій повний набір. Ритм — шістнадцяті на 132 удари; кожен сигнал — ще й засвічений Glyph ──
Q = 60 / 132 / 4
def nothing(th, name):
    n, z = th.n, lambda i, x, q=0: (i * Q, x, q); up = lambda s0, k, o=0, v=.6, d=.055: [z(s0 + i, po(n(i, o), d, v + .05 * i), -.5 + i / max(1, k - 1)) for i in range(k)]
    P = {
        "notify":   [z(0, relay(.5)), z(.5, po(n(3), .05, .65), -.35), z(1, po(n(3), .05, .45), -.35), z(2, po(n(5), .12, .8), .35), z(2, glyph(n(5, 1), .05, .22), .5)],
        "error":    [z(0, po(n(0, -2), .10, .9, .5, -2), 0), z(1.5, po(n(0, -2), .16, .9, .5, -5), 0), z(0, relay(.6, 900)), z(1.5, relay(.5, 800))],
        "critical": [z(k * 4 + i, po(n(4 if i % 2 == 0 else 2), .07, .85, .35), -.4 + .8 * (i % 2)) for k in range(2) for i in range(3)] + [z(k * 4, drum("kick", .5)) for k in range(2)],
        "lock":     [z(0, relay(.8, 1300)), z(.6, po(n(4), .05, .55), .3), z(1.4, po(n(2), .05, .5), 0), z(2.2, po(n(0), .10, .6, bend=-4), -.3), z(3.2, relay(.5, 800))],
        "unlock":   [z(0, relay(.6, 1500)), z(.6, po(n(0), .05, .5), -.3), z(1.4, po(n(2), .05, .55), 0), z(2.2, po(n(4), .05, .6), .2), z(3, po(n(5), .16, .8), .35), z(3, glyph(n(3, 1), .06, .25), -.4)],
        "plug":     [z(0, relay(.7, 1100))] + [(.05 + i * .055, po(n(i, -1), .045, .42 + .04 * i), -.6 + i * .15) for i in range(9)] + [(.05 + 9 * .055, po(n(5), .16, .75), 0)],       # смужка заряду біжить угору
        "unplug":   [z(0, relay(.7, 1300))] + [(.04 + i * .055, po(n(4 - i, 0), .045, .6 - .07 * i), .4 - i * .2) for i in range(5)],
        "usb-in":   [z(0, relay(.8, 1000)), z(.8, po(n(0), .05, .6), -.3), z(1.6, po(n(4), .10, .75), .3)], "usb-out": [z(0, po(n(4), .05, .6), .3), z(.8, po(n(0), .10, .65), -.3), z(1.6, relay(.7, 900))],
        "screenshot": [z(0, relay(.9, 2300)), (.03, drum("hat", 1.), 0), (.075, relay(1., 1500), 0), (.14, po(n(5), .06, .5), .3), (.14 + Q, po(n(3, 1), .08, .4), -.3)],
        "game-on":  [z(0, drum("kick", 1.)), z(4, drum("kick", 1.)), z(2, drum("snare", .7)), z(6, drum("snare", .8)), *up(0, 6, -1, .5), z(6, po(n(5), .06, .7), 0), z(7, po(n(3, 1), .30, .8, tau=.12), 0)] + [z(i, drum("hat", .8), .4) for i in range(8)],
        "game-off": [z(0, drum("snare", .6))] + [z(i, po(n(5 - i), .055, .65 - .05 * i), .5 - i * .2) for i in range(5)] + [z(5, po(n(0, -1), .3, .7, .5, -5), 0), z(5, drum("kick", .8))],
    }
    P["tap"] = [z(0, relay(.6, 1900)), (.012, po(n(3), .035, .4), 0)]
    if name in P: PARTS[name] = P[name]; return hall(score(P[name]), .28, .05, 6000, .006)
    bars = 2 if name == "theme" else 3; p = []                          # «theme» і «welcome» — короткий рингтон: барабанчик, бас і мелодія з пауз
    mel = [(0, 0, 0), (2, 3, 0), (3, 3, 0), (6, 2, 0), (8, 4, 0), (11, 5, 0), (12, 3, 1), (14, 5, 0)]
    for b in range(bars):
        o = b * 16
        if name == "welcome" and b == 0: p += [z(i, drum("hat", .5 + .04 * i), .4) for i in range(0, 16, 2)] + [z(s, po(n(g, k), .05, .5), -.4 + s / 20) for s, g, k in mel[:5]]; continue
        p += [z(o + i, drum("kick", .95)) for i in (0, 7, 10)] + [z(o + i, drum("snare", .7), .1) for i in (4, 12)] + [z(o + i, drum("hat", .8 if i % 4 == 2 else .45), .4) for i in range(16)]
        p += [z(o + i, po(M(40 if b % 2 == 0 else 45), .11, .55, .5), 0) for i in (0, 3, 6, 10)] + [z(o + s, po(n(g if b % 2 == 0 else g + (1 if s > 7 else 0), k), .055 if s < 14 else .10, .7), -.45 + s / 16) for s, g, k in mel]
    e = bars * 16; p += [z(e, drum("kick", 1.)), z(e, po(n(5), .35, .8, tau=.12), 0), z(e, po(n(3), .35, .5, .5, tau=.12), -.3), z(e + 1, glyph(n(5, 1), .08, .3), .5), z(e, relay(.6))]
    PARTS[name] = p; return hall(score(p), .32, .06, 6500, .006)


PARTS = {}
def lights(x, name):
    """Glyph: п'ять зон (верхні дужки, смуги, ліва, права, крапки), 30 кадрів/с. Кожна нота засвічує свою зону — як на справжньому телефоні"""
    f = SR // 30; n = len(x) // f + 9; z = np.zeros((n, 5))
    def put(k, i, y, top):
        a = np.array([np.sqrt((y[q:q + f] ** 2).mean()) for q in range(0, len(y), f)]); a = (a / (top + 1e-9)) ** .6
        for q, v in enumerate(a):
            if i + q < n: z[i + q, k] = max(z[i + q, k], min(1., v))
    if name in PARTS:
        for s0, y, q in PARTS[name]:
            m = y if y.ndim == 1 else y.mean(1); g = np.abs(np.fft.rfft(m[:4800], 8192)); c = float((g * np.fft.rfftfreq(8192, 1 / SR)).sum() / g.sum()); d = len(m) / SR
            k = 4 if d < .045 else 1 if c < 700 else 0 if q > .3 and c > 2200 else 2 if q < -.12 else 3 if q > .12 else 1
            put(k, int(s0 * 30), m, np.sqrt((m[:f] ** 2).mean()) + 1e-9)
    else:
        for k, y in enumerate((hp(x.mean(1), 2500), lp(x.mean(1), 260), bp(x[:, 0], 300, 2500), bp(x[:, 1], 300, 2500), bp(x.mean(1), 900, 6000))):
            e = [np.sqrt((y[q:q + f] ** 2).mean()) for q in range(0, len(y), f)]; put(k, 0, y, max(e))
    for q in range(1, n): z[q] = np.maximum(z[q], z[q - 1] * .70)             # засвітилось миттєво, гасне м'яко
    z[z < .05] = 0
    while len(z) > 1 and z[-1].max() == 0: z = z[:-1]
    return [[int(round(v * 100)) for v in r] for r in z] + [[0] * 5]


def touch(th, name):
    p, notes = [], EVENTS[name]
    for i, (g, o, s, d, v) in enumerate(notes):
        q = 0 if len(notes) == 1 else -.4 + .8 * i / (len(notes) - 1); f = th.n(g, o)
        p.append((s, th.lead(f, d, v), q))
        if name in ("notify", "unlock", "plug", "usb-in") and i == len(notes) - 1: p.append((s + .02, th.top(f * 2, 1.2, v * .28), -q))       # іскра зверху
    if name in ("lock", "unlock"): p.append((0, th.bed([x for x in th.chord[1:5]], 1.9, .34, a=.12, r=1.4), 0))
    p += around(th, name)
    if name == "critical": p.append((0, boom(55, .5, .3, .4), 0)); p.append((.42, boom(55, .5, .3, .4), 0))
    x = score(p)
    if th.name == "synthwave" and name in ("lock", "unlock"): x = tape(x, name == "unlock", .45 if name == "unlock" else .9)
    return th.space(x, .55 if name in ("error", "critical") else .8)


def toy(th, second):                                               # предмет теми на столі: дія і «ефект»
    n = th.n; t = T(.5)
    P = {
        "nothing": ([(0, relay(.6, 1900), 0)], [(0, relay(.6, 1400), 0), (.05, po(n(5), .10, .6), 0)]),
        "sky": ([(0, air(.55, 500, 3200, .30, a=.12, r=.35), -.2), (.05, harp(n(4), .9, .35), .2)], [(i * .07, celesta(n(g), 1.2, .45), -.4 + i * .27) for i, g in enumerate((2, 4, 6, 8))]),
        "neon": ([(0, relay(.5, 1200), 0), (.03, tube(.7, True, .2), 0)], [(0, zap(.25), -.2), (.12, tube(.45, False, .2), 0)]),
        "mountains": ([(0, th.top(n(4), 1.4, .5), -.3), (.10, th.top(n(3, 1), 1.6, .4), .3)], [(0, air(1.1, 5200, 700, .16, a=.05, r=.9), 0)] + [(i * .055, th.top(n(9 - i), 1.0, .30 - .03 * i), .7 - i * .2) for i in range(7)]),
        "synthwave": ([(0, relay(.9, 900), 0), (.06, relay(.7, 1500), .1), (.07, fade(np.sin(TAU * 95 * T(.10)) * np.exp(-T(.10) / .03), .001, .03) * .7, 0)], [(0, fade(bp(np.sin(TAU * np.cumsum(500 + 2600 * (t / .5) ** 1.5 + 240 * np.sin(TAU * 27 * t)) / SR), 300, 6000) * .22 * np.sin(np.pi * t / .5) ** .4, .01, .05), 0), (.46, relay(.8, 900), 0)]),
        "reflux": ([(0, clink(2350, .30), 0), (.16, gulp(.62), 0)], [(i * .075, clink(3100 + 260 * i, .16), -.3 + .3 * i) for i in range(3)] + [(.24, cowbell(1180, .20), 0)]),
    }[th.name]
    return hall(score(P[second]), min(1.2, th.room[0]), th.room[1] * .5, th.bright)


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
    "mountains": [(0, 0, 0, .7), (2, 0, .33, .55), (4, 0, .66, .65), (3, 0, .99, .55), (4, 0, 1.32, .6), (1, 0, 1.65, .5), (2, 0, 1.98, .7)],
    "synthwave": [(0, 0, 0, .75), (3, -1, .24, .6), (0, 0, .48, .65), (2, 0, .72, .75), (3, 0, 1.08, .75), (4, 0, 1.44, .8), (5, 0, 1.92, .85)],
    "reflux":    [(0, 0, 0, .7), (2, 0, .20, .55), (3, 0, .52, .7), (5, 0, .72, .6), (4, 0, 1.04, .75), (2, 0, 1.24, .55), (3, 0, 1.56, .7), (0, 1, 1.88, .85)],
}


def tune(th, name, bass=True):
    p = []; seq = TUNE[name]; e = seq[-1][2]
    for i, (g, o, s, v) in enumerate(seq):
        last = i == len(seq) - 1; q = .55 * np.sin(i * 2.1); p.append((s + (.006 * np.sin(i * 7) if s else 0), th.lead(th.n(g, o), 3.2 if last else 1.9, v), q))
        if i % 2 == 0 or last: p.append((s + .012, th.top(th.n(g, o + 1), 1.8, v * .26), -q))
    p += [(0, th.bed(th.chord, e * .62 + 1.2, .8, a=.35, r=1.1), 0), (e * .62, th.bed(th.chord2, 3.0, .75, a=.6, r=2.1), 0)]
    if bass: p += [(0, fade(partials(M(th.chord[0]), 2.2, [(1, 1, 1.1), (2, .25, .5)], .34), .05, .6), 0), (e * .62 + .1, fade(partials(M(th.chord2[0]), 2.8, [(1, 1, 1.3), (2, .25, .5)], .32), .08, .8), 0)]
    if name == "sky": p += [(0, air(e + 1.6, 400, 1500, .05, a=1.2, r=1.4), 0), (.95, bird(3000, .05, 3), 0), (e + .5, bird(3300, .06, 9), 0)]
    if name == "neon": p += [(0, rain(e + 2.2, .10), 0), (0, tube(1.0, True, .07), 0)]
    if name == "mountains": p += [(0, air(e + 2., 260, 620, .06, a=1.4, r=1.8), 0), (e + .75, owl(.045), 0)] + [(i * .66 + .33, fade(np.sin(TAU * M(42) * T(.4)) * np.exp(-T(.4) / .15), .008, .1) * .5, 0) for i in range(4)]
    if name == "synthwave": p += [(e + .45, coin(th.n(5), .06), 0)]
    if name == "reflux":                                            # крокуючий контрабас і щітки, як у нічному барі
        p += [(i * .52, fade(partials(M(n), .6, [(1, 1, .26), (2, .4, .12), (3, .15, .05)], .62), .004, .15), 0) for i, n in enumerate((40, 43, 45, 46, 47))] + [(i * .52 + .34, drum("hat", .16), .3) for i in range(4)]
        p += [(0, cork(.35), -.2), (e + .30, clink(2350, .13), .2)]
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
LOUD = {"notify": .090, "error": .095, "critical": .125, "lock": .080, "unlock": .085, "screenshot": .085, "theme": .105, "welcome": .110, "intro": .150, "game-on": .110, "game-off": .090, "tap": .035, "toy": .060, "toy2": .065}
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
    os.makedirs(os.path.join(OUT, name), exist_ok=True); rep = []; glow = {}
    for ev in only or list(EVENTS) + ["screenshot", "game-on", "game-off", "toy", "toy2", "theme", "welcome", "intro"] + (["tap"] if name == "nothing" else []):
        x = (nothing(th, ev) if name == "nothing" and ev not in ("intro", "toy", "toy2") else toy(th, ev == "toy2") if ev.startswith("toy") else touch(th, ev) if ev in EVENTS else shot(th) if ev == "screenshot" else game(th, ev == "game-on") if ev.startswith("game") else intro(th, name) if ev == "intro" else welcome(th, name) if ev == "welcome"
             else th.space(score(tune(th, name)[0])))
        x = master(x, ev)
        if name == "nothing":
            glow[ev] = lights(x, ev)
            if ev in ("theme", "welcome"): x = x * .62                   # бас рахується тихішим, ніж чути
        subprocess.run(["ffmpeg", "-v", "error", "-y", "-f", "f32le", "-ar", str(SR), "-ac", "2", "-i", "-", "-map_metadata", "-1", "-c:a", "libvorbis", "-q:a", "6", os.path.join(OUT, name, ev + ".ogg")], input=x.astype("<f4").tobytes(), check=True)
        rep.append("%s %.1f с" % (ev, len(x) / SR))
    if glow:
        g = os.path.join(OUT, name, "glyph.json"); old = json.load(open(g)) if os.path.exists(g) else {}
        old.update(glow); json.dump(old, open(g, "w"), separators=(",", ":"))
    return name + ": " + ", ".join(rep)


ONLY = [a for a in sys.argv[1:] if a not in THEMES]                    # можна назвати лише потрібні події
def _job(n): return render(n, THEMES[n], ONLY)


if __name__ == "__main__":
    from multiprocessing import Pool
    with Pool(3) as p:
        for r in p.imap_unordered(_job, [a for a in sys.argv[1:] if a in THEMES] or list(THEMES)): print(r, flush=True)
