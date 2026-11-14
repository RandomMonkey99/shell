#!/usr/bin/env bash
set -euo pipefail

wallpaper_dir="${HOME}/.config/wallpaper"
cache_dir="${wallpaper_dir}/.thumb-cache"

mkdir -p "$cache_dir"

find "$wallpaper_dir" -maxdepth 1 -type f \
    \( -iname '*.png' -o -iname '*.jpg' -o -iname '*.jpeg' \
       -o -iname '*.webp' -o -iname '*.bmp' -o -iname '*.gif' \
       -o -iname '*.avif' \) -print0 |
while IFS= read -r -d '' image; do
    name="$(basename "$image")"
    thumbnail="${cache_dir}/${name}.jpg"

    # Rebuild only if missing or the original wallpaper has changed.
    if [[ ! -f "$thumbnail" || "$image" -nt "$thumbnail" ]]; then
        magick "${image}[0]" \
            -auto-orient \
            -thumbnail '320x180^' \
            -gravity center \
            -extent 320x180 \
            -strip \
            -quality 82 \
            "$thumbnail"
        printf 'Created thumbnail: %s\n' "$name"
    fi
done

