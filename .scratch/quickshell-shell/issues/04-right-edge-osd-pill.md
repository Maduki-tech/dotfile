# 04: Right-edge volume and brightness OSD pill

**What to build:** Add a Brightness state module backed by `brightnessctl` and a Caelestia-style floating vertical OSD pill anchored to the right edge of the active monitor. Whenever volume, mute state, or screen brightness changes via hardware keys or IPC, the pill animates in showing the icon and level bar, then auto-hides after 1.5 seconds.

**Blocked by:** 02: Bar status cluster and system state modules

**Status:** ready-for-agent

- [ ] Volume raise, lower, and mute keys trigger the right-edge vertical OSD pill with accurate percentage and mute icon
- [ ] Brightness up and down keys trigger the right-edge vertical OSD pill with accurate percentage
- [ ] Repeated key presses smoothly update the level and reset the 1.5 second auto-hide timer without flickering
- [ ] The OSD never steals keyboard focus from the active window
