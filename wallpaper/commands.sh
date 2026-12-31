
#!/usr/bin/env bash

WALLPAPER="$1"
NEUTRAL_WALLPAPERS="$HOME/.config/quickshell/wallpaper/neutral-wallpapers.txt"

awww img "$WALLPAPER" -t wipe --transition-fps 90 --transition-angle 270 &
matugen image "$WALLPAPER" --source-color-index 0 -t scheme-smart &
wait

