# modules/clipboard.nix
# Universal copy/paste: Alt+C copies and Alt+V pastes in every window, under
# both niri (Wayland) and qtile (X11).
#
# There is no single chord that means "copy" everywhere.  Browsers and the
# GTK/Qt apps want Ctrl+C; a terminal cannot use it at all (Ctrl+C is SIGINT)
# and wants Ctrl+Shift+C; in Emacs Ctrl+C is the prefix key, so sending it
# would start a key sequence instead of copying.
#
# So the window manager grabs Alt+C/Alt+V globally and hands them to this
# dispatcher, which looks at what is focused and then synthesises whichever
# chord that app does listen to:
#   - niri:  app_id from `niri msg focused-window`, keys through wtype.
#   - qtile: WM_CLASS of the active X window, keys through xdotool (XTEST).
# The WM-level grab is what makes the binding universal: it fires over apps
# whose own keybindings cannot be configured at all (Zen/Firefox, Obsidian,
# Flatpaks).  Binds: config/niri/config.*.kdl and
# dotfiles/qtile-desktop/config/qtile/config.py.
#
# Costs of doing it this way, all deliberate:
#   - Alt+C/Alt+V no longer reach any application, so anything that wanted
#     them needs rebinding (fzf's Alt-C cd widget moves to Alt-Shift-C in
#     home/zsh.nix).
#   - In a terminal, Alt+C copies the *terminal's* selection (what the mouse
#     highlighted), not tmux's or nvim's internal one.  nvim already has
#     clipboard=unnamedplus (modules/nixvim.nix) and tmux copy-mode pipes to
#     wl-copy (modules/tmux.nix), so y/p there are already system-wide.
{
  config,
  lib,
  pkgs,
  ...
}:
let
  cfg = config.workstation.universalClipboard;

  # The `niri msg` IPC is version-coupled to the running compositor, so ask for
  # the binary from the same package niri is launched from rather than pkgs.niri.
  niriBin = "${config.programs.niri.package}/bin/niri";

  ctrlShiftGlob = lib.concatStringsSep "|" cfg.ctrlShiftApps;

  clipScript = pkgs.writeShellScriptBin "universal-clip" ''
    set -eu

    case "''${1:-}" in
      copy)  KEY=c; KEYCODE=54 ;;
      paste) KEY=v; KEYCODE=55 ;;
      *)
        echo "usage: universal-clip copy|paste" >&2
        exit 2
        ;;
    esac

    # True when any of the given ids is a terminal/editor that wants the
    # shifted chord.
    wants_shift() {
      for id in "$@"; do
        case "$id" in
          ${ctrlShiftGlob}) return 0 ;;
        esac
      done
      return 1
    }

    if [ -n "''${WAYLAND_DISPLAY:-}" ]; then
      # niri.  Empty when a layer-shell surface holds focus (fuzzel, noctalia)
      # or niri is unreachable; those fall through to Ctrl+C/Ctrl+V, which is
      # the right guess for anything built on an ordinary toolkit.
      APP=$(${niriBin} msg -j focused-window 2>/dev/null \
        | ${lib.getExe pkgs.jq} -r '.app_id // ""' 2>/dev/null || true)

      if wants_shift "$APP"; then
        exec ${lib.getExe pkgs.wtype} -M ctrl -M shift -k "$KEY" -m shift -m ctrl
      else
        exec ${lib.getExe pkgs.wtype} -M ctrl -k "$KEY" -m ctrl
      fi
    fi

    # X11 (qtile).  qtile's passive grab on Alt+C stays active until C is
    # released, and XTEST events typed while it is active go to qtile, not the
    # app.  Wait (at most ~1s) for the C/V key to come up first.
    for _ in $(${pkgs.coreutils}/bin/seq 50); do
      ${lib.getExe pkgs.xinput} query-state "Virtual core keyboard" 2>/dev/null \
        | ${lib.getExe pkgs.gnugrep} -q "key\[$KEYCODE\]=down" || break
      ${pkgs.coreutils}/bin/sleep 0.02
    done

    # WM_CLASS is "instance", "class" (e.g. "emacs", "Emacs"); match either.
    WIN=$(${lib.getExe pkgs.xdotool} getactivewindow 2>/dev/null || true)
    IDS=""
    if [ -n "$WIN" ]; then
      IDS=$(${lib.getExe pkgs.xprop} -id "$WIN" WM_CLASS 2>/dev/null \
        | ${pkgs.gnused}/bin/sed -n 's/^WM_CLASS([^)]*) = //p' | ${pkgs.coreutils}/bin/tr -d '"' | ${pkgs.coreutils}/bin/tr ',' ' ' || true)
    fi

    # --clearmodifiers lifts the still-held Alt for the duration of the chord.
    # shellcheck disable=SC2086
    if wants_shift $IDS; then
      exec ${lib.getExe pkgs.xdotool} key --clearmodifiers "ctrl+shift+$KEY"
    else
      exec ${lib.getExe pkgs.xdotool} key --clearmodifiers "ctrl+$KEY"
    fi
  '';
in
{
  options.workstation.universalClipboard = {
    enable = lib.mkEnableOption ''
      Alt+C / Alt+V as copy and paste in every window.  Requires the niri /
      qtile binds that call `universal-clip`
    '';

    ctrlShiftApps = lib.mkOption {
      type = lib.types.listOf lib.types.str;
      default = [
        # Terminals: plain Ctrl+C is SIGINT, so the shifted pair is the only
        # chord that can mean copy.  The ghostty glob also covers the
        # --class=... windows (btop, yazi) spawned from the niri binds.
        "com.mitchellh.ghostty*"
        "foot"
        "footclient"
        "Alacritty"
        "kitty"
        "org.kde.konsole"
        "konsole"
        "xterm"
        "XTerm"
        # Emacs: Ctrl+C is the prefix key.  C-S-c / C-S-v are bound to
        # kill-ring-save / yank in dotfiles/doom/config.org.
        "emacs"
        "Emacs"
        # Neovide: in nvim Ctrl+V is visual-block and Ctrl+C interrupts.
        # C-S-c / C-S-v are mapped to the + register in modules/nixvim.nix.
        "neovide"
      ];
      description = ''
        Focused-window ids (shell glob patterns, matched by `case`) that get
        Ctrl+Shift+C / Ctrl+Shift+V instead of Ctrl+C / Ctrl+V: the Wayland
        app_id under niri, either WM_CLASS string under X11.  Check with
        `niri msg -j focused-window | jq .app_id` or `xprop WM_CLASS`.
      '';
    };
  };

  config = lib.mkIf cfg.enable {
    environment.systemPackages = [
      clipScript
      pkgs.wtype
      pkgs.jq
    ];
  };
}
