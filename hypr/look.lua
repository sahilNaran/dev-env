-- Mac-style look: rounded windows, soft shadows, blurred bar and menus

hl.config({
    general = {
        gaps_in     = 4,
        gaps_out    = 8,
        border_size = 2,
        col = {
            active_border   = "rgba(b4befeee)",
            inactive_border = "rgba(ffffff1a)",
        },
    },
    decoration = {
        rounding = 10,
        shadow = { enabled = true, range = 20, render_power = 3, color = 0x66000000 },
        blur   = { enabled = true, size = 8, passes = 3, vibrancy = 0.2 },
    },
    misc = {
        disable_hyprland_logo    = true,
        disable_splash_rendering = true,
    },
})

for _, ns in ipairs({ "waybar", "rofi", "swaync-control-center", "swaync-notification-window", "swayosd", "sound-menu", "calendar-menu" }) do
    hl.layer_rule({ name = "blur-" .. ns, match = { namespace = "^" .. ns .. "$" }, blur = true, ignore_alpha = 0.1 })
end

-- Settings windows opened from the bar float in the middle
hl.window_rule({
    name   = "settings-float",
    match  = { class = "^(org\\.pulseaudio\\.pavucontrol|blueman-manager|nm-connection-editor)$" },
    float  = true,
    center = true,
    size   = "760 540",
})

-- Mac-style motion: windows scale in and out softly, workspaces slide
hl.curve("macOut",   { type = "bezier", points = { {0.22, 1},    {0.36, 1} } })
hl.curve("macInOut", { type = "bezier", points = { {0.65, 0},    {0.35, 1} } })
hl.curve("macIn",    { type = "bezier", points = { {0.4, 0},     {1, 1}    } })

hl.animation({ leaf = "windowsIn",        enabled = true, speed = 3.2, bezier = "macOut",   style = "popin 88%" })
hl.animation({ leaf = "windowsOut",       enabled = true, speed = 2.2, bezier = "macIn",    style = "popin 92%" })
hl.animation({ leaf = "windowsMove",      enabled = true, speed = 3.5, bezier = "macOut" })
hl.animation({ leaf = "fadeIn",           enabled = true, speed = 2.4, bezier = "macOut" })
hl.animation({ leaf = "fadeOut",          enabled = true, speed = 2.0, bezier = "macIn" })
hl.animation({ leaf = "workspaces",       enabled = true, speed = 4.2, bezier = "macInOut", style = "slide" })
hl.animation({ leaf = "workspacesIn",     enabled = true, speed = 4.2, bezier = "macInOut", style = "slide" })
hl.animation({ leaf = "workspacesOut",    enabled = true, speed = 4.2, bezier = "macInOut", style = "slide" })
hl.animation({ leaf = "specialWorkspace", enabled = true, speed = 3.5, bezier = "macOut",   style = "slidevert" })
hl.animation({ leaf = "layersIn",         enabled = true, speed = 2.2, bezier = "macOut",   style = "fade" })
hl.animation({ leaf = "layersOut",        enabled = true, speed = 1.8, bezier = "macIn",    style = "fade" })

-- The updater opened from the bar: a small terminal in the middle of the screen
hl.window_rule({
    name   = "system-update",
    match  = { class = "^system-update$" },
    float  = true,
    center = true,
    size   = { 900, 560 },
})
