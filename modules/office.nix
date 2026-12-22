{
  config,
  lib,
  pkgs,
  ...
}:
let
  cfg = config.workstation.office;
in

{
  options.workstation.office = {
    enable = lib.mkEnableOption "Office suite for Nixos";

    obsidian = lib.mkEnableOption "Obsidian" // {
      default = true;
    };
    anki = lib.mkEnableOption "Anki with AnkiConnect (flashcard sync from Obsidian)" // {
      default = true;
    };
    calculator = lib.mkEnableOption "Gnome Calculator" // {
      default = true;
    };
    libreoffice = lib.mkEnableOption "LibreOffice" // {
      default = true;
    };
  };

  config = lib.mkIf cfg.enable {
    environment.systemPackages =
      lib.optionals cfg.calculator [ pkgs.gnome-calculator ]
      ++ lib.optionals cfg.obsidian [ pkgs.obsidian ]
      ++ lib.optionals cfg.anki [ (pkgs.anki.withAddons [ pkgs.ankiAddons.anki-connect ]) ]
      ++ lib.optionals cfg.libreoffice [ pkgs.libreoffice-fresh ];
  };

}
