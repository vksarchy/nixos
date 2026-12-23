# VSCodium carrying over the keybindings from modules/nixvim.nix: the
# Colemak-DHM movement layer, the <leader> maps and the quality-of-life keys,
# through the VSCodeVim extension, plus the theme and font switches in
# theme/default.nix and font/default.nix.
#
# This is a home-manager module because programs.vscodium writes per-user files
# (~/.config/VSCodium/User/{settings,keybindings}.json) and installs the editor
# into the user profile.  That is also why vscodium is not in packages.nix's app
# list: two copies would both land on PATH.
#
# settings.json is a store symlink (mutableUserSettings stays false), so the
# in-app Settings UI cannot write to it -- change things here and rebuild.
# Extensions are still mutable, so UI-installed ones keep working alongside the
# declared set.
#
# Staying in step with nixvim.nix is manual; the nvim maps that have no VS Code
# counterpart are listed at the bottom of this file.
{
  pkgs,
  lib,
  hostName,
  ...
}:
let
  # Same trick as nixvim.nix: nixd evaluates this flake, so completion and
  # hover in a module show this host's real NixOS/home-manager options.
  flake = ''(builtins.getFlake "/home/sid/nixos")'';

  # Follows the desktop theme switch in theme/default.nix, which names the
  # extension that carries the theme as "publisher.name" and the label that
  # extension gives it -- stylix.autoEnable is false in home/niri.nix, so
  # nothing else is colouring this editor.
  theme = import ../theme;
  # A theme nixpkgs does not package sets vscode.marketplace instead.
  themeExtension =
    if theme.vscode ? marketplace then
      pkgs.vscode-utils.extensionFromVscodeMarketplace theme.vscode.marketplace
    else
      lib.getAttrFromPath (lib.splitString "." theme.vscode.extension) pkgs.vscode-extensions;

  # Follows the font switch in font/default.nix.  VS Code takes a CSS font
  # stack, so the family is quoted and monospace stays as the fallback.
  fonts = import ../font;
  monoStack = "'${fonts.mono.name}', monospace";

  chars = lib.stringToCharacters;
  leader = s: [ "<leader>" ] ++ chars s;
  # {before, after} replays keystrokes, i.e. vim's own remap.  {before,
  # commands} calls a VS Code command instead, which is how the <leader> maps
  # that drive snacks/telescope/LSP in nvim are reached here.
  remap = before: after: { inherit before after; };
  action = before: command: {
    inherit before;
    commands = [ command ];
  };

  # hjkl -> h n e i and the keys that displaces, as in nixvim.nix.  h is left
  # alone; i is per-mode (below) because it must not be remapped while an
  # operator is pending.
  motions = [
    (remap [ "n" ] [ "j" ])
    (remap [ "e" ] [ "k" ])
    # End-of-word: k = e, K = E
    (remap [ "k" ] [ "e" ])
    (remap [ "K" ] [ "E" ])
    (remap (chars "gk") (chars "ge"))
    (remap (chars "gK") (chars "gE"))
    # Search navigation
    (remap [ "l" ] [ "n" ])
    (remap [ "L" ] [ "N" ])
    # Fast scrolling
    (remap [ "N" ] [ "5" "j" ])
    (remap [ "E" ] [ "5" "k" ])
  ];

  normal = motions ++ [
    (remap [ "i" ] [ "l" ])
    # Insert mode, since i is a motion now
    (remap (leader "i") [ "i" ])
    (remap (leader "I") [ "I" ])
    # Join lines
    (remap [ "j" ] [ "J" ])
    (remap [ ";" ] [ ":" ])
    (remap [ "<C-d>" ] [ "<C-d>" "z" "z" ])
    (remap [ "<C-u>" ] [ "<C-u>" "z" "z" ])
    (action [ "<Esc>" ] ":nohl")

    # LSP.  K is the WORD-end key here as in nixvim.nix, so hover is on gh.
    (action (chars "gh") "editor.action.showHover")
    (action (chars "gd") "editor.action.revealDefinition")
    (action (leader "lr") "editor.action.rename")
    (action (leader "la") "editor.action.quickFix")
    # Nearest thing to nvim's open_float: it jumps to the next diagnostic and
    # peeks it, rather than showing the one under the cursor in place.
    (action (leader "le") "editor.action.marker.next")
    (action (leader "lR") "editor.action.goToReferences")
    (action (leader "ls") "workbench.action.gotoSymbol")
    (action (leader "ld") "workbench.actions.view.problems")

    # Pickers: quickOpen/openRecent/findInFiles stand in for the snacks ones.
    (action (leader "ff") "workbench.action.quickOpen")
    (action (leader "fr") "workbench.action.openRecent")
    (action (leader "fg") "workbench.action.findInFiles")
    (action (leader "fs") "workbench.action.files.save")

    # Git: VS Code's built-in SCM gutter plays gitsigns.  nextChange jumps,
    # dirtydiff.next opens the inline diff widget (gitsigns' preview_hunk),
    # and blame is the editor decoration, which toggles rather than popping up
    # for one line.
    (action [ "]" "h" ] "workbench.action.editor.nextChange")
    (action [ "[" "h" ] "workbench.action.editor.previousChange")
    (action (leader "gp") "editor.action.dirtydiff.next")
    (action (leader "gb") "git.blame.toggleEditorDecoration")
    (action (leader "gr") "git.revertSelectedRanges")
  ];

  visual = motions ++ [
    (remap [ "i" ] [ "l" ])
    # Paste without yanking
    (remap [ "p" ] [ "\"" "_" "d" "P" ])
    # Move the selection down (nvim has no J counterpart going up either)
    (action [ "J" ] "editor.action.moveLinesDownAction")
  ];

  # No i -> l while an operator is pending: it has to stay the text-object
  # prefix so di( keeps working.  Same omission as in nixvim.nix.
  operatorPending = motions;
in
{
  # programs.vscode, even with package = pkgs.vscodium, now always writes
  # Visual Studio Code's own paths (~/.vscode, Code/User) and warns about it;
  # each fork has its own module.  This one writes ~/.config/VSCodium/User and
  # ~/.vscode-oss/extensions, which is where VSCodium actually looks.
  programs.vscodium = {
    enable = true;

    profiles.default = {
      extensions =
        with pkgs.vscode-extensions;
        [
          vscodevim.vim
          # Without a language server the LSP maps above have nothing to call in
          # the files this repo is made of.  Same server, flake expression and
          # formatter as programs.nixvim's nixd.
          jnoortheen.nix-ide

          # Rust.  These must come from nixpkgs, not the VSCodium marketplace:
          # the store's own builds ship prebuilt x86_64 binaries (the
          # rust-analyzer server, codelldb's adapter) that are linked against
          # /lib64/ld-linux-x86-64.so.2 and so refuse to start under stub-ld.
          # nixpkgs strips the bundled server -- hence the explicit
          # rust-analyzer.server.path below -- and patches codelldb's ELF.
          rust-lang.rust-analyzer
          vadimcn.vscode-lldb
        ]
        ++ [ themeExtension ];

      userSettings = {
        "workbench.colorTheme" = theme.vscode.theme;

        # Without these VS Code asks for 'Droid Sans Mono', which only lands
        # on the mono font through fontconfig's fallback.  The integrated
        # terminal would follow the editor anyway; naming it keeps it on the
        # same font as ghostty if the editor font is ever changed here.  The
        # UI has no font setting: it asks for system-ui, which fontconfig
        # resolves to the sans slot.
        "editor.fontFamily" = monoStack;
        "editor.fontSize" = 14;
        "terminal.integrated.fontFamily" = monoStack;
        "terminal.integrated.fontSize" = 14;

        "vim.leader" = " ";
        "vim.useSystemClipboard" = true; # clipboard = "unnamedplus"
        "vim.ignorecase" = true;
        "vim.smartcase" = true;
        "vim.hlsearch" = true;
        "vim.incsearch" = true;

        # VSCodeVim claims these three for its own window/tab commands, so
        # they never reach the keybindings below unless handling is handed
        # back to VS Code.  C-d and C-u stay with vim: they are remapped
        # above rather than rebound.
        "vim.handleKeys" = {
          "<C-h>" = false;
          "<C-l>" = false;
          "<C-t>" = false;
        };

        "vim.normalModeKeyBindingsNonRecursive" = normal;
        "vim.visualModeKeyBindingsNonRecursive" = visual;
        "vim.operatorPendingModeKeyBindingsNonRecursive" = operatorPending;
        # tn to escape insert mode
        "vim.insertModeKeyBindingsNonRecursive" = [ (remap [ "t" "n" ] [ "<Esc>" ]) ];

        # The opts block of nixvim.nix, under VS Code's names.
        "editor.lineNumbers" = "relative";
        "editor.cursorSurroundingLines" = 10; # scrolloff
        "editor.tabSize" = 2;
        "editor.insertSpaces" = true;
        # Otherwise VS Code guesses indentation per file and the width above
        # only applies to files it guesses wrong about.
        "editor.detectIndentation" = false;

        "nix.enableLanguageServer" = true;
        "nix.serverPath" = lib.getExe pkgs.nixd;
        "nix.formatterPath" = lib.getExe pkgs.nixfmt;
        "nix.serverSettings".nixd = {
          nixpkgs.expr = "import ${flake}.inputs.nixpkgs-unstable { }";
          formatting.command = [ (lib.getExe pkgs.nixfmt) ];
          options = {
            nixos.expr = "${flake}.nixosConfigurations.${hostName}.options";
            home-manager.expr = "${flake}.nixosConfigurations.${hostName}.options.home-manager.users.type.getSubOptions [ ]";
          };
        };
        "[nix]"."editor.defaultFormatter" = "jnoortheen.nix-ide";

        # Rust.  The extension from nixpkgs carries no server, so point it at
        # the one devPackages installs -- otherwise it offers to download a
        # release build that cannot run here.
        "rust-analyzer.server.path" = lib.getExe pkgs.rust-analyzer;
        # Same reason as common.nix's RUST_SRC_PATH: without it, hover and
        # goto-definition stop at the edge of std.
        "rust-analyzer.server.extraEnv".RUST_SRC_PATH = "${pkgs.rustPlatform.rustLibSrc}";

        # Lint with clippy rather than plain `cargo check`.  Same compile, far
        # more to learn from: clippy is where "this works but a Rust programmer
        # would write it this way" actually gets said.
        "rust-analyzer.check.command" = "clippy";
        "rust-analyzer.check.extraArgs" = [
          "--"
          "-W"
          "clippy::pedantic"
        ];

        # Inlay hints are the single biggest aid while the type system is still
        # unfamiliar: every inferred binding, every elided lifetime and every
        # `?`-propagated error type gets written back into the buffer, so what
        # the compiler concluded is visible without asking it.
        "editor.inlayHints.enabled" = "on";
        "rust-analyzer.inlayHints.typeHints.enable" = true;
        "rust-analyzer.inlayHints.parameterHints.enable" = true;
        "rust-analyzer.inlayHints.chainingHints.enable" = true;
        "rust-analyzer.inlayHints.closureReturnTypeHints.enable" = "always";
        "rust-analyzer.inlayHints.lifetimeElisionHints.enable" = "skip_trivial";
        # Off for the same reason as in modules/nixvim.nix: adjustment hints show
        # `(&*x)` where the source says `x`, which misreads as real syntax.
        "rust-analyzer.inlayHints.reborrowHints.enable" = "never";

        "[rust]" = {
          "editor.defaultFormatter" = "rust-lang.rust-analyzer";
          "editor.formatOnSave" = true;
        };
      };

      # Buffer and tab keys.  VS Code editors are the buffers, and these are
      # restricted to normal mode so insert-mode ctrl+h stays backspace, which
      # is what it does in nvim too.
      keybindings =
        let
          inNormal = "editorTextFocus && vim.mode == 'Normal'";
        in
        [
          {
            key = "ctrl+l";
            command = "workbench.action.nextEditor";
            when = inNormal;
          }
          {
            key = "ctrl+h";
            command = "workbench.action.previousEditor";
            when = inNormal;
          }
          {
            key = "ctrl+t";
            command = "workbench.action.files.newUntitledFile";
            when = inNormal;
          }
          # nixvim's cycle_tab follows the bufferline's order; VS Code's own
          # ctrl+tab is an MRU quick-pick instead, so both are overridden.
          {
            key = "ctrl+tab";
            command = "workbench.action.nextEditor";
            when = "editorTextFocus";
          }
          {
            key = "ctrl+shift+tab";
            command = "workbench.action.previousEditor";
            when = "editorTextFocus";
          }
        ];
    };
  };

  # Not carried over, for want of anything to call:
  #   <leader>fm   manix Nix docs search
  #   <leader>lx   eval the Nix buffer/selection
  #   <leader>r    strip timestamps (:%s with a regex)
  #   <leader>ss   snacks dashboard
  #   <leader>n*   neorg index/journal/concealer
  #   <F5>/<F6>    insert the date / date and time
  # The BufReadPost cursor-restore autocmd needs no equivalent: VS Code
  # restores a file's view state on reopen by default.
}
