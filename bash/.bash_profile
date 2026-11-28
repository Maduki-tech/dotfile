[[ -f ~/.bashrc ]] && source ~/.bashrc

# Start Hyprland automatically on TTY1
if [[ -z "${DISPLAY:-}" && -z "${WAYLAND_DISPLAY:-}" && "$(tty)" == "/dev/tty1" ]]; then
  exec Hyprland
fi
