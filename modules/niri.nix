{
  config,
  lib,
  pkgs,
  inputs,
  ...
}:
let
  cfg = config.workstation.niri;
  theme = import ../theme;
  font = import ../font;
  stylixFont = f: {
    inherit (f) name;
    package = f.package pkgs;
  };
  system = pkgs.stdenv.hostPlatform.system;
  noctalia = lib.getExe inputs.noctalia.packages.${system}.default;

  # One front door for the shell, so niri binds and swayidle don't hardcode
  # noctalia's IPC. Absolute paths: swayidle's unit only has bash on PATH.
  shellctl = pkgs.writeShellScriptBin "shellctl" ''
    case "$1" in
      start) exec ${noctalia} ;;
      lock) exec ${noctalia} msg session lock ;;
      settings) exec ${noctalia} msg settings-toggle ;;
      media-toggle) exec ${noctalia} msg media toggle ;;
      media-next) exec ${noctalia} msg media next ;;
      media-prev) exec ${noctalia} msg media previous ;;
      volume-up | volume-down | volume-mute) exec ${noctalia} msg "$1" ;;
      pomodoro-toggle) exec ${noctalia} msg plugin thepunkoff/pomodoro:pomodoro all toggle ;;
      *) echo "usage: shellctl start|lock|settings|media-toggle|media-next|media-prev|volume-up|volume-down|volume-mute|pomodoro-toggle" >&2; exit 2 ;;
    esac
  '';
in
{
  options.workstation.niri = {
    enable = lib.mkEnableOption "Niri-based workstation environment";
  };

  config = lib.mkIf cfg.enable {
    programs.niri.enable = true;

    qt = {
      enable = true;
    };

    # Stylix: system-wide base16 theming (GTK, Qt, terminals, etc.)
    stylix = {
      enable = true;
      autoEnable = true;
      base16Scheme = "${pkgs.base16-schemes}/share/themes/${theme.base16}.yaml";
      polarity = "dark";
      # Without this stylix sets GTK/Qt fonts to its DejaVu defaults.
      fonts = {
        monospace = stylixFont font.mono;
        sansSerif = stylixFont font.sans;
        serif = stylixFont font.serif;
      };
      cursor = {
        name = "BreezeX-RosePine-Linux";
        package = pkgs.rose-pine-cursor;
        size = 24;
      };
    };

    environment.systemPackages =
      with pkgs;
      [
        shellctl
        inputs.noctalia.packages.${system}.default
        # The ai-usagebar bar plugin runs this CLI; it must be on the shell's PATH.
        inputs.ai-usagebar.packages.${pkgs.stdenv.hostPlatform.system}.default
        xwayland-satellite
        swayimg
        nemo
        fuzzel
        gpu-screen-recorder
        wl-clipboard
        mpvpaper
        swayidle
      ];

    # Nemo lists and mounts USB drives through gvfs, which needs udisks2.
    services.udisks2.enable = true;
    services.gvfs.enable = true;

    services.displayManager = {
      ly = {
        enable = true;
        settings = {
          animation = "matrix";
        };
      };
      defaultSession = "niri";
    };
  };
}
