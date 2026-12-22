# yazi 26.x note: the NixOS `programs.yazi` module wraps the yazi binary with a
# hardcoded YAZI_CONFIG_HOME pointing at the store dir generated from `settings`
# below.  ~/.config/yazi/* is therefore never read — configure yazi HERE, not
# via xdg.configFile (an override there is silently ignored).
{
  config,
  lib,
  pkgs,
  ...
}:
let
  cfg = config.workstation.yazi;
  # Desktop colours: see theme/default.nix for the switch.
  c = (import ../theme).colors;
in
{
  options.workstation.yazi.enable = lib.mkEnableOption "Yazi configuration";
  config = lib.mkIf cfg.enable {
    # The opener below runs the nixpkgs build when flatpak is off.
    environment.systemPackages = lib.optional (
      !config.workstation.flatpak.enable
    ) pkgs.onlyoffice-desktopeditors;

    programs.yazi = {
      enable = true;
      settings = {
        # yazi.toml is sectioned: manager options live under [mgr] and use
        # snake_case.  Old top-level kebab-case keys (sort-by, show-hidden, ...)
        # are silently ignored by current yazi.
        yazi = {
          mgr = {
            ratio = [
              1
              4
              3
            ];
            sort_by = "natural";
            sort_sensitive = true;
            sort_reverse = false;
            sort_dir_first = true;
            linemode = "none";
            show_hidden = false;
            show_symlink = true;
          };

          # yazi's builtin [open] rule routes media to the "play" opener
          # (mime = "{audio,video}/*" -> use = [ "play" "reveal" ]), whose
          # default command is `xdg-open %s1`.  On this machine xdg-open cannot
          # open .mkv: GLib reports the type as "video/matroska", no .desktop
          # file claims that name, so xdg-open falls back to $BROWSER and dies
          # with "x-www-browser: command not found".  Overriding "play" with
          # mpv makes Enter/i play the file directly, no xdg-open involved.
          # (`%s1` is yazi's placeholder for the first selected path.)
          opener.play = [
            {
              run = "mpv %s1";
              desc = "Play with mpv";
              orphan = true;
            }
          ];

          # Images are the same story: the builtin rule is
          # `mime = "image/*" -> use = [ "open" "reveal" ]`, and "open" on linux
          # is also `xdg-open %s1`.  No .desktop file here claims the image
          # types, so xdg-open fell back to $BROWSER and Enter on a .png opened
          # the browser instead of a viewer.  feh (already in
          # modules/packages.nix) gets its own opener for the same reason mpv
          # does.  feh is X11, which is fine under niri — it renders on the
          # xwayland-satellite display named by $DISPLAY.
          # --scale-down keeps an oversized photo inside the window rather than
          # opening one bigger than the screen; --image-bg black backs
          # transparent PNGs with something other than the desktop.
          opener.feh = [
            {
              run = "feh --scale-down --image-bg black %s1";
              desc = "View with feh";
              orphan = true;
            }
          ];

          # yazi's catch-all rule ("*" -> open -> xdg-open) does already reach
          # OnlyOffice: the flatpak claims the OOXML mime types and is the
          # resolved default for them.  Pinning the spreadsheet types to a
          # dedicated opener makes that independent of xdg-open's association
          # lookup and of the xdg-document-portal, which otherwise hands the app
          # a file:///run/user/1000/doc/... path instead of the real one.
          # Matched by url glob rather than mime on purpose: `file` reports xlsx
          # as application/vnd.openxmlformats-officedocument.spreadsheetml.sheet,
          # and a glob also survives builds where it reports application/zip
          # (which yazi's builtin rules route to the "extract" opener instead).
          # NB: the field is `url`, not `name` — a rule with `name` makes yazi
          # refuse to start ("at least one of `url` or `mime` must be specified").
          # Hosts with flatpak off install the nixpkgs build instead.
          opener.onlyoffice = [
            {
              run =
                if config.workstation.flatpak.enable then
                  "flatpak run org.onlyoffice.desktopeditors %s1"
                else
                  "onlyoffice-desktopeditors %s1";
              desc = "OnlyOffice";
              orphan = true;
            }
          ];

          open.prepend_rules = [
            {
              mime = "image/*";
              use = [
                "feh"
                "reveal"
              ];
            }
            {
              url = "*.{docx,doc,docm,dotx,odt,rtf,xlsx,xls,xlsm,xlsb,ods,pptx,ppt,odp}";
              use = [
                "onlyoffice"
                "reveal"
              ];
            }
          ];
        };

        # yazi's builtin theme gives folder icons hardcoded hex colours
        # (#03a9f4 blue, #00bcd4 cyan for Documents/Downloads/...) rather than
        # terminal palette names, so they ignore the ghostty theme.  Re-colour
        # them from theme/ instead.  `dirs` replaces the builtin list outright
        # (same names, same glyphs); `prepend_conds` wins over the builtin
        # generic-folder fallback because rules are matched first to last.
        theme.icon = {
          dirs =
            let
              # folder name -> glyph, copied from the builtin list
              withColour = fg: glyphs: lib.mapAttrsToList (name: text: { inherit name text fg; }) glyphs;
            in
            withColour c.accent {
              "Desktop" = "";
              "Development" = "";
              "Documents" = "";
              "Downloads" = "";
              "Library" = "";
              "Movies" = "";
              "Music" = "";
              "Pictures" = "";
              "Public" = "";
              "Videos" = "";
              ".github" = "";
              ".npm" = "";
            }
            ++ withColour c.orange {
              ".config" = "";
              ".git" = "";
            };
          prepend_conds = [
            {
              "if" = "dir & hovered";
              text = "";
              fg = c.accent;
            }
            {
              "if" = "dir";
              text = "";
              fg = c.accent;
            }
          ];
        };

        # Colemak (n e i h) navigation — settings.keymap renders to
        # keymap.toml, the same way settings.yazi renders to yazi.toml
        # (this is the NixOS programs.yazi module, not home-manager's).
        keymap = {
          mgr.prepend_keymap = [
            {
              on = "n";
              run = "arrow next";
              desc = "Next file (colemak j)";
            }
            {
              on = "e";
              run = "arrow prev";
              desc = "Previous file (colemak k)";
            }
            {
              on = "i";
              run = "enter";
              desc = "Enter directory (colemak l)";
            }
            {
              on = "h";
              run = "leave";
              desc = "Parent directory (colemak h)";
            }
            {
              on = "j";
              run = "noop";
              desc = "Disabled (j)";
            }
            {
              on = "k";
              run = "noop";
              desc = "Disabled (k)";
            }
            {
              on = "l";
              run = "noop";
              desc = "Disabled (l)";
            }
            {
              on = "o";
              run = "noop";
              desc = "Disabled (o)";
            }
            # Alt+U jumps to the videos library.  Under niri this key is
            # grabbed compositor-side (config/niri/config.*.kdl spawns
            # `ghostty -e yazi ~/Videos`), so the binding below only ever fires
            # when yazi runs outside niri -- a tty or an SSH session.
            {
              on = "<A-u>";
              run = "cd ~/Videos";
              desc = "Go to Videos";
            }
          ];
        };
      };
    };
  };
}
