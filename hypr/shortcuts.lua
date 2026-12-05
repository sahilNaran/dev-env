-- Shortcuts and workspaces, matching the Mac setup in ~/.config/dev-env/aerospace/aerospace.toml

local MAIN, DELL = "DP-3", "DP-2"
local TERMINAL_WS = 10 -- Hyprland has no workspace 0, so Alt+0 is workspace 10

-- New windows open to the right of the current one
hl.config({
    dwindle = { force_split = 2, split_width_multiplier = 0.2, preserve_split = true },
})

-- Workspaces 6 to 9 live on the Dell, the rest on the main screen
for i = 1, 10 do
    hl.workspace_rule({
        workspace = tostring(i),
        monitor   = (i >= 6 and i <= 9) and DELL or MAIN,
        default   = i == 1 or i == 7,
    })
end

-- Accordion: every window fills the workspace, Alt+h/j/k/l flips through them
local accordion = {}
local function set_accordion(on)
    local ws = hl.get_active_workspace()
    if not ws then return end
    accordion[ws.id] = on or nil
    hl.workspace_rule({ workspace = tostring(ws.id), layout = on and "monocle" or "dwindle" })
end
local function in_accordion()
    local ws = hl.get_active_workspace()
    return ws ~= nil and accordion[ws.id] == true
end

-- Alt+h/j/k/l focuses, Alt+Shift+h/j/k/l moves
for key, dir in pairs({ H = "left", J = "down", K = "up", L = "right" }) do
    hl.bind("ALT + " .. key, function()
        if in_accordion() then
            hl.dispatch(hl.dsp.layout((dir == "left" or dir == "up") and "cycleprev" or "cyclenext"))
        else
            hl.dispatch(hl.dsp.focus({ direction = dir }))
        end
    end)
    hl.bind("ALT + SHIFT + " .. key, hl.dsp.window.move({ direction = dir }))
end

-- Alt+0-9 switches workspace, Alt+Shift+0-9 sends the window there
for i = 1, 10 do
    local key = i % 10
    hl.bind("ALT + " .. key,         hl.dsp.focus({ workspace = i }))
    hl.bind("ALT + SHIFT + " .. key, hl.dsp.window.move({ workspace = i, follow = false }))
end

hl.bind("ALT + F",             hl.dsp.window.fullscreen({ mode = "maximized", action = "toggle" }))
hl.bind("ALT + SHIFT + Q",     hl.dsp.window.close())
hl.bind("ALT + SHIFT + space", hl.dsp.window.float({ action = "toggle" }))
hl.bind("ALT + SHIFT + C",     hl.dsp.exec_cmd("hyprctl reload"))
hl.bind("ALT + comma",         function() set_accordion(not in_accordion()) end)
hl.bind("ALT + slash",         function()
    if in_accordion() then set_accordion(false) else hl.dispatch(hl.dsp.layout("togglesplit")) end
end)

-- Mac-style Super shortcuts: Super+C/V/A/Z/S act as Cmd+C/V/A/Z/S.
-- Terminals copy and paste with Ctrl+Shift, and ignore the rest.
local function send_keys(key, in_terminal)
    local w = hl.get_active_window()
    local mods = "CTRL"
    if w and w.class == "kitty" then
        if not in_terminal then return end
        mods = in_terminal
    end
    hl.dispatch(hl.dsp.send_shortcut({ mods = mods, key = key }))
end
hl.bind("SUPER + C", function() send_keys("C", "CTRL SHIFT") end)
-- In a terminal the paste goes through a script, which sends Ctrl+V for a copied
-- picture. It runs outside the compositor: wl-paste needs the compositor to answer.
hl.bind("SUPER + V", function()
    local w = hl.get_active_window()
    if w and w.class == "kitty" then
        hl.exec_cmd("~/.config/hypr/scripts/paste-terminal")
    else
        hl.exec_cmd("touch $XDG_RUNTIME_DIR/last-paste") -- the screenshot script watches this
        send_keys("V")
    end
end)
hl.bind("SUPER + A", function() send_keys("A") end)
hl.bind("SUPER + Z", function() send_keys("Z") end)
hl.bind("SUPER + S", function() send_keys("S") end)
hl.bind("SUPER + T", function() send_keys("T") end) -- new tab
hl.bind("SUPER + L", function() send_keys("L") end) -- address bar
hl.bind("SUPER + R", function() send_keys("R") end) -- reload
hl.bind("SUPER + W", function() send_keys("W") end) -- close tab
hl.bind("SUPER + F", function() send_keys("F") end) -- find
hl.bind("SUPER + N", function() send_keys("N") end) -- new window
local function send_shift_keys(key)
    local w = hl.get_active_window()
    if w and w.class ~= "kitty" then
        hl.dispatch(hl.dsp.send_shortcut({ mods = "CTRL SHIFT", key = key }))
    end
end
hl.bind("SUPER + SHIFT + T", function() send_shift_keys("T") end) -- reopen the closed tab
hl.bind("SUPER + SHIFT + R", function() send_shift_keys("R") end) -- hard reload, skipping the cache

-- Clipboard history: Super+Shift+V picks from everything copied this session
local function watch_clipboard()
    -- flock keeps it to one watcher of each kind across config reloads
    hl.exec_cmd("flock -n $XDG_RUNTIME_DIR/cliphist-text.lock wl-paste --type text --watch cliphist store")
    hl.exec_cmd("flock -n $XDG_RUNTIME_DIR/cliphist-image.lock wl-paste --type image --watch cliphist store")
end
hl.on("hyprland.start", watch_clipboard)
hl.on("config.reloaded", watch_clipboard)
hl.bind("SUPER + SHIFT + V", hl.dsp.exec_cmd("~/.config/hypr/scripts/clipboard-menu"))

-- File manager (Finder on the Mac)
local function close_file_manager()
    for _, w in ipairs(hl.get_windows()) do
        if w.class == "org.kde.dolphin" then
            hl.dispatch(hl.dsp.window.close({ window = "address:" .. w.address }))
        end
    end
end
for _, mod in ipairs({ "SUPER", "ALT" }) do
    hl.bind(mod .. " + E",         hl.dsp.exec_cmd("env QT_QPA_PLATFORMTHEME=qt6ct dolphin --new-window"))
    hl.bind(mod .. " + SHIFT + E", close_file_manager)
end

-- Resize mode: Alt+R, then h/j/k/l, then Enter or Esc
hl.bind("ALT + R", hl.dsp.submap("resize"))
hl.define_submap("resize", function()
    hl.bind("H", hl.dsp.window.resize({ x = -50, y = 0,   relative = true }), { repeating = true })
    hl.bind("J", hl.dsp.window.resize({ x = 0,   y = 50,  relative = true }), { repeating = true })
    hl.bind("K", hl.dsp.window.resize({ x = 0,   y = -50, relative = true }), { repeating = true })
    hl.bind("L", hl.dsp.window.resize({ x = 50,  y = 0,   relative = true }), { repeating = true })
    hl.bind("Return", hl.dsp.submap("reset"))
    hl.bind("Escape", hl.dsp.submap("reset"))
end)

-- Where apps open
hl.window_rule({ name = "terminal-ws", match = { class = "^kitty$" },                 workspace = tostring(TERMINAL_WS) })
hl.window_rule({ name = "browser-ws",  match = { class = "^(firefox|zen)$" },         workspace = "1" })
hl.window_rule({ name = "slack-ws",    match = { class = "^[Ss]lack$" },              workspace = "4" })
hl.window_rule({ name = "files-float", match = { class = "^org\\.kde\\.dolphin$" },   float = true })
hl.window_rule({ name = "pip-float",   match = { title = "^Picture-in-Picture$" },    float = true })
hl.window_rule({ name = "images-float", match = { class = "^org\\.gnome\\.Loupe$" },  float = true, center = true })

-- Screenshots, like Cmd+Shift+3/4/5: whole screen, drag an area, the focused window.
-- Saved to ~/Pictures/Screenshots and copied to the clipboard. Print does the area one too.
local shot = os.getenv("HOME") .. "/.config/hypr/scripts/screenshot "
for key, mode in pairs({ ["3"] = "full", ["4"] = "region", ["5"] = "window" }) do
    hl.unbind("SUPER + SHIFT + " .. key) -- the stock config sends windows to workspaces with these
    hl.bind("SUPER + SHIFT + " .. key, hl.dsp.exec_cmd(shot .. mode))
end
hl.bind("Print", hl.dsp.exec_cmd(shot .. "region"))
