# Tokyo Night (night variant) — the theme this desktop used before.
{
  name = "Tokyo Night";
  base16 = "tokyo-night-dark";
  ghostty = "TokyoNight Night";
  btop = "tokyo-night";
  nvim = "tokyonight";
  # As in tokyo-night-storm.nix: the style option defaults to "moon".
  nvimSettings = {
    style = "night";
  };
  vscode = {
    extension = "enkia.tokyo-night";
    theme = "Tokyo Night"; # the night variant, as above; "Tokyo Night Storm" is the lighter one
  };
  zed = {
    extension = "tokyo-night"; # the same extension carries both variants
    theme = "Tokyo Night"; # the night variant, as above
  };
  herdr = "tokyo-night";

  colors = {
    bgDim = "#15161e";
    bg = "#1a1b26";
    bg1 = "#16161e";
    bg2 = "#2f3549";
    grey = "#444b6a";
    fgDim = "#9aa5ce";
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
