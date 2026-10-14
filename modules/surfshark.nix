{
  config,
  lib,
  pkgs,
  ...
}:
let
  cfg = config.workstation.surfshark;
in
{
  options.workstation.surfshark = {
    enable = lib.mkEnableOption "Surfshark VPN via WireGuard";
    privateKeyFile = lib.mkOption {
      # nullOr with a null default rather than a bare path with no default.
      # With no default, wg-quick's own definitions force the value while
      # config.assertions is still being evaluated, so the module system's
      # generic "was accessed but has no value defined" is thrown before the
      # assertion below can report anything. Upstream
      # networking.wg-quick.interfaces.<n>.privateKeyFile is itself
      # `null or string`, so handing it null is legal and keeps the assertion
      # as the first failure.
      type = lib.types.nullOr lib.types.path;
      default = null;
      description = "Path to agenix-decrypted Surfshark private key";
      example = config.age.secrets.surfshark-key.path or "/run/agenix/surfshark-key";
    };
    endpoint = lib.mkOption {
      type = lib.types.str;
      description = "Surfshark WireGuard server host:port";
      example = "us-nyc.prod.surfshark.com:51820";
    };
    serverPublicKey = lib.mkOption {
      type = lib.types.str;
      description = "Surfshark server WireGuard public key";
      example = "gNulCx0s1X2cG3JkLmNpQrStUvWxYzAbCdEfGhIjKlMn=";
    };
    address = lib.mkOption {
      type = lib.types.listOf lib.types.str;
      default = [ "10.14.0.2/16" ];
      description = "WireGuard interface address(es) assigned by Surfshark";
    };
    dns = lib.mkOption {
      type = lib.types.listOf lib.types.str;
      default = [
        "162.252.172.57"
        "149.154.159.92"
      ];
      description = "Surfshark DNS servers";
    };
    allowedIPsAsExceptions = lib.mkOption {
      type = lib.types.listOf lib.types.str;
      default = [ ];
      example = [ "192.168.0.0/24" ];
      description = "Subnets to route outside the VPN tunnel (LAN, etc.)";
    };
  };

  config = lib.mkIf cfg.enable {
    assertions = [
      {
        assertion = cfg.privateKeyFile != null;
        message = ''
          workstation.surfshark.enable is true but
          workstation.surfshark.privateKeyFile is not set. Set it to the
          runtime path of the decrypted WireGuard key, e.g.
          privateKeyFile = config.age.secrets.surfshark-key.path;
        '';
      }
    ];

    environment.systemPackages = [ pkgs.wireguard-tools ];

    # Guarded on privateKeyFile so the assertion above is what a user sees.
    # wg-quick throws "Only one of privateKey, configFile or privateKeyFile
    # may be set" from its own systemd service generation, which runs while
    # config.assertions is being forced -- so with the interface defined
    # unconditionally that throw always pre-empts the assertion message.
    networking.wg-quick.interfaces.wg-surfshark = lib.mkIf (cfg.privateKeyFile != null) {
      address = cfg.address;
      dns = cfg.dns;
      privateKeyFile = cfg.privateKeyFile;

      peers = [
        {
          publicKey = cfg.serverPublicKey;
          # Full tunnel. "::/0" is here to close an IPv6 leak rather than to
          # carry v6: the interface has no v6 address, so including it makes
          # wg-quick install v6 policy rules that send v6 into a tunnel which
          # cannot answer, and applications fall back to v4 inside the tunnel.
          # Without it, wg-quick installs no v6 rules at all and every AAAA
          # site (Google, Cloudflare, most large sites) bypasses the VPN over
          # the native connection, exposing the real address.
          allowedIPs = [
            "0.0.0.0/0"
            "::/0"
          ];
          endpoint = cfg.endpoint;
          persistentKeepalive = 25;
        }
      ];

      postUp = ''
        IFACE=$(${lib.getExe' pkgs.iproute2 "ip"} route show default | head -n1 | ${lib.getExe' pkgs.gawk "awk"} '{print $5}')
        ${lib.getExe' pkgs.iproute2 "ip"} route show dev $IFACE proto kernel | while read subnet _; do
          ${lib.getExe' pkgs.iproute2 "ip"} route add $subnet dev $IFACE || true
        done
      '';
      preDown = ''
        IFACE=$(${lib.getExe' pkgs.iproute2 "ip"} route show default | head -n1 | ${lib.getExe' pkgs.gawk "awk"} '{print $5}')
        ${lib.getExe' pkgs.iproute2 "ip"} route show dev $IFACE proto kernel | while read subnet _; do
          ${lib.getExe' pkgs.iproute2 "ip"} route del $subnet dev $IFACE || true
        done
      '';
    };
  };
}
