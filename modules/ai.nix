{
  config,
  lib,
  pkgs,
  ...
}:
let
  cfg = config.workstation.ai;
in
{
  options.workstation.ai = {
    enable = lib.mkEnableOption "AI coding & local LLM tools";

    lmstudio = lib.mkEnableOption "LM Studio" // {
      default = false;
    };
  };

  config = lib.mkIf cfg.enable {
    environment.systemPackages = lib.optionals cfg.lmstudio [
      pkgs.lmstudio
    ];
  };
}
