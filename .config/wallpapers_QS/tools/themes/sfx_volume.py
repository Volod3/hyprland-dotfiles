#!/usr/bin/env python3
"""Звук гучності: 21 нота (0…100 % кроком 5 %) у кількох стилях — гучніше = вище, утримана клавіша звучить як перебір.

  ~/.local/share/parallax-venv/bin/python sfx_volume.py [стиль …]   → sounds/volume/<стиль>/<0…20>.ogg

  crystal — кришталь: справжній дотик скла + тепле тіло й прозорий хвіст
  bubble  — бульбашка: округла крапля
  wood    — дерево: м'яка маримба
  tick    — тихий сухий дотик, майже без ноти
  theme-<тема> — інструмент поточної теми
Записані зразки (samples/) — Kenney «Interface Sounds», CC0.
"""
import os, subprocess, sys, wave
import sfx_gen as G
import numpy as np
from sfx_gen import SR, TAU, M, T

HERE = os.path.dirname(os.path.realpath(__file__))
OUT = os.path.join(G.OUT, "volume")
MAJOR = [0, 2, 4, 5, 7, 9, 11]
def note(i, root=57):                                       # від B3 (тихо) до A6 (100 % — тоніка: сходинка «дійшла додому»)
    k, q = divmod(i + 1, 7); return M(root + 12 * k + MAJOR[q])


def sample(name, f0, f):                                    # зразок, перелаштований на потрібну ноту
    w = wave.open(os.path.join(HERE, "samples", name + ".wav")); a = np.frombuffer(w.readframes(w.getnframes()), np.int16).astype(float).reshape(-1, w.getnchannels()).mean(1) / 32768
    r = f / f0 * w.getframerate() / SR; n = int(len(a) / r); y = np.interp(np.arange(n) * r, np.arange(len(a)), a)
    return y / np.abs(y).max()


def add(*p):
    o = np.zeros(max(len(x) for x in p))
    for x in p: o[:len(x)] += x
    return o


def tone(f, d, tau, a=.004):
    t = T(d); return np.sin(TAU * f * t) * np.exp(-t / tau) * np.sin(np.clip(t / a, 0, 1) * np.pi / 2) ** 2


def crystal(f, i):
    hi = f
    while hi < 1250: hi *= 2                                # дотик скла — на октави вище, поруч із природною висотою зразка
    a = add(sample("glass_001", 1912, hi) * .42, tone(f, .55, .13) * .8, tone(f * 2.0015, .5, .085) * .20, tone(f * 3.01, .3, .035) * .07)
    b = add(np.concatenate([np.zeros(11), a[:-11]]) * .96, tone(f * 1.0025, .55, .16) * .10); a = add(a, np.zeros(len(b)))
    return G.hall(np.stack([a, b], 1), .9, .20, 6500, .010)


def bubble(f, i):
    t = T(.26); up = f * (1 - .28 * np.exp(-t / .016)); s = np.sin(TAU * np.cumsum(up) / SR) * np.exp(-t / .048) * np.clip(t / .003, 0, 1)
    return G.hall(add(s, sample("drop_003", 733, f) * .30, tone(f / 2, .2, .05) * .25), .5, .12, 5000, .006)


def wood(f, i): return G.hall(add(G.marimba(f, .42, .8), tone(f, .4, .07) * .4), .6, .13, 5000, .008)


def tick(f, i):
    t = T(.07); r = np.random.default_rng(7); q = 900 + i * 45  # висота лише натякає на рівень
    return G.hall(add(G.bp(r.standard_normal(len(t)), q * .8, q * 1.6) * np.exp(-t / .0035) * 1.4, tone(q * .5, .07, .012, .001) * .9), .3, .07, 5000, .004)


def themed(th):
    if th.name == "nothing":                                # Nothing: сходинка індикатора — клац і сухий сигнал
        return lambda f, i: G.hall(add(G.po(f, .075, .8), G.relay(.35, 1700)), .28, .05, 6000, .006)
    def go(f, i):
        d = .55; x = G.st(th.lead(f, d, .8))[:int(SR * d)]; t = np.arange(len(x)) / SR
        return G.hall(x * np.exp(-t / .17)[:, None], min(1.1, th.room[0]), min(.18, th.room[1]), th.bright, .010)
    return go


def loud(x):                                                # гучність так, як її чує вухо: верх чутливіший за низ
    X = np.fft.rfft(x.mean(1), 1 << 16); q = np.fft.rfftfreq(1 << 16, 1 / SR) ** 2 + 1e-9
    A = 12194 ** 2 * q ** 2 / ((q + 20.6 ** 2) * np.sqrt((q + 107.7 ** 2) * (q + 737.9 ** 2)) * (q + 12194 ** 2)) * 1.2589
    return np.sqrt((np.abs(X * A) ** 2).sum() / (1 << 15) / (SR * .1))


def make(a):
    name, fn, root, target = a; os.makedirs(os.path.join(OUT, name), exist_ok=True); rep = []
    for i in range(21):
        f = note(i, root); x = fn(f, i)
        if i == 20 and name != "tick":                      # 100 %: до ноти додається квінта й октава — чути, що далі нікуди
            y = fn(f * .75, i); z = fn(f * .5, i); k = int(.045 * SR); o = np.zeros((max(len(x) + k, len(y), len(z)), 2)); o[:len(z)] += z * .5; o[k // 2:k // 2 + len(y)][:len(y)] += y[:len(o) - k // 2] * .5; o[k:k + len(x)] += x * .8; x = o
        x = G.hp(x, 90); x = x[:int(SR * .62)]; e = loud(x); x = x * target * (1 - .012 * i) / e; pk = np.abs(x).max()
        x = G.fade(x * min(1, .7 / pk), .0008, .16 if name != "tick" else .02)
        subprocess.run(["ffmpeg", "-v", "error", "-y", "-f", "f32le", "-ar", str(SR), "-ac", "2", "-i", "-", "-map_metadata", "-1", "-c:a", "libvorbis", "-q:a", "5", os.path.join(OUT, name, "%d.ogg" % i)], input=x.astype("<f4").tobytes(), check=True)
        rep.append((round(f), round(pk, 2), round(float(loud(x)), 3)))
    return name, rep[::5]


JOBS = [("crystal", crystal, 57, .075), ("bubble", bubble, 57, .075), ("wood", wood, 57, .075), ("tick", tick, 57, .05)]
JOBS += [("theme-" + n, themed(t), 57 + (t.root - 57) % 12 - (12 if (t.root - 57) % 12 > 6 else 0), .075) for n, t in G.THEMES.items()]
def _run(k): return make(JOBS[k])

if __name__ == "__main__":
    from multiprocessing import Pool
    want = [k for k, j in enumerate(JOBS) if len(sys.argv) < 2 or j[0] in sys.argv[1:]]
    with Pool(4) as p:
        for r in p.imap_unordered(_run, want): print(*r, flush=True)
