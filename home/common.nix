{
  pkgs,
  lib,
  ...
}:
{
  home = {
    username = "sid";
    homeDirectory = "/home/sid";
    stateVersion = "25.05";
  };

  home.sessionPath = [ "$HOME/.local/bin" ];

  home.sessionVariables = {
    EDITOR = "nvim";
    VISUAL = "nvim";
    SUDO_EDITOR = "nvim";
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
      color_theme = "tokyo-night";
      theme_background = true;
      truecolor = true;
    };
  };

  programs.kitty = {
    enable = true;
    settings = {
      font_family = "SauceCodePro Nerd Font";
      font_size = 14;
      cursor_trail = 3;
      cursor_trail_decay = "0.1 0.4";
      cursor_trail_start_threshold = 2;
    };
  };

  programs.ssh = {
    enable = true;
    # settings, not matchBlocks: the latter is deprecated. Note the keys are
    # upstream ssh_config(5) directive names now (HostName, not hostname), and
    # a bare attribute name becomes a `Host <name>` header on its own.
    settings = {
      "op" = {
        HostName = "192.168.1.9";
        Port = 8022;
        User = "u0_a511";
        IdentityFile = "~/.ssh/id_ed25519";
      };
      "gp" = {
        HostName = "192.168.1.34";
        Port = 8022;
        User = "u0_a231";
        IdentityFile = "~/.ssh/id_ed25519";
      };
      "prometheus" = {
        HostName = "192.168.1.23";
        User = "sid";
        IdentityFile = "~/.ssh/id_ed25519";
      };
    };
  };

  xdg.configFile = {
    "starship.toml".source = ../config/starship/starship.main.toml;
    "eza/theme.yml".source = ../config/eza/eza.main.yml;
    "fuzzel/fuzzel.ini".source = ../config/fuzzel/tokyonight.fuzzel.ini;
    "fastfetch/config.jsonc".source = ../config/fastfetch/main.fastfetch;
    "fastfetch/violet.png".source = ../config/icons/violet.png;
    "mpv/input.conf".source = ../config/mpv/input.conf;
    "yt-dlp/config".source = ../config/yt-dlp/config;
    # Marshall Woburn II: only register A2DP Source (send audio). Both roles
    # cause reverse AVDTP and "a2dp-sink … Device or resource busy".
    "wireplumber/wireplumber.conf.d/51-woburn-a2dp.conf".source =
      ../config/wireplumber/51-woburn-a2dp.conf;
    # Zathura has no dark mode of its own: the page canvas is always painted in
    # the document's colours.  The recolor settings in this file are what makes
    # the paper dark.
    "zathura/zathurarc".source = ../config/zathura/zathurarc;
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

  # Files ~/Videos into the Shows/ and Clips/ layout Jellyfin's scanners want
  # (see modules/jellyfin.nix). Dry run by default; --apply journals every move
  # so --undo can put the library back byte for byte.
  home.file.".local/bin/videos-tidy" = {
    source = ../scripts/videos-tidy;
    executable = true;
  };

  # Android USB file transfer helpers (see modules/android-transfer.nix)
  home.file.".local/bin/phone-mount" = {
    source = ../scripts/phone-mount;
    executable = true;
  };
  home.file.".local/bin/phone-umount" = {
    source = ../scripts/phone-umount;
    executable = true;
  };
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
