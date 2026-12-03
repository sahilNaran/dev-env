-- Gaming: Steam and games behave the way they do on Windows

local MAIN = "DP-3"
local GAME_CLASS = "^(steam_app_\\d+|dota2|cs2|gamescope)$"

local function is_game(w)
    local c = w and w.class or ""
    return c:match("^steam_app_%d+$") ~= nil or c == "dota2" or c == "cs2" or c == "gamescope"
end

-- X11 games open on whichever screen X calls primary, so make that the main screen
local function set_primary() hl.exec_cmd("xrandr --output " .. MAIN .. " --primary") end
hl.on("hyprland.start", set_primary)
hl.on("config.reloaded", set_primary)

-- Games: true fullscreen on the main screen, no effects, lowest latency
hl.config({ general = { allow_tearing = true } })
hl.window_rule({
    name  = "games",
    match = { class = GAME_CLASS },
    monitor      = MAIN,
    fullscreen   = true,
    immediate    = true,
    content      = "game",
    idle_inhibit = "focus",
    no_blur      = true,
    no_shadow    = true,
    border_size  = 0,
})

-- Steam: the main window tiles, its smaller windows float, its toasts never take focus
hl.window_rule({
    name  = "steam-dialogs",
    match = { class = "^steam$", title = "^(Friends List|Steam Settings|Special Offers|Screenshot Manager|Sign in to Steam|Launching\\.\\.\\.|.* - Chat|Steam - .+)$" },
    float  = true,
    center = true,
})
hl.window_rule({
    name  = "steam-toasts",
    match = { class = "^steam$", title = "^notificationtoasts" },
    float    = true,
    pin      = true,
    no_focus = true,
})

-- Alt+Tab goes back to the previous window, in and out of games
hl.bind("ALT + Tab", hl.dsp.focus({ last = true }))

-- While a game is focused the Alt shortcuts are off, so Alt works in the game.
-- Only the shortcuts below stay active.
hl.define_submap("game", function()
    hl.bind("ALT + Tab",     hl.dsp.focus({ last = true }))
    hl.bind("SUPER + Q",     hl.dsp.window.close())
    hl.bind("SUPER + space", hl.dsp.exec_cmd("rofi -show drun"))
    hl.bind("SUPER + F",     hl.dsp.window.fullscreen({ action = "toggle" }))
    for i = 1, 10 do
        hl.bind("SUPER + " .. (i % 10), hl.dsp.focus({ workspace = i }))
    end
    hl.bind("XF86AudioRaiseVolume", hl.dsp.exec_cmd("wpctl set-volume -l 1 @DEFAULT_AUDIO_SINK@ 5%+"), { locked = true, repeating = true })
    hl.bind("XF86AudioLowerVolume", hl.dsp.exec_cmd("wpctl set-volume @DEFAULT_AUDIO_SINK@ 5%-"),      { locked = true, repeating = true })
    hl.bind("XF86AudioMute",        hl.dsp.exec_cmd("wpctl set-mute @DEFAULT_AUDIO_SINK@ toggle"),     { locked = true })
end)

hl.on("window.active", function()
    local in_game = hl.get_current_submap() == "game"
    if is_game(hl.get_active_window()) then
        if not in_game then hl.dispatch(hl.dsp.submap("game")) end
    elseif in_game then
        hl.dispatch(hl.dsp.submap("reset"))
    end
end)
