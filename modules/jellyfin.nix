# Jellyfin media server: stream the local video library to the phone.
#
# Note this is the *server*. `workstation.media.jellyfin` is the unrelated
# desktop client (jellyfin-desktop) and the two are independent.
#
# ── Why the libraries are bind-mounted ──
# The library lives under /home/sid, which is 0700 sid:users, so the `jellyfin`
# system user cannot even traverse into it. The two obvious fixes are both
# wrong here:
#
#   * Loosening /home/sid to 0751 opens the whole home to every local user,
#     to buy access to one subdirectory.
#   * A shared `media` group does not work at all, because upstream sets
#     PrivateUsers=true on the unit. That runs Jellyfin in a user namespace
#     where only its own uid/gid, root and nobody are mapped, so every other
#     gid -- including a supplementary one -- appears as nobody and the group
#     permission check never matches. It fails silently, as a permission
#     denied on scan rather than anything naming the group.
#
# So instead each library is bind-mounted read-only into the service's own
# mount namespace under `mediaRoot`. systemd sets those mounts up as root
# before dropping privileges, so the 0700 on /home/sid is no obstacle, and
# afterwards path resolution inside the namespace never touches /home/sid:
# Jellyfin reaches the files through /srv/media/<name>, whose own inode is the
# library directory (0755), so the "other" read bits are enough and no group
# or uid mapping is involved. Read-only because Jellyfin keeps metadata in its
# dataDir unless you explicitly ask it to write NFO files beside the media.
{
  config,
  lib,
  ...
}:
let
  cfg = config.workstation.jellyfinServer;

  # https://jellyfin.org/docs/general/networking/
  # 8920 is the https port, which needs a cert we do not have, so it stays shut.
  tcpPorts = [ 8096 ];
  # 1900 is DLNA/SSDP, 7359 is Jellyfin's own client auto-discovery -- the
  # broadcast the Android app uses to find the server without typing a URL.
  udpPorts = [
    1900
    7359
  ];

  # iptables, not nftables: networking.nftables.enable is false here, so
  # networking.firewall.extraInputRules (which is injected into an nft ruleset)
  # would be silently inert. extraCommands is interpolated at
  # firewall-iptables.nix:235, before the chain-closing jump to
  # nixos-fw-log-refuse at :238, so a plain -A lands ahead of the refuse.
  rulesFor =
    op: subnet:
    let
      ipt = if lib.hasInfix ":" subnet then "ip6tables" else "iptables";
      rule =
        proto: port:
        "${ipt} -w ${op} nixos-fw -p ${proto} -s ${subnet} --dport ${toString port} -j nixos-fw-accept";
    in
    map (rule "tcp") tcpPorts ++ map (rule "udp") udpPorts;

  # Every rule gets `suffix` appended individually, so a `|| true` guard
  # applies to each deletion rather than only the last line of the block.
  script =
    op: suffix:
    lib.concatMapStringsSep "\n" (r: r + suffix) (lib.concatMap (rulesFor op) cfg.trustedSubnets);
in
{
  options.workstation.jellyfinServer = {
    enable = lib.mkEnableOption "Jellyfin media server";

    libraries = lib.mkOption {
      type = lib.types.attrsOf lib.types.path;
      default = { };
      example = lib.literalExpression ''{ videos = "/home/sid/Videos"; }'';
      description = ''
        Library name -> host directory. Each is exposed to Jellyfin read-only
        at `''${mediaRoot}/<name>`, and *that* is the path to enter under
        Dashboard -> Libraries -> Add Media Library. The real host path is not
        reachable from inside the service, so entering it there will not work.
      '';
    };

    mediaRoot = lib.mkOption {
      type = lib.types.path;
      default = "/srv/media";
      description = ''
        Prefix the `libraries` are mounted under inside the service's mount
        namespace. The directory is created on the host too, but stays empty
        there: the mounts exist only within the unit.
      '';
    };

    trustedSubnets = lib.mkOption {
      type = lib.types.listOf lib.types.str;
      default = [
        "100.64.0.0/10" # Tailscale CGNAT range
        "fd7a:115c:a1e0::/48" # Tailscale IPv6 ULA
      ];
      example = [
        "192.168.1.0/24"
        "100.64.0.0/10"
      ];
      description = ''
        Source subnets allowed to reach the Jellyfin ports. This is
        deliberately not `services.jellyfin.openFirewall`: these are
        workstations, and on a laptop that joins cafe and airport wifi an
        unconditional open port offers a Jellyfin login page to the whole
        network. The default covers only the tailnet, which is
        machine-independent; add the LAN subnet per device.

        An empty list leaves the ports closed, which makes the server
        reachable only from the machine itself.
      '';
    };

    hardwareAcceleration = lib.mkEnableOption "VAAPI hardware transcoding" // {
      default = true;
    };

    hardwareDecodingCodecs = lib.mkOption {
      type = lib.types.attrsOf lib.types.bool;
      # What `vainfo` reports for prometheus's radeonsi/renoir APU (VCN 2.2),
      # not what Jellyfin offers in the UI. Enabling a codec the hardware
      # lacks is worse than leaving it off: ffmpeg fails to open the VAAPI
      # pipeline and the stream dies instead of falling back to software.
      # Override per device from that device's own `vainfo`.
      default = {
        h264 = true; # VAProfileH264 ConstrainedBaseline/Main/High, VLD
        hevc = true; # VAProfileHEVCMain, VLD
        hevc10bit = true; # VAProfileHEVCMain10, VLD
        mpeg2 = true; # VAProfileMPEG2Simple/Main, VLD
        vc1 = true; # VAProfileVC1Simple/Main/Advanced, VLD
        vp9 = true; # VAProfileVP9Profile0/2, VLD
        vp8 = false; # no VAProfileVP8 on this driver
        av1 = false; # VCN 2.2 has no AV1 at all, decode or encode
        hevcRExt10bit = false; # no range-extension profiles
        hevcRExt12bit = false;
      };
      description = "Codecs to decode with VAAPI; passed to services.jellyfin.transcoding.hardwareDecodingCodecs.";
    };

    vaapiDevice = lib.mkOption {
      type = lib.types.path;
      default = "/dev/dri/renderD128";
      description = ''
        VAAPI render node. Note that no group membership is set up for it, for
        the PrivateUsers reason in the header comment -- on NixOS the render
        node is already mode 0666, and the unit gets an explicit DeviceAllow,
        so the open succeeds on the "other" bits alone. Check with
        `ls -l /dev/dri` if transcoding fails to initialise.
      '';
    };
  };

  config = lib.mkIf cfg.enable {
    services.jellyfin = {
      enable = true;
      # The package propagates jellyfin-web and jellyfin-ffmpeg already, so
      # there is nothing to add to environment.systemPackages.
      openFirewall = false; # scoped by subnet instead -- see trustedSubnets

      hardwareAcceleration = {
        enable = cfg.hardwareAcceleration;
        type = "vaapi";
        device = cfg.vaapiDevice;
      };

      # Without this the settings below are written only on the very first
      # start, and from then on the unit just logs "encoding.xml already
      # exists and is different ... transcoding options NOT applied" and
      # carries on with whatever is on disk -- so the config here would quietly
      # stop describing reality. With it they are reapplied every start, and
      # the previous file is kept as encoding.xml.backup-<timestamp>. The cost
      # is that transcoding changes made in the web UI do not survive a
      # restart; make them here instead.
      forceEncodingConfig = true;

      transcoding = {
        enableHardwareEncoding = true;

        # Per-device: see the option's default and description.
        hardwareDecodingCodecs = cfg.hardwareDecodingCodecs;

        hardwareEncodingCodecs = {
          # H.264 encode is always on via enableHardwareEncoding and is the
          # safest target for any client. HEVC encode does work on this APU
          # (VAProfileHEVCMain, EncSlice) and the OnePlus decodes it in
          # hardware -- flip this to true for better quality per bitrate, at
          # the cost of browser clients that cannot play HEVC.
          hevc = false;
          av1 = false;
        };

        # Pull text subtitles out of the container and send them to the client
        # as a separate track. Without it a file whose subtitles are embedded
        # forces a full video transcode just to burn them into the picture --
        # the usual reason a file that should direct-play pins the CPU.
        enableSubtitleExtraction = true;

        # Stop ffmpeg racing far ahead of the player. / is at 87% (28G free)
        # and transcode segments land in /var/cache/jellyfin, so an unthrottled
        # transcode of a long file is a real way to fill the root filesystem --
        # which this host also holds its 16G swapfile on.
        throttleTranscoding = true;

        # Jellyfin tone-maps HDR with OpenCL or CUDA, neither of which this
        # radeonsi setup provides. Leaving it on makes HDR files fail to start
        # rather than tone-map.
        enableToneMapping = false;
      };
    };

    # mediaRoot has to exist on the host: systemd resolves the bind targets
    # against the real root when it builds the namespace.
    systemd.tmpfiles.settings.jellyfinMediaRoot.${cfg.mediaRoot}.d = {
      mode = "0755";
      user = "root";
      group = "root";
    };

    systemd.services.jellyfin.serviceConfig = {
      BindReadOnlyPaths = lib.mapAttrsToList (
        name: path: "${path}:${cfg.mediaRoot}/${name}"
      ) cfg.libraries;

      # Upstream leaves PrivateDevices at mkDefault false for people who set
      # up acceleration outside their NixOS config; say it explicitly so the
      # render node cannot be namespaced away by a future default flip.
      PrivateDevices = lib.mkIf cfg.hardwareAcceleration false;
    };

    networking.firewall = {
      extraCommands = script "-A" "";
      # Deletions must not abort the stop script if a rule is already gone,
      # e.g. after the chain was flushed by a reload.
      extraStopCommands = script "-D" " || true";
    };

    assertions = [
      {
        assertion = cfg.libraries != { };
        message = "workstation.jellyfinServer.libraries is empty: the server would start with nothing to serve.";
      }
    ];
  };
}
