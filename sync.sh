#!/usr/bin/env bash
# sync.sh — скопіювати поточні конфіги з ~/.config у цей репозиторій (перед комітом).
#   ./sync.sh          копіює, прибирає резервні копії / кеші / особисте, показує git status
set -euo pipefail
REPO="$(cd "$(dirname "$0")" && pwd)"
DIRS=(hypr waybar kitty fish bash fastfetch swaync wofi wlogout cava btop mpv quickshell-settings
      quickshell-launcher quickshell-cc theme-switch wallpapers_QS gtk-3.0 gtk-4.0)

for d in "${DIRS[@]}"; do
    [ -d "$HOME/.config/$d" ] || continue
    rm -rf "$REPO/.config/$d"
    cp -a "$HOME/.config/$d" "$REPO/.config/"
done
cp -a "$HOME/.config/mimeapps.list" "$HOME/.config/chrome-flags.conf" "$REPO/.config/" 2>/dev/null || true
for f in claude-phone.service ambilight.service; do
    [ -f "$HOME/.config/systemd/user/$f" ] && cp -a "$HOME/.config/systemd/user/$f" "$REPO/.config/systemd/user/"
done
cp -a "$HOME/.local/share/icons/Glass" "$HOME/.local/share/icons/Minimal" "$REPO/.local/share/icons/" 2>/dev/null || true

mkdir -p "$REPO/.local/bin" && cp -a "$HOME/.local/bin/ambilight" "$REPO/.local/bin/" 2>/dev/null || true      # підсвітка; drm2hyperion збирається з wallpapers_QS/system/drm2hyperion.c
mkdir -p "$REPO/.local/share/fonts" && cp -a "$HOME/.local/share/fonts/nshell" "$REPO/.local/share/fonts/" 2>/dev/null || true
mkdir -p "$REPO/.local/share/fonts/clock" && cp -a "$HOME/.local/share/fonts/clock/Comfortaa"* "$REPO/.local/share/fonts/clock/" 2>/dev/null || true      # решта — старі, оболонка їх не бере

cd "$REPO/.config"
rm -rf wallpapers_QS/sounds/original    # звуки гри належать її авторам: їх нарізає tools/themes/sfx_reflux.py
rm -rf wallpapers_QS/bg_pet/own          # свої картинки пета — не для публікації
rm -rf wallpapers_QS/bg_pet/cast wallpapers_QS/bg_pet/wear.json      # намальовані персонажі й вибір — їх робить tools/pet-build на кожному ПК
rm -rf wallpapers_QS/bg_pet/make/node_modules wallpapers_QS/bg_pet/make/work wallpapers_QS/bg_pet/make/out.js
rm -rf wallpapers_QS/sounds/custom      # власні звуки користувача — не для публікації
rm -rf wallpapers_QS/bg_parallax_MDRG/assets/parallax_backgrounds/reflux      # арт гри належить її авторам: його завантажує tools/themes/gen_reflux.py
# резервні копії, кеші, логи, особисте
find . \( -name '*.before*' -o -name '*.bak' -o -name '*.bak.*' -o -name '*-bak' -o -name '*.zip' -o -name '*.tmp' \
          -o -name '*.pyc' -o -name '*.onnx' -o -name 'chat_history*' -o -name '*.log' -o -name 'fish_variables' \
          -o -name '.qmlls.ini' -o -name 'brave-api-key' -o -name 'touchpad.lua' -o -name 'build.py.glass' -o -name 'popctl.v1' -o -name '*.full.webp' -o -path './hypr/hyprland.conf' \) -delete
find . -type d \( -name __pycache__ -o -name logs -o -name state -o -name backup -o -name old -o -name cache \) -prune -exec rm -rf {} +
cd "$REPO"
git status --short | head -40
