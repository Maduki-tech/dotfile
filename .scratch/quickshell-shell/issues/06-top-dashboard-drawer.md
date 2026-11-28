# 06: Top dashboard and quick-settings drawer

**What to build:** Plug a Caelestia-style top-edge Dashboard drawer into the Drawer host seam, triggered from the vertical bar's top button or `qs ipc call dashboard toggle`. The drawer provides quick toggles for Wi-Fi, Bluetooth, and power profiles, interactive volume and brightness sliders, live CPU and battery readouts, and a compact monthly calendar.

**Blocked by:** 02: Bar status cluster and system state modules, 03: Drawer host module and bottom app launcher

**Status:** ready-for-agent

- [ ] Clicking the bar's top trigger or running `qs ipc call dashboard toggle` slides the dashboard down from the top edge
- [ ] Opening the dashboard automatically closes the launcher if it is open
- [ ] Quick toggles flip Wi-Fi, Bluetooth, and `power-profiles-daemon` profiles and reflect live state
- [ ] Audio and brightness sliders smoothly control system volume and screen brightness
- [ ] Compact calendar displays the current month with today highlighted
- [ ] Clicking outside or pressing Escape closes the drawer cleanly
