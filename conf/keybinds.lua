-- conf/keybinds.lua
-- Shared binds and submaps; conf/machine/keybinds.lua adds device-specific ones.
-- Lua files don't share variables: anything using `programs` require()s it.

local programs = require("conf.programs")
local actions  = require("conf.actions")

-- Apps (shared — machine keybinds.lua adds device-specific ones)
hl.bind("SUPER + RETURN", hl.dsp.exec_cmd(programs.terminal))
hl.bind("SUPER + B",      hl.dsp.exec_cmd(programs.browser))
hl.bind("SUPER + R",      hl.dsp.exec_cmd("fuzzel"))
hl.bind("SUPER + V",      hl.dsp.exec_cmd("~/.config/hypr/scripts/clip-pick"))  -- thumbnails, Shift+Del deletes
hl.bind("SUPER + SHIFT + V", hl.dsp.exec_cmd("~/.local/bin/vw"))  -- Vaultwarden picker (rbw)
hl.bind("SUPER + ALT + V",   hl.dsp.exec_cmd("~/.local/bin/vw-grant --notify"))         -- ssh + git for 2 h
hl.bind("SUPER + CTRL + V",  hl.dsp.exec_cmd("~/.local/bin/vw-grant --lock --notify"))  -- panic: lock the vault, end the grant
hl.bind("SUPER + TAB",    hl.dsp.exec_cmd("~/.config/hypr/scripts/window-switcher"))
hl.bind("SUPER + X",      hl.dsp.submap("power"))
hl.bind("SUPER + W",      hl.dsp.submap("resize"))

-- Window management
hl.bind("SUPER + Q",         hl.dsp.window.close())
hl.bind("SUPER + F",         hl.dsp.window.fullscreen({ mode = 1 }))
hl.bind("SUPER + SHIFT + SPACE", hl.dsp.window.float({ action = "toggle" }))

-- Cycle focus tiled → floating 1 → floating 2 → … → tiled (current workspace).
-- Directional focus never crosses from tiled to floating, so this is the bridge.
-- Back to tiled lands on the most recently focused tiled window.
hl.bind("SUPER + SPACE", function()
    local active = hl.get_active_window()
    local ws = active and active.workspace or hl.get_active_workspace()
    if not ws then return end
    local floating, tiled = {}, {}
    for _, w in ipairs(hl.get_windows()) do
        if w.mapped and not w.hidden and w.workspace and w.workspace.id == ws.id then
            table.insert(w.floating and floating or tiled, w)
        end
    end
    table.sort(floating, function(a, b) return a.stable_id < b.stable_id end)
    table.sort(tiled, function(a, b) return a.focus_history_id < b.focus_history_id end)

    local target
    if active and active.floating then
        for i, w in ipairs(floating) do
            if w.address == active.address then target = floating[i + 1] end
        end
        target = target or tiled[1] or floating[1]
    else
        target = floating[1]
    end
    if target and not (active and target.address == active.address) then
        hl.dispatch(hl.dsp.focus({ window = "address:" .. target.address }))
    end
end)
hl.bind("SUPER + S",         hl.dsp.layout("togglesplit"))
hl.bind("SUPER + SHIFT + S", hl.dsp.layout("rotatesplit"))
hl.bind("SUPER + SHIFT + E", actions.reset_splits)
hl.bind("SUPER + SHIFT + C", hl.dsp.exec_cmd("hyprctl reload"))

-- Focus (HJKL)
hl.bind("SUPER + H", hl.dsp.focus({ direction = "left" }))
hl.bind("SUPER + J", hl.dsp.focus({ direction = "down" }))
hl.bind("SUPER + K", hl.dsp.focus({ direction = "up" }))
hl.bind("SUPER + L", hl.dsp.focus({ direction = "right" }))

-- Move windows (HJKL) — crosses to adjacent workspace at horizontal edge
hl.bind("SUPER + SHIFT + H", function() actions.move_window("l") end)
hl.bind("SUPER + SHIFT + J", function() actions.move_window("d") end)
hl.bind("SUPER + SHIFT + K", function() actions.move_window("u") end)
hl.bind("SUPER + SHIFT + L", function() actions.move_window("r") end)

-- Special workspace (scratchpad)
hl.bind("SUPER + grave",         hl.dsp.workspace.toggle_special("special"))
hl.bind("SUPER + SHIFT + grave", hl.dsp.window.move({ workspace = "special" }))

-- Workspaces 1-10, and move window to workspace
for i = 1, 10 do
    local key = i % 10 -- 10 maps to key 0
    hl.bind("SUPER + " .. key,         hl.dsp.focus({ workspace = i }))
    hl.bind("SUPER + SHIFT + " .. key, hl.dsp.window.move({ workspace = i }))
    hl.bind("SUPER + CTRL + " .. key,  function() actions.send_all(i) end)
end

-- Scroll workspaces
hl.bind("SUPER + mouse_down", hl.dsp.focus({ workspace = "e+1" }))
hl.bind("SUPER + mouse_up",   hl.dsp.focus({ workspace = "e-1" }))

-- Move/resize with mouse
hl.bind("SUPER + mouse:272", hl.dsp.window.drag(),   { mouse = true })
hl.bind("SUPER + mouse:273", hl.dsp.window.resize(), { mouse = true })

-- Volume (scripts/osd: capped at 100% like the eww scroll, one level bubble updated in place).
-- Mute doesn't repeat: held, it flipped ~35 times a second and landed anywhere.
local OSD = "~/.config/hypr/scripts/osd"
hl.bind("XF86AudioRaiseVolume", hl.dsp.exec_cmd(OSD .. " vol up"),   { locked = true, repeating = true })
hl.bind("XF86AudioLowerVolume", hl.dsp.exec_cmd(OSD .. " vol down"), { locked = true, repeating = true })
hl.bind("XF86AudioMute",        hl.dsp.exec_cmd(OSD .. " vol mute"), { locked = true })
hl.bind("XF86AudioMicMute",     hl.dsp.exec_cmd(OSD .. " mic mute"), { locked = true })

-- Media (requires playerctl)
hl.bind("XF86AudioNext",  hl.dsp.exec_cmd("playerctl next"),       { locked = true })
hl.bind("XF86AudioPause", hl.dsp.exec_cmd("playerctl play-pause"), { locked = true })
hl.bind("XF86AudioPlay",  hl.dsp.exec_cmd("playerctl play-pause"), { locked = true })
hl.bind("XF86AudioPrev",  hl.dsp.exec_cmd("playerctl previous"),   { locked = true })

-- Brightness (scripts/osd: the backlight where there is one, else the monitors over DDC/CI — zion,
-- whose brightnessctl only finds a keyboard LED). No repeat: DDC writes take 50-150 ms each.
hl.bind("XF86MonBrightnessUp",           hl.dsp.exec_cmd(OSD .. " bright up"),     { locked = true })
hl.bind("XF86MonBrightnessDown",         hl.dsp.exec_cmd(OSD .. " bright down"),   { locked = true })
hl.bind("SUPER + XF86MonBrightnessUp",   hl.dsp.exec_cmd(OSD .. " bright up 5"),   { locked = true })
hl.bind("SUPER + XF86MonBrightnessDown", hl.dsp.exec_cmd(OSD .. " bright down 5"), { locked = true })

-- Notifications (fnott): dismiss the newest, pick an action (fuzzel), do-not-disturb
hl.bind("SUPER + N",          hl.dsp.exec_cmd("fnottctl dismiss"))
hl.bind("SUPER + SHIFT + N",  hl.dsp.exec_cmd("fnottctl actions"))
hl.bind("SUPER + CTRL + N",   hl.dsp.exec_cmd("~/.config/hypr/scripts/dnd"))

-- Screenshots (screenie, the Rust port: `cargo install --path crates/screenie`
-- from screenie's rust/). Plain = clipboard; SUPER = also save a file.
local SCREENIE = "~/.cargo/bin/screenie"
local SHOTS = " --save ~/documents/pictures/screenshots"
hl.bind("Print",                 hl.dsp.exec_cmd(SCREENIE))
hl.bind("SHIFT + Print",         hl.dsp.exec_cmd(SCREENIE .. " shot"))
hl.bind("SUPER + Print",         hl.dsp.exec_cmd(SCREENIE .. SHOTS))
hl.bind("SUPER + SHIFT + Print", hl.dsp.exec_cmd(SCREENIE .. " shot" .. SHOTS))

-- Open the last screenshot with all editor tools available.
hl.bind("SUPER + G", hl.dsp.exec_cmd(SCREENIE .. " edit last"))
hl.bind("SUPER + SHIFT + G", hl.dsp.exec_cmd(SCREENIE .. " edit last --mode annotate"))

-- Screen recording (scripts/record → gpu-screen-recorder). The same key stops
-- a recording; the replay key starts a 30 s buffer, then saves it.
local RECORD = "~/.config/hypr/scripts/record"
hl.bind("SUPER + ALT + Print",          hl.dsp.exec_cmd(RECORD .. " toggle region"))
hl.bind("SUPER + ALT + SHIFT + Print",  hl.dsp.exec_cmd(RECORD .. " toggle window"))
hl.bind("SUPER + CTRL + Print",         hl.dsp.exec_cmd(RECORD .. " toggle screen"))
hl.bind("SUPER + CTRL + SHIFT + Print", hl.dsp.exec_cmd(RECORD .. " replay"))
hl.bind("SUPER + CTRL + ALT + Print",   hl.dsp.exec_cmd(RECORD .. " replay stop"))

-------------------------
---- RESIZE SUBMAP ------
-------------------------
-- Hold SUPER+W, mash HJKL to resize, release W to exit.
-- resize wants an explicit relative=true for delta-based sizing — without it,
-- x/y are an absolute target size, and a negative delta throws "Invalid size"
-- (found live: this was crashing the dispatcher and stranding the submap).
hl.define_submap("resize", function()
    hl.bind("SUPER + H", hl.dsp.window.resize({ x = -40, y = 0,  relative = true }), { repeating = true })
    hl.bind("SUPER + J", hl.dsp.window.resize({ x = 0,   y = 40,  relative = true }), { repeating = true })
    hl.bind("SUPER + K", hl.dsp.window.resize({ x = 0,   y = -40, relative = true }), { repeating = true })
    hl.bind("SUPER + L", hl.dsp.window.resize({ x = 40,  y = 0,  relative = true }), { repeating = true })
    hl.bind("SUPER + W", hl.dsp.submap("reset"), { release = true, transparent = true })
    hl.bind("W",         hl.dsp.submap("reset"), { release = true, transparent = true })
    hl.bind("Escape",    hl.dsp.submap("reset"))
    hl.bind("catchall",  hl.dsp.submap("reset"), { catchall = true, ignore_mods = true })
end)

-------------------------
---- POWER SUBMAP -------
-------------------------
hl.define_submap("power", function()
    hl.bind("SUPER + L", function()
        hl.exec_cmd("loginctl lock-session")  -- → hypridle lock_cmd → lockscreen lock
        hl.dispatch(hl.dsp.submap("reset"))
    end)
    hl.bind("SUPER + A", function()
        hl.exec_cmd("~/.config/hypr/scripts/lockscreen away")
        hl.dispatch(hl.dsp.submap("reset"))
    end)
    hl.bind("SUPER + P", function()
        hl.dispatch(hl.dsp.submap("reset"))
        hl.exec_cmd("systemctl poweroff")
    end)
    hl.bind("SUPER + R", function()
        hl.dispatch(hl.dsp.submap("reset"))
        hl.exec_cmd("systemctl reboot")
    end)
    hl.bind("SUPER + S", function()
        hl.exec_cmd("systemctl suspend")
        hl.dispatch(hl.dsp.submap("reset"))
    end)
    hl.bind("SUPER + O", function()
        hl.dispatch(hl.dsp.submap("reset"))
        hl.exec_cmd("~/.config/hypr/scripts/session-exit")
    end)
    hl.bind("Escape", hl.dsp.submap("reset"))
    hl.bind("catchall", hl.dsp.submap("reset"), { catchall = true, ignore_mods = true })
end)

-- Lockscreen: Enter starts a fingerprint scan (scripts/lockscreen fprint).
-- Kept disabled except while locked — scripts/lockscreen flips it with
-- `hyprctl eval 'LOCKSCREEN_ENTER:set_enabled(...)'` — so Enter is untouched
-- in normal use. non_consuming: hyprlock still gets Enter for a typed password.
LOCKSCREEN_ENTER = hl.bind("RETURN",
    hl.dsp.exec_cmd("~/.config/hypr/scripts/lockscreen fprint"),
    { locked = true, non_consuming = true })
LOCKSCREEN_ENTER:set_enabled(false)

-- Lockscreen power keys, ly-style: F1 off, F2 reboot, F3 suspend, F4 away.
-- Lock-only like LOCKSCREEN_ENTER: scripts/lockscreen calls
-- LOCKSCREEN_POWER(true/false), and `lockscreen power` re-checks that
-- hyprlock is up, so a bind left enabled can never fire unlocked.
-- Wake guard: the press that wakes dark displays (key_press_enables_dpms)
-- can also fire the bind, so F1 on a dark screen could power off. A 100ms
-- watcher notes when any display was last off; a press within ~300ms of
-- that only wakes. "Off" includes panels scripts/ddc-power switched off
-- (zion): Hyprland still reports those as on. Its state file stays non-empty
-- until the wake is verified (~5s), so the waking press is always swallowed.
local ddc_state = (os.getenv("XDG_RUNTIME_DIR") or "") .. "/ddc-power.off"
local function ddc_dark()
    local f = io.open(ddc_state, "r")
    if not f then return false end
    local line = f:read("l")
    f:close()
    return line ~= nil and line ~= ""
end
local function dark()
    for _, m in ipairs(hl.get_monitors()) do
        if not m.dpms_status then return true end
    end
    return ddc_dark()
end

local tick, dark_tick = 0, -100
local dark_watch = hl.timer(function()
    tick = tick + 1
    if dark() then dark_tick = tick end
end, { timeout = 100, type = "repeat" })

local power_binds = {}
for key, action in pairs({ F1 = "poweroff", F2 = "reboot", F3 = "suspend", F4 = "away" }) do
    power_binds[#power_binds + 1] = hl.bind(key, function()
        if dark() then return end
        if tick - dark_tick <= 3 then return end
        hl.exec_cmd("~/.config/hypr/scripts/lockscreen power " .. action)
    end, { locked = true })
end

function LOCKSCREEN_POWER(on)
    dark_watch:set_enabled(on)
    for _, b in ipairs(power_binds) do b:set_enabled(on) end
end
LOCKSCREEN_POWER(false)

-- A reload while locked recreates these disabled; re-arm if still locked.
hl.on("config.reloaded", function()
    hl.exec_cmd("~/.config/hypr/scripts/lockscreen rearm")
end)

