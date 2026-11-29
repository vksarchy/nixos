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

  # antigravity-ide 2.5.5 bundles its Go language server together with the
  # self-signed localhost certificate the IDE uses to talk to it
  # (extensions/antigravity/dist/languageServer/cert.pem), and that cert's
  # notAfter is 2026-11-03.  Since that date every agent run dies on the
  # first gRPC call -- "LS check error: [internal] certificate has expired"
  # in the extension log, "Agent execution terminated due to error" in the
  # agent panel -- for every model, because it never gets as far as the
  # model.  The cert is baked into both the server binary and the client's
  # CA file, so there is nothing to fix from the outside.  2.6.0 drops the
  # Go language server altogether (the agent runs in-process out of
  # resources/app/out/jetskiAgent) and ships no certificate at all, so pin
  # its tarball -- x86_64-linux, the only platform this config builds for --
  # until nixpkgs moves past 2.5.5, then drop this.  The FHS wrapper around
  # it still carries the name antigravity-ide-2.5.5: vscode/generic.nix names
  # that one from its own `version` argument rather than from finalAttrs, so
  # the override cannot reach it.  Cosmetic -- the wrapper execs the 2.6.0
  # store path.
  antigravity-ide = pkgs.antigravity-ide.overrideAttrs {
    version = "2.6.0";
    src = pkgs.fetchurl {
      url = "https://edgedl.me.gvt1.com/edgedl/release2/j0qc3/antigravity/stable/2.6.0-5526304964083712/linux-x64/Antigravity%20IDE.tar.gz";
      hash = "sha256-sGCnx2eRA7K2GXUvjuejCI3SQafSB9QxGXS1bqb5Q1Y=";
    };
  };
  toolsPackages = with pkgs; [
    inputs.agenix.packages.${pkgs.stdenv.hostPlatform.system}.default
    inputs.nixard.packages.${pkgs.stdenv.hostPlatform.system}.default
    inputs.herdr.packages.${pkgs.stdenv.hostPlatform.system}.default
    inputs.luciole.packages.${pkgs.stdenv.hostPlatform.system}.default
    rsync
    lazygit
    claude-code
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
    pantheon.elementary-mail
    cliamp
    wordbook
    exercise-timer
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
