# parallax_generator

One picture in, a pile of transparent layers for `wallpaper_parallax` out.

![picture and its depth](../screenshots/generator.jpg)

![how it moves](../screenshots/generator.gif)

It guesses the depth with [Depth Anything V2](https://github.com/DepthAnything/Depth-Anything-V2), cuts the picture into layers and paints what was hidden behind the closer ones, so there are no holes when things move. Works offline, no GPU needed.

## Setup

```sh
cd parallax_generator
python3 -m venv .venv
.venv/bin/pip install -r requirements.txt
curl -L --create-dirs -o models/depth_anything_v2_small.onnx \
  https://huggingface.co/onnx-community/depth-anything-v2-small/resolve/main/onnx/model.onnx
```

The model is 99 MB, that's why it is not in the repo.

On Arch you can skip the venv: `sudo pacman -S python-onnxruntime-cpu python-opencv python-numpy python-scipy`, then use `python3` instead of `.venv/bin/python`.

## Use

```sh
.venv/bin/python parallax.py ~/Pictures/photo.jpg --screen 1920x1200 -s 70 --anim \
  -o ~/.config/quickshell/wallpaper_parallax/assets/parallax_backgrounds/photo
```

`--screen` is your resolution, `-s` is `parallax.strength` from `settings.json`. Keep them the same, or you may see the edges of the painted parts.

| file | what |
|---|---|
| `layer00.png` ... | layers, far to near |
| `layers.json` | `layers` and `strength`, paste them into `parallax` in `settings.json` |
| `preview.png` | all layers together |
| `preview.mp4` | how it moves, only with `--anim` |
| `_depth.png` | the depth map, white is close |

Then check `atLayer` and `afterLayer` of the clock and the rest, the number of layers is different now.

## Looks wrong?

| problem | try |
|---|---|
| something is too close or too far | fix `_depth.png` in GIMP and run again with `--depth-in photo/_depth.png` |
| things break into pieces | fewer layers, `-n 5`, or a smaller `-s` |
| everything is in one or two layers | `--equalize` or `--split quantile` |
| jagged edges | `--feather 1.5` |
| dark silhouette with holes | `--fill-holes` |

The rest is in `--help`.

Best pictures have clear depth: sky, mountains, something close. A flat wall will stay a flat wall.

<sub>Photo in the example: Fabrizio Conti, Unsplash. The model is Apache-2.0 and downloaded separately.</sub>
