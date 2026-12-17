# qtile session dotfiles (see modules/qtile.nix).
#
# ~/.config/qtile is a symlink into this repo's working tree, so the repo copy
# IS the live config: edits and dtos-colorscheme changes land in ~/nixos
# directly. The rest (kitty, dunst, conky, ~/.local/bin scripts, ...) is copied
# in, never over an existing file (--update=none): dtos-colorscheme edits
# kitty/current-theme.conf and conky-toggle in place, which a store symlink
# would not allow. To pick up a repo change to one of those, delete the file
# in ~ and rebuild, or copy it over by hand.
{
  config,
  lib,
  pkgs,
  osConfig,
  ...
}:
let
  src = ../dotfiles/qtile-desktop;
  scripts = builtins.attrNames (builtins.readDir (src + "/bin"));
  cp = "${pkgs.coreutils}/bin/cp";
  chmod = "${pkgs.coreutils}/bin/chmod";
  mkdir = "${pkgs.coreutils}/bin/mkdir";
  home = config.home.homeDirectory;
in
{
  config = lib.mkIf (osConfig.workstation.qtile.enable or false) {
    home.activation.qtileDotfiles = lib.hm.dag.entryAfter [ "linkGeneration" ] ''
      run ${mkdir} -p ${home}/.config ${home}/.local/bin ${home}/Pictures
      # ~/.config/qtile is a symlink to the repo's working tree (not the store),
      # so live edits, dtos-colorscheme's `sed -i` and keybinding tweaks land
      # straight in ~/nixos and show up in `git status` -- no manual copying.
      # A real directory left over from the old copy-in setup is moved aside
      # once, with a timestamp, rather than deleted.
      qtileLive=${home}/.config/qtile
      qtileRepo=${home}/nixos/dotfiles/qtile-desktop/config/qtile
      if [ -d "$qtileLive" ] && [ ! -L "$qtileLive" ]; then
        run mv "$qtileLive" "$qtileLive.pre-repo-$(date +%Y%m%d-%H%M%S)"
      fi
      run ln -sfn "$qtileRepo" "$qtileLive"
      # Everything else under config/ is still seeded by copy (never overwriting).
      for d in ${src}/config/*; do
        [ "$(basename "$d")" = qtile ] && continue
        run ${cp} -r --update=none --no-preserve=mode,ownership "$d" ${home}/.config/
      done
      run ${cp} -r --update=none --no-preserve=mode,ownership ${src}/bin/. ${home}/.local/bin/
      run ${cp} -r --update=none --no-preserve=mode,ownership ${src}/Pictures/. ${home}/Pictures/
      # --no-preserve=mode drops the exec bit; put it back on the scripts.
      run ${chmod} u+x ${home}/.config/qtile/autostart-x11 ${home}/.config/qtile/autostart-wayland \
        ${lib.concatMapStringsSep " " (s: "${home}/.local/bin/${s}") scripts}
    '';

    # From the Fedora box's mimeapps.list. home/common.nix already sends PDF and
    # EPUB to zathura; the merged result is the HM-managed ~/.config/mimeapps.list.
    xdg.mimeApps = {
      enable = true;
      defaultApplications = {
        "video/matroska" = "mpv.desktop";
        "video/webm" = "mpv.desktop";
        "video/mp4" = "mpv.desktop";
        "application/oxps" = "org.pwmt.zathura-pdf-mupdf.desktop";
      };
      associations.added = {
        "video/matroska" = "mpv.desktop";
        "video/webm" = "mpv.desktop";
        "video/mp4" = "mpv.desktop";
      };
    };
  };
}
