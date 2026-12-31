#!/usr/bin/env python3
"""Голос і звуки Люмки. Усе синтезоване тут: голосок — формантний синтез (джерело + резонанси рота), крила — шум, вогники — дзвіночки.
    sfx_pal.py [тека]   → <тека>/*.ogg (потрібні numpy, scipy, ffmpeg)"""
import os
import subprocess
import sys

import numpy as np
from scipy.signal import butter, lfilter, sosfilt

SR = 48000
OUT = sys.argv[1] if len(sys.argv) > 1 else os.path.expanduser("~/.config/wallpapers_QS/bg_pet/sounds")
VOW = {"a": (1000, 1650, 3300), "o": (640, 1080, 3100), "u": (440, 960, 2950), "i": (390, 2900, 3600), "e": (680, 2350, 3250), "m": (330, 1250, 2600)}
rng = np.random.default_rng(7)


def line(pts, n):
    t = np.linspace(0, 1, n)
    x, y = zip(*pts)
    return np.interp(t, x, y)


def smooth(x, ms):
    k = max(1, int(SR * ms / 1000))
    return np.convolve(np.pad(x, (k, k), "edge"), np.hanning(k + 2)[1:-1] / np.hanning(k + 2).sum(), "same")[k:-k]


def voice(sec, pitch, vowels, amp, breath=.05, vib=.012):
    """pitch, amp: [(0…1, значення)]; vowels: [(0…1, голосна)]"""
    n = int(SR * sec)
    f = smooth(line(pitch, n), 14) * (1 + vib * np.sin(2 * np.pi * 6.1 * np.arange(n) / SR + rng.random() * 6) * line([(0, 0), (.4, 1), (1, 1)], n))
    f *= 1 + smooth(rng.normal(0, .05, n), 9)
    ph = np.cumsum(f) / SR
    src = sum(np.sin(2 * np.pi * k * ph) / k ** 1.35 * (f * k < 9000) for k in range(1, 26))
    air = sosfilt(butter(2, [1800, 9000], "band", fs=SR, output="sos"), rng.normal(0, 1, n))
    src = src + air * breath * (.55 + .45 * np.sin(2 * np.pi * ph))
    y = np.zeros(n)
    for j, (g, bw) in enumerate(((1, 95), (.62, 130), (.26, 210))):
        fc = smooth(line([(p, VOW[v][j]) for p, v in vowels], n), 22)
        hop, st, parts = 240, np.zeros(2), []
        for i in range(0, n, hop):                      # резонанс, що плавно рухається від голосної до голосної
            c = fc[min(n - 1, i + hop // 2)]
            r = np.exp(-np.pi * bw / SR)
            o, st = lfilter([1 - r], [1, -2 * r * np.cos(2 * np.pi * c / SR), r * r], src[i:i + hop], zi=st)
            parts.append(o)
        y += g * np.concatenate(parts) * (c / 900) ** .35
    return y * smooth(line(amp, n), 7)


def put(*items, tail=.1):
    n = max(int(SR * a) + len(x) for a, x in items) + int(SR * tail)
    y = np.zeros(n)
    for a, x in items:
        i = int(SR * a)
        y[i:i + len(x)] += x
    return y


def norm(x, k=1.0):
    return x / (np.abs(x).max() + 1e-9) * k


def bell(f, sec=.9, k=.3):
    t = np.arange(int(SR * sec)) / SR
    return k * sum(a * np.sin(2 * np.pi * f * m * t) * np.exp(-t * d) for m, a, d in ((1, 1, 5), (2.01, .35, 8), (3.02, .16, 12), (4.7, .06, 20))) * np.minimum(1, t / .003)


def wings(sec, f0=46, f1=70, k=.4):
    n = int(SR * sec)
    f = line([(0, f0), (.4, f1), (1, f0 * .9)], n)
    beat = np.maximum(0, np.sin(2 * np.pi * np.cumsum(f) / SR)) ** 2
    x = sosfilt(butter(2, [260, 2600], "band", fs=SR, output="sos"), rng.normal(0, 1, n))
    return norm(x * beat * line([(0, 0), (.15, 1), (.7, .8), (1, 0)], n), k)


def thud(k=.6, f=130):
    t = np.arange(int(SR * .16)) / SR
    return k * np.sin(2 * np.pi * (f * t + 26 * (1 - np.exp(-t * 40)) / 40 * 10)) * np.exp(-t * 34) * np.minimum(1, t / .004)


def ha(p, v="e", sec=.12, k=1.0):
    return norm(voice(sec, [(0, p * 1.12), (.3, p), (1, p * .84)], [(0, v), (1, v)], [(0, 0), (.14, 1), (.55, .7), (1, 0)], breath=.16), k)


def laugh(p, n, v="i", gap=.135):
    return put(*[(i * gap, ha(p * (1 - .045 * i) * (1.06 if i % 2 else 1), v, .115, 1 - .1 * i)) for i in range(n)])


def syl(sec, pitch, vowels, k=1.0, breath=.05):
    return norm(voice(sec, pitch, vowels, [(0, 0), (.1, 1), (.65, .85), (1, 0)], breath), k)


P = 430
SET = {
    "hello": [put((0, syl(.17, [(0, P), (1, P * 1.25)], [(0, "m"), (.35, "a"), (1, "a")])), (.19, syl(.34, [(0, P * 1.5), (.3, P * 1.62), (1, P * 1.2)], [(0, "i"), (1, "i")])), (.1, bell(1760, .8, .12))),
              syl(.42, [(0, P * 1.05), (.45, P * 1.6), (1, P * 1.35)], [(0, "a"), (.5, "e"), (1, "i")]), put((0, syl(.2, [(0, P * 1.3), (1, P * 1.5)], [(0, "u"), (1, "i")])), (.24, laugh(P * 1.3, 2)))],
    "pick": [syl(.26, [(0, P * 1.1), (.5, P * 1.9), (1, P * 1.7)], [(0, "u"), (.5, "a"), (1, "a")]), syl(.3, [(0, P * 1.35), (.6, P * 1.85), (1, P * 2)], [(0, "o"), (1, "u")]),
             syl(.2, [(0, P * 1.5), (1, P * 2.05)], [(0, "i"), (1, "i")], breath=.1), put((0, syl(.14, [(0, P * 1.4), (1, P * 1.6)], [(0, "a"), (1, "a")])), (.17, syl(.22, [(0, P * 1.6), (1, P * 1.95)], [(0, "a"), (1, "a")])))],
    "drop": [syl(.32, [(0, P * 1.35), (1, P * .85)], [(0, "u"), (.5, "o"), (1, "m")]), syl(.26, [(0, P * 1.1), (.4, P * 1.2), (1, P * .95)], [(0, "m"), (.4, "a"), (1, "m")]),
             put((0, syl(.13, [(0, P * 1.2), (1, P * 1.1)], [(0, "o"), (1, "o")])), (.16, syl(.24, [(0, P * 1.1), (1, P * .85)], [(0, "e"), (1, "i")])))],
    "whee": [put((0, syl(.85, [(0, P * 1.2), (.35, P * 2.15), (.75, P * 2), (1, P * 1.4)], [(0, "u"), (.18, "i"), (1, "i")])), (.05, wings(.8, 40, 85, .16))),
             syl(.75, [(0, P * 1.3), (.3, P * 2.05), (1, P * 1.55)], [(0, "u"), (.25, "a"), (1, "a")]), put((0, syl(.4, [(0, P * 1.4), (.6, P * 2.1), (1, P * 1.9)], [(0, "i"), (1, "a")])), (.42, laugh(P * 1.5, 3)))],
    "land": [put((0, thud(.7)), (.03, syl(.16, [(0, P * 1.35), (1, P)], [(0, "u"), (1, "m")], .7))), put((0, thud(.7, 150)), (.04, syl(.13, [(0, P * 1.2), (1, P * .9)], [(0, "o"), (1, "m")], .6))),
             put((0, thud(.65, 115)), (.05, syl(.22, [(0, P * 1.5), (.4, P * 1.2), (1, P * 1.05)], [(0, "a"), (1, "u")], .6)))],
    "giggle": [laugh(P * 1.35, 4), laugh(P * 1.5, 3, "e"), put((0, laugh(P * 1.25, 3)), (.46, syl(.24, [(0, P * 1.3), (1, P * 1.05)], [(0, "m"), (1, "m")], .6))), laugh(P * 1.42, 5, "i", .118)],
    "hum": [put(*[(i * .24, syl(.23, [(0, P * m), (1, P * m2)], [(0, "m"), (.5, "u"), (1, "m")], .8, .03)) for i, (m, m2) in enumerate(s)])
            for s in ([(1, 1.02), (1.26, 1.25), (1.5, 1.47)], [(1.5, 1.5), (1.33, 1.33), (1.12, 1), (1.33, 1.3)], [(1, 1.12)], [(1.12, 1.12), (1.68, 1.6)])],
    "ask": [syl(.3, [(0, P * 1.05), (.5, P * 1.1), (1, P * 1.6)], [(0, "m"), (.4, "e"), (1, "e")]), syl(.24, [(0, P), (1, P * 1.55)], [(0, "a"), (1, "a")]), syl(.34, [(0, P * 1.2), (.4, P), (1, P * 1.5)], [(0, "m"), (1, "m")], .9)],
    "yawn": [syl(1.25, [(0, P * .95), (.35, P * 1.35), (1, P * .62)], [(0, "u"), (.35, "a"), (.75, "o"), (1, "m")], .9, .2), syl(.95, [(0, P * .9), (.3, P * 1.15), (1, P * .6)], [(0, "m"), (.3, "o"), (1, "m")], .9, .22)],
    "burst": [put((0, thud(.5, 170)), (0, syl(.2, [(0, P * 1.9), (1, P * 1.5)], [(0, "a"), (1, "u")], .5)), *[(.03 + i * .042, bell(f, 1.1, .26 - i * .012)) for i, f in enumerate((2637, 2093, 1760, 2349, 1568, 1319, 1760, 1175, 1047, 880))])],
    "gather": [put(*[(i * .05, bell(f, .9, .16 + i * .012)) for i, f in enumerate((880, 1047, 1319, 1568, 1760, 2093, 2637))], (.42, syl(.24, [(0, P * 1.1), (1, P * 1.7)], [(0, "u"), (1, "a")], .7)))],
    "timer": [put(*[(a, bell(f, 1.3, .4)) for a, f in ((0, 1319), (.17, 1568), (.34, 2093), (.8, 1319), (.97, 1568), (1.14, 2093))], (1.5, syl(.4, [(0, P * 1.2), (.5, P * 1.7), (1, P * 1.4)], [(0, "e"), (1, "i")], .8)))],
    "flutter": [wings(.7, 44, 74, .5), wings(.9, 40, 66, .5)],
}


def save(name, x):
    x = sosfilt(butter(2, 110, "high", fs=SR, output="sos"), x)
    x = sosfilt(butter(4, 11000, "low", fs=SR, output="sos"), x)
    d = int(SR * .021)                                   # трохи кімнати, щоб голос не був «у голові»
    for i, k in ((1, .16), (2, .09), (3, .05)):
        y = np.zeros(len(x) + d * i)
        y[d * i:] = x * k
        x = np.pad(x, (0, d * i)) + y
    e = np.minimum(1, np.minimum(np.arange(len(x)) / (SR * .004), np.arange(len(x))[::-1] / (SR * .03)))
    rms = np.sqrt(np.mean(np.sort(x ** 2)[-SR // 6:]))
    x = np.tanh(x * e * .2 / rms)
    subprocess.run(["ffmpeg", "-v", "error", "-y", "-f", "f32le", "-ar", str(SR), "-ac", "1", "-i", "-", "-c:a", "libvorbis", "-q:a", "5", f"{OUT}/{name}.ogg"], input=(x * .9).astype("<f4").tobytes(), check=True)


os.makedirs(OUT, exist_ok=True)
for k, takes in SET.items():
    for i, x in enumerate(takes, 1):
        save(f"{k}-{i}", x)
print(sum(map(len, SET.values())), "звуків →", OUT)
