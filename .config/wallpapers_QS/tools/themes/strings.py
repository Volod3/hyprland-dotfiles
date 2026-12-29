"""Синтезатор «струни-хребта»: 18 нот × 3 тембри, м'які тони з повільним тремтінням ширини імпульсу й довгою луною.  Запускає tools/strings."""
import fcntl
import json
import os
import select
import subprocess
import sys

import numpy as np

SR = 48000
DUR = 3.2
VER = 3
HOME = os.path.expanduser("~")
CACHE = HOME + "/.cache/nshell-strings.npy"
# ля-мінорна пентатоніка з ноною: будь-які сусідні ноти разом звучать гарно
SCALE = [0, 3, 5, 7, 10, 12, 14, 15, 17, 19, 22, 24, 26, 27, 29, 31, 34, 36]
ROOT = 45                                                  # A2


def low(x, fc):
    """Зріз верху, що закривається разом із нотою (спектром, шматками з перекриттям)."""
    n, h = 2048, 1024
    w = np.hanning(n + 1)[:n]
    p = np.pad(x, (h, n))
    o = np.zeros(len(p))
    f = np.fft.rfftfreq(n, 1 / SR)
    for i in range(0, len(p) - n, h):
        c = fc[min(len(fc) - 1, max(0, i - h + n // 2))]
        o[i:i + n] += np.fft.irfft(np.fft.rfft(p[i:i + n] * w) / (1 + (f / c) ** 4) ** .75, n)
    return o[h:h + len(x)]


def note(k, timbre):
    f = 440 * 2 ** ((ROOT + SCALE[k] - 69) / 12)
    n = int(DUR * SR)
    t = np.arange(n) / SR
    out = np.zeros((n, 2))
    rng = np.random.default_rng(100 * timbre + k)
    if timbre == 0:                                        # синт: два імпульсні генератори, ширина дихає, трохи розлад
        for c in (0, 1):
            s = np.zeros(n)
            for det, ph in ((-.045, .1 + .4 * c), (.045, .6 - .3 * c)):
                g = f * 2 ** (det / 12)
                wid = .32 + .16 * np.sin(2 * np.pi * (.55 + .07 * c) * t + ph * 6)
                for m in range(1, int(min(40, 9000 / g)) + 1):
                    s += np.sin(np.pi * m * wid) / m * np.cos(2 * np.pi * m * g * t + ph * m) * .5
            s += .5 * np.sin(2 * np.pi * f * t)
            env = np.minimum(1, t / .006) * np.exp(-t / (1.15 - .02 * k))
            out[:, c] = low(s * env, 260 + 3600 * np.exp(-t / .24) + f * 1.5)
    elif timbre == 1:                                      # арфа: гармоніки струни, що гаснуть тим швидше, чим вони вищі
        for m in range(1, int(min(30, 11000 / f)) + 1):
            a = np.sin(np.pi * m * .21) / m ** 1.35
            fm = f * m * np.sqrt(1 + .00012 * m * m)
            e = np.exp(-t * (1.15 + .30 * m + f / 900))
            for c in (0, 1):
                out[:, c] += a * e * np.sin(2 * np.pi * fm * (1 + (.0004 if c else -.0004)) * t)
        out *= np.minimum(1, t / .0025)[:, None]
        out += (rng.normal(size=(n, 2)) * np.exp(-t / .006)[:, None]) * .02
    else:                                                  # дзвін: частотна модуляція, скляний початок
        for c in (0, 1):
            m = np.sin(2 * np.pi * f * 3.5 * t) * 1.5 * np.exp(-t / .20) + np.sin(2 * np.pi * f * 2.001 * t) * .55 * np.exp(-t / .8)
            out[:, c] = np.sin(2 * np.pi * f * 2 * (1 + (.0006 if c else -.0006)) * t + m) * np.exp(-t / 1.0) + .35 * np.sin(2 * np.pi * f * t) * np.exp(-t / 1.3)
        out *= np.minimum(1, t / .003)[:, None]
    out /= np.sqrt((out[:SR // 2] ** 2).mean()) + 1e-9
    return out * (.105 if k > 5 else .125)                 # низькі чутно слабше


def hall():
    """Луна гір: рідкі відбиття, потім м'який хвіст."""
    rng = np.random.default_rng(7)
    n = int(2.4 * SR)
    t = np.arange(n) / SR
    ir = rng.normal(size=(n, 2)) * (np.exp(-t / .62) * np.minimum(1, t / .05))[:, None]
    F = np.fft.rfftfreq(n, 1 / SR)
    ir = np.fft.irfft(np.fft.rfft(ir, axis=0) * (1 / (1 + (F / 2600) ** 2) * (F / 250) ** 2 / (1 + (F / 250) ** 2))[:, None], n, axis=0)
    ir /= np.sqrt((ir ** 2).sum(0))
    for d, g, c in ((.113, .5, 0), (.171, .45, 1), (.262, .34, 0), (.347, .28, 1)):
        ir[int(d * SR), c] += g
    return ir


def bank():
    try:
        b = np.load(CACHE, mmap_mode="r")
        if b.shape == (3, len(SCALE), int(DUR * SR), 2) and b[0, 0, -1, 0] == VER:
            return b
    except Exception:
        pass
    ir = hall()
    n = int(DUR * SR)
    N = 2 * n
    H = np.fft.rfft(ir, N, axis=0)
    b = np.zeros((3, len(SCALE), n, 2), np.int16)
    fade = np.ones(n)
    q = int(.5 * SR)
    fade[-q:] = (np.cos(np.linspace(0, np.pi, q)) + 1) / 2
    for a in range(3):
        for k in range(len(SCALE)):
            d = note(k, a)
            x = (d + .42 * np.fft.irfft(np.fft.rfft(d, N, axis=0) * H, N, axis=0)[:n]) * fade[:, None]
            b[a, k] = (np.clip(x * min(1, .8 / abs(x).max()), -1, 1) * 32767).astype(np.int16)
    b[0, 0, -1, 0] = VER
    np.save(CACHE + ".tmp.npy", b)
    os.replace(CACHE + ".tmp.npy", CACHE)
    return b


def main():
    b = bank()
    if "--build" in sys.argv:
        return
    try:
        cfg = json.load(open(HOME + "/.config/wallpapers_QS/sounds/config.json"))
    except Exception:
        cfg = {}
    vol = float(cfg.get("volume", .7)) if cfg.get("enabled", True) else 0
    B = 256
    pw = subprocess.Popen(["pw-cat", "-p", "--raw", "--format", "s16", "--rate", str(SR), "--channels", "2", "--latency", "12ms", "-"], stdin=subprocess.PIPE, stderr=subprocess.DEVNULL)
    try:
        fcntl.fcntl(pw.stdin, 1031, 4096)                  # F_SETPIPE_SZ: короткий буфер — нота звучить одразу
    except OSError:
        pass
    voices = []
    fd = sys.stdin.fileno()
    os.set_blocking(fd, False)
    rest = b""
    silent = np.zeros((B, 2), np.int16).tobytes()
    while True:
        if select.select([fd], [], [], 0)[0]:
            d = os.read(fd, 4096)
            if not d:
                break
            rest += d
            *ls, rest = rest.split(b"\n")
            for ln in ls:
                try:
                    k, v, p, a = ln.split()
                    k, v, p, a = int(k), float(v), float(p), int(a)
                    voices.append([b[a % 3, max(0, min(len(SCALE) - 1, k))], 0, vol * v * np.array([1 - max(0, p) * .7, 1 + min(0, p) * .7], np.float32)])
                except ValueError:
                    pass
            for o in voices[:-20]:                         # забагато голосів — найстаріші швидко гаснуть
                o[1] = max(o[1], int((DUR - .5) * SR))
        if voices:
            m = np.zeros((B, 2), np.float32)
            for o in voices:
                s = o[0][o[1]:o[1] + B]
                m[:len(s)] += s * o[2]
                o[1] += B
            voices = [o for o in voices if o[1] < DUR * SR - 1]
            m /= 32768
            out = (np.tanh(m * 1.05) * 32767).astype(np.int16).tobytes()      # м'який обмежувач: акорди не хриплять
        else:
            out = silent
        try:
            pw.stdin.write(out)
            pw.stdin.flush()
        except (BrokenPipeError, OSError):
            break
    pw.terminate()


if __name__ == "__main__":
    try:
        main()
    except KeyboardInterrupt:
        pass
