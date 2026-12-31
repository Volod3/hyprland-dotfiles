#!/usr/bin/env bash
# Honestly? I don't recommend installing this automatically.
# Do it by hand: copy one folder, run it, open its json, change something, break it, fix it.
# That's how I learned all this, and that's how it becomes your config and not a copy of mine.
# GUIDE.md will help. But if you are in a hurry, fine, here is the script.
#
#   ./install.sh                     everything
#   ./install.sh calendar sysmon     only these
#   ./install.sh --check             only look for missing programs
#   ./install.sh --yes               don't ask

all=(wallpaper_parallax sidepanel sysmon calendar pet jsonedit)
src=$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd) || exit 1
dst="$HOME/.config/quickshell"
backup="$HOME/.config/quickshell-backup-$(date +%Y%m%d-%H%M%S)"

yes=0 check=0 pick=()
for a in "$@"; do
    case "$a" in
        -y|--yes) yes=1 ;;
        --check) check=1 ;;
        -h|--help) sed -n '2,/^$/s/^# \{0,1\}//p' "$0"; exit 0 ;;
        *)
            [[ " ${all[*]} " == *" $a "* ]] || { echo "no such module: $a (have: ${all[*]})"; exit 1; }
            pick+=("$a") ;;
    esac
done
(( ${#pick[@]} )) || pick=("${all[@]}")
has() { [[ " ${pick[*]} " == *" $1 "* ]]; }

need=() extra=()
want() { command -v "$2" >/dev/null 2>&1 || eval "$1+=(\"\$3\")"; }

want need qs quickshell
want need hyprctl hyprland
fc-list 2>/dev/null | grep -qi 'JetBrainsMono Nerd' || need+=(ttf-jetbrains-mono-nerd)
if has wallpaper_parallax; then
    want need cava cava
    fc-list 2>/dev/null | grep -qi 'URW Gothic' || extra+=(gsfonts)
    [ -d /usr/lib/qt6/qml/QtMultimedia ] || extra+=(qt6-multimedia)
fi
if has sidepanel; then
    want need wpctl wireplumber
    want need brightnessctl brightnessctl
    want need powerprofilesctl power-profiles-daemon
    want need nmcli networkmanager
    want need wofi wofi
    want extra bluetoothctl bluez-utils
    want extra hyprshot hyprshot
    want extra xdg-user-dir xdg-user-dirs
    want extra swaync-client swaync
    want extra pavucontrol pavucontrol
    want extra nm-connection-editor nm-connection-editor
    want extra blueman-manager blueman
fi
if has sysmon; then
    want extra kitty kitty
    want extra htop htop
fi
if has pet; then
    want extra pw-play pipewire-audio
    want extra notify-send libnotify
    want extra ollama ollama
    want extra grim grim
fi

(( ${#need[@]} )) && printf 'you need these:\n  sudo pacman -S --needed %s\n\n' "${need[*]}"
(( ${#extra[@]} )) && printf 'nice to have, things work without them:\n  sudo pacman -S --needed %s\n\n' "${extra[*]}"
(( ${#need[@]} + ${#extra[@]} )) || printf 'all programs are here\n\n'
(( check )) && exit 0

if [ "$src" = "$(readlink -f "$dst")" ]; then
    echo "you are already in $dst, nothing to copy"
    exit 0
fi

echo "I'd rather you did this by hand, you would learn more."
echo "will copy to $dst: ${pick[*]}"
echo "your old folders with the same names go to $backup"
if (( ! yes )); then
    read -r -p "still want it? [y/N] " ok || ok=n
    [[ $ok == [yY]* ]] || { echo "good choice. start with GUIDE.md"; exit 0; }
fi

mkdir -p "$dst" || exit 1
for m in "${pick[@]}"; do
    if [ -e "$dst/$m" ]; then
        mkdir -p "$backup" && mv "$dst/$m" "$backup/" || { echo "can't back up $m, stopping"; exit 1; }
    fi
    cp -r "$src/$m" "$dst/" || { echo "can't copy $m, stopping"; exit 1; }
    echo "  $m"
done

echo
echo "done. try:"
for m in "${pick[@]}"; do echo "  qs -p ~/.config/quickshell/$m/shell.qml"; done
echo
echo "autostart and keybinds are up to you, see GUIDE.md. I don't touch your hyprland config."
