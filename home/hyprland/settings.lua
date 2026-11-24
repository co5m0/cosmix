hl.env("GDK_SCALE", "2")

-- Inactive monitors are silently ignored when not connected.
hl.monitor({ output = "eDP-1", mode = "2880x1800@120.00Hz", position = "auto-left", scale = "1.6" })
hl.monitor({ output = "DP-2", mode = "3440x1440@119.96100", position = "auto-right", scale = "1" })

hl.config({
    input = {
        kb_layout          = "us",
        kb_variant         = "mac",
        kb_options         = "compose:caps",
        repeat_rate        = 40,
        repeat_delay       = 600,
        numlock_by_default = true,
        -- Hyprland 0.57 (#15899) refocuses the window under the cursor when vicinae maps.
        follow_mouse       = 2,
        touchpad           = {
            natural_scroll       = true,
            clickfinger_behavior = true,
            scroll_factor        = 0.4,
        },
    },

    general = {
        gaps_in     = 4,
        gaps_out    = 8,
        border_size = 2,
        layout      = "dwindle",
    },

    decoration = {
        rounding = 8,
    },

    -- Catppuccin Macchiato. Stock groupbar defaults are nearly invisible.
    group = {
        col = {
            border_active   = "rgb(8aadf4)", -- Blue
            border_inactive = "rgb(494d64)", -- Surface 1
        },

        groupbar = {
            enabled           = true,
            font_family       = "JetBrainsMono Nerd Font",
            font_size         = 11,
            height            = 18,
            indicator_height  = 3,

            -- gradients must be on for the colored fill to render at all.
            gradients         = true,
            rounding          = 8,
            gradient_rounding = 8,

            text_color        = "rgb(cad3f5)", -- Text
            col               = {
                active   = "rgb(8aadf4)", -- Blue
                inactive = "rgb(363a4f)", -- Surface 0
            },
        },
    },

    misc = {
        disable_hyprland_logo      = true,
        disable_splash_rendering   = true,
        -- Let a restarted DMS lock client take over a lock whose client died.
        -- Recover with `dms ipc call lock lock`.
        allow_session_lock_restore = true,
    },
})

hl.gesture({ fingers = 3, direction = "horizontal", action = "workspace" })

hl.window_rule({ match = { class = "(Alacritty|kitty)" }, scroll_touchpad = 1.5 })
hl.window_rule({ match = { class = "com.mitchellh.ghostty" }, scroll_touchpad = 0.2 })

hl.window_rule({ match = { class = "^(.*[Ll]egcord.*)$" }, workspace = "1" })
hl.window_rule({ match = { title = "^(.*Zen.*)$" }, workspace = "2" })
hl.window_rule({ match = { class = "^(.*[Gg]hostty.*)$" }, workspace = "3" })
hl.window_rule({ match = { class = "^(.*[Oo]bsidian.*)$" }, workspace = "5" })

hl.window_rule({ match = { title = "^(Picture.?in.?[Pp]icture)$" }, float = true })
hl.window_rule({ match = { title = "^(Picture-in-Picture)$" }, size = "480 270" })
hl.window_rule({ match = { class = "^(com\\.gabm\\.satty)$" }, float = true })

hl.layer_rule({ match = { namespace = "vicinae" }, blur = true, ignore_alpha = 0, no_anim = true })
