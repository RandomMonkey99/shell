
#!/usr/bin/env bash

WALLPAPER="$1"
NEUTRAL_WALLPAPERS="$HOME/.config/quickshell/wallpaper/neutral-wallpapers.txt"

if [[ -z "$WALLPAPER" || ! -f "$WALLPAPER" ]]; then
    echo "Error: Invalid wallpaper path: $WALLPAPER" >&2
    exit 1
fi

if [[ -f "$NEUTRAL_WALLPAPERS" ]] &&
   grep -Fxq -- "$WALLPAPER" "$NEUTRAL_WALLPAPERS"; then

    matugen image "$WALLPAPER" -t scheme-neutral --source-color-index 0
else
    matugen image "$WALLPAPER" --source-color-index 0
fi

