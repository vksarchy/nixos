{
  config,
  lib,
  pkgs,
  ...
}:
let
  cfg = config.workstation.diagnostics;
in
{
  options.workstation.diagnostics = {
    enable = lib.mkEnableOption "diagnostic tools";
    ventoy = lib.mkEnableOption "Ventoy USB boot creator" // {
      default = true;
    };
    smartmontools = lib.mkEnableOption "drive health checks (smartctl)" // {
      default = true;
    };
  };

  config = lib.mkIf cfg.enable {
    environment.systemPackages =
      lib.optionals cfg.ventoy [ pkgs.ventoy ] ++ lib.optionals cfg.smartmontools [ pkgs.smartmontools ];

    nixpkgs.config.allowInsecurePredicate = lib.mkIf cfg.ventoy (
      pkg: builtins.elem (lib.getName pkg) [ "ventoy" ]
    );
  };
}
