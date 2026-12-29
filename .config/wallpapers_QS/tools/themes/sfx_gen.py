#!/usr/bin/env python3
"""Звуки інтерфейсу під кожну тему — короткі, синтезуються з нуля (numpy/scipy).

  ~/.local/share/parallax-venv/bin/python sfx_gen.py      → ~/.config/wallpapers_QS/sounds/<тема>/<подія>.ogg

Характер теми (одна «фірмова» барва на тему, 1–3 ноти на подію, мало ревербу):
  sky        — «краплі»: синус, що підскакує вгору на старті, як крапля у воду
  neon       — FM-«блип»: чистий цифровий тон, коротке відлуння
  mountains  — теплий аналоговий PWM-синт (у дусі Aphex Twin «Pulsewidth»): два розстроєні генератори,
               «плівкове» плавання висоти, фільтр, що відкривається на атаці
  synthwave  — «чіп»: квадрат 80-х з падінням висоти
  aurora     — чистий теплий тон без шуму й писку: мʼякий хорус + октава внизу
  nothing    — «гліфи»: сухі короткі імпульси й тихі клацання, як світлові смужки телефона

Подія «theme» — мелодія-підпис теми на 2–3 секунди (MOTIF): грає, коли вмикаєш тему.
Усе стерео; гучність вирівняна між темами на слух (середня, а не пікова).

Звуки підключення флешки / зарядки беруться з KDE Plasma (тема Ocean), див. tools/sfx.
"""
import os, subprocess
import numpy as np
from scipy.signal import lfilter, fftconvolve, butter

SR = 48000
OUT = os.path.expanduser("~/.config/wallpapers_QS/sounds")
rng = np.random.default_rng(11)


def midi(n):
    return 440.0 * 2 ** ((n - 69) / 12)


def tt(d):
    return np.arange(int(SR * d)) / SR


def env(n, a=0.003, d=0.15, rel=0.02):
    t = np.arange(n) / SR
    e = np.minimum(1, t / max(a, 1e-4)) * np.exp(-np.maximum(0, t - a) / max(d, 1e-4))
    r = min(n, int(SR * rel))
    if r:
        e[-r:] *= np.linspace(1, 0, r)
    return e


def lp(x, cut):
    b, a = butter(2, min(cut, SR * 0.45) / (SR / 2))
    return lfilter(b, a, x)


def hp(x, cut):
    b, a = butter(2, cut / (SR / 2), "high")
    return lfilter(b, a, x)


def st(x):
    """моно → стерео"""
    return x if x.ndim == 2 else np.stack([x, x], 1)


def pan(x, p):
    """p −1…1, рівна потужність"""
    a = (p + 1) * np.pi / 4
    return st(x) * np.array([np.cos(a), np.sin(a)]) * 1.414


_IR = {}


def room(x, size=0.6, mix=0.15, bright=5200, pre=0.012):
    """простір: ранні відбиття + хвіст, що темнішає; лівий і правий незалежні — звук «навколо», а не в точці"""
    x = st(x)
    key = (size, bright)
    if key not in _IR:
        r = np.random.default_rng(5)
        n = int(SR * size * 1.25)
        t = np.arange(n) / SR
        ir = np.zeros((n, 2))
        for c in range(2):
            w = r.standard_normal(n)
            lo, hi = lp(w, bright * 0.28), hp(lp(w, bright), bright * 0.28)
            ir[:, c] = lo * np.exp(-6.9 * t / size) + 0.8 * hi * np.exp(-6.9 * t / (size * 0.5))
            ir[:, c] *= np.minimum(1, t / 0.018)                       # м'який початок — без «тріску»
            for _ in range(7):                                        # ранні відбиття
                d = int(SR * r.uniform(0.006, 0.045))
                if d < n:
                    ir[d, c] += r.uniform(0.6, 1.6) * r.choice([-1, 1])
        ir = hp(ir.T, 180).T
        _IR[key] = ir / np.sqrt(np.sum(ir ** 2, 0))
    ir, p = _IR[key], int(SR * pre)
    wet = np.stack([fftconvolve(x[:, c], ir[:, c]) for c in range(2)], 1)
    out = np.zeros((len(wet) + p, 2))
    out[:len(x)] += x * (1 - mix * 0.5)
    out[p:] += wet * mix
    return out


def slap(x, delay=0.085, g=0.28, taps=3):
    """пінг-понг: відлуння по черзі ліворуч і праворуч, щоразу темніше"""
    x = st(x)
    d = int(SR * delay)
    y = np.concatenate([x, np.zeros((d * taps, 2))])
    e = x.mean(1)
    for k in range(1, taps + 1):
        e = lp(e, 4200 / k)
        y[d * k:d * k + len(e)] += pan(e * g ** k, -0.8 if k % 2 else 0.8)
    return y


# ---------- барви ----------
def v_drop(f, dur, v):                       # sky: крапля — висота підскакує вгору на старті
    t = tt(dur)
    fr = f * (0.72 + 0.28 * (1 - np.exp(-t / 0.012)))
    ph = 2 * np.pi * np.cumsum(fr) / SR
    s = np.sin(ph) + 0.12 * np.sin(2 * ph)
    return s * env(len(t), 0.002, dur * 0.28) * v


def v_fm(f, dur, v):                         # neon: FM-блип
    t = tt(dur)
    idx = 2.2 * np.exp(-t / 0.03)
    s = np.sin(2 * np.pi * f * t + idx * np.sin(2 * np.pi * f * 2 * t))
    return s * env(len(t), 0.001, dur * 0.22) * v * 0.9


def _saw(ph, K):
    return sum(np.sin(k * ph) / k for k in range(1, K + 1))


def v_pwm(f, dur, v):                        # mountains: теплий аналоговий PWM-синт у дусі Aphex Twin «Pulsewidth»
    t = tt(dur)
    K = max(4, min(24, int(7000 / f)))
    wob = 1 + 0.0025 * np.sin(2 * np.pi * 0.7 * t + 1.3)                # «плівка» — ледь пливе висота
    out = np.zeros_like(t)
    for det, lfo_hz, phase0 in ((0.9977, 3.1, 0.0), (1.0023, 4.3, 1.7)):  # два трохи розстроєні генератори
        ph = 2 * np.pi * np.cumsum(f * det * wob) / SR
        duty = 0.5 + 0.32 * np.sin(2 * np.pi * lfo_hz * t + phase0)        # широтно-імпульсна модуляція
        out += _saw(ph, K) - _saw(ph + 2 * np.pi * duty, K)
    out /= 2.5
    # фільтр «відкривається» на атаці й закривається — мʼякий аналоговий тембр
    lo = lp(out, 900); hi = lp(out, 3600)
    fe = np.exp(-t / max(0.03, dur * 0.25))
    out = lo * (1 - fe) + hi * fe
    out = np.tanh(out * 1.6) / np.tanh(1.6)                               # легка «лампова» сатурація
    a = 0.006
    return out * env(len(t), a, dur * 0.45, 0.03) * v


def v_aura(f, dur, v):                       # aurora: чистий теплий тон без шуму — мʼякий дзвін-пед
    t = tt(dur)
    a = min(0.025, dur * 0.2)
    s = np.sin(2 * np.pi * f * t) + np.sin(2 * np.pi * f * 1.0035 * t)   # мʼякий хорус
    s += 0.35 * np.sin(2 * np.pi * f * 0.5 * t)                         # тепла октава внизу
    s += 0.10 * np.sin(2 * np.pi * f * 2 * t) * env(len(t), 0.002, dur * 0.15, 0.01)
    return lp(s, 2400) * env(len(t), a, dur * 0.42, 0.03) * v * 0.45


def v_chip(f, dur, v):                       # synthwave: квадрат з падінням висоти
    t = tt(dur)
    fr = f * (1 + 0.06 * np.exp(-t / 0.02))
    ph = 2 * np.pi * np.cumsum(fr) / SR
    sq = sum(np.sin(k * ph) / k for k in (1, 3, 5, 7, 9))
    return lp(sq, 4200) * env(len(t), 0.002, dur * 0.25) * v * 0.6


def v_glyph(f, dur, v):                      # nothing: «гліф» — сухий імпульс із клацанням контакту
    t = tt(dur)
    g = np.minimum(1, t / 0.002) * np.minimum(1, np.maximum(0, dur * 0.7 - t) / 0.006)      # рівна «цеглинка», а не затухання
    s = np.sin(2 * np.pi * f * t) + 0.20 * np.sin(2 * np.pi * f * 3 * t) + 0.08 * np.sin(2 * np.pi * f * 5 * t)
    k = hp(rng.standard_normal(len(t)), 3000) * np.exp(-t / 0.0014) * 0.35
    return (s * g * 0.55 + k) * v


def v_bell(f, dur, v):                       # м'який дзвіночок-верх для мелодій
    t = tt(dur)
    s = np.sin(2 * np.pi * f * t + 0.9 * np.exp(-t / 0.06) * np.sin(2 * np.pi * f * 3.01 * t))
    return s * env(len(t), 0.002, dur * 0.3, 0.05) * v * 0.6


def pad(fs, dur, v, cut=1500, att=0.35, det=0.004):
    """широкий м'який акорд: по три розстроєні генератори на ноту, лівий і правий різні"""
    t = tt(dur)
    out = np.zeros((len(t), 2))
    r = np.random.default_rng(3)
    for f in fs:
        for c in range(2):
            for k in (-1, 0, 1):
                ph = 2 * np.pi * f * (1 + k * det + r.uniform(-1, 1) * 0.0008) * t + r.uniform(0, 6.28)
                out[:, c] += _saw(ph, max(3, min(14, int(4000 / f))))
    e = np.minimum(1, t / att) ** 1.5 * np.minimum(1, (dur - t) / (dur * 0.55)) ** 1.5
    lo, hi = lp(out.T, cut * 0.5).T, lp(out.T, cut * 1.6).T
    o = np.sin(np.pi * np.clip(t / dur, 0, 1))[:, None]               # фільтр повільно відкривається й закривається
    return (lo * (1 - o) + hi * o) * e[:, None] * v / (len(fs) * 3)


def sub(f, dur, v, drop=0.0):
    """низ; drop > 0 — удар із падінням висоти"""
    t = tt(dur)
    ph = 2 * np.pi * np.cumsum(f * (1 + drop * np.exp(-t / 0.035))) / SR
    return np.tanh(1.3 * np.sin(ph)) * env(len(t), 0.004, dur * 0.35, 0.05) * v


def tick(v=0.3, cut=5000, d=0.004):
    n = int(SR * 0.03)
    return hp(rng.standard_normal(n), cut) * np.exp(-np.arange(n) / SR / d) * v


def score(parts, tail=0.05):
    """[(старт с, звук, панорама)] → стерео"""
    n = max(int(SR * s) + len(x) for s, x, _ in parts) + int(SR * tail)
    out = np.zeros((n, 2))
    for s, x, p in parts:
        i = int(SR * s)
        out[i:i + len(x)] += pan(x, p) / 1.414 if p else st(x)
    return out


M = midi


def motif_nothing():                         # ритм світлових смужок: та-та-ті · та · тааа
    p, seq = [], [(0.00, 76, .10), (0.12, 76, .10), (0.24, 83, .10), (0.48, 81, .10), (0.60, 76, .10), (0.84, 88, .34)]
    for i, (s, n, d) in enumerate(seq):
        p += [(s, v_glyph(M(n), d, 0.9), -0.5 + i * 0.2), (s, v_glyph(M(n - 24), d, 0.55), 0)]
    p += [(s, tick(0.18), 0.6 if i % 2 else -0.6) for i, s in enumerate(np.arange(0, 1.2, 0.12))]
    p += [(1.30, v_glyph(M(64), 0.05, 0.5), 0.3), (1.38, v_glyph(M(52), 0.12, 0.6), 0)]
    return room(score(p), 0.35, 0.10)


def motif_sky():                             # краплі вгору сходами, під ними світлий акорд
    p = [(0.0, pad([M(55), M(62), M(66), M(71)], 2.6, 0.50, 1500, 0.5), 0), (0.0, sub(M(43), 1.6, 0.35), 0)]
    for i, n in enumerate((79, 83, 86, 90, 95)):
        p += [(0.10 + i * 0.13, v_drop(M(n), 0.55, 0.62 - i * 0.04), -0.6 + i * 0.3)]
    p += [(0.95, v_bell(M(91), 1.3, 0.34), 0.35), (1.13, v_bell(M(98), 1.2, 0.20), -0.4)]
    return room(score(p), 1.5, 0.34)


def motif_neon():                            # арпеджіо шістнадцятими + низький удар
    p = [(0.0, sub(M(33), 0.9, 0.95, 2.2), 0), (0.0, pad([M(57), M(60), M(64), M(67)], 1.9, 0.38, 2400, 0.03, 0.006), 0)]
    for i, n in enumerate((69, 76, 81, 84, 88, 84, 81, 93)):
        p += [(i * 0.095, v_fm(M(n), 0.30, 0.42 + (i % 4 == 0) * 0.14), 0.55 if i % 2 else -0.55)]
    p += [(i * 0.19 + 0.095, tick(0.10, 7000), 0.2) for i in range(4)]
    return room(slap(score(p), 0.1425, 0.42, 4), 0.8, 0.18)


def motif_mountains():                       # теплий аналог, що розкривається, і далекі зорі-дзвіночки
    p = [(0.0, pad([M(45), M(52), M(57), M(61)], 3.2, 0.75, 1100, 0.7, 0.005), 0), (0.0, sub(M(33), 2.2, 0.40), 0)]
    for s, n, v, q in ((0.15, 69, .55, -.3), (0.55, 73, .50, .3), (0.95, 76, .50, -.15), (1.45, 81, .55, .1)):
        p += [(s, v_pwm(M(n), 0.9, v * 0.62), q)]
    for s, n, q in ((0.75, 93, .7), (1.25, 97, -.7), (1.75, 100, .4), (1.95, 105, -.35)):
        p += [(s, v_bell(M(n), 1.0, 0.16), q)]
    return room(slap(score(p), 0.29, 0.30, 3), 2.2, 0.36, 4200)


def motif_synthwave():                       # барабан, широкий акорд і «захід сонця» вниз
    n = int(SR * 0.35)
    snare = lp(rng.standard_normal(n), 5000) * np.exp(-np.arange(n) / SR / 0.075) * 0.34
    p = [(0.0, sub(M(38), 0.55, 1.0, 3.0), 0), (0.36, snare, 0), (0.36, sub(M(45), 0.4, 0.55, 1.2), 0),
         (0.36, pad([M(50), M(57), M(62), M(65), M(69)], 1.9, 0.80, 2600, 0.02, 0.007), 0)]
    for i, k in enumerate((86, 81, 77, 81, 74, 77, 69, 74)):
        p += [(0.36 + i * 0.12, v_chip(M(k), 0.34, 0.34), 0.5 if i % 2 else -0.5)]
    return room(slap(score(p), 0.18, 0.34, 3), 1.2, 0.24)


def motif_aurora():                          # два акорди перетікають один в одний, зверху чистий голос
    p = [(0.0, pad([M(55), M(59), M(62), M(66)], 2.0, 0.60, 1000, 0.6), 0), (0.9, pad([M(57), M(62), M(66), M(69)], 2.3, 0.60, 1300, 0.7), 0)]
    for s, n, d, q in ((0.20, 74, 1.1, -.4), (0.75, 78, 1.1, .4), (1.25, 81, 1.2, -.2), (1.75, 86, 1.4, .2)):
        p += [(s, v_aura(M(n), d, 0.75), q)]
    return room(score(p), 2.6, 0.42, 3600)


#            барва      корінь  лад                         простір (розмір, мікс)  відлуння          мелодія-підпис
THEMES = {
    "nothing":   (v_glyph,  76, [0, 2, 5, 7, 9, 12, 14],   (0.22, 0.05), None,          motif_nothing),
    "sky":       (v_drop,   79, [0, 2, 4, 7, 9, 12, 14],   (0.80, 0.20), None,          motif_sky),
    "neon":      (v_fm,     81, [0, 3, 5, 7, 10, 12, 15],  (0.50, 0.12), (0.095, 0.30), motif_neon),
    "mountains": (v_pwm,    69, [0, 2, 4, 7, 9, 12, 14],   (1.10, 0.24), (0.19, 0.20),  motif_mountains),
    "synthwave": (v_chip,   74, [0, 3, 5, 7, 10, 12, 15],  (0.70, 0.16), (0.12, 0.26),  motif_synthwave),
    "aurora":    (v_aura,   67, [0, 2, 4, 6, 7, 11, 12],   (1.60, 0.28), None,          motif_aurora),
}

# подія → [(ступінь, октава, старт с, тривалість с, гучність)] — мінімум нот
EVENTS = {
    "volume":   [(2, 0, 0.00, 0.07, 1.0)],
    "notify":   [(2, 0, 0.00, 0.20, 0.8), (4, 0, 0.085, 0.42, 1.0)],
    "error":    [(1, -1, 0.00, 0.16, 1.0), (0, -1, 0.11, 0.32, 0.9)],
    "critical": [(1, -1, 0.00, 0.12, 1.0), (0, -1, 0.09, 0.18, 0.9), (1, -1, 0.34, 0.12, 1.0), (0, -1, 0.43, 0.30, 0.9)],
    "theme":    None,                                                 # мелодія-підпис
    "game-on":  [(0, -1, 0.00, 0.12, 0.85), (3, -1, 0.07, 0.12, 0.85), (4, -1, 0.14, 0.12, 0.9), (5, 0, 0.21, 0.45, 1.0)],
    "game-off": [(5, 0, 0.00, 0.12, 0.85), (3, -1, 0.08, 0.14, 0.8), (0, -1, 0.16, 0.38, 0.85)],
    "lock":     [(4, 0, 0.00, 0.12, 0.8), (2, 0, 0.07, 0.14, 0.75), (0, 0, 0.14, 0.38, 0.8)],
    "unlock":   [(0, 0, 0.00, 0.12, 0.75), (2, 0, 0.07, 0.14, 0.8), (4, 0, 0.14, 0.42, 0.9)],
    # запасні — якщо в системі немає звуків KDE (пакет ocean-sound-theme)
    "plug":     [(0, 0, 0.00, 0.14, 0.9), (4, 0, 0.07, 0.30, 1.0)],
    "unplug":   [(4, 0, 0.00, 0.14, 0.9), (0, 0, 0.07, 0.30, 0.9)],
    "usb-in":   [(2, 0, 0.00, 0.14, 0.9), (5, 0, 0.07, 0.30, 1.0)],
    "usb-out":  [(5, 0, 0.00, 0.14, 0.9), (2, 0, 0.07, 0.30, 0.9)],
}
LOUD = {"volume": 0.055, "error": 0.115, "critical": 0.13, "theme": 0.105, "screenshot": 0.10}     # середня гучність найгучніших 100 мс
PEAK = 0.72


def shutter(voice, f):
    """Знімок екрана: два клацання шторки (відкрилась — закрилась) і тихий тон теми зверху."""
    def snap(v, c):
        n = int(SR * 0.05)
        t = np.arange(n) / SR
        return (hp(rng.standard_normal(n), c) * np.exp(-t / 0.0045) + 0.5 * np.sin(2 * np.pi * 190 * t) * np.exp(-t / 0.010)) * v
    return score([(0.0, snap(0.55, 1800), -0.25), (0.072, snap(0.75, 1200), 0.25), (0.085, voice(f, 0.26, 0.30), 0)])


def level(x, name):
    """вирівняти гучність за найгучнішими 100 мс, але без перевантаження"""
    w = int(SR * 0.1)
    m = hp(x.mean(1), 120) ** 2
    e = np.convolve(m, np.ones(w) / w)[:len(m)] if len(m) > 9000 else np.array([m.sum() / w])
    x = x * (LOUD.get(name, 0.10) / (np.sqrt(e.max()) + 1e-9))
    pk = np.abs(x).max()
    return np.tanh(x / PEAK) * PEAK if PEAK * 0.7 < pk < PEAK * 1.6 else x * min(1, PEAK / pk)


def render(theme):
    voice, root, scale, (rs, rm), ec, motif = THEMES[theme]
    os.makedirs(os.path.join(OUT, theme), exist_ok=True)
    for name in list(EVENTS) + ["screenshot"]:
        if name == "theme":
            mix = motif()
        elif name == "screenshot":
            c = midi(root + scale[4])
            mix = shutter(voice, c) if theme != "aurora" else score([(0, voice(c, 0.10, 0.7), -0.3), (0.075, voice(c * 1.5, 0.30, 0.8), 0.3)])      # у сяйва — без шумового клацання
            mix = room(mix, rs * 0.6, rm * 0.7)
        else:
            notes = EVENTS[name]
            parts = []
            for i, (deg, octv, s, d, v) in enumerate(notes):
                f = midi(root + scale[deg] + 12 * octv)
                q = 0 if len(notes) == 1 else (-0.35 if i % 2 == 0 else 0.35)
                parts.append((s, voice(f, d, v), q))
                if name != "volume" and theme not in ("nothing", "synthwave"):
                    parts.append((s, np.sin(2 * np.pi * f / 2 * tt(d)) * env(int(SR * d), 0.004, d * 0.3) * v * 0.22, 0))    # тепле «тіло» октавою нижче
            mix = score(parts, 0.01)
            if ec and name != "volume":
                mix = slap(mix, *ec)
            mix = room(mix, rs, rm) if name != "volume" else room(mix, 0.2, rm * 0.4)
        nz = np.where(np.abs(mix).max(1) > 1.2e-3 * np.abs(mix).max())[0]
        mix = mix[:nz[-1] + 1]
        f = min(len(mix), int(SR * 0.05))
        mix[-f:] *= np.linspace(1, 0, f)[:, None] ** 2
        mix = level(mix, name)
        # ogg: у 10 разів легше за wav, грає так само швидко (pw-play)
        subprocess.run(["ffmpeg", "-v", "error", "-y", "-f", "s16le", "-ar", str(SR), "-ac", "2", "-i", "-", "-map_metadata", "-1",
                        "-c:a", "libvorbis", "-q:a", "6", os.path.join(OUT, theme, name + ".ogg")], input=(mix * 32767).astype("<i2").tobytes(), check=True)


if __name__ == "__main__":
    import sys
    for th in sys.argv[1:] or THEMES:
        render(th)
        print("ok", th)
