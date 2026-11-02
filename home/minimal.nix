{ pkgs, lib, ... }:
{
  home = {
    username = "sid";
    homeDirectory = "/home/sid";
    stateVersion = "25.05";
  };

  # So `nh os switch` finds this repo instead of /etc/nixos/flake.nix.
  home.sessionVariables.NH_FLAKE = "/home/sid/nixos";

  # Python for the `py` alias (zsh.nix), with the speed reader's deps
  # (py-playground/reading/read.py). The user profile comes before
  # /run/current-system/sw in PATH, so this shadows the bare python3 that
  # stt.nix/packages.nix put in systemPackages.
  home.packages = [
    (pkgs.python3.withPackages (ps: [
      ps.rich
      ps.pypdf
      ps.ebooklib
    ]))
  ];

  programs.home-manager.enable = true;

  programs.git = {
    enable = true;
    package = pkgs.git;
    settings = {
      core.editor = "nvim";
      user.name = "vksarchy";
      user.email = "vks@tutamail.com";
      credential."https://github.com".helper = "!${lib.getExe pkgs.gh} auth git-credential";
    };
  };

  # config.laptop.kdl binds Mod+Tab to this; home/common.nix (not imported
  # here) installs it on the full workstation.
  home.file.".local/bin/toggle-monitor-tv" = {
    source = ../scripts/toggle-monitor-tv;
    executable = true;
  };

  # potato runs the Jellyfin server, so it needs the same library sorter
  # home/common.nix links on the full workstation (see modules/jellyfin.nix).
  # Dry run by default; --apply journals every move so --undo can revert.
  home.file.".local/bin/videos-tidy" = {
    source = ../scripts/videos-tidy;
    executable = true;
  };

  xdg.configFile."mpv/input.conf".source = ../config/mpv/input.conf;
  # mpv leaves hardware decoding off by default; auto-safe uses VA-API
  # (intel-media-driver on potato) and falls back to software if it fails.
  xdg.configFile."mpv/mpv.conf".text = "hwdec=auto-safe\n";

  # The shared config, plus a codec preference for potato: its Broadwell GPU
  # only hardware-decodes H.264 (not VP9, HEVC or AV1), and software-decoding
  # 1440p60 AV1 pins both CPU cores. A later -S is prepended to earlier ones,
  # so proto:m3u8 is repeated to keep the HLS preference ahead of the codec.
  xdg.configFile."yt-dlp/config".text = builtins.readFile ../config/yt-dlp/config + ''

    # potato: prefer H.264 (the only codec its GPU decodes), up to 1080p30.
    -S proto:m3u8,vcodec:h264,res:1080,fps:30
  '';

  # mov-cli's plugins and default scraper; the package with the plugins is
  # pkgs/mov-cli.nix, installed by the potato device module.
  xdg.configFile."mov-cli/config.toml".source = ../config/mov-cli/config.toml;

  # Same dark (recoloured) zathurarc home/common.nix links on the full
  # workstation. Zathura's mupdf plugin reads EPUB as well as PDF, so it
  # opens both by default instead of calibre's viewer/editor.
  xdg.configFile."zathura/zathurarc".text =
    builtins.readFile ../config/zathura/zathurarc
      + import ../theme/zathura.nix (import ../theme)
      + ''
        set font "${(import ../font).mono.name} 12"
      '';
  xdg.mimeApps.defaultApplications = {
    "application/pdf" = "org.pwmt.zathura-pdf-mupdf.desktop";
    "application/epub+zip" = "org.pwmt.zathura-pdf-mupdf.desktop";
  };

  programs.starship = {
    enable = true;
    enableZshIntegration = true;
  };

  # config.laptop.kdl spawns `ghostty -e btop` at startup and binds it to
  # Mod+Shift+B; without this ghostty fails with "Requested executable not found".
  programs.btop = {
    enable = true;
    settings = {
      color_theme = (import ../theme).btop;
      theme_background = true;
      truecolor = true;
    };
  };

  # Colemak page-turn keys in the Calibre viewer: e = PageDown, n = PageUp,
  # on top of calibre's defaults. Merged into viewer-webengine.json so we
  # don't clobber window geometry / recently-opened state.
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

        def key(k, shift=False):
            return {
                "key": k,
                "altKey": False,
                "ctrlKey": False,
                "metaKey": False,
                "shiftKey": shift,
            }

        wanted = {
            "pagedown": [key(" "), key("PageDown"), key("e")],
            "pageup": [key("PageUp"), key(" ", shift=True), key("n")],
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
