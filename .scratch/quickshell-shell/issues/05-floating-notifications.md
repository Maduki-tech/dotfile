# 05: Floating notification toasts

**What to build:** Build the Notifications module using Quickshell's native `NotificationServer` and render Caelestia-style rounded floating toast cards stacked at the top-right corner of the monitor. Normal notifications auto-dismiss after 5 seconds with a subtle progress bar; critical notifications stay pinned with a red accent border until clicked. Remove `mako` from Hyprland autostart once verified.

**Blocked by:** 01: Quickshell bootstrap, Theme module, and Caelestia vertical left bar

**Status:** ready-for-agent

- [ ] `notify-send` normal notifications appear as rounded top-right cards showing app icon, summary, and body, and dismiss after 5 seconds
- [ ] `notify-send -u critical` notifications display a red border and remain visible until clicked to dismiss
- [ ] Multiple concurrent notifications stack cleanly and animate smoothly when one is dismissed
- [ ] `exec-once = mako` is removed from Hyprland autostart
