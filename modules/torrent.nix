# Optional, if a tracker ever needs the port opened. This module only sets
# systemPackages, so adding it means dropping mkAppModule for a hand-written
# module again:
#   networking.firewall.allowedTCPPorts = [ 6881 ];
#   networking.firewall.allowedUDPPorts = [ 6881 ];
import ../lib/mkAppModule.nix {
  name = "torrent";
  description = "Torrent client (qBittorrent)";

  apps =
    { pkgs, ... }:
    {
      qbittorrent = {
        package = pkgs.qbittorrent;
        description = "qBittorrent";
      };
    };
}
