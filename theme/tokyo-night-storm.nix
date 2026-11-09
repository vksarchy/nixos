# Tokyo Night, Storm variant — the blue-grey base, a shade lighter than night.
{
  name = "Tokyo Night Storm";
  base16 = "tokyo-night-storm"; # pkgs.base16-schemes, for stylix
  ghostty = "TokyoNight Storm"; # ghostty +list-themes
  btop = "tokyo-storm"; # btop's bundled themes (not "tokyo-night-storm")
  nvim = "tokyonight"; # nixvim colorschemes.<name>
  # tokyonight's style option defaults to "moon", so the variant has to be
  # named explicitly; modules/nixvim.nix passes this through as its settings.
  nvimSettings = {
    style = "storm";
  };
  vscode = {
    extension = "enkia.tokyo-night"; # pkgs.vscode-extensions.<publisher>.<name>
    theme = "Tokyo Night Storm"; # workbench.colorTheme
  };
  # Zed. Tokyo Night is not one of Zed's built-in themes, so `extension` is the
  # id in zed-industries/extensions (home/zed.nix feeds it to
  # auto_install_extensions) and `theme` is the display name that extension
  # gives this variant -- one of "Tokyo Night", "Tokyo Night Light",
  # "Tokyo Night Storm", "Tokyo Night Moon".
  zed = {
    extension = "tokyo-night";
    theme = "Tokyo Night Storm";
  };
  herdr = "tokyo-night"; # herdr built-in base; colors below override it

  colors = {
    bgDim = "#1f2335"; # darker than bg: shadows, inactive borders
    bg = "#24283b"; # main background
    bg1 = "#292e42"; # raised surfaces: bars, popups
    bg2 = "#343a52"; # selection, highlight
    grey = "#565f89"; # muted text, outlines
    fgDim = "#a9b1d6"; # secondary text
    fg = "#c0caf5"; # main text
    fgBright = "#d5d6db";

    red = "#f7768e";
    orange = "#ff9e64";
    yellow = "#e0af68";
    green = "#9ece6a";
    aqua = "#7dcfff";
    blue = "#7aa2f7";
    purple = "#bb9af7";

    # Which of the above play the lead roles.
    accent = "#7aa2f7"; # blue: focus, active workspace
    accent2 = "#7dcfff"; # cyan: second stop of gradients
    accent3 = "#9ece6a"; # green: matches, hover
  };
}
