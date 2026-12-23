# potato: MacBook Pro (early 2015), 8 GB RAM, 128 GB SSD.
# A deliberately small host: oxwm on X11 and a basic tool set. It does not
# import modules/profiles/workstation.nix, so add things here one at a time.
{
  pkgs,
  inputs,
  ...
}:
{
  imports = [
    ./hardware-configuration.nix
    ./disko.nix
    ../../../modules/baseline.nix
    ../../../modules/ssh.nix
    ../../../modules/kanata/kanata.nix
  ];

  networking.hostName = "potato";

  # Lets karuppu ssh in, on top of the keys in modules/ssh.nix.
  users.users.sid.openssh.authorizedKeys.keys = [
    "ssh-ed25519 AAAAC3NzaC1lZDI1NTE5AAAAIOS5gIdzRRPn6oLCxKZ/R1hQqxzSbHfPENSG5Tz7r0zr sid@karuppu"
  ];

  workstation = {
    baseline = {
      enable = true;
      # The FaceTime HD camera is a PCIe device, not a USB webcam.
      webcam = false;
    };
    ssh.enable = true;
    kanata = {
      enable = true;
      layout = "colemak";
    };
  };

  boot.loader.systemd-boot.configurationLimit = 10;

  zramSwap = {
    enable = true;
    memoryPercent = 50;
  };

  # ── Desktop: ly -> oxwm ──
  services.xserver = {
    enable = true;
    windowManager.oxwm.enable = true;
    # The Retina panel is 2560x1600; at the default 96 DPI text is unreadable.
    dpi = 168;
  };
  services.displayManager = {
    ly.enable = true;
    defaultSession = "oxwm";
  };
  services.libinput.touchpad = {
    naturalScrolling = true;
    tapping = true;
  };
  programs.i3lock.enable = true;

  # ── MacBook hardware ──
  # Apple firmware leaves the fans very lazy under Linux.
  services.mbpfan.enable = true;
  # Lets the `video` group set the backlight without root.
  services.udev.packages = [ pkgs.brightnessctl ];

  environment.sessionVariables.NH_FLAKE = "/home/sid/nixos";

  environment.systemPackages = with pkgs; [
    # Desktop: the programs config/oxwm/config.lua calls
    alacritty
    dmenu
    maim
    xclip
    brightnessctl
    xss-lock
    firefox

    # Work
    neovim
    git
    gh
    tmux
    inputs.claude-code.packages.${pkgs.stdenv.hostPlatform.system}.default

    # Basics
    curl
    wget
    rsync
    ripgrep
    fd
    fzf
    jq
    htop
    tree
    unzip
    file
    pciutils
    usbutils
    nh
  ];
}
