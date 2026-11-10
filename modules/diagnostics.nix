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
    wireshark = lib.mkEnableOption "Wireshark packet capture" // {
      default = true;
    };
  };

  config = lib.mkIf cfg.enable {
    environment.systemPackages =
      lib.optionals cfg.ventoy [ pkgs.ventoy ] ++ lib.optionals cfg.smartmontools [ pkgs.smartmontools ];

    nixpkgs.config.allowInsecurePredicate = lib.mkIf cfg.ventoy (
      pkg: builtins.elem (lib.getName pkg) [ "ventoy" ]
    );

    # The module, not environment.systemPackages: capturing needs a setcap
    # wrapper on dumpcap plus the "wireshark" group, and only the module
    # installs those.  A bare package entry leaves capture root-only.
    # programs.wireshark.package defaults to wireshark-cli (tshark alone), so
    # the GUI has to be asked for by name.
    programs.wireshark = lib.mkIf cfg.wireshark {
      enable = true;
      package = pkgs.wireshark;
    };
    users.users.sid.extraGroups = lib.mkIf cfg.wireshark [ "wireshark" ];
  };
}
