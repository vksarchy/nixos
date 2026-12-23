-- oxwm on potato. Mod is Super (the Command key).
-- This file is linked read-only from the nix store: edit it in ~/nixos,
-- rebuild, then press Mod+Shift+R.
---@module 'oxwm'

local mod = "Mod4"
local terminal = "alacritty"

oxwm.set_terminal(terminal)
oxwm.set_modkey(mod)
oxwm.set_tags({ "1", "2", "3", "4", "5", "6", "7", "8", "9" })

oxwm.border.set_width(2)
oxwm.border.set_focused_color("#a7c080")
oxwm.border.set_unfocused_color("#475258")
oxwm.gaps.set_smart(true)
oxwm.gaps.set_inner(5, 5)
oxwm.gaps.set_outer(5, 5)

-- Bar
oxwm.bar.set_font("monospace:size=10")
oxwm.bar.set_blocks({
    oxwm.bar.block.ram({ format = "Ram {used}/{total} GB  ", interval = 5, color = "#7fbbb3", underline = false }),
    oxwm.bar.block.battery({
        format = "Bat {}%  ",
        charging = "Bat {}% +  ",
        discharging = "Bat {}%  ",
        full = "Bat full  ",
        interval = 30,
        color = "#a7c080",
        underline = false,
    }),
    oxwm.bar.block.datetime({ format = "{}", date_format = "%a %d %b %H:%M", interval = 5, color = "#d3c6aa", underline = false }),
})
oxwm.bar.set_scheme_normal("#859289", "#2d353b", "#2d353b")
oxwm.bar.set_scheme_occupied("#d3c6aa", "#2d353b", "#2d353b")
oxwm.bar.set_scheme_selected("#a7c080", "#2d353b", "#a7c080")
oxwm.bar.set_scheme_urgent("#e67e80", "#2d353b", "#e67e80")

local function sh(cmd)
    return oxwm.spawn({ "sh", "-c", cmd })
end

-- Programs
oxwm.key.bind({ mod }, "Return", oxwm.spawn_terminal())
oxwm.key.bind({ mod }, "D", sh("dmenu_run -l 10"))
oxwm.key.bind({ mod }, "W", sh("firefox"))
oxwm.key.bind({ mod }, "S", sh("maim -s | xclip -selection clipboard -t image/png"))
oxwm.key.bind({ mod, "Shift" }, "L", sh("i3lock -c 2d353b"))

-- Windows and layouts
oxwm.key.bind({ mod }, "Q", oxwm.client.kill())
oxwm.key.bind({ mod }, "J", oxwm.client.focus_stack(1))
oxwm.key.bind({ mod }, "K", oxwm.client.focus_stack(-1))
oxwm.key.bind({ mod, "Shift" }, "J", oxwm.client.move_stack(1))
oxwm.key.bind({ mod, "Shift" }, "K", oxwm.client.move_stack(-1))
oxwm.key.bind({ mod }, "H", oxwm.set_master_factor(-5))
oxwm.key.bind({ mod }, "L", oxwm.set_master_factor(5))
oxwm.key.bind({ mod, "Shift" }, "F", oxwm.client.toggle_fullscreen())
oxwm.key.bind({ mod, "Shift" }, "Space", oxwm.client.toggle_floating())
oxwm.key.bind({ mod }, "N", oxwm.layout.cycle())

oxwm.key.bind({ mod, "Shift" }, "Slash", oxwm.show_keybinds())
oxwm.key.bind({ mod, "Shift" }, "R", oxwm.restart())
oxwm.key.bind({ mod, "Shift" }, "Q", oxwm.quit())

for i = 1, 9 do
    oxwm.key.bind({ mod }, tostring(i), oxwm.tag.view(i - 1))
    oxwm.key.bind({ mod, "Shift" }, tostring(i), oxwm.tag.move_to(i - 1))
end

-- Media keys
oxwm.key.bind({}, "XF86AudioRaiseVolume", sh("wpctl set-volume -l 1 @DEFAULT_AUDIO_SINK@ 5%+"))
oxwm.key.bind({}, "XF86AudioLowerVolume", sh("wpctl set-volume @DEFAULT_AUDIO_SINK@ 5%-"))
oxwm.key.bind({}, "XF86AudioMute", sh("wpctl set-mute @DEFAULT_AUDIO_SINK@ toggle"))
oxwm.key.bind({}, "XF86MonBrightnessUp", sh("brightnessctl set 5%+"))
oxwm.key.bind({}, "XF86MonBrightnessDown", sh("brightnessctl set 5%-"))

-- Lock on suspend (lid close)
oxwm.autostart("xss-lock -- i3lock -c 2d353b")
