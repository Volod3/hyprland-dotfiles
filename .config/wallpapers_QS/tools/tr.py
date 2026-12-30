#!/usr/bin/env python3
"""tr — мова інтерфейсу для скриптів. У коді тексти українські, переклади — wallpapers_QS/i18n/<мова>.json.

  from tr import t;  t("Ігровий режим")        переклад (мова — Win+I → «Мова»)
  tr.py say "текст"                            те саме з командного рядка
  tr.py lang                                   поточна мова (uk | en | ru)
  tr.py check                                  чого бракує в словниках
"""
import json
import os
import re
import sys

QS = os.path.dirname(os.path.dirname(os.path.realpath(__file__)))
STORE = os.path.join(os.path.expanduser("~"), ".config/hypr/user-settings.json")
_c = {}


def _load(path):
    """JSON з пам'яттю за часом зміни: довгі процеси (powerd, devices) бачать нову мову одразу."""
    try:
        m = os.stat(path).st_mtime_ns
        if _c.get(path, (None,))[0] != m:
            with open(path, encoding="utf-8") as f:
                _c[path] = (m, json.load(f))
        return _c[path][1]
    except (OSError, ValueError):
        return {}


def system():
    l = (os.environ.get("LC_ALL") or os.environ.get("LC_MESSAGES") or os.environ.get("LANG") or "")[:2]
    return l if l in ("uk", "ru") else "en"


def lang():
    p = _load(STORE).get("ui.lang", "auto")
    return p if p in ("uk", "en", "ru") else system()


def t(s):
    l = lang()
    return s if l == "uk" else _load(os.path.join(QS, "i18n", l + ".json")).get(s, s)


_CYR = re.compile("[а-яіїєґА-ЯІЇЄҐ]")


def used():
    """Усі тексти, що показуються: Tr.t("…") у QML, t("…") у скриптах, описи сторінок налаштувань, теми, плитки."""
    import ast
    conf = os.path.dirname(QS)
    out = {}

    def add(s, where):
        if isinstance(s, str) and (_CYR.search(s) or s == "»") and "$(" not in s:
            out.setdefault(s, where)

    for root in (QS, os.path.join(conf, "quickshell-settings"), os.path.join(conf, "kitty")):
        for d, _, fs in os.walk(root):
            for f in fs:
                p = os.path.join(d, f)
                if os.path.islink(p) or ".b" in f or os.path.getsize(p) > 400000:
                    continue
                try:
                    src = open(p, encoding="utf-8").read()
                except (OSError, UnicodeDecodeError):
                    continue
                if f.endswith(".qml"):
                    for m in re.finditer(r"""\bTr\.t\((?:"((?:[^"\\]|\\.)*)"|'((?:[^'\\]|\\.)*)')\)""", src):
                        add(json.loads('"%s"' % (m[1] if m[1] is not None else m[2]).replace("\\'", "'")), f)
                    if f == "Settings.qml":
                        add("Розділ", f)                # підпис у пошуку
                        code = re.sub(r"(?m)(^|\s)//.*$", "", src.split("readonly property var index:")[0])
                        for m in re.finditer(r'"((?:[^"\\\n]|\\.)*)"', code):
                            add(json.loads('"%s"' % m[1]), f)
                        for m in re.finditer(r'"label": "([^"]*)"', src):
                            add(m[1], f)
                elif f.endswith(".py") or src.startswith("#!") and "python" in src[:40]:
                    try:
                        tree = ast.parse(src)
                    except SyntaxError:
                        continue
                    for n in tree.body:                     # назви розкладок — словником
                        if isinstance(n, ast.Assign) and getattr(n.targets[0], "id", "") == "UK_NAMES":
                            for v in n.value.values:
                                add(v.value, f)
                    for n in ast.walk(tree):
                        if isinstance(n, ast.Call) and isinstance(n.func, ast.Name) and n.func.id in ("t", "tx") and n.args and isinstance(n.args[0], ast.Constant):
                            add(n.args[0].value, f)
                elif src.startswith("#!"):
                    for m in re.finditer(r'\$\(say "([^"$]*)"', src):
                        add(m[1], f)
    try:                                                    # описи комбінацій — з коментарів hyprland.lua
        for l in open(os.path.join(conf, "hypr/hyprland.lua"), encoding="utf-8"):
            m = re.match(r"^\s*hl\.bind\(.*\)\s*-- (.*\S)", l)
            if m:
                add(m[1][0].upper() + m[1][1:], "hyprland.lua")
    except OSError:
        pass
    for x in _load(os.path.join(QS, "themes/themes.json")).get("themes", []):
        add(x.get("name"), "themes.json")
    side = open(os.path.join(QS, "bg_sidepanel/sidepanel.json"), encoding="utf-8").read()      # з коментарями — читаємо як текст
    for m in re.finditer(r"""'([^']*)'|"(?:title|sub|text|fallback|emptyText)": "([^"]*)\"""", side):
        add(m[1] or m[2], "sidepanel.json")
    for m in re.finditer(r'"label":\s*"([^"]*)"', open(os.path.join(QS, "bg_pet/pet.json"), encoding="utf-8").read()):
        add(json.loads('"%s"' % m[1]), "pet.json")
    return out


if __name__ == "__main__":
    a = sys.argv[1:] or ["check"]
    if a[0] == "say":
        print(t(" ".join(a[1:])))
    elif a[0] == "lang":
        print(lang())
    elif a[0] == "list":
        print(json.dumps(used(), ensure_ascii=False, indent=1))
    else:
        u, bad = used(), 0
        for l in ("en", "ru"):
            d = _load(os.path.join(QS, "i18n", l + ".json"))
            miss = [s for s in u if s not in d]
            bad += len(miss)
            print("%s: %d перекладів, бракує %d" % (l, len(d), len(miss)))
            for s in miss:
                print("   ", json.dumps(s, ensure_ascii=False), "—", u[s])
        sys.exit(1 if bad else 0)
