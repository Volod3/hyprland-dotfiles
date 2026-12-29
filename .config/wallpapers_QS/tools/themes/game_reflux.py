#!/usr/bin/env python3
"""Музика й звуки «Drunken Goddess Reflux» з файлів гри, встановленої на цьому комп'ютері (Steam) — для теми «Drunken Goddess Reflux».

Музика і звуки належать авторам гри. У репозиторії лише цей скрипт; він працює тільки з уже купленою й встановленою грою,
саму гру не змінює, а результат кладе в sounds/original/reflux/ (ця тека ніколи не публікується):
  *.ogg             звуки подій (чарка, монета, карта, двері бару…) і вступна пісня для входу
  music/sets/1…5    музика бою за раундами: у файлі три версії одного треку — твереза, напідпитку, п'яна (6 каналів)
  music/me-*.ogg    короткі музичні фрази перемоги й поразки
  music/tracks/     усі треки гри для музичного автомата (вкладка «Пляшки»)
Потрібні python-numpy, ffmpeg, інтернет (pyooz — розпакування, vgmstream — звук Unreal; обидва ставляться в тимчасову теку й зникають).
    game_reflux.py [--keep тека]     --keep — не видаляти проміжні wav (і взяти їх звідти, якщо вже є)
"""
import json
import mmap
import os
import re
import struct
import subprocess
import sys
import tempfile
import urllib.request
import venv
import zipfile
from concurrent.futures import ThreadPoolExecutor

HOME = os.path.expanduser("~")
OUT = HOME + "/.config/wallpapers_QS/sounds/original/reflux"
GAME = "PUKEY_GODDESS_SHOT_TRICK"
AUD = GAME + "/Content/Bacchus/Audio/"
VGM = "https://github.com/vgmstream/vgmstream/releases/download/r2168/vgmstream-linux.zip"
SR = 48000
TITLES = [("bgm010", "Pandemonium"), ("bgm020-1", "Welcome Shot"), ("bgm030-1", "Vice"), ("bgm040-1", "Black Mass"), ("bgm050-1", "Delirium"),
          ("bgm060_1", "Bacchanal"), ("bgm070", "Velvet Wake"), ("bgm080", "Grim Wake"), ("bgm090", "Mad Wake"), ("bgm100", "Last Wake"),
          ("bgm110", "Lounge"), ("bgm120", "Daydream"), ("bgm130", "Idle"), ("bgm140", "Grace"), ("bgm150_2", "Omen"), ("bgm160", "Confession"),
          ("bgm170", "Absolution"), ("bgm180", "Reckoning"), ("bgm190", "Revelation"), ("bgm200", "Bad Trip"), ("bgm210", "Damnation")]
SETS = [["bgm020-1", "bgm020-2", "bgm020-4"], ["bgm030-1", "bgm030-2", "bgm030-4"], ["bgm040-1", "bgm040-2", "bgm040-4"],
        ["bgm050-1", "bgm050-2", "bgm050-4"], ["bgm060_1", "bgm060_2", "bgm060_4"]]
V = "Voice.BATTLE_"
# подія → варіанти; варіант — список (секунда, гучність, звук гри). Кожен варіант зводиться до однакової гучності.
EVENTS = {
    "drink": [[(0, 1, "SE.SelectGlass"), (.12, 1, "SE.Drinking"), (.52, .9, "SE.Drinking")], [(0, 1, "SE.ClickHand"), (.10, 1, "SE.Drinking"), (.46, .85, "SE.Drinking"), (.86, .7, "SE.PutGlass")],
              [(0, 1, "SE.SelectGlass"), (.12, 1, "SE.Drinking"), (.50, .8, "SE.Drinking"), (.95, .7, "SE.PutGlass")]],
    "femme-low": [[(0, .55, "SE.Drinking"), (.40, 1, V + "D-LOW_PHASE000_0%d0" % i)] for i in range(4)],
    "femme-high": [[(0, .55, "SE.Drinking"), (.40, 1, V + "D-HIGH_PHASE000_0%d0" % i)] for i in range(4)],
    "femme": [[(0, 1, V + "CHEERS_PHASE000_0%d0" % i)] for i in range(5)],
    "cheers": [[(0, 1, "SE.CheersReaction"), (.10, 1, V + "CHEERS_PHASE000_0%d0" % i)] for i in range(5)],
    "check": [[(0, .6, "SE.Trick_Check_Ignite"), (.35, 1, V + "TRICK_CHECK_0%d0" % i)] for i in range(4)],
    "change": [[(0, .7, "SE.BottleChange"), (.18, .8, "SE.PutGlass"), (.30, 1, V + "TRICK_RESETSHOT_0%d0" % i)] for i in range(4)],
    "pour": [[(0, 1, "SE.PutGlass"), (.13, .9, "SE.PutGlass"), (.27, .8, "SE.PutGlass")], [(0, .9, "SE.BottleChange"), (.20, 1, "SE.PutGlass"), (.34, .85, "SE.PutGlass"), (.46, .8, "SE.PutGlass")]],
    **{"up%d" % i: [[(0, 1, "SE.Baccuhs_NumberUp_%d" % i)]] for i in range(1, 10)},
    "round": [[(0, 1, "SE.RoundStart")]],
    "limit": [[(0, 1, "SE.Playerlimit")]],
    "win": [[(0, .8, "SE.ChallengeBonus"), (.25, .9, "SE.GainCoins")]],
    "lose": [[(0, .9, "SE.Playerlimit"), (.55, 1, V + "WIN_PHASE000_0%d0" % i)] for i in range(3)],
    "flip": [[(0, 1, "SE.Cointoss")]],
    "coin-win": [[(0, .9, "SE.Cointoss_Decided"), (.12, 1, "SE.GainCoins")]],
    "coin-lose": [[(0, .9, "SE.Cointoss_Decided"), (.12, 1, "SE.LoseCoins")]],
    "card": [[(0, 1, "SE.TrickCardServe")], [(0, 1, "SE.TakeTrickCard")], [(0, 1, "SE.FemmeTrick_Card")]],
    "tab": [[(0, 1, "SE.SwitchTab")]],
    "focus": [[(0, 1, "SE.FocusGlass")]],
    "bottle": [[(0, 1, "SE.JudgeBottleSlotin")], [(0, 1, "SE.FemmeTrick_Bottle")]],
    "timer-on": [[(0, 1, "SE.ClickButton_Important")]],
    "timer-off": [[(0, 1, "SE.CancelSelected")]],
    "error": [[(0, 1, "SE.Error")], [(0, 1, "SE.TrickCardError")]],
    "notify": [[(0, 1, "SE.DoorBell")]],
    "lock": [[(0, 1, "SE.CloseBarDoor")]],
    "unlock": [[(0, .9, "SE.UnlockBarDoor"), (.55, 1, "SE.OpenBarDoor_Entrance")]],
    "screenshot": [[(0, 1, "SE.Framein"), (.05, .7, "SE.LightOn")]],
    "game-on": [[(0, 1, "SE.LevelUp")]],
    "game-off": [[(0, 1, "SE.RackDown")]],
    "critical": [[(0, 1, "SE.Blackout")]],
}


def game_dir():
    roots = [HOME + "/.local/share/Steam", HOME + "/.steam/steam", HOME + "/.var/app/com.valvesoftware.Steam/.local/share/Steam"]
    for r in list(roots):
        try:
            roots += re.findall(r'"path"\s+"([^"]+)"', open(r + "/steamapps/libraryfolders.vdf").read())
        except OSError:
            pass
    for r in roots:
        p = f"{r}/steamapps/common/{GAME}/{GAME}/Content/Paks/{GAME}-Windows"
        if os.path.exists(p + ".utoc"):
            return p
    sys.exit("Гру «Drunken Goddess Reflux» не знайдено в Steam — без неї тема грає звуки з трейлерів.")


class Pak:
    """Контейнер Unreal Engine 5 (.utoc — зміст, .ucas — дані)."""

    def __init__(self, p, ooz):
        self.ooz = ooz
        u = open(p + ".utoc", "rb").read()
        hs, ne, nb, _, nm, ml, self.cbs, dsz, _ = struct.unpack("<9I", u[20:56])
        flags = u[80]
        seeds, = struct.unpack("<I", u[84:88])
        wo, = struct.unpack("<I", u[96:100])
        o = hs + 12 * ne
        self.ol = [(int.from_bytes(u[o + i * 10:o + i * 10 + 5], "big"), int.from_bytes(u[o + i * 10 + 5:o + i * 10 + 10], "big")) for i in range(ne)]
        o += 10 * ne + 4 * seeds + 4 * wo
        self.bl = []
        for i in range(nb):
            b = u[o + i * 12:o + i * 12 + 12]
            self.bl.append((int.from_bytes(b[:5], "little"), int.from_bytes(b[5:8], "little"), int.from_bytes(b[8:11], "little"), b[11]))
        o += 12 * nb + ml * nm
        if flags & 4:
            o += 4 + 2 * struct.unpack("<I", u[o:o + 4])[0] + 20 * nb
        self.d, self.p = u[o:o + dsz], 0
        self._s()
        dirs, fl = self._a(16), self._a(12)
        n, = struct.unpack("<I", self.d[self.p:self.p + 4])
        self.p += 4
        names = [self._s() for _ in range(n)]
        X, self.files, stack = 0xffffffff, {}, [(0, "")]
        while stack:
            i, path = stack.pop()
            while i != X:
                nm_, ch, sib, ff = dirs[i]
                q = path + (names[nm_] + "/" if nm_ != X else "")
                while ff != X:
                    a, nx, ud = fl[ff]
                    self.files[q + names[a]] = ud
                    ff = nx
                stack.append((ch, q))
                i = sib
        self.f = open(p + ".ucas", "rb")

    def _s(self):
        n, = struct.unpack("<i", self.d[self.p:self.p + 4])
        self.p += 4
        k = -2 * n if n < 0 else n
        s = self.d[self.p:self.p + k].decode("utf-16le" if n < 0 else "utf-8")[:-1]
        self.p += k
        return s

    def _a(self, sz):
        n, = struct.unpack("<I", self.d[self.p:self.p + 4])
        self.p += 4
        r = [struct.unpack("<%dI" % (sz // 4), self.d[self.p + i * sz:self.p + i * sz + sz]) for i in range(n)]
        self.p += n * sz
        return r

    def get(self, name):
        off, ln = self.ol[self.files[name]]
        a, out = off // self.cbs, b""
        for o, c, uz, m in self.bl[a:(off + ln + self.cbs - 1) // self.cbs]:
            self.f.seek(o)
            r = self.f.read((c + 15) & ~15)[:c]
            out += r if m == 0 else self.ooz.decompress(r, uz)
        return out[:ln]

    def audio(self, rel):
        """Звук Unreal (Bink Audio): заголовок лежить у .uasset, блоки — у .ubulk упереміш із таблицями перемотки."""
        a = self.get(AUD + rel + ".uasset")
        i = a.find(b"ABEU")
        if i < 0:
            return None
        d = self.get(AUD + rel + ".ubulk") if AUD + rel + ".ubulk" in self.files else a[i + 24:]
        out, p = [], 0
        while True:
            j = d.find(b"\x99\x99", p)
            if j < 0 or j + 4 > len(d):
                break
            s, = struct.unpack("<H", d[j + 2:j + 4])
            q = j + 4
            if s == 0xffff:
                s, = struct.unpack("<H", d[q:q + 2])
                q += 4
            if s == 0 or q + s > len(d):
                p = j + 1
                continue
            out.append(d[j:q + s])
            p = q + s
        return a[i:i + 24] + struct.pack("<HH", 0, 1) + b"".join(out)


def opening(pak, dst):
    """Вступний ролик гри (з піснею) — перший mp4 зі звуком, довший за 20 с."""
    with open(pak + ".pak", "rb") as f, mmap.mmap(f.fileno(), 0, access=mmap.ACCESS_READ) as m:
        i = 0
        while (i := m.find(b"ftyp", i)) >= 0:
            s = p = i - 4
            seen = []
            while p + 8 < len(m):
                z, t = struct.unpack(">I4s", m[p:p + 8])
                if z == 1:
                    z, = struct.unpack(">Q", m[p + 8:p + 16])
                if t not in (b"ftyp", b"moov", b"mdat", b"free", b"udta", b"uuid", b"meta", b"skip", b"wide") or z < 8 or (t == b"ftyp" and p != s):
                    break
                seen.append(t)
                p += z
            if b"mdat" in seen and b"moov" in seen and p - s > 6e6:
                open(dst + ".mp4", "wb").write(m[s:p])
                r = subprocess.run(["ffmpeg", "-v", "error", "-y", "-i", dst + ".mp4", "-vn", "-ac", "2", "-ar", str(SR), dst], capture_output=True)
                os.remove(dst + ".mp4")
                if r.returncode == 0 and os.path.getsize(dst) > 20 * SR * 4:
                    return
            i = max(p, i + 4)


def extract(tmp):
    pak = game_dir()
    env, vgm = tmp + "/venv", tmp + "/vgm"
    print("ставлю розпакувальники…")
    venv.create(env, with_pip=True)
    subprocess.run([env + "/bin/pip", "-q", "install", "pyooz==0.0.8"], check=True)
    sys.path.append(next(p for p in (f"{env}/lib/python{sys.version_info[0]}.{sys.version_info[1]}/site-packages",) if os.path.isdir(p)))
    import ooz
    os.makedirs(vgm, exist_ok=True)
    urllib.request.urlretrieve(VGM, vgm + "/a.zip")
    with zipfile.ZipFile(vgm + "/a.zip") as z:
        z.extractall(vgm)
    cli = next(os.path.join(r, f) for r, _, fs in os.walk(vgm) for f in fs if f == "vgmstream-cli")
    os.chmod(cli, 0o755)
    pk = Pak(pak, ooz)
    used = {s for e in EVENTS.values() for v in e for _, _, s in v} | {"ME.me001", "ME.me007"}
    todo = [(f[len(AUD):-7], f[len(AUD):-7].replace("BGM/", "").replace("/", ".")) for f in pk.files if f.startswith(AUD) and f.endswith(".uasset")]
    todo = [(r, n) for r, n in todo if r.startswith("BGM/") or n in used]
    print("дістаю", len(todo), "звуків…")
    for r, n in todo:
        b = pk.audio(r)
        if b:
            open(f"{tmp}/{n}.ueba", "wb").write(b)
    with ThreadPoolExecutor(4) as ex:
        list(ex.map(lambda rn: subprocess.run([cli, "-o", f"{tmp}/{rn[1]}.wav", f"{tmp}/{rn[1]}.ueba"], capture_output=True), todo))
    opening(pak, tmp + "/opening.wav")


def ff(*a, **k):
    subprocess.run(["ffmpeg", "-v", "error", "-y", *map(str, a)], check=True, **k)


def main():
    import numpy as np

    def load(n):
        r = subprocess.run(["ffmpeg", "-v", "error", "-i", f"{tmp}/{n}.wav", "-f", "f32le", "-ar", str(SR), "-ac", "2", "-"], capture_output=True, check=True).stdout
        return np.frombuffer(r, "<f4").reshape(-1, 2).astype(np.float64)

    def level(s, rms, peak=-3.):
        w = int(.25 * SR)
        p = np.pad((s ** 2).mean(1), (0, w))
        e = (np.cumsum(p)[w:] - np.cumsum(p)[:-w]).max() / w
        return s * min(10 ** (rms / 20) / np.sqrt(e + 1e-12), 10 ** (peak / 20) / (abs(s).max() + 1e-9))

    def save(name, s, q=6, tags=()):
        p = f"{OUT}/{name}.ogg"
        os.makedirs(os.path.dirname(p), exist_ok=True)
        ff("-f", "s16le", "-ar", SR, "-ac", s.shape[1], "-i", "-", *[x for t in tags for x in ("-metadata", t)], "-c:a", "libvorbis", "-q:a", q, p,
           input=(np.clip(s, -1, 1) * 32767).astype("<i2").tobytes())

    def fade(s, i, o):
        s = s.copy()
        if i:
            s[:int(i * SR)] *= (np.sin(np.linspace(0, np.pi / 2, int(i * SR))) ** 2)[:, None]
        if o:
            s[-int(o * SR):] *= (np.cos(np.linspace(0, np.pi / 2, int(o * SR))) ** 2)[:, None]
        return s

    keep = sys.argv[sys.argv.index("--keep") + 1] if "--keep" in sys.argv else None
    with tempfile.TemporaryDirectory(dir=HOME + "/.cache") as t:
        tmp = keep or t
        os.makedirs(tmp, exist_ok=True)
        if not os.path.exists(tmp + "/opening.wav"):
            extract(tmp)
        jobs = []
        # ── звуки подій ──
        for ev, vs in EVENTS.items():
            for x in os.listdir(OUT) if os.path.isdir(OUT) else []:
                if re.fullmatch(re.escape(ev) + r"(-\d+)?\.ogg", x):
                    os.remove(f"{OUT}/{x}")
            for i, v in enumerate(vs):
                parts = []
                for at, g, n in v:
                    s = level(load(n), -18 if n.startswith("Voice") else -20)
                    parts.append((int(at * SR), s * g))
                o = np.zeros((max(a + len(s) for a, s in parts), 2))
                for a, s in parts:
                    o[a:a + len(s)] += s
                jobs.append((ev if i == 0 else f"{ev}-{i + 1}", fade(level(o, -18 if len(o) > SR else -20), 0, .05)))
        # ── вступна пісня: приспів вступає разом із привітанням у фільмі входу (5.85 с) ──
        op = load("opening")
        e = np.sqrt(np.add.reduceat((op ** 2).mean(1), np.arange(0, len(op), SR // 20)) * 20 / SR)
        r = np.array([e[i:i + 40].mean() - e[max(0, i - 30):max(1, i)].mean() for i in range(len(e))])
        lo, hi = int(5.9 * 20), int((len(op) / SR - 9) * 20)
        at = (lo + int(np.argmax(r[lo:hi]))) / 20
        op = level(op, -17, -1.5)
        cut = lambda a, d: op[int(a * SR):int((a + d) * SR)]
        jobs += [("intro", fade(cut(at - 5.85, 14.5), .5, 3.)), ("welcome", fade(cut(at - .6, 7.), .3, 2.2)), ("theme", fade(cut(at - .6, 7.), .3, 2.2))]
        print("приспів вступної пісні — на %.2f с ролика" % at)
        for f in ("welcome-2",):
            if os.path.exists(f"{OUT}/{f}.ogg"):
                os.remove(f"{OUT}/{f}.ogg")
        jobs += [("music/me-win", level(load("ME.me001"), -18)), ("music/me-lose", level(load("ME.me007"), -18))]
        with ThreadPoolExecutor(4) as ex:
            list(ex.map(lambda j: save(*j), jobs))

        # ── музика за раундами: три версії в одному файлі ──
        def one(k):
            x = [load(n) for n in SETS[k]]
            n = min(map(len, x))
            g = 10 ** (-19 / 20) / np.sqrt((x[0] ** 2).mean())
            save(f"music/sets/{k + 1}", np.clip(np.concatenate([a[:n] for a in x], 1) * g, -.98, .98), 5)

        # ── треки для автомата: два кола й затихання ──
        def track(j):
            i, (n, title) = j
            s = op if n == "opening" else load(n)
            if n != "opening":
                s = np.concatenate([s, s, s[:int(9 * SR)]])
                s = s * 10 ** (-17.5 / 20) / np.sqrt((s ** 2).mean())
                s = np.tanh(s * .9) / .9 if abs(s).max() > .98 else s
            save("music/tracks/%02d" % (i + 1), fade(s, 0, 2 if n == "opening" else 9), 5,
                 (f"title={title}", "artist=Drunken Goddess Reflux", "album=Drunken Goddess Reflux", f"track={i + 1}"))

        tr = [("opening", "Demon's Shot · opening")] + TITLES
        with ThreadPoolExecutor(3) as ex:
            list(ex.map(one, range(len(SETS))))
            list(ex.map(track, enumerate(tr)))
        cov = HOME + "/.config/wallpapers_QS/bg_parallax_MDRG/assets/parallax_backgrounds/reflux/preview1080.png"
        if os.path.exists(cov):                 # обкладинка: її показують бокова панель і екран блокування
            ff("-i", cov, "-vf", "crop=790:790:890:0,scale=512:512", "-q:v", 3, OUT + "/music/tracks/cover.jpg")
        json.dump([t for _, t in tr], open(OUT + "/music/titles.json", "w"), ensure_ascii=False)
    print("готово:", OUT)


if __name__ == "__main__":
    main()
