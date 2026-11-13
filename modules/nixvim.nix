{
  config,
  lib,
  pkgs,
  inputs,
  ...
}:
let
  cfg = config.workstation.nixvim;

  # nixd evaluates this flake to learn which options exist, so completion and
  # hover in a module show the real NixOS/home-manager options of this host.
  flake = ''(builtins.getFlake "/home/sid/nixos")'';
  host = config.networking.hostName;

  # The debug adapter rustaceanvim drives for <leader>cd / <leader>ct.  This is
  # the same CodeLLDB that home/vscodium.nix installs, reached through the
  # extension rather than through pkgs.lldb directly: the adapter and the
  # liblldb it loads have to be the matching pair, and the extension already
  # ships them as one.  The marketplace build of this extension cannot be used
  # -- its binaries are linked against /lib64/ld-linux-x86-64.so.2, which on
  # NixOS is stub-ld; nixpkgs patches the ELF so these actually start.
  codelldbExt = "${pkgs.vscode-extensions.vadimcn.vscode-lldb}/share/vscode/extensions/vadimcn.vscode-lldb";
  codelldb = "${codelldbExt}/adapter/codelldb";
  liblldb = "${codelldbExt}/lldb/lib/liblldb.so";
in
{
  imports = [
    inputs.nixvim.nixosModules.nixvim
  ];
  options.workstation.nixvim.enable = lib.mkEnableOption "Nvim configuration";
  config = lib.mkIf cfg.enable {
    environment.systemPackages = with pkgs; [
      ripgrep
      # GUI front end for the same nvim: it spawns `nvim` from PATH, so it
      # runs this very config.  GUI-only settings are in extraConfigLua under
      # `if vim.g.neovide`.
      neovide
    ];
    environment.sessionVariables = {
      EDITOR = "nvim";
      VISUAL = "nvim";
    };
    programs.nixvim = {
      enable = true;
      viAlias = true;
      vimAlias = true;

      # flake.nix points nixvim's nixpkgs at ours so the lock holds a single
      # nixpkgs instead of two full trees, and nvim links the same closure as
      # the rest of the system rather than pulling a parallel glibc/neovim set
      # into the store.  nixvim warns when its pinned nixpkgs is overridden by
      # a `follows` and asks for this to be stated explicitly; declaring it
      # answers the warning and keeps the override visible here rather than
      # only in flake.nix.  Both trees are nixos-unstable, usually days apart.
      # If nvim ever breaks right after a flake update, this is the first thing
      # to suspect: drop the follows in flake.nix to fall back to nixvim's pin.
      nixpkgs.source = inputs.nixpkgs-unstable;
      opts = {
        ignorecase = true;
        smartcase = true;
        undofile = true;
        scrolloff = 10;
        hlsearch = true;
        incsearch = true;
        showmatch = true;
        number = true;
        relativenumber = true;
        clipboard = "unnamedplus";
        tabstop = 2;
        shiftwidth = 2;
        softtabstop = 2;
        expandtab = true;
        smartindent = true;
      };
      globals = {
        mapleader = " ";
        clipboard = {
          name = "wl-clipboard";
          copy = {
            "+" = [
              "wl-copy"
              "--type"
              "text/plain"
            ];
            "*" = [
              "wl-copy"
              "--type"
              "text/plain"
            ];
          };
          paste = {
            "+" = [
              "wl-paste"
              "--no-newline"
            ];
            "*" = [
              "wl-paste"
              "--no-newline"
            ];
          };
        };
      };
      # Follows the desktop theme switch in theme/default.nix.  A theme that
      # ships several variants under one colorscheme (tokyonight) names the one
      # it means in nvimSettings; the rest leave it unset.
      colorschemes.${(import ../theme).nvim} = {
        enable = true;
        settings = (import ../theme).nvimSettings or { };
      };
      plugins = {
        nix.enable = true;
        nvim-autopairs.enable = true;
        bufferline.enable = true;
        lualine = {
          enable = true;
          settings = {
            sections = {
              lualine_c = [
                "filename"
                {
                  __raw = ''
                    function()
                      local wc = vim.fn.wordcount()
                      if wc.words and wc.words > 0 then
                        return "words " .. wc.words
                      end
                      return ""
                    end
                  '';
                }
              ];
            };
          };
        };
        mini = {
          enable = true;
          modules = {
            ai = { };
            pairs = { };
          };
        };
        noice.enable = true;
        web-devicons.enable = true;
        treesitter = {
          enable = true;
          settings = {
            ensure_installed = [
              "bash"
              "go"
              "gomod"
              "html"
              "javascript"
              "json"
              "lua"
              "markdown"
              "markdown_inline"
              "nix"
              "python"
              "query"
              "regex"
              "rust"
              # Cargo.toml: crates.nvim below reads the dependency tables
              # through treesitter, so without this it has nothing to attach to.
              "toml"
              "tsx"
              "typescript"
              "vim"
              "yaml"
            ];
          };
        };
        indent-blankline = {
          enable = true;
          settings = {
            indent = {
              char = "│";
            };
            scope = {
              show_start = false;
              show_end = false;
              show_exact_scope = true;
            };
            exclude = {
              filetypes = [
                ""
                "checkhealth"
                "help"
                "lspinfo"
                "packer"
                "TelescopePrompt"
                "TelescopeResults"
                "yaml"
              ];
              buftypes = [
                "terminal"
                "quickfix"
              ];
            };
          };
        };
        treesitter-textobjects.enable = true;
        trouble = {
          enable = true;
          settings.use_diagnostic_signs = true;
        };
        which-key = {
          enable = true;
          settings.spec = [
            {
              __unkeyed-1 = "<leader>f";
              group = "find";
            }
            {
              __unkeyed-1 = "<leader>l";
              group = "lsp / nix";
            }
            {
              __unkeyed-1 = "<leader>g";
              group = "git";
            }
            {
              __unkeyed-1 = "<leader>n";
              group = "notes (neorg)";
            }
            {
              __unkeyed-1 = "<leader>c";
              group = "cargo / rust";
            }
            {
              __unkeyed-1 = "<leader>d";
              group = "debug";
            }
            {
              __unkeyed-1 = "<leader>t";
              group = "terminal";
            }
          ];
        };

        # ------------------------------------------------------------
        #  NIX
        # ------------------------------------------------------------

        # Completion popup: LSP (nixd option names), paths, snippets and words
        # in the buffer.  Tab accepts, C-n/C-p move, C-space opens it by hand.
        blink-cmp = {
          enable = true;
          settings = {
            keymap.preset = "super-tab";
            completion.documentation.auto_show = true;
            signature.enabled = true;
          };
        };
        friendly-snippets.enable = true;

        # Format on save: nixfmt is what `nix fmt` and CI check against
        # (flake.nix formatter), so saved files never fail that check.
        conform-nvim = {
          enable = true;
          settings = {
            formatters_by_ft.nix = [ "nixfmt" ];
            format_on_save = {
              timeout_ms = 1000;
              lsp_format = "fallback";
            };
          };
        };

        # statix flags Nix anti-patterns (`with` abuse, `if x then true else
        # false`, `a = a;` instead of `inherit a;`, ...) and says why, which is
        # most of the learning.  Unused bindings come from nixd itself, so no
        # deadnix: it only repeated those warnings.
        lint = {
          enable = true;
          lintersByFt.nix = [
            "statix"
          ];
        };

        # Highlights the Lua/bash/etc. inside Nix strings, e.g. extraConfigLua
        # below or shell in home.activation scripts.
        # hmts 1.3.0 still asks for `all = false`, which nvim 0.12 dropped:
        # match[id] is now always a list of nodes, so `:parent()` on it threw
        # "attempt to call method 'parent'" in a flash at startup.  Take the
        # first node of the list.  Drop this override once nixpkgs ships a
        # release that handles lists itself.
        hmts = {
          enable = true;
          package = pkgs.vimPlugins.hmts-nvim.overrideAttrs (old: {
            postPatch = (old.postPatch or "") + ''
              substituteInPlace plugin/hmts.lua \
                --replace-fail 'match[predicate[2]]:parent()' 'first_node(match[predicate[2]]):parent()' \
                --replace-fail 'local path_node = match[predicate[2]]' 'local path_node = first_node(match[predicate[2]])'
              sed -i '1i local function first_node(n) if type(n) == "table" then return n[1] end return n end' plugin/hmts.lua
            '';
          });
        };

        # Changed lines in the sign column; ]h/[h jump between hunks.
        gitsigns.enable = true;
        lsp = {
          enable = true;
          # The same reasoning as the VSCodium settings: while the type system
          # is still unfamiliar, having every inferred binding and elided
          # lifetime written into the buffer is the fastest way to learn what
          # the compiler concluded.  Global rather than rust-only -- gopls and
          # ts_ls produce useful ones too.
          inlayHints = true;
          keymaps = {
            silent = true;
            lspBuf = {
              # K is taken by the Colemak WORD-end mapping, so hover lives on gh.
              gh = {
                action = "hover";
                desc = "Hover docs";
              };
              gd = {
                action = "definition";
                desc = "Go to definition";
              };
              "<leader>lr" = {
                action = "rename";
                desc = "Rename";
              };
              "<leader>la" = {
                action = "code_action";
                desc = "Code action";
              };
            };
            diagnostic = {
              "<leader>le" = {
                action = "open_float";
                desc = "Line diagnostics";
              };
            };
          };
          servers = {
            # Unlike nil, nixd evaluates the flake: `services.<Tab>` completes
            # real options and gh on an option shows its type and description.
            nixd = {
              enable = true;
              settings = {
                nixpkgs.expr = "import ${flake}.inputs.nixpkgs-unstable { }";
                formatting.command = [ "nixfmt" ];
                options = {
                  nixos.expr = "${flake}.nixosConfigurations.${host}.options";
                  home-manager.expr = "${flake}.nixosConfigurations.${host}.options.home-manager.users.type.getSubOptions [ ]";
                };
              };
            };
            pyright.enable = true;
            ts_ls.enable = true;
            jsonls.enable = true;
            gopls.enable = true;
            # Header/link completion, go-to-definition on [links](...) and
            # broken-link diagnostics.  Vimwiki buffers get filetype
            # "vimwiki", so it has to be told to attach there too.
            marksman = {
              enable = true;
              filetypes = [
                "markdown"
                "vimwiki"
              ];
            };
          };
        };

        # ------------------------------------------------------------
        #  RUST
        # ------------------------------------------------------------

        # rustaceanvim rather than lsp.servers.rust_analyzer.  It owns the
        # client itself -- the module even asserts that both are not enabled,
        # since two clients would attach to every buffer -- and in exchange
        # gives the things plain lspconfig cannot: :RustLsp expandMacro,
        # runnables/testables/debuggables that read the real Cargo targets,
        # rebuildProcMacros, and `explainError` for a full E0xxx write-up.
        rustaceanvim = {
          enable = true;
          settings = {
            server.default_settings."rust-analyzer" = {
              # Kept deliberately identical to home/vscodium.nix, so the same
              # file does not lint differently depending on which editor is
              # open.  clippy over `cargo check`: same compile, but clippy is
              # where "a Rust programmer would write this differently" is said.
              check = {
                command = "clippy";
                extraArgs = [
                  "--"
                  "-W"
                  "clippy::pedantic"
                ];
              };
              # Off by default, and both are needed before anything using a
              # derive macro or a build script resolves properly -- without
              # them serde/clap-heavy code is a sea of false errors.
              cargo.buildScripts.enable = true;
              procMacro.enable = true;
              inlayHints = {
                typeHints.enable = true;
                parameterHints.enable = true;
                chainingHints.enable = true;
                closureReturnTypeHints.enable = "always";
                lifetimeElisionHints.enable = "skip_trivial";
                # Off: adjustment hints rewrite the line itself -- `option.trim()` renders
                # as `(&*option).trim()`, i.e. syntax that is not in the file.  Every
                # other hint here annotates beside the code; this one replaces it.
                reborrowHints.enable = "never";
              };
            };

            # What nvim-dap launches for <leader>cd / <leader>ct.  The literal
            # \${port} is rustaceanvim's own placeholder, substituted when it
            # picks a free port -- it must survive Nix, hence the escape.
            dap.adapter = {
              type = "server";
              port = "\${port}";
              executable = {
                command = codelldb;
                args = [
                  "--liblldb"
                  liblldb
                  "--port"
                  "\${port}"
                ];
              };
            };
          };
        };

        # Cargo.toml: version completion from crates.io, `K`-style hover with a
        # crate's docs/homepage, and code actions to bump a dependency to its
        # newest version.  Exposed as an LSP source so blink-cmp picks it up
        # with no extra wiring.
        crates = {
          enable = true;
          settings = {
            completion.crates.enabled = true;
            lsp = {
              enabled = true;
              actions = true;
              completion = true;
              hover = true;
            };
          };
        };

        # Debugging.  rustaceanvim builds the correct binary and hands dap the
        # target, so there is no launch.json to maintain; dap-ui provides the
        # scopes/stack/breakpoint panes and dap-virtual-text writes each live
        # variable's value inline next to it.
        dap.enable = true;
        dap-ui.enable = true;
        dap-virtual-text.enable = true;

        telescope = {
          enable = true;
          # manix searches nixpkgs lib functions and NixOS/home-manager option
          # docs offline: <leader>fm, type e.g. "mkIf" or "services.openssh".
          extensions.manix.enable = true;
          keymaps."<leader>fm" = {
            action = "manix";
            options.desc = "Search Nix docs (manix)";
          };
        };
        vimwiki = {
          enable = true;
          settings = {
            # Vimwiki only reads path/syntax/ext from g:vimwiki_list; set as
            # bare globals they were ignored and the wiki fell back to the
            # default .wiki syntax.
            list = [
              {
                path = "~/vimwiki/";
                syntax = "markdown";
                ext = ".md";
              }
            ];
            # Only files inside ~/vimwiki become vimwiki buffers; other .md
            # files elsewhere stay plain markdown.
            global_ext = 0;
            ext2syntax = {
              ".md" = "markdown";
              ".markdown" = "markdown";
            };
            hl_headers = 1;
            hl_cb_checked = 1;
            # render-markdown draws headings, code blocks and checkboxes, so
            # leave concealment to it rather than vimwiki's own conceal rules.
            conceallevel = 0;
          };
        };
        # In-buffer rendering of headings, lists, checkboxes, tables and code
        # blocks.  Listed for vimwiki too, as vimwiki markdown buffers do not
        # have filetype "markdown".
        render-markdown = {
          enable = true;
          settings = {
            file_types = [
              "markdown"
              "vimwiki"
            ];
            render_modes = [
              "n"
              "c"
              "t"
            ];
          };
        };
        # :MarkdownPreview opens a live-reloading browser preview.
        markdown-preview = {
          enable = true;
          settings = {
            auto_close = 0;
            filetypes = [
              "markdown"
              "vimwiki"
            ];
          };
        };

        # ------------------------------------------------------------
        #  NEORG
        # ------------------------------------------------------------

        # Structured notes in .norg files: headings, tasks, links between
        # notes.  The norg treesitter grammars come with the nixpkgs package,
        # so nothing is added to treesitter above.  core.defaults brings the
        # task actions (<localleader>t…, C-space cycles a task), following
        # links with <CR>, and looking-glass (<localleader>cm opens the code
        # block under the cursor in its own buffer with that language's
        # filetype, so LSP and formatters work there; edits sync back).
        # <localleader> is \ since maplocalleader is unset.
        neorg = {
          enable = true;
          settings.load = {
            "core.defaults".__empty = null;
            # Draws heading bullets and task icons; <leader>nr toggles it to
            # see the raw text.  The file itself never changes.
            "core.concealer".__empty = null;
            "core.dirman".config = {
              workspaces.notes = "~/notes";
              default_workspace = "notes";
            };
          };
        };
      };
      # On nvim's PATH only: the formatter conform calls and the statix linter.
      extraPackages = with pkgs; [
        nixfmt
        statix
      ];
      extraPlugins = with pkgs.vimPlugins; [
        flash-nvim
        nui-nvim
        snacks-nvim
        ts-comments-nvim
      ];
      extraConfigLua = ''
                -- ============================================================
                --  NEOVIDE (GUI only; terminal nvim never sees this block)
                -- ============================================================
                if vim.g.neovide then
                  -- A terminal picks nvim's font; in Neovide guifont does.
                  -- Same family and size as ghostty/foot (home/niri.nix).
                  vim.o.guifont = "${(import ../font).mono.name}:h12"

                  vim.g.neovide_padding_top = 8
                  vim.g.neovide_padding_bottom = 8
                  vim.g.neovide_padding_left = 8
                  vim.g.neovide_padding_right = 8
                  vim.g.neovide_hide_mouse_when_typing = true
                  vim.g.neovide_cursor_animation_length = 0.08
                  vim.g.neovide_cursor_trail_size = 0.4
                  vim.g.neovide_scroll_animation_length = 0.2

                  -- No terminal to copy/paste for us, so Ctrl+Shift+C/V hit
                  -- the system clipboard.  These are also what Alt+C/Alt+V
                  -- (universal-clip, modules/clipboard.nix) send to Neovide.
                  vim.keymap.set("v", "<C-S-c>", '"+y', { desc = "Copy to clipboard" })
                  vim.keymap.set({ "i", "c" }, "<C-S-v>", "<C-r>+", { desc = "Paste clipboard" })
                  vim.keymap.set("t", "<C-S-v>", [[<C-\><C-n>"+pi]], { desc = "Paste clipboard" })
                  vim.keymap.set({ "n", "v" }, "<C-S-v>", '"+p', { desc = "Paste clipboard" })

                  -- Zoom.
                  vim.g.neovide_scale_factor = 1.0
                  local function zoom(delta)
                    vim.g.neovide_scale_factor = delta == 0 and 1.0
                      or vim.g.neovide_scale_factor * delta
                  end
                  vim.keymap.set("n", "<C-=>", function() zoom(1.1) end, { desc = "Zoom in" })
                  vim.keymap.set("n", "<C-->", function() zoom(1 / 1.1) end, { desc = "Zoom out" })
                  vim.keymap.set("n", "<C-0>", function() zoom(0) end, { desc = "Zoom reset" })
                end

                -- flash.nvim
                require("flash").setup({})
                -- ts-comments
                require("ts-comments").setup({})

                -- vimwiki markdown buffers have filetype "vimwiki"; parse them
                -- with the markdown treesitter grammar so highlighting and
                -- render-markdown work there.
                vim.treesitter.language.register("markdown", "vimwiki")

                -- ============================================================
                --  COLEMAK-DHM KEYBINDINGS
                -- ============================================================

                -- Movement: hjkl → h n e i
                vim.keymap.set({'n', 'v'}, 'n', 'j', { noremap = true })
                vim.keymap.set({'n', 'v'}, 'e', 'k', { noremap = true })
                vim.keymap.set({'n', 'v'}, 'i', 'l', { noremap = true })
                vim.keymap.set('o', 'n', 'j', { noremap = true })
                vim.keymap.set('o', 'e', 'k', { noremap = true })
                -- intentionally no 'o' mapping for i → text objects must keep working

                -- End-of-word: k = e (original), K = E
                vim.keymap.set({'n', 'o', 'x'}, 'k',  'e',  { noremap = true })
                vim.keymap.set({'n', 'o', 'x'}, 'K',  'E',  { noremap = true })
                vim.keymap.set({'n', 'o', 'x'}, 'gk', 'ge', { noremap = true })
                vim.keymap.set({'n', 'o', 'x'}, 'gK', 'gE', { noremap = true })

                -- Search navigation: l/L = n/N
                vim.keymap.set({'n', 'o', 'x'}, 'l', 'n', { noremap = true })
                vim.keymap.set({'n', 'o', 'x'}, 'L', 'N', { noremap = true })

                -- Join lines: j = J
                vim.keymap.set('n', 'j', 'J', { noremap = true })

                -- Fast scrolling: N/E = 5 lines down/up
                vim.keymap.set({'n', 'v', 'o'}, 'N', '5j', { noremap = true })
                vim.keymap.set({'n', 'v', 'o'}, 'E', '5k', { noremap = true })

                -- Insert mode fallback (since i is remapped to l)
                vim.keymap.set('n', '<leader>i', 'i', { noremap = true })
                vim.keymap.set('n', '<leader>I', 'I', { noremap = true })

                -- ============================================================
                --  QUALITY OF LIFE
                -- ============================================================

                -- ; as :
                vim.keymap.set('n', ';', ':', { noremap = true })

                -- tn to escape insert mode
                vim.keymap.set('i', 'tn', '<Esc>', { noremap = true })

                -- paste without yanking
                vim.keymap.set('v', 'p', '"_dP', { noremap = true })

                -- buffer navigation: Ctrl+h/l (terminal-safe, works everywhere)
                vim.keymap.set('n', '<C-l>', ':bnext<CR>',    { noremap = true, silent = true, desc = 'Next buffer' })
                vim.keymap.set('n', '<C-h>', ':bprevious<CR>', { noremap = true, silent = true, desc = 'Prev buffer' })

                -- new tab with Ctrl+t
                vim.keymap.set('n', '<C-t>', ':tabnew<CR>', { noremap = true, silent = true, desc = 'New tab' })

                -- tab navigation: Ctrl+Tab / Ctrl+Shift+Tab.  Only reaches nvim
                -- because the ghostty config unbinds them from ghostty's own tabs;
                -- gt / gT are the built-in fallback in any terminal.
                --
                -- Bare gt / gT only move between tab *pages*, and almost nothing
                -- here opens one: the Snacks pickers, :e and the dashboard all load
                -- files as buffers in a single tab page, so the keys looked dead
                -- while bufferline showed a row of "tabs" across the top.  Those
                -- are buffers, so with a single tab page these cycle buffers (the
                -- bufferline's default order is buffer number, so this follows the
                -- bar) and only switch to tab pages once Ctrl+t has made a second
                -- one.  BufferLineCycleNext/Prev would track the bar's order
                -- exactly but read bufferline's rendered component list, which is
                -- empty until the tabline has drawn, so plain :bnext is used.
                local function cycle_tab(tabcmd, bufcmd)
                  return function()
                    vim.cmd(#vim.api.nvim_list_tabpages() > 1 and tabcmd or bufcmd)
                  end
                end
                vim.keymap.set('n', '<C-Tab>',   cycle_tab('tabnext',     'bnext'),     { desc = 'Next tab / buffer' })
                vim.keymap.set('n', '<C-S-Tab>', cycle_tab('tabprevious', 'bprevious'), { desc = 'Prev tab / buffer' })

                -- clear search highlight
                vim.keymap.set('n', '<Esc>', ':nohlsearch<CR>', { noremap = true, silent = true })

                -- centered scrolling
                vim.keymap.set('n', '<C-d>', '<C-d>zz', { noremap = true })
                vim.keymap.set('n', '<C-u>', '<C-u>zz', { noremap = true })

                -- <leader> keybindings
                vim.keymap.set("n", "<leader>ff", function() Snacks.picker.files() end, { desc = "Find files" })
                vim.keymap.set("n", "<leader>fr", function() Snacks.picker.recent() end, { desc = "Recent files" })
                vim.keymap.set("n", "<leader>fs", ":w<CR>", { desc = "Save file" })
                vim.keymap.set("n", "<leader>fg", function() Snacks.picker.grep() end, { desc = "Grep" })
                vim.keymap.set("n", "<leader>lR", function() Snacks.picker.lsp_references() end, { desc = "References" })
                vim.keymap.set("n", "<leader>ls", function() Snacks.picker.lsp_symbols() end, { desc = "Symbols in file" })
                vim.keymap.set("n", "<leader>ld", "<cmd>Trouble diagnostics toggle<CR>", { desc = "All diagnostics" })
                -- Toggle: Snacks.picker.pick closes an open picker of the
                -- same source, so <leader>e both opens and dismisses the tree.
                vim.keymap.set("n", "<leader>e", function() Snacks.explorer() end, { desc = "File explorer" })

                -- Terminal, the nvim counterpart of the Doom vterm setup in
                -- dotfiles/doom/config.el.  The behaviour worth carrying over
                -- is the +vterm-use-current-directory advice: a terminal opens
                -- in the directory of the *buffer*, not the cwd nvim started
                -- in.  Snacks.terminal keys each terminal on cmd + cwd + count
                -- and reuses the match, so that lands one persistent shell per
                -- directory, like the `vterm %s` buffers there.  $SHELL is zsh,
                -- so these are interactive zsh with the home/zsh.nix aliases;
                -- nvim sets TERM=xterm-256color in a terminal buffer itself.
                local function buf_dir()
                  -- Only a real file buffer has a meaningful directory; for a
                  -- picker, the dashboard or a help buffer, nil means "cwd".
                  local name = vim.api.nvim_buf_get_name(0)
                  if name == "" or vim.bo.buftype ~= "" then
                    return nil
                  end
                  return vim.fn.fnamemodify(name, ":p:h")
                end

                -- Pressing the same key inside a terminal has to shut *that*
                -- terminal.  Toggling by buf_dir() there would key off the
                -- terminal buffer's own (empty) name and open a second one, so
                -- re-toggle the identity snacks recorded on the buffer instead.
                local function toggle_term(opts)
                  local info = vim.b.snacks_terminal
                  if info then
                    return Snacks.terminal.toggle(info.cmd, {
                      cwd = info.cwd,
                      env = info.env,
                      count = info.id,
                    })
                  end
                  return Snacks.terminal.toggle(nil, opts)
                end

                -- A count opens a further independent shell in the same place:
                -- 2<leader>tt is a second terminal for this directory.
                vim.keymap.set("n", "<leader>tt", function()
                  toggle_term({ cwd = buf_dir() })
                end, { desc = "Terminal (buffer's dir)" })

                vim.keymap.set("n", "<leader>tr", function()
                  toggle_term({ cwd = vim.fn.getcwd() })
                end, { desc = "Terminal (cwd)" })

                -- count = 3 keeps the split terminal a separate instance from
                -- the floats above; without it the same cwd would resolve to
                -- the same terminal and this would just toggle the float.
                vim.keymap.set("n", "<leader>ts", function()
                  toggle_term({
                    cwd = buf_dir(),
                    count = 3,
                    win = { position = "bottom", height = 0.35 },
                  })
                end, { desc = "Terminal (split below)" })

                -- Quick toggle without the leader, in both normal and terminal
                -- mode.  Ghostty sends <C-_> for Ctrl-/, so bind both names.
                for _, key in ipairs({ "<C-/>", "<C-_>" }) do
                  vim.keymap.set({ "n", "t" }, key, function()
                    toggle_term({ cwd = buf_dir() })
                  end, { desc = "Toggle terminal" })
                end

                -- Rust.  Buffer-local, set from a FileType autocmd: :RustLsp
                -- only exists where rustaceanvim has attached, so global maps
                -- would just raise "Unknown command" in every other buffer.
                -- <leader>c for "cargo"; <leader>l stays the generic LSP group
                -- and <leader>r is already the timestamp-stripping map.
                vim.api.nvim_create_autocmd("FileType", {
                  pattern = "rust",
                  callback = function(ev)
                    local function map(lhs, cmd, desc)
                      vim.keymap.set("n", lhs, cmd, { buffer = ev.buf, desc = desc })
                    end
                    -- Pick a bin/example/test target and run it.
                    map("<leader>cr", "<cmd>RustLsp runnables<CR>", "Runnables")
                    -- Same list, but started under CodeLLDB.
                    map("<leader>cd", "<cmd>RustLsp debuggables<CR>", "Debuggables")
                    -- Run only the test under the cursor.
                    map("<leader>ct", "<cmd>RustLsp testables<CR>", "Testables")
                    -- Show what a macro or #[derive] actually generated: the
                    -- fastest way to stop treating macros as magic.
                    map("<leader>ce", "<cmd>RustLsp expandMacro<CR>", "Expand macro")
                    -- The full rustc write-up for the error under the cursor,
                    -- i.e. `rustc --explain`, which is usually the part worth
                    -- reading rather than the one-line diagnostic.
                    map("<leader>cx", "<cmd>RustLsp explainError<CR>", "Explain error")
                    -- Diagnostics rendered as rustc prints them, with the
                    -- underlines and notes the LSP message drops.
                    map("<leader>cD", "<cmd>RustLsp renderDiagnostic<CR>", "Render diagnostic")
                    -- Walk up the type/trait chain under the cursor.
                    map("<leader>cp", "<cmd>RustLsp parentModule<CR>", "Parent module")
                    map("<leader>cc", "<cmd>RustLsp openCargo<CR>", "Open Cargo.toml")
                    map("<leader>cm", "<cmd>RustLsp rebuildProcMacros<CR>", "Rebuild proc macros")
                    -- rustaceanvim's own code-action picker, which offers the
                    -- grouped/nested rust-analyzer actions that the generic
                    -- vim.lsp.buf.code_action on <leader>la cannot show.
                    map("<leader>ca", function() vim.cmd.RustLsp("codeAction") end, "Code action (rust)")
                  end,
                })

                -- Debugger, not rust-specific: dap is driven the same way for
                -- any adapter, so these stay global.
                vim.keymap.set("n", "<leader>db", function() require("dap").toggle_breakpoint() end, { desc = "Toggle breakpoint" })
                vim.keymap.set("n", "<leader>dc", function() require("dap").continue() end, { desc = "Continue / start" })
                vim.keymap.set("n", "<leader>dn", function() require("dap").step_over() end, { desc = "Step over" })
                vim.keymap.set("n", "<leader>di", function() require("dap").step_into() end, { desc = "Step into" })
                vim.keymap.set("n", "<leader>do", function() require("dap").step_out() end, { desc = "Step out" })
                vim.keymap.set("n", "<leader>dq", function() require("dap").terminate() end, { desc = "Terminate" })
                vim.keymap.set("n", "<leader>du", function() require("dapui").toggle() end, { desc = "Toggle dap-ui" })
                -- Evaluate Nix and show the value as a notification: the whole
                -- buffer (unsaved edits included) or, in visual mode, just the
                -- selected expression.  Runs in the file's directory so
                -- ./relative paths resolve.  `:w !cmd` was not used because
                -- noice swallows its output and leaves an empty "Press any key".
                local function nix_eval(text)
                  local dir = vim.fn.expand("%:p:h")
                  local res = vim.system(
                    { "nix-instantiate", "--eval", "--strict", "-" },
                    { stdin = text, text = true, cwd = vim.fn.isdirectory(dir) == 1 and dir or nil }
                  ):wait()
                  if res.code == 0 then
                    vim.notify(vim.trim(res.stdout), vim.log.levels.INFO, { title = "nix eval" })
                  else
                    vim.notify(vim.trim(res.stderr), vim.log.levels.ERROR, { title = "nix eval" })
                  end
                end
                vim.keymap.set("n", "<leader>lx", function()
                  nix_eval(table.concat(vim.api.nvim_buf_get_lines(0, 0, -1, false), "\n"))
                end, { desc = "Eval Nix buffer" })
                vim.keymap.set("x", "<leader>lx", function()
                  local lines = vim.fn.getregion(vim.fn.getpos("v"), vim.fn.getpos("."), { type = vim.fn.mode() })
                  vim.api.nvim_feedkeys(vim.keycode("<Esc>"), "nx", false)
                  nix_eval(table.concat(lines, "\n"))
                end, { desc = "Eval Nix selection" })

                -- gitsigns
                vim.keymap.set("n", "]h", function() require("gitsigns").nav_hunk("next") end, { desc = "Next hunk" })
                vim.keymap.set("n", "[h", function() require("gitsigns").nav_hunk("prev") end, { desc = "Prev hunk" })
                vim.keymap.set("n", "<leader>gp", function() require("gitsigns").preview_hunk() end, { desc = "Preview hunk" })
                vim.keymap.set("n", "<leader>gb", function() require("gitsigns").blame_line() end, { desc = "Blame line" })
                vim.keymap.set("n", "<leader>gr", function() require("gitsigns").reset_hunk() end, { desc = "Reset hunk" })
                vim.keymap.set("n", "<leader>r", [[:%s/(\d\+\(:\d\+\)\{1,2})\s*//g]], { desc = "Strip timestamps" })

                -- neorg: <leader>r stays "Strip timestamps", so its keys live under <leader>n
                vim.keymap.set("n", "<leader>ni", "<cmd>Neorg index<CR>", { desc = "Notes index" })
                vim.keymap.set("n", "<leader>nj", "<cmd>Neorg journal today<CR>", { desc = "Journal today" })
                vim.api.nvim_create_autocmd("FileType", {
                  pattern = "norg",
                  callback = function(ev)
                    vim.keymap.set("n", "<leader>nr", "<cmd>Neorg toggle-concealer<CR>", { buffer = ev.buf, desc = "Toggle rendering" })
                    vim.keymap.set("n", "<leader>nb", "<cmd>Neorg return<CR>", { buffer = ev.buf, desc = "Close notes" })
                  end,
                })

                -- move selected lines down in visual mode
                vim.keymap.set('v', 'J', ":m '>+1<CR>gv=gv", { noremap = true })

                -- date/time insert
                vim.keymap.set('n', '<F5>', '"=strftime(\'%Y-%m-%d\')<CR>p',          { noremap = true })
                vim.keymap.set('n', '<F6>', '"=strftime(\'%Y-%m-%d %H:%M:%S\')<CR>p', { noremap = true })
                vim.keymap.set('i', '<F5>', '<C-R>=strftime(\'%Y-%m-%d\')<CR>',        { noremap = true })
                vim.keymap.set('i', '<F6>', '<C-R>=strftime(\'%Y-%m-%d %H:%M:%S\')<CR>', { noremap = true })

                -- restore cursor position on reopen
                vim.api.nvim_create_autocmd("BufReadPost", {
                  callback = function()
                    local mark = vim.api.nvim_buf_get_mark(0, '"')
                    local lcount = vim.api.nvim_buf_line_count(0)
                    if mark[1] > 1 and mark[1] <= lcount then
                      vim.api.nvim_win_set_cursor(0, mark)
                    end
                  end,
                })

                -- ============================================================
                --  SNACKS
                -- ============================================================

                local snacks = require("snacks")
                snacks.setup({
                  lazy = {
                    enabled = false,
                  },
                  -- File explorer on <leader>e.  It is a picker source in
                  -- disguise, so it inherits the picker keys and layout below;
                  -- its file operations delete through `trash` (trashy, from
                  -- modules/packages.nix) instead of rm.  replace_netrw also
                  -- hands `nvim <dir>` and `:e <dir>` to this tree.
                  explorer = {
                    enabled = true,
                    replace_netrw = true,
                  },
                  -- Terminal window: a centered float, the counterpart of the
                  -- popup vterm in dotfiles/doom/config.el.  Only the geometry
                  -- is set here; Snacks.config.style deep-extends its own
                  -- defaults underneath, so the built-in terminal keys survive
                  -- -- q hides the window and double-<Esc> leaves insert mode
                  -- (a single <Esc> still reaches the program in the terminal,
                  -- which is what fzf, less and vim inside it need).
                  styles = {
                    terminal = {
                      position = "float",
                      border = "rounded",
                      width = 0.85,
                      height = 0.8,
                    },
                  },
                  dashboard = {
                    enabled = true,
                    width = 60,
                    pane_gap = 4,
                    autokeys = "1234567890abcdefghijklmnopqrstuvwxyzABCDEFGHIJKLMNOPQRSTUVWXYZ",
                    preset = {
                      pick = nil,
                      keys = {
                        { icon = " ", key = "f", desc = "Find File",       action = ":lua Snacks.dashboard.pick('files')" },
                        { icon = " ", key = "n", desc = "New File",        action = ":ene | startinsert" },
                        { icon = " ", key = "g", desc = "Find Text",       action = ":lua Snacks.dashboard.pick('live_grep')" },
                        { icon = " ", key = "r", desc = "Recent Files",    action = ":lua Snacks.dashboard.pick('oldfiles')" },
                        { icon = " ", key = "s", desc = "Restore Session", section = "session" },
                        { icon = " ", key = "w", desc = "Vimwiki",        action = ":VimwikiIndex" },
                        { icon = " ", key = "o", desc = "Neorg Notes",    action = ":Neorg index" },
                        { icon = "󰒲 ", key = "L", desc = "Lazy",           action = ":Lazy", enabled = package.loaded.lazy ~= nil },
                        { icon = " ", key = "q", desc = "Quit",            action = ":qa" },
                      },
                      header = [[
        ███╗   ██╗███████╗ ██████╗ ██╗   ██╗██╗███╗   ███╗
        ████╗  ██║██╔════╝██╔═══██╗██║   ██║██║████╗ ████║
        ██╔██╗ ██║█████╗  ██║   ██║██║   ██║██║██╔████╔██║
        ██║╚██╗██║██╔══╝  ██║   ██║╚██╗ ██╔╝██║██║╚██╔╝██║
        ██║ ╚████║███████╗╚██████╔╝ ╚████╔╝ ██║██║ ╚═╝ ██║
        ╚═╝  ╚═══╝╚══════╝ ╚═════╝   ╚═══╝  ╚═╝╚═╝     ╚═╝]],
                    },
                    formats = {
                      icon = function(item)
                        if (item.file and item.icon == "file") or item.icon == "directory" then
                          return Snacks.dashboard.icon(item.file, item.icon)
                        end
                        return { item.icon, width = 2, hl = "icon" }
                      end,
                      footer = { "%s", align = "center" },
                      header = { "%s", align = "center" },
                      file = function(item, ctx)
                        local fname = vim.fn.fnamemodify(item.file, ":~")
                        fname = ctx.width and #fname > ctx.width and vim.fn.pathshorten(fname) or fname
                        if #fname > ctx.width then
                          local dir = vim.fn.fnamemodify(fname, ":h")
                          local file = vim.fn.fnamemodify(fname, ":t")
                          if dir and file then
                            file = file:sub(-(ctx.width - #dir - 2))
                            fname = dir .. "/…" .. file
                          end
                        end
                        local dir, file = fname:match("^(.*)/(.+)$")
                        return dir and { { dir .. "/", hl = "dir" }, { file, hl = "file" } }
                          or { { fname, hl = "file" } }
                      end,
                    },
                    sections = {
                      { section = "header" },
                      { section = "keys", gap = 1, padding = 1 },
                    },
                  },
                  picker = {
                    enabled = true,
                    sources = {
                      files = {
                        hidden = true,
                        ignored = false,
                        exclude = { "**/.local/**", "**/.cache/**", "**/.var/**", "**/.rustup/**", "**/.steam/**", "**/.mozilla/**", "**/.vscode", "**/.cargo/**", "**/vscode-oss/**" },
                      },
                      grep = {
                        hidden = true,
                        ignored = false,
                        exclude = { "**/.local/**", "**/.cache/**", "**/.var/**", "**/.rustup/**", "**/.steam/**", "**/.mozilla/**", "**/.vscode/**", "**/.cargo/**", "**/vscode-oss/**" },
                      },
                      -- The tree is cwd-scoped, so no exclude list; H and I
                      -- toggle hidden and ignored files from inside it.
                      explorer = {
                        hidden = true,
                        ignored = false,
                      },
                    },
                  },
                })

                -- command and keymap for dashboard
                vim.api.nvim_create_user_command("SnacksDashboard", function()
                  snacks.dashboard.open()
                end, {})
                vim.keymap.set("n", "<leader>ss", function()
                  snacks.dashboard.open()
                end, { desc = "Snacks Dashboard" })
      '';
    };
  };
}
