#!/usr/bin/env python3
"""One picture in, a pile of transparent layers out. Made for wallpaper_parallax.

    python3 parallax.py photo.jpg --screen 1920x1200 -s 70 --anim
"""
# ZaZe0_NotO

import argparse
import json
import math
import os
import sys
from concurrent.futures import ThreadPoolExecutor

import cv2
import numpy as np
from scipy import ndimage

_MODEL = os.path.join(os.path.dirname(os.path.abspath(__file__)),
                      "models", "depth_anything_v2_small.onnx")

MEAN = np.array([0.485, 0.456, 0.406], dtype=np.float32)
STD = np.array([0.229, 0.224, 0.225], dtype=np.float32)
PATCH = 14
IN_SIZE = 518
MAX_SIDE = 74 * PATCH
PNG_PARAMS = [cv2.IMWRITE_PNG_COMPRESSION, 4]


class DepthEstimator:

    def __init__(self, model_path=_MODEL):
        # imported here, --depth-in works without it
        import onnxruntime as ort
        if not os.path.exists(model_path):
            sys.exit(f"No model here: {model_path}\n"
                     f"Download it (99 MB):\n  curl -L --create-dirs -o '{model_path}' https://huggingface.co/onnx-community/"
                     f"depth-anything-v2-small/resolve/main/onnx/model.onnx")
        wanted = ("CUDAExecutionProvider", "ROCMExecutionProvider",
                  "CPUExecutionProvider")
        avail = ort.get_available_providers()
        providers = [p for p in wanted if p in avail] or ["CPUExecutionProvider"]
        self.sess = ort.InferenceSession(model_path, providers=providers)

        inp = self.sess.get_inputs()[0]
        self.in_name = inp.name
        shp = inp.shape
        self.fixed = None
        if len(shp) == 4 and isinstance(shp[2], int) and isinstance(shp[3], int):
            self.fixed = (shp[3], shp[2])

    def _size_for(self, W, H):
        if self.fixed:
            return self.fixed
        s = IN_SIZE / min(W, H)
        w, h = W * s, H * s
        big = max(w, h)
        if big > MAX_SIDE:
            k = MAX_SIDE / big
            w, h = w * k, h * k

        def snap(v):
            return max(PATCH, int(round(v / PATCH)) * PATCH)
        return snap(w), snap(h)

    def _infer(self, rgb, size):
        w, h = size
        interp = cv2.INTER_AREA if w < rgb.shape[1] else cv2.INTER_CUBIC
        x = cv2.resize(rgb, (w, h), interpolation=interp).astype(np.float32) / 255.0
        x = ((x - MEAN) / STD).transpose(2, 0, 1)[None].astype(np.float32)
        out = self.sess.run(None, {self.in_name: x})[0]
        return np.squeeze(out).astype(np.float32)

    def predict(self, img_bgr, tta=False):
        H, W = img_bgr.shape[:2]
        rgb = cv2.cvtColor(img_bgr, cv2.COLOR_BGR2RGB)

        def run(size):
            d = self._infer(rgb, size)
            if tta:
                flipped = np.ascontiguousarray(rgb[:, ::-1])
                d = (d + self._infer(flipped, size)[:, ::-1]) / 2.0
            return d

        size = self._size_for(W, H)
        try:
            d = run(size)
        except Exception:
            if size == (IN_SIZE, IN_SIZE):
                raise
            print("  ! the model wants a fixed size, trying 518x518")
            d = run((IN_SIZE, IN_SIZE))
        d = np.ascontiguousarray(d, dtype=np.float32)
        # linear on purpose, cubic makes halos around things
        return cv2.resize(d, (W, H), interpolation=cv2.INTER_LINEAR)


def normalize_depth(d, gamma=1.0, equalize=False, orient="model"):
    H, W = d.shape
    if orient == "invert":
        d = -d
    elif orient == "auto":
        if d[:H // 6].mean() > d[-H // 6:].mean():
            d = -d
    lo, hi = np.percentile(d, 1), np.percentile(d, 99)
    if hi - lo < 1e-6:
        hi = lo + 1e-6
    d = np.clip((d - lo) / (hi - lo), 0, 1).astype(np.float32)
    if equalize:
        d8 = (d * 255).astype(np.uint8)
        d = cv2.equalizeHist(d8).astype(np.float32) / 255.0
    if gamma != 1.0:
        d = np.power(np.clip(d, 0.0, 1.0), gamma)
    return d


# He et al., pulls depth edges to the edges of the picture
def guided_filter(guide, src, radius, eps=1e-3):
    k = (2 * radius + 1, 2 * radius + 1)

    def box(x):
        return cv2.blur(x, k)

    mean_I, mean_p = box(guide), box(src)
    var_I = box(guide * guide) - mean_I * mean_I
    cov_Ip = box(guide * src) - mean_I * mean_p
    a = cov_Ip / (var_I + eps)
    b = mean_p - a * mean_I
    return box(a) * guide + box(b)


def refine_depth(img_bgr, D):
    gray = cv2.cvtColor(img_bgr, cv2.COLOR_BGR2GRAY).astype(np.float32) / 255.0
    r = max(4, img_bgr.shape[1] // 320)
    return np.clip(guided_filter(gray, D.astype(np.float32), r), 0.0, 1.0)


# the model blurs edges, and that blur becomes ugly threads in the middle layers.
# so every pixel on an edge picks a side, by color
def snap_edges(img_bgr, D, radius=None, min_jump=0.12, iters=2):
    H, W = D.shape
    if radius is None:
        radius = max(4, int(round(W / 160)))
    k = 2 * radius + 1
    ker = cv2.getStructuringElement(cv2.MORPH_ELLIPSE, (k, k))
    lab = cv2.cvtColor(img_bgr, cv2.COLOR_BGR2LAB).astype(np.float32)
    for _ in range(iters):
        dmax = cv2.dilate(D, ker)
        dmin = cv2.erode(D, ker)
        edge = (dmax - dmin) > min_jump
        if not edge.any():
            break
        mid = (dmax + dmin) * 0.5
        near = (D > mid).astype(np.float32)
        span = np.maximum(dmax - dmin, 1e-6)
        conf = np.abs(D - mid) / span
        wn = near * (conf > 0.3)
        wf = (1 - near) * (conf > 0.3)
        box = lambda x: cv2.boxFilter(x, -1, (k, k), normalize=False)
        sn, sf = box(wn), box(wf)
        cn = np.dstack([box(lab[..., c] * wn) for c in range(3)]) / np.maximum(sn, 1e-6)[..., None]
        cf = np.dstack([box(lab[..., c] * wf) for c in range(3)]) / np.maximum(sf, 1e-6)[..., None]
        dn = np.linalg.norm(lab - cn, axis=2)
        df = np.linalg.norm(lab - cf, axis=2)
        ok = edge & (sn > 2) & (sf > 2)
        D = D.copy()
        D[ok] = np.where(dn[ok] <= df[ok], dmax[ok], dmin[ok])
    return D


def fill_objects(D, threshold=0.5):
    near = D >= threshold
    if not near.any():
        return D
    D_out = D.copy()
    D_out[near] = float(D[near].mean())
    return D_out


def depth_thresholds(D, n_layers, split="uniform"):
    if split == "quantile":
        return np.quantile(D, np.linspace(0, 1, n_layers + 1))
    return np.linspace(0, 1, n_layers + 1)


def _reassign(labels, bad):
    if not bad.any() or bad.all():
        return labels
    _, idx = ndimage.distance_transform_edt(bad, return_indices=True)
    return labels[idx[0], idx[1]]


# threads and crumbs go to the nearest bigger layer
def clean_labels(labels, min_width, min_area):
    if min_width and min_width >= 3:
        k = min_width | 1
        ker = cv2.getStructuringElement(cv2.MORPH_ELLIPSE, (k, k))
        good = np.zeros(labels.shape, bool)
        for v in np.unique(labels):
            m = (labels == v).astype(np.uint8)
            good |= cv2.morphologyEx(m, cv2.MORPH_OPEN, ker) > 0
        labels = _reassign(labels, ~good)
    if min_area > 0:
        bad = np.zeros(labels.shape, bool)
        for v in np.unique(labels):
            m = (labels == v).astype(np.uint8)
            n, cc, stats, _ = cv2.connectedComponentsWithStats(m, connectivity=8)
            for c in range(1, n):
                if stats[c, cv2.CC_STAT_AREA] < min_area:
                    bad |= (cc == c)
        labels = _reassign(labels, bad)
    return labels


def make_labels(D, n_layers, split, min_width, min_area):
    ts = depth_thresholds(D, n_layers, split)
    labels = np.searchsorted(ts[1:-1], D, side="right").astype(np.uint8)
    labels = clean_labels(labels, min_width, min_area)
    used = [v for v in range(n_layers) if (labels == v).any()]
    remap = np.zeros(max(used) + 1, np.uint8)
    for i, v in enumerate(used):
        remap[v] = i
    return remap[labels], len(used)


# paints what you never saw: the part of a layer hidden behind closer ones
def extend_layer(img_bgr, own, region, margin, smooth):
    if not region.any():
        return img_bgr
    src = own
    er = max(2, img_bgr.shape[1] // 400)
    core = cv2.erode(own.astype(np.uint8),
                     cv2.getStructuringElement(cv2.MORPH_ELLIPSE, (2 * er + 1,) * 2)) > 0
    if core.sum() > 0.25 * own.sum():
        src = core
    dist, idx = ndimage.distance_transform_edt(~src, return_indices=True)
    near = img_bgr[idx[0], idx[1]]
    out = img_bgr.copy()
    if smooth > 0 and margin > 2:
        sig = max(1.0, margin / 3.0) * smooth
        blur = cv2.GaussianBlur(near, (0, 0), sig)
        t = np.clip(dist / max(1.0, margin), 0, 1)[..., None]
        mixed = near * (1 - t) + blur * t
        out[region] = np.clip(mixed[region], 0, 255).astype(np.uint8)
    else:
        out[region] = near[region]
    return out


def iter_layers(img_bgr, labels, n, layer_depths, strength, dilate_px=1,
                feather=0.8, smooth=1.0):
    H, W = img_bgr.shape[:2]
    d_max = max(layer_depths)
    ker = cv2.getStructuringElement(cv2.MORPH_ELLIPSE, (2 * dilate_px + 1,) * 2) if dilate_px > 0 else None

    for k in range(n):
        own = labels == k
        nearer = labels > k
        if k == 0:
            region = ~own
            margin = strength * 2
        else:
            margin = int(math.ceil(strength * (d_max - layer_depths[k]))) + dilate_px + 3
            if margin > 0 and nearer.any():
                grow = cv2.dilate(own.astype(np.uint8),
                                  cv2.getStructuringElement(cv2.MORPH_ELLIPSE, (2 * margin + 1,) * 2))
                region = (grow > 0) & nearer
            else:
                region = np.zeros_like(own)

        color = extend_layer(img_bgr, own, region, margin, smooth)

        if k == 0:
            alpha = np.full((H, W), 255, np.uint8)
        else:
            core = own.astype(np.uint8) * 255
            if ker is not None:
                core_d = cv2.dilate(core, ker)
            else:
                core_d = core
            soft = cv2.GaussianBlur(core_d, (0, 0), feather) if feather > 0 else core_d
            alpha = np.maximum(np.maximum(core, soft), region.astype(np.uint8) * 255)
        yield np.dstack([color, alpha])


# movie screenshots love black bars
def autocrop_black_borders(img, thr=12, max_frac=0.33):
    gray = cv2.cvtColor(img, cv2.COLOR_BGR2GRAY)
    H, W = gray.shape

    def uniform(a):
        return a.mean() < thr and a.std() < thr

    top = 0
    while top < H and uniform(gray[top]):
        top += 1
    bot = 0
    while bot < H - top and uniform(gray[H - 1 - bot]):
        bot += 1
    left = 0
    while left < W and uniform(gray[:, left]):
        left += 1
    right = 0
    while right < W - left and uniform(gray[:, W - 1 - right]):
        right += 1

    top = min(top, int(H * max_frac))
    bot = min(bot, int(H * max_frac))
    left = min(left, int(W * max_frac))
    right = min(right, int(W * max_frac))

    if (top or bot or left or right) and (H - bot - top) > 10 and (W - right - left) > 10:
        return img[top:H - bot, left:W - right]
    return img


def fit_to_size(img, tw, th):
    H, W = img.shape[:2]
    sa, ta = W / H, tw / th
    if sa > ta:
        nw = int(round(H * ta))
        x0 = (W - nw) // 2
        img = img[:, x0:x0 + nw]
    elif sa < ta:
        nh = int(round(W / ta))
        y0 = (H - nh) // 2
        img = img[y0:y0 + nh]
    interp = cv2.INTER_AREA if (tw < W or th < H) else cv2.INTER_CUBIC
    return cv2.resize(img, (tw, th), interpolation=interp)


def parse_wh(ap, s, name):
    try:
        w, h = (int(v) for v in s.lower().split("x"))
        if w <= 0 or h <= 0:
            raise ValueError
    except ValueError:
        ap.error(f"{name}: should be WxH, like 2120x1400")
    return w, h


def shift_layer(L, dx, dy):
    M = np.float32([[1, 0, dx], [0, 1, dy]])
    return cv2.warpAffine(L, M, (L.shape[1], L.shape[0]), flags=cv2.INTER_LINEAR,
                          borderMode=cv2.BORDER_REPLICATE)


# the same math as Parallax.qml, keep them in sync
def composite(layers, depths, nx, ny, strength, invert=False):
    sgn = 1 if invert else -1
    out = None
    for L, d in zip(layers, depths):
        S = shift_layer(L, sgn * nx * strength * d, sgn * ny * strength * d)
        a = S[:, :, 3:4].astype(np.float32) / 255.0
        rgb = S[:, :, :3].astype(np.float32)
        out = rgb if out is None else rgb * a + out * (1 - a)
    return np.clip(np.rint(out), 0, 255).astype(np.uint8)


def write_anim(path, layers, depths, strength, crop, fps=30, seconds=4):
    x0, y0, w, h = crop
    vw = cv2.VideoWriter(path, cv2.VideoWriter_fourcc(*"mp4v"), fps, (w, h))
    n = fps * seconds
    for i in range(n):
        t = 2 * math.pi * i / n
        fr = composite(layers, depths, math.cos(t), math.sin(t), strength)
        vw.write(fr[y0:y0 + h, x0:x0 + w])
    vw.release()


def main():
    ap = argparse.ArgumentParser(
        description="Cuts one picture into layers for a parallax wallpaper.",
        formatter_class=argparse.ArgumentDefaultsHelpFormatter)
    ap.add_argument("image", help="your picture (jpg/png/webp...)")
    ap.add_argument("-o", "--output", default=None,
                    help="output folder, named after the picture if not set")
    ap.add_argument("--model", default=_MODEL, help="path to the ONNX model")
    ap.add_argument("--depth-in", default=None, metavar="PNG",
                    help="your own depth map (white = close) instead of the model, "
                         "like _depth.png fixed in GIMP")
    ap.add_argument("-n", "--layers", type=int, default=10,
                    help="max number of layers, empty ones are skipped")
    ap.add_argument("-w", "--max-width", type=int, default=2560,
                    help="max width, when there is no --size or --screen")
    ap.add_argument("--size", default=None, metavar="WxH",
                    help="exact output size, like 1940x1220")
    ap.add_argument("--screen", default=None, metavar="WxH",
                    help="your screen, the output gets 2*strength extra on each axis")
    ap.add_argument("-s", "--strength", type=int, default=60,
                    help="px, keep it THE SAME as parallax.strength in settings.json, "
                         "it decides how much to paint behind the closer layers")
    ap.add_argument("--smooth", type=float, default=1.0,
                    help="softness of the painted parts (0 = nearest pixel, 2 = very soft)")
    ap.add_argument("--dilate", type=int, default=1,
                    help="overlap between layers, px (0-3)")
    ap.add_argument("--feather", type=float, default=0.8,
                    help="soft layer edges, px (0 = jagged)")
    ap.add_argument("--min-width", type=int, default=-1,
                    help="thinnest part of a layer, px (-1 = auto, 0 = off)")
    ap.add_argument("--min-area", type=float, default=0.0005,
                    help="smallest piece of a layer, as a part of the picture (0 = off)")
    ap.add_argument("--split", choices=["uniform", "quantile"], default="uniform",
                    help="split by equal depth or by equal number of pixels")
    ap.add_argument("--gamma", type=float, default=1.0,
                    help="depth gamma, below 1 pulls out far things")
    ap.add_argument("--equalize", action="store_true", help="stretch the depth if everything sticks together")
    ap.add_argument("--orient", choices=["model", "auto", "invert"], default="model",
                    help="model = trust the model, auto = guess by the "
                         "top and bottom of the picture, invert = flip it")
    ap.add_argument("--no-refine", action="store_true",
                    help="don't align depth edges with the picture")
    ap.add_argument("--no-snap", action="store_true",
                    help="don't snap depth edges to colors "
                         "(you will see thin outlines around things)")
    ap.add_argument("--tta", action="store_true",
                    help="run the mirrored picture too and average, twice as slow")
    ap.add_argument("--fill-holes", action="store_true",
                    help="make close things one solid layer, good for silhouettes")
    ap.add_argument("--fill-threshold", type=float, default=0.5,
                    help="what counts as close for --fill-holes")
    ap.add_argument("--anim", action="store_true",
                    help="save preview.mp4 to see how it moves")
    ap.add_argument("--path-prefix", default="./assets/parallax_backgrounds",
                    help="path prefix in layers.json, relative to shell.qml")
    ap.add_argument("--no-autocrop", action="store_true",
                    help="keep black bars on the sides")
    args = ap.parse_args()

    if args.layers < 2:
        ap.error("-n/--layers: at least 2, one layer is just a picture")
    if args.size and args.screen:
        ap.error("--size or --screen, not both")
    if not os.path.exists(args.image):
        sys.exit(f"No such file: {args.image}")

    target = None
    if args.screen:
        sw, sh = parse_wh(ap, args.screen, "--screen")
        target = (sw + 2 * args.strength, sh + 2 * args.strength)
    elif args.size:
        target = parse_wh(ap, args.size, "--size")

    outdir = args.output or os.path.splitext(os.path.basename(args.image))[0]

    print(f"Loading {os.path.basename(args.image)} ...")
    img = cv2.imread(args.image, cv2.IMREAD_COLOR)
    if img is None:
        sys.exit(f"Can't read the picture: {args.image}")
    if not args.no_autocrop:
        img = autocrop_black_borders(img)
    if target:
        img = fit_to_size(img, *target)
        print(f"  output size: {target[0]}x{target[1]}")
    elif img.shape[1] > args.max_width:
        s = args.max_width / img.shape[1]
        img = cv2.resize(img, (args.max_width, int(img.shape[0] * s)), interpolation=cv2.INTER_AREA)
    img = np.ascontiguousarray(img)
    H, W = img.shape[:2]

    if args.depth_in:
        print(f"Depth from {args.depth_in} ...")
        dm = cv2.imread(args.depth_in, cv2.IMREAD_UNCHANGED)
        if dm is None:
            sys.exit(f"Can't read the depth map: {args.depth_in}")
        if dm.ndim == 3:
            dm = cv2.cvtColor(dm[:, :, :3], cv2.COLOR_BGR2GRAY)
        dm = dm.astype(np.float32) / (65535.0 if dm.dtype == np.uint16 else 255.0)
        raw = cv2.resize(dm, (W, H), interpolation=cv2.INTER_LINEAR)
        D = normalize_depth(raw, args.gamma, args.equalize,
                            "invert" if args.orient == "invert" else "model")
    else:
        print(f"Guessing the depth ({W}x{H}) ...")
        est = DepthEstimator(args.model)
        D = normalize_depth(est.predict(img, tta=args.tta), gamma=args.gamma,
                            equalize=args.equalize, orient=args.orient)
    if not args.no_refine:
        D = refine_depth(img, D)
    if not args.no_snap:
        D = snap_edges(img, D)
    if args.fill_holes:
        D = fill_objects(D, args.fill_threshold)
    print(f"  depth range: {D.min():.3f}..{D.max():.3f}  "
          f"(top={D[:H // 6].mean():.3f} / bottom={D[-H // 6:].mean():.3f})")

    min_width = args.min_width if args.min_width >= 0 else max(5, int(round(W / 250)))
    labels, n = make_labels(D, args.layers, args.split, min_width, int(args.min_area * W * H))
    depths = [float(D[labels == k].mean()) for k in range(n)]
    depths = [round(min(1.0, max(0.0, d)), 3) for d in depths]
    if n < args.layers:
        print(f"  skipped the empty ones: {n} layers out of {args.layers}")

    os.makedirs(outdir, exist_ok=True)
    print(f"Saving {n} layers to {outdir}/ ...")

    layers = []
    futures = []
    with ThreadPoolExecutor() as ex:
        for i, L in enumerate(iter_layers(img, labels, n, depths, args.strength,
                                          dilate_px=args.dilate, feather=args.feather,
                                          smooth=args.smooth)):
            path = os.path.join(outdir, f"layer{i:02d}.png")
            futures.append((path, ex.submit(cv2.imwrite, path, L, PNG_PARAMS)))
            layers.append(L)
        cv2.imwrite(os.path.join(outdir, "_depth.png"), (D * 255).astype(np.uint8))
        cv2.imwrite(os.path.join(outdir, "preview.png"),
                    composite(layers, depths, 0, 0, args.strength))

    failed = [p for p, f in futures if not f.result()]
    if failed:
        sys.exit("Can't write: " + ", ".join(failed))

    name = os.path.basename(os.path.normpath(outdir))
    snippet = {"layers": [{"file": f"{args.path_prefix.rstrip('/')}/{name}/layer{i:02d}.png",
                           "crop": True, "depth": depths[i]} for i in range(n)],
               "strength": args.strength}
    with open(os.path.join(outdir, "layers.json"), "w", encoding="utf-8") as f:
        json.dump(snippet, f, ensure_ascii=False, indent=2)

    if args.anim:
        print("Making preview.mp4 ...")
        s = args.strength
        crop = (s, s, W - 2 * s, H - 2 * s) if W > 4 * s and H > 4 * s else (0, 0, W, H)
        write_anim(os.path.join(outdir, "preview.mp4"), layers, depths, s, crop)

    print("Done. Depths: " + ", ".join(f"{i}:{d:.2f}" for i, d in enumerate(depths)))
    print(f"  paste {outdir}/layers.json into settings.json")


if __name__ == "__main__":
    main()
