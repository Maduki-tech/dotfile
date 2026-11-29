# Ensure user-local binaries are on PATH for login sessions and Hyprland
typeset -U path
path=("$HOME/.local/bin" "$HOME/.cargo/bin" $path)
export PATH

# Start Hyprland automatically on TTY1
if [[ -z "${DISPLAY:-}" && -z "${WAYLAND_DISPLAY:-}" && "$(tty)" == "/dev/tty1" ]]; then
  exec Hyprland
fi
