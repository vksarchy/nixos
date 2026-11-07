{
  config,
  lib,
  pkgs,
  inputs,
  ...
}:
let
  cfg = config.workstation.baseline.packages;
  future-cursors = pkgs.callPackage ../pkgs/future-cursor.nix { };
  toolsPackages = with pkgs; [
    inputs.agenix.packages.${pkgs.stdenv.hostPlatform.system}.default
    inputs.nixard.packages.${pkgs.stdenv.hostPlatform.system}.default
    inputs.herdr.packages.${pkgs.stdenv.hostPlatform.system}.default
    rsync
    lazygit
    claude-code
    zip
    fzf
    fd
    nap
    jq
    _7zip-zstd
    unzip
    wget
    git
    htop
    curl
    tree
    eza
    ghostty
    fastfetch
    starship
    lazyssh
    nixfmt
    whois
    parted
    usbutils
    smartmontools
    pciutils
    file
    dig
    oh-my-zsh
    screen
    speedtest
    parallel
    future-cursors
    ani-cli
    yt-dlp
    pomodoro
    dysk
    hledger
    cmatrix
    bat
    rclone
    # Android USB/MTP tools live in modules/android-transfer.nix
    lsof
    psmisc
    comma
    nh
    direnv
    snixembed
    appimage-run
    typer
    trashy
    gh
  ];

  # Split out of toolsPackages so a light host can keep the everyday CLI set
  # without these: heavy (llama-cpp, ffmpeg), single-purpose, or a tray app
  # (blueman autostarts an applet + tray, ~120 MB, that noctalia's bluetooth
  # panel already covers).
  toolsExtraPackages = with pkgs; [
    spicetify-cli
    blueman
    ffmpeg
    llama-cpp
    ocamlPackages.google-drive-ocamlfuse
    youtube-tui
  ];

  devPackages = with pkgs; [
    nodejs
    python3
    gcc
    terraform
    distrobox
  ];

  # Stable toolchain from nixpkgs, updated by `nix flake update` like the rest
  # of the system.  No rustup: it ships its own cargo/rustc wrappers that would
  # collide with these, and a pinned toolchain or nightly for one project belongs
  # in that project's flake devShell.
  rustPackages = with pkgs; [
    rustc
    cargo
    clippy
    rustfmt
    rust-analyzer
    gcc # rustc calls cc as its linker
    bacon # re-runs check/clippy/test as files change
    cargo-edit # cargo upgrade
    cargo-nextest # faster test runner
    cargo-audit # checks Cargo.lock against the RustSec advisories
    taplo # Cargo.toml formatter
    rustlings
  ];

  appsPackages = with pkgs; [
    safeeyes
    feh
    drawy
    blanket
    vial
    via
    cbonsai
    genact
    pay-respects
    cool-retro-term
    ponysay
    cowsay
    systemctl-tui
    isd
    systemd-manager-tui
    gamescope
    lynx
    opencode
    upiano
    zoom-us
    reddit-tui
    figma-linux
    superfile
    speedread
    epy
    lynis
    shell-gpt
    freetube
    spotify
    shellcheck
    cryptomator
    inxi
    wiki-tui
    gnome-maps
    cliamp
  ];

in
{
  options.workstation.baseline.packages = {
    tools = lib.mkEnableOption "CLI tools and utilities";
    toolsExtra = lib.mkEnableOption "Heavier/niche extras on top of tools (blueman, ffmpeg, llama-cpp, ...)";
    dev = lib.mkEnableOption "Development tools";
    rust = lib.mkEnableOption "Rust toolchain and cargo tools";
    apps = lib.mkEnableOption "Desktop applications";
  };

  config = {
    environment.systemPackages =
      (lib.optionals cfg.tools toolsPackages)
      ++ (lib.optionals cfg.toolsExtra toolsExtraPackages)
      ++ (lib.optionals cfg.dev devPackages)
      ++ (lib.optionals cfg.rust rustPackages)
      ++ (lib.optionals cfg.apps appsPackages);
  };
}
