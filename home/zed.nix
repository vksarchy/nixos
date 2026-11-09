# Zed carrying over the same two things home/vscodium.nix does: the Colemak-DHM
# movement layer and <leader> maps from modules/nixvim.nix, and the theme and
# font switches in theme/default.nix and font/default.nix.
#
# This is a home-manager module because programs.zed-editor writes per-user
# files (~/.config/zed/{settings,keymap}.json) and installs the editor into the
# user profile -- the same reason vscodium lives here, and the same reason
# neither is in modules/packages.nix: two copies would both land on PATH.
#
# settings.json and keymap.json are store symlinks, because mutableUserSettings
# and mutableUserKeymaps are turned off below.  The module's defaults are the
# opposite: it jq-merges what is declared here into whatever is already on disk
# and leaves the files writable, so Zed's own settings UI and this file would
# drift apart with no sign of which won.  Off, they behave like the VSCodium
# settings next door -- change things here and rebuild.
#
# Deliberately Rust-only, which is why a Nix repo's editor config has no Nix
# language support: nvim (modules/nixvim.nix, with nixd) stays the editor for
# this repo itself.  Zed's `nix` extension also declares both nil and nixd as
# servers for the language with no way to express a preference from the
# extension side, so pointing it at the flake-aware nixd was never reliable
# here.  nvim and VSCodium both already do that job.
#
# Staying in step with nixvim.nix is manual; the nvim maps that have no Zed
# counterpart are listed at the bottom of this file.
{
  pkgs,
  lib,
  ...
}:
let
  theme = import ../theme;
  fonts = import ../font;

  # Zed's remap action.  It replays keystrokes through the *current* keymap,
  # i.e. vim's `map` rather than `noremap`, so it is only used below where no
  # remapped key is involved -- everything that can be a direct action is one.
  send = keys: [
    "workspace::SendKeystrokes"
    keys
  ];

  # hjkl -> h n e i and the keys that displaces, as in nixvim.nix.  h is left
  # alone; i is in its own block below because it must not be remapped while an
  # operator is pending.
  motions = {
    n = "vim::Down";
    e = "vim::Up";

    # End-of-word: k = e, K = E
    k = "vim::NextWordEnd";
    "shift-k" = [
      "vim::NextWordEnd"
      { ignore_punctuation = true; }
    ];
    "g k" = "vim::PreviousWordEnd";
    "g shift-k" = [
      "vim::PreviousWordEnd"
      { ignore_punctuation = true; }
    ];

    # Search navigation
    l = "vim::MoveToNextMatch";
    "shift-l" = "vim::MoveToPreviousMatch";

    # Fast scrolling.  A count cannot be passed to an action, and a replay of
    # "5 n" / "5 e" would re-enter the two maps above, so these replay the
    # arrow keys instead -- nothing here rebinds those.
    #
    # One divergence from nvim: with an operator pending, the first replayed
    # arrow closes the operator and the remaining four only move, so dN
    # deletes one line here where nvim's d5j takes six.  Fixing it would mean
    # giving up the replay, which is the only way to express a count at all.
    "shift-n" = send "down down down down down";
    "shift-e" = send "up up up up up";
  };

  normal = {
    # Join lines: j = J
    j = "vim::JoinLines";

    # ; as :, which in Zed is the command palette.
    ";" = "command_palette::Toggle";

    # Insert mode, since i is a motion now.  Direct actions rather than a
    # replay of "i", which would hit the i -> Right map below.
    "space i" = "vim::InsertBefore";
    "space shift-i" = "vim::InsertFirstNonWhitespace";

    # Centered scrolling, nixvim's <C-d>zz / <C-u>zz.  Replaying the trigger
    # key is safe here: Zed's documented recursion guard makes a
    # SendKeystrokes argument that contains its own trigger fall through to the
    # next-highest-precedence binding, which is the built-in vim::ScrollDown.
    "ctrl-d" = send "ctrl-d z z";
    "ctrl-u" = send "ctrl-u z z";

    # Zed's editor tabs are the buffers.  Normal mode only, so insert-mode
    # ctrl-h stays backspace, which is what it does in nvim too.
    "ctrl-l" = "pane::ActivateNextItem";
    "ctrl-h" = "pane::ActivatePreviousItem";
    "ctrl-t" = "workspace::NewFile";
    "ctrl-tab" = "pane::ActivateNextItem";
    "ctrl-shift-tab" = "pane::ActivatePreviousItem";

    # Plain space has to be unbound or every leader press sits out Zed's
    # one-second multikey timeout and any leader key not listed here moves the
    # cursor right: space is vim::WrappingRight in Zed's VimControl block.
    # Nulling the prefix is what Zed's own vim.json does for ctrl-w.
    space = null;

    # Pickers.  file_finder/OpenRecent/DeploySearch stand in for the snacks
    # ones, as quickOpen/openRecent/findInFiles do in the VSCodium config.
    "space f f" = "file_finder::Toggle";
    "space f r" = "projects::OpenRecent";
    "space f g" = "pane::DeploySearch";
    "space f s" = "workspace::Save";
    "space e" = "project_panel::ToggleFocus";

    # LSP.  K is the WORD-end key here as in nixvim.nix, so hover is on gh --
    # which is also where Zed's own vim keymap puts it.
    "g h" = "editor::Hover";
    "g d" = "editor::GoToDefinition";
    "space l r" = "editor::Rename";
    "space l a" = "editor::ToggleCodeActions";
    # Nearest thing to nvim's open_float: it jumps to the next diagnostic
    # rather than showing the one under the cursor in place.
    "space l e" = "editor::GoToDiagnostic";
    "space l shift-r" = "editor::FindAllReferences";
    "space l s" = "outline::Toggle";
    "space l d" = "diagnostics::Deploy";

    # Git, playing the gitsigns maps against Zed's own diff gutter.
    "] h" = "editor::GoToHunk";
    "[ h" = "editor::GoToPreviousHunk";
    "space g p" = "editor::ToggleSelectedDiffHunks";
    # This action exists but ships with no default binding of its own.
    "space g b" = "editor::ToggleGitBlameInline";
    "space g r" = "git::Restore";
  };
in
{
  programs.zed-editor = {
    enable = true;

    # EDITOR/VISUAL stay nvim (home/common.nix).  defaultEditor would set them
    # to `zeditor --wait` and collide with that.
    defaultEditor = false;

    mutableUserSettings = false;
    mutableUserKeymaps = false;

    # On PATH for the language server Zed spawns.  The binary is also named
    # absolutely under `lsp` below; this covers anything that looks it up by
    # name instead, and costs nothing -- rust-analyzer is already in the system
    # closure (modules/packages.nix).
    extraPackages = [ pkgs.rust-analyzer ];

    # Written into settings.json as auto_install_extensions, so Zed fetches it
    # on first launch.  This is the one part of this file that is not
    # declarative -- it needs network, and the version is whatever the registry
    # serves.  The theme is the only entry: this editor is for Rust, which Zed
    # supports natively with no extension at all.
    extensions = lib.optional (theme.zed.extension != null) theme.zed.extension;

    userSettings = {
      vim_mode = true;

      # Follows the desktop theme switch in theme/default.nix, which names the
      # extension above and the display name that extension gives the variant.
      # stylix.autoEnable is false in home/niri.nix, so nothing else is
      # colouring this editor.
      theme = theme.zed.theme;

      # Follows font/default.nix.  Sizes are Zed's own defaults, kept explicit
      # so they are visible next to the families.
      buffer_font_family = fonts.mono.name;
      buffer_font_size = 15;
      ui_font_family = fonts.sans.name;
      ui_font_size = 16;
      # Zed leaves this null and falls back to the buffer font; naming it keeps
      # the built-in terminal on the same font as ghostty.
      terminal.font_family = fonts.mono.name;

      # The opts block of modules/nixvim.nix, under Zed's names.
      relative_line_numbers = "enabled";
      vertical_scroll_margin = 10; # scrolloff
      tab_size = 2;
      hard_tabs = false; # expandtab

      vim = {
        use_system_clipboard = "always"; # clipboard = "unnamedplus"
        use_smartcase_find = true; # smartcase, for f/t
      };

      # Same reasoning as the VSCodium settings: while the type system is still
      # unfamiliar, having every inferred binding written into the buffer is
      # the fastest way to see what the compiler concluded.
      inlay_hints = {
        enabled = true;
        show_type_hints = true;
        show_parameter_hints = true;
        show_value_hints = true;
        show_other_hints = true;
      };

      # The binary comes from the store, so the built-in updater can only fail,
      # and there is no reason for an editor to phone home.
      auto_update = false;
      telemetry = {
        diagnostics = false;
        metrics = false;
      };

      lsp = {
        "rust-analyzer" = {
          binary = {
            # Absolute, and ignore_system_version so Zed neither searches PATH
            # nor offers to download a release build that cannot run here.
            path = lib.getExe pkgs.rust-analyzer;
            ignore_system_version = true;
            # Same reason as common.nix's RUST_SRC_PATH: without it, hover and
            # goto-definition stop at the edge of std.  Set here as well as in
            # the session, because Zed started from a .desktop file does not
            # inherit the shell's environment.
            env.RUST_SRC_PATH = "${pkgs.rustPlatform.rustLibSrc}";
          };
          # Lint with clippy rather than plain `cargo check`, as in nixvim.nix
          # and vscodium.nix: same compile, far more to learn from.
          initialization_options = {
            check = {
              command = "clippy";
              extraArgs = [
                "--"
                "-W"
                "clippy::pedantic"
              ];
            };
            inlayHints = {
              typeHints.enable = true;
              parameterHints.enable = true;
              chainingHints.enable = true;
              closureReturnTypeHints.enable = "always";
              lifetimeElisionHints.enable = "skip_trivial";
              # Off for the same reason as in modules/nixvim.nix: adjustment
              # hints show `(&*x)` where the source says `x`, which misreads
              # as real syntax.
              reborrowHints.enable = "never";
            };
          };
        };
      };

      languages.Rust.format_on_save = "on";
    };

    userKeymaps = [
      {
        context = "VimControl && !menu";
        bindings = motions;
      }
      {
        # i -> l, but not while an operator is pending: there it has to stay
        # the text-object prefix (vim::PushObject) so di( keeps working.  Same
        # omission as nixvim.nix, which maps i in n/v and deliberately not o.
        context = "VimControl && !menu && vim_mode != operator";
        bindings.i = "vim::Right";
      }
      {
        context = "vim_mode == normal";
        bindings = normal;
      }
      {
        # Paste without clobbering the register, nixvim's "_dP.
        context = "vim_mode == visual";
        bindings.p = [
          "vim::Paste"
          { preserve_clipboard = true; }
        ];
      }
      {
        # tn to escape insert mode.
        context = "vim_mode == insert";
        bindings."t n" = send "escape";
      }
    ];
  };

  # Not carried over, for want of anything to call:
  #   <leader>fm   manix Nix docs search
  #   <leader>lx   eval the Nix buffer/selection
  #   <leader>r    strip timestamps (:%s with a regex)
  #   <leader>ss   snacks dashboard
  #   <leader>n*   neorg index/journal/concealer
  #   <leader>t*   the snacks terminal-per-directory maps
  #   <F5>/<F6>    insert the date / date and time
  #
  # Also absent, and not for want of trying: nvim's <Esc> -> :nohlsearch has no
  # Zed action at all -- there is nothing named Nohl/ClearSearch anywhere in
  # its two shipped keymaps.  Escape in normal mode already runs editor::Cancel,
  # which is the closest Zed has, so it is left at the default.  `ignorecase`
  # and `smartcase` for / searches are likewise not settings here; Zed keeps
  # case sensitivity as a toggle inside the search bar.
  #
  # Inherited from nixvim.nix rather than chosen: because i is a motion in
  # visual mode too, `vi(` selects nothing here -- i moves right instead of
  # starting a text object.  nvim has exactly the same hole, for exactly the
  # same reason, so this matches the editor it is modelled on rather than
  # stock Zed.  Operator-pending is the case that is protected (di( works),
  # because that is the one nixvim.nix protects.
}
