-- Standalone Hyprland Lua configuration for plain Arch Linux (Hyprland 0.57+)

local terminal    = "ghostty"
local launcher    = "qs ipc call launcher toggle"
local dashboard   = "qs ipc call dashboard toggle"
local notifications = "qs ipc call notifications toggle"
local sessionMenu = "qs ipc call session toggle"
local browser     = "google-chrome-stable"
local herdr       = "herdr-app"
local mod         = "SUPER"

-- Monitors
hl.monitor({ output = "eDP-1", mode = "2944x1840@90.00Hz", position = "0x0",    scale = 2 })
hl.monitor({ output = "DP-8",  mode = "1920x1080",         position = "1920x0", scale = 1 })
hl.monitor({ output = "DP-9",  mode = "1920x1080",         position = "0x0",    scale = 1 })
hl.monitor({ output = "",      mode = "preferred",         position = "auto",   scale = 1 })

-- Environment
hl.env("XCURSOR_SIZE", "32")
hl.env("HYPRCURSOR_SIZE", "32")
hl.env("XDG_CURRENT_DESKTOP", "Hyprland")
hl.env("XDG_SESSION_TYPE", "wayland")
hl.env("XDG_SESSION_DESKTOP", "Hyprland")
hl.env("QT_QPA_PLATFORMTHEME", "gtk3")
hl.env("BROWSER", browser)
hl.env("TERMINAL", terminal)

-- Autostart
hl.on("hyprland.start", function()
    hl.exec_cmd("dbus-update-activation-environment --systemd WAYLAND_DISPLAY XDG_CURRENT_DESKTOP")
    hl.exec_cmd("qs")
    hl.exec_cmd("systemctl --user start hyprpolkitagent")
    hl.exec_cmd("wl-paste --type text --watch cliphist store")
    hl.exec_cmd("wl-paste --type image --watch cliphist store")
    hl.exec_cmd("~/.config/hypr/scripts/wallpaper.sh restore")
end)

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

-- Touchpad gestures (cycle workspaces 1..5, wrapping 5 -> 1 and 1 -> 5)
local minWorkspaces = 5

local function cycleWorkspace(delta)
    local cur = hl.get_active_workspace()
    local curId = (cur and cur.id and cur.id > 0) and cur.id or 1
    local curMon = cur and cur.monitor and cur.monitor.name
    local maxId = minWorkspaces
    for _, ws in ipairs(hl.get_workspaces()) do
        if ws.id and ws.id > maxId then
            if not curMon or not ws.monitor or ws.monitor.name == curMon then
                maxId = ws.id
            end
        end
    end
    local nextId = ((curId - 1 + delta) % maxId) + 1
    hl.dispatch(hl.dsp.focus({ workspace = nextId }))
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
hl.bind(mod .. " + Escape",    hl.dsp.exec_cmd(sessionMenu))
hl.bind(mod .. " + A",         hl.dsp.exec_cmd(herdr))
hl.bind(mod .. " + B",         hl.dsp.exec_cmd(browser))
hl.bind(mod .. " + Q",         hl.dsp.window.close())
hl.bind(mod .. " + F",         hl.dsp.window.fullscreen({ mode = 0 }))
hl.bind(mod .. " + T",         hl.dsp.window.float({ action = "toggle" }))
hl.bind(mod .. " + W",         hl.dsp.exec_cmd("~/.config/hypr/scripts/wallpaper.sh next"))
hl.bind(mod .. " + SHIFT + W", hl.dsp.exec_cmd("qs ipc call wallpaper toggle"))
hl.bind(mod .. " + SHIFT + E", hl.dsp.exit())

-- Universal copy / paste / cut (works in terminals and GUI apps)
hl.bind(mod .. " + C", hl.dsp.send_shortcut({ mods = "CTRL",  key = "Insert" }))
hl.bind(mod .. " + V", hl.dsp.send_shortcut({ mods = "SHIFT", key = "Insert" }))
hl.bind(mod .. " + SHIFT + V", hl.dsp.exec_cmd("qs ipc call clipboard toggle"))
hl.bind(mod .. " + X", hl.dsp.send_shortcut({ mods = "CTRL",  key = "X" }))

-- Focus movement
hl.bind(mod .. " + h",     hl.dsp.focus({ direction = "left" }))
hl.bind(mod .. " + j",     hl.dsp.focus({ direction = "down" }))
hl.bind(mod .. " + k",     hl.dsp.focus({ direction = "up" }))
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

-- Workspaces
for i = 1, minWorkspaces do
    hl.workspace_rule({ workspace = tostring(i), persistent = true })
end
for i = 1, 9 do
    hl.bind(mod .. " + " .. i,           hl.dsp.focus({ workspace = i }))
    hl.bind(mod .. " + SHIFT + " .. i,   hl.dsp.window.move({ workspace = i }))
end

-- Mouse move/resize
hl.bind(mod .. " + mouse:272", hl.dsp.window.drag(),   { mouse = true })
hl.bind(mod .. " + mouse:273", hl.dsp.window.resize(), { mouse = true })

-- Screenshots (region to clipboard)
hl.bind("Print", hl.dsp.exec_cmd('grim -g "$(slurp)" - | wl-copy'))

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

-- Laptop lid switch (clamshell mode when external monitor is connected)
hl.bind("switch:on:Lid Switch",  hl.dsp.exec_cmd("~/.config/hypr/scripts/laptop-display.sh off"), { locked = true })
hl.bind("switch:off:Lid Switch", hl.dsp.exec_cmd("~/.config/hypr/scripts/laptop-display.sh on"),  { locked = true })

-- Optional local bindings (Superwhisper managed shortcuts and AltGr push-to-talk)
local home = os.getenv("HOME")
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
