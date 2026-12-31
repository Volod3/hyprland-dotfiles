<div align="center">

# My Hyprland QS config

**moving wallpaper** · a few panels · one cat

</div>

<img src="screenshots/wave.gif" width="100%" alt="wallpaper">

| Guitar | Ribbons |
|---|---|
| ![](screenshots/guitar.gif) | ![](screenshots/ribbons.gif) |
| **Circle** | **Bars** |
| ![](screenshots/circle.jpg) | ![](screenshots/bars.jpg) |

| Side panel | System |
|---|---|
| ![](screenshots/sidepanel.png) | ![](screenshots/sysmon.png) |

| Calendar | Player on the wallpaper |
|---|---|
| <img src="screenshots/calendar.png" width="280"> | ![](screenshots/desktop.jpg) |

<img src="screenshots/pet.gif" width="100%" alt="the cat">

Only the mountains are included, the other wallpapers here are just for show.

I started on KDE, then moved to Hyprland, then a friend showed me Quickshell and it got out of hand. This is what I use every day.

## What's inside

| folder | what it does |
|---|---|
| `wallpaper_parallax` | layered wallpaper that follows the cursor, with a clock, music player, synced lyrics and a cava visualizer |
| `sidepanel` | quick settings, sliders, player and an app launcher |
| `sysmon` | who is eating your cpu, gpu and battery |
| `calendar` | month view, Ukrainian holidays, moon phase |
| `pet` | a cat that walks on your windows. Can talk through a local Ollama model |
| `jsonedit` | small editor for all the json configs here |
| [`parallax_generator`](parallax_generator/README.md) | python script, cuts any picture into layers for the wallpaper |

Every module runs on its own, take only what you like.

## Dependencies

Package names are for Arch. `./install.sh --check` shows what you are missing.

**For everything:** `hyprland` `quickshell` `ttf-jetbrains-mono-nerd`

| module | needs | nice to have |
|---|---|---|
| `wallpaper_parallax` | `cava` | `gsfonts` (clock font), `qt6-multimedia` (video widgets), `mpv` (sound in the example widget) |
| `sidepanel` | `wireplumber` `networkmanager` `brightnessctl` `power-profiles-daemon` `wofi` `util-linux` | `bluez-utils` `blueman` `nm-connection-editor` `pavucontrol` `swaync` `hyprshot` `xdg-user-dirs` `qt6-imageformats` (webp avatar) |
| `sysmon` | `bash` `gawk` `util-linux` | `nvidia-utils` (NVIDIA only), `kitty` and `htop` (the button) |
| `calendar` | nothing | |
| `pet` | nothing | `ollama` (brain), `grim` (lets it see the screen), `pipewire-audio` (sounds), `libnotify` (timer) |
| `jsonedit` | nothing | |
| `parallax_generator` | `python` `python-onnxruntime-cpu` `python-opencv` `python-numpy` `python-scipy` | or use a venv, see its [README](parallax_generator/README.md) |

The right click menu of the pet and its `commands` also mention `kitty`, `htop`, `dolphin` and `zed`. Change them to what you use.

## Install

I don't recommend installing it automatically. Do it yourself: take one folder, run it, open its json and change things. You will understand how it works, and it will be your config, not a copy of mine.

```sh
git clone https://github.com/ZaZe0/my-hyprland-qs-config.git
mkdir -p ~/.config/quickshell
cp -r my-hyprland-qs-config/calendar ~/.config/quickshell/
qs -p ~/.config/quickshell/calendar/shell.qml
```

Then the next one. If you already have a folder with the same name, back it up first.

<details>
<summary>I'm lazy, give me the script</summary>

```sh
cd my-hyprland-qs-config
./install.sh                    # everything
./install.sh calendar sysmon    # only these
```

It asks first, moves your old folders to `~/.config/quickshell-backup-<date>` and copies the new ones. It doesn't install packages and doesn't touch your Hyprland config.

</details>

Autostart in `hyprland.conf`:

```ini
exec-once = qs -p ~/.config/quickshell/wallpaper_parallax/shell.qml
exec-once = qs -p ~/.config/quickshell/sidepanel/shell.qml
exec-once = qs -p ~/.config/quickshell/sysmon/shell.qml
exec-once = ~/.config/quickshell/sysmon/sysmon-history.sh
exec-once = qs -p ~/.config/quickshell/calendar/shell.qml
exec-once = qs -p ~/.config/quickshell/pet/shell.qml
```

Open a panel (works for `sidepanel`, `sysmon`, `calendar` and `pet`):

```sh
qs -p ~/.config/quickshell/sidepanel/shell.qml ipc call sidepanel toggle
```

## Settings

Each module has a json file with comments. Save it and it reloads.

Keybinds, your own wallpapers and tiles, how to throw the cat: **[read the guide](GUIDE.md)**.

Want another language? Most of the calendar and sysmon texts are in the json, the rest is in the qml.

The pet's brain is on by default and only talks to Ollama on your own machine. Turn it off with `"brain": { "enabled": false }`.

## Thanks

- [Quickshell](https://quickshell.org), none of this exists without it
- [Hyprland](https://hyprland.org)
- [Arch Linux](https://archlinux.org), come on, he's the boss here. We all just live in his `pacman -Syu`
- [cava](https://github.com/karlstav/cava) for the visualizer data
- [LRCLIB](https://lrclib.net) for free synced lyrics
- [Ollama](https://ollama.com) for the cat's brain
- [Nerd Fonts](https://www.nerdfonts.com) for the icons
- [Depth Anything V2](https://github.com/DepthAnything/Depth-Anything-V2) for the depth in `parallax_generator`
- the friend who told me to try Quickshell

The wallpapers, the gif and the sound in `wallpaper_parallax/assets` belong to their authors. If something is yours, open an issue and I'll add your name or remove it.

## License

GPL-3.0-or-later, see [LICENSE](LICENSE).

<sub>by ZaZe0_NotO</sub>
