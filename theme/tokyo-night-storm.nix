# Tokyo Night, storm variant: the lighter slate-blue background.
{
  name = "Tokyo Night Storm";
  base16 = "tokyo-night-storm"; # pkgs.base16-schemes, for stylix
  ghostty = "TokyoNight Storm"; # ghostty +list-themes
  btop = "tokyo-storm"; # btop's bundled themes
  nvim = "tokyonight"; # nixvim colorschemes.<name>
  nvimSettings.style = "storm"; # the plugin defaults to "moon"
  herdr = "tokyo-night"; # herdr built-in base; colors below override it

  colors = {
    bgDim = "#1b1e2d";
    bg = "#24283b";
    bg1 = "#1f2335";
    bg2 = "#3b4261";
    grey = "#565f89";
    fgDim = "#a9b1d6";
    fg = "#c0caf5";
    fgBright = "#d5d6db";

    red = "#f7768e";
    orange = "#ff9e64";
    yellow = "#e0af68";
    green = "#9ece6a";
    aqua = "#2ac3de";
    blue = "#7aa2f7";
    purple = "#bb9af7";

    accent = "#7aa2f7";
    accent2 = "#2ac3de";
    accent3 = "#9ece6a";
  };
}
