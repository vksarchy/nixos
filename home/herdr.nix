# herdr (installed by modules/packages.nix on every workstation). The config
# is a read-only store symlink, so settings herdr would write itself (such as
# `onboarding` or `herdr config reset-keys`) have to be made in
# config/herdr/config.toml instead.
#
# The [theme] section is appended here from ../theme, so herdr follows the
# active desktop theme. herdr's built-in "gruvbox" is the original retro
# palette, so every colour token is overridden with the theme's own colours.
let
  theme = import ../theme;
  c = theme.colors;
in
{
  xdg.configFile."herdr/config.toml".text =
    builtins.readFile ../config/herdr/config.toml
    + ''

      [theme]
      name = "${theme.herdr}"

      [theme.custom]
      accent = "${c.accent}"
      panel_bg = "${c.bg}"
      active_row_bg = "${c.bg1}"
      selection_bg = "${c.bg2}"
      surface0 = "${c.bg1}"
      surface1 = "${c.bg2}"
      surface_dim = "${c.bg}"
      overlay0 = "${c.grey}"
      overlay1 = "${c.fgDim}"
      text = "${c.fg}"
      subtext0 = "${c.fgDim}"
      mauve = "${c.purple}"
      green = "${c.green}"
      yellow = "${c.yellow}"
      red = "${c.red}"
      blue = "${c.blue}"
      teal = "${c.aqua}"
      peach = "${c.orange}"
    '';
}
