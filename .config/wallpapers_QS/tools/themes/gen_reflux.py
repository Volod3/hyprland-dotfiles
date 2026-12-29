#!/usr/bin/env python3
"""gen_reflux.py — шпалери теми «Drunken Goddess Reflux» з офіційного арту гри (сторінка гри в Steam).

  ~/.local/share/parallax-venv/bin/python gen_reflux.py [картинка]

Арт належить розробникам гри (WHO YOU / Alliance Arts, художник odyk), тому в репозиторії його немає:
скрипт сам завантажує картинку зі сторінки Steam і ріже її на шари лише на цьому ПК, для себе.
Площини вирізано вручну по контурах: бар → Femme → рука зі склянкою → рука з пляшкою.
"""
import json, os, subprocess, sys, tempfile, urllib.request
import cv2
import numpy as np

APP = 4150720
CDN = f"https://shared.akamai.steamstatic.com/store_item_assets/steam/apps/{APP}/"
HERO = "0b2e119f292fa34eb765f05684715f3a8cb5812e/library_hero_2x.jpg"
CAPSULE = "2115f81764d926edd8bf36ad837495c2adce1f10/library_capsule_2x.jpg"
SHOT = "48edaab1d821ef2e8ffc3e233363ceb6b3c04a5d/ss_48edaab1d821ef2e8ffc3e233363ceb6b3c04a5d.1920x1080.jpg"
API = "https://api.steampowered.com/IStoreBrowseService/GetItems/v1?input_json="
OUT = os.path.expanduser("~/.config/wallpapers_QS/bg_parallax_MDRG/assets/parallax_backgrounds/reflux")
W, H = 1968, 1128                      # екран 1920×1080 + запас на рух
CROP = (1170, 0, 3374, 1240)

BOTTLE = [(280, 362), (298, 310), (420, 259), (434, 268), (457, 333), (493, 343), (495, 372), (485, 402), (522, 453), (592, 493), (722, 515), (756, 560), (862, 686),
          (880, 652), (915, 642), (944, 657), (938, 700), (943, 770), (961, 800), (958, 850), (964, 865), (1143, 1138), (1149, 1162), (1100, 1240), (536, 1240), (557, 1200), (537, 1133),
          (487, 1102), (476, 1040), (497, 1016), (452, 997), (437, 962), (442, 908), (492, 893), (497, 853), (512, 840), (487, 800), (432, 747), (437, 690), (452, 600), (427, 512),
          (397, 468), (365, 468), (329, 452), (327, 430), (342, 425), (297, 397)]
GLASS = [(1962, 20), (1995, 0), (2204, 0), (2204, 474), (2118, 474), (2056, 452), (2056, 420), (2070, 400), (2006, 205), (1961, 90)]
LEFT = [(1172, 0), (1118, 98), (1100, 104), (1060, 90), (1000, 87), (945, 108), (905, 150), (882, 205), (886, 270), (912, 300), (957, 360), (957, 300), (960, 258), (990, 238), (1042, 272),
        (1028, 400), (1002, 520), (958, 622), (930, 700), (900, 1240)]
HOLE = [(1812, 0), (1990, 0), (1961, 30), (1961, 90), (2006, 205), (2032, 292), (1985, 265), (1900, 213), (1830, 160), (1757, 108), (1690, 42), (1712, 8), (1745, 8), (1770, 40), (1790, 94), (1806, 60)]


def get(u):
    return urllib.request.urlopen(urllib.request.Request(u, headers={"User-Agent": "Mozilla/5.0"}), timeout=40).read()


def grab(path):
    f = os.path.join(tempfile.mkdtemp(), "a.jpg")
    open(f, "wb").write(get(CDN + path))
    return f


def fetch():
    try:
        data = get(CDN + HERO)
    except OSError:                    # картинку перевидали під іншою адресою — питаємо в Steam нову
        q = json.dumps({"ids": [{"appid": APP}], "context": {"language": "english", "country_code": "US"}, "data_request": {"include_assets": True}})
        a = json.loads(get(API + urllib.request.quote(q)))["response"]["store_items"][0]["assets"]
        data = get(CDN + a.get("library_hero_2x", a["library_hero"]))
    f = os.path.join(tempfile.mkdtemp(), "hero.jpg")
    open(f, "wb").write(data)
    return f


def disc(im, out, inset=0):
    """кругла картинка з прозорим краєм"""
    n = im.shape[0]
    a = np.zeros((n, n), np.uint8)
    cv2.circle(a, (n // 2, n // 2), n // 2 - 1 - inset, 255, -1, cv2.LINE_AA)
    cv2.imwrite(out, np.dstack([im, a]))


def extras():
    """портрет Femme (обкладинка) і монета (знімок екрана) для мінігри на столі"""
    cap = cv2.imread(grab(CAPSULE))
    disc(cv2.resize(cap[70:320, 190:440], (256, 256), interpolation=cv2.INTER_AREA), OUT + "/femme.png")
    shot = cv2.imread(grab(SHOT))
    disc(cv2.resize(shot[268:370, 320:422], (128, 128), interpolation=cv2.INTER_CUBIC), OUT + "/coin.png")


def poly(p, inv=False):
    m = np.zeros((1240, 2204), np.uint8)
    cv2.fillPoly(m, [np.array(p, np.int32)], 255, cv2.LINE_AA)
    return 255 - m if inv else m


def snap(im, m, band=9):
    """підтягнути ручний контур до справжнього краю малюнка"""
    k = cv2.getStructuringElement(cv2.MORPH_ELLIPSE, (band, band))
    g = np.where(m > 127, cv2.GC_PR_FGD, cv2.GC_PR_BGD).astype(np.uint8)
    g[cv2.erode(m, k) > 127] = cv2.GC_FGD
    g[cv2.dilate(m, k) < 128] = cv2.GC_BGD
    cv2.setRNGSeed(1)
    cv2.grabCut(im, g, None, np.zeros((1, 65)), np.zeros((1, 65)), 3, cv2.GC_INIT_WITH_MASK)
    r = np.where((g == 1) | (g == 3), 255, 0).astype(np.uint8)
    r = cv2.morphologyEx(cv2.medianBlur(r, 7), cv2.MORPH_CLOSE, k)
    return cv2.GaussianBlur(r, (0, 0), 1.1)


def under(im, hide, keep, reach=70, skip=7):
    """домалювати те, що закривав ближчий предмет, на ширину руху (далі — м'яке продовження)"""
    k = cv2.getStructuringElement(cv2.MORPH_ELLIPSE, (skip, skip))
    hole = (cv2.dilate(hide, k) > 20) & (keep > 0)
    src = im.copy()
    known = (~hole & (keep > 200)).astype(np.uint8)
    d, lab = cv2.distanceTransformWithLabels(1 - known, cv2.DIST_L2, 5, labelType=cv2.DIST_LABEL_PIXEL)
    ys, xs = np.nonzero(known)
    lut = np.zeros((lab.max() + 1, 3), np.uint8)
    lut[lab[ys, xs]] = im[ys, xs]
    fill = lut[lab]
    soft = cv2.GaussianBlur(fill, (0, 0), 9)
    t = np.clip(d / reach, 0, 1)[..., None]
    src[hole] = (fill * (1 - t) * .4 + soft * (1 - (1 - t) * .4)).astype(np.uint8)[hole]
    return src


def main():
    f = sys.argv[1] if len(sys.argv) > 1 else fetch()
    im = cv2.imread(f)
    x0, y0, x1, y1 = CROP
    im = im[y0:y1, x0:x1]
    os.makedirs(OUT, exist_ok=True)
    bottle, glass = snap(im, poly(BOTTLE)), snap(im, poly(GLASS))
    fem = poly(LEFT + [(2204, 1240), (2204, 0)])
    fem = np.minimum(fem, poly(HOLE, True))
    fem = np.maximum(snap(im, fem), 0)
    front = np.maximum(bottle, glass)
    full = np.full_like(bottle, 255)
    bg = under(im, np.maximum(np.maximum(fem, bottle), glass), full, skip=27)          # 27 — разом із чорною обвідкою, щоб вона не розмазалась по бару
    body = np.maximum(fem, 0)
    fe = under(im, front, body)
    yy = np.linspace(0, 1, 1240)[:, None, None]
    shade = 1 - .62 * np.clip((yy - .60) / .40, 0, 1) ** 1.3         # донизу — темрява барної стійки: спокійніше під годинником панелей і вікнами
    planes = [(bg, full, .08, .92), (fe, body, .50, 1), (im, glass, .74, 1), (im, bottle, .94, 1)]
    comp, layers = None, []
    for i, (c, a, depth, k) in enumerate(planes):
        c = np.clip(c.astype(np.float32) * shade * k, 0, 255).astype(np.uint8)
        c = cv2.resize(c, (W, H), interpolation=cv2.INTER_AREA)
        a = cv2.resize(a, (W, H), interpolation=cv2.INTER_AREA)
        if i:
            c[a == 0] = 0
        cv2.imwrite(f"{OUT}/layer{i:02d}.png", c if i == 0 else np.dstack([c, a]), [cv2.IMWRITE_PNG_COMPRESSION, 6])
        al = a[..., None] / 255.
        comp = c.astype(np.float32) if i == 0 else comp * (1 - al) + c * al
        layers.append({"file": f"./assets/parallax_backgrounds/reflux/layer{i:02d}.png", "crop": True, "depth": depth})
    json.dump({"layers": layers, "strength": 24}, open(OUT + "/layers.json", "w"), indent=1)
    p = np.clip(comp, 0, 255).astype(np.uint8)[24:-24, 24:-24]
    cv2.imwrite(OUT + "/preview1080.png", p)
    cv2.imwrite(OUT + "/preview.png", p)
    cv2.imwrite(OUT + "/thumb.png", cv2.resize(p, (480, 270), interpolation=cv2.INTER_AREA))
    try:
        extras()
    except Exception as e:  # noqa: BLE001 — без портрета й монети гра малює прості
        print("портрет і монета:", e)
    try:
        subprocess.run([sys.executable, "-B", os.path.join(os.path.dirname(os.path.abspath(__file__)), "sfx_reflux.py")], timeout=150, check=True)
    except Exception as e:  # noqa: BLE001 — без трейлерів грають синтезовані звуки з sounds/reflux
        print("звуки:", e)
    # гру встановлено — її музика й справжні звуки, у фоні (хвилина-дві); нема — лишаються трейлери
    subprocess.Popen([sys.executable, "-B", os.path.join(os.path.dirname(os.path.abspath(__file__)), "game_reflux.py")], stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL, start_new_session=True)
    print("готово:", OUT)


if __name__ == "__main__":
    main()
