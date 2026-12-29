#!/usr/bin/env python3
"""Оригінальні звуки теми «Drunken Goddess Reflux» — нарізка з офіційних трейлерів гри (сторінка гри в Steam).

Звук належить авторам гри, тож у репозиторії лише цей скрипт: він сам завантажує доріжки трейлерів (без відео)
і ріже їх у sounds/original/reflux/. tools/sfx бере звук звідти; нема — грає синтезований із sounds/reflux/.
Потрібні ffmpeg, numpy, scipy.      sfx_reflux.py [тека з уже завантаженими <id>.wav]
"""
import json
import os
import subprocess
import sys
import tempfile
import urllib.request

import numpy as np
import scipy.io.wavfile as wavfile
import scipy.signal as sg

QS = os.path.expanduser("~/.config/wallpapers_QS")
OUT = os.path.join(QS, "sounds/original/reflux")
APP = 4150720
T1, T2 = 257326375, 257475337            # перший і другий трейлери
SR = 48000


def fetch(tmp):
    u = f"https://store.steampowered.com/api/appdetails?appids={APP}&l=english"
    d = json.load(urllib.request.urlopen(u, timeout=20))[str(APP)]["data"]
    for m in d["movies"]:
        if m["id"] in (T1, T2):
            subprocess.run(["ffmpeg", "-v", "error", "-y", "-i", m["hls_h264"], "-map", "0:a:0", "-vn", "-ac", "2", "-ar", str(SR), f"{tmp}/{m['id']}.wav"], check=True, timeout=120)


def load(tmp, i):
    sr, x = wavfile.read(f"{tmp}/{i}.wav")
    assert sr == SR
    return x.astype(np.float64) / 32768


def cut(x, a, b, hp=0, lp=0, fi=.004, fo=.06):
    """Уривок a…b секунд; hp прибирає гул під голосом; краї м'які — без клацань."""
    s = x[int(a * SR):int(b * SR)].copy()
    if hp:
        s = sg.sosfiltfilt(sg.butter(4, hp, "hp", fs=SR, output="sos"), s, axis=0)
    if lp:
        s = sg.sosfiltfilt(sg.butter(3, lp, "lp", fs=SR, output="sos"), s, axis=0)
    n, m = int(fi * SR), int(fo * SR)
    s[:n] *= np.linspace(0, 1, n)[:, None] ** .5
    s[-m:] *= (np.cos(np.linspace(0, np.pi, m))[:, None] + 1) / 2
    return s


def room(s, wet=.22, t=.7):
    """Коротке приміщення: обрізаний хвіст не обривається, а тане."""
    rng = np.random.default_rng(5)
    n = int(t * SR)
    ir = rng.normal(size=(n, 2)) * np.exp(-np.linspace(0, 6.5, n))[:, None]
    ir = sg.sosfiltfilt(sg.butter(2, [350, 6500], "bp", fs=SR, output="sos"), ir, axis=0)
    ir /= np.sqrt((ir ** 2).sum(0))
    p = np.vstack([s, np.zeros((n, 2))])
    w = np.stack([sg.fftconvolve(p[:, c], ir[:, c])[:len(p)] for c in (0, 1)], 1)
    return p + wet * w


def mix(*parts):
    """(секунда, гучність, звук), …"""
    n = max(int(t * SR) + len(s) for t, _, s in parts)
    o = np.zeros((n, 2))
    for t, g, s in parts:
        i = int(t * SR)
        o[i:i + len(s)] += g * s
    return o


def pitch(s, semi):
    k = 2 ** (semi / 12)
    n = int(len(s) / k)
    return np.stack([np.interp(np.arange(n) * k, np.arange(len(s)), s[:, c]) for c in (0, 1)], 1)


def save(name, s, peak, rms=-19.):
    """Однакова гучність подій: середня — rms (за найгучнішими 0.4 с), пік не вище за peak."""
    e = np.convolve((s ** 2).mean(1), np.ones(int(.4 * SR)) / int(.4 * SR), "valid") if len(s) > .4 * SR else np.array([(s ** 2).mean()])
    g = min(10 ** (rms / 20) / np.sqrt(e.max() + 1e-12), 10 ** (peak / 20) / abs(s).max())
    s = s * g
    p = f"{OUT}/{name}.ogg"
    os.makedirs(os.path.dirname(p), exist_ok=True)
    raw = (np.clip(s, -1, 1) * 32767).astype("<i2").tobytes()
    subprocess.run(["ffmpeg", "-v", "error", "-y", "-f", "s16le", "-ar", str(SR), "-ac", "2", "-i", "-", "-c:a", "libvorbis", "-q:a", "6", p], input=raw, check=True)


def main():
    with tempfile.TemporaryDirectory() as tmp:
        src = sys.argv[1] if len(sys.argv) > 1 else tmp
        if src == tmp:
            fetch(tmp)
        a, b = load(src, T1), load(src, T2)
    # матеріал: чисті місця трейлерів, де музика мовчить
    hit = [cut(b, 66.205 + .108 * i, 66.205 + .108 * i + .104, hp=150, fi=.001, fo=.03) for i in range(4)]        # стаккато перед приспівом
    darling = cut(b, .05, 1.10, hp=190, fo=.12)                  # «Darling…»
    come = cut(b, 1.74, 2.58, hp=170, fo=.10)                    # «Come on…»
    death = cut(b, 3.38, 4.26, hp=170, fo=.05)                   # «…little death?»
    laugh = cut(a, .03, 1.24, hp=170, fo=.10)                    # сміх на порозі бару
    phrase = cut(b, 19.42, 20.86, hp=120, fi=.02, fo=.12)        # клавіші й голос у темряві
    siren = cut(a, 64.55, 67.5, hp=420, fi=.2, fo=1.0)          # швидка
    drowsy = cut(a, 70.60, 73.62, hp=130, fi=.02, fo=.10)        # Femme засинає на стійці, плівка зупиняється
    finale = cut(a, 73.72, 75.12, hp=60, fi=.003, fo=.12)        # кінцівка першого трейлера

    save("notify", room(mix((0, 1, hit[0]), (.108, .9, hit[1])), .3), -7, -21)
    save("unlock", room(darling, .16), -5)
    save("lock", room(come, .16), -6, -20)
    save("error", room(death, .14), -5)
    save("critical", room(siren, .10), -5, -20)
    save("theme", room(finale, .12), -4, -18)
    save("game-on", room(laugh, .12), -4)
    save("game-off", drowsy, -5, -20)
    save("screenshot", room(hit[2], .30, .5), -7, -22)
    save("welcome", room(phrase, .18), -5)
    save("toy", room(mix((0, 1, hit[1]), (.108, .8, hit[2])), .26), -9, -23)
    save("toy2", room(mix(*[(.108 * i, .9, hit[i]) for i in range(4)]), .26), -7, -21)
    save("darling", room(darling, .16), -5)
    save("laugh", room(laugh, .12), -5)
    # гучність: одна нота трейлера, піднята сходинками мінорної пентатоніки
    sc = [0, 3, 5, 7, 10]
    for i in range(21):
        save(f"volume/{i}", room(pitch(hit[1], sc[i % 5] + 12 * (i // 5) - 17), .24, .45), -10, -25 + i * .12)
    # фільм після входу (12 с): тиша з голосом → стаккато → тема
    film = mix((0, .9, cut(b, 0, 3.62, fi=.05, fo=.05)), (3.62, 1, cut(b, 3.80, 12.32, fi=.01, fo=2.2)))
    save("intro", film, -3, -17)
    print("звуки гри:", OUT, len(os.listdir(OUT)))


if __name__ == "__main__":
    main()
