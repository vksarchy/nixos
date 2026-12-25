{
  pkgs,
  inputs,
  ...
}:
{
  imports = [
    ./hardware-configuration.nix
    ./disko.nix
    ../../../modules/profiles/workstation.nix
  ];

  config = {
    networking.hostName = "karuppu";

    # disko.nix is the install recipe for this machine (reinstall, replacement
    # disk), not what runs it: the disk was partitioned by hand, so the
    # by-partlabel/disk-main-* devices disko would generate do not exist on it
    # and the next boot would not find /. Mounts stay in
    # hardware-configuration.nix; this only keeps the recipe buildable.
    disko.enableConfig = false;

    hardware.cpu.amd.updateMicrocode = true;

    # The Corne travels with the user; same as tomato, so QMK/VIA can flash
    # and configure it from here.
    hardware.keyboard.qmk.enable = true;

    # The graphical installer makes a 512M ESP, and nothing else in the repo
    # caps how many kernels+initrds systemd-boot keeps there -- with
    # linuxPackages_latest that fills /boot in a handful of rebuilds and the
    # next switch fails half-way (INSTALL-KARUPPU.md appendix B). Ten keeps
    # plenty to roll back to and fits either ESP size.
    boot.loader.systemd-boot.configurationLimit = 10;

    # ── Second disk: games, media, backups ──
    # The 1.8T btrfs drive carried over from the Arch/Omarchy install
    # (~/Games -> /mnt/karuppu/Games-home). It lives here rather than in
    # hardware-configuration.nix, which the installer regenerates. nofail +
    # a short device timeout: if the drive is unplugged, boot carries on
    # instead of dropping to emergency mode. Root is ext4, so btrfs support
    # is not implied and is listed explicitly.
    boot.supportedFilesystems = [ "btrfs" ];
    fileSystems."/mnt/karuppu" = {
      device = "/dev/disk/by-label/KARUPPU";
      fsType = "btrfs";
      options = [
        "compress=zstd:3"
        "noatime"
        "space_cache=v2"
        "nofail"
        "x-systemd.device-timeout=5s"
      ];
    };

    # The paths the Lutris library and its Wine prefixes were set up with:
    # game configs point at ~/Games/<slug> (prefixes) and ~/Karuppu/Games/...
    # (exes). Plain symlinks, not home-manager's mkOutOfStoreSymlink: that
    # hops through /nix/store, which umu/Proton's pressure-vessel container
    # may not see. `L` (no +) never replaces something already there.
    systemd.tmpfiles.rules = [
      "L /home/sid/Games - - - - /mnt/karuppu/Games-home"
      "L /home/sid/Karuppu - - - - /mnt/karuppu"
    ];

    # ── AMD GPU + Vulkan ──
    # enable32Bit is not optional on a gaming box: Steam's own runtime, every
    # Proton prefix and most older native titles are 32-bit, and without it
    # they fail at startup with a missing libGL/libvulkan rather than anything
    # that names the real cause. rocmPackages.clr is the OpenCL runtime, which
    # a few games and most GPU-accelerated encoders look for.
    hardware.graphics = {
      enable = true;
      enable32Bit = true;
      extraPackages = with pkgs; [
        vulkan-tools
        rocmPackages.clr
      ];
    };

    # ── Gaming: the parts gaming.nix leaves generic ──
    # amdgpu in the initrd: the GPU modesets at boot instead of after a
    # flicker to simpledrm, and the console comes up at native resolution.
    hardware.amdgpu.initrd.enable = true;

    # overdrive sets amdgpu.ppfeaturemask so the power/clock tables are
    # writable; LACT is the daemon + GUI that writes them (fan curve, power
    # limit, undervolt, performance level). Nothing is changed until it is
    # set in LACT, so this is safe to have on with stock clocks.
    hardware.amdgpu.overdrive.enable = true;
    services.lact.enable = true;

    programs.gamescope.enable = true;

    programs.thunderbird.enable = true;

    # renice raises a game's CPU priority while gamemoderun is wrapping it;
    # gamemode refuses to renice for users outside its group.
    programs.gamemode.settings.general = {
      renice = 10;
      softrealtime = "auto";
    };
    users.users.sid.extraGroups = [
      "gamemode"
      "docker"
    ];

    # ── Docker ──
    # Runs ~/Projects/price-tracker. Members of the docker group can become
    # root through the daemon, so keep that group to this user.
    virtualisation.docker.enable = true;

    # ntsync: the in-kernel NT sync primitives Proton 10+/GE use instead of
    # esync/fsync when /dev/ntsync exists. It is a module, not built in.
    boot.kernelModules = [ "ntsync" ];

    # ── Swap: keep a big game from taking the session down with it ──
    # Learned on prometheus (see the long note in the laptop's default.nix):
    # everything under user@.service inherits DefaultOOMScoreAdjust=200, so
    # when a game grows past free RAM the game is the first process the OOM
    # killer picks, and killing it collapses the whole wineserver chain --
    # which looks like "the game crashed and took Steam/Bottles with it".
    #
    # zram alone adds no capacity, it only trades CPU for RAM, so it is the
    # first tier and not the only one. There is no swap partition in the
    # layout this host is installed with (see hardware-configuration.nix), so
    # the second tier is a swapfile on root.
    zramSwap = {
      enable = true;
      algorithm = "zstd";
      memoryPercent = 25; # lower than prometheus's 40: a desktop has RAM to spare and games want CPU
      priority = 100; # drained before the disk swapfile
    };

    swapDevices = [
      {
        device = "/var/lib/swapfile";
        size = 8 * 1024; # MiB
        priority = 10;
      }
    ];

    # Default swappiness=60 is tuned for spinning disks; zram has no seek
    # cost, so evict anon pages early instead of waiting for a reclaim
    # emergency. page-cluster=0 skips swap readahead, which is pointless for
    # per-page compressed swap. The watermark knobs keep a larger free reserve
    # so a fast allocation spike by a game has somewhere to land.
    boot.kernel.sysctl = {
      "vm.swappiness" = 180;
      "vm.page-cluster" = 0;
      "vm.watermark_boost_factor" = 0;
      "vm.watermark_scale_factor" = 125;
      # SteamOS's value. Some Proton titles (Hogwarts Legacy, DayZ, CS2 maps)
      # map far more regions than the kernel default allows and crash on load.
      "vm.max_map_count" = 2147483642;
    };

    workstation = {
      profile.enable = true;

      # Plain qwerty on first boot, unlike prometheus's colemak: a remapped
      # keyboard and a game's own WASD bindings are a bad combination, and
      # kanata grabs the physical keyboard outright. Switch at runtime with
      # `kanata-layout colemak` (see modules/kanata/kanata.nix) -- the choice
      # persists across reboots, so this option only sets the first one.
      kanata.layout = "qwerty";

      stt = {
        cleanup = false;
        model = "large-v3-turbo";
        beamSize = 1;
        vulkan = true;
        keepWarm = true;
      };
      books.enable = true;
      diagnostics.enable = true;
      #      inkdrop.enable = true;

      # First activation runs doom-sync (a large git clone and native
      # compile), so the first switch after enabling this takes a while.
      emacs.enable = true;

      # qtile (X11) as a second session in ly, next to niri; see modules/qtile.nix.
      qtile.enable = true;

      # Lutris plus the Steam client (enabled 2026-12-19 for Steam Input /
      # PS4 controller in RDR2); no Remote Play or dedicated-server ports.
      gaming = {
        steam = true;
        remotePlay = false;
        dedicatedServer = false;
      };

      # surfshark is deliberately absent rather than disabled-with-config:
      # the module asserts on privateKeyFile, and the old surfshark-key.age
      # (now secrets/archive/, encrypted to dropped hosts) cannot be
      # decrypted by anything left. Needs a fresh WireGuard key as a new
      # secret; the old karuppu's block is in git history
      # (`git show e7a88bb~1:devices/desktop/karuppu/default.nix`).

      # ── Jellyfin: stream ~/Videos over the LAN, as on tomato ──
      # Libraries go in the web UI under /srv/media/videos/..., not
      # /home/sid/Videos, which the service cannot see (modules/jellyfin.nix).
      # ~/Videos is a symlink to the second disk; name the real path, since
      # that is what the mount dependency below has to match.
      jellyfinServer = {
        enable = true;
        libraries.videos = "/mnt/karuppu/Videos";
        trustedSubnets = [
          "192.168.1.0/24" # home LAN
          "100.64.0.0/10" # tailnet
          "fd7a:115c:a1e0::/48"
        ];
        # From `vainfo` here (radeonsi, navi22): the module default plus AV1.
        # Setting this replaces the default, so every codec is listed.
        hardwareDecodingCodecs = {
          h264 = true;
          hevc = true;
          hevc10bit = true;
          mpeg2 = true;
          vc1 = true;
          vp9 = true;
          av1 = true;
          vp8 = false;
          hevcRExt10bit = false;
          hevcRExt12bit = false;
        };
      };

      # Windows 11 guest (see windows-vm.md). 12 threads / 23G RAM here, so
      # it gets a roomy slice for dev work. Windows is installed (2026-12-16, unattended),
      # so no install ISO is attached. The disk is sparse and lives on the 219G root.
      virtualization.windowsVm = {
        enable = true;
        memoryMb = 8192;
        vcpus = 6;
        diskSize = "100G";
        isoPath = null;
        guestToolsFromNixpkgs = true;
      };
    };

    # The library disk is nofail, so boot does not wait for it: without this
    # Jellyfin can start first and bind the empty mount point, or fail.
    systemd.services.jellyfin.unitConfig.RequiresMountsFor = [ "/mnt/karuppu/Videos" ];

    # ── Age secrets ──
    # None. Nothing in this file reads one yet, which is what lets the first
    # `nixos-install` succeed before this host has an age identity at all.
    # Adding a secret means: add the host key to secrets/secrets.nix, rekey,
    # and only then reference it here.

    # ── Extra system packages ──
    # The gaming module already brings Lutris, Bottles, MangoHud and
    # gamemode; these are the desktop-only extras on top of it.
    environment.systemPackages = with pkgs; [
      nix.doc
      gamescope
      protonup-qt # Proton-GE builds for Lutris/Bottles
      goverlay # GUI for MangoHud's config

      # Carried over from tomato.
      corsix-th
      onedrive
      openttd
      net-tools
      fdupes
      pychess
      (callPackage ../../../pkgs/mov-cli.nix { })
      #      inputs.howcopy.packages.${stdenv.hostPlatform.system}.default
    ];

    # Break reminders, as on tomato. If a break ever lands mid-game, check
    # Safe Eyes' Do Not Disturb plugin (skips while a fullscreen window has
    # focus) -- not yet verified under niri.
    services.safeeyes.enable = true;
  };
}
