# modules/clipboard.nix
# Universal copy/paste: Alt+C copies and Alt+V pastes in every window.
#
# There is no single chord that means "copy" everywhere.  Browsers and the
# GTK/Qt apps want Ctrl+C; a terminal cannot use it at all (Ctrl+C is SIGINT)
# and wants Ctrl+Shift+C; in Emacs Ctrl+C is the prefix key, so sending it
# would start a key sequence instead of copying.
#
# So niri grabs Alt+C/Alt+V globally and hands them to this dispatcher, which
# asks niri what is focused and then synthesises whichever chord that app does
# listen to, through a virtual keyboard (wtype).  The compositor-level grab is
# what makes the binding universal: it fires the same way over Wayland and
# XWayland windows, and over apps whose own keybindings cannot be configured
# at all (Zen/Firefox, Obsidian, Flatpaks).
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

  clipScript = pkgs.writeShellScriptBin "universal-clip" ''
    set -eu

    case "''${1:-}" in
      copy)  KEY=c ;;
      paste) KEY=v ;;
      *)
        echo "usage: universal-clip copy|paste" >&2
        exit 2
        ;;
    esac

    # Empty when a layer-shell surface holds focus (fuzzel, noctalia) or niri is
    # unreachable.  Those fall through to the Ctrl+C/Ctrl+V branch, which is the
    # right guess for anything built on an ordinary toolkit.
    APP=$(${niriBin} msg -j focused-window 2>/dev/null \
      | ${lib.getExe pkgs.jq} -r '.app_id // ""' 2>/dev/null || true)

    case "$APP" in
      ${lib.concatStringsSep "|" cfg.ctrlShiftApps})
        exec ${lib.getExe pkgs.wtype} -M ctrl -M shift -k "$KEY" -m shift -m ctrl
        ;;
      *)
        exec ${lib.getExe pkgs.wtype} -M ctrl -k "$KEY" -m ctrl
        ;;
    esac
  '';
in
{
  options.workstation.universalClipboard = {
    enable = lib.mkEnableOption ''
      Alt+C / Alt+V as copy and paste in every window.  Requires the niri binds
      that call `universal-clip` (config/niri/config.*.kdl)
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
        "xterm"
        # Emacs: Ctrl+C is the prefix key.  C-S-c / C-S-v are bound to
        # kill-ring-save / yank in dotfiles/doom/config.org.
        "emacs"
        "Emacs"
        # Neovide: in nvim Ctrl+V is visual-block and Ctrl+C interrupts.
        # C-S-c / C-S-v are mapped to the + register in modules/nixvim.nix.
        "neovide"
      ];
      description = ''
        Focused-window app_ids (shell glob patterns, matched by `case`) that get
        Ctrl+Shift+C / Ctrl+Shift+V instead of Ctrl+C / Ctrl+V.  Check an app's
        id with `niri msg -j focused-window | jq .app_id`.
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
