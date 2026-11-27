{
  config,
  lib,
  pkgs,
  ...
}:
let
  cfg = config.workstation.localsend;

  # localsend 1.18.0 in nixpkgs ships without zlib on its library path, so
  # localsend_app dies with "libz.so.1: cannot open shared object file".
  # Wrap the binary to add zlib (cheap: no Flutter rebuild). Drop this once
  # upstream nixpkgs fixes the package.
  localsend = pkgs.symlinkJoin {
    name = "localsend-${pkgs.localsend.version}-zlibfix";
    paths = [ pkgs.localsend ];
    nativeBuildInputs = [ pkgs.makeWrapper ];
    postBuild = ''
      wrapProgram $out/bin/localsend_app \
        --prefix LD_LIBRARY_PATH : ${lib.makeLibraryPath [ pkgs.zlib ]}
    '';
    inherit (pkgs.localsend) meta;
  };
in
{
  options.workstation.localsend.enable = lib.mkEnableOption "LocalSend file sharing";
  config = lib.mkIf cfg.enable {
    environment.systemPackages = [ localsend ];
    networking.firewall.allowedTCPPorts = [ 53317 ];
    networking.firewall.allowedUDPPorts = [ 53317 ];
  };
}
