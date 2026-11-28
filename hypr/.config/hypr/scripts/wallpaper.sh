#!/usr/bin/env bash
set -euo pipefail

STATE_DIR="${XDG_STATE_HOME:-$HOME/.local/state}/wallpaper"
STATE_FILE="$STATE_DIR/current"
WALLPAPER_DIRS=(
    "${WALLPAPER_DIR:-$HOME/.config/hypr/wallpapers}"
    "$HOME/Pictures/wallpapers"
)

TRANSITION_FPS="${AWWW_TRANSITION_FPS:-90}"
TRANSITION_DURATION="${AWWW_TRANSITION_DURATION:-0.8}"
TRANSITION_BEZIER="${AWWW_TRANSITION_BEZIER:-.25,1,.5,1}"

ensure_daemon() {
    if ! pgrep -x awww-daemon >/dev/null 2>&1; then
        awww-daemon >/dev/null 2>&1 &
        disown
        for _ in $(seq 1 30); do
            if awww query >/dev/null 2>&1; then
                break
            fi
            sleep 0.1
        done
    fi
}

list_wallpapers() {
    local dir
    for dir in "${WALLPAPER_DIRS[@]}"; do
        [ -d "$dir" ] || continue
        find -L "$dir" -maxdepth 2 -type f \
            \( -iname '*.png' -o -iname '*.jpg' -o -iname '*.jpeg' -o -iname '*.webp' -o -iname '*.gif' -o -iname '*.avif' \)
    done | sort -u
}

apply_wallpaper() {
    local img="$1"
    local transition="${2:-grow}"

    if [ ! -f "$img" ]; then
        echo "Wallpaper not found: $img" >&2
        exit 1
    fi

    ensure_daemon

    awww img "$img" \
        --transition-type "$transition" \
        --transition-pos top-right \
        --transition-duration "$TRANSITION_DURATION" \
        --transition-fps "$TRANSITION_FPS" \
        --transition-bezier "$TRANSITION_BEZIER"

    mkdir -p "$STATE_DIR"
    printf '%s\n' "$img" >"$STATE_FILE"
}

cmd="${1:-restore}"

case "$cmd" in
    set)
        [ $# -ge 2 ] || { echo "Usage: $0 set <image-path> [transition]" >&2; exit 1; }
        apply_wallpaper "$2" "${3:-grow}"
        ;;
    next)
        mapfile -t walls < <(list_wallpapers)
        [ ${#walls[@]} -gt 0 ] || { echo "No wallpapers found in ${WALLPAPER_DIRS[*]}" >&2; exit 1; }
        current=""
        [ -f "$STATE_FILE" ] && current="$(cat "$STATE_FILE")"
        next_idx=0
        for i in "${!walls[@]}"; do
            if [ "${walls[$i]}" = "$current" ]; then
                next_idx=$(( (i + 1) % ${#walls[@]} ))
                break
            fi
        done
        apply_wallpaper "${walls[$next_idx]}" "${2:-grow}"
        ;;
    random)
        mapfile -t walls < <(list_wallpapers)
        [ ${#walls[@]} -gt 0 ] || { echo "No wallpapers found in ${WALLPAPER_DIRS[*]}" >&2; exit 1; }
        current=""
        [ -f "$STATE_FILE" ] && current="$(cat "$STATE_FILE")"
        if [ ${#walls[@]} -eq 1 ]; then
            pick="${walls[0]}"
        else
            pick="$current"
            while [ "$pick" = "$current" ]; do
                pick="${walls[$((RANDOM % ${#walls[@]}))]}"
            done
        fi
        apply_wallpaper "$pick" "${2:-any}"
        ;;
    restore)
        ensure_daemon
        if [ -f "$STATE_FILE" ] && [ -f "$(cat "$STATE_FILE")" ]; then
            apply_wallpaper "$(cat "$STATE_FILE")" "fade"
        else
            mapfile -t walls < <(list_wallpapers)
            if [ ${#walls[@]} -gt 0 ]; then
                apply_wallpaper "${walls[0]}" "fade"
            fi
        fi
        ;;
    *)
        if [ -f "$cmd" ]; then
            apply_wallpaper "$cmd" "${2:-grow}"
        else
            echo "Usage: $0 {set <path>|next|random|restore} [transition]" >&2
            exit 1
        fi
        ;;
esac
