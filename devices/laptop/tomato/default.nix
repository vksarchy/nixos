{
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
    networking.hostName = "tomato";

    hardware.keyboard.qmk.enable = true;

    # Same zram tuning as prometheus and potato: swap anon pages out early
    # since zram has no seek cost, and no readahead since compressed pages
    # are stored one by one. The disk swap partition is the overflow.
    zramSwap = {
      enable = true;
      algorithm = "zstd";
      memoryPercent = 40;
      priority = 100;
    };
    boot.kernel.sysctl = {
      "vm.swappiness" = 180;
      "vm.page-cluster" = 0;
    };

    workstation = {
      profile.enable = true;

      stt = {
        cleanup = false;
        model = "base";
        keepWarm = true;
      };

      books.enable = true;
      comms.discord = false;
      diagnostics.enable = true;
      inkdrop.enable = true;

      # The rest of gaming.nix stays on (profile.full = true); it is only
      # Bottles that is unwanted here, so turn off that one flag rather than
      # the module.  Nothing else in the repo depends on it: gaming.nix adds
      # pkgs.bottles and nothing more, and the Wine prefixes it manages live
      # in ~/.local/share/bottles, which this does not touch.
      gaming.bottles = false;

      # No secrets on this host yet: everything in secrets/ is encrypted to
      # the old prometheus laptop's keys. Hermes and surfshark need them, so
      # they stay off until tomato's host key is added to secrets/secrets.nix.
      # Howcopy is installed but has no DeepSeek key until then.
      hermes.enable = false;
      surfshark.enable = false;

      # Off while bandwidth is low: Zen and OnlyOffice would download gigabytes
      # of flatpak runtimes at first login. Firefox and Chromium are installed.
      flatpak.enable = false;

      # Off until the Doom setup here is rebuilt by hand. This also drops the
      # home-manager side (modules/emacs/hm.nix is gated on this option), so
      # the daemon, the doom-sync service and ~/.config/doom go with it.
      emacs.enable = false;
    };

    # Break reminders; the module also starts it with the graphical session.
    services.safeeyes.enable = true;

    services.logind.settings.Login = {
      HandleLidSwitch = "suspend";
      HandleLidSwitchExternalPower = "suspend";
      HandleLidSwitchDocked = "ignore";
    };

    environment.systemPackages = with pkgs; [
      nix.doc
      corsix-th
      onedrive
      openttd
      net-tools
      fdupes
      pychess
      (callPackage ../../../pkgs/mov-cli.nix { })
      inputs.howcopy.packages.${stdenv.hostPlatform.system}.default
    ];
  };
}
