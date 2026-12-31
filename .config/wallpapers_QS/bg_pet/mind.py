#!/usr/bin/env python3
"""mind.py — розмова пета. Модель працює на цьому комп'ютері (Ollama); нічого, крім пошуку в інтернеті на прохання, назовні не йде.

    mind.py ask "питання" [мова]    рядки JSON: {"add": шматок} {"wait": текст} {"deed": дія} {"end": уся відповідь}
    mind.py note "подія"            запам'ятати, що сталося (англійською, для моделі)
    mind.py forget                  стерти пам'ять
Пам'ять — ~/.local/share/voltix-pal/memory.jsonl, лише для власника. Програми, які їй дозволено відкривати, — skills.json."""
import base64
import datetime
import fcntl
import json
import os
import re
import subprocess
import sys
import urllib.error
import urllib.request

HERE = os.path.dirname(os.path.realpath(__file__))
TOOLS = os.path.join(HERE, "..", "tools")
MEMORY = os.path.expanduser("~/.local/share/voltix-pal/memory.jsonl")
KEEP = 400
DEEDS = {"dance": "dance", "sleep": "take a nap", "wake": "wake up", "hop": "jump", "flip": "do a backflip", "fly": "fly somewhere on your wings",
         "travel": "run to the neighbouring workspace", "wave": "wave a hand", "burst": "burst into sparks and gather again", "hide": "hide from the desktop"}
SCREEN = re.compile(r"екран|экран|screen|бачиш|видишь", re.I)


def out(**k):
    print(json.dumps(k, ensure_ascii=False), flush=True)


def load(name):
    try:
        return json.load(open(os.path.join(HERE, name), encoding="utf-8"))
    except (OSError, ValueError):
        return {}


CONF = load("pal.json")
MIND = CONF.get("mind") or {}
SKILLS = load("skills.json")


def remember(who, text):
    os.makedirs(os.path.dirname(MEMORY), mode=0o700, exist_ok=True)
    fd = os.open(MEMORY, os.O_RDWR | os.O_CREAT | os.O_APPEND, 0o600)
    with os.fdopen(fd, "a+", encoding="utf-8") as f:
        fcntl.flock(f, fcntl.LOCK_EX)
        f.write(json.dumps({"at": datetime.datetime.now().isoformat(timespec="minutes"), "who": who, "text": text}, ensure_ascii=False) + "\n")
        f.flush()
        f.seek(0)
        lines = f.readlines()
        if len(lines) > KEEP * 1.3:
            f.truncate(0)
            f.writelines(lines[-KEEP:])


def recall():
    """останні репліки й події — у тому порядку, як було"""
    try:
        rows = [json.loads(line) for line in open(MEMORY, encoding="utf-8")]
    except (OSError, ValueError):
        return []
    talk = [i for i, r in enumerate(rows) if r["who"] != "event"][-int(MIND.get("remember", 6)):]
    seen = [i for i, r in enumerate(rows) if r["who"] == "event"][-5:]
    role = {"user": "user", "pal": "assistant", "event": "system"}
    return [{"role": role[rows[i]["who"]], "content": ("Event: " if rows[i]["who"] == "event" else "") + rows[i]["text"]} for i in sorted(talk + seen)]


def run(cmd, sec=15):
    try:
        r = subprocess.run(cmd, capture_output=True, text=True, timeout=sec)
        return (r.stdout or r.stderr).strip()[:3000] or "(nothing)"
    except (OSError, subprocess.TimeoutExpired) as e:
        return "Error: %s" % e


def picture():
    try:
        r = subprocess.run(["grim", "-s", str(MIND.get("screen", 0.35)), "-t", "jpeg", "-q", "70", "-"], capture_output=True, timeout=8)
        return base64.b64encode(r.stdout).decode() if r.returncode == 0 else ""
    except (OSError, subprocess.TimeoutExpired):
        return ""


def health():
    """стан комп'ютера одним абзацом"""
    m = {a: int(b.split()[0]) for a, b in (x.split(":") for x in open("/proc/meminfo"))}
    s = ["RAM used %.1f of %.1f GB" % ((m["MemTotal"] - m["MemAvailable"]) / 1048576, m["MemTotal"] / 1048576), "load " + open("/proc/loadavg").read().split()[0] + " on %d threads" % os.cpu_count()]
    for b in sorted(os.listdir("/sys/class/power_supply")) if os.path.isdir("/sys/class/power_supply") else []:
        p = "/sys/class/power_supply/%s/" % b
        if b.startswith("BAT") and os.path.exists(p + "capacity"):
            s.append("battery %s%% (%s)" % (open(p + "capacity").read().strip(), open(p + "status").read().strip()))
    d = os.statvfs(os.path.expanduser("~"))
    s.append("disk free %.0f of %.0f GB" % (d.f_bavail * d.f_frsize / 1e9, d.f_blocks * d.f_frsize / 1e9))
    s.append("heaviest: " + ", ".join(x.strip() for x in run(["sh", "-c", "ps -eo comm,%mem --sort=-%mem | sed -n 2,5p"]).splitlines()))
    return "; ".join(s)


def tool(name, about, /, **fields):
    return {"type": "function", "function": {"name": name, "description": about, "parameters": {
        "type": "object", "required": list(fields), "properties": {k: v if isinstance(v, dict) else {"type": "string", "description": v} for k, v in fields.items()}}}}


def toolbox():
    t = [tool("move", "Do something with your own body.", what={"type": "string", "enum": list(DEEDS), "description": "; ".join("%s = %s" % x for x in DEEDS.items())}),
         tool("see_screen", "Take a screenshot of the user's screen and look at it."),
         tool("computer_state", "Real numbers about this computer: memory, load, battery, disk, heaviest programs.")]
    if SKILLS:
        t.append(tool("open", "Open a program or do a simple action, only when the user asks.", name={"type": "string", "enum": list(SKILLS), "description": "; ".join("%s = %s" % (k, v.get("about", k)) for k, v in SKILLS.items())}))
    if MIND.get("terminal", True):
        t.append(tool("terminal", "Run one harmless read-only shell command (df -h, ls ~, uptime, ping -c 3 …). Dangerous ones are refused.", command="the command"))
    if MIND.get("internet", True):
        t += [tool("search", "Search the internet: news, weather, prices, facts you are not sure about.", query="what to search for"), tool("read", "Read a web page found by search.", url="full link")]
    return t


def use(name, a):
    """виконати інструмент: (текст для моделі, картинка або None)"""
    if name in SKILLS:
        name, a = "open", {"name": name}
    if name == "move":
        w = str(a.get("what", ""))
        if w not in DEEDS:
            return "Unknown movement.", None
        out(deed=w)
        return "Done: you " + DEEDS[w] + ".", None
    if name == "see_screen":
        out(wait="👀")
        p = picture()
        return ("Here is the screen." if p else "The screenshot failed."), p or None
    if name == "computer_state":
        return health(), None
    if name == "open":
        s = SKILLS.get(str(a.get("name", "")).lower())
        if not s:
            return "No such program. Available: " + ", ".join(SKILLS), None
        subprocess.Popen(["sh", "-c", s["run"]], start_new_session=True, stdin=subprocess.DEVNULL, stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL)
        return "Done: " + s.get("about", ""), None
    if name == "terminal" and MIND.get("terminal", True):
        return run([os.path.join(TOOLS, "pet-safe-shell"), str(a.get("command", ""))]), None
    if name in ("search", "read") and MIND.get("internet", True):
        x = str(a.get("query") or a.get("url") or "")
        out(wait="🔎 " + (x[:60] if name == "search" else "…"))
        return run([os.path.join(TOOLS, "pet-web"), name, x], 25), None
    return "No such tool.", None


def wearing():
    """хто зараз пет — так само, як вирішує shell.qml"""
    own = load("own/skin.json")
    people = [w for w in (load("cast/index.json") or []) if isinstance(w, str)] + (["own"] if own.get("on") else [])
    who = (load("wear.json") or {}).get("cast")
    who = who if who in people else (people[0] if people else "")
    return own if who == "own" else load("cast/%s/skin.json" % who) if who else {}


def character(lang):
    skin = wearing()
    n = skin.get("name") or CONF.get("name") or "Pal"
    me = MIND.get("character") or skin.get("character") or ("You are {name}, a tiny desktop companion living on a Linux desktop and walking on top of its windows. You are cheerful and friendly. "
        "Speak naturally; one or two short sentences, under 25 words, no lists, no markdown.")
    now = datetime.datetime.now()
    return (me.replace("{name}", n) + " Reply in the language the user writes in (usually %s). Now it is %s; your own knowledge is older, so trust this date and the tools. "
            "Use tools when the user asks for something they can do, at once and without asking again. Never invent numbers: take them from the tools or say you could not find them."
            % (lang, now.strftime("%A, %Y-%m-%d %H:%M")))


def model():
    """обрана модель, а якщо її не встановлено — будь-яка, що є"""
    want = MIND.get("model") or ""
    try:
        have = [m["name"] for m in json.load(urllib.request.urlopen(MIND.get("url", "http://127.0.0.1:11434").rstrip("/") + "/api/tags", timeout=5))["models"]]
    except (OSError, ValueError, KeyError):
        return want
    return want if not have or want in have or want + ":latest" in have else have[0]


def reply(msgs, tools):
    """один запит до моделі; шматки тексту одразу йдуть назовні → (текст, виклики інструментів)"""
    body = {"model": model(), "messages": msgs, "stream": True, "think": False, "keep_alive": MIND.get("unloadAfter", "1m"),
            "options": {"num_predict": MIND.get("words", 120), "temperature": MIND.get("warmth", 0.6)}}
    if tools:
        body["tools"] = tools
    rq = urllib.request.Request(MIND.get("url", "http://127.0.0.1:11434").rstrip("/") + "/api/chat", json.dumps(body).encode(), {"Content-Type": "application/json"})
    text, calls = "", []
    with urllib.request.urlopen(rq, timeout=90) as r:
        for line in r:
            m = json.loads(line).get("message") or {}
            calls += m.get("tool_calls") or []
            if m.get("content"):
                text += m["content"]
                out(add=m["content"])
    return text.strip(), calls


def ask(q, lang):
    msgs = [{"role": "system", "content": character(lang)}] + recall() + [{"role": "user", "content": q}]
    if SCREEN.search(q) and (p := picture()):
        msgs[-1]["images"] = [p]
    remember("user", q)
    tools, text = toolbox(), ""
    try:
        for step in range(6):
            try:
                text, calls = reply(msgs, tools if step < 5 else None)
            except urllib.error.HTTPError as e:
                if e.code == 400 and tools:                  # модель без інструментів — просто поговоримо
                    tools = None
                    continue
                raise
            if not calls:
                break
            msgs.append({"role": "assistant", "content": text, "tool_calls": calls})
            for c in calls:
                f = c.get("function") or {}
                a = f.get("arguments") or {}
                res, img = use(f.get("name", ""), a if isinstance(a, dict) else {})
                msgs.append({"role": "tool", "content": res})
                if img:
                    msgs.append({"role": "user", "content": "The screenshot:", "images": [img]})
    except urllib.error.HTTPError as e:
        return out(end={404: "ollama pull " + str(MIND.get("model"))}.get(e.code, "Ollama: %d" % e.code))
    except (OSError, ValueError):
        return out(end="Ollama? (%s)" % MIND.get("url", ""))
    text = text or "✨"
    remember("pal", text)
    out(end=text)


if __name__ == "__main__":
    a = sys.argv[1:]
    if a[:1] == ["ask"] and len(a) > 1:
        ask(a[1], a[2] if len(a) > 2 else "Ukrainian")
    elif a[:1] == ["note"] and len(a) > 1:
        remember("event", a[1])
    elif a == ["forget"]:
        if os.path.exists(MEMORY):
            os.remove(MEMORY)
    else:
        sys.exit(__doc__)
