#!/usr/bin/env bash
# Hyprland -> OBS control via obs-websocket. OBS hotkeys do not fire while unfocused on Wayland.
# Usage: obs-ctl.sh record|stream|mic|scene "<name>"
set -euo pipefail
cfg="$HOME/.config/obs-studio/plugin_config/obs-websocket/config.json"
pw="$(jq -r .server_password "$cfg")"
port="$(jq -r .server_port "$cfg")"
obs() { obs-cmd --websocket "obsws://localhost:$port/$pw" "$@"; }

case "${1:-}" in
  record) obs recording toggle ;;
  stream) obs streaming toggle ;;
  mic)    obs input mute "Mic" toggle && obs input mute "Mic (Stream)" toggle ;;
  scene)  obs scene switch "$2" ;;
  *) echo "usage: $0 record|stream|mic|scene <name>" >&2; exit 2 ;;
esac || notify-send -u critical "OBS" "obs-ctl $* failed (is OBS running?)"
