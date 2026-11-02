{
  config,
  lib,
  pkgs,
  inputs,
  ...
}:
let
  cfg = config.workstation.niri;
  system = pkgs.stdenv.hostPlatform.system;
  noctalia = lib.getExe inputs.noctalia.packages.${system}.default;
  dms = lib.getExe config.programs.dank-material-shell.package;

  # One front door for the shell, so niri binds and swayidle don't care which
  # shell runs. Absolute paths: swayidle's unit only has bash on PATH.
  shellctl = pkgs.writeShellScriptBin "shellctl" (
    if cfg.shell == "dms" then
      ''
        case "$1" in
          start) ;; # dms.service (systemd user unit) starts it
          lock) exec ${dms} ipc call lock lock ;;
          settings) exec ${dms} ipc call settings toggle ;;
          media-toggle) exec ${dms} ipc call mpris playPause ;;
          volume-up) exec ${dms} ipc call audio increment 5 ;;
          volume-down) exec ${dms} ipc call audio decrement 5 ;;
          volume-mute) exec ${dms} ipc call audio mute ;;
          *) echo "usage: shellctl start|lock|settings|media-toggle|volume-up|volume-down|volume-mute" >&2; exit 2 ;;
        esac
      ''
    else
      ''
        case "$1" in
          start) exec ${noctalia} ;;
          lock) exec ${noctalia} msg session lock ;;
          settings) exec ${noctalia} msg settings-toggle ;;
          media-toggle) exec ${noctalia} msg media toggle ;;
          volume-up | volume-down | volume-mute) exec ${noctalia} msg "$1" ;;
          *) echo "usage: shellctl start|lock|settings|media-toggle|volume-up|volume-down|volume-mute" >&2; exit 2 ;;
        esac
      ''
  );
in
{
  options.workstation.niri = {
    enable = lib.mkEnableOption "Niri-based workstation environment";
    shell = lib.mkOption {
      type = lib.types.enum [
        "noctalia"
        "dms"
      ];
      default = "noctalia";
      description = "Desktop shell (bar, launcher, lock screen): Noctalia or Dux Shell (DMS 2.0).";
    };
  };

  config = lib.mkIf cfg.enable {
    programs.niri.enable = true;

    programs.dank-material-shell = lib.mkIf (cfg.shell == "dms") {
      enable = true;
      systemd.enable = true; # starts with graphical-session.target
      # Built against dux-shell's own nixpkgs (see flake.nix), with the
      # quickshell from the same set so the Qt versions match.
      package = inputs.dux-shell.packages.${system}.dms-shell;
      quickshell.package = inputs.dux-shell.inputs.nixpkgs.legacyPackages.${system}.quickshell;
    };

    qt = {
      enable = true;
    };

    # Stylix: system-wide base16 theming (GTK, Qt, terminals, etc.)
    stylix = {
      enable = true;
      autoEnable = true;
      base16Scheme = "${pkgs.base16-schemes}/share/themes/tokyo-night-dark.yaml";
      polarity = "dark";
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
      ]
      ++ lib.optionals (cfg.shell == "noctalia") [
        inputs.noctalia.packages.${system}.default
      ]
      ++ [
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
