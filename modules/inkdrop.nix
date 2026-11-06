{
  config,
  lib,
  pkgs,
  ...
}:

let
  cfg = config.workstation.inkdrop;
in
{
  options.workstation.inkdrop.enable = lib.mkEnableOption "Inkdrop";

  # Its own module rather than baseline.packages.apps: the AppImage is a 134 MB
  # unfree blob behind a subscription, so only the host that signs in should
  # fetch it.  Defaults off in the workstation profile for that reason.
  config = lib.mkIf cfg.enable {
    environment.systemPackages = [
      (pkgs.callPackage ../pkgs/inkdrop.nix { })
    ];
  };
}
