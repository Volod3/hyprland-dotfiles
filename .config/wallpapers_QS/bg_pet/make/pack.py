# pack.py РОБОЧА ВИХІД ХТО — кадри → анімовані webp і skin.json для пета
import glob, json, os, shutil, sys
from concurrent.futures import ProcessPoolExecutor
from PIL import Image
W, OUT, WHO = sys.argv[1:4]
def one(d):
    m = os.path.basename(d)[2:]; fs = [Image.open(p).convert("RGBA") for p in sorted(glob.glob(d + "/*.png"))]; b = None
    for f in fs:
        x = f.getchannel("A").getbbox(); b = x if not b else (min(b[0], x[0]), min(b[1], x[1]), max(b[2], x[2]), max(b[3], x[3]))
    c = [f.crop(b) for f in fs]
    c[0].save(f"{OUT}/{m}.webp", save_all=True, append_images=c[1:], duration=33, loop=0, quality=88, method=3)
    return m, {"file": m + ".webp", "w": b[2] - b[0], "h": b[3] - b[1], "ax": 280 - b[0], "ay": 564 - b[1], "still": False}
if __name__ == "__main__":
    meta = json.load(open(os.path.join(os.path.dirname(os.path.abspath(__file__)), "cast.json")))[WHO]
    shutil.rmtree(OUT, ignore_errors=True); os.makedirs(OUT)
    with ProcessPoolExecutor(min(4, os.cpu_count() or 1)) as ex: M = dict(ex.map(one, sorted(glob.glob(W + "/f_*"))))
    json.dump({"on": True, "id": WHO, "name": meta["name"], "names": meta.get("names", {}), "left": False, "rendered": True, "tall": M["idle"]["h"],
               "character": meta["character"], "moods": M}, open(OUT + "/skin.json", "w"), ensure_ascii=False, indent=1)
    shutil.rmtree(W, ignore_errors=True)
    print(WHO, {k: (v["w"], v["h"]) for k, v in M.items()})
