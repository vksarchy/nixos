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
  tanpura = inputs.tanpura.packages.${pkgs.stdenv.hostPlatform.system}.default;
  # The package's binary is `tanpura`; this adds the name it is typed as.
  tanpura-droid = pkgs.writeShellScriptBin "tanpura-droid" ''
    exec ${lib.getExe tanpura} "$@"
  '';
  toolsPackages = with pkgs; [
    inputs.agenix.packages.${pkgs.stdenv.hostPlatform.system}.default
    inputs.herdr.packages.${pkgs.stdenv.hostPlatform.system}.default
    inputs.luciole.packages.${pkgs.stdenv.hostPlatform.system}.default
    inputs.pi.packages.${pkgs.stdenv.hostPlatform.system}.default
    inputs.torlink.packages.${pkgs.stdenv.hostPlatform.system}.default
    nix-search-tv
    rsync
    lazygit
    inputs.claude-code.packages.${pkgs.stdenv.hostPlatform.system}.default
    zip
    fzf
    fd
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
    typer
    trashy
    gh
    audacity_3
    devenv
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

  # Rust from nixpkgs, not rustup.  rustup fetches prebuilt, dynamically
  # linked toolchains that ask for /lib64/ld-linux-x86-64.so.2, which on this
  # system is NixOS's stub-ld and only prints an error -- so nothing it
  # downloads can execute without nix-ld.  It also kept the live toolchain
  # outside the flake.  rustup and cargo were both in this list besides, which
  # collides: rustup's cargo shim won the profile and shadowed the real one,
  # leaving no working rustc at all.
  #
  # The cost is that `cargo +nightly` and `rustup component add miri` are gone.
  # A project that needs either pins its own toolchain in a devShell (see
  # ~/rust/flake.nix), which is the reproducible way to do it anyway.
  rustToolchain = with pkgs; [
    rustc
    cargo
    clippy # cargo clippy -- the lint set that teaches idiom, not just errors
    rustfmt
    rust-analyzer # also the LSP binary VSCodium is pointed at, see home/vscodium.nix
    rustlings
    bacon # background cargo check/clippy/test pane; `bacon clippy` while editing

    # The book tool itself.  NOT `cargo install mdbook`: that drops an
    # unmanaged binary in ~/.cargo/bin, invisible to the flake and stale the
    # moment rustc moves -- the same imperative-state problem rustup had.
    mdbook

    # Everything `rustup doc` would have served, prebuilt: The Book, Rust by
    # Example, the std API docs, the Reference, the Nomicon, the Cargo and
    # Clippy books.  Version-locked to the rustc above, so the std docs always
    # describe the compiler actually installed -- which the website cannot
    # promise.  home/zsh.nix puts `rustbook`/`rustdocs` in front of it.
    #
    # Qualified with `pkgs.`, and the binding above is not called
    # `rustPackages`, for the same reason: a Nix `let` is recursive, so a
    # binding of that name would beat `with pkgs` to this reference and
    # resolve it to the list currently being defined -- which fails with
    # "expected a set but found a list", naming rustc as its first element.
    pkgs.rustPackages.rustc-unwrapped.doc
  ];

  devPackages =
    with pkgs;
    [
      nodejs
      python3
      gcc # cc is Rust's default linker; without it even `cargo new` + run fails
      # clang drives the linker; the global ~/.cargo/config.toml from
      # home/common.nix picks which one.  Currently mold, which is faster
      # again than lld on the link-heavy incremental rebuild that dominates
      # `cargo run` -- it threads the whole link rather than just parts of it.
      # gcc stays for everything whose build scripts assume it.
      clang
      mold
      # Kept alongside mold: clang resolves -fuse-ld=<name> off PATH, so any
      # project whose own .cargo/config.toml still asks for lld needs it here.
      lld
      terraform
      distrobox
    ]
    ++ rustToolchain;

  appsPackages = with pkgs; [
    safeeyes
    feh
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
    superfile
    speedread
    epy
    lynis
    shell-gpt
    freetube
    spotify
    shellcheck
    inxi
    wiki-tui
    gnome-maps
    cliamp
    termusic
    wordbook
    exercise-timer
    tanpura
    tanpura-droid
  ];

in
{
  options.workstation.baseline.packages = {
    tools = lib.mkEnableOption "CLI tools and utilities";
    toolsExtra = lib.mkEnableOption "Heavier/niche extras on top of tools (blueman, ffmpeg, llama-cpp, ...)";
    dev = lib.mkEnableOption "Development tools";
    apps = lib.mkEnableOption "Desktop applications";
  };

  config = {
    environment.systemPackages =
      (lib.optionals cfg.tools toolsPackages)
      ++ (lib.optionals cfg.toolsExtra toolsExtraPackages)
      ++ (lib.optionals cfg.dev devPackages)
      ++ (lib.optionals cfg.apps appsPackages);

    # appimage-run used to sit in toolsPackages, which only put the wrapper on
    # PATH -- every AppImage had to be launched as `appimage-run ./Foo`.  The
    # module installs the same wrapper (programs.appimage.package) and, with
    # binfmt, registers the kernel binfmt_misc handler, so a bare ./Foo or a
    # double-click from a file manager works.  Gated on cfg.tools, the toggle
    # that used to carry the package, so a host that opts out of the CLI set
    # doesn't quietly pick up a kernel format handler.
    programs.appimage = lib.mkIf cfg.tools {
      enable = true;
      binfmt = true;
    };
  };
}
