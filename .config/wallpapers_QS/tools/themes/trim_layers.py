#!/usr/bin/env python3
"""Шари паралаксу: записати в layers.json, де в картинці справді щось намальовано ("size", "box").
Parallax.qml вантажить і малює лише цей прямокутник: порожні краї більше не змішуються на весь екран щокадру
(гори: ~3 екрани замість 8) і не займають пам'ять.      trim_layers.py [тека теми …]"""
import glob
import json
import os
import sys

from PIL import Image

PB = os.path.expanduser("~/.config/wallpapers_QS/bg_parallax_MDRG/assets/parallax_backgrounds")
for lj in [os.path.join(a, "layers.json") for a in sys.argv[1:]] or sorted(glob.glob(PB + "/*/layers.json")):
    d = json.load(open(lj))
    tot = 0
    for l in d["layers"]:
        im = Image.open(os.path.join(os.path.dirname(lj), os.path.basename(l["file"])))
        w, h = im.size
        # майже прозоре (альфа ≤ 2) не рахуємо; запас 2 px — щоб край не «різався» при згладжуванні
        b = im.convert("RGBA").getchannel("A").point(lambda v: 255 if v > 2 else 0).getbbox() or (0, 0, 1, 1)
        b = (max(0, b[0] - 2), max(0, b[1] - 2), min(w, b[2] + 2), min(h, b[3] + 2))
        l["size"] = [w, h]
        l["box"] = [b[0], b[1], b[2] - b[0], b[3] - b[1]]
        tot += l["box"][2] * l["box"][3] / (w * h)
    json.dump(d, open(lj, "w"), ensure_ascii=False, indent=1)
    print("%-12s шарів %d → малюється %.1f екрана" % (os.path.basename(os.path.dirname(lj)), len(d["layers"]), tot))
