{
  pkgs,
  ...
}:
{
  imports = [
    ./hardware-configuration.nix
    ../../../modules/profiles/workstation.nix
  ];

  config = {
    networking.hostName = "karuppu";

    hardware.cpu.amd.updateMicrocode = true;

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
        size = 16 * 1024; # MiB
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
    };

    workstation = {
      profile.enable = true;

      # Plain qwerty on first boot, unlike prometheus's colemak: a remapped
      # keyboard and a game's own WASD bindings are a bad combination, and
      # kanata grabs the physical keyboard outright. Switch at runtime with
      # `kanata-layout colemak` (see modules/kanata/kanata.nix) -- the choice
      # persists across reboots, so this option only sets the first one.
      kanata.layout = "qwerty";

      # Off here, exactly as it was before this host was repurposed: the
      # profile turns Hermes on for every machine, but the gateway needs a
      # provider key and secrets/hermes-env.age is encrypted only to
      # prometheus. The module asserts on environmentFiles when enabled, so
      # leaving this true would fail the build rather than start a gateway
      # that silently serves nothing. Flip it on once this host's key is in
      # secrets/secrets.nix and the secret has been rekeyed -- see
      # INSTALL-KARUPPU.md §10.
      hermes.enable = false;

      # surfshark is deliberately absent rather than disabled-with-config:
      # the module asserts on privateKeyFile, and secrets/surfshark-key.age
      # cannot be decrypted here until this host is a recipient. The old
      # karuppu's block is in git history (`git show e7a88bb~1:devices/desktop/karuppu/default.nix`)
      # ready to paste back after the rekey.

      # Jellyfin *server* stays on prometheus -- the video library lives
      # there. The client is on via the profile's media.jellyfin.
      jellyfinServer.enable = false;

      # The Windows guest is prometheus-only too. libvirt itself is still
      # here through the profile, for everything else.
      virtualization.windowsVm.enable = false;
    };

    # ── Age secrets ──
    # None. Nothing in this file reads one yet, which is what lets the first
    # `nixos-install` succeed before this host has an age identity at all.
    # Adding a secret means: add the host key to secrets/secrets.nix, rekey,
    # and only then reference it here.

    # ── Extra system packages ──
    # The gaming module already brings Steam, Lutris, Bottles, MangoHud and
    # gamemode; these are the desktop-only extras on top of it.
    environment.systemPackages = with pkgs; [
      nix.doc
      gamescope # also what home/steam.nix execs for the tty1 big-picture session
      protonup-qt # Proton-GE builds, outside nixpkgs' release cycle
      goverlay # GUI for MangoHud's config
    ];
  };
}
