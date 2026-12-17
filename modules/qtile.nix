# qtile: DistroTube's qtile config as adapted on the Fedora box, as an X11
# session next to niri (replaces oxwm). ly lists both; niri stays the default.
#
# qtile 0.37 on X11, mod = Alt. The dotfiles are in dotfiles/qtile-desktop/ and
# home/qtile.nix links ~/.config/qtile to dotfiles/qtile-desktop/config/qtile
# (out of store, so it stays writable) and copies the rest into ~ as real files
# (never over an existing one), since dtos-colorscheme rewrites
# kitty/current-theme.conf and conky-toggle in place. Edit qtile in either
# place: they are the same files.
{
  config,
  lib,
  pkgs,
  ...
}:
let
  cfg = config.workstation.qtile;

  # cal-popup (bar clock click) is GTK3 through PyGObject: it needs its own
  # interpreter and the typelibs, which the ~/.local/bin copy could not find.
  calPopupPython = pkgs.python3.withPackages (ps: [ ps.pygobject3 ]);
  calPopup = pkgs.writeShellScriptBin "cal-popup" ''
    export GI_TYPELIB_PATH=${
      lib.makeSearchPath "lib/girepository-1.0" (
        with pkgs;
        [
          gtk3
          pango.out
          gdk-pixbuf
          atk
          harfbuzz
          glib.out
          gobject-introspection
        ]
      )
    }''${GI_TYPELIB_PATH:+:$GI_TYPELIB_PATH}
    exec ${calPopupPython}/bin/python3 ${../dotfiles/qtile-desktop/cal-popup.py} "$@"
  '';
in
{
  options.workstation.qtile = {
    enable = lib.mkEnableOption "qtile X11 session alongside niri";
  };

  config = lib.mkIf cfg.enable {
    # qtile here is an X11 WM, so the X server has to exist for ly to start it.
    # Keyboard remapping is unaffected: kanata works below X at evdev level.
    services.xserver.enable = true;
    services.xserver.windowManager.qtile = {
      enable = true;
      # pyxdg + dbus-fast: widget.StatusNotifier (the tray Safe Eyes, nm-applet,
      # blueman and flameshot use). psutil: CPU/Memory widgets.
      # pulsectl-asyncio: widget.PulseVolume.
      # qtile-extras: its StatusNotifier adds right-click menus (the built-in one
      # only does left-click activate). Same version as qtile in nixpkgs.
      extraPackages =
        ps: with ps; [
          qtile-extras
          pyxdg
          dbus-fast
          psutil
          pulsectl-asyncio
        ];
    };

    # swaylock is Wayland-only (ext-session-lock), so X11 gets i3lock
    # (lock-screen, dm-logout). The module also registers its PAM service.
    programs.i3lock.enable = true;

    # cal-popup sets LC_TIME=en_GB.UTF-8 for a Monday-first calendar with ISO
    # week numbers; without the locale GTK falls back to C (Sunday first).
    i18n.extraLocales = [ "en_GB.UTF-8/UTF-8" ];

    # SVG loader for gdk-pixbuf, exported session-wide as GDK_PIXBUF_MODULE_FILE.
    # widget.StatusNotifier loads tray icons by name from breeze-dark, which is
    # all SVG; without this every lookup throws "Unrecognized image file format"
    # and the whole tray fails to draw.
    programs.gdk-pixbuf.modulePackages = [ pkgs.librsvg ];

    # blueman-applet in the tray (autostart-x11).
    services.blueman.enable = true;

    fonts.packages = with pkgs; [
      nerd-fonts.ubuntu # bar, conky ("Ubuntu Nerd Font")
      nerd-fonts.iosevka-term # kitty, dunst
    ];

    environment.systemPackages = with pkgs; [
      calPopup

      # Session: tray applets, compositor, wallpaper, notifications, night light
      kitty
      rofi
      dunst
      conky
      picom
      feh
      flameshot
      gammastep
      networkmanagerapplet
      libnotify
      kdePackages.breeze-icons # StatusNotifier icon_theme="breeze-dark"
      xrandr
      xprop

      # Screenshots, clipboard, locking (lock-screen converts the wallpaper)
      maim
      slop
      xclip
      xdotool
      imagemagick

      # Music: mpd runs as a user service below; mpc/rmpc/ncmpcpp are clients
      mpc
      rmpc
      ncmpcpp
      playerctl
      pavucontrol
      pulseaudio # pactl only (dm-pipewire-out-switcher); the server stays PipeWire

      # dmscripts and helpers
      yt-dlp
      ffmpeg
      fzf
      jq
      imv
      yad
      dnsutils # dig (dm-ip)
      translate-shell
      brightnessctl
      qutebrowser # Alt+Shift+B, dm-bookman
      pass # rofi-pass
    ];

    # mpd as a *user* service reading ~/.config/mpd/mpd.conf (music in ~/Music,
    # output through pipewire-pulse); the NixOS services.mpd is a system daemon.
    systemd.user.services.mpd = {
      description = "Music Player Daemon (user)";
      after = [ "pipewire-pulse.service" ];
      wantedBy = [ "default.target" ];
      unitConfig.ConditionPathExists = "%h/.config/mpd/mpd.conf";
      serviceConfig = {
        ExecStartPre = "${pkgs.coreutils}/bin/mkdir -p %h/.local/share/mpd/playlists";
        ExecStart = "${pkgs.mpd}/bin/mpd --no-daemon %h/.config/mpd/mpd.conf";
        Restart = "on-failure";
      };
    };

    # MPRIS bridge for mpd: media keys (playerctl -p mpd) and notifications.
    systemd.user.services.mpdris2 = {
      description = "mpDris2: MPRIS2 support for mpd";
      after = [ "mpd.service" ];
      wants = [ "mpd.service" ];
      wantedBy = [ "default.target" ];
      serviceConfig = {
        ExecStart = "${pkgs.mpdris2}/bin/mpDris2";
        Restart = "on-failure";
        RestartSec = 3;
      };
    };
  };
}
