-------------------------------------------------------------------------------
-- oxwm config for tomato: the niri Alt bindings, ported.
-------------------------------------------------------------------------------
-- Managed by home/oxwm.nix, which prepends `colors` (from theme/) and `font`
-- (from font/) above this file. It is read-only on disk: edit
-- config/oxwm/config.lua in the nixos repo and rebuild, then Mod4+Shift+R.
--
-- Mapping from niri (config/niri/config.laptop.kdl) to oxwm:
--   column                       -> window in the "scrolling" layout
--   focus/move-column-left/right -> focus_stack / move_stack (-1 / +1)
--   workspace                    -> tag
--   focus-workspace-down/up      -> tag.view_next / view_previous
--   maximize-column              -> monocle layout
-- niri things with no oxwm equivalent (overview, window heights inside a
-- column, Mod+wheel scrolling) are left out on purpose.
-------------------------------------------------------------------------------

local alt = "Mod1"
local super = "Mod4"
local terminal = "ghostty"

oxwm.set_terminal(terminal)
-- Mouse drag/resize stays on Super so Alt+click still reaches applications.
oxwm.set_modkey(super)
oxwm.set_tags({ "1", "2", "3", "4", "5", "6", "7", "8", "9" })
oxwm.set_layout("scrolling")
oxwm.set_layout_symbol("scrolling", "[S]")
oxwm.set_layout_symbol("tiling", "[T]")
oxwm.set_layout_symbol("monocle", "[M]")
oxwm.set_layout_symbol("normie", "[F]")

-------------------------------------------------------------------------------
-- Appearance
-------------------------------------------------------------------------------
oxwm.border.set_width(2)
oxwm.border.set_focused_color(colors.accent)
oxwm.border.set_unfocused_color(colors.bgDim)
oxwm.gaps.set_smart(true)
oxwm.gaps.set_inner(8, 8)
oxwm.gaps.set_outer(8, 8)
oxwm.set_floating_position("center")

oxwm.bar.set_font(font)
oxwm.bar.set_blocks({
    oxwm.bar.block.ram({ format = "Ram: {used}/{total} GB", interval = 5, color = colors.blue, underline = true }),
    oxwm.bar.block.static({ text = "│", interval = 999999999, color = colors.grey, underline = false }),
    oxwm.bar.block.datetime({
        format = "{}",
        date_format = "%a, %b %d - %-I:%M %P",
        interval = 1,
        color = colors.aqua,
        underline = true,
    }),
    oxwm.bar.block.static({ text = "│", interval = 999999999, color = colors.grey, underline = false }),
    oxwm.bar.block.battery({
        format = "Bat: {}%",
        charging = "⚡ Bat: {}%",
        discharging = "Bat: {}%",
        full = "✓ Bat: {}%",
        interval = 30,
        color = colors.green,
        underline = true,
    }),
})
oxwm.bar.set_scheme_normal(colors.fgDim, colors.bg, colors.bg2)
oxwm.bar.set_scheme_occupied(colors.aqua, colors.bg, colors.aqua)
oxwm.bar.set_scheme_selected(colors.accent, colors.bg, colors.purple)
oxwm.bar.set_scheme_urgent(colors.red, colors.bg, colors.red)

-------------------------------------------------------------------------------
-- Window rules
-------------------------------------------------------------------------------
oxwm.rule.add({ instance = "gimp", floating = true })

-------------------------------------------------------------------------------
-- Launchers (niri: Alt+Space fuzzel, Alt+Ctrl+Return ghostty, ...)
-------------------------------------------------------------------------------
local function sh(cmd)
    return oxwm.spawn({ "sh", "-c", cmd })
end

oxwm.key.bind({ alt, "Control" }, "Return", oxwm.spawn_terminal())
oxwm.key.bind({ alt }, "Space", oxwm.spawn({ "rofi", "-show", "drun" }))

-- Layout picker: same list and kanata-switch call as niri's Alt+K, with rofi
-- in place of fuzzel.
oxwm.key.bind({ alt }, "K", sh(
    "printf '🪙 cheapino\\n🔥 colemak\\n🌽 corne\\n🐢 qwerty\\n'"
    .. " | rofi -dmenu -p 'layout' | awk '{print $2}' | xargs -r pkexec kanata-switch"
))

-- Software replug for the Corne (corne-reset, modules/kanata/kanata.nix).
oxwm.key.bind({ alt, "Shift" }, "R", sh(
    "/run/wrappers/bin/sudo -n /run/current-system/sw/bin/corne-reset"
    .. " && notify-send 'Corne reset' 'USB device re-authorized'"
))

-- Lock (niri: shellctl lock). i3lock, not swaylock: swaylock is Wayland-only.
oxwm.key.bind({ alt }, "L", oxwm.spawn({ "i3lock", "-c", colors.bg:sub(2) }))

oxwm.key.bind({ alt }, "B", oxwm.spawn({ "calibre" }))
oxwm.key.bind({ alt }, "D", sh("emacsclient -c -a ''"))
oxwm.key.bind({ alt }, "U", sh("ghostty -e yazi ~/Videos"))
oxwm.key.bind({ alt, "Control" }, "F", oxwm.spawn({ "nemo" }))
oxwm.key.bind({ super, "Control" }, "N", oxwm.spawn({ "neovide" }))
oxwm.key.bind({ alt }, "Q", oxwm.spawn({ "/home/sid/.local/bin/webapp", "whatsapp", "https://web.whatsapp.com" }))
oxwm.key.bind({ alt, "Control" }, "O", oxwm.spawn({ "/home/sid/.local/bin/webapp", "OneDrive", "https://onedrive.live.com/" }))
oxwm.key.bind({ alt, "Control" }, "P", oxwm.spawn({ "/home/sid/.local/bin/webapp", "Google Photos", "https://photos.google.com/" }))
oxwm.key.bind({ alt }, "H", oxwm.spawn({ "/home/sid/.local/bin/webapp", "maps", "https://www.google.com/maps/@13.0587952,80.2349081,17z" }))

oxwm.key.bind({ alt, "Shift" }, "T", sh("python3 /home/sid/.local/bin/toggle-audio-sink"))

-- Universal copy/paste (modules/oxwm.nix: universal-clip-x11).
oxwm.key.bind({ alt }, "C", oxwm.spawn({ "universal-clip-x11", "copy" }))
oxwm.key.bind({ alt }, "V", oxwm.spawn({ "universal-clip-x11", "paste" }))

-- Region screenshot to the clipboard (niri: Alt+Shift+S).
oxwm.key.bind({ alt, "Shift" }, "S", sh("maim -s | xclip -selection clipboard -t image/png"))

-------------------------------------------------------------------------------
-- Windows
-------------------------------------------------------------------------------
oxwm.key.bind({ alt }, "W", oxwm.client.kill())

-- Colemak left/right (N/E) and the arrow keys, as in niri.
oxwm.key.bind({ alt }, "N", oxwm.client.focus_stack(-1))
oxwm.key.bind({ alt }, "E", oxwm.client.focus_stack(1))
oxwm.key.bind({ alt }, "Left", oxwm.client.focus_stack(-1))
oxwm.key.bind({ alt }, "Right", oxwm.client.focus_stack(1))

oxwm.key.bind({ alt, "Control" }, "N", oxwm.client.move_stack(-1))
oxwm.key.bind({ alt, "Control" }, "Left", oxwm.client.move_stack(-1))
oxwm.key.bind({ alt, "Control" }, "Right", oxwm.client.move_stack(1))
oxwm.key.bind({ alt, "Control" }, "E", oxwm.client.move_stack(1))

oxwm.key.bind({ alt }, "F", oxwm.layout.set("monocle"))
oxwm.key.bind({ alt, "Shift" }, "F", oxwm.client.toggle_fullscreen())
oxwm.key.bind({ alt }, "Tab", oxwm.layout.cycle())
oxwm.key.bind({ alt }, "BracketLeft", oxwm.inc_num_master(-1))
oxwm.key.bind({ alt }, "BracketRight", oxwm.inc_num_master(1))

-------------------------------------------------------------------------------
-- Tags (niri workspaces)
-------------------------------------------------------------------------------
oxwm.key.bind({ alt }, "I", oxwm.tag.view_next())
oxwm.key.bind({ alt }, "M", oxwm.tag.view_previous())
oxwm.key.bind({ alt }, "Page_Down", oxwm.tag.view_next())
oxwm.key.bind({ alt }, "Page_Up", oxwm.tag.view_previous())

for i = 1, 9 do
    local key = tostring(i)
    oxwm.key.bind({ alt }, key, oxwm.tag.view(i - 1))
    oxwm.key.bind({ alt, "Shift" }, key, oxwm.tag.move_to(i - 1))
end

-------------------------------------------------------------------------------
-- Session (niri: Shift+Alt+Delete quits; oxwm's own reload stays on Super)
-------------------------------------------------------------------------------
oxwm.key.bind({ alt, "Shift" }, "Delete", oxwm.quit())
oxwm.key.bind({ super, "Shift" }, "R", oxwm.restart())
oxwm.key.bind({ super, "Shift" }, "Slash", oxwm.show_keybinds())
