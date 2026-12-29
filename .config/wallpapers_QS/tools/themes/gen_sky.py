#!/usr/bin/env python3
"""Дані для «неба-платівки» (bg_parallax_MDRG/SkyDisc.qml, тема «Зоряні гори») з самих шпалер.

Небо ділиться на дві частини:
  spin_glow.png   небо без зір (Чумацький Шлях), квадрат з полюсом у центрі — його можна обертати
  spin_stars.png  зорі в полярних координатах: рядок — відстань від полюса (px картинки), стовпчик — кут.
                  У пікселі не яскравість, а накопичена сума вздовж кута (16 біт у R і G). Слід зорі довжиною L —
                  це різниця двох сум, тож шейдер малює витримку будь-якої довжини за вісім вибірок.
Де неба на картинці нема (за краєм, за горами), кільце доповнюється власним віддзеркаленням.
    gen_sky.py [тека шпалер]
"""
import os
import sys

import numpy as np
from PIL import Image
from scipy import ndimage as nd

D = sys.argv[1] if len(sys.argv) > 1 else os.path.expanduser("~/.config/wallpapers_QS/bg_parallax_MDRG/assets/parallax_backgrounds/mountains")
PX, PY = 1020.0, 350.0          # полюс: центр годинника, у пікселях картинки
R, A = 1200, 4096               # кілець, кутів
G, GS = 768, 2400.0             # сторона spin_glow у пікселях і в пікселях картинки

im = np.asarray(Image.open(D + "/layer00.png").convert("RGB")).astype(np.float32)
mt = np.asarray(Image.open(D + "/layer00m.png").convert("RGBA"))[..., 3] > 8
h, w = mt.shape
sky = ~mt
for x in range(w):              # усе нижче хребта — не небо
    ys = np.flatnonzero(mt[:, x])
    if len(ys):
        sky[max(0, ys[0] - 5):, x] = False
sky &= nd.binary_erosion(sky, iterations=3, border_value=1)
sky[:, :14] = False; sky[:, -14:] = False
small = np.stack([nd.median_filter(im[..., c][::2, ::2], 13) for c in range(3)], -1)
base = np.stack([nd.gaussian_filter(nd.zoom(small[..., c], 2, order=1), 5) for c in range(3)], -1)
star = np.clip((im - base).max(-1) - 20, 0, None) * sky


def fill(a, ok):                # заповнити порожнє віддзеркаленням сусідньої частини кільця
    n = len(ok)
    if ok.all() or not ok.any():
        return a
    good = np.flatnonzero(ok)
    out = a.copy()
    gap = np.flatnonzero(~ok)
    runs = np.split(gap, np.flatnonzero(np.diff(gap) > 1) + 1)
    if len(runs) > 1 and runs[0][0] == 0 and runs[-1][-1] == n - 1:
        runs[0] = np.concatenate([runs[-1], runs[0]]); runs.pop()
    for r in runs:
        for j, i in enumerate(r):       # половина прогалини — з одного боку, половина — з другого
            left = j < len(r) / 2
            p = (r[0] - 1 - j) % n if left else (r[-1] + 1 + (len(r) - 1 - j)) % n
            if not ok[p]:
                p = good[(i * 7919) % len(good)]
            out[i] = a[p]
    return out


th = (np.arange(A) + 0.5) / A * 2 * np.pi
S = np.zeros((R, A), np.float32)
for r in range(R):
    x, y = PX + r * np.cos(th), PY + r * np.sin(th)
    ok = (x > 1) & (x < w - 2) & (y > 1) & (y < h - 2)
    ok &= nd.map_coordinates(sky.astype(np.float32), [y, x], order=0, mode="constant") > 0.5
    if ok.mean() < .10 and r > 400:                      # неба майже не видно — зорі сусіднього кільця, повернуті
        S[r] = np.roll(S[r - 190 - r * 7 % 60], r * 97 % A)
        continue
    S[r] = fill(nd.map_coordinates(star, [y, x], order=1, mode="constant"), ok) * (2 * np.pi * max(r, 4) / A)      # яскравість × px уздовж дуги
C = np.cumsum(S, 1)
k = 65535.0 / C.max()
q = np.round(C * k).astype(np.uint32)
Image.fromarray(np.stack([q >> 8, q & 255, np.zeros_like(q)], -1).astype(np.uint8)).save(D + "/spin_stars.png", optimize=True)

u = (np.arange(G) + 0.5) / G * GS - GS / 2
X, Y = np.meshgrid(PX + u, PY + u)
ok = nd.map_coordinates(sky.astype(np.float32), [Y, X], order=0, mode="constant") > 0.5
g = np.stack([nd.map_coordinates(base[..., c], [Y, X], order=1, mode="nearest") for c in range(3)], -1) * ok[..., None]
m = ok.astype(np.float32)
out, need = g.copy(), ~ok
for s in (4, 8, 16, 32, 64, 128, 256):      # порожнє — розмитим сусіднім кольором, що далі, то м'якше
    ws = nd.gaussian_filter(m, s)
    f = np.stack([nd.gaussian_filter(g[..., c], s) for c in range(3)], -1) / np.maximum(ws, 1e-6)[..., None]
    t = need & (ws > 0.05)
    out[t] = f[t]; need &= ~t
out = np.where(ok[..., None], out, np.stack([nd.gaussian_filter(out[..., c], 9) for c in range(3)], -1))
Image.fromarray(np.clip(out, 0, 255).astype(np.uint8)).save(D + "/spin_glow.png", optimize=True)
print("k =", 1 / k * 65535, "· файли:", [os.path.getsize(D + "/" + f) // 1024 for f in ("spin_stars.png", "spin_glow.png")], "КБ")
