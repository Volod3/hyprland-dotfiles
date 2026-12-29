#!/usr/bin/env python3
"""Кадри заставки завантаження з відрендереного сяйва: make_frames.py BG.rgb GLOW.rgb OUT_DIR
Сяйво диска лягає на нерухоме зоряне тло: прозорість кожної точки = її яскравість (зорі під диском лишаються чіткими).
Кадр має палітру й показується без масштабування (Plymouth масштабує повільно) — уся заставка важить кілька мегабайтів, бо її читає ще сам завантажувач."""
import os, sys
from multiprocessing import Pool
import numpy as np
from PIL import Image
X0, Y0, X1, Y1, COLORS = 336, 226, 1584, 834, 96
bg, glow, out = sys.argv[1:4]
def one(i):
    a = np.memmap(glow, np.uint8, "r").reshape(-1, 1080, 1920, 3)[i, Y0:Y1, X0:X1].astype(np.float32)
    h, w = a.shape[:2]
    e = np.minimum(np.minimum(np.arange(w), np.arange(w)[::-1])[None, :], np.minimum(np.arange(h), np.arange(h)[::-1])[:, None])
    a = np.maximum(a - 3, 0) * np.clip(e / 60, 0, 1)[..., None]                       # край ділянки сходить на нуль
    im = Image.fromarray(np.clip(a + .5, 0, 255).astype(np.uint8))
    p = im.quantize(COLORS, method=Image.Quantize.MEDIANCUT, kmeans=3)
    p = im.quantize(palette=p, dither=Image.Dither.FLOYDSTEINBERG)
    q = np.array(p.getpalette()[:COLORS * 3], np.float32).reshape(-1, 3); al = q.max(1); al[al < 3] = 0
    p.putpalette(np.clip(q / np.maximum(al, 1)[:, None] * 255, 0, 255).astype(np.uint8).tobytes())
    p.save("%s/f_%03d.png" % (out, i), transparency=al.astype(np.uint8).tobytes(), optimize=True)
if __name__ == "__main__":
    os.makedirs(out, exist_ok=True)
    n = os.path.getsize(glow) // (1080 * 1920 * 3)
    with Pool(6) as p: p.map(one, range(n))
    b = Image.fromarray(np.fromfile(bg, np.uint8).reshape(1080, 1920, 3))
    b.quantize(200, method=Image.Quantize.MEDIANCUT, kmeans=3).save(out + "/bg.png", optimize=True)
