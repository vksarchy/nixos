{
  pkgs,
  lib,
  hostName,
  inputs,
  ...
}:
let
  niriConfigSrc =
    if
      builtins.elem hostName [
        "prometheus"
        "potato"
      ]
    then
      ../config/niri/config.laptop.kdl
    else
      ../config/niri/config.desktop.kdl;

  # potato shares the laptop config but skips the btop window at login (~150 MB
  # of ghostty + btop on an 8 GB box); Mod+Shift+B still opens it on demand.
  btopAutostart = ''spawn-at-startup "ghostty" "--class=com.mitchellh.ghostty.btop" "-e" "btop"'';
  laptopKdl = builtins.readFile ../config/niri/config.laptop.kdl;
  niriConfig =
    if hostName == "potato" then
      assert lib.assertMsg (lib.hasInfix btopAutostart laptopKdl)
        "home/niri.nix: btop spawn-at-startup line not found in config.laptop.kdl; update btopAutostart";
      builtins.replaceStrings
        [ btopAutostart ]
        [ "// (btop autostart dropped on potato by home/niri.nix)" ]
        laptopKdl
    else
      builtins.readFile niriConfigSrc;

  # Absolute path required: swayidle's systemd unit only puts bash on PATH,
  # so bare `noctalia` fails with "command not found" (see journal).
  noctaliaBin = lib.getExe inputs.noctalia.packages.${pkgs.stdenv.hostPlatform.system}.default;
  lockCmd = "${noctaliaBin} msg session lock";
in
{
  xdg.configFile = {
    "niri/config.kdl".text = niriConfig;
    "niri/noctalia.kdl".source = ../config/niri/noctalia.kdl;
    "ghostty/config".source = ../config/ghostty/tokyo-night.ghostty;
    # Lives here, next to the Alt+Space binding, so every niri host gets it;
    # without it fuzzel falls back to its bright default colours.
    "fuzzel/fuzzel.ini".source = ../config/fuzzel/tokyonight.fuzzel.ini;
    "niri/scripts/smart-auto-hide-bar.sh" = {
      source = ../config/niri/smart-auto-hide-bar.sh;
      executable = false;
    };
  };

  # swayidle: 3 min idle lock + before-sleep lock on lid/suspend (Restart=always)
  services.swayidle = {
    enable = true;
    # Attrset keyed by event name; the list form is deprecated. The
    # submodule's keys are the swayidle events themselves (before-sleep,
    # after-resume, lock, unlock), each taking the command directly.
    events.before-sleep = lockCmd;
    timeouts = [
      {
        timeout = 180;
        command = lockCmd;
      }
    ];
  };

  home.sessionVariables = {
    NIXOS_OZONE_WL = "1";
  };

  # Desktop-wide dark preference: GTK4/libadwaita apps, the xdg portal, and
  # Firefox/Chromium (prefers-color-scheme) all read this key.
  dconf.settings."org/gnome/desktop/interface".color-scheme = "prefer-dark";

  stylix = {
    autoEnable = false;
    targets = {
      gtk.enable = true;
      qt.enable = true;
    };
  };
}
