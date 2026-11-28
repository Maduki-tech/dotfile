# 03: Drawer host module and bottom app launcher

**What to build:** Build the shared Drawer host module that owns Caelestia-style edge slide animations, backdrop click dismissal, Escape dismissal, and the single-active-drawer invariant. Plug the bottom-edge App Launcher into this seam using Quickshell's `DesktopEntries` with fuzzy filtering, app icons, and full keyboard navigation. Expose a `launcher` target on the Shell IPC seam and bind `$mod + Space` in Hyprland to toggle it, replacing `fuzzel`.

**Blocked by:** 01: Quickshell bootstrap, Theme module, and Caelestia vertical left bar

**Status:** ready-for-agent

- [ ] Drawer host manages active drawer state so opening one drawer closes any other active drawer
- [ ] `qs ipc call launcher toggle` slides the launcher smoothly up from the bottom edge and focuses the search input immediately
- [ ] Typing filters installed desktop applications with icons and descriptions
- [ ] Up and down arrows, Ctrl+N and Ctrl+P, Enter to launch, and Escape or outside click to close all work reliably
- [ ] `$mod + Space` in Hyprland triggers the Quickshell launcher instead of `fuzzel`
