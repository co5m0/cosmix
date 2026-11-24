local function exec(key, cmd, opts)
    hl.bind(key, hl.dsp.exec_cmd(cmd), opts)
end

-- Core
exec("SUPER + Return",       "ghostty")
exec("SUPER + ALT + Return", "ghostty -e tmux new")
hl.bind("SUPER + Q",         hl.dsp.window.close())
hl.bind("SUPER + SHIFT + E", hl.dsp.exit())
hl.bind("SUPER + F",         hl.dsp.window.fullscreen())

-- Launchers: vicinae owns Super+Space, DMS spotlight on Super+Alt+Space
exec("SUPER + Space",              "vicinae toggle")
exec("SUPER + ALT + Space",        "dms ipc call spotlight toggle")
exec("SUPER + SHIFT + CTRL + L",   "dms ipc call lock lock")

exec("SUPER + SHIFT + Return",     "zen-browser")
exec("SUPER + SHIFT + B",          "zen-browser")
exec("SUPER + SHIFT + ALT + B",    "zen-browser --private")
exec("SUPER + SHIFT + M",          "flatpak run com.spotify.Client")
exec("SUPER + SHIFT + N",          "ghostty -e nvim")
exec("SUPER + SHIFT + T",          "ghostty -e btop")
exec("SUPER + SHIFT + D",          "ghostty -e lazydocker")
exec("SUPER + SHIFT + O",          "obsidian --enable-wayland-ime")
exec("SUPER + SHIFT + W",          "typora --enable-wayland-ime")
exec("SUPER + SHIFT + Y",          "zen-browser https://youtube.com/")

-- Screenshot: hyprshot region → satty, saved and copied to clipboard
exec("Print", "bash -c 'mkdir -p ~/Pictures/Screenshots && hyprshot -m region --raw | satty --filename - --output-filename ~/Pictures/Screenshots/satty-$(date +%Y%m%d-%H%M%S).png --early-exit --copy-command wl-copy'")

local dirs = {
    { vim = "h", arrow = "left",  dir = "left",  resize = { x = -40, y = 0 } },
    { vim = "l", arrow = "right", dir = "right", resize = { x = 40,  y = 0 } },
    { vim = "k", arrow = "up",    dir = "up",    resize = { x = 0,   y = -40 } },
    { vim = "j", arrow = "down",  dir = "down",  resize = { x = 0,   y = 40 } },
}
for _, d in ipairs(dirs) do
    hl.bind("SUPER + " .. d.vim,           hl.dsp.focus({ direction = d.dir }))
    hl.bind("SUPER + " .. d.arrow,         hl.dsp.focus({ direction = d.dir }))
    hl.bind("SUPER + SHIFT + " .. d.vim,   hl.dsp.window.move({ direction = d.dir }))
    hl.bind("SUPER + CTRL + " .. d.vim,    hl.dsp.window.resize({ x = d.resize.x, y = d.resize.y, relative = true }))
end

for i = 1, 9 do
    hl.bind("SUPER + " .. i,         hl.dsp.focus({ workspace = i }))
    hl.bind("SUPER + SHIFT + " .. i, hl.dsp.window.move({ workspace = i }))
    hl.bind("SUPER + ALT + " .. i,   hl.dsp.group.active({ index = i }))
end

-- Groups (tabbed window stacks)
hl.bind("SUPER + G",           hl.dsp.group.toggle())
hl.bind("SUPER + Tab",         hl.dsp.group.next())
hl.bind("SUPER + SHIFT + Tab", hl.dsp.group.prev())

hl.bind("SUPER + mouse:272", hl.dsp.window.drag(),   { mouse = true })
hl.bind("SUPER + mouse:273", hl.dsp.window.resize(), { mouse = true })

-- Routed through DMS IPC so the shell renders its OSD
local lockedRepeat = { locked = true, repeating = true }
exec("XF86AudioRaiseVolume",  "dms ipc call audio increment 5",  lockedRepeat)
exec("XF86AudioLowerVolume",  "dms ipc call audio decrement 5",  lockedRepeat)
exec("XF86MonBrightnessUp",   'dms ipc call brightness increment 5 ""', lockedRepeat)
exec("XF86MonBrightnessDown", 'dms ipc call brightness decrement 5 ""', lockedRepeat)
exec("XF86KbdBrightnessUp",   "dms ipc call brightness increment 10 leds:tpacpi::kbd_backlight", lockedRepeat)
exec("XF86KbdBrightnessDown", "dms ipc call brightness decrement 10 leds:tpacpi::kbd_backlight", lockedRepeat)

local locked = { locked = true }
exec("XF86AudioMute",    "dms ipc call audio mute",    locked)
exec("XF86AudioMicMute", "dms ipc call audio micmute", locked)
exec("XF86AudioPlay",    "playerctl play-pause",       locked)
exec("XF86AudioPause",   "playerctl play-pause",       locked)
exec("XF86AudioNext",    "playerctl next",             locked)
exec("XF86AudioPrev",    "playerctl previous",         locked)

exec("switch:Lid Switch", "~/.config/hypr/clamshell_mode.sh open", locked)
