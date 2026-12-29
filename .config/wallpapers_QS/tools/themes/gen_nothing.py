#!/usr/bin/env python3
"""gen_nothing — крапкові шпалери теми Nothing: сітка, місяць-растр, сигнальна крапка (3 шари паралаксу)."""
import json, math, os, random, sys
from PIL import Image, ImageDraw
OUT = sys.argv[1]
W, H, P, SS = 1960, 1120, 14, 2
random.seed(7)

def canvas(bg=(0, 0, 0, 0)):
    im = Image.new("RGBA", (W * SS, H * SS), bg)
    return im, ImageDraw.Draw(im)

def dot(d, x, y, r, c):
    d.ellipse([(x - r) * SS, (y - r) * SS, (x + r) * SS, (y + r) * SS], fill=c)

def save(im, n):
    im = im.resize((W, H), Image.LANCZOS); im.save(os.path.join(OUT, n), optimize=True); return im

# 0: чорне тло з ледь помітною сіткою
im, d = canvas((0, 0, 0, 255))
for y in range(P // 2, H, P):
    for x in range(P // 2, W, P):
        dot(d, x, y, 1.0, (34, 34, 34, 255))
l0 = save(im, "layer00.png")
# 1: місяць — розмір крапки = яскравість (світло згори ліворуч), з кратерами
im, d = canvas()
cx, cy, R = W * 0.5, H * 1.02, 620
crat = [(random.uniform(-.75, .75), random.uniform(-.95, -.1), random.uniform(.05, .16)) for _ in range(16)]
for y in range(P // 2, H, P):
    for x in range(P // 2, W, P):
        u, v = (x - cx) / R, (y - cy) / R
        q = u * u + v * v
        if q >= 1: continue
        z = math.sqrt(1 - q)
        b = max(0, -0.42 * u - 0.72 * v + 0.55 * z - 0.12)
        for a, e, r in crat:
            k = math.hypot(u - a, v - e) / r
            if k < 1: b *= 0.45 + 0.4 * k
            elif k < 1.25: b *= 1.15
        r = 0.8 + 5.2 * min(1, b) ** 0.9
        g = int(70 + 175 * min(1, b))
        dot(d, x, y, r, (g, g, g, 255))
l1 = save(im, "layer01.png")
# 2: одна червона крапка
im, d = canvas()
dot(d, W * 0.5 + 41 * P, H * 0.30, 6, (215, 25, 33, 255))
l2 = save(im, "layer02.png")
base = "./assets/parallax_backgrounds/nothing/"
json.dump({"layers": [{"file": base + "layer00.png", "crop": True, "depth": 0.1}, {"file": base + "layer01.png", "crop": True, "depth": 0.45},
                      {"file": base + "layer02.png", "crop": True, "depth": 1.0}]}, open(os.path.join(OUT, "layers.json"), "w"), indent=1)
full = Image.alpha_composite(Image.alpha_composite(l0, l1), l2).convert("RGB").crop((20, 20, 1940, 1100))
full.save(os.path.join(OUT, "preview1080.png")); full.resize((1280, 720), Image.LANCZOS).save(os.path.join(OUT, "preview.png"))
full.resize((640, 360), Image.LANCZOS).save(os.path.join(OUT, "thumb.png"))
