#!/usr/bin/env bash
# if you picked "Shut down" by accident, it's not my fault

chosen=$(printf 'Log out\nShut down\nReboot\n' | wofi --dmenu --prompt "Power" --width 320 --height 230)

case "$chosen" in
    "Log out") hyprctl dispatch exit || hyprctl dispatch 'hl.dsp.exit()' ;;
    "Shut down") systemctl poweroff ;;
    "Reboot") systemctl reboot ;;
esac
