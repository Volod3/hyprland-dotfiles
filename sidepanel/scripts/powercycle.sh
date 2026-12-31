#!/usr/bin/env bash
# balanced -> performance -> power-saver -> again

case "$(powerprofilesctl get)" in
    balanced)    next=performance ;;
    performance) next=power-saver ;;
    *)           next=balanced ;;
esac

powerprofilesctl set "$next" || powerprofilesctl set balanced
