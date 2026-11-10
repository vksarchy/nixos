{
  lib,
  pkgs,
  inputs,
  ...
}:
{
  imports = [
    ./hardware-configuration.nix
    ../../../modules/profiles/workstation.nix
  ];

  config = {
    networking.hostName = "potato";

    # DeepSeek key for howcopy; home/zsh.nix points
    # HOWCOPY_DEEPSEEK_API_KEY_FILE here when it exists.
    age.secrets.deepseek-key = {
      file = ../../../secrets/deepseek-key.age;
      owner = "sid";
      mode = "0400";
    };

    # Same Intel Broadwell MacBookPro12,1 hardware nixos-audit.md flagged as
    # the one Intel host missing thermald (finding #4). Worth it here.
    services.thermald.enable = true;
    hardware.cpu.intel.updateMicrocode = true;

    # The battery is dead (0.7% of design capacity, 1172 cycles), so the
    # charger alone has to cover load spikes; when it can't, the machine
    # cuts power with nothing in the journal -- it did so a second into
    # `nixos-rebuild switch`. Keep peak draw down: no turbo boost, and
    # builds/substitutions run one at a time at idle priority.
    # No-turbo alone wasn't enough (three cuts on 2026-10-30, under whisper
    # and `nix-store --verify`): firmware leaves RAPL at 100/125 W, so also
    # cap the package at 15 W sustained / 20 W burst (the chip's TDP is 28 W).
    systemd.tmpfiles.rules = [
      "w /sys/devices/system/cpu/intel_pstate/no_turbo - - - - 1"
      "w /sys/class/powercap/intel-rapl:0/constraint_0_power_limit_uw - - - - 15000000"
      "w /sys/class/powercap/intel-rapl:0/constraint_1_power_limit_uw - - - - 20000000"
    ];
    nix = {
      settings = {
        max-jobs = 1;
        cores = 2;
        max-substitution-jobs = 2;
        # Hard-link identical files as paths are added: store is ~17 GB on a
        # 102 GB root. Incremental, so no big weekly optimise run on this box.
        auto-optimise-store = true;
      };
      daemonCPUSchedPolicy = "idle";
      daemonIOSchedClass = "idle";
    };

    # Broadwell VA-API driver: without it mpv and Firefox decode video on the
    # CPU, which on this no-turbo dual-core means more heat and power draw.
    hardware.graphics.extraPackages = [ pkgs.intel-media-driver ];

    # baseline.packages.apps stays off below; Spotify is the one app from
    # that set this host wants. CorsixTH is the native Theme Hospital engine
    # (asks for the original game's data files on first launch). OnlyOffice
    # comes from nixpkgs here since flatpak is off on this host. Blanket
    # plays ambient sounds; cliamp is a terminal music player. OneDrive is
    # the bare client, synced by hand (`onedrive --sync`) -- not
    # services.onedrive, whose launcher starts a --monitor sync at login.
    # OpenTTD is the open-source transport sim; it ships with the free
    # OpenGFX/OpenSFX/OpenMSX sets, so it needs no original game files.
    # mov-cli browses Jellyfin and YouTube from the terminal; the package in
    # pkgs/mov-cli.nix adds the plugins nixpkgs doesn't ship.
    environment.systemPackages = [
      pkgs.spotify
      pkgs.corsix-th
      pkgs.onlyoffice-desktopeditors
      pkgs.blanket
      pkgs.cliamp
      pkgs.onedrive
      pkgs.openttd
      pkgs.gnome-maps
      pkgs.youtube-tui
      pkgs.opencode
      pkgs.net-tools
      pkgs.fdupes
      pkgs.obsidian
      pkgs.pychess
      (pkgs.callPackage ../../../pkgs/mov-cli.nix { })
      inputs.howcopy.packages.${pkgs.stdenv.hostPlatform.system}.default
    ];

    # Break reminders; the module also starts it with the graphical session.
    services.safeeyes.enable = true;

    # Lid close always suspends, even with an external monitor plugged in
    # (systemd's default ignores the lid when docked). swayidle's
    # before-sleep hook locks first.
    services.logind.settings.Login = {
      HandleLidSwitch = "suspend";
      HandleLidSwitchExternalPower = "ignore";
      HandleLidSwitchDocked = "ignore";
    };

    # Compressed swap in RAM; zram's default priority (5) is above the SSD
    # partition's (-1), so memory spikes land here first.
    zramSwap = {
      enable = true;
      algorithm = "zstd";
      memoryPercent = 25;
    };
    # Tuned for zram rather than disk swap (same as prometheus): swap anon
    # pages out early since zram has no seek cost, and no readahead since
    # compressed pages are stored one by one.
    boot.kernel.sysctl = {
      "vm.swappiness" = 180;
      "vm.page-cluster" = 0;
    };

    # baseline.nix turns this on for every host. The wifi here uses the
    # in-tree brcmfmac driver (linux-firmware, already pulled in by
    # hardware.enableRedistributableFirmware via hardware-configuration.nix's
    # broadcom-43xx.nix import) -- enableAllFirmware's only extra for this
    # box is a legacy b43Firmware blob fetched from a GitHub release that
    # isn't needed and isn't reliably substitutable.
    hardware.enableAllFirmware = lib.mkForce false;

    # baseline.nix defaults trimmed for this 8 GB, no-turbo box:
    # - tailscale: not used to reach potato (~43 MB resident).
    # - webcam: the MacBookPro12,1 FaceTime HD camera is a PCIe device
    #   (facetimehd, not in-tree), so uvcvideo has nothing to drive.
    services.tailscale.enable = lib.mkForce false;

    # The MacBookPro12,1 Broadcom Bluetooth chip (05ac:8290) can time out
    # during its reset at boot ("hci0: BCM: Reset failed (-110)"), leaving
    # BlueZ with no controller. Keeping btusb out of USB autosuspend avoids it.
    boot.extraModprobeConfig = ''
      options btusb enable_autosuspend=0
    '';

    workstation = {
      profile = {
        enable = true;
        # Light server with a minimal desktop: no gaming/virtualization/comms/media/creative/
        # office/ai/browser/torrent/retroshare.
        full = false;
      };

      baseline.webcam = false; # see the uvcvideo note above

      diagnostics = {
        enable = true;
        smartmontools = true;
        wireshark = false; # Qt GUI; this host had it off via apps = false
      };

      baseline.packages = {
        tools = true; # everyday CLI set (ani-cli included)
        toolsExtra = false; # no blueman tray, ffmpeg, llama-cpp, spicetify, youtube-tui, gdrive fuse
        apps = false; # no GUI desktop apps (spotify, figma-linux, zoom-us, ...)
        dev = false; # no language toolchains until this host actually needs one
      };

      # Trim the common set further -- device file beats profile's mkDefault:
      niri.enable = true; # niri + ly login
      universalClipboard.enable = true;
      stt.enable = true; # whisper STT, same as prometheus: base model kept warm, Alt+T to toggle
      emacs.enable = false; # doom-emacs GUI/daemon wiring
      zennotes.enable = false;
      localsend.enable = true; # LAN GUI file-transfer tool
      androidTransfer.enable = false; # phone USB transfer tooling
      flatpak.enable = false; # flatpak GUI app installs
      hermes.enable = false; # AI agent gateway -- not needed on a base server

      # profile.full = false turns gaming off; bring back Lutris for Wine
      # games only (no Steam, Bottles or PokerTH on this 8 GB box).
      gaming = {
        enable = true; # also turns on 32-bit graphics libraries, which Wine needs
        lutris = true;
        steam = false; # turn on only if you buy native Linux copies there
        bottles = false;
        pokerth = false;
        remotePlay = false;
        dedicatedServer = false;
      };

      # profile.full = false turns media off; bring back just the player.
      media = {
        enable = true;
        jellyfin = false;
        feishin = false;
        picard = false;
        termusic = false;
        vlc = false;
        mpv = true;
      };

      browser = {
        enable = true;
        chromium = false; # heavy on a Broadwell laptop; Firefox is enough
      };

      # Book reading: calibre (library) and zathura (dark PDF/EPUB reader).
      books = {
        enable = true;
        foliate = false;
        zathura = true;
      };

      # profile.full = false turns torrent off; qBittorrent is its only client.
      torrent.enable = true;

      # ── Jellyfin: stream ~/Videos to the phone/TV over the LAN ──
      # Add libraries in the web UI as /srv/media/videos/Shows (type Shows),
      # /srv/media/videos/Movies (type Movies) and /srv/media/videos/Clips
      # (type Home Videos), not /home/sid/Videos -- see the header comment in
      # modules/jellyfin.nix for why. `videos-tidy` files downloads into them.
      jellyfinServer = {
        enable = true;
        libraries.videos = "/home/sid/Videos";
        # tailscale is off on this host, so the module's tailnet default is moot.
        trustedSubnets = [ "192.168.1.0/24" ]; # home LAN
        # From `vainfo` (iHD, Broadwell GT3): H.264, MPEG-2, VC-1 and VP8
        # decode only. No HEVC, VP9 or AV1 -- the .webm clips decode in
        # software, which is fine for direct play but slow to transcode.
        hardwareDecodingCodecs = {
          h264 = true;
          mpeg2 = true;
          vc1 = true;
          vp8 = true;
          hevc = false;
          hevc10bit = false;
          vp9 = false;
          av1 = false;
          hevcRExt10bit = false;
          hevcRExt12bit = false;
        };
      };
    };
  };
}
