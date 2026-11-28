# 01: Quickshell bootstrap, Theme module, and Caelestia vertical left bar

**What to build:** Install `quickshell` from the official Arch `extra` repo, wire it into `packages.txt`, `install.sh`, and Stow, and render the Caelestia-style rounded screen frame with a docked left vertical bar across every connected monitor. The bar displays the top dashboard trigger placeholder, per-monitor Hyprland workspaces with morphing active pills, a stacked vertical clock with date toggle, and the bottom session trigger placeholder. Once verified live, switch Hyprland autostart from `waybar` to `qs`.

**Blocked by:** None (can start immediately)

**Status:** ready-for-agent

- [ ] `quickshell` is installed and listed in `packages.txt`, `install.sh`, and `CLAUDE.md`
- [ ] The `quickshell` package stows cleanly with `--no-folding` into `~/.config/quickshell`
- [ ] A single Theme module defines the Catppuccin Mocha palette, `JetBrainsMono Nerd Font`, radii, and animation timings
- [ ] `qs` starts with zero QML errors and renders the rounded screen frame and vertical left bar on every connected monitor
- [ ] Workspaces reflect the active monitor's Hyprland workspaces, morph smoothly when active, and respond to click and scroll
- [ ] The stacked clock displays current time and toggles or reveals the full date on click
- [ ] Hyprland autostart runs `qs` instead of `waybar`
