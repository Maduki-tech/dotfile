# 02: Bar status cluster and system state modules

**What to build:** Build the deep system state modules for PipeWire audio, network, Bluetooth, CPU usage, UPower battery, and system tray, and render them inside the vertical bar's Caelestia-style status pill. Clicking and scrolling the indicators gives full interactive parity with the old Waybar setup.

**Blocked by:** 01: Quickshell bootstrap, Theme module, and Caelestia vertical left bar

**Status:** ready-for-agent

- [ ] System tray icons render cleanly inside the vertical bar and respond to clicks and menus
- [ ] PipeWire audio module exposes volume, mute state, scroll-to-adjust, and click-to-mute
- [ ] Network module displays Wi-Fi, Ethernet, or disconnected state and opens `ghostty -e nmtui` on click
- [ ] Bluetooth module displays controller state and connected device count
- [ ] CPU module updates usage percentage on a steady interval without leaking processes
- [ ] Battery module displays charge percentage and charging state, switching to warning color at 20 percent and critical color at 10 percent
- [ ] All modules run with zero QML warnings or errors under `qs`
