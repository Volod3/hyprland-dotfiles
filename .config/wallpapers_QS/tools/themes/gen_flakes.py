#!/usr/bin/env python3
"""Сніжинки для shared/Snowfall.qml: м'яка кулька, розмита близька й три кристали. gen_flakes.py [тека]"""
import math, os, random, sys
from PIL import Image, ImageDraw, ImageFilter
D = sys.argv[1] if len(sys.argv) > 1 else os.path.expanduser("~/.config/wallpapers_QS/shared")

def soft(name, n, core, power, peak=1.0):
    a = Image.new("L", (n, n)); px = a.load(); c = (n - 1) / 2
    for y in range(n):
        for x in range(n):
            r = math.hypot(x - c, y - c) / (n / 2)
            px[x, y] = 0 if r >= 1 else int(255 * peak * min(1, ((1 - r) / (1 - core)) ** power))
    im = Image.new("RGBA", (n, n), (255, 255, 255, 0)); im.putalpha(a); im.save(os.path.join(D, name))

def crystal(name, seed, n=72, ss=12):
    rnd = random.Random(seed); N = n * ss; c = N / 2; R = N * 0.44
    m = Image.new("L", (N, N)); d = ImageDraw.Draw(m)
    def ln(p, q, w):
        d.line([p, q], fill=255, width=int(w))
        for x, y in (p, q): d.ellipse([x - w / 2, y - w / 2, x + w / 2, y + w / 2], fill=255)
    br = [(0.36 + 0.02 * rnd.random(), 0.20 + 0.10 * rnd.random()), (0.58, 0.26 + 0.08 * rnd.random()), (0.79, 0.15 + 0.06 * rnd.random())]
    hexr = 0.13 + 0.08 * rnd.random()
    for k in range(6):
        a = math.pi / 3 * k + math.pi / 6
        P = lambda r, t=a: (c + R * r * math.cos(t), c + R * r * math.sin(t))
        ln((c, c), P(0.97), N * 0.036)
        for r, l in br:
            b = P(r)
            for s in (-1, 1):
                t = a + s * math.pi / 3
                ln(b, (b[0] + R * l * math.cos(t), b[1] + R * l * math.sin(t)), N * 0.028)
        ln(P(hexr), P(hexr, a + math.pi / 3), N * 0.028)
    m = m.resize((n, n), Image.LANCZOS)
    glow = m.filter(ImageFilter.GaussianBlur(n * 0.035)).point(lambda v: int(v * 0.55))
    im = Image.new("RGBA", (n, n), (255, 255, 255, 0))
    im.putalpha(Image.composite(m, glow, m.point(lambda v: 255 if v > 0 else 0)).filter(ImageFilter.GaussianBlur(0.35))); im.save(os.path.join(D, name))

soft("flake_soft.png", 48, 0.25, 1.3)
soft("flake_blur.png", 96, 0.45, 1.5, 0.20)      # близька й не в фокусі: ледь видима
for i in (1, 2, 3): crystal("flake_c%d.png" % i, i * 11)
