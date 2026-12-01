-- Standalone Hyprland Lua configuration for plain Arch Linux (Hyprland 0.57+)

local terminal    = "ghostty"
local launcher    = "qs ipc call launcher toggle"
local dashboard   = "qs ipc call dashboard toggle"
local notifications = "qs ipc call notifications toggle"
local keybinds    = "qs ipc call keybinds toggle"
local skills      = "qs ipc call skills toggle"
local sessionMenu = "qs ipc call session toggle"
local browser     = "google-chrome-stable"
local fileManager = "nautilus --new-window"
local herdr       = "~/.local/bin/herdr-app"
local mod         = "SUPER"

-- Monitors
hl.monitor({ output = "eDP-1", mode = "2944x1840@90.00Hz", position = "0x0",    scale = 2 })
hl.monitor({ output = "DP-8",  mode = "1920x1080",         position = "1920x0", scale = 1 })
hl.monitor({ output = "DP-9",  mode = "1920x1080",         position = "0x0",    scale = 1 })
hl.monitor({ output = "",      mode = "preferred",         position = "auto",   scale = 1 })

-- Environment
local home = os.getenv("HOME")
local envPath = os.getenv("PATH") or ""
for _, dir in ipairs({ home .. "/.cargo/bin", home .. "/.local/bin" }) do
    if not string.find(":" .. envPath .. ":", ":" .. dir .. ":", 1, true) then
        envPath = dir .. ":" .. envPath
    end
end
hl.env("PATH", envPath)
-- /etc/profile.d (android-sdk-cmdline-tools-latest) resets these to /opt/android-sdk, which has no adb/emulator
hl.env("ANDROID_HOME", home .. "/Android/Sdk")
hl.env("ANDROID_SDK_ROOT", home .. "/Android/Sdk")
hl.env("XCURSOR_SIZE", "32")
hl.env("HYPRCURSOR_SIZE", "32")
hl.env("XDG_CURRENT_DESKTOP", "Hyprland")
hl.env("XDG_SESSION_TYPE", "wayland")
hl.env("XDG_SESSION_DESKTOP", "Hyprland")
hl.env("QT_QPA_PLATFORMTHEME", "gtk3")
hl.env("BROWSER", browser)
hl.env("TERMINAL", terminal)

-- Autostart and clamshell / dock display sync
local function syncLaptopDisplay()
    hl.exec_cmd("~/.config/hypr/scripts/laptop-display.sh sync")
end

-- Per-monitor independent workspaces (5 per monitor, stride 10).
-- Monitor with id `m` owns Hyprland workspace IDs (m * 10 + 1) .. (m * 10 + 5),
-- displayed as 1..5 on that monitor's Quickshell bar.
local workspacesPerMonitor = 5
local monitorStride = 10
local configuredMonitors = {}

local function monitorWorkspaceId(mon, slot)
    return mon.id * monitorStride + slot
end

local function ensureMonitorWorkspaces(mon)
    if not mon or mon.id == nil or mon.id < 0 or not mon.name or mon.name == "" then
        return
    end
    local key = mon.name .. ":" .. tostring(mon.id)
    if configuredMonitors[key] then
        return
    end

    local rules = {}
    local base = mon.id * monitorStride
    for slot = 1, workspacesPerMonitor do
        rules[slot] = hl.workspace_rule({
            workspace  = tostring(base + slot),
            monitor    = mon.name,
            persistent = true,
            default    = (slot == 1),
        })
    end
    configuredMonitors[key] = rules
end

local function migrateOrphanWorkspaces()
    for _, ws in ipairs(hl.get_workspaces()) do
        local mon = ws and ws.monitor
        if ws and ws.id and ws.id > 0 and mon and mon.id ~= nil and mon.id >= 0 then
            local base = mon.id * monitorStride
            if ws.id <= base or ws.id > base + workspacesPerMonitor then
                local slot = ((ws.id - 1) % monitorStride) + 1
                if slot > workspacesPerMonitor then
                    slot = workspacesPerMonitor
                end
                local targetId = base + slot
                for _, win in ipairs(ws:get_windows()) do
                    hl.dispatch(hl.dsp.window.move({
                        workspace = targetId,
                        silent    = true,
                        window    = win,
                    }))
                end
            end
        end
    end

    for _, mon in ipairs(hl.get_monitors()) do
        if mon and mon.id ~= nil and mon.id >= 0 then
            local base = mon.id * monitorStride
            local cur = mon.active_workspace
            if cur and cur.id and (cur.id <= base or cur.id > base + workspacesPerMonitor) and cur.is_empty then
                local firstWs = hl.get_workspace(base + 1)
                if firstWs then
                    pcall(function() mon:set_workspace(firstWs) end)
                end
            end
        end
    end
end

local function syncMonitorWorkspaces()
    local activeKeys = {}
    for _, mon in ipairs(hl.get_monitors()) do
        if mon and mon.id ~= nil and mon.id >= 0 and mon.name and mon.name ~= "" then
            activeKeys[mon.name .. ":" .. tostring(mon.id)] = true
        end
    end
    for key, rules in pairs(configuredMonitors) do
        if not activeKeys[key] then
            for _, rule in ipairs(rules) do
                pcall(function() rule:set_enabled(false) end)
            end
            configuredMonitors[key] = nil
        end
    end
    for _, mon in ipairs(hl.get_monitors()) do
        ensureMonitorWorkspaces(mon)
    end
    migrateOrphanWorkspaces()
end

local function focusMonitorSlot(slot)
    local mon = hl.get_active_monitor()
    if not mon then return end
    ensureMonitorWorkspaces(mon)
    hl.dispatch(hl.dsp.focus({ workspace = monitorWorkspaceId(mon, slot) }))
end

local function moveWindowToMonitorSlot(slot)
    local mon = hl.get_active_monitor()
    if not mon then return end
    ensureMonitorWorkspaces(mon)
    hl.dispatch(hl.dsp.window.move({ workspace = monitorWorkspaceId(mon, slot) }))
end

local function swapMonitorScreens()
    local monitors = {}
    for _, mon in ipairs(hl.get_monitors()) do
        if mon and mon.id ~= nil and mon.id >= 0 and not mon.disabled then
            monitors[#monitors + 1] = mon
        end
    end
    if #monitors < 2 then
        return
    end

    table.sort(monitors, function(a, b)
        local ax, bx = a.x or 0, b.x or 0
        if ax ~= bx then return ax < bx end
        local ay, by = a.y or 0, b.y or 0
        if ay ~= by then return ay < by end
        return a.id < b.id
    end)

    local active = hl.get_active_monitor()
    local activeIdx = 1
    if active and active.id ~= nil then
        for i, mon in ipairs(monitors) do
            if mon.id == active.id then
                activeIdx = i
                break
            end
        end
    end

    local monA = monitors[activeIdx]
    local monB = monitors[(activeIdx % #monitors) + 1]
    local wsA = monA.active_workspace
    local wsB = monB.active_workspace
    if not wsA or not wsB or not wsA.id or not wsB.id or wsA.id == wsB.id then
        return
    end

    local winsA = {}
    for _, win in ipairs(wsA:get_windows()) do
        winsA[#winsA + 1] = win
    end
    local winsB = {}
    for _, win in ipairs(wsB:get_windows()) do
        winsB[#winsB + 1] = win
    end

    for _, win in ipairs(winsA) do
        hl.dispatch(hl.dsp.window.move({
            workspace = wsB.id,
            silent    = true,
            window    = win,
        }))
    end
    for _, win in ipairs(winsB) do
        hl.dispatch(hl.dsp.window.move({
            workspace = wsA.id,
            silent    = true,
            window    = win,
        }))
    end
end

local function syncDisplaysAndWorkspaces()
    syncLaptopDisplay()
    syncMonitorWorkspaces()
end

hl.on("hyprland.start", function()
    hl.exec_cmd("dbus-update-activation-environment --systemd WAYLAND_DISPLAY XDG_CURRENT_DESKTOP")
    hl.exec_cmd("qs")
    hl.exec_cmd("systemctl --user start hyprpolkitagent")
    hl.exec_cmd("wl-paste --type text --watch cliphist store")
    hl.exec_cmd("wl-paste --type image --watch cliphist store")
    syncDisplaysAndWorkspaces()
    hl.exec_cmd("~/.config/hypr/scripts/wallpaper.sh restore")
end)

hl.on("config.reloaded", syncDisplaysAndWorkspaces)
hl.on("monitor.added",   syncDisplaysAndWorkspaces)
hl.on("monitor.removed", syncDisplaysAndWorkspaces)

-- Config options
hl.config({
    xwayland = {
        force_zero_scaling = true,
    },

    input = {
        kb_layout          = "us,de",
        kb_options         = "grp:alt_shift_toggle",
        repeat_rate        = 40,
        repeat_delay       = 600,
        numlock_by_default = true,
        follow_mouse       = 1,

        touchpad = {
            natural_scroll       = true,
            clickfinger_behavior = true,
            scroll_factor        = 0.2,
        },
    },

    -- Look and feel (Catppuccin Mocha accents)
    general = {
        gaps_in     = 4,
        gaps_out    = 8,
        border_size = 3,
        col = {
            active_border   = "rgba(89b4faee)",
            inactive_border = "rgba(45475aaa)",
        },
        layout = "dwindle",
    },

    decoration = {
        rounding         = 8,
        active_opacity   = 1.0,
        inactive_opacity = 1.0,
        blur   = { enabled = false },
        shadow = { enabled = false },
    },

    animations = {
        enabled = true,
        workspace_wraparound = true,
    },

    dwindle = {
        preserve_split = true,
    },

    -- Fullscreen HDR video (YouTube) made Hyprland modeset eDP-1 into HDR: black for seconds, then over-bright
    render = {
        cm_auto_hdr = 0,
    },

    misc = {
        force_default_wallpaper = 0,
        disable_hyprland_logo   = true,
        middle_click_paste      = false,
    },
})

-- Animations
hl.curve("quick", { type = "bezier", points = { {0.25, 1}, {0.5, 1} } })
hl.animation({ leaf = "windows",    enabled = true, speed = 3, bezier = "quick" })
hl.animation({ leaf = "workspaces", enabled = true, speed = 4, bezier = "quick", style = "slide" })
hl.animation({ leaf = "fade",       enabled = true, speed = 2, bezier = "quick" })

-- Touchpad gestures (cycle the focused monitor's 5 workspaces, wrapping 5 -> 1 and 1 -> 5)
local function cycleWorkspace(delta)
    local mon = hl.get_active_monitor()
    if not mon then return end
    ensureMonitorWorkspaces(mon)
    local base = mon.id * monitorStride
    local cur = mon.active_workspace
    local curSlot = 1
    if cur and cur.id and cur.id > base and cur.id <= base + workspacesPerMonitor then
        curSlot = cur.id - base
    end
    local nextSlot = ((curSlot - 1 + delta) % workspacesPerMonitor) + 1
    hl.dispatch(hl.dsp.focus({ workspace = base + nextSlot }))
end

hl.gesture({
    fingers   = 3,
    direction = "left",
    action    = function() cycleWorkspace(1) end,
})
hl.gesture({
    fingers   = 3,
    direction = "right",
    action    = function() cycleWorkspace(-1) end,
})

-- Window rules
hl.window_rule({
    name  = "ghostty-scroll",
    match = { class = "^(com\\.mitchellh\\.ghostty)$" },
    scroll_touchpad = 0.2,
})

-- Core bindings
hl.bind(mod .. " + Return",    hl.dsp.exec_cmd(terminal))
hl.bind(mod .. " + Space",     hl.dsp.exec_cmd(launcher))
hl.bind(mod .. " + D",         hl.dsp.exec_cmd(dashboard))
hl.bind(mod .. " + N",         hl.dsp.exec_cmd(notifications))
hl.bind(mod .. " + M",         hl.dsp.exec_cmd("qs ipc call media toggle"))
hl.bind(mod .. " + K",         hl.dsp.exec_cmd(keybinds))
hl.bind(mod .. " + P",         hl.dsp.exec_cmd(skills))
hl.bind(mod .. " + Escape",    hl.dsp.exec_cmd(sessionMenu))
hl.bind(mod .. " + A",         hl.dsp.exec_cmd(herdr))
hl.bind(mod .. " + B",         hl.dsp.exec_cmd(browser))
hl.bind(mod .. " + E",         hl.dsp.exec_cmd(fileManager))
hl.bind(mod .. " + Q",         hl.dsp.window.close())
hl.bind(mod .. " + F",         hl.dsp.window.fullscreen({ mode = 0 }))
hl.bind(mod .. " + T",         hl.dsp.window.float({ action = "toggle" }))
hl.bind(mod .. " + W",         hl.dsp.exec_cmd("~/.config/hypr/scripts/wallpaper.sh next"))
hl.bind(mod .. " + SHIFT + W", hl.dsp.exec_cmd("qs ipc call wallpaper toggle"))
hl.bind(mod .. " + SHIFT + E", hl.dsp.exit())

-- OBS (via obs-websocket, works while OBS is unfocused)
local obsctl = "~/.config/script/obs-ctl.sh"
hl.bind(mod .. " + F9",  hl.dsp.exec_cmd(obsctl .. " record"))
hl.bind(mod .. " + F10", hl.dsp.exec_cmd(obsctl .. " stream"))
hl.bind(mod .. " + F11", hl.dsp.exec_cmd(obsctl .. " mic"))
for i, name in ipairs({ "Screen", "Screen + Cam", "Camera", "Starting Soon", "BRB", "Ending" }) do
    hl.bind(mod .. " + F" .. i, hl.dsp.exec_cmd(obsctl .. " scene '" .. name .. "'"))
end

-- Universal copy / paste / cut (works in terminals and GUI apps)
hl.bind(mod .. " + C", hl.dsp.send_shortcut({ mods = "CTRL",  key = "Insert" }))
hl.bind(mod .. " + V", hl.dsp.send_shortcut({ mods = "SHIFT", key = "Insert" }))
hl.bind(mod .. " + SHIFT + V", hl.dsp.exec_cmd("qs ipc call clipboard toggle"))
hl.bind(mod .. " + X", hl.dsp.send_shortcut({ mods = "CTRL",  key = "X" }))

-- Focus movement
hl.bind(mod .. " + h",     hl.dsp.focus({ direction = "left" }))
hl.bind(mod .. " + j",     hl.dsp.focus({ direction = "down" }))
hl.bind(mod .. " + l",     hl.dsp.focus({ direction = "right" }))
hl.bind(mod .. " + left",  hl.dsp.focus({ direction = "left" }))
hl.bind(mod .. " + down",  hl.dsp.focus({ direction = "down" }))
hl.bind(mod .. " + up",    hl.dsp.focus({ direction = "up" }))
hl.bind(mod .. " + right", hl.dsp.focus({ direction = "right" }))

-- Move windows
hl.bind(mod .. " + SHIFT + h", hl.dsp.window.move({ direction = "left" }))
hl.bind(mod .. " + SHIFT + j", hl.dsp.window.move({ direction = "down" }))
hl.bind(mod .. " + SHIFT + k", hl.dsp.window.move({ direction = "up" }))
hl.bind(mod .. " + SHIFT + l", hl.dsp.window.move({ direction = "right" }))

-- Workspaces (5 independent workspaces per monitor)
syncMonitorWorkspaces()
for i = 1, workspacesPerMonitor do
    local slot = i
    hl.bind(mod .. " + " .. slot,         function() focusMonitorSlot(slot) end)
    hl.bind(mod .. " + SHIFT + " .. slot, function() moveWindowToMonitorSlot(slot) end)
end
hl.bind(mod .. " + S", swapMonitorScreens, { description = "Swap active screens between monitors" })

-- Mouse move/resize
hl.bind(mod .. " + mouse:272", hl.dsp.window.drag(),   { mouse = true })
hl.bind(mod .. " + mouse:273", hl.dsp.window.resize(), { mouse = true })

-- Screenshots (region to clipboard + preview card to edit/save)
hl.bind("Print", hl.dsp.exec_cmd("~/.config/hypr/scripts/screenshot.sh region"))

-- Volume and brightness
hl.bind("XF86AudioRaiseVolume",  hl.dsp.exec_cmd("wpctl set-volume -l 1.5 @DEFAULT_AUDIO_SINK@ 5%+"), { locked = true, repeating = true })
hl.bind("XF86AudioLowerVolume",  hl.dsp.exec_cmd("wpctl set-volume -l 1.5 @DEFAULT_AUDIO_SINK@ 5%-"), { locked = true, repeating = true })
hl.bind("XF86AudioMute",         hl.dsp.exec_cmd("wpctl set-mute @DEFAULT_AUDIO_SINK@ toggle"),       { locked = true })
hl.bind("XF86AudioMicMute",      hl.dsp.exec_cmd("wpctl set-mute @DEFAULT_AUDIO_SOURCE@ toggle"),     { locked = true })
hl.bind("XF86AudioPlay",         hl.dsp.exec_cmd("qs ipc call media playPause"),                      { locked = true })
hl.bind("XF86AudioPause",        hl.dsp.exec_cmd("qs ipc call media playPause"),                      { locked = true })
hl.bind("XF86AudioNext",         hl.dsp.exec_cmd("qs ipc call media next"),                           { locked = true })
hl.bind("XF86AudioPrev",         hl.dsp.exec_cmd("qs ipc call media previous"),                       { locked = true })
hl.bind("XF86MonBrightnessUp",   hl.dsp.exec_cmd("brightnessctl set 5%+ && qs ipc call osd refreshBrightness"),   { locked = true, repeating = true })
hl.bind("XF86MonBrightnessDown", hl.dsp.exec_cmd("brightnessctl set 5%- && qs ipc call osd refreshBrightness"),   { locked = true, repeating = true })

-- Laptop lid switch (clamshell mode when docked with external monitors)
hl.bind("switch:on:Lid Switch",  hl.dsp.exec_cmd("~/.config/hypr/scripts/laptop-display.sh sync"), { locked = true })
hl.bind("switch:off:Lid Switch", hl.dsp.exec_cmd("~/.config/hypr/scripts/laptop-display.sh sync"), { locked = true })

-- Optional local bindings (Superwhisper managed shortcuts and AltGr push-to-talk)
for _, file in ipairs({
    home .. "/.config/hypr/bindings.lua",
    home .. "/.config/hypr/superwhisper-altgr.lua",
}) do
    local f = io.open(file, "r")
    if f then
        f:close()
        dofile(file)
    end
end
