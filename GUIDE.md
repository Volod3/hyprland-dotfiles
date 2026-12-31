# Guide

How to use all this, change it and not break it. Or break it, that's fine too, see [Something broke](#something-broke).

- [Basics](#basics)
- [Keybinds and waybar](#keybinds-and-waybar)
- [Changing settings](#changing-settings)
- [Wallpaper](#wallpaper)
- [Side panel](#side-panel)
- [System panel](#system-panel)
- [Calendar](#calendar)
- [Pet](#pet)
- [Something broke](#something-broke)

## Basics

Every folder is its own program. Start one:

```sh
qs -p ~/.config/quickshell/sidepanel/shell.qml
```

Talk to one that is already running:

```sh
qs -p ~/.config/quickshell/sidepanel/shell.qml ipc call sidepanel toggle
```

Same thing for `sysmon`, `calendar` and `pet`, just change both names. A panel has to be running before you can toggle it, so put them in autostart ([README](README.md#install)).

Stop one:

```sh
qs kill -p ~/.config/quickshell/sidepanel/shell.qml
```

## Keybinds and waybar

`hyprland.conf`:

```ini
bind = SUPER, A, exec, qs -p ~/.config/quickshell/sidepanel/shell.qml ipc call sidepanel toggle
bind = SUPER, S, exec, qs -p ~/.config/quickshell/sysmon/shell.qml ipc call sysmon toggle
bind = SUPER, C, exec, qs -p ~/.config/quickshell/calendar/shell.qml ipc call calendar toggle
```

If your config is `hyprland.lua`:

```lua
hl.bind("SUPER + A", hl.dsp.exec_cmd("qs -p ~/.config/quickshell/sidepanel/shell.qml ipc call sidepanel toggle"))
```

Calendar on the waybar clock:

```json
"clock": {
  "on-click": "qs -p ~/.config/quickshell/calendar/shell.qml ipc call calendar toggle"
}
```

## Changing settings

| module | file |
|---|---|
| wallpaper | `wallpaper_parallax/settings.json` |
| side panel | `sidepanel/sidepanel.json` |
| system panel | `sysmon/sysmon.json` |
| calendar | `calendar/calendar.json` |
| pet | `pet/pet.json` |
| editor | `jsonedit/config.json` |

Save the file and the module picks it up, no restart. Comments and trailing commas are allowed. If you make a mistake, the old settings stay until you fix it.

Changed a `.qml` file? Then restart that module.

### With the editor

```sh
qs -p ~/.config/quickshell/jsonedit/shell.qml
```

Or straight into a file:

```sh
JSONEDIT_FILE=~/.config/quickshell/pet/pet.json qs -p ~/.config/quickshell/jsonedit/shell.qml
```

`Ctrl+S` saves, `Ctrl+O` opens, `Ctrl+F` searches. Before saving it puts a copy next to the file, with `.bak` at the end.

## Wallpaper

### Your own picture

One picture is enough:

```json
"layers": [
  { "file": "~/Pictures/wallpaper.jpg", "crop": true }
]
```

For real parallax you need a few transparent PNGs of the same size, far to near:

```json
"layers": [
  { "file": "~/Pictures/city/sky.png",    "crop": true },
  { "file": "~/Pictures/city/clouds.png", "crop": true, "speed": 8 },
  { "file": "~/Pictures/city/houses.png", "crop": true }
]
```

No layers? [parallax_generator](parallax_generator/README.md) cuts them out of any picture.

`speed` makes a layer drift by itself. `strength` is how far things move, `0` stops the parallax. `depth` from 0 to 1 sets how much one layer moves, without it the order decides.

Have fewer layers than I do? Then lower `atLayer` and `afterLayer` of the clock, player, visualizer and lyrics. Layers count from 0.

### Clock between the mountains

`"atLayer": 1` puts the clock on layer 1, so everything closer covers it. This is the best part of the whole thing, play with it.

### Visualizer

Change `visualizer.style`:

`bars` `wave` `blocks` `dots` `lollipop` `circle` `ribbons` `strings` `guitar`

- Colors are in `bars`. `"colorMode": "frequency"` fades from bass to highs.
- `scroll` makes the bars run across the screen.
- `silence` hides it when nothing plays.
- Too heavy? Turn off `glow` and lower `bars.count`.

### Player and lyrics

- Scroll over the card to change the volume.
- Hold the fold button for a second to fold all cards.
- Lyrics too early or too late? `lyrics.sync.offsetMs`, plus is earlier.
- `"mode": "line"` in `lyrics.layout` shows one line at a time.

### Gifs and videos on the desktop

Set `widgets.enabled` to `true` and add things to `items`:

```json
{
  "type": "image",
  "source": "~/Pictures/cat.gif",
  "x": 1500, "y": 900, "height": 200,
  "atLayer": 7,
  "onClick": { "left": "notify-send meow" }
}
```

### Hide the cursor

Uncomment `cursor` at the end of the file. `idle` hides it when you don't move, `hidden` always. It works over the wallpaper only.

## Side panel

- Your picture is `~/.face`, or set `user.avatar`. Gifs work.
- Left click on a tile switches it, right click opens its settings if it has any.
- Right click an app to pin or unpin it.
- Start typing to search, `Enter` runs the app, `Esc` closes.
- The little tab on the side folds the app column.
- The Power tile switches the power profile: balanced, performance, power saver.

### Your own tile

Add it to `presets`:

```json
"night": {
  "title": "Night light",
  "icon": "\uf186",
  "align": "center",
  "stateCmd": "pgrep -x hyprsunset >/dev/null && echo on || echo off",
  "toggleCmd": "pkill -x hyprsunset || setsid -f hyprsunset -t 4500"
}
```

and then to `items`:

```json
{ "id": "night", "row": 5, "col": 1, "span": 4 }
```

Icons are from [Nerd Fonts](https://www.nerdfonts.com/cheat-sheet).

### Your own slider

Put it next to `"volume"`, `"mic"` and `"brightness"`. This one is for the keyboard light:

```json
{
  "type": "custom", "icon": "\uf11c", "min": 0, "max": 100,
  "getCmd": "brightnessctl -d '*kbd_backlight' -m | cut -d, -f4 | tr -d %",
  "setCmd": "brightnessctl -d '*kbd_backlight' set {value}%"
}
```

## System panel

- Graphs need the collector: `sysmon/sysmon-history.sh` in autostart.
- Remove a name from `sections` and that part is gone.
- `CPU` and `Memory` buttons change the list of processes.
- "kept awake by" shows which programs don't let your NVIDIA card sleep. Good for finding what eats the battery.
- No temperature? Change the path in `sensors.cpuTemp`, the default is for Intel.

## Calendar

| key | what |
|---|---|
| wheel, `←` `→` | months |
| `↑` `↓` | years |
| `Space` | today |
| `Esc` | close |

Your own dates go to `holidays.my`:

```json
"my": [
  { "date": "02-14", "name": "Valentine's Day", "color": "#f38ba8" },
  { "date": "2027-06-01", "name": "Vacation!!!" }
]
```

`MM-DD` repeats every year, `YYYY-MM-DD` happens once. The holidays in `list` are Ukrainian, change them to yours. Easter is the Orthodox one, `"easter": false` turns it off.

## Pet

- Click to pet it.
- Drag and throw it. Hard to the side and it takes you to the next workspace. Annoying? `"allowSwitch": false` in `workspaces`.
- Right click for the menu.
- It walks on top of your windows.

It is in hardcore mode by default: throw it into a wall too hard and it falls to pieces. `Hide` in the menu does the same, yes. Set `"peaceful": true` if you are a good person.

From the terminal:

```sh
pet() { qs -p ~/.config/quickshell/pet/shell.qml ipc call pet "$@"; }

pet say "hello"
pet timer 25
pet action dance
pet ask "how are you?"
```

Actions: `poke` `dance` `sleep` `wake` `hop` `flip` `shatter` `travel`

### Another character

Put your gifs into `pet/sprites` and change the paths in `sprites`. If your picture looks right, remove `"facing": "left"`. For normal art (not pixels) remove `pixelArt` too.

Sounds go to `pet/sounds`:

```json
"onPick": { "volume": 0.4, "files": ["sounds/meow1.ogg", "sounds/meow2.ogg", "random"] }
```

### Brain

```sh
ollama pull qwen3.5:4b
```

Any other model works too, write its name in `brain.model`. `brain.system` changes the character. `autonomy.actions` is what it can do by itself, `commands` are the only programs it can open.

The chat is saved to `pet/chat_history.json`. Clear it from the menu.

## Something broke

See what it complains about:

```sh
qs log -p ~/.config/quickshell/sidepanel/shell.qml
```

| problem | try |
|---|---|
| squares instead of icons | install JetBrainsMono Nerd Font |
| panel doesn't open | is it running? `pgrep -af "qs -p"` |
| empty graphs | start `sysmon-history.sh` |
| no visualizer | install `cava`, play something |
| the clock disappeared | its layer is too low, raise `atLayer` |
| pet doesn't answer | `systemctl status ollama` |
| a tile does nothing | run its command in a terminal |

Update: pull the repo, then copy only the module you want. Keep your json somewhere first, the new one will replace it.

```sh
cd my-hyprland-qs-config && git pull
cp ~/.config/quickshell/calendar/calendar.json ~/calendar.json.mine
cp -r calendar ~/.config/quickshell/
```
