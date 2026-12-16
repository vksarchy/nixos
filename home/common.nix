{
  pkgs,
  lib,
  hostName,
  ...
}:
let
  # yt-dlp leaves the codec choice to the site's own order, which on YouTube
  # means AV1 (webm) for anything above 1080p. tomato's Picasso iGPU (VCN 1.0)
  # hardware-decodes H.264 and VP9 but not AV1, so those downloads land on
  # dav1d: measured here, 1440p60 AV1 needs ~330% CPU of the four cores just
  # to keep up with the decode and stutters as soon as the compositor wants
  # its share, while the same frames as VP9 decode in hardware at ~44%.
  # 1080p60 AV1 is fine (~123%), so this is a codec preference, not a
  # resolution cap; res:1440 only keeps 4K off a 1080p panel and a 1440p
  # external monitor. A later -S is prepended to earlier ones, so proto:m3u8
  # is repeated to keep the shared HLS preference ahead of the codec.
  ytDlpHostSort = lib.optionalString (hostName == "tomato") ''

    # tomato: VP9 (the best codec this GPU decodes) over AV1, up to 1440p.
    -S proto:m3u8,vcodec:vp9,res:1440
  '';
in
{
  home = {
    username = "sid";
    homeDirectory = "/home/sid";
    stateVersion = "25.05";
  };

  # ~/.npm-global is the `npm config prefix`: the nix store's own prefix is
  # read-only, so `npm install -g` (e.g. webtorrent-cli) goes there instead.
  home.sessionPath = [
    "$HOME/.local/bin"
    "$HOME/.npm-global/bin"
  ];

  # Python for the `py` alias (zsh.nix), with the speed reader's deps
  # (py-playground/reading/read.py). The user profile comes before
  # /run/current-system/sw in PATH, so this shadows the bare python3 that
  # stt.nix/packages.nix put in systemPackages.
  home.packages = [
    (pkgs.python3.withPackages (ps: [
      ps.rich
      ps.pypdf
      ps.ebooklib
      # Split out of the base interpreter; needed by tamil-astrology-rasi-chart.
      ps.tkinter
    ]))
  ];

  home.sessionVariables = {
    EDITOR = "nvim";
    VISUAL = "nvim";
    SUDO_EDITOR = "nvim";
    # xdg-open falls back to $BROWSER when no .desktop file claims a type, and
    # the default there is x-www-browser, which nothing on these hosts
    # provides. home/image-viewer.nix sets the matching xdg-mime handler.
    # Assumes chromium, the workstation.browser default.
    BROWSER = "chromium";
    # So `nh os switch` finds this repo instead of /etc/nixos/flake.nix.
    NH_FLAKE = "/home/sid/nixos";
    # nixpkgs' rustc ships no lib/rustlib/src, so rust-analyzer cannot find the
    # standard library by asking `rustc --print sysroot` the way it does on a
    # rustup toolchain: goto-definition into Vec or Option lands nowhere and
    # std docs on hover come up empty.  rustPlatform.rustLibSrc is that tree,
    # packaged separately.  home/vscodium.nix passes the same path to the LSP
    # directly; this one is for nvim and anything else started from a shell.
    RUST_SRC_PATH = "${pkgs.rustPlatform.rustLibSrc}";
  };

  programs.home-manager.enable = true;
  programs.git = {
    enable = true;
    package = pkgs.git;
    settings = {
      core.editor = "nvim";
      user.name = "vksarchy";
      user.email = "vks@tutamail.com";
      # What `gh auth setup-git` would write, except it cannot: that command
      # edits the global gitconfig, which is a read-only nix store symlink
      # here. Without this, pushing to an https github remote finds no
      # credentials and dies with "could not read Username for
      # 'https://github.com'". Scoped to github.com so other forges are
      # unaffected; gh reads the token from its own keyring.
      credential."https://github.com".helper = "!${lib.getExe pkgs.gh} auth git-credential";
    };
  };
  programs.starship = {
    enable = true;
    enableZshIntegration = true;
  };
  programs.btop = {
    enable = true;
    settings = {
      color_theme = (import ../theme).btop;
      theme_background = true;
      truecolor = true;
    };
    # btop ships no Catppuccin theme, so define Mocha from its palette.
    themes.catppuccin_mocha = ''
      theme[main_bg]="#1e1e2e"
      theme[main_fg]="#cdd6f4"
      theme[title]="#cdd6f4"
      theme[hi_fg]="#89b4fa"
      theme[selected_bg]="#45475a"
      theme[selected_fg]="#cba6f7"
      theme[inactive_fg]="#6c7086"
      theme[proc_misc]="#89dceb"
      theme[cpu_box]="#cba6f7"
      theme[mem_box]="#a6e3a1"
      theme[net_box]="#f38ba8"
      theme[proc_box]="#89b4fa"
      theme[div_line]="#6c7086"
      theme[temp_start]="#a6e3a1"
      theme[temp_mid]="#f9e2af"
      theme[temp_end]="#f38ba8"
      theme[cpu_start]="#a6e3a1"
      theme[cpu_mid]="#f9e2af"
      theme[cpu_end]="#f38ba8"
      theme[free_start]="#a6e3a1"
      theme[free_mid]="#a6e3a1"
      theme[free_end]="#a6e3a1"
      theme[cached_start]="#89dceb"
      theme[cached_mid]="#89b4fa"
      theme[cached_end]="#cba6f7"
      theme[available_start]="#fab387"
      theme[available_mid]="#f9e2af"
      theme[available_end]="#f38ba8"
      theme[used_start]="#a6e3a1"
      theme[used_mid]="#f9e2af"
      theme[used_end]="#f38ba8"
      theme[download_start]="#89b4fa"
      theme[download_mid]="#89dceb"
      theme[download_end]="#cba6f7"
      theme[upload_start]="#f9e2af"
      theme[upload_mid]="#fab387"
      theme[upload_end]="#f38ba8"
    '';
  };

  xdg.configFile = {
    "starship.toml".source = ../config/starship/starship.main.toml;
    "eza/theme.yml".source = ../config/eza/eza.main.yml;
    "fastfetch/config.jsonc".source = ../config/fastfetch/main.fastfetch;
    "fastfetch/violet.png".source = ../config/icons/violet.png;
    "mpv/input.conf".source = ../config/mpv/input.conf;
    # mpv leaves hardware decoding off by default; auto-safe uses VA-API and
    # falls back to software if it fails.
    "mpv/mpv.conf".text = "hwdec=auto-safe\n";
    # mov-cli's plugins and default scraper (package: pkgs/mov-cli.nix).
    "mov-cli/config.toml".source = ../config/mov-cli/config.toml;
    "yt-dlp/config".text = builtins.readFile ../config/yt-dlp/config + ytDlpHostSort;
    # Marshall Woburn II: only register A2DP Source (send audio). Both roles
    # cause reverse AVDTP and "a2dp-sink … Device or resource busy".
    "wireplumber/wireplumber.conf.d/51-woburn-a2dp.conf".source =
      ../config/wireplumber/51-woburn-a2dp.conf;
    # Zathura has no dark mode of its own: the page canvas is always painted in
    # the document's colours.  The recolor settings in this file are what makes
    # the paper dark.
    "zathura/zathurarc".text =
      builtins.readFile ../config/zathura/zathurarc
      + import ../theme/zathura.nix (import ../theme)
      + ''
        set font "${(import ../font).mono.name} 12"
      '';
  };

  # Zathura's mupdf plugin reads EPUB as well as PDF, so it opens both by
  # default instead of calibre's viewer/editor.
  xdg.mimeApps.defaultApplications = {
    "application/pdf" = "org.pwmt.zathura-pdf-mupdf.desktop";
    "application/epub+zip" = "org.pwmt.zathura-pdf-mupdf.desktop";
  };

  # home/common.nix or home/niri.nix
  xdg.desktopEntries = {
    whatsapp = {
      name = "WhatsApp";
      exec = "/home/sid/.local/bin/webapp whatsapp https://web.whatsapp.com";
      icon = "whatsapp";
      terminal = false;
      categories = [
        "Network"
        "InstantMessaging"
      ];
    };

    youtube = {
      name = "YouTube";
      exec = "/home/sid/.local/bin/webapp youtube https://youtube.com";
      terminal = false;
      categories = [ "AudioVideo" ];
    };
  };

  # Rust links through cc -> GNU ld by default.  clang driving mold is the
  # faster pair (packages in modules/packages.nix -> devPackages).  Was lld
  # until 2026-11-11; mold is the same one-word swap in reverse if it ever
  # misbehaves on a crate that links oddly.
  # Cargo reads $CARGO_HOME/config.toml, not XDG_CONFIG_HOME, so this is
  # home.file rather than xdg.configFile.  A project-local .cargo/config.toml
  # wins over this one, and `nix build` never reads either (HOME is
  # /homeless-shelter in the sandbox), so derivation hashes are untouched.
  home.file.".cargo/config.toml".text = ''
    [target.x86_64-unknown-linux-gnu]
    rustflags = ["-C", "linker=clang", "-C", "link-arg=-fuse-ld=mold"]
  '';

  home.file.".local/bin/webapp" = {
    source = ../scripts/webapp;
    executable = true;
  };

  home.file.".local/bin/toggle-audio-sink" = {
    source = ../scripts/toggle-audio-sink;
    executable = true;
  };

  home.file.".local/bin/connect-woburn" = {
    source = ../scripts/connect-woburn;
    executable = true;
  };

  home.file.".local/bin/disconnect-woburn" = {
    source = ../scripts/disconnect-woburn;
    executable = true;
  };

  home.file.".local/bin/toggle-monitor-tv" = {
    source = ../scripts/toggle-monitor-tv;
    executable = true;
  };

  # Files ~/Videos into the Shows/, Movies/ and Clips/ layout Jellyfin's scanners want
  # (see modules/jellyfin.nix). Dry run by default; --apply journals every move
  # so --undo can put the library back byte for byte.
  home.file.".local/bin/videos-tidy" = {
    source = ../scripts/videos-tidy;
    executable = true;
  };

  # Android USB file transfer helpers (see modules/android-transfer.nix)
  home.file.".local/bin/phone-pull" = {
    source = ../scripts/phone-pull;
    executable = true;
  };
  home.file.".local/bin/phone-status" = {
    source = ../scripts/phone-status;
    executable = true;
  };

  dconf.settings = {
    "org/virt-manager/virt-manager/connections" = {
      autoconnect = [ "qemu:///system" ];
      uris = [ "qemu:///system" ];
    };
  };

  # Colemak page-turn keys in the Calibre viewer: n = up, e = down
  # (same sense as niri Alt+N / Alt+E). Merged into viewer-webengine.json
  # so we don't clobber window geometry / recently-opened state.
  home.activation.calibreViewerColemakKeys =
    let
      script = pkgs.writeText "calibre-viewer-colemak-keys.py" ''
        import json
        from pathlib import Path

        path = Path.home() / ".config/calibre/viewer-webengine.json"
        path.parent.mkdir(parents=True, exist_ok=True)
        data = json.loads(path.read_text()) if path.exists() else {}
        sd = data.setdefault("session_data", {})
        ks = sd.setdefault("keyboard_shortcuts", {})

        def key(k):
            return {
                "key": k,
                "altKey": False,
                "ctrlKey": False,
                "metaKey": False,
                "shiftKey": False,
            }

        wanted = {
            "up": [key("ArrowUp"), key("n")],
            "down": [key("ArrowDown"), key("e")],
        }
        if any(ks.get(name) != binding for name, binding in wanted.items()):
            ks.update(wanted)
            path.write_text(json.dumps(data, indent=2) + "\n")
      '';
    in
    lib.hm.dag.entryAfter [ "writeBoundary" ] ''
      ${lib.getExe' pkgs.python3 "python3"} ${script}
    '';
}
