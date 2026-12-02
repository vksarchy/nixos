# Note that baseline packages are now in ./packages.nix, and nested into the workstation.baseline module
{
  config,
  lib,
  pkgs,
  ...
}:
let
  cfg = config.workstation.baseline;
  font = import ../font;
  fontPkg = f: f.package pkgs;
in
{
  options.workstation.baseline = {
    enable = lib.mkEnableOption "Baseline workstation configuration";
    webcam = lib.mkEnableOption "the USB webcam driver (uvcvideo) at boot" // {
      default = true;
    };
  };

  config = lib.mkIf cfg.enable {
    nix.settings.experimental-features = [
      "nix-command"
      "flakes"
    ];

    nixpkgs.config.allowUnfree = true;

    boot = {
      loader = {
        systemd-boot.enable = true;
        efi.canTouchEfiVariables = true;
      };
      kernelPackages = pkgs.linuxPackages_latest;
      kernelModules = lib.optionals cfg.webcam [ "uvcvideo" ];
    };

    hardware.enableAllFirmware = true;

    networking.networkmanager = {
      enable = true;
      # Put public resolvers ahead of the DHCP-supplied ones. The ISP's DNS
      # (BSNL, 218.248.112.x) answers files.pythonhosted.org with a Fastly IP
      # (167.82.56.223) that times out, so every PyPI fetch in a rebuild
      # failed; 1.1.1.1/8.8.8.8 hand out 151.101.x.223, which works.
      insertNameservers = [
        "1.1.1.1"
        "8.8.8.8"
      ];
    };

    nix.gc = {
      automatic = true;
      dates = "weekly";
      options = "--delete-older-than 7d";
    };

    time.timeZone = "Asia/Kolkata";

    # Put ~/.local/bin on PATH for every login session, not just shells:
    # home.sessionPath only reaches zsh, so niri's spawn binds couldn't
    # find the scripts home-manager installs there.
    environment.localBinInPath = true;

    i18n.defaultLocale = "en_US.UTF-8";
    console = {
      font = "Lat2-Terminus16";
      keyMap = "us";
    };

    users.users.sid = {
      isNormalUser = true;
      shell = pkgs.zsh;
      # No "audio" or "sound" here. PipeWire needs neither: realtime
      # scheduling comes from security.rtkit.enable (rtkit grants it per
      # process over D-Bus, not by group), and device access comes from
      # udev's uaccess tagging on the seat's logind session. "sound" was
      # never even a group on this system -- nothing in nixpkgs defines
      # it, so the entry silently resolved to nothing.
      extraGroups = [
        "wheel"
        "networkmanager"
        "input"
        "video"
        "libvirtd"
      ];
    };

    hardware.bluetooth = {
      enable = true;
      powerOnBoot = true;
      settings = {
        General = {
          # Experimental enables BlueZ's LE-audio/BAP code paths. On prometheus
          # that let the LE link win the reconnect race with BR/EDR, so the
          # Woburn came up "connected" over LE only and A2DP never attached —
          # no sink, audio silently fell back to the internal speaker.
          Experimental = false;
          FastConnectable = false;
        };
        Policy = {
          AutoEnable = true;
        };
      };
    };

    fonts = {
      enableDefaultPackages = true;
      packages = with pkgs; [
        nerd-fonts.jetbrains-mono
        nerd-fonts.sauce-code-pro
        nerd-fonts.geist-mono
        inter
        alegreya
        # Whatever font/default.nix picks, even if it is not listed above.
        (fontPkg font.mono)
        (fontPkg font.sans)
        (fontPkg font.serif)
      ];
      fontconfig = {
        enable = true;
        defaultFonts = {
          sansSerif = [
            font.sans.name
            "Noto Sans"
          ];
          serif = [ font.serif.name ];
          monospace = [ font.mono.name ];
        };
      };
      fontDir.enable = true;
    };

    programs.dconf.enable = true;

    # programs.zsh.enable already adds "/share/zsh" to
    # environment.pathsToLink itself, so setting it here only put a second
    # copy in the list.
    programs.zsh.enable = true;

    services = {
      tailscale.enable = true;
      pcscd.enable = true; # yubikey dep
      libinput.enable = true;
      upower.enable = true;
      power-profiles-daemon.enable = true;
      pipewire = {
        enable = true;
        pulse.enable = true;
        alsa.enable = true;
      };
    };
    security.rtkit.enable = true;

    xdg.portal.enable = true;
    xdg.portal.extraPortals = [ pkgs.xdg-desktop-portal-gtk ];

    system.stateVersion = "25.05";
  };
}
