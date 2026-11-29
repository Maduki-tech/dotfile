#!/usr/bin/env bash
set -euo pipefail

RUNTIME_DIR="${XDG_RUNTIME_DIR:-/tmp}/screenshots"
SAVE_DIR="${HOME}/Pictures/Screenshots"
mkdir -p "$RUNTIME_DIR"

prune_tmp() {
    local files=()
    while IFS= read -r f; do
        files+=("$f")
    done < <(ls -1t "$RUNTIME_DIR"/screenshot-*.png 2>/dev/null || true)

    if (( ${#files[@]} > 20 )); then
        rm -f "${files[@]:20}"
    fi
}

cmd="${1:-region}"

case "$cmd" in
    region)
        geom="$(slurp 2>/dev/null)" || exit 0
        [[ -n "$geom" ]] || exit 0
        file="$RUNTIME_DIR/screenshot-$(date +%Y-%m-%d_%H-%M-%S_%N).png"
        grim -g "$geom" "$file"
        wl-copy --type image/png < "$file" >/dev/null 2>&1
        qs ipc call screenshot preview "$file" >/dev/null 2>&1 || true
        prune_tmp
        ;;
    full)
        file="$RUNTIME_DIR/screenshot-$(date +%Y-%m-%d_%H-%M-%S_%N).png"
        grim "$file"
        wl-copy --type image/png < "$file" >/dev/null 2>&1
        qs ipc call screenshot preview "$file" >/dev/null 2>&1 || true
        prune_tmp
        ;;
    edit)
        file="${2:-}"
        [[ -f "$file" ]] || exit 1
        mkdir -p "$SAVE_DIR"
        exec satty \
            --filename "$file" \
            --output-filename "$SAVE_DIR/screenshot-%Y-%m-%d_%H-%M-%S.png" \
            --copy-command wl-copy \
            --early-exit \
            --actions-on-enter save-to-clipboard \
            --actions-on-escape exit
        ;;
    save)
        file="${2:-}"
        [[ -f "$file" ]] || exit 1
        mkdir -p "$SAVE_DIR"
        dest="$SAVE_DIR/screenshot-$(date +%Y-%m-%d_%H-%M-%S).png"
        cp "$file" "$dest"
        ;;
    *)
        echo "Usage: $0 [region|full|edit <file>|save <file>]" >&2
        exit 1
        ;;
esac
