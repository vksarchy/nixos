# sainnhe's Gruvbox Material, dark, medium contrast.
{
  name = "Gruvbox Material";
  base16 = "gruvbox-material-dark-medium"; # pkgs.base16-schemes, for stylix
  ghostty = "Gruvbox Material Dark"; # ghostty +list-themes
  btop = "gruvbox_material_dark"; # btop's bundled themes
  nvim = "gruvbox-material"; # nixvim colorschemes.<name>
  vscode = {
    extension = "sainnhe.gruvbox-material"; # pkgs.vscode-extensions.<publisher>.<name>
    theme = "Gruvbox Material Dark"; # workbench.colorTheme; its default contrast is medium
  };
  # Zed. Zed does bundle a "Gruvbox Dark" family, but that is upstream gruvbox,
  # not the material palette, so this still needs the extension.
  zed = {
    extension = "gruvbox-material"; # tokiory/zed-gruvbox-material
    theme = "Gruvbox Material"; # the extension's only theme; it has no light variant
  };
  herdr = "gruvbox"; # herdr built-in base; colors below override it

  colors = {
    bgDim = "#1d2021"; # darker than bg: shadows, inactive borders
    bg = "#282828"; # main background
    bg1 = "#32302f"; # raised surfaces: bars, popups
    bg2 = "#45403d"; # selection, highlight
    grey = "#7c6f64"; # muted text, outlines
    fgDim = "#a89984"; # secondary text
    fg = "#d4be98"; # main text (the cream)
    fgBright = "#ddc7a1";

    red = "#ea6962";
    orange = "#e78a4e";
    yellow = "#d8a657";
    green = "#a9b665";
    aqua = "#89b482";
    blue = "#7daea3";
    purple = "#d3869b";

    # Which of the above play the lead roles.
    accent = "#d8a657"; # yellow: focus, active workspace
    accent2 = "#e78a4e"; # orange: second stop of gradients
    accent3 = "#a9b665"; # green: matches, hover
  };
}
