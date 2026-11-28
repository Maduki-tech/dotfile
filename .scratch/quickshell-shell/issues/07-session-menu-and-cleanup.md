# 07: Right-edge session menu and legacy cleanup

**What to build:** Plug a Caelestia-style right-edge Session menu drawer into the Drawer host seam, triggered from the vertical bar's bottom power button or `qs ipc call session toggle`, offering Suspend, Reboot, Shutdown, and Logout actions. After verifying full parity across all shell features, contract the migration by removing `waybar`, `mako`, and `fuzzel` from `packages.txt`, `install.sh`, `CLAUDE.md`, and their stow directories.

**Blocked by:** 03: Drawer host module and bottom app launcher, 05: Floating notification toasts, 06: Top dashboard and quick-settings drawer

**Status:** ready-for-agent

- [ ] Clicking the bar's bottom button or running `qs ipc call session toggle` slides the session menu in from the right edge
- [ ] Session actions execute cleanly via `systemctl` and `hyprctl dispatch exit`
- [ ] Opening the session menu closes any other open drawer, and Escape or outside click dismisses it
- [ ] `waybar`, `mako`, and `fuzzel` are removed from `packages.txt`, `install.sh`, `CLAUDE.md`, and stowed config links
- [ ] `stow --no-folding --restow` succeeds cleanly across all remaining packages
