-- Superwhisper push-to-talk support for German AltGr (ISO_Level3_Shift).
-- Superwhisper's generated shortcuts.lua binds ALT+Alt_R, which matches Right
-- Alt on US layouts but never matches ISO_Level3_Shift on German layouts.
-- Binding ISO_Level3_Shift non-consumingly with interrupt-on-chord keeps normal
-- AltGr symbols (@, {, [, ], }, \, |, ~, €) working while holding AltGr alone
-- triggers dictation.

if package.loaded["superwhisper.altgr"] then return end
package.loaded["superwhisper.altgr"] = true

local home = os.getenv("HOME")
local run_sh = home .. "/.local/share/superwhisper/app/current/run.sh"
local probe = io.open(run_sh, "r")
if not probe then return end
probe:close()

local runtime_dir = (os.getenv("XDG_RUNTIME_DIR") or "/run/user/1000") .. "/superwhisper"
local pipe = assert(io.popen(
    string.format("exec env SUPERWHISPER_RUNTIME=%q %q shortcut-bridge", runtime_dir, run_sh),
    "w"
))
pipe:setvbuf("no")

local active, last_code, serial = nil, nil, 0
local modifiers = {}
local modifier_codes = { [42]=true, [54]=true, [29]=true, [97]=true, [56]=true, [100]=true, [125]=true, [126]=true }

local function emit(edge, token)
    pipe:write(string.format(
        '{"version":1,"command":"shortcut_event","id":"hold","edge":"%s","token":"%s"}\n',
        edge,
        token
    ))
    pipe:flush()
end

hl.on("input.keyboard.key", function(code, _time, state)
    code = code - 8
    if modifier_codes[code] then
        modifiers[code] = state == 1 and true or nil
    end
    if state == 1 then
        last_code = code
    end
    if not active then return end
    if state == 0 and code == active.code then
        emit("up", active.token)
        active = nil
    elseif state == 1 and code ~= active.code and not active.interrupted then
        emit("interrupt", active.token)
        active.interrupted = true
    end
end)

hl.bind("ISO_Level3_Shift", function()
    local trigger = last_code or 100
    for code in pairs(modifiers) do
        if code ~= trigger then return end
    end
    if active then return end
    serial = serial + 1
    active = { token = "altgr-" .. tostring(serial), code = trigger, interrupted = false }
    emit("down", active.token)
end, {
    description = "Superwhisper: hold (AltGr)",
    non_consuming = true,
    ignore_mods = true,
})
