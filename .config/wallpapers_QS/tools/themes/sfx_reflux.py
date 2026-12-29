#!/usr/bin/env python3
"""Оригінальні звуки теми «Drunken Goddess Reflux» — нарізка з офіційних трейлерів гри (сторінка гри в Steam).

Звук належить авторам гри, тож у репозиторії лише цей скрипт: він сам завантажує доріжки трейлерів (без відео;
третій і релізний — з каналу видавця Alliance Arts, через yt-dlp) і ріже їх у sounds/original/reflux/.
name-2.ogg, name-3.ogg… — варіанти: tools/sfx щоразу бере випадковий. tools/sfx бере звук звідти; нема — грає синтезований із sounds/reflux/.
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
T3, T4 = "TZVtYPI2Kwg", "ObeBlUXIzqM"      # третій і релізний: Femme говорить на тихій музиці
SR = 48000


def fetch(tmp):
    u = f"https://store.steampowered.com/api/appdetails?appids={APP}&l=english"
    d = json.load(urllib.request.urlopen(u, timeout=20))[str(APP)]["data"]
    for m in d["movies"]:
        if m["id"] in (T1, T2):
            subprocess.run(["ffmpeg", "-v", "error", "-y", "-i", m["hls_h264"], "-map", "0:a:0", "-vn", "-ac", "2", "-ar", str(SR), f"{tmp}/{m['id']}.wav"], check=True, timeout=120)
    for i in (T3, T4):
        subprocess.run(["yt-dlp", "-q", "-f", "bestaudio", "-o", f"{tmp}/{i}.src", "https://www.youtube.com/watch?v=" + i], check=True, timeout=120)
        subprocess.run(["ffmpeg", "-v", "error", "-y", "-i", f"{tmp}/{i}.src", "-ac", "2", "-ar", str(SR), f"{tmp}/{i}.wav"], check=True, timeout=120)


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


def say(x, a, b):
    """Репліка: краї самі знаходять найближчу тишу між словами, гул музики зрізано."""
    y = sg.sosfiltfilt(sg.butter(4, [260, 5000], "bp", fs=SR, output="sos"), x.mean(1)[int((a - .3) * SR):int((b + .4) * SR)])
    w = int(.02 * SR)
    e = np.sqrt(np.convolve(y ** 2, np.ones(w) / w, "same"))
    q = lambda c, r: (c - r + np.argmin(e[int((.3 + c - a - r) * SR):int((.3 + c - a + r) * SR)]) / SR)
    a, b = q(a, .12), q(b, .16)
    return room(cut(x, a, b, hp=230, fi=.012, fo=.07), .13, .6)


def bend(s, a, b):
    """Висота їде від a до b півтонів — ковток, підкинута монета."""
    k = 2 ** (np.linspace(a, b, len(s)) / 12)
    p = np.cumsum(k)
    p = p[p < len(s) - 1]
    return np.stack([np.interp(p, np.arange(len(s)), s[:, c]) for c in (0, 1)], 1)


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
        a, b, c, d = (load(src, i) for i in (T1, T2, T3, T4))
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
    # ── репліки Femme (переклад — у коментарях) ──
    V = {
        "unlock-2": (c, .68, 1.95),            # «Я така щаслива!»
        "unlock-3": (c, 2.55, 3.85),           # «Darling»
        "welcome-2": (c, 4.38, 6.62),          # «Я чекала на тебе…»
        "lock-2": (c, 82.05, 83.60),           # «Скоро побачимось»
        "cheers": (c, 26.40, 28.30),           # «Вип'ємо!»
        "femme": (c, 49.93, 50.75),            # сміється
        "femme-2": (c, 18.05, 18.55),          # «Хе-хе»
        "femme-3": (c, 33.32, 33.70),          # вигук
        "femme-4": (c, 24.25, 25.45),          # «Тобто…»
        "win": (c, 47.0, 48.20),               # «Я так тебе люблю!»
        "win-2": (c, .68, 1.95),
        "win-3": (d, 75.05, 76.75),            # «Я дам тобі все пекло…»
        "lose": (c, 59.15, 60.60),             # «Пий або помри»
        "lose-2": (c, 72.85, 74.05),           # «…правда ж?»
        "card": (c, 54.25, 56.35),             # «…щоб ти не нудьгував»
        "card-2": (c, 40.75, 43.45),           # «Ти вже щось задумав?»
        "card-3": (c, 61.55, 63.55),           # «Люди народжуються двічі»
        "error-2": (c, 33.32, 33.70),
        "error-3": (c, 72.85, 74.05),
    }
    for n, (x, t0, t1) in V.items():
        save(n, say(x, t0, t1), -5, -20)
    # ── предмети: удари й стаккато трейлерів, у кожної дії свої ──
    st = [cut(b, 4.30 + .108 * i, 4.30 + .108 * i + .104, hp=150, fi=.001, fo=.03) for i in range(8)]      # вісім нот перед вступом
    one = [cut(b, t, t + n, hp=70, fi=.002, fo=.05) for t, n in ((29.98, .24), (31.0, .26), (32.0, .24), (41.52, .22))]      # поодинокі удари, за якими тиша
    for i, n in enumerate((0, 3, 5, 7, 10)):
        save("tab" + (f"-{i + 1}" if i else ""), room(pitch(hit[2], n - 5), .20, .4), -12, -27)
    for i, (u, v) in enumerate(((0, -9), (3, -7), (-2, -12), (5, -5))):                                     # ковток: нота з'їжджає вниз, келих стукає об стійку
        save("drink" + (f"-{i + 1}" if i else ""), room(mix((0, .8, bend(st[i], u, v)), (.10, .7, bend(st[i + 1], u - 2, v - 3)), (.30, .8, one[i])), .22, .5), -8, -23)
    save("pour", room(mix(*[(.062 * i, .4 + .08 * i, pitch(st[i], i - 3)) for i in range(8)]), .24, .5), -10, -25)
    save("pour-2", room(mix(*[(.055 * i, .4 + .08 * i, pitch(st[7 - i], 5 - i)) for i in range(8)]), .24, .5), -10, -25)
    save("flip", room(mix(*[(.050 * i, .9 - .05 * i, bend(pitch(st[i % 8], 12 + (i % 2) * 3), 0, 4)[:int(.07 * SR)]) for i in range(12)]), .26, .5), -11, -26)     # монета крутиться
    save("coin-win", room(mix(*[(.075 * i, .9, pitch(hit[2], n)) for i, n in enumerate((0, 4, 7, 12))]), .28), -8, -23)
    save("coin-lose", room(mix((0, .9, pitch(hit[2], -3)), (.13, .9, bend(pitch(hit[1], -6), 0, -10))), .24), -8, -23)
    save("slosh", room(cut(b, 19.2, 19.75, hp=120, lp=2600, fi=.06, fo=.2), .3), -12, -26)                   # хвиля з паузи трейлера
    save("slosh-2", room(bend(cut(b, 19.2, 19.75, hp=120, lp=2600, fi=.06, fo=.2), -2, 5), .3), -12, -26)
    save("timer-on", room(mix((0, .8, hit[0]), (.15, .9, pitch(hit[0], 7))), .26), -10, -24)
    save("timer-off", room(mix((0, .9, pitch(hit[0], 7)), (.15, .8, hit[0])), .26), -10, -24)
    for i, k in enumerate((0, 3)):                                                                             # сповіщення: інші ноти того самого інструмента
        save(f"notify-{i + 2}", room(mix((0, 1, pitch(hit[k], 5 + 2 * i)), (.108, .9, pitch(hit[k], 0)), (.216, .7, pitch(hit[k], 7))), .3), -7, -21)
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
