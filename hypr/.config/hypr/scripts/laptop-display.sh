#!/usr/bin/env bash
set -euo pipefail

# Clamshell / dock display manager for Hyprland 0.57+ (Lua config).
# Whenever at least one external monitor is connected, disable the internal
# laptop panel (eDP-1) and turn off the keyboard backlight so only the external
# monitors are active. When no external monitor is connected, keep eDP-1 enabled
# at 0x0 so Hyprland never ends up with zero monitors (including after suspend
# and wake when undocked).

INTERNAL="eDP-1"
INTERNAL_MODE="2944x1840@90.00Hz"
INTERNAL_POS="0x0"
INTERNAL_SCALE="2"
KBD_BACKLIGHT="platform::kbd_backlight"
LOCK_FILE="${XDG_RUNTIME_DIR:-/tmp}/laptop-display.lock"

exec 9>"$LOCK_FILE"
flock 9

monitors_json() {
    hyprctl monitors all -j
}

external_connected() {
    monitors_json | jq -e --arg int "$INTERNAL" \
        'map(select(.name != $int and (.disabled | not))) | length > 0' >/dev/null
}

internal_disabled() {
    monitors_json | jq -e --arg int "$INTERNAL" \
        'any(.[]; .name == $int and .disabled == true)' >/dev/null
}

set_kbd_backlight() {
    if brightnessctl --device="$KBD_BACKLIGHT" info >/dev/null 2>&1; then
        brightnessctl --quiet --device="$KBD_BACKLIGHT" set "$1" || true
    fi
}

restore_wallpaper() {
    if [ -x "$HOME/.config/hypr/scripts/wallpaper.sh" ]; then
        "$HOME/.config/hypr/scripts/wallpaper.sh" restore >/dev/null 2>&1 &
    fi
}

hypr_apply_monitor() {
    local lua_expr="$1"
    local legacy_rule="$2"
    local out
    out="$(hyprctl eval "$lua_expr" 2>&1 || true)"
    if [ "$out" != "ok" ]; then
        hyprctl keyword monitor "$legacy_rule" >/dev/null
    fi
}

disable_internal() {
    if ! internal_disabled; then
        hypr_apply_monitor \
            "hl.monitor({ output = \"$INTERNAL\", disabled = true })" \
            "$INTERNAL,disable"
        set_kbd_backlight 0
        restore_wallpaper
    fi
}

enable_internal() {
    if internal_disabled; then
        hypr_apply_monitor \
            "hl.monitor({ output = \"$INTERNAL\", mode = \"$INTERNAL_MODE\", position = \"$INTERNAL_POS\", scale = $INTERNAL_SCALE, disabled = false })" \
            "$INTERNAL,$INTERNAL_MODE,$INTERNAL_POS,$INTERNAL_SCALE"
        set_kbd_backlight 1
        restore_wallpaper
    fi
}

sync_display() {
    if external_connected; then
        disable_internal
    else
        enable_internal
    fi
}

case "${1:-sync}" in
    sync)
        sync_display
        ;;
    on)
        if [ "${2:-}" = "--force" ] || ! external_connected; then
            enable_internal
        else
            disable_internal
        fi
        ;;
    off)
        if external_connected; then
            disable_internal
        fi
        ;;
    *)
        echo "Usage: $(basename "$0") {sync|on [--force]|off}" >&2
        exit 1
        ;;
esac
