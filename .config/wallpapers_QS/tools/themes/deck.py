"""Живий звук для іграшок тем: читає команди зі stdin, грає через PipeWire (pw-cat). Живе, лише поки грають.

    deck.py spin <файл>…       «небо-платівка» (Гори): перший наявний файл крутиться як вініл
        r <швидкість>          1 — як записано, −1 — назад, 0 — стоїть; між командами швидкість змінюється плавно
    deck.py bar <тека music>   музика бару (Reflux): гра на чарки
        set <1…5>              набір раунду — перетікає в новий
        drunk <0…1>            сп'яніння: ясна версія → напідпитку → п'яна, і плівка трохи «пливе»
        duck <0…1>             стишити під репліку
        me <win|lose>          музична фраза поверх
        off                    стихнути й вийти
    Кінець stdin — м'яко стихнути й вийти. Гучність і «без звуку» — sounds/config.json.
"""
import fcntl
import json
import os
import select
import subprocess
import sys

import numpy as np

SR = 48000
B = 512
HOME = os.path.expanduser("~")


def volume():
    try:
        c = json.load(open(HOME + "/.config/wallpapers_QS/sounds/config.json"))
        return float(c.get("volume", .7)) if c.get("enabled", True) else 0.
    except (OSError, ValueError):
        return .7


class Out:
    def __init__(self, ms):
        self.p = subprocess.Popen(["pw-cat", "-p", "--raw", "--format", "s16", "--rate", str(SR), "--channels", "2", "--latency", f"{ms}ms", "-"],
                                  stdin=subprocess.PIPE, stderr=subprocess.DEVNULL)
        try:
            fcntl.fcntl(self.p.stdin, 1031, 4096)          # F_SETPIPE_SZ: короткий буфер — звук іде за рукою
        except OSError:
            pass

    def put(self, x):
        try:
            self.p.stdin.write((np.tanh(x * .98) * 32767).astype(np.int16).tobytes())
            self.p.stdin.flush()
            return True
        except (BrokenPipeError, OSError):
            return False

    def close(self):
        try:
            self.p.stdin.close()
            self.p.wait(1)
        except (OSError, subprocess.TimeoutExpired):
            self.p.terminate()


class Lines:
    def __init__(self):
        self.fd, self.rest, self.eof = sys.stdin.fileno(), b"", False
        os.set_blocking(self.fd, False)

    def read(self):
        if self.eof or not select.select([self.fd], [], [], 0)[0]:
            return []
        d = os.read(self.fd, 4096)
        if not d:
            self.eof = True
            return []
        *ls, self.rest = (self.rest + d).split(b"\n")
        return [x.decode(errors="ignore").split() for x in ls if x.strip()]


def decode(f, ch=2):
    r = subprocess.run(["ffmpeg", "-v", "error", "-i", f, "-f", "s16le", "-ar", str(SR), "-ac", str(ch), "-"], capture_output=True).stdout
    return np.frombuffer(r, "<i2").reshape(-1, ch)


def spin(files):
    f = next((x for x in files if os.path.exists(x)), None)
    vol = volume()
    if not f or not vol:
        return
    a = decode(f)
    q = SR // 50                                            # кінець перетікає в початок — коло без клацання
    w = np.linspace(0, 1, q)[:, None]
    a = a.copy()
    a[:q] = a[:q] * w + a[-q:] * (1 - w)
    a = a[:-q]
    n = len(a)
    out, ln = Out(10), Lines()
    pos, rate, want, gain, idle = 0., 0., 0., 0., 0
    ramp = np.arange(1, B + 1) / B
    while True:
        for c in ln.read():
            if c[0] == "r" and len(c) > 1:
                try:
                    want = max(-4., min(4., float(c[1])))
                except ValueError:
                    pass
        if ln.eof:
            want = 0.
        new = rate + (want - rate) * .30                    # інерція «диска»
        if abs(new) < .002:
            new = 0.
        r = rate + (new - rate) * ramp
        p = pos + np.cumsum(r)
        pos, rate = p[-1] % n, new
        i = np.floor(p).astype(np.int64)
        fr = (p - i)[:, None]
        y = a[i % n] * (1 - fr) + a[(i + 1) % n] * fr
        g = min(1., abs(rate) * 3.2)                         # повільніше — тихіше, зупинився — тиша
        x = y / 32768. * ((gain + (g - gain) * ramp)[:, None] * vol * .8)
        gain = g
        idle = idle + 1 if rate == 0 and want == 0 else 0
        if not out.put(x) or (ln.eof and idle > 8):
            break
    out.close()


class Loop:
    """Трек по колу: ffmpeg розпаковує на льоту, у пам'яті — лише пів секунди."""

    def __init__(self, f):
        self.p = subprocess.Popen(["ffmpeg", "-v", "error", "-stream_loop", "-1", "-i", f, "-f", "s16le", "-ar", str(SR), "-ac", "6", "-"], stdout=subprocess.PIPE, stderr=subprocess.DEVNULL)
        self.buf = np.zeros((0, 6), np.float32)
        self.pos, self.g = 0., 0.

    def take(self, r):                                       # r — швидкість кожного відліку
        p = self.pos + np.cumsum(r)
        need = int(p[-1]) + 3
        while len(self.buf) < need:
            d = self.p.stdout.read(4096 * 12)
            if not d:
                return None
            self.buf = np.concatenate([self.buf, np.frombuffer(d[:len(d) // 12 * 12], "<i2").reshape(-1, 6) / np.float32(32768)])
        i = p.astype(np.int64)
        f = (p - i)[:, None].astype(np.float32)
        y = self.buf[i] * (1 - f) + self.buf[i + 1] * f
        k = int(p[-1])
        self.buf, self.pos = self.buf[k:], p[-1] - k
        return y

    def close(self):
        self.p.kill()
        self.p.wait()


def bar(d):
    vol = volume()
    if not vol or not os.path.isdir(d + "/sets"):
        return
    me = {k: decode(f"{d}/me-{k}.ogg") / np.float32(32768) for k in ("win", "lose") if os.path.exists(f"{d}/me-{k}.ogg")}
    out, ln = Out(40), Lines()
    cur, old, k = None, [], 0
    drunk = want = 0.
    duck = dw = 1.
    master, end = 0., False
    shots, ph = [], 0.
    mix = np.array([1., 0., 0.], np.float32)
    ramp = (np.arange(1, B + 1) / B).astype(np.float32)[:, None]
    dt = B / SR
    while True:
        for c in ln.read():
            try:
                if c[0] == "set" and int(c[1]) != k and os.path.exists(f"{d}/sets/{int(c[1])}.ogg"):
                    k = int(c[1])
                    if cur:
                        old.append(cur)
                    cur = Loop(f"{d}/sets/{k}.ogg")
                elif c[0] == "drunk":
                    want = max(0., min(1., float(c[1])))
                elif c[0] == "duck":
                    dw = max(0., min(1., float(c[1])))
                elif c[0] == "me" and c[1] in me:
                    shots.append([me[c[1]], 0])
                elif c[0] == "off":
                    end = True
            except (ValueError, IndexError):
                pass
        end = end or ln.eof
        drunk += (want - drunk) * dt / 1.2
        w = np.interp(drunk, [0, .30, .42, .68, .80, 1], [0, 0, 1, 1, 2, 2])          # 0 — твереза, 1 — напідпитку, 2 — п'яна
        m = np.clip(1 - abs(w - np.arange(3)), 0, 1).astype(np.float32) ** .5
        ph += dt
        wow = .012 * max(0, drunk - .35) * (np.sin(2 * np.pi * .43 * ph) + .5 * np.sin(2 * np.pi * .19 * ph + 1))
        r = np.full(B, 1 + wow)
        x = np.zeros((B, 2), np.float32)
        for lp in ([cur] if cur else []) + old:
            y = lp.take(r)
            if y is None:
                y = np.zeros((B, 6), np.float32)
            g = min(1., lp.g + dt / 1.6) if lp is cur else max(0., lp.g - dt / 2.4)
            mm = mix + (m - mix) * ramp
            z = y[:, 0:2] * mm[:, :1] + y[:, 2:4] * mm[:, 1:2] + y[:, 4:6] * mm[:, 2:3]
            x += z * (np.sin((lp.g + (g - lp.g) * ramp) * np.pi / 2))
            lp.g = g
        for lp in [o for o in old if o.g <= 0]:
            lp.close()
            old.remove(lp)
        mix = m
        dn = duck + ((dw * (.35 if shots else 1)) - duck) * min(1, dt / .25)
        mg = max(0., master - dt / 1.4) if end else min(1., master + dt / 1.2)
        x *= (duck + (dn - duck) * ramp) * (master + (mg - master) * ramp)
        duck, master = dn, mg
        for s in shots:
            y = s[0][s[1]:s[1] + B]
            x[:len(y)] += y * mg
            s[1] += B
        shots = [s for s in shots if s[1] < len(s[0])]
        if not out.put(x * vol * .8) or (end and master <= 0):
            break
    for lp in ([cur] if cur else []) + old:
        lp.close()
    out.close()


if __name__ == "__main__":
    try:
        if len(sys.argv) > 2:
            spin(sys.argv[2:]) if sys.argv[1] == "spin" else bar(sys.argv[2])
    except KeyboardInterrupt:
        pass
