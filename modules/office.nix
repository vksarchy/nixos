{
  config,
  lib,
  pkgs,
  ...
}:
let
  cfg = config.workstation.office;

  # Obsidian 1.15.1 upstream ships Electron 43.8.9. With nixpkgs' current
  # Electron 45 (and 44), its main process crashes on startup with
  # "TypeError: Cannot read properties of undefined (reading 'origin')"
  # because webRequest details.frame is undefined for app:// requests.
  # Pin to the matching Electron major until the package/upstream catches up.
  obsidian = pkgs.obsidian.override { electron = pkgs.electron_43; };
in

{
  options.workstation.office = {
    enable = lib.mkEnableOption "Office suite for Nixos";

    obsidian = lib.mkEnableOption "Obsidian" // {
      default = true;
    };
    calculator = lib.mkEnableOption "Gnome Calculator" // {
      default = true;
    };
    # libreoffice = lib.mkEnableOption "libreoffice" // {default = false;};
  };

  config = lib.mkIf cfg.enable {
    environment.systemPackages =
      lib.optionals cfg.calculator [ pkgs.gnome-calculator ]
      ++ lib.optionals cfg.obsidian [ obsidian ];
    # ++ lib.optionals cfg.libreoffice [ pkgs.libreoffice ];
  };

}
