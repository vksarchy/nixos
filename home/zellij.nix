{
  pkgs,
  lib,
  ...
}:
let
  # Same single switch as the rest of the desktop (theme/default.nix).
  theme = import ../theme;
  c = theme.colors;

  # Raw KDL, not `settings.keybinds`: the Home Manager KDL generator does not
  # escape backslashes at stateVersion 25.05, and `\` is the split key below.
  # One `keybinds` block is appended via extraConfig; zellij merges it over its
  # built-in defaults, so the stock bindings (Alt+hjkl, Ctrl+o, ...) survive.
  #
  # Mirrors modules/tmux.nix and config/herdr/config.toml: Alt+s is the prefix,
  # y/u change tabs, n/e/m/i move focus.  Each command is one-shot and returns
  # to Normal like tmux; h/j/k/l stay in Tmux mode so they can be repeated, and
  # Esc (or prefix again) leaves.  Herdr's workspace keys have no zellij
  # equivalent; Shift+n opens a new tab, the nearest thing.
  zellijKeybinds = ''
    keybinds {
        normal {
            bind "Alt s" { SwitchToMode "Tmux"; }
        }
        // niri owns Alt+N (focus-column-left) and Alt+F (maximize-column), so
        // zellij's stock new-pane / floating keys move to Super.  Super reaches
        // zellij through the kitty keyboard protocol, which ghostty speaks.
        shared_except "locked" {
            unbind "Alt n" "Alt f"
            bind "Super n" { NewPane; }
            bind "Super f" { ToggleFloatingPanes; }
        }
        tmux {
            bind "Alt s" { SwitchToMode "Normal"; }

            // prefix + y/u: next/previous tab (tmux window, herdr tab)
            bind "y" { GoToNextTab; SwitchToMode "Normal"; }
            bind "u" { GoToPreviousTab; SwitchToMode "Normal"; }

            // prefix + n/e/m/i: pane focus (modules/tmux.nix)
            bind "n" { MoveFocus "Left"; SwitchToMode "Normal"; }
            bind "e" { MoveFocus "Right"; SwitchToMode "Normal"; }
            bind "m" { MoveFocus "Up"; SwitchToMode "Normal"; }
            bind "i" { MoveFocus "Down"; SwitchToMode "Normal"; }

            // prefix + \ / -: horizontal / vertical split
            bind "\\" { NewPane "Right"; SwitchToMode "Normal"; }
            bind "-" { NewPane "Down"; SwitchToMode "Normal"; }

            // prefix + r: rename the current tab
            bind "r" { SwitchToMode "RenameTab"; TabNameInput 0; }

            // prefix + tab / shift+tab: cycle panes (herdr's default)
            bind "Tab" { FocusNextPane; SwitchToMode "Normal"; }
            bind "Shift Tab" { FocusPreviousPane; SwitchToMode "Normal"; }

            // herdr's prefix+shift+n (new workspace) -> new tab here
            bind "Shift n" { NewTab; SwitchToMode "Normal"; }

            // prefix + h/j/k/l: resize, kept in Tmux mode for repeat presses
            bind "h" { Resize "Increase Left"; }
            bind "j" { Resize "Increase Down"; }
            bind "k" { Resize "Increase Up"; }
            bind "l" { Resize "Increase Right"; }
        }
    }
  '';

  # `zellij --layout dev`: one tab per job instead of a pile of ad-hoc splits.
  devLayout = ''
    layout {
        default_tab_template {
            pane size=1 borderless=true {
                plugin location="zellij:tab-bar"
            }
            children
            pane size=2 borderless=true {
                plugin location="zellij:status-bar"
            }
        }
        tab name="edit" focus=true {
            pane command="nvim"
        }
        tab name="git" {
            pane command="lazygit"
        }
        tab name="files" {
            pane command="yazi"
        }
        tab name="shell" {
            pane
        }
    }
  '';
in
{
  # Manual launch on purpose: niri binds `ghostty -e nvim` / `-e yazi`, and
  # shell integration would auto-start Zellij inside those.  To opt in later,
  # set `enableZshIntegration = true` and `attachExistingSession = true`.
  programs.zellij = {
    enable = true;
    # 0.46.1 ahead of nixpkgs via the tack pin; falls back to pkgs.zellij
    # once nixpkgs catches up.  See ../zellij-latest.nix.
    package = import ../zellij-latest.nix { inherit pkgs; };

    settings = {
      theme = "custom";
      mouse_mode = true;
      # Wayland (niri), and zellij's copy action should use the real clipboard.
      copy_command = lib.getExe' pkgs.wl-clipboard "wl-copy";
      copy_clipboard = "system";
      # Matches the tmux history limit; zellij defaults to only 10k lines.
      scroll_buffer_size = 100000;
      show_startup_tips = false;
      show_release_notes = false;
    };

    extraConfig = zellijKeybinds;

    themes.zellij.themes.custom = {
      fg = c.fg;
      bg = c.bg;
      black = c.bgDim;
      red = c.red;
      green = c.green;
      yellow = c.yellow;
      blue = c.blue;
      magenta = c.purple;
      cyan = c.aqua;
      white = c.fg;
      orange = c.orange;
    };

    layouts.dev = devLayout;
  };
}
