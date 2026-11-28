# Quickshell desktop shell specification

## Problem statement

The current Hyprland setup stitches together `waybar`, `mako`, and `fuzzel`. Each tool has its own config format, styling system, and lifecycle, and none of them provide an OSD, a quick-settings dashboard, or a session menu. Adopting a third-party Quickshell project like `caelestia-dots/shell` would give a unified desktop shell, but it drags in hundreds of unfamiliar QML and C++ files, custom CMake plugins, `caelestia-cli`, and `quickshell-git` churn. The user wants a unified, Caelestia-inspired desktop shell that they fully own and control inside `~/dotfile`, with zero upstream surprise changes.

## Solution

Build a standalone, pure-QML Quickshell desktop shell inside `~/dotfile`, packaged as a GNU Stow package and backed by the official Arch `quickshell` package. Model the visual layout and interaction model after Caelestia: a rounded inner screen frame, a docked vertical left bar, smooth sliding edge drawers for the app launcher, dashboard, and session menu, a right-edge floating OSD pill, and stacked notification toasts. Style everything with the existing Catppuccin Mocha palette and `JetBrainsMono Nerd Font`, replacing `waybar`, `mako`, and `fuzzel` incrementally so the desktop stays usable at every step.

## User stories

1. As a Hyprland user, I want the shell installed via official Arch packages and stowed from `~/dotfile`, so that running `./install.sh` rebuilds my desktop from scratch without AUR builds or C++ compilation.
2. As a Hyprland user, I want a subtle rounded screen frame around each monitor with a vertical bar docked on the left edge, so that my desktop has Caelestia's cohesive framed look.
3. As a multi-monitor user, I want each monitor to render its own bar with that monitor's Hyprland workspaces, so that workspace focus and switching stay accurate across `eDP-1`, `DP-8`, and `DP-9`.
4. As a Hyprland user, I want active workspace indicators to morph smoothly into elongated accent pills, so that I can spot the active workspace at a glance.
5. As a Hyprland user, I want to click a workspace indicator or scroll over the workspace strip to switch workspaces, so that mouse navigation works seamlessly alongside keyboard bindings.
6. As a Hyprland user, I want a stacked vertical clock on the bar that reveals the full date on click or hover, so that time stays compact without losing date access.
7. As a Hyprland user, I want a compact status pill on the bar showing system tray icons, network state, Bluetooth state, audio volume, CPU usage, and battery level, so that I keep full parity with my current Waybar setup.
8. As a laptop user, I want the battery indicator to change color at 20 percent warning and 10 percent critical thresholds and distinguish charging from discharging, so that I notice low battery early.
9. As a desktop user, I want to scroll over the audio indicator to adjust volume and click it to toggle mute, so that quick audio adjustments take one gesture.
10. As a desktop user, I want to click the network indicator to open `nmtui` in `ghostty` or open the quick-settings dashboard, so that I can switch Wi-Fi networks quickly.
11. As a Hyprland user, I want to press `$mod + Space` to slide a Caelestia-style app launcher up from the bottom edge, so that launching apps feels integrated into the screen frame.
12. As a keyboard-first user, I want to type immediately when the launcher opens, filter installed desktop entries by fuzzy match, navigate with arrow keys or Ctrl+N and Ctrl+P, launch with Enter, and dismiss with Escape or clicking outside, so that I never need the mouse to launch an app.
13. As a laptop user, I want a floating vertical OSD pill on the right edge whenever volume, mute, or screen brightness changes, so that hardware keys give immediate visual feedback and then disappear after 1.5 seconds.
14. As a desktop user, I want notifications rendered as rounded floating cards stacked at the top-right with app icon, summary, body, and timeout indicator, so that I can replace `mako` with matching visuals.
15. As a desktop user, I want critical notifications to stay visible with a red border until I click to dismiss them, so that urgent alerts never vanish unseen.
16. As a Hyprland user, I want to open a top-edge dashboard drawer from the bar's top button or a keybind, so that I can toggle Wi-Fi, Bluetooth, and power profiles, drag audio and brightness sliders, check CPU and memory usage, and view a calendar.
17. As a Hyprland user, I want to open a right-edge session menu drawer from the bar's bottom button or a keybind, so that I can lock, suspend, reboot, shut down, or log out cleanly.
18. As a Hyprland user, I want opening any drawer to automatically close any other open drawer, so that overlays never overlap or fight for keyboard focus.
19. As a dotfiles maintainer, I want all colors, fonts, radii, and animation timings defined in one Theme module, so that re-theming the entire shell takes one edit.
20. As a dotfiles maintainer, I want pure QML with no external C++ plugins or CLI wrappers, so that any part of the shell can be edited and live-reloaded directly.

## Implementation decisions

### Deep module structure and seams

Design the shell around deep modules with small interfaces, clear seams, and high locality. Avoid shallow pass-through wrappers.

- **Theme module.** Single source of truth exposing the Catppuccin Mocha palette, `JetBrainsMono Nerd Font` sizing scale, spacing, corner radii, and animation durations. Every visual module reads from this interface so visual tweaks stay local to one place.
- **System state modules.** Deep modules for Workspaces, Audio, Brightness, Network, Bluetooth, Battery, SystemMetrics, and Notifications. Each module hides its underlying Quickshell integration or CLI process polling behind a small reactive interface of read-only properties and intent methods such as `toggleMute`, `setVolume`, `setBrightness`, `activateWorkspace`, `toggleWifi`, `toggleBluetooth`, and `setPowerProfile`. Where Quickshell provides native modules such as `Quickshell.Hyprland`, `Quickshell.Services.Pipewire`, `Quickshell.Services.Notifications`, `Quickshell.Services.SystemTray`, `Quickshell.Services.UPower`, and `DesktopEntries`, use them directly. For capabilities without native bindings such as `brightnessctl`, `nmcli`, `bluetoothctl`, `powerprofilesctl`, and `/proc/stat`, hide the process adapter inside the corresponding state module.
- **Drawer host module.** One deep module owning the Caelestia-style edge drawer lifecycle: which drawer is active, smooth slide-in and slide-out transitions, concave edge-join styling, fullscreen backdrop dismissal on outside click, Escape key handling, and the single-active-drawer invariant. The App Launcher, Top Dashboard, and Right Session Menu plug into this seam as drawer content adapters instead of duplicating window and animation plumbing.
- **Screen frame and Bar module.** Per-monitor `PanelWindow` layout rendering the subtle rounded inner screen frame and docked left vertical bar. Contains three clean zones: top dashboard trigger and workspaces, middle stacked clock, and bottom status pill plus session trigger.
- **Shell IPC seam.** Single external seam exposed via Quickshell's `IpcHandler` for `launcher`, `dashboard`, `session`, and `osd` targets. Hyprland keybinds, manual debugging, and automated verification all cross this same seam.

### Visual language

- Match Caelestia's geometry: vertical left pill bar, rounded inner frame border, sliding edge drawers with smooth ease-out transitions, floating vertical OSD pill on the right edge, and rounded notification toasts at top-right.
- Use the existing Catppuccin Mocha palette: base `#1e1e2e`, mantle `#181825`, surface0 `#313244`, surface1 `#45475a`, text `#cdd6f4`, subtext `#a6adc8`, muted `#6c7086`, accent `#89b4fa`, warning `#f9e2af`, urgent `#f38ba8`.
- Keep all animations crisp and responsive, around 150 to 220 milliseconds with cubic ease-out, matching Hyprland's quick animation feel.

### Rollout strategy

- Follow an expand-and-contract migration. Add the `quickshell` stow package alongside `waybar`, `mako`, and `fuzzel`, verify each capability live, switch Hyprland autostart and keybinds one slice at a time, and remove legacy packages only in the final cleanup slice.

## Testing decisions

Good tests verify external behavior across the real seams rather than internal QML structure or private helper functions.

- **Primary verification seams.** Use Quickshell startup validation to verify zero QML parse or runtime warnings, use the Shell IPC seam via `qs ipc call` to drive drawer toggles and OSD triggers, use `notify-send` for normal and critical notification paths, and use `wpctl` and `brightnessctl` to verify reactive audio and brightness updates.
- **Module verification.** For each slice, verify both live reload behavior under `qs` and reproducibility under `stow --no-folding --restow`. Check multi-monitor rendering and ensure opening one drawer dismisses any currently open drawer.
- **Prior art.** `~/dotfile` currently has no automated test suite; verification follows the live-session smoke-test approach documented in the fresh Arch install guide.

## Out of scope

- Dynamic wallpaper color extraction via `matugen` or `caelestia-cli`. Colors stay anchored to Catppuccin Mocha in the Theme module for now.
- Custom C++ QML plugins, audio spectrum visualizers, or CMake builds.
- Screen lock implementation via `ext-session-lock`. The session menu's Lock button will invoke an existing locker or remain a clean hook until a locker is chosen.
- Lyrics fetching or media player visualizer widgets.

## Further notes

- `quickshell` version 0.3.2 is available in the official Arch `extra` repository, avoiding any AUR dependency for the core shell.
- Keeping the shell pure QML means every edit under `~/dotfile/quickshell/` hot-reloads immediately when `qs` is running.
