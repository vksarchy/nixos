# oxwm: dwm-style tiling window manager written in Zig (X11, not Wayland).
# https://github.com/tonybanters/oxwm
#
# Uses the nixpkgs package and module (services.xserver.windowManager.oxwm),
# so there is no flake input to keep in sync. It sits next to niri as a
# second session: ly lists both, niri stays the default.
#
# Config is ~/.config/oxwm/config.lua, written by oxwm on first launch (or
# `oxwm --init`) and left mutable on purpose so Mod+Shift+R reloads edits.
{
  config,
  lib,
  pkgs,
  ...
}:
let
  cfg = config.workstation.oxwm;
in
{
  options.workstation.oxwm = {
    enable = lib.mkEnableOption "oxwm X11 session alongside niri";
  };

  config = lib.mkIf cfg.enable {
    # oxwm is an X11 WM, so the X server has to exist for ly to start it.
    # Keyboard remapping is unaffected: kanata works below X at evdev level.
    services.xserver.enable = true;
    services.xserver.windowManager.oxwm.enable = true;

    environment.systemPackages = with pkgs; [
      dmenu # default Mod+D launcher in the generated config.lua
    ];
  };
}
