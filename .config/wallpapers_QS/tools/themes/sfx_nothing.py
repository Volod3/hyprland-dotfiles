#!/usr/bin/env python3
"""Оригінальні звуки теми «Nothing» — справжні файли з Nothing OS 1.5 (Phone (1)).

Звуки належать Nothing, тож у репозиторії лише цей скрипт: він бере їх з архіву системних звуків телефонів
(https://3.onj.me/phonetones/) і складає в sounds/original/nothing/. tools/sfx грає їх замість синтезованих.
Поруч пише світло Glyph (glyph.json): п'ять зон блимають за тим, що справді звучить.
Потрібні ffmpeg, numpy, scipy.      sfx_nothing.py [тека з уже завантаженими alarms/ notifications/ ringtones/ ui/]
"""
import json
import os
import subprocess
import sys
import tempfile
import urllib.parse
import urllib.request

import numpy as np
import scipy.signal as sg

OUT = os.path.expanduser("~/.config/wallpapers_QS/sounds/original/nothing")
URL = "https://3.onj.me/phonetones/unzipped/Nothing/Nothing-OS-1.5/"
SR = 48000
# подія: (файл, початок, кінець, гучність дБ) — середня гучність найгучніших 0.1 с
N, U, A, R = "notifications/", "ui/", "alarms/", "ringtones/"
EV = {
    "notify": (N + "01_oi!", 0, 9, -24), "error": (U + "NFCFailure", 0, 9, -23), "critical": (U + "LowBattery", 0, 9, -21),
    "lock": (U + "Lock", 0, 9, -24), "unlock": (U + "Trusted", 0, 9, -24), "screenshot": (U + "screenshot", 0, 9, -24),
    "plug": (U + "ChargingStarted", 0, 9, -23), "unplug": (U + "ChargingReverse", 0, 9, -23), "usb-in": (U + "Dock", 0, 9, -23), "usb-out": (U + "Undock", 0, 9, -23),
    "game-on": (U + "NFCSuccess", 0, 9, -23), "game-off": (N + "13_why", 0, 9, -25), "theme": (N + "02_bulb_one", 0, 9, -24), "welcome": (N + "03_bulb_two", 0, 9, -24),
    "intro": (R + "01_pneumatic", 0, 12.1, -20),
    # іграшки Glyph Matrix: у кожної дії свій звук
    "tap": (U + "KeypressStandard", 0, 9, -30), "tap-2": (U + "KeypressReturn", 0, 9, -30), "tap-3": (U + "KeypressSpacebar", 0, 9, -30),
    "toy": (U + "NFCInitiated", 0, 9, -27), "toy2": (U + "NFCTransferComplete", 0, 9, -27),
    "rec": (U + "VideoRecord", 0, 9, -26), "stop": (U + "VideoStop", 0, 9, -26), "set": (N + "05_volley", 0, 9, -27), "done": (N + "04_guiro", 0, 9, -24),
    "spin": (N + "06_squiggle", 0, 9, -27), "land": (N + "05_volley", 0, 9, -25), "shake": (N + "12_gargle", 0, 9, -27), "answer": (N + "19_woo", 0, 9, -25), "answer-2": (N + "20_yeh", 0, 9, -25),
    "answer-3": (N + "10_nope", 0, 9, -25), "roll": (N + "15_skim", 0, 9, -26), "dice": (N + "16_pep", 0, 9, -26), "hand": (N + "17_fox", 0, 9, -26), "hand-2": (N + "14_cough", 0, 9, -26),
    "eat": (N + "08_gamma", 0, 9, -27), "eat-2": (U + "InCallNotification", 0, 9, -29), "dead": (N + "10_nope", 0, 9, -24), "life": (N + "18_simmer", 0, 9, -27), "wipe": (N + "11_zip", 0, 9, -27), "born": (N + "09_beak", 0, 9, -27),
}


def load(src, name):
    p = os.path.join(src, name + ".ogg")
    if not os.path.exists(p):
        os.makedirs(os.path.dirname(p), exist_ok=True)
        with urllib.request.urlopen(URL + urllib.parse.quote(name) + ".ogg", timeout=30) as r, open(p, "wb") as f:
            f.write(r.read())
    raw = subprocess.run(["ffmpeg", "-v", "error", "-i", p, "-map", "0:a:0", "-ac", "2", "-ar", str(SR), "-f", "f32le", "-"], capture_output=True, check=True).stdout
    return np.frombuffer(raw, np.float32).reshape(-1, 2).astype(float)


def level(x, db):
    w = min(int(.1 * SR), len(x))
    e = np.convolve((x ** 2).mean(1), np.ones(w) / w, "valid").max()
    x = x * 10 ** (db / 20) / np.sqrt(e + 1e-12)
    return x * min(1, .8 / abs(x).max())


def save(name, x):
    p = f"{OUT}/{name}.ogg"
    os.makedirs(os.path.dirname(p), exist_ok=True)
    subprocess.run(["ffmpeg", "-v", "error", "-y", "-f", "f32le", "-ar", str(SR), "-ac", "2", "-i", "-", "-map_metadata", "-1", "-c:a", "libvorbis", "-q:a", "7", p], input=x.astype("<f4").tobytes(), check=True)


def lights(x):
    """30 кадрів на секунду, 5 зон: низ → верх спектра."""
    n = SR // 30
    k = -(-len(x) // n)
    m = np.pad(x.mean(1), (0, k * n - len(x) + n))
    f = np.fft.rfftfreq(2 * n, 1 / SR)
    m = np.pad(m, (0, n))
    s = np.array([abs(np.fft.rfft(m[i * n:i * n + 2 * n] * np.hanning(2 * n))) for i in range(k)])
    e = [80, 400, 1100, 2600, 5000, 14000]
    z = np.stack([np.sqrt((s[:, (f >= e[i]) & (f < e[i + 1])] ** 2).sum(1)) for i in range(5)], 1)
    z = z / (z.max(0) * .6 + z.max() * .4 + 1e-9)
    v = np.clip(z ** .6 * 115 - 8, 0, 100).round().astype(int).tolist()
    return v + [[0] * 5]


def main():
    with tempfile.TemporaryDirectory() as tmp:
        src = sys.argv[1] if len(sys.argv) > 1 else tmp
        glow = {}
        for ev, (f, a, b, db) in EV.items():
            x = load(src, f)
            if ev == "intro":
                x = np.vstack([x] * 3)                        # рингтон, з яким телефон продають: він і сам грає по колу
            x = x[int(a * SR):int(b * SR)]
            nz = np.where(abs(x).max(1) > 2e-3)[0]
            x = x[max(0, nz[0] - 48):nz[-1] + 480]
            if ev == "intro":
                n = int(1.6 * SR)
                x = x[:int(12.1 * SR)].copy()
                x[-n:] *= (np.cos(np.linspace(0, np.pi, n))[:, None] + 1) / 2
            elif ev == "critical":                          # двічі: щоб точно помітити
                x = np.vstack([x, np.zeros((int(.16 * SR), 2)), x])
            x = level(x, db)
            save(ev, x)
            glow[ev] = lights(x)
        # гучність: фірмовий «біп» телефона, 21 сходинка
        x = load(src, U + "InCallNotification")
        nz = np.where(abs(x).max(1) > 2e-3)[0]
        x = x[nz[0]:nz[-1] + 1]
        x[-240:] *= np.linspace(1, 0, 240)[:, None]
        for i in range(21):
            k = 2 ** ((i - 20) * 1.2 / 12)
            y = sg.resample(x, int(len(x) / k))
            save(f"volume/{i}", level(y[:int(.16 * SR)], -31 + i * .15))
        json.dump(glow, open(OUT + "/glyph.json", "w"), separators=(",", ":"))
    print("звуки Nothing:", OUT, len(EV) + 21)


if __name__ == "__main__":
    main()
